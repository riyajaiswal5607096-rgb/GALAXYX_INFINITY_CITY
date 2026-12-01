class_name PowerUpPickup
extends Area3D
## Collectible temporary power-up orb dropped in Infinity City & Survival Arena.
## Grants Health Restoration, Energy Boost, Damage Boost, Temp Shield, or Speed Boost
## with clear 3D feedback, sound cue, non-stacking duration refresh, and expiry cleanup.

signal picked_up(powerup_type: int, hero: HeroCharacter)

enum PowerUpType {
	HEALTH_RESTORE,
	ENERGY_BOOST,
	DAMAGE_BOOST,
	TEMP_SHIELD,
	SPEED_BOOST,
}

const CONFIGS := {
	PowerUpType.HEALTH_RESTORE: {"name": "HEALTH +35", "color": Color(0.18, 0.96, 0.56), "duration": 0.0},
	PowerUpType.ENERGY_BOOST: {"name": "ENERGY BOOST", "color": Color(0.18, 0.92, 1.0), "duration": 10.0},
	PowerUpType.DAMAGE_BOOST: {"name": "DAMAGE BOOST", "color": Color(1.0, 0.68, 0.16), "duration": 10.0},
	PowerUpType.TEMP_SHIELD: {"name": "SHIELD BOOST", "color": Color(0.32, 0.62, 1.0), "duration": 10.0},
	PowerUpType.SPEED_BOOST: {"name": "SPEED BOOST", "color": Color(1.0, 0.28, 0.78), "duration": 10.0},
}

@export var powerup_type: int = PowerUpType.HEALTH_RESTORE
@export var lifetime_sec: float = 35.0

var _collected: bool = false
var _age: float = 0.0
var _orb_mesh: MeshInstance3D = null
var _ring_mesh: MeshInstance3D = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 | 8
	monitoring = true
	body_entered.connect(_on_body_entered)
	_build_visuals()


func _process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	if lifetime_sec > 0.0 and _age >= lifetime_sec:
		queue_free()
		return
	if _orb_mesh:
		_orb_mesh.rotate_y(2.4 * delta)
		_orb_mesh.position.y = 0.85 + sin(float(Time.get_ticks_msec()) * 0.005) * 0.14
	if _ring_mesh:
		_ring_mesh.rotate_y(-1.8 * delta)


func _on_body_entered(body: Node) -> void:
	if _collected:
		return
	if body is HeroCharacter and not (body as HeroCharacter).is_dead:
		collect_by(body as HeroCharacter)


func collect_by(hero: HeroCharacter) -> void:
	if _collected or not hero:
		return
	_collected = true
	set_deferred("monitoring", false)
	var cfg: Dictionary = CONFIGS.get(powerup_type, CONFIGS[PowerUpType.HEALTH_RESTORE])
	hero.apply_powerup(powerup_type, float(cfg["duration"]))
	picked_up.emit(powerup_type, hero)
	queue_free()


func _build_visuals() -> void:
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 1.25
	cs.shape = sp
	cs.position = Vector3(0.0, 0.85, 0.0)
	add_child(cs)

	var cfg: Dictionary = CONFIGS.get(powerup_type, CONFIGS[PowerUpType.HEALTH_RESTORE])
	var col: Color = cfg["color"] as Color

	_orb_mesh = MeshInstance3D.new()
	_orb_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.46, 0.46)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.6
	mat.roughness = 0.2
	bm.material = mat
	_orb_mesh.mesh = bm
	_orb_mesh.rotation = Vector3(0.5, 0.4, 0.6)
	_orb_mesh.position = Vector3(0.0, 0.85, 0.0)
	add_child(_orb_mesh)

	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tm := TorusMesh.new()
	tm.inner_radius = 0.56
	tm.outer_radius = 0.68
	tm.rings = 16
	tm.ring_segments = 6
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = col
	tm.material = rmat
	_ring_mesh.mesh = tm
	_ring_mesh.position = Vector3(0.0, 0.12, 0.0)
	add_child(_ring_mesh)

	var lbl := Label3D.new()
	lbl.text = String(cfg["name"])
	lbl.position = Vector3(0.0, 1.55, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 28
	lbl.modulate = col
	add_child(lbl)
