extends CharacterBody3D
## Playable futuristic superhero character ("HeroNova") with GTA-style
## camera-relative movement, smooth facing rotation, sprinting, jumping,
## gravity, collision-protected third-person SpringArm3D camera, and a
## skeletal AnimationTree state machine (Idle, Walk, Run, Jump, Land).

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
@onready var hero_model: Node3D = $VisualRoot/HeroModel
@onready var anim_player: AnimationPlayer = $VisualRoot/HeroModel/AnimationPlayer
@onready var animation_tree: AnimationTree = $VisualRoot/AnimationTree
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var player_camera: Camera3D = $CameraPivot/SpringArm3D/PlayerCamera

var _is_sprinting: bool = false
var _spawn_position: Vector3 = Vector3.ZERO
var _state_playback: AnimationNodeStateMachinePlayback
var _locomotion_blend: float = 0.0
var _was_on_floor: bool = true
var _airborne_time: float = 0.0
var _jump_start_timer: float = 0.0
var _landing_timer: float = 0.0
var _just_jumped: bool = false


func _ready() -> void:
	_spawn_position = global_position
	if spring_arm:
		spring_arm.spring_length = camera_distance
		spring_arm.add_excluded_object(get_rid())
	if player_camera:
		player_camera.fov = base_fov
		player_camera.current = true
	_setup_animation_tree()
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
	_update_skeletal_animation(delta)
	_update_camera_fov(delta)
	_was_on_floor = is_on_floor()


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
		_just_jumped = true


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


func get_current_anim_state() -> String:
	if not _state_playback:
		return ""
	return String(_state_playback.get_current_node())


func get_locomotion_blend() -> float:
	return _locomotion_blend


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


func _setup_animation_tree() -> void:
	if not animation_tree or not anim_player or not hero_model:
		return

	var state_machine := AnimationNodeStateMachine.new()

	# Ground locomotion BlendTree: BlendSpace1D (Idle -> Walk -> Jog_Fwd -> Sprint) + TimeScale
	var loco_tree := AnimationNodeBlendTree.new()
	var loco_blend := AnimationNodeBlendSpace1D.new()
	loco_blend.min_space = 0.0
	loco_blend.max_space = 1.0
	loco_blend.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_INTERPOLATED

	var anim_idle := AnimationNodeAnimation.new()
	anim_idle.animation = &"Idle"
	var anim_walk := AnimationNodeAnimation.new()
	anim_walk.animation = &"Walk"
	var anim_jog := AnimationNodeAnimation.new()
	anim_jog.animation = &"Jog_Fwd"
	var anim_sprint := AnimationNodeAnimation.new()
	anim_sprint.animation = &"Sprint"

	loco_blend.add_blend_point(anim_idle, 0.0, -1, &"idle")
	loco_blend.add_blend_point(anim_walk, 0.35, -1, &"walk")
	loco_blend.add_blend_point(anim_jog, 0.65, -1, &"jog")
	loco_blend.add_blend_point(anim_sprint, 1.0, -1, &"sprint")

	var loco_speed := AnimationNodeTimeScale.new()
	loco_tree.add_node(&"blend", loco_blend, Vector2(0, 0))
	loco_tree.add_node(&"speed", loco_speed, Vector2(220, 0))
	loco_tree.connect_node(&"speed", 0, &"blend")
	loco_tree.connect_node(&"output", 0, &"speed")

	state_machine.add_node(&"Locomotion", loco_tree, Vector2(160, 120))
	state_machine.add_node(&"JumpStart", _make_scaled_anim_node(&"Jump_Start", 1.75), Vector2(400, 20))
	state_machine.add_node(&"JumpLoop", _make_scaled_anim_node(&"Jump", 1.0), Vector2(620, 120))
	state_machine.add_node(&"JumpLand", _make_scaled_anim_node(&"Jump_Land", 1.65), Vector2(400, 220))

	_add_xfade_transition(state_machine, &"Start", &"Locomotion", 0.0, true)
	_add_xfade_transition(state_machine, &"Locomotion", &"JumpStart", 0.08)
	_add_xfade_transition(state_machine, &"Locomotion", &"JumpLoop", 0.14)
	_add_xfade_transition(state_machine, &"JumpStart", &"JumpLoop", 0.14)
	_add_xfade_transition(state_machine, &"JumpStart", &"JumpLand", 0.08)
	_add_xfade_transition(state_machine, &"JumpLoop", &"JumpLand", 0.08)
	_add_xfade_transition(state_machine, &"JumpLand", &"Locomotion", 0.18)

	animation_tree.root_node = animation_tree.get_path_to(hero_model)
	animation_tree.anim_player = animation_tree.get_path_to(anim_player)
	animation_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	animation_tree.tree_root = state_machine
	animation_tree.active = true
	animation_tree.set("parameters/Locomotion/blend/blend_position", 0.0)
	animation_tree.set("parameters/Locomotion/speed/scale", 1.0)

	_state_playback = animation_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if _state_playback:
		_state_playback.start(&"Locomotion")


