class_name AbilityShadowCloak
extends HeroAbility
## Shadow X's Shadow Cloak: temporarily turns the character visually semi-transparent
## with shadow mist particles, then restores normal opaque appearance.

@export var duration: float = 4.0
@export var cloak_alpha: float = 0.24

var _active_timer: float = 0.0


func _init() -> void:
	ability_name = "Shadow Cloak"
	cooldown = 6.5
	sfx_path = "res://assets/audio/shadow_cloak.wav"


func _process(delta: float) -> void:
	super._process(delta)
	if _active_timer > 0.0:
		_active_timer -= delta
		if _active_timer <= 0.0:
			_deactivate_cloak()


func _exit_tree() -> void:
	_deactivate_cloak(false)


func is_cloak_active() -> bool:
	return _active_timer > 0.0


func _execute() -> void:
	_active_timer = duration + float(_ability_mods.get("duration_bonus", 0.0))
	hero.set_stealth_cloak(true, cloak_alpha)
	state_badge_changed.emit("SHADOW CLOAK ACTIVE (STEALTH)", true)
	_spawn_shadow_mist()


func _deactivate_cloak(spawn_vfx: bool = true) -> void:
	if _active_timer <= 0.0 and (not hero or not hero.is_cloaked):
		return
	_active_timer = 0.0
	if hero and is_instance_valid(hero):
		hero.set_stealth_cloak(false)
		if spawn_vfx:
			_spawn_shadow_mist()
	state_badge_changed.emit("", false)


func _spawn_shadow_mist() -> void:
	if not hero or not is_instance_valid(hero) or not hero.is_inside_tree():
		return
	var parent := hero.get_parent()
	if not parent or parent.is_queued_for_deletion():
		return
	var mist := CPUParticles3D.new()
	mist.one_shot = true
	mist.explosiveness = 0.85
	mist.amount = 20
	mist.lifetime = 0.55
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.1
	pmesh.height = 0.2
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.52, 0.18, 0.95, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(0.62, 0.22, 1.0, 1.0)
	mat.emission_energy_multiplier = 2.0
	pmesh.material = mat
	mist.mesh = pmesh
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	mist.emission_sphere_radius = 0.55
	mist.spread = 180.0
	mist.initial_velocity_min = 0.8
	mist.initial_velocity_max = 2.2
	mist.gravity = Vector3(0.0, 0.6, 0.0)
	hero.get_parent().add_child(mist)
	mist.global_position = hero.global_position + Vector3(0.0, 0.95, 0.0)
	mist.emitting = true
	var t := Timer.new()
	t.wait_time = 0.8
	t.one_shot = true
	t.autostart = true
	mist.add_child(t)
	t.timeout.connect(mist.queue_free)
