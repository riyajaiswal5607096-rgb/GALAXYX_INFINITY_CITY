class_name EnemyProjectile
extends Area3D
## Energy projectile fired by hostile drones, assault robots, elite guardians, and boss.

var shooter: Node = null
var direction: Vector3 = Vector3.FORWARD
var speed: float = 20.0
var damage: int = 12
var projectile_color: Color = Color(1.0, 0.22, 0.35, 1.0)
var max_lifetime: float = 3.0

var _age: float = 0.0
var _impacted: bool = false


func _ready() -> void:
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = 1 | 2  # World (1) + Hero (2)
	body_entered.connect(_on_hit)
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
		if is_instance_valid(shooter) and shooter is CollisionObject3D:
			q.exclude = [(shooter as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			global_position = hit.get("position", next_pos)
			var col := hit.get("collider") as Node
			if col:
				_on_hit(col)
				return
	global_position = next_pos


func _on_hit(node: Node) -> void:
	if _impacted or node == shooter:
		return
	if node and node.is_in_group("enemies"):
		return
	if node and node is HeroCharacter and (node as HeroCharacter).is_spawn_protected():
		queue_free()
		return
	_impacted = true
	if node and node is HeroCharacter:
		(node as HeroCharacter).take_damage(damage)
	queue_free()


func _build_visuals() -> void:
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.20
	cs.shape = sp
	add_child(cs)

	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	sm.radial_segments = 8
	sm.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = projectile_color
	sm.material = mat
	orb.mesh = sm
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(orb)
