class_name HeroCharacter
extends CharacterBody3D
## Shared playable 3D superhero controller supporting all four GALAXYX heroes:
## GTA-style camera-relative movement, smooth facing, sprinting, jumping,
## gravity, collision-protected SpringArm3D camera, AnimationTree locomotion,
## suit customization, and modular special ability hooks.

signal mouse_capture_changed(captured: bool)
signal health_changed(current: int, maximum: int)
signal ability_cooldown_updated(remaining: float, total: float, ability_name: String)
signal died()
signal respawned()
signal powerups_updated(summary_text: String, active_map: Dictionary)

@export var hero_profile: HeroProfile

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

@export_group("Mode")
@export var preview_mode: bool = false
@export var player_index: int = 1
@export var pvp_target_mask: int = 1 | 4
@export var enemy_hero_group: String = ""
@export var external_input_only: bool = false
@export var is_pvp_match: bool = false

@onready var visual_root: Node3D = $VisualRoot
@onready var hero_model: Node3D = $VisualRoot/HeroModel
@onready var anim_player: AnimationPlayer = $VisualRoot/HeroModel/AnimationPlayer
@onready var hero_mesh: MeshInstance3D = $VisualRoot/HeroModel/Rig/Skeleton3D/HeroMesh
@onready var animation_tree: AnimationTree = $VisualRoot/AnimationTree
@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot")
@onready var spring_arm: SpringArm3D = get_node_or_null("CameraPivot/SpringArm3D")
@onready var player_camera: Camera3D = get_node_or_null("CameraPivot/SpringArm3D/PlayerCamera")

var max_health: int = 100
var current_health: int = 100
var damage_reduction: float = 0.0
var is_cloaked: bool = false
var is_dead: bool = false
var is_aiming: bool = false
var weapon_manager: WeaponManager = null

var _is_sprinting: bool = false
var _spawn_position: Vector3 = Vector3.ZERO
var _state_playback: AnimationNodeStateMachinePlayback
var _locomotion_blend: float = 0.0
var _was_on_floor: bool = true
var _airborne_time: float = 0.0
var _jump_start_timer: float = 0.0
var _landing_timer: float = 0.0
var _cast_timer: float = 0.0
var _just_jumped: bool = false

var _base_surface_materials: Array[Material] = []
var _variant_index: int = 0
var _preset_index: int = 0
var _ability_node: Node = null
var _sens_multiplier: float = 1.0
var _active_powerups: Dictionary = {}
var _powerup_halo: MeshInstance3D = null
var _spawn_protection_timer: float = 0.0
var _armor_rig: Node3D = null


func _ready() -> void:
	_spawn_position = global_position
	refresh_settings()
	_apply_profile_stats()
	_cache_base_materials()
	var skel := find_child("Skeleton3D", true, false) as Skeleton3D
	var hid: String = hero_profile.hero_id if hero_profile else "hero_nova"
	_armor_rig = HeroArmorBuilder.attach_armor(self, skel, hid)
	HeroArmorBuilder.apply_suit_colors(
		_armor_rig,
		hid,
		Color.WHITE,
		Color.WHITE,
		hero_profile.accent_color if hero_profile else Color.CYAN,
		hero_profile.secondary_color if hero_profile else Color.MAGENTA,
		0
	)
	_setup_animation_tree()

	if preview_mode:
		if player_camera:
			player_camera.current = false
		set_physics_process(true)
		return

	AbilityFactory.attach_ability(self)
	weapon_manager = WeaponManager.new()
	weapon_manager.name = "WeaponManager"
	weapon_manager.hero = self
	add_child(weapon_manager)

	if spring_arm:
		spring_arm.spring_length = camera_distance
		spring_arm.add_excluded_object(get_rid())
	if player_camera:
		player_camera.fov = base_fov
		player_camera.current = true
	if player_index == 1 and DisplayServer.get_name() != "headless":
		set_mouse_captured(true)


func refresh_settings() -> void:
	var cfg := SettingsManager.load_settings()
	_sens_multiplier = clampf(float(cfg.get("mouse_sensitivity", 1.0)), 0.3, 2.5)