func _make_scaled_anim_node(anim_name: StringName, speed_scale: float) -> AnimationNodeBlendTree:
	var tree := AnimationNodeBlendTree.new()
	var anim := AnimationNodeAnimation.new()
	anim.animation = anim_name
	var scale := AnimationNodeTimeScale.new()
	tree.add_node(&"anim", anim, Vector2(0, 0))
	tree.add_node(&"scale", scale, Vector2(200, 0))
	tree.connect_node(&"scale", 0, &"anim")
	tree.connect_node(&"output", 0, &"scale")
	# Store default scale via tree; parameter path is parameters/<State>/scale/scale
	scale.set_meta("default_scale", speed_scale)
	return tree


func _add_xfade_transition(
	sm: AnimationNodeStateMachine,
	from_state: StringName,
	to_state: StringName,
	xfade: float,
	auto_adv: bool = false
) -> void:
	var tr := AnimationNodeStateMachineTransition.new()
	tr.xfade_time = xfade
	if auto_adv:
		tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(from_state, to_state, tr)


func _update_skeletal_animation(delta: float) -> void:
	if not animation_tree or not _state_playback:
		return

	# Ensure state time scales are applied once active
	animation_tree.set("parameters/JumpStart/scale/scale", 1.75)
	animation_tree.set("parameters/JumpLoop/scale/scale", 1.0)
	animation_tree.set("parameters/JumpLand/scale/scale", 1.65)

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var current_state := _state_playback.get_current_node()
	var on_floor := is_on_floor()

	if _just_jumped:
		_just_jumped = false
		_jump_start_timer = 0.24
		_landing_timer = 0.0
		_airborne_time = 0.0
		_state_playback.travel(&"JumpStart")
	elif not on_floor:
		_airborne_time += delta
		if _jump_start_timer > 0.0:
			_jump_start_timer -= delta
			if _jump_start_timer <= 0.0 or velocity.y <= 0.0:
				_jump_start_timer = 0.0
				_state_playback.travel(&"JumpLoop")
		elif _airborne_time > 0.08 and current_state != &"JumpLoop":
			_state_playback.travel(&"JumpLoop")
	else:
		if not _was_on_floor and _airborne_time >= 0.12:
			_landing_timer = 0.35
			_state_playback.travel(&"JumpLand")
		_airborne_time = 0.0
		_jump_start_timer = 0.0

		if _landing_timer > 0.0:
			_landing_timer -= delta
			var wants_move := horiz_speed > 1.2
			if _landing_timer <= 0.0 or (wants_move and _landing_timer <= 0.18):
				_landing_timer = 0.0
				_state_playback.travel(&"Locomotion")
		elif current_state != &"Locomotion":
			_state_playback.travel(&"Locomotion")

	# Continuous locomotion blend: Idle (0.0) -> Walk (0.35) -> Jog/Run (0.65) -> Sprint (1.0)
	var target_blend := 0.0
	if horiz_speed > 0.25:
		if horiz_speed <= walk_speed:
			target_blend = clampf(horiz_speed / walk_speed, 0.0, 1.0) * 0.65
		else:
			var sprint_t: float = clampf((horiz_speed - walk_speed) / maxf(sprint_speed - walk_speed, 0.01), 0.0, 1.0)
			target_blend = 0.65 + sprint_t * 0.35

	_locomotion_blend = lerpf(_locomotion_blend, target_blend, clampf(10.0 * delta, 0.0, 1.0))
	animation_tree.set("parameters/Locomotion/blend/blend_position", _locomotion_blend)
	var speed_mult := 1.0
	if _locomotion_blend > 0.2:
		speed_mult = lerpf(0.9, 1.12, _locomotion_blend)
	animation_tree.set("parameters/Locomotion/speed/scale", speed_mult)


func _update_camera_fov(delta: float) -> void:
	if not player_camera:
		return
	var target_fov := base_fov + (sprint_fov_boost if _is_sprinting else 0.0)
	player_camera.fov = lerp(player_camera.fov, target_fov, 8.0 * delta)
