class_name EnergyBlastProjectile
extends Area3D
## High-speed cyan plasma projectile fired by HeroNova's Energy Blast.

@export var speed: float = 24.0
@export var damage: int = 35
@export var max_lifetime: float = 2.2

var direction: Vector3 = Vector3.FORWARD
var shooter: Node = null
var target_mask: int = 1 | 4
var _age: float = 0.0
var _impacted: bool = false


func _ready() -> void:
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = target_mask
	body_entered.connect(_on_hit_node)
	area_entered.connect(_on_hit_node)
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
	var space_state := get_world_3d().direct_space_state
	if space_state:
		var query := PhysicsRayQueryParameters3D.create(global_position, next_pos, collision_mask)
		query.collide_with_bodies = true
		query.collide_with_areas = true
		if shooter is CollisionObject3D:
			query.exclude = [(shooter as CollisionObject3D).get_rid()]
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			global_position = hit.get("position", next_pos)
			var collider := hit.get("collider") as Node
			if collider:
				_on_hit_node(collider)
				return
	global_position = next_pos


func _on_hit_node(node: Node) -> void:
	if _impacted or node == shooter:
		return
	_impacted = true
	if node.has_method("take_damage"):
		node.call("take_damage", damage, "Energy Blast")
	_spawn_impact_burst()
	queue_free()


func _build_visuals() -> void:
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	shape.shape = sphere
	add_child(shape)

	var orb := MeshInstance3D.new()
	var smesh := SphereMesh.new()
	smesh.radius = 0.2
	smesh.height = 0.4
	smesh.radial_segments = 12
	smesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.96, 1.0, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.0, 0.92, 1.0, 1.0)
	mat.emission_energy_multiplier = 3.2
	smesh.material = mat
	orb.mesh = smesh
	add_child(orb)

	var light := OmniLight3D.new()
	light.light_color = Color(0.0, 0.92, 1.0, 1.0)
	light.light_energy = 1.6
	light.omni_range = 4.0
	add_child(light)

	var particles := CPUParticles3D.new()
	particles.amount = 16
	particles.lifetime = 0.28
	particles.local_coords = false
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.05
	pmesh.height = 0.1
	pmesh.material = mat
	particles.mesh = pmesh
	particles.direction = -direction.normalized()
	particles.spread = 18.0
	particles.initial_velocity_min = 1.5
	particles.initial_velocity_max = 3.5
	particles.gravity = Vector3.ZERO
	add_child(particles)


func _spawn_impact_burst() -> void:
	var parent_world := get_parent()
	if not parent_world:
		return
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 20
	burst.lifetime = 0.4
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.07
	pmesh.height = 0.14
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.95, 1.0, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.0, 0.92, 1.0, 1.0)
	mat.emission_energy_multiplier = 3.0
	pmesh.material = mat
	burst.mesh = pmesh
	burst.spread = 180.0
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 7.0
	burst.gravity = Vector3(0.0, -4.0, 0.0)
	parent_world.add_child(burst)
	burst.global_position = global_position
	burst.emitting = true
	var t := Timer.new()
	t.wait_time = 0.6
	t.one_shot = true
	t.autostart = true
	burst.add_child(t)
	t.timeout.connect(burst.queue_free)