func _unhandled_input(event: InputEvent) -> void:
	if external_input_only:
		return
	process_player_input(event)


func can_process_combat_input() -> bool:
	if preview_mode or is_dead or not is_inside_tree():
		return false
	if get_tree().paused:
		return false
	var sc := get_tree().current_scene
	if sc:
		for ov_name in ["StoryOverlay", "PauseMenu", "ResultOverlay", "DeathOverlay", "GameOverOverlay", "VictoryOverlay"]:
			var ov := sc.find_child(ov_name, true, false)
			if ov:
				if ov.has_node("PauseRoot") and ov.get_node("PauseRoot").visible:
					return false
				if ov.has_node("ResultRoot") and ov.get_node("ResultRoot").visible:
					return false
				if ov is CanvasItem and (ov as CanvasItem).visible:
					return false
	return true


func grant_spawn_protection(duration: float = 4.0) -> void:
	_spawn_protection_timer = maxf(_spawn_protection_timer, duration)


func is_spawn_protected() -> bool:
	return _spawn_protection_timer > 0.0


func process_player_input(event: InputEvent) -> void:
	if preview_mode or is_dead or not can_process_combat_input():
		return
	if player_index == 2:
		if event.is_action_pressed("p2_ability"):
			activate_ability()
		elif weapon_manager:
			weapon_manager.handle_input(event)
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_camera_by(event.relative)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
			set_mouse_captured(true)
		if weapon_manager:
			weapon_manager.handle_input(event)
	elif event.is_action_pressed("ability_cast"):
		activate_ability()
	elif weapon_manager:
		weapon_manager.handle_input(event)


