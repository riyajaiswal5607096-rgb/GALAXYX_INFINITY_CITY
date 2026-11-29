extends CharacterBody3D
## Playable futuristic superhero character ("Nova") with GTA-style
## camera-relative movement, smooth facing rotation, sprinting, jumping,
## gravity, and a collision-protected third-person SpringArm3D camera.

signal mouse_capture_changed(captured: bool)

@export_group("Movement")
@export var walk_speed: float = 6.0
@export var sprint_speed: float = 10.5
@export var ground_acceleration: float = 14.0
@export var air_acceleration: float = 5.0
@export var turn_speed: float = 12.0
@export var jump_velocity: float = 9.0
@export var gravity: float = 20.0

@export_group("Camera")
@export var mouse_sensitivity: float = 0.0025
@export var min_pitch_deg: float = -65.0
@export var max_pitch_deg: float = 40.0
@export var camera_distance: float = 4.4
@export var sprint_fov_boost: float = 6.0
@export var base_fov: float = 68.0

@onready var visual_root: Node3D = $VisualRoot
@onready var left_leg: Node3D = $VisualRoot/LeftLegPivot
@onready var right_leg: Node3D = $VisualRoot/RightLegPivot
@onready var left_arm: Node3D = $VisualRoot/LeftArmPivot
@onready var right_arm: Node3D = $VisualRoot/RightArmPivot
@onready var torso: Node3D = $VisualRoot/Torso
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var player_camera: Camera3D = $CameraPivot/SpringArm3D/PlayerCamera

var _stride_phase: float = 0.0
var _is_sprinting: bool = false
var _spawn_position: Vector3 = Vector3.ZERO


func _ready() -> void:
	_spawn_position = global_position
	if spring_arm:
		spring_arm.spring_length = camera_distance
		spring_arm.add_excluded_object(get_rid())
	if player_camera:
		player_camera.fov = base_fov
		player_camera.current = true
	if DisplayServer.get_name() != "headless":
		set_mouse_captured(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_camera_by(event.relative)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			set_mouse_captured(true)


func _physics_process(delta: float) -> void:
	apply_gravity(delta)
	handle_jump()
	handle_movement(delta)
	move_and_slide()
	if global_position.y < -15.0:
		global_position = _spawn_position + Vector3(0.0, 1.0, 0.0)
		velocity = Vector3.ZERO
	_update_procedural_animation(delta)
	_update_camera_fov(delta)


func set_mouse_captured(captured: bool) -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE)
	mouse_capture_changed.emit(captured)


func rotate_camera_by(relative: Vector2) -> void:
	if not camera_pivot:
		return
	camera_pivot.rotate_y(-relative.x * mouse_sensitivity)
	var new_pitch := camera_pivot.rotation.x - relative.y * mouse_sensitivity
	camera_pivot.rotation.x = clamp(
		new_pitch,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)


func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0


func handle_jump() -> void:
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity


func handle_movement(delta: float) -> void:
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var move_dir := _get_camera_relative_direction(input_vec)
	_is_sprinting = Input.is_action_pressed("sprint") and move_dir.length_squared() > 0.01

	var target_speed := sprint_speed if _is_sprinting else walk_speed
	var target_vel := Vector2(move_dir.x, move_dir.z) * target_speed
	var current_vel := Vector2(velocity.x, velocity.z)
	var accel := ground_acceleration if is_on_floor() else air_acceleration
	var max_step := accel * walk_speed * 0.5 * delta
	var next_vel := current_vel.move_toward(target_vel, max_step)

	velocity.x = next_vel.x
	velocity.z = next_vel.y

	if move_dir.length_squared() > 0.001 and visual_root:
		var target_yaw := atan2(-move_dir.x, -move_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clamp(turn_speed * delta, 0.0, 1.0))


func _get_camera_relative_direction(input_vec: Vector2) -> Vector3:
	if input_vec.length_squared() < 0.0001:
		return Vector3.ZERO
	var cam_basis := camera_pivot.global_transform.basis if camera_pivot else global_transform.basis
	var forward := -cam_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := cam_basis.x
	right.y = 0.0
	right = right.normalized()
	var dir := (right * input_vec.x) + (forward * -input_vec.y)
	return dir.normalized()


func _update_procedural_animation(delta: float) -> void:
	if not visual_root:
		return
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor():
		# Airborne hero pose
		if left_leg and right_leg:
			left_leg.rotation.x = lerp(left_leg.rotation.x, 0.35, 10.0 * delta)
			right_leg.rotation.x = lerp(right_leg.rotation.x, -0.25, 10.0 * delta)
		if left_arm and right_arm:
			left_arm.rotation.x = lerp(left_arm.rotation.x, -0.5, 10.0 * delta)
			right_arm.rotation.x = lerp(right_arm.rotation.x, -0.5, 10.0 * delta)
		return

	if horiz_speed > 0.35:
		var cycle_rate := 13.0 if _is_sprinting else 8.5
		_stride_phase += delta * cycle_rate * clamp(horiz_speed / walk_speed, 0.5, 1.6)
		var swing := sin(_stride_phase) * (0.65 if _is_sprinting else 0.45)
		if left_leg and right_leg:
			left_leg.rotation.x = swing
			right_leg.rotation.x = -swing
		if left_arm and right_arm:
			left_arm.rotation.x = -swing * 0.75
			right_arm.rotation.x = swing * 0.75
		if torso:
			torso.rotation.x = lerp(torso.rotation.x, -0.14 if _is_sprinting else -0.05, 8.0 * delta)
	else:
		_stride_phase = 0.0
		if left_leg and right_leg:
			left_leg.rotation.x = lerp(left_leg.rotation.x, 0.0, 10.0 * delta)
			right_leg.rotation.x = lerp(right_leg.rotation.x, 0.0, 10.0 * delta)
		if left_arm and right_arm:
			left_arm.rotation.x = lerp(left_arm.rotation.x, 0.0, 10.0 * delta)
			right_arm.rotation.x = lerp(right_arm.rotation.x, 0.0, 10.0 * delta)
		if torso:
			torso.rotation.x = lerp(torso.rotation.x, 0.0, 8.0 * delta)


func _update_camera_fov(delta: float) -> void:
	if not player_camera:
		return
	var target_fov := base_fov + (sprint_fov_boost if _is_sprinting else 0.0)
	player_camera.fov = lerp(player_camera.fov, target_fov, 8.0 * delta)
