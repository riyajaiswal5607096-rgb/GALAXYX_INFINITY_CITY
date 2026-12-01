class_name CityTrafficManager
extends Node3D
## Pooled lightweight ambient hover-traffic system for Infinity Central District.
## Follows closed road-lane loops with forward-spacing avoidance, smooth turns,
## intersection yielding, and distance-based culling without blocking the player.

const HOVER_CAR_SCENE := preload("res://scenes/world/infinity_city/life/hover_car.tscn")

const HULL_PALETTES := [
	Color(0.14, 0.22, 0.34, 1.0),
	Color(0.26, 0.30, 0.38, 1.0),
	Color(0.18, 0.14, 0.28, 1.0),
	Color(0.12, 0.28, 0.30, 1.0),
]

@export var max_active_distance: float = 145.0
@export var min_vehicle_spacing: float = 13.5

var _target: Node3D = null
var _routes: Array[PackedVector3Array] = []
var _vehicles: Array[Dictionary] = []


func _ready() -> void:
	_build_routes()
	_spawn_pool()


func set_target(target: Node3D) -> void:
	_target = target


func _build_routes() -> void:
	# All coordinates track right-hand road lanes (+3.0m offset from road centerlines ±25, ±75)
	# Route 0: Inner Central Plaza Ring (along ±22..±28 corridors)
	_routes.append(PackedVector3Array([
		Vector3(28.0, 0.65, 28.0),
		Vector3(28.0, 0.65, -22.0),
		Vector3(-22.0, 0.65, -22.0),
		Vector3(-22.0, 0.65, 28.0),
	]))
	# Route 1: Counter-loop Outer Plaza Ring (±22 / ±72)
	_routes.append(PackedVector3Array([
		Vector3(-28.0, 0.65, -72.0),
		Vector3(22.0, 0.65, -72.0),
		Vector3(22.0, 0.65, 72.0),
		Vector3(-28.0, 0.65, 72.0),
	]))
	# Route 2: Wide Mid-District Perimeter Loop (along ±72..±78 roads)
	_routes.append(PackedVector3Array([
		Vector3(78.0, 0.72, 78.0),
		Vector3(78.0, 0.72, -72.0),
		Vector3(-72.0, 0.72, -72.0),
		Vector3(-72.0, 0.72, 78.0),
	]))


func _spawn_pool() -> void:
	# 12 pooled hovercars: 4 per route evenly spaced
	var total := 12
	for i in range(total):
		var route_idx := i % _routes.size()
		var route := _routes[route_idx]
		var slot := i / _routes.size()
		var seg := slot % route.size()
		var car := HOVER_CAR_SCENE.instantiate() as Node3D
		car.name = "HoverCar_%02d" % i

		var hull := car.get_node_or_null("HullMesh") as MeshInstance3D
		if hull:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = HULL_PALETTES[i % HULL_PALETTES.size()]
			mat.metallic = 0.78
			mat.roughness = 0.25
			hull.material_override = mat

		add_child(car)
		var p0 := route[seg]
		var p1 := route[(seg + 1) % route.size()]
		var pos := p0.lerp(p1, 0.25 + float(slot) * 0.12)
		car.position = pos
		var dir := (p1 - p0).normalized()
		car.rotation.y = atan2(-dir.x, -dir.z)

		_vehicles.append({
			"node": car,
			"route_idx": route_idx,
			"wp_idx": (seg + 1) % route.size(),
			"base_speed": 10.5 + float(i % 3) * 1.6,
			"speed": 10.5,
			"phase": float(i) * 0.9,
			"active": true,
		})


func _process(delta: float) -> void:
	var player_pos := _target.global_position if (_target and is_instance_valid(_target)) else Vector3.ZERO
	var t_now := float(Time.get_ticks_msec()) * 0.001
	var max_dist_sq := max_active_distance * max_active_distance
	var min_spacing_sq := min_vehicle_spacing * min_vehicle_spacing
	var near_spacing_sq := (min_vehicle_spacing * 1.45) * (min_vehicle_spacing * 1.45)

	for i in range(_vehicles.size()):
		var v: Dictionary = _vehicles[i]
		var car: Node3D = v["node"]
		if not is_instance_valid(car):
			continue

		var dx := car.global_position.x - player_pos.x
		var dz := car.global_position.z - player_pos.z
		var should_be_active := (dx * dx + dz * dz) <= max_dist_sq
		car.visible = should_be_active
		v["active"] = should_be_active
		if not should_be_active:
			continue

		var route: PackedVector3Array = _routes[int(v["route_idx"])]
		var wp_idx := int(v["wp_idx"])
		var target_wp := route[wp_idx]
		var to_wp := target_wp - car.position
		to_wp.y = 0.0
		if to_wp.length_squared() < 5.76:
			wp_idx = (wp_idx + 1) % route.size()
			v["wp_idx"] = wp_idx
			target_wp = route[wp_idx]
			to_wp = target_wp - car.position
			to_wp.y = 0.0

		var desired_dir := to_wp.normalized()
		var target_yaw := atan2(-desired_dir.x, -desired_dir.z)
		car.rotation.y = lerp_angle(car.rotation.y, target_yaw, clampf(4.8 * delta, 0.0, 1.0))

		var fwd := Vector3(-sin(car.rotation.y), 0.0, -cos(car.rotation.y))
		var desired_speed := float(v["base_speed"])
		# Forward spacing & intersection deconfliction
		for j in range(_vehicles.size()):
			if i == j:
				continue
			var other: Node3D = _vehicles[j]["node"]
			if not is_instance_valid(other) or not other.visible:
				continue
			var delta_v := other.position - car.position
			delta_v.y = 0.0
			var d_sq := delta_v.length_squared()
			if d_sq > near_spacing_sq:
				continue
			var d := sqrt(maxf(d_sq, 0.0001))
			var inv_d := 1.0 / d
			var dot_f := fwd.x * (delta_v.x * inv_d) + fwd.z * (delta_v.z * inv_d)
			if d_sq < min_spacing_sq and dot_f > 0.35:
				desired_speed = 0.0
				break
			elif dot_f > 0.6:
				desired_speed = minf(desired_speed, float(v["base_speed"]) * 0.4)

		v["speed"] = lerpf(float(v["speed"]), desired_speed, clampf(5.5 * delta, 0.0, 1.0))
		car.position += fwd * float(v["speed"]) * delta
		car.position.y = target_wp.y + sin(t_now * 2.8 + float(v["phase"])) * 0.08


func get_traffic_stats() -> Dictionary:
	var visible_count := 0
	var min_pair_dist := 999.0
	for i in range(_vehicles.size()):
		var a: Node3D = _vehicles[i]["node"]
		if not is_instance_valid(a):
			continue
		if a.visible:
			visible_count += 1
		for j in range(i + 1, _vehicles.size()):
			var b: Node3D = _vehicles[j]["node"]
			if is_instance_valid(b):
				var d := Vector2(a.position.x - b.position.x, a.position.z - b.position.z).length()
				if d < min_pair_dist:
					min_pair_dist = d
	return {
		"total_pooled": _vehicles.size(),
		"visible_active": visible_count,
		"min_pair_spacing": min_pair_dist,
	}
