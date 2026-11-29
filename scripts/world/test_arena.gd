extends Node3D
## Controller for the GALAXYX: INFINITY CITY 3D test arena.
## Animates the central energy beacon and manages mouse-lock / quit controls.

@export var beacon_spin_speed: float = 1.2

@onready var energy_core: Node3D = $ArenaGeometry/CentralPlatform/EnergyCore
@onready var hero: CharacterBody3D = get_node_or_null("HeroNova")
@onready var subtitle_label: Label = get_node_or_null("HUD/MarginContainer/VBoxContainer/SubtitleLabel")


func _ready() -> void:
	print("GALAXYX: INFINITY CITY - Step 2 Hero Test Arena ready!")
	if hero and hero.has_signal("mouse_capture_changed"):
		hero.mouse_capture_changed.connect(_on_mouse_capture_changed)
		_on_mouse_capture_changed(Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED)


func _process(delta: float) -> void:
	if energy_core:
		energy_core.rotate_y(beacon_spin_speed * delta)
		energy_core.position.y = 2.4 + sin(Time.get_ticks_msec() * 0.003) * 0.2


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and hero:
			hero.set_mouse_captured(false)
		else:
			get_tree().quit()


func _on_mouse_capture_changed(captured: bool) -> void:
	if not subtitle_label:
		return
	if captured:
		subtitle_label.text = "WASD: Move | Shift: Sprint | Space: Jump | Mouse: Camera | Esc: Free Mouse"
	else:
		subtitle_label.text = "Mouse Free - Click game window to lock camera | Press Esc again to Quit"
