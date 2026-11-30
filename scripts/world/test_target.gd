class_name TestTarget
extends StaticBody3D
## Interactive arena target dummy for testing projectile and AoE superhero abilities.

signal damaged(amount: int, remaining_hp: int, source: String)

@export var max_hp: int = 100
@export var target_label: String = "TRAINING TARGET"

var current_hp: int = 100
var _flash_timer: float = 0.0
var _respawn_timer: float = 0.0
var _last_hit_text: String = ""

@onready var body_mesh: MeshInstance3D = $BodyMesh
@onready var core_mesh: MeshInstance3D = $CoreMesh
@onready var status_label: Label3D = $StatusLabel


func _ready() -> void:
	add_to_group("damageable_targets")
	collision_layer = 4
	collision_mask = 0
	current_hp = max_hp
	_refresh_label()


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_set_hit_flash(false)
	if _respawn_timer > 0.0:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			current_hp = max_hp
			_last_hit_text = ""
			if core_mesh:
				core_mesh.visible = true
			_refresh_label()


func take_damage(amount: int, source: String = "Power") -> void:
	if current_hp <= 0:
		return
	current_hp = maxi(0, current_hp - amount)
	_last_hit_text = "%s: -%d" % [source, amount]
	_flash_timer = 0.18
	_set_hit_flash(true)
	if current_hp == 0:
		_respawn_timer = 2.8
		if core_mesh:
			core_mesh.visible = false
	_refresh_label()
	damaged.emit(amount, current_hp, source)


func _set_hit_flash(active: bool) -> void:
	if not body_mesh or not body_mesh.material_override:
		return
	var mat := body_mesh.material_override as StandardMaterial3D
	if mat:
		mat.emission_enabled = active
		mat.emission = Color(1.0, 0.35, 0.2, 1.0)
		mat.emission_energy_multiplier = 1.5 if active else 0.0


func _refresh_label() -> void:
	if not status_label:
		return
	if current_hp <= 0:
		status_label.text = "%s\nDEFEATED (RESETTING)" % target_label
		status_label.modulate = Color(1.0, 0.35, 0.55, 1.0)
	else:
		var suffix := ("\n" + _last_hit_text) if not _last_hit_text.is_empty() else ""
		status_label.text = "%s\nHP: %d / %d%s" % [target_label, current_hp, max_hp, suffix]
		status_label.modulate = Color(0.2, 0.95, 1.0, 1.0)
