class_name CityPedestrianManager
extends Node3D
## Pooled ambient sidewalk pedestrian system for Infinity Central District.
## NPCs stroll along outer 38m sidewalk perimeters (strictly avoiding roads and
## building interiors), alternate idle/walking, and deactivate when far away.

const NPC_SCENE := preload("res://scenes/world/infinity_city/life/civilian_npc.tscn")

const SKIN_TONES := [
	Color(0.86, 0.70, 0.58, 1.0),
	Color(0.74, 0.56, 0.44, 1.0),
	Color(0.50, 0.34, 0.24, 1.0),
	Color(0.90, 0.78, 0.68, 1.0),
]

const JACKET_COLORS := [
	Color(0.16, 0.36, 0.56, 1.0),
	Color(0.46, 0.18, 0.38, 1.0),
	Color(0.18, 0.42, 0.34, 1.0),
	Color(0.32, 0.28, 0.44, 1.0),
	Color(0.52, 0.34, 0.18, 1.0),
]

@export var max_active_distance: float = 82.0

var _target: Node3D = null
var _loops: Array[PackedVector3Array] = []
var _npcs: Array[Dictionary] = []


func _ready() -> void:
	_build_sidewalk_loops()
	_spawn_pool()


func set_target(target: Node3D) -> void:
	_target = target


func _build_sidewalk_loops() -> void:
	# Exact clear sidewalk paths: perimeter ±18.0m (inside ±19.0m curb, outside ±17.6m poles/buildings)
	# plus wide open pedestrian promenades through Shopping Street and Hero Command Hub forecourt.
	for bc in [Vector2(0.0, 0.0), Vector2(-50.0, 0.0), Vector2(-50.0, 50.0)]:
		var r := 18.0
		_loops.append(PackedVector3Array([
			Vector3(bc.x - r, 0.08, bc.y - r),
			Vector3(bc.x + r, 0.08, bc.y - r),
			Vector3(bc.x + r, 0.08, bc.y + r),
			Vector3(bc.x - r, 0.08, bc.y + r),
		]))

	# Neon Shopping Street central pedestrian walkway (clear between ±5.5m storefronts)
	_loops.append(PackedVector3Array([
		Vector3(48.8, 0.08, -14.0),
		Vector3(51.2, 0.08, -14.0),
		Vector3(51.2, 0.08, 15.0),
		Vector3(48.8, 0.08, 15.0),
	]))

	# Hero Command Hub north forecourt promenade
	_loops.append(PackedVector3Array([
		Vector3(-11.0, 0.08, 33.0),
		Vector3(11.0, 0.08, 33.0),
		Vector3(11.0, 0.08, 36.2),
		Vector3(-11.0, 0.08, 36.2),
	]))


func _spawn_pool() -> void:
	var total := 16
	for i in range(total):
		var loop_idx := i % _loops.size()
		var loop := _loops[loop_idx]
		var corner := (i / _loops.size()) % loop.size()
		var npc := NPC_SCENE.instantiate() as Node3D
		npc.name = "Civilian_%02d" % i

		# Varied civilian clothing & skin appearance
		var torso := npc.get_node_or_null("Torso") as MeshInstance3D
		var arml := npc.get_node_or_null("ArmL") as MeshInstance3D
		var armr := npc.get_node_or_null("ArmR") as MeshInstance3D
		var jmat := StandardMaterial3D.new()
		jmat.albedo_color = JACKET_COLORS[i % JACKET_COLORS.size()]
		jmat.roughness = 0.55
		for part in [torso, arml, armr]:
			if part:
				part.material_override = jmat

		var head := npc.get_node_or_null("Head") as MeshInstance3D
		if head:
			var smat := StandardMaterial3D.new()
			smat.albedo_color = SKIN_TONES[i % SKIN_TONES.size()]
			smat.roughness = 0.65
			head.material_override = smat

		add_child(npc)
		var p0 := loop[corner]
		var p1 := loop[(corner + 1) % loop.size()]
		npc.position = p0.lerp(p1, 0.2 + float(i % 3) * 0.25)
		var dir := (p1 - p0).normalized()
		npc.rotation.y = atan2(-dir.x, -dir.z)

		_npcs.append({
			"node": npc,
			"leg_l": npc.get_node_or_null("LegL") as Node3D,
			"leg_r": npc.get_node_or_null("LegR") as Node3D,
			"arm_l": arml,
			"arm_r": armr,
			"loop_idx": loop_idx,
			"wp_idx": (corner + 1) % loop.size(),
			"cw": (i % 2 == 0),
			"speed": 1.35 + float(i % 4) * 0.18,
			"idle_timer": 0.0,
			"stride_phase": float(i) * 1.1,
			"active": true,
		})


func _process(delta: float) -> void:
	var player_pos := _target.global_position if (_target and is_instance_valid(_target)) else Vector3.ZERO
	var max_dist_sq := max_active_distance * max_active_distance

	for n in _npcs:
		var npc: Node3D = n["node"]
		if not is_instance_valid(npc):
			continue
		var dx := npc.global_position.x - player_pos.x
		var dz := npc.global_position.z - player_pos.z
		var active := (dx * dx + dz * dz) <= max_dist_sq
		npc.visible = active
		n["active"] = active
		if not active:
			continue

		if float(n["idle_timer"]) > 0.0:
			n["idle_timer"] = float(n["idle_timer"]) - delta
			_animate_limbs(n, 0.0, 0.0)
			continue

		var loop: PackedVector3Array = _loops[int(n["loop_idx"])]
		var wp_idx := int(n["wp_idx"])
		var target_wp := loop[wp_idx]
		var to_wp := target_wp - npc.position
		to_wp.y = 0.0

		if to_wp.length_squared() < 0.5625:
			var step := 1 if bool(n["cw"]) else -1
			wp_idx = posmod(wp_idx + step, loop.size())
			n["wp_idx"] = wp_idx
			if (wp_idx % 2) == 0:
				n["idle_timer"] = 1.6
				continue
			target_wp = loop[wp_idx]
			to_wp = target_wp - npc.position
			to_wp.y = 0.0

		var dir := to_wp.normalized()
		npc.rotation.y = lerp_angle(npc.rotation.y, atan2(-dir.x, -dir.z), clampf(6.5 * delta, 0.0, 1.0))
		npc.position += dir * float(n["speed"]) * delta
		npc.position.y = 0.08
		n["stride_phase"] = float(n["stride_phase"]) + delta * float(n["speed"]) * 4.8
		_animate_limbs(n, float(n["stride_phase"]), 1.0)


func _animate_limbs(n: Dictionary, phase: float, amount: float) -> void:
	var swing := sin(phase) * 0.42 * amount
	var leg_l: Node3D = n["leg_l"]
	var leg_r: Node3D = n["leg_r"]
	var arm_l: Node3D = n["arm_l"]
	var arm_r: Node3D = n["arm_r"]
	if leg_l:
		leg_l.rotation.x = swing
	if leg_r:
		leg_r.rotation.x = -swing
	if arm_l:
		arm_l.rotation.x = -swing * 0.7
	if arm_r:
		arm_r.rotation.x = swing * 0.7


func get_pedestrian_stats() -> Dictionary:
	var active_cnt := 0
	for n in _npcs:
		if bool(n["active"]):
			active_cnt += 1
	return {
		"total_pooled": _npcs.size(),
		"visible_active": active_cnt,
	}
