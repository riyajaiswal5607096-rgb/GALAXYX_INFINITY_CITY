class_name EnemyBase
extends CharacterBody3D
## Shared hostile AI controller for Combat Drones, Assault Robots, and Elite Guardians.
## Integrates 9-state AI behavior, city obstacle-avoidance steering, health/shield
## bars, floating damage indicators, Shadow Cloak stealth awareness, and death cleanup.

signal defeated(enemy: EnemyBase)
signal damaged(amount: int, remaining_hp: int, source: String)

enum AIState {
	IDLE,
	PATROL,
	DETECT,
	CHASE,
	ATTACK,
	TAKE_DAMAGE,
	SEARCH,
	RETURN_TO_PATROL,
	DEATH,
}

@export var enemy_id: String = "combat_drone"
@export var display_name: String = "Combat Drone"
@export var max_hp: int = 60
@export var max_shield: int = 0
@export var move_speed: float = 4.2
@export var detection_range: float = 24.0
@export var attack_range: float = 18.0
@export var attack_damage: int = 10
@export var attack_cooldown: float = 1.5
@export var is_flying: bool = false
@export var hover_height: float = 2.0
@export var patrol_radius: float = 8.0
@export var uses_defense_shield: bool = false
@export var projectile_color: Color = Color(1.0, 0.24, 0.42, 1.0)
@export var bar_height: float = 2.35

var zone_tag: String = ""
var current_hp: int = 60
var current_shield: int = 0
var ai_state: int = AIState.PATROL

var _home_pos: Vector3 = Vector3.ZERO
var _patrol_target: Vector3 = Vector3.ZERO
var _last_known_player_pos: Vector3 = Vector3.ZERO
var _player_ref: HeroCharacter = null

var _state_timer: float = 0.0
var _attack_timer: float = 0.4
var _hurt_timer: float = 0.0
var _search_timer: float = 0.0
var _defense_timer: float = 0.0
var _defense_cooldown: float = 0.0
var _gravity: float = 20.0

var _hp_bar_fill: MeshInstance3D = null
var _shield_bar_fill: MeshInstance3D = null
var _shield_bubble: MeshInstance3D = null
var _body_meshes: Array[MeshInstance3D] = []
var _flash_timer: float = 0.0
var _last_hit_precision: bool = false
var _awarded_kill: bool = false
var _sfx_player: AudioStreamPlayer3D = null
var _los_timer: float = 0.0
var _cached_los: bool = false


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	add_to_group("enemies")
	add_to_group("damageable_targets")

	current_hp = max_hp
	current_shield = max_shield
	_home_pos = global_position
	_pick_new_patrol_target()

	_cache_meshes(self)
	_build_overhead_bars()
	_build_defense_bubble()
	_setup_audio()
	_refresh_bars()
	# Stagger initial attack readiness so squads do not fire synchronized instant volleys
	_attack_timer = maxf(_attack_timer, randf_range(0.9, 1.9))


func apply_wave_scaling(wave_num: int) -> void:
	if wave_num <= 1:
		max_hp = maxi(35, int(round(float(max_hp) * 0.65)))
		current_hp = max_hp
		attack_damage = 4
		attack_cooldown = 3.0
		move_speed *= 0.65
		_attack_timer = randf_range(1.8, 3.6)
	elif wave_num == 2:
		attack_damage = maxi(6, int(round(float(attack_damage) * 0.75)))
		attack_cooldown = maxf(1.85, attack_cooldown * 1.2)
		_attack_timer = randf_range(1.2, 2.4)
	elif wave_num >= 4:
		var boost: float = minf(1.35, 1.0 + float(wave_num - 3) * 0.08)
		max_hp = int(round(float(max_hp) * boost))
		current_hp = max_hp
		attack_damage = int(round(float(attack_damage) * minf(1.25, boost)))
	_refresh_bars()