func _physics_process(delta: float) -> void:
	if preview_mode:
		_update_preview_idle(delta)
		return
	if is_dead:
		velocity.x = lerpf(velocity.x, 0.0, clampf(8.0 * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(8.0 * delta, 0.0, 1.0))
		apply_gravity(delta)
		move_and_slide()
		return

	apply_gravity(delta)
	handle_jump()
	handle_movement(delta)
	move_and_slide()
	if is_aiming:
		face_camera_aim(delta * 14.0)
	if global_position.y < -15.0:
		global_position = _spawn_position + Vector3(0.0, 1.0, 0.0)
		velocity = Vector3.ZERO
	if _spawn_protection_timer > 0.0:
		_spawn_protection_timer = maxf(0.0, _spawn_protection_timer - delta)
	_update_powerups(delta)
	_update_skeletal_animation(delta)
	_update_camera_fov(delta)
	_was_on_floor = is_on_floor()


func _apply_profile_stats() -> void:
	if not hero_profile:
		return
	walk_speed = hero_profile.walk_speed
	sprint_speed = hero_profile.sprint_speed
	jump_velocity = hero_profile.jump_velocity
	max_health = hero_profile.max_health
	current_health = max_health
	health_changed.emit(current_health, max_health)


func _cache_base_materials() -> void:
	_base_surface_materials.clear()
	if not hero_mesh or not hero_mesh.mesh:
		return
	for i in range(hero_mesh.mesh.get_surface_count()):
		var mat := hero_mesh.get_surface_override_material(i)
		if not mat:
			mat = hero_mesh.mesh.surface_get_material(i)
		_base_surface_materials.append(mat.duplicate() if mat else null)


func apply_customization(variant_idx: int, preset_idx: int) -> void:
	_variant_index = variant_idx
	_preset_index = preset_idx
	var variant: Dictionary = {}
	if hero_profile and not hero_profile.suit_variants.is_empty():
		var clamped_idx: int = clampi(variant_idx, 0, hero_profile.suit_variants.size() - 1)
		variant = hero_profile.suit_variants[clamped_idx]
	apply_suit_dict(variant, preset_idx)


func apply_suit_dict(variant: Dictionary, preset_idx: int = 0) -> void:
	if not hero_mesh or _base_surface_materials.is_empty():
		return

	# Restore clean duplicated base materials first
	for i in range(_base_surface_materials.size()):
		if _base_surface_materials[i]:
			hero_mesh.set_surface_override_material(i, _base_surface_materials[i].duplicate())

	var suit_tint: Color = variant.get("suit_tint", Color.WHITE)
	var armor_tint: Color = variant.get("armor_tint", Color.WHITE)
	var accent_tint: Color = variant.get("accent_tint", hero_profile.accent_color if hero_profile else Color.CYAN)
	var secondary_tint: Color = variant.get("secondary_tint", hero_profile.secondary_color if hero_profile else Color.MAGENTA)
	var eff_preset: int = int(variant.get("preset_idx", preset_idx))

	# Surface 4: Boots, 5: Suit, 6: Armor, 7: Gloves, 8: Primary Accent, 9: Secondary Accent
	for surf_idx in [4, 5, 6, 7]:
		var mat := hero_mesh.get_surface_override_material(surf_idx) as StandardMaterial3D
		if mat:
			var tint := armor_tint if surf_idx == 6 else suit_tint
			mat.albedo_color = mat.albedo_color * tint
			if eff_preset == 1 and surf_idx == 6:
				# Recon Suit preset: darker matte tactical finish
				mat.metallic = maxf(0.15, mat.metallic * 0.45)
				mat.roughness = minf(0.85, mat.roughness + 0.22)

	var mat_pri := hero_mesh.get_surface_override_material(8) as StandardMaterial3D
	if mat_pri:
		mat_pri.albedo_color = accent_tint
		mat_pri.emission = accent_tint
		if eff_preset == 1:
			mat_pri.emission_energy_multiplier *= 0.65

	var mat_sec := hero_mesh.get_surface_override_material(9) as StandardMaterial3D
	if mat_sec:
		mat_sec.albedo_color = secondary_tint
		mat_sec.emission = secondary_tint
		if eff_preset == 1:
			mat_sec.emission_energy_multiplier *= 0.65

	var hid: String = hero_profile.hero_id if hero_profile else "hero_nova"
	HeroArmorBuilder.apply_suit_colors(_armor_rig, hid, suit_tint, armor_tint, accent_tint, secondary_tint, eff_preset)


func set_stealth_cloak(active: bool, alpha: float = 0.24) -> void:
	is_cloaked = active
	HeroArmorBuilder.set_cloak(_armor_rig, active, alpha)
	if not hero_mesh:
		return
	for i in range(_base_surface_materials.size()):
		var mat := hero_mesh.get_surface_override_material(i) as StandardMaterial3D
		if not mat:
			continue
		if active:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color.a = alpha
		else:
			if i == 2 or i == 3:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			else:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			mat.albedo_color.a = 1.0


func set_damage_reduction(amount: float) -> void:
	damage_reduction = clampf(amount, 0.0, 0.9)


func take_damage(raw_amount: int, _source: String = "") -> int:
	if is_dead:
		return 0
	var shield_red := 0.40 if _active_powerups.has(PowerUpPickup.PowerUpType.TEMP_SHIELD) else 0.0
	var effective_red := maxf(damage_reduction, shield_red)
	var final_dmg: int = maxi(1, int(round(float(raw_amount) * (1.0 - effective_red))))
	current_health = maxi(0, current_health - final_dmg)
	health_changed.emit(current_health, max_health)
	if current_health == 0 and not is_dead:
		_trigger_death()
	return final_dmg


func apply_powerup(ptype: int, duration: float = 10.0) -> void:
	if is_dead:
		return
	if ptype == PowerUpPickup.PowerUpType.HEALTH_RESTORE:
		current_health = mini(max_health, current_health + 35)
		health_changed.emit(current_health, max_health)
		powerups_updated.emit(get_powerups_summary(), _active_powerups)
		return
	if ptype == PowerUpPickup.PowerUpType.ENERGY_BOOST and _ability_node and _ability_node.has_method("reset_cooldown"):
		_ability_node.call("reset_cooldown")
	# Non-stacking: refresh duration cap cleanly instead of stacking effects
	_active_powerups[ptype] = clampf(duration, 1.0, 12.0)
	_refresh_powerup_halo()
	powerups_updated.emit(get_powerups_summary(), _active_powerups)


func get_damage_multiplier() -> float:
	return 1.35 if _active_powerups.has(PowerUpPickup.PowerUpType.DAMAGE_BOOST) else 1.0


func get_speed_multiplier() -> float:
	return 1.30 if _active_powerups.has(PowerUpPickup.PowerUpType.SPEED_BOOST) else 1.0


func get_cooldown_tick_multiplier() -> float:
	return 1.35 if _active_powerups.has(PowerUpPickup.PowerUpType.ENERGY_BOOST) else 1.0


func get_powerups_summary() -> String:
	var parts: Array[String] = []
	if _active_powerups.has(PowerUpPickup.PowerUpType.DAMAGE_BOOST):
		parts.append("DMG +35%% %.1fs" % float(_active_powerups[PowerUpPickup.PowerUpType.DAMAGE_BOOST]))
	if _active_powerups.has(PowerUpPickup.PowerUpType.TEMP_SHIELD):
		parts.append("SHIELD -40%% %.1fs" % float(_active_powerups[PowerUpPickup.PowerUpType.TEMP_SHIELD]))
	if _active_powerups.has(PowerUpPickup.PowerUpType.SPEED_BOOST):
		parts.append("SPEED +30%% %.1fs" % float(_active_powerups[PowerUpPickup.PowerUpType.SPEED_BOOST]))
	if _active_powerups.has(PowerUpPickup.PowerUpType.ENERGY_BOOST):
		parts.append("ENERGY %.1fs" % float(_active_powerups[PowerUpPickup.PowerUpType.ENERGY_BOOST]))
	return " | ".join(parts)


func _update_powerups(delta: float) -> void:
	if _active_powerups.is_empty():
		return
	var expired: Array[int] = []
	for k in _active_powerups.keys():
		var rem: float = float(_active_powerups[k]) - delta
		if rem <= 0.0:
			expired.append(int(k))
		else:
			_active_powerups[k] = rem
	for ek in expired:
		_active_powerups.erase(ek)
	_refresh_powerup_halo()
	powerups_updated.emit(get_powerups_summary(), _active_powerups)


func _refresh_powerup_halo() -> void:
	if _active_powerups.is_empty():
		if _powerup_halo:
			_powerup_halo.visible = false
		return
	if not _powerup_halo:
		_powerup_halo = MeshInstance3D.new()
		_powerup_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tm := TorusMesh.new()
		tm.inner_radius = 0.56
		tm.outer_radius = 0.64
		tm.rings = 16
		tm.ring_segments = 6
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.25, 0.95, 1.0, 0.78)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.material = mat
		_powerup_halo.mesh = tm
		_powerup_halo.position = Vector3(0.0, 0.08, 0.0)
		add_child(_powerup_halo)
	_powerup_halo.visible = true
	var col := Color(0.25, 0.95, 1.0, 0.78)
	if _active_powerups.has(PowerUpPickup.PowerUpType.DAMAGE_BOOST):
		col = Color(1.0, 0.68, 0.18, 0.82)
	elif _active_powerups.has(PowerUpPickup.PowerUpType.TEMP_SHIELD):
		col = Color(0.32, 0.62, 1.0, 0.82)
	elif _active_powerups.has(PowerUpPickup.PowerUpType.SPEED_BOOST):
		col = Color(1.0, 0.28, 0.78, 0.82)
	var m := (_powerup_halo.mesh as TorusMesh).material as StandardMaterial3D
	if m:
		m.albedo_color = col


