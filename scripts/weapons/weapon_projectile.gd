class_name WeaponProjectile
extends Area3D
## Swept energy projectile used by projectile hero weapons (e.g., Plasma Blaster).

signal hit_target(target: Node, damage: int)

var shooter: Node = null
var target_mask: int = 1 | 4
var shooter_enemy_group: String = ""
var direction: Vector3 = Vector3.FORWARD
var speed: float = 32.0
var damage: int = 46
var splash_radius: float = 2.4
var beam_color: Color = Color(1.0, 0.22, 0.68, 1.0)
var weapon_name: String = "Plasma Blaster"
var max_lifetime: float = 2.6

var _age: float = 0.0
var _impacted: bool = false


func _ready() -> void:
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = target_mask
	body_entered.connect(_on_hit)
	area_entered.connect(_on_hit)
	_build_visuals()


func _physics_process(delta: float) -> void:
	if _impacted:
		return
	_age += delta
	if _age >= max_lifetime:
		queue_free()
		return
	var step := direction.normalized() * speed * delta
	var next_pos := global_position + step
	var space := get_world_3d().direct_space_state
	if space:
		var q := PhysicsRayQueryParameters3D.create(global_position, next_pos, collision_mask)
		q.collide_with_bodies = true
		q.collide_with_areas = true
		if shooter is CollisionObject3D:
			q.exclude = [(shooter as CollisionObject3D).get_rid()]
		var res := space.intersect_ray(q)
		if not res.is_empty():
			global_position = res.get("position", next_pos)
			var col := res.get("collider") as Node
			if col:
				_on_hit(col)
				return
	global_position = next_pos


func _on_hit(node: Node) -> void:
	if _impacted or node == shooter:
		return
	_impacted = true
	if node and node.has_method("take_damage"):
		node.call("take_damage", damage, weapon_name)
		hit_target.emit(node, damage)

	if splash_radius > 0.1 and is_inside_tree():
		var candidates: Array[Node] = []
		candidates.append_array(get_tree().get_nodes_in_group("damageable_targets"))
		if not shooter_enemy_group.is_empty():
			candidates.append_array(get_tree().get_nodes_in_group(shooter_enemy_group))
		for t in candidates:
			if not is_instance_valid(t) or t == node or t == shooter or not (t is Node3D):
				continue
			var tn := t as Node3D
			var d := tn.global_position.distance_to(global_position)
			if d <= splash_radius and tn.has_method("take_damage"):
				var splash_dmg := maxi(1, int(round(float(damage) * 0.55)))
				tn.call("take_damage", splash_dmg, weapon_name)
				hit_target.emit(tn, splash_dmg)

	_spawn_burst()
	queue_free()


func _build_visuals() -> void:
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.24
	cs.shape = sp
	add_child(cs)

	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	sm.radial_segments = 10
	sm.rings = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = beam_color
	mat.emission_enabled = true
	mat.emission = beam_color
	mat.emission_energy_multiplier = 3.2
	sm.material = mat
	orb.mesh = sm
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(orb)


func _spawn_burst() -> void:
	var world := get_parent()
	if not world or world.is_queued_for_deletion():
		return
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 16
	burst.lifetime = 0.35
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	var mat := StandardMaterial3D.new()
	mat.albedo_color = beam_color
	mat.emission_enabled = true
	mat.emission = beam_color
	mat.emission_energy_multiplier = 2.8
	sm.material = mat
	burst.mesh = sm
	burst.spread = 180.0
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 6.5
	burst.gravity = Vector3(0.0, -3.5, 0.0)
	world.add_child(burst)
	burst.global_position = global_position
	burst.emitting = true
	var t := Timer.new()
	t.wait_time = 0.5
	t.one_shot = true
	t.autostart = true
	burst.add_child(t)
	t.timeout.connect(burst.queue_free)
