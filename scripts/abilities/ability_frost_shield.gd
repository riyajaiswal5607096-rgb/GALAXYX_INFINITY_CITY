class_name AbilityFrostShield
extends HeroAbility
## Frost Guardian's Frost Shield: projects a crystalline ice barrier that
## reduces incoming damage for a temporary duration.

@export var duration: float = 4.5
@export var damage_reduction_amount: float = 0.65

var _active_timer: float = 0.0
var _shield_dome: MeshInstance3D = null
var _frost_particles: CPUParticles3D = null


func _init() -> void:
	ability_name = "Frost Shield"
	cooldown = 6.0
	sfx_path = "res://assets/audio/frost_shield.wav"


func _process(delta: float) -> void:
	super._process(delta)
	if _active_timer > 0.0:
		_active_timer -= delta
		if _shield_dome:
			_shield_dome.rotate_y(1.2 * delta)
		if _active_timer <= 0.0:
			_deactivate_shield()


func _exit_tree() -> void:
	_deactivate_shield()


func is_shield_active() -> bool:
	return _active_timer > 0.0


func _execute() -> void:
	_active_timer = duration + float(_ability_mods.get("duration_bonus", 0.0))
	hero.set_damage_reduction(damage_reduction_amount)
	state_badge_changed.emit("FROST SHIELD ACTIVE (-65% DMG)", true)
	_ensure_shield_vfx()


func _ensure_shield_vfx() -> void:
	if not _shield_dome:
		_shield_dome = MeshInstance3D.new()
		var smesh := SphereMesh.new()
		smesh.radius = 1.15
		smesh.height = 2.2
		smesh.radial_segments = 16
		smesh.rings = 8
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(0.45, 0.94, 1.0, 0.17)
		mat.emission_enabled = true
		mat.emission = Color(0.3, 0.9, 1.0, 1.0)
		mat.emission_energy_multiplier = 1.15
		mat.roughness = 0.15
		smesh.material = mat
		_shield_dome.mesh = smesh
		_shield_dome.position = Vector3(0.0, 0.95, 0.0)
		hero.add_child(_shield_dome)

	if not _frost_particles:
		_frost_particles = CPUParticles3D.new()
		_frost_particles.position = Vector3(0.0, 1.0, 0.0)
		_frost_particles.amount = 18
		_frost_particles.lifetime = 0.85
		var pmesh := BoxMesh.new()
		pmesh.size = Vector3(0.07, 0.07, 0.07)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.65, 0.98, 1.0, 1.0)
		pmat.emission_enabled = true
		pmat.emission = Color(0.4, 0.95, 1.0, 1.0)
		pmat.emission_energy_multiplier = 2.0
		pmesh.material = pmat
		_frost_particles.mesh = pmesh
		_frost_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_frost_particles.emission_sphere_radius = 1.05
		_frost_particles.gravity = Vector3(0.0, -0.4, 0.0)
		_frost_particles.initial_velocity_min = 0.2
		_frost_particles.initial_velocity_max = 0.6
		hero.add_child(_frost_particles)

	_shield_dome.visible = true
	_frost_particles.emitting = true


func _deactivate_shield() -> void:
	_active_timer = 0.0
	if hero and is_instance_valid(hero):
		hero.set_damage_reduction(0.0)
	if _shield_dome and is_instance_valid(_shield_dome):
		_shield_dome.visible = false
	if _frost_particles and is_instance_valid(_frost_particles):
		_frost_particles.emitting = false
	state_badge_changed.emit("", false)
