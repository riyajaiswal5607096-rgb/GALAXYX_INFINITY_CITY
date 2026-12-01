class_name AbilityThunderStrike
extends HeroAbility
## Volt Striker's Thunder Strike: unleashes an electric shockwave with branching
## lightning arcs that damages nearby targets.

@export var strike_radius: float = 7.0
@export var strike_damage: int = 40


func _init() -> void:
	ability_name = "Thunder Strike"
	cooldown = 3.5
	sfx_path = "res://assets/audio/thunder_strike.wav"


func _execute() -> void:
	var world := hero.get_parent()
	if not world:
		return

	var eff_radius: float = strike_radius + float(_ability_mods.get("radius_bonus", 0.0))
	var eff_damage: int = maxi(1, int(round(float(strike_damage) * float(_ability_mods.get("damage_mult", 1.0)) * hero.get_damage_multiplier())))
	var center := hero.global_position + Vector3(0.0, 0.9, 0.0)
	var hit_positions: Array[Vector3] = []

	var targets: Array[Node] = []
	targets.append_array(hero.get_tree().get_nodes_in_group("damageable_targets"))
	if not hero.enemy_hero_group.is_empty():
		targets.append_array(hero.get_tree().get_nodes_in_group(hero.enemy_hero_group))

	for target in targets:
		if not is_instance_valid(target) or target == hero or not (target is Node3D):
			continue
		var tnode := target as Node3D
		if tnode.global_position.distance_to(hero.global_position) <= eff_radius:
			if tnode.has_method("take_damage"):
				tnode.call("take_damage", eff_damage, "Thunder Strike")
			hit_positions.append(tnode.global_position + Vector3(0.0, 1.0, 0.0))

	_spawn_lightning_vfx(world, center, hit_positions)


func _spawn_lightning_vfx(world: Node, center: Vector3, hit_positions: Array[Vector3]) -> void:
	var vfx_root := Node3D.new()
	world.add_child(vfx_root)
	vfx_root.global_position = hero.global_position

	# Electric ground shockwave outer ring + subtle inner disc
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = strike_radius * 0.78
	torus.outer_radius = strike_radius * 0.85
	torus.rings = 32
	torus.ring_segments = 12
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.25, 0.84, 1.0, 0.72)
	mat.emission_enabled = true
	mat.emission = Color(0.18, 0.78, 1.0, 1.0)
	mat.emission_energy_multiplier = 2.1
	torus.material = mat
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.08, 0.0)
	vfx_root.add_child(ring)

	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = strike_radius * 0.78
	cyl.bottom_radius = strike_radius * 0.78
	cyl.height = 0.02
	cyl.radial_segments = 24
	var dmat := StandardMaterial3D.new()
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.albedo_color = Color(0.16, 0.65, 1.0, 0.14)
	dmat.emission_enabled = true
	dmat.emission = Color(0.12, 0.65, 1.0, 1.0)
	dmat.emission_energy_multiplier = 0.9
	cyl.material = dmat
	disc.mesh = cyl
	disc.position = Vector3(0.0, 0.04, 0.0)
	vfx_root.add_child(disc)

	# Branching jagged lightning bolts
	var arc_mesh := ImmediateMesh.new()
	var arc_mat := StandardMaterial3D.new()
	arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arc_mat.albedo_color = Color(0.5, 0.95, 1.0, 1.0)
	arc_mesh.surface_begin(Mesh.PRIMITIVE_LINES, arc_mat)

	var targets: Array[Vector3] = []
	targets.assign(hit_positions)
	if targets.is_empty():
		for k in range(6):
			var ang := float(k) * TAU / 6.0
			targets.append(center + Vector3(cos(ang) * 4.5, -0.5, sin(ang) * 4.5))

	for end_world: Vector3 in targets:
		var local_start := Vector3(0.0, 1.1, 0.0)
		var local_end: Vector3 = end_world - hero.global_position
		var segs := 6
		var prev := local_start
		for s in range(1, segs + 1):
			var t := float(s) / float(segs)
			var pt := local_start.lerp(local_end, t)
			if s < segs:
				pt += Vector3(randf_range(-0.35, 0.35), randf_range(-0.25, 0.45), randf_range(-0.35, 0.35))
			arc_mesh.surface_add_vertex(prev)
			arc_mesh.surface_add_vertex(pt)
			prev = pt
	arc_mesh.surface_end()

	var bolts := MeshInstance3D.new()
	bolts.mesh = arc_mesh
	vfx_root.add_child(bolts)

	var sparks := CPUParticles3D.new()
	sparks.position = Vector3(0.0, 1.0, 0.0)
	sparks.one_shot = true
	sparks.explosiveness = 0.9
	sparks.amount = 24
	sparks.lifetime = 0.45
	var smesh := BoxMesh.new()
	smesh.size = Vector3(0.07, 0.22, 0.07)
	smesh.material = mat
	sparks.mesh = smesh
	sparks.spread = 180.0
	sparks.initial_velocity_min = 4.0
	sparks.initial_velocity_max = 9.0
	sparks.gravity = Vector3(0.0, -5.0, 0.0)
	vfx_root.add_child(sparks)
	sparks.emitting = true

	var t := Timer.new()
	t.wait_time = 0.55
	t.one_shot = true
	t.autostart = true
	vfx_root.add_child(t)
	t.timeout.connect(vfx_root.queue_free)