func _trigger_death() -> void:
	is_dead = true
	is_aiming = false
	velocity = Vector3.ZERO
	if visual_root:
		visual_root.rotation.x = -PI * 0.42
		visual_root.position.y = 0.22
	if player_index == 1:
		set_mouse_captured(false)
	died.emit()


func respawn_at(pos: Vector3) -> void:
	is_dead = false
	is_aiming = false
	damage_reduction = 0.0
	_active_powerups.clear()
	_refresh_powerup_halo()
	powerups_updated.emit("", _active_powerups)
	if is_cloaked:
		set_stealth_cloak(false)
	current_health = max_health
	velocity = Vector3.ZERO
	global_position = pos
	if visual_root:
		visual_root.rotation.x = 0.0
		visual_root.position.y = 0.0
	if weapon_manager:
		weapon_manager.reset_all_ammo()
	health_changed.emit(current_health, max_health)
	if _state_playback:
		_state_playback.travel(&"Locomotion")
	respawned.emit()


func face_camera_aim(weight: float = 1.0) -> void:
	if not visual_root or not camera_pivot:
		return
	var target_yaw := camera_pivot.rotation.y
	if weight >= 0.99:
		visual_root.rotation.y = target_yaw
	else:
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(weight, 0.0, 1.0))


func register_ability(ability: Node) -> void:
	_ability_node = ability


