extends Node3D
## Controller for the GALAXYX: INFINITY CITY Step 1 3D test arena.
## Gently animates the central energy beacon and orbits the preview camera.

@export var beacon_spin_speed: float = 1.2
@export var camera_orbit_speed: float = 0.18
@export var camera_distance: float = 20.0
@export var camera_height: float = 8.5

@onready var energy_core: Node3D = $ArenaGeometry/CentralPlatform/EnergyCore
@onready var arena_camera: Camera3D = $ArenaCamera

var _orbit_angle: float = 0.45


func _ready() -> void:
	print("GALAXYX: INFINITY CITY - Step 1 3D Test Arena ready!")
	_update_camera_transform()


func _process(delta: float) -> void:
	if energy_core:
		energy_core.rotate_y(beacon_spin_speed * delta)
		energy_core.position.y = 2.4 + sin(Time.get_ticks_msec() * 0.003) * 0.2

	_orbit_angle += camera_orbit_speed * delta
	_update_camera_transform()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()


func _update_camera_transform() -> void:
	if not arena_camera:
		return
	var cam_pos := Vector3(
		sin(_orbit_angle) * camera_distance,
		camera_height,
		cos(_orbit_angle) * camera_distance
	)
	arena_camera.position = cam_pos
	arena_camera.look_at(Vector3(0.0, 2.0, 0.0), Vector3.UP)