func _physics_process(delta: float) -> void:
	if ai_state == AIState.DEATH:
		return

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_set_hit_flash(false)

	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
	if _defense_cooldown > 0.0:
		_defense_cooldown = maxf(0.0, _defense_cooldown - delta)
	if _defense_timer > 0.0:
		_defense_timer -= delta
		if _defense_timer <= 0.0 and _shield_bubble:
			_shield_bubble.visible = false

	_find_player()
	var can_see_player := _can_detect_player()

	match ai_state:
		AIState.IDLE:
			velocity.x = lerpf(velocity.x, 0.0, 8.0 * delta)
			velocity.z = lerpf(velocity.z, 0.0, 8.0 * delta)
			_state_timer -= delta
			if can_see_player:
				ai_state = AIState.DETECT
				_state_timer = 0.22
			elif _state_timer <= 0.0:
				_pick_new_patrol_target()
				ai_state = AIState.PATROL

		AIState.PATROL:
			if can_see_player:
				ai_state = AIState.DETECT
				_state_timer = 0.22
			else:
				_steer_toward(_patrol_target, move_speed * 0.65, delta)
				if Vector2(global_position.x - _patrol_target.x, global_position.z - _patrol_target.z).length() < 1.3:
					ai_state = AIState.IDLE
					_state_timer = 1.2

		AIState.DETECT:
			velocity.x = lerpf(velocity.x, 0.0, 8.0 * delta)
			velocity.z = lerpf(velocity.z, 0.0, 8.0 * delta)
			if _player_ref:
				_face_point(_player_ref.global_position, delta * 10.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				ai_state = AIState.CHASE

		AIState.CHASE:
			if not can_see_player:
				ai_state = AIState.SEARCH
				_search_timer = 3.2
			else:
				_last_known_player_pos = _player_ref.global_position
				var dist := global_position.distance_to(_player_ref.global_position)
				if dist <= attack_range:
					ai_state = AIState.ATTACK
				else:
					_steer_toward(_player_ref.global_position, move_speed, delta)

		AIState.ATTACK:
			if not can_see_player:
				ai_state = AIState.SEARCH
				_search_timer = 3.2
			else:
				_last_known_player_pos = _player_ref.global_position
				var dist := global_position.distance_to(_player_ref.global_position)
				if dist > attack_range * 1.18:
					ai_state = AIState.CHASE
				else:
					velocity.x = lerpf(velocity.x, 0.0, 8.0 * delta)
					velocity.z = lerpf(velocity.z, 0.0, 8.0 * delta)
					_face_point(_player_ref.global_position, delta * 12.0)
					if _attack_timer <= 0.0:
						_perform_attack()

		AIState.TAKE_DAMAGE:
			velocity.x = lerpf(velocity.x, 0.0, 10.0 * delta)
			velocity.z = lerpf(velocity.z, 0.0, 10.0 * delta)
			_hurt_timer -= delta
			if _hurt_timer <= 0.0:
				ai_state = AIState.CHASE if can_see_player else AIState.SEARCH
				_search_timer = 3.5

		AIState.SEARCH:
			if can_see_player:
				ai_state = AIState.CHASE
			else:
				_search_timer -= delta
				_steer_toward(_last_known_player_pos, move_speed * 0.75, delta)
				if _search_timer <= 0.0 or Vector2(global_position.x - _last_known_player_pos.x, global_position.z - _last_known_player_pos.z).length() < 1.5:
					ai_state = AIState.RETURN_TO_PATROL

		AIState.RETURN_TO_PATROL:
			if can_see_player:
				ai_state = AIState.DETECT
				_state_timer = 0.2
			else:
				_steer_toward(_home_pos, move_speed * 0.75, delta)
				if Vector2(global_position.x - _home_pos.x, global_position.z - _home_pos.z).length() < 1.8:
					ai_state = AIState.PATROL
					_pick_new_patrol_target()

	if is_flying:
		var target_y := _home_pos.y + sin(float(Time.get_ticks_msec()) * 0.004 + global_position.x) * 0.18
		velocity.y = (target_y - global_position.y) * 5.0
	else:
		if not is_on_floor():
			velocity.y -= _gravity * delta
		elif velocity.y < 0.0:
			velocity.y = 0.0

	move_and_slide()


func mark_precision_hit() -> void:
	_last_hit_precision = true


func take_damage(raw_amount: int, source: String = "Attack") -> void:
	if ai_state == AIState.DEATH or current_hp <= 0:
		return

	var dmg := raw_amount
	if _last_hit_precision and current_hp > 0:
		dmg = maxi(1, int(round(float(dmg) * 1.2)))
	if _defense_timer > 0.0:
		dmg = maxi(1, int(round(float(dmg) * 0.35)))

	if current_shield > 0:
		var absorbed := mini(current_shield, dmg)
		current_shield -= absorbed
		dmg -= absorbed

	if dmg > 0:
		current_hp = maxi(0, current_hp - dmg)

	_flash_timer = 0.14
	_set_hit_flash(true)
	_spawn_damage_popup(raw_amount if _defense_timer <= 0.0 else maxi(1, int(round(float(raw_amount) * 0.35))))
	_refresh_bars()
	damaged.emit(raw_amount, current_hp, source)

	if uses_defense_shield and _defense_cooldown <= 0.0 and current_hp > 0 and float(current_hp) <= float(max_hp) * 0.65:
		_defense_timer = 3.2
		_defense_cooldown = 9.0
		if _shield_bubble:
			_shield_bubble.visible = true

	if current_hp == 0:
		_die()
	else:
		_last_hit_precision = false
		if ai_state == AIState.IDLE or ai_state == AIState.PATROL or ai_state == AIState.RETURN_TO_PATROL:
			if _player_ref and not _player_ref.is_cloaked:
				_last_known_player_pos = _player_ref.global_position
			ai_state = AIState.TAKE_DAMAGE
			_hurt_timer = 0.18


func _perform_attack() -> void:
	_attack_timer = attack_cooldown
	if not _player_ref or not is_instance_valid(_player_ref) or _player_ref.is_dead or _player_ref.is_spawn_protected():
		return

	var world := get_parent()
	if not world:
		return
	var muzzle := global_position + Vector3(0.0, 0.25 if is_flying else 1.25, 0.0)
	var aim_target := _player_ref.global_position + Vector3(0.0, 1.05, 0.0)
	var dir := (aim_target - muzzle).normalized()

	var proj := EnemyProjectile.new()
	proj.shooter = self
	proj.direction = dir
	proj.damage = attack_damage
	proj.speed = 21.0
	proj.projectile_color = projectile_color
	if world is Node3D:
		proj.position = (world as Node3D).to_local(muzzle + dir * 0.85)
	world.add_child(proj)
	proj.global_position = muzzle + dir * 0.85

	if _sfx_player and DisplayServer.get_name() != "headless":
		var st := load("res://assets/audio/combat/enemy_laser.tres") as AudioStream
		if st:
			_sfx_player.stream = st
			_sfx_player.play()


func _die() -> void:
	ai_state = AIState.DEATH
	velocity = Vector3.ZERO
	collision_layer = 0
	remove_from_group("enemies")
	remove_from_group("damageable_targets")
	_spawn_death_explosion()
	if not _awarded_kill:
		_awarded_kill = true
		var pm: Variant = ProgressionCatalog.pm()
		if pm:
			pm.record_enemy_kill(enemy_id, _last_hit_precision)
		_try_drop_powerup()
	defeated.emit(self)
	queue_free()


func _try_drop_powerup() -> void:
	if randf() > 0.28:
		return
	var parent := get_parent()
	if not parent or parent.is_queued_for_deletion():
		return
	var pu := PowerUpPickup.new()
	pu.powerup_type = randi() % 5
	pu.position = Vector3(position.x, 0.14, position.z)
	parent.add_child(pu)


func _steer_toward(target: Vector3, spd: float, delta: float) -> void:
	var to_t := target - global_position
	to_t.y = 0.0
	if to_t.length_squared() < 0.04:
		return
	var desired := to_t.normalized()
	desired = _avoid_city_obstacles(desired)
	_face_point(global_position + desired * 4.0, delta * 8.0)
	velocity.x = lerpf(velocity.x, desired.x * spd, clampf(8.0 * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, desired.z * spd, clampf(8.0 * delta, 0.0, 1.0))


func _avoid_city_obstacles(desired: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	if not space:
		return desired
	var probe_origin := global_position + Vector3(0.0, 0.7, 0.0)
	var q := PhysicsRayQueryParameters3D.create(probe_origin, probe_origin + desired * 2.4, 1)
	q.collide_with_bodies = true
	if space.intersect_ray(q).is_empty():
		return desired

	var left := desired.rotated(Vector3.UP, 0.85).normalized()
	var right := desired.rotated(Vector3.UP, -0.85).normalized()
	var q_l := PhysicsRayQueryParameters3D.create(probe_origin, probe_origin + left * 2.4, 1)
	var q_r := PhysicsRayQueryParameters3D.create(probe_origin, probe_origin + right * 2.4, 1)
	if space.intersect_ray(q_l).is_empty():
		return left
	if space.intersect_ray(q_r).is_empty():
		return right
	return -desired


func _find_player() -> void:
	if _player_ref and is_instance_valid(_player_ref) and not _player_ref.is_dead:
		return
	_player_ref = null
	var players := get_tree().get_nodes_in_group("active_player_hero")
	if not players.is_empty():
		_player_ref = players[0] as HeroCharacter
	else:
		var arena_hero := get_tree().current_scene.get_node_or_null("HeroNova") if get_tree().current_scene else null
		if arena_hero is HeroCharacter:
			_player_ref = arena_hero as HeroCharacter


func _can_detect_player() -> bool:
	if not _player_ref or not is_instance_valid(_player_ref):
		return false
	if _player_ref.is_dead or _player_ref.is_cloaked:
		return false
	if global_position.distance_squared_to(_player_ref.global_position) > detection_range * detection_range:
		_cached_los = false
		return false
	var now_sec := float(Time.get_ticks_msec()) * 0.001
	if now_sec < _los_timer:
		return _cached_los
	_los_timer = now_sec + 0.14
	# Check building wall LOS
	var space := get_world_3d().direct_space_state
	if space:
		var from := global_position + Vector3(0.0, 1.1, 0.0)
		var to := _player_ref.global_position + Vector3(0.0, 1.1, 0.0)
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		_cached_los = space.intersect_ray(q).is_empty()
		return _cached_los
	_cached_los = true
	return true


func _exit_tree() -> void:
	if _sfx_player and is_instance_valid(_sfx_player):
		_sfx_player.stop()
		_sfx_player.stream = null


func _face_point(pt: Vector3, weight: float) -> void:
	var dir := pt - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		return
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(weight, 0.0, 1.0))


func _pick_new_patrol_target() -> void:
	var ang := randf() * TAU
	var rad := randf_range(patrol_radius * 0.4, patrol_radius)
	_patrol_target = _home_pos + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)


func _build_overhead_bars() -> void:
	var bg := MeshInstance3D.new()
	bg.position = Vector3(0.0, bar_height, 0.0)
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bqm := QuadMesh.new()
	bqm.size = Vector2(1.15, 0.12)
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bmat.albedo_color = Color(0.05, 0.07, 0.12, 0.85)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bqm.material = bmat
	bg.mesh = bqm
	add_child(bg)

	_hp_bar_fill = MeshInstance3D.new()
	_hp_bar_fill.position = Vector3(0.0, bar_height, 0.01)
	_hp_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fqm := QuadMesh.new()
	fqm.size = Vector2(1.08, 0.08)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fmat.albedo_color = Color(1.0, 0.25, 0.36, 1.0)
	fqm.material = fmat
	_hp_bar_fill.mesh = fqm
	add_child(_hp_bar_fill)

	if max_shield > 0:
		_shield_bar_fill = MeshInstance3D.new()
		_shield_bar_fill.position = Vector3(0.0, bar_height + 0.12, 0.01)
		_shield_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sqm := QuadMesh.new()
		sqm.size = Vector2(1.08, 0.06)
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		smat.albedo_color = Color(0.2, 0.88, 1.0, 1.0)
		sqm.material = smat
		_shield_bar_fill.mesh = sqm
		add_child(_shield_bar_fill)


func _build_defense_bubble() -> void:
	if not uses_defense_shield:
		return
	_shield_bubble = MeshInstance3D.new()
	_shield_bubble.visible = false
	_shield_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := SphereMesh.new()
	sp.radius = 1.45
	sp.height = 2.6
	sp.radial_segments = 14
	sp.rings = 6
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 0.25, 1.0, 0.26)
	mat.emission_enabled = true
	mat.emission = Color(0.65, 0.3, 1.0, 1.0)
	mat.emission_energy_multiplier = 1.6
	sp.material = mat
	_shield_bubble.mesh = sp
	_shield_bubble.position = Vector3(0.0, 1.2, 0.0)
	add_child(_shield_bubble)