func activate_ability() -> bool:
	if preview_mode or is_dead or not _ability_node:
		return false
	if _ability_node.has_method("try_activate"):
		var activated: bool = _ability_node.call("try_activate")
		if activated:
			trigger_ability_animation()
		return activated
	return false


func trigger_ability_animation() -> void:
	if not _state_playback or not anim_player:
		return
	_cast_timer = 0.35
	_state_playback.travel(&"AbilityCast")


func set_mouse_captured(captured: bool) -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE)
	mouse_capture_changed.emit(captured)


func rotate_camera_by(relative: Vector2) -> void:
	if not camera_pivot:
		return
	var sens := mouse_sensitivity * _sens_multiplier
	camera_pivot.rotate_y(-relative.x * sens)
	var new_pitch: float = camera_pivot.rotation.x - relative.y * sens
	camera_pivot.rotation.x = clampf(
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
	var jump_act := "p2_jump" if player_index == 2 else "jump"
	if Input.is_action_just_pressed(jump_act) and is_on_floor():
		velocity.y = jump_velocity
		_just_jumped = true


func handle_movement(delta: float) -> void:
	var input_vec: Vector2
	var sprint_pressed: bool
	if player_index == 2:
		var turn_axis := Input.get_axis("p2_turn_left", "p2_turn_right")
		var pitch_axis := 0.0
		if Input.get_connected_joypads().size() > 0:
			var raw_ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
			if absf(raw_ry) > 0.2:
				pitch_axis = raw_ry
		if absf(turn_axis) > 0.01 or absf(pitch_axis) > 0.01:
			rotate_camera_by(Vector2(turn_axis * 720.0 * delta, pitch_axis * 480.0 * delta))
		input_vec = Input.get_vector("p2_move_left", "p2_move_right", "p2_move_forward", "p2_move_backward")
		sprint_pressed = Input.is_action_pressed("p2_sprint")
	else:
		input_vec = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
		sprint_pressed = Input.is_action_pressed("sprint")

	var move_dir := _get_camera_relative_direction(input_vec)
	_is_sprinting = sprint_pressed and move_dir.length_squared() > 0.01

	var spd_mult := get_speed_multiplier()
	var target_speed := (sprint_speed if _is_sprinting else walk_speed) * spd_mult
	var target_vel := Vector2(move_dir.x, move_dir.z) * target_speed
	var current_vel := Vector2(velocity.x, velocity.z)
	var accel := ground_acceleration if is_on_floor() else air_acceleration
	var max_step := accel * walk_speed * 0.5 * delta
	var next_vel := current_vel.move_toward(target_vel, max_step)

	velocity.x = next_vel.x
	velocity.z = next_vel.y

	if move_dir.length_squared() > 0.001 and visual_root:
		var target_yaw := atan2(-move_dir.x, -move_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))


func get_current_anim_state() -> String:
	if not _state_playback:
		return ""
	return String(_state_playback.get_current_node())


func get_locomotion_blend() -> float:
	return _locomotion_blend


