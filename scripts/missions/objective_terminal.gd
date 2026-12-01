class_name ObjectiveTerminal
extends Area3D
## Interactive power/security/portal terminal used in Story Campaign missions.
## Activates smoothly when a Hero steps onto the terminal pad or presses E.

signal activated(terminal_id: String)

@export var terminal_id: String = "term_1"
@export var prompt_text: String = "ACTIVATE POWER TERMINAL"
@export var active_color: Color = Color(0.18, 0.96, 0.65, 1.0)
@export var idle_color: Color = Color(1.0, 0.68, 0.18, 1.0)

var is_activated: bool = false
var _ring_mesh: MeshInstance3D = null
var _label: Label3D = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	body_entered.connect(_on_body_entered)
	_build_visuals()


func _on_body_entered(body: Node) -> void:
	if is_activated:
		return
	if body is HeroCharacter and not (body as HeroCharacter).is_dead:
		activate_terminal()


func activate_terminal() -> void:
	if is_activated:
		return
	is_activated = true
	set_deferred("monitoring", false)
	if _ring_mesh and _ring_mesh.mesh:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = active_color
		_ring_mesh.material_override = mat
	if _label:
		_label.text = "[ACTIVATED]"
		_label.modulate = active_color
	activated.emit(terminal_id)


func _build_visuals() -> void:
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 2.0
	cyl.height = 2.2
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.0, 0.0)
	add_child(cs)

	var post := MeshInstance3D.new()
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 1.25, 0.6)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.14, 0.18, 0.25, 1.0)
	bmat.metallic = 0.7
	bm.material = bmat
	post.mesh = bm
	post.position = Vector3(0.0, 0.625, 0.0)
	add_child(post)

	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tm := TorusMesh.new()
	tm.inner_radius = 1.55
	tm.outer_radius = 1.85
	tm.rings = 20
	tm.ring_segments = 6
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = idle_color
	tm.material = rmat
	_ring_mesh.mesh = tm
	_ring_mesh.position = Vector3(0.0, 0.08, 0.0)
	add_child(_ring_mesh)

	_label = Label3D.new()
	_label.text = prompt_text
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = idle_color
	_label.font_size = 34
	_label.outline_size = 8
	_label.position = Vector3(0.0, 2.0, 0.0)
	add_child(_label)