func _refresh_bars() -> void:
	if _hp_bar_fill:
		var ratio := clampf(float(current_hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
		_hp_bar_fill.scale.x = maxf(0.01, ratio)
	if _shield_bar_fill and max_shield > 0:
		var sratio := clampf(float(current_shield) / float(max_shield), 0.0, 1.0)
		_shield_bar_fill.visible = current_shield > 0
		_shield_bar_fill.scale.x = maxf(0.01, sratio)


func _spawn_damage_popup(dmg: int) -> void:
	var world := get_parent()
	if not world or world.is_queued_for_deletion():
		return
	var lbl := Label3D.new()
	lbl.text = "-%d" % dmg
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.88, 0.25, 1.0)
	lbl.font_size = 40
	lbl.outline_size = 8
	world.add_child(lbl)
	lbl.global_position = global_position + Vector3(randf_range(-0.3, 0.3), bar_height + 0.35, 0.0)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y + 0.8, 0.5)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.5)
	tw.tween_callback(lbl.queue_free)


func _spawn_death_explosion() -> void:
	var world := get_parent()
	if not world or world.is_queued_for_deletion():
		return
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 18
	burst.lifetime = 0.42
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = projectile_color
	sm.material = mat
	burst.mesh = sm
	burst.spread = 180.0
	burst.initial_velocity_min = 3.5
	burst.initial_velocity_max = 7.5
	burst.gravity = Vector3(0.0, -4.0, 0.0)
	world.add_child(burst)
	burst.global_position = global_position + Vector3(0.0, 0.9, 0.0)
	burst.emitting = true
	var t := Timer.new()
	t.wait_time = 0.65
	t.one_shot = true
	t.autostart = true
	burst.add_child(t)
	t.timeout.connect(burst.queue_free)


func _cache_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var m := mi.get_active_material(0)
			if m:
				mi.material_override = m.duplicate()
		_body_meshes.append(mi)
	for c in node.get_children():
		_cache_meshes(c)


func _set_hit_flash(active: bool) -> void:
	for mi in _body_meshes:
		if not is_instance_valid(mi):
			continue
		var mat := mi.material_override as StandardMaterial3D
		if mat:
			mat.emission_enabled = active or (mat.albedo_color.r > 0.7 and mat.albedo_color.b > 0.3)
			if active:
				mat.emission = Color(1.0, 0.45, 0.25, 1.0)
				mat.emission_energy_multiplier = 1.6


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.max_distance = 45.0
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)