func get_facing_forward() -> Vector3:
	if visual_root:
		return (-visual_root.global_transform.basis.z).normalized()
	return (-global_transform.basis.z).normalized()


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
	state_machine.add_node(&"JumpStart", _make_scaled_anim_node(&"Jump_Start"), Vector2(400, 20))
	state_machine.add_node(&"JumpLoop", _make_scaled_anim_node(&"Jump"), Vector2(620, 120))
	state_machine.add_node(&"JumpLand", _make_scaled_anim_node(&"Jump_Land"), Vector2(400, 220))

	var cast_anim: StringName = &"Spell_Simple_Shoot" if anim_player.has_animation(&"Spell_Simple_Shoot") else &"Idle"
	state_machine.add_node(&"AbilityCast", _make_scaled_anim_node(cast_anim), Vector2(160, 260))

	_add_xfade_transition(state_machine, &"Start", &"Locomotion", 0.0, true)
	_add_xfade_transition(state_machine, &"Locomotion", &"JumpStart", 0.08)
	_add_xfade_transition(state_machine, &"Locomotion", &"JumpLoop", 0.14)
	_add_xfade_transition(state_machine, &"JumpStart", &"JumpLoop", 0.14)
	_add_xfade_transition(state_machine, &"JumpStart", &"JumpLand", 0.08)
	_add_xfade_transition(state_machine, &"JumpLoop", &"JumpLand", 0.08)
	_add_xfade_transition(state_machine, &"JumpLand", &"Locomotion", 0.18)
	_add_xfade_transition(state_machine, &"Locomotion", &"AbilityCast", 0.06)
	_add_xfade_transition(state_machine, &"AbilityCast", &"Locomotion", 0.14)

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


func _make_scaled_anim_node(anim_name: StringName) -> AnimationNodeBlendTree:
	var tree := AnimationNodeBlendTree.new()
	var anim := AnimationNodeAnimation.new()
	anim.animation = anim_name
	var scale := AnimationNodeTimeScale.new()
	tree.add_node(&"anim", anim, Vector2(0, 0))
	tree.add_node(&"scale", scale, Vector2(200, 0))
	tree.connect_node(&"scale", 0, &"anim")
	tree.connect_node(&"output", 0, &"scale")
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


func _update_preview_idle(_delta: float) -> void:
	if not animation_tree or not _state_playback:
		return
	animation_tree.set("parameters/Locomotion/blend/blend_position", 0.0)
	animation_tree.set("parameters/Locomotion/speed/scale", 1.0)


func _update_skeletal_animation(delta: float) -> void:
	if not animation_tree or not _state_playback:
		return

	animation_tree.set("parameters/JumpStart/scale/scale", 1.75)
	animation_tree.set("parameters/JumpLoop/scale/scale", 1.0)
	animation_tree.set("parameters/JumpLand/scale/scale", 1.65)
	animation_tree.set("parameters/AbilityCast/scale/scale", 1.45)

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var current_state := _state_playback.get_current_node()
	var on_floor := is_on_floor()

	if _just_jumped:
		_just_jumped = false
		_jump_start_timer = 0.24
		_landing_timer = 0.0
		_cast_timer = 0.0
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
			_cast_timer = 0.0
			_state_playback.travel(&"JumpLand")
		_airborne_time = 0.0
		_jump_start_timer = 0.0

		if _cast_timer > 0.0:
			_cast_timer -= delta
			if _cast_timer <= 0.0:
				_state_playback.travel(&"Locomotion")
		elif _landing_timer > 0.0:
			_landing_timer -= delta
			var wants_move := horiz_speed > 1.2
			if _landing_timer <= 0.0 or (wants_move and _landing_timer <= 0.18):
				_landing_timer = 0.0
				_state_playback.travel(&"Locomotion")
		elif current_state != &"Locomotion":
			_state_playback.travel(&"Locomotion")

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
	var target_fov := base_fov
	if is_aiming and weapon_manager and weapon_manager.get_current_weapon():
		target_fov = weapon_manager.get_current_weapon().aim_fov
	elif _is_sprinting:
		target_fov = base_fov + sprint_fov_boost
	player_camera.fov = lerpf(player_camera.fov, target_fov, 10.0 * delta)
