class_name EnergyCrystal
extends Area3D
## Spinning collectible Energy Crystal for the Six-Crystal Story Campaign.

signal collected(crystal_index: int)

@export var crystal_index: int = 1
@export var crystal_color: Color = Color(0.1, 0.95, 1.0, 1.0)

var _collected: bool = false
var _mesh: MeshInstance3D = null
var _base_y: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2  # HeroCharacter
	monitoring = true
	body_entered.connect(_on_body_entered)
	_base_y = position.y
	_mesh = get_node_or_null("CrystalMesh") as MeshInstance3D
	_apply_color()


func _process(delta: float) -> void:
	if _collected or not _mesh:
		return
	_mesh.rotate_y(2.2 * delta)
	_mesh.position.y = 1.15 + sin(float(Time.get_ticks_msec()) * 0.004) * 0.18


func _on_body_entered(body: Node) -> void:
	if _collected:
		return
	if body is HeroCharacter and not (body as HeroCharacter).is_dead:
		collect_now()


func collect_now() -> void:
	if _collected:
		return
	_collected = true
	set_deferred("monitoring", false)
	_spawn_collect_burst()
	collected.emit(crystal_index)
	queue_free()


func _apply_color() -> void:
	var lbl := get_node_or_null("Label3D") as Label3D
	if lbl:
		lbl.text = "ENERGY CRYSTAL %d / 6" % crystal_index
		lbl.modulate = crystal_color
	if _mesh and _mesh.mesh:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = crystal_color
		mat.emission_enabled = true
		mat.emission = crystal_color
		mat.emission_energy_multiplier = 2.8
		mat.roughness = 0.15
		_mesh.material_override = mat


func _spawn_collect_burst() -> void:
	var world := get_parent()
	if not world or world.is_queued_for_deletion():
		return
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 24
	burst.lifetime = 0.55
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = crystal_color
	sm.material = mat
	burst.mesh = sm
	burst.spread = 180.0
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 7.5
	burst.gravity = Vector3(0.0, 2.0, 0.0)
	world.add_child(burst)
	burst.global_position = global_position + Vector3(0.0, 1.15, 0.0)
	burst.emitting = true
	var t := Timer.new()
	t.wait_time = 0.7
	t.one_shot = true
	t.autostart = true
	burst.add_child(t)
	t.timeout.connect(burst.queue_free)
