class_name WeaponManager
extends Node
## Reusable futuristic weapon system attached to playable HeroCharacter instances.
## Supports 4 switchable data-driven weapons, magazines, reloading, hitscan rays,
## swept plasma projectiles, muzzle flashes, tracers, recoil, SFX, and HUD signals.

signal weapon_changed(profile: WeaponProfile, ammo: int, mag_size: int)
signal ammo_changed(ammo: int, mag_size: int, is_reloading: bool)
signal weapon_fired(profile: WeaponProfile)
signal hit_confirmed(damage: int, was_kill: bool)

const WEAPON_PATHS := [
	"res://resources/weapons/pulse_rifle.tres",
	"res://resources/weapons/plasma_blaster.tres",
	"res://resources/weapons/rapid_smg.tres",
	"res://resources/weapons/precision_railgun.tres",
]

const RELOAD_SFX_PATH := "res://assets/audio/weapons/reload.tres"
const HIT_SFX_PATH := "res://assets/audio/combat/hitmarker.tres"

var hero: HeroCharacter = null
var weapons: Array[WeaponProfile] = []
var current_index: int = 0
var is_reloading: bool = false

var _ammo_in_mag: Array[int] = []
var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _recoil_offset: float = 0.0
var _switch_anim_t: float = 0.0

var _weapon_mount: Node3D = null
var _body_mesh: MeshInstance3D = null
var _barrel_mesh: MeshInstance3D = null
var _accent_mesh: MeshInstance3D = null
var _muzzle_point: Marker3D = null
var _muzzle_flash: MeshInstance3D = null
var _muzzle_flash_timer: float = 0.0

var _sfx_player: AudioStreamPlayer = null
var _hit_player: AudioStreamPlayer = null
var _sfx_cache: Dictionary = {}


func _ready() -> void:
	for p in WEAPON_PATHS:
		var wp := load(p) as WeaponProfile
		if wp:
			weapons.append(wp)
			_ammo_in_mag.append(wp.mag_size)
	_setup_audio()
	_build_weapon_mount()
	switch_weapon(0, true)


func _process(delta: float) -> void:
	if not hero or not is_instance_valid(hero) or hero.is_dead or hero.preview_mode or get_tree().paused:
		return

	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)

	if is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()

	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer -= delta
		if _muzzle_flash and _muzzle_flash_timer <= 0.0:
			_muzzle_flash.visible = false

	_recoil_offset = lerpf(_recoil_offset, 0.0, clampf(14.0 * delta, 0.0, 1.0))
	_switch_anim_t = maxf(0.0, _switch_anim_t - delta * 4.5)
	if _weapon_mount:
		var drop := _switch_anim_t * -0.15
		_weapon_mount.position = Vector3(0.42, 1.06 + drop, -0.22 + _recoil_offset)
		_weapon_mount.rotation.x = _recoil_offset * 1.4 - _switch_anim_t * 0.45

	if not hero.can_process_combat_input():
		hero.is_aiming = false
		return

	# Aim handling (RMB or fallback V for P1; Left Trigger for P2 gamepad)
	if hero.player_index == 2:
		hero.is_aiming = Input.get_connected_joypads().size() > 0 and Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.4
	else:
		hero.is_aiming = Input.is_action_pressed("aim_weapon") or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_key_pressed(KEY_V)

	# Continuous fire for automatic weapons (works on LMB or F whenever gameplay is active)
	var prof := get_current_weapon()
	if prof and prof.automatic:
		if hero.player_index == 2:
			var pad_rt := Input.get_connected_joypads().size() > 0 and Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.45
			if Input.is_action_pressed("p2_fire") or pad_rt:
				try_fire()
		else:
			var mouse_fire := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not _is_ui_button_focused()
			var key_fire := Input.is_key_pressed(KEY_F) and not _is_ui_button_focused()
			if mouse_fire or key_fire or Input.is_action_pressed("fire_weapon"):
				try_fire()


func _is_ui_button_focused() -> bool:
	var vp := hero.get_viewport() if hero else null
	if not vp:
		return false
	var fo := vp.gui_get_focus_owner()
	return fo != null and fo.is_visible_in_tree() and (fo is BaseButton or fo is LineEdit or fo is OptionButton)


func handle_input(event: InputEvent) -> void:
	if not hero or hero.is_dead or hero.preview_mode or not hero.can_process_combat_input():
		return
	if hero.player_index == 2:
		if event.is_action_pressed("p2_weapon_next"):
			switch_weapon((current_index + 1) % maxi(1, weapons.size()))
		elif event.is_action_pressed("p2_reload"):
			reload()
		elif event.is_action_pressed("p2_fire"):
			try_fire()
		return
	if event.is_action_pressed("weapon_slot_1"):
		switch_weapon(0)
	elif event.is_action_pressed("weapon_slot_2"):
		switch_weapon(1)
	elif event.is_action_pressed("weapon_slot_3"):
		switch_weapon(2)
	elif event.is_action_pressed("weapon_slot_4"):
		switch_weapon(3)
	elif event.is_action_pressed("weapon_next"):
		switch_weapon((current_index + 1) % maxi(1, weapons.size()))
	elif event.is_action_pressed("weapon_prev"):
		switch_weapon(posmod(current_index - 1, maxi(1, weapons.size())))
	elif event.is_action_pressed("reload_weapon"):
		reload()
	elif event.is_action_pressed("fire_weapon") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		if _is_ui_button_focused():
			hero.get_viewport().gui_release_focus()
		try_fire()


static func ensure_hud_passthrough(node: Node) -> void:
	if not node:
		return
	if node is Control:
		var ctrl := node as Control
		# Keep actual interactive widgets & full-screen overlays untouched; let labels/panels/containers pass clicks cleanly
		var nm: String = ctrl.name
		if not (ctrl is BaseButton or ctrl is OptionButton or ctrl is Slider or ctrl is LineEdit or nm.ends_with("Overlay")):
			ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in node.get_children():
		ensure_hud_passthrough(ch)


func get_current_weapon() -> WeaponProfile:
	if weapons.is_empty():
		return null
	return weapons[clampi(current_index, 0, weapons.size() - 1)]


func get_current_ammo() -> int:
	if _ammo_in_mag.is_empty():
		return 0
	return _ammo_in_mag[clampi(current_index, 0, _ammo_in_mag.size() - 1)]


func switch_weapon(idx: int, instant: bool = false) -> void:
	if weapons.is_empty():
		return
	var next_idx := clampi(idx, 0, weapons.size() - 1)
	if next_idx == current_index and not instant and not _weapon_mount == null:
		return
	current_index = next_idx
	is_reloading = false
	_reload_timer = 0.0
	_fire_cooldown = 0.03 if not instant else 0.0
	_switch_anim_t = 0.0 if instant else 1.0
	_refresh_weapon_visual()
	var prof := get_current_weapon()
	weapon_changed.emit(prof, get_current_ammo(), prof.mag_size if prof else 0)
	ammo_changed.emit(get_current_ammo(), prof.mag_size if prof else 0, false)


func reload() -> bool:
	var prof := get_current_weapon()
	if not prof or is_reloading:
		return false
	if get_current_ammo() >= prof.mag_size:
		return false
	is_reloading = true
	_reload_timer = prof.reload_time
	_play_stream(RELOAD_SFX_PATH, -5.0)
	ammo_changed.emit(get_current_ammo(), prof.mag_size, true)
	return true


func reset_all_ammo() -> void:
	is_reloading = false
	_reload_timer = 0.0
	_fire_cooldown = 0.0
	for i in range(weapons.size()):
		_ammo_in_mag[i] = weapons[i].mag_size
	var prof := get_current_weapon()
	if prof:
		ammo_changed.emit(get_current_ammo(), prof.mag_size, false)


func try_fire() -> bool:
	var prof := get_current_weapon()
	if not prof or not hero or hero.is_dead or is_reloading or _fire_cooldown > 0.0:
		return false
	if get_current_ammo() <= 0:
		reload()
		return false

	_ammo_in_mag[current_index] -= 1
	_fire_cooldown = 1.0 / maxf(prof.fire_rate, 0.1)
	_recoil_offset = minf(0.24, _recoil_offset + prof.recoil_kick)

	# Align hero facing toward camera aim direction cleanly when shooting
	hero.face_camera_aim()

	var aim_data := _compute_aim_hit(prof)
	var muzzle_pos := _muzzle_point.global_position if (_muzzle_point and _muzzle_point.is_inside_tree()) else (hero.global_position + Vector3(0.0, 1.35, 0.0) + hero.get_facing_forward() * 0.6)
	var target_point: Vector3 = aim_data["point"]
	var beam_col: Color = _get_active_beam_color(prof)
	var base_dmg: int = prof.damage
	var dmg_amt: int = maxi(1, int(round(float(base_dmg) * hero.get_damage_multiplier())))

	_trigger_muzzle_flash(beam_col)
	_play_stream(prof.sfx_path, -6.0)

	if prof.is_projectile:
		_fire_projectile(prof, muzzle_pos, target_point, dmg_amt, beam_col)
	else:
		_spawn_beam_tracer(muzzle_pos, target_point, beam_col)
		var collider: Node = aim_data["collider"]
		if collider and collider.has_method("take_damage"):
			if collider is EnemyBase:
				var e_node := collider as EnemyBase
				var hit_rel_y: float = target_point.y - e_node.global_position.y
				var is_prec := prof.weapon_id == "precision_railgun" or hit_rel_y >= (0.15 if e_node.is_flying else 1.28)
				if is_prec:
					e_node.mark_precision_hit()
			var hp_raw: Variant = collider.get("current_hp")
			if hp_raw == null:
				hp_raw = collider.get("current_health")
			var hp_before: int = int(hp_raw) if hp_raw != null else -1
			collider.call("take_damage", dmg_amt, prof.display_name)
			var hp_after_raw: Variant = collider.get("current_hp")
			if hp_after_raw == null:
				hp_after_raw = collider.get("current_health")
			var hp_after: int = int(hp_after_raw) if hp_after_raw != null else -1
			var killed := (hp_before > 0 and hp_after == 0)
			hit_confirmed.emit(dmg_amt, killed)
			if _hit_player and DisplayServer.get_name() != "headless":
				_hit_player.play()
		_spawn_impact_sparks(target_point, beam_col)

	weapon_fired.emit(prof)
	ammo_changed.emit(get_current_ammo(), prof.mag_size, false)
	if get_current_ammo() <= 0:
		reload()
	return true


func _finish_reload() -> void:
	is_reloading = false
	_reload_timer = 0.0
	var prof := get_current_weapon()
	if prof:
		_ammo_in_mag[current_index] = prof.mag_size
		ammo_changed.emit(get_current_ammo(), prof.mag_size, false)


func _compute_aim_hit(prof: WeaponProfile) -> Dictionary:
	var cam := hero.player_camera
	var origin: Vector3
	var dir: Vector3
	if cam and cam.is_inside_tree() and hero.get_viewport():
		var vp_center := hero.get_viewport().get_visible_rect().size * 0.5
		origin = cam.project_ray_origin(vp_center)
		dir = cam.project_ray_normal(vp_center)
	else:
		origin = hero.global_position + Vector3(0.0, 1.4, 0.0)
		dir = hero.get_facing_forward()

	if prof.spread_deg > 0.01:
		var rad := deg_to_rad(prof.spread_deg)
		dir = (dir + Vector3(randf_range(-rad, rad), randf_range(-rad, rad), randf_range(-rad, rad))).normalized()

	var end_pos := origin + dir * prof.max_range
	# Ensure third-person camera ray doesn't clip objects behind the hero before reaching hero plane
	var hero_center := hero.global_position + Vector3(0.0, 1.35, 0.0)
	var ray_start := origin
	var cam_to_hero: float = (hero_center - origin).dot(dir)
	if cam_to_hero > 0.35:
		ray_start = origin + dir * maxf(0.0, cam_to_hero - 0.35)
	var space := hero.get_world_3d().direct_space_state
	var tmask: int = hero.pvp_target_mask if hero else (1 | 4)
	if space:
		var q := PhysicsRayQueryParameters3D.create(ray_start, end_pos, tmask)
		q.collide_with_bodies = true
		q.collide_with_areas = true
		q.exclude = [hero.get_rid()]
		var res := space.intersect_ray(q)
		if not res.is_empty():
			return {
				"point": res.get("position", end_pos),
				"collider": res.get("collider"),
			}
	return {"point": end_pos, "collider": null}


func _fire_projectile(prof: WeaponProfile, muzzle_pos: Vector3, target_point: Vector3, dmg_override: int = -1, color_override: Color = Color(-1, 0, 0, 0)) -> void:
	var world := hero.get_parent()
	if not world:
		return
	var dir := (target_point - muzzle_pos).normalized()
	if dir.length_squared() < 0.01:
		dir = hero.get_facing_forward()
	var proj := WeaponProjectile.new()
	proj.shooter = hero
	proj.target_mask = hero.pvp_target_mask
	proj.shooter_enemy_group = hero.enemy_hero_group
	proj.direction = dir
	proj.speed = prof.projectile_speed
	proj.damage = dmg_override if dmg_override > 0 else prof.damage
	proj.splash_radius = prof.splash_radius
	proj.beam_color = color_override if color_override.r >= 0.0 else _get_active_beam_color(prof)
	proj.weapon_name = prof.display_name
	if world is Node3D:
		proj.position = (world as Node3D).to_local(muzzle_pos)
	proj.hit_target.connect(func(tgt: Node, dmg: int):
		var hp_val: Variant = tgt.get("current_hp")
		if hp_val == null:
			hp_val = tgt.get("current_health")
		var killed := hp_val != null and int(hp_val) <= 0
		hit_confirmed.emit(dmg, killed)
		if _hit_player and DisplayServer.get_name() != "headless":
			_hit_player.play()
	)
	world.add_child(proj)
	proj.global_position = muzzle_pos


func _build_weapon_mount() -> void:
	if not hero or not hero.visual_root:
		return
	_weapon_mount = Node3D.new()
	_weapon_mount.name = "WeaponMount"
	_weapon_mount.position = Vector3(0.42, 1.06, -0.22)
	hero.visual_root.add_child(_weapon_mount)

	_body_mesh = MeshInstance3D.new()
	_body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.048, 0.075, 0.28)
	_body_mesh.mesh = bmesh
	_weapon_mount.add_child(_body_mesh)

	_barrel_mesh = MeshInstance3D.new()
	_barrel_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_barrel_mesh.position = Vector3(0.0, 0.01, -0.22)
	var bar_mesh := CylinderMesh.new()
	bar_mesh.top_radius = 0.011
	bar_mesh.bottom_radius = 0.015
	bar_mesh.height = 0.34
	bar_mesh.radial_segments = 8
	_barrel_mesh.rotation.x = PI * 0.5
	_barrel_mesh.mesh = bar_mesh
	_weapon_mount.add_child(_barrel_mesh)

	_accent_mesh = MeshInstance3D.new()
	_accent_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_accent_mesh.position = Vector3(0.0, 0.036, -0.04)
	var amesh := BoxMesh.new()
	amesh.size = Vector3(0.052, 0.014, 0.20)
	_accent_mesh.mesh = amesh
	_weapon_mount.add_child(_accent_mesh)

	_muzzle_point = Marker3D.new()
	_muzzle_point.position = Vector3(0.0, 0.01, -0.40)
	_weapon_mount.add_child(_muzzle_point)

	_muzzle_flash = MeshInstance3D.new()
	_muzzle_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash.visible = false
	var fmesh := SphereMesh.new()
	fmesh.radius = 0.11
	fmesh.height = 0.22
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color.CYAN
	fmesh.material = fmat
	_muzzle_flash.mesh = fmesh
	_muzzle_flash.position = _muzzle_point.position
	_weapon_mount.add_child(_muzzle_flash)


func _get_active_skin(prof: WeaponProfile) -> Dictionary:
	var pm: Variant = ProgressionCatalog.pm()
	if not prof or not hero or hero.is_pvp_match or not pm:
		return {}
	return pm.get_equipped_weapon_skin(prof.weapon_id)


func _get_active_beam_color(prof: WeaponProfile) -> Color:
	var sk := _get_active_skin(prof)
	if not sk.is_empty() and sk.has("beam_color"):
		return sk["beam_color"] as Color
	return prof.beam_color


func _refresh_weapon_visual() -> void:
	var prof := get_current_weapon()
	if not prof or not _body_mesh:
		return
	var sk := _get_active_skin(prof)
	var body_col: Color = sk.get("body_color", prof.body_color) if not sk.is_empty() else prof.body_color
	var barrel_col: Color = sk.get("barrel_color", body_col) if not sk.is_empty() else body_col
	var beam_col: Color = sk.get("beam_color", prof.beam_color) if not sk.is_empty() else prof.beam_color

	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = body_col
	bmat.metallic = 0.72
	bmat.roughness = 0.32
	_body_mesh.material_override = bmat

	if _barrel_mesh:
		var bar_mat := StandardMaterial3D.new()
		bar_mat.albedo_color = barrel_col
		bar_mat.metallic = 0.80
		bar_mat.roughness = 0.25
		(_barrel_mesh.mesh as CylinderMesh).height = prof.barrel_length
		_barrel_mesh.position.z = -0.18 - prof.barrel_length * 0.5
		_barrel_mesh.material_override = bar_mat
	if _muzzle_point:
		_muzzle_point.position.z = -0.20 - prof.barrel_length
	if _muzzle_flash:
		_muzzle_flash.position = _muzzle_point.position

	if _accent_mesh:
		var amat := StandardMaterial3D.new()
		amat.albedo_color = beam_col
		amat.emission_enabled = true
		amat.emission = beam_col
		amat.emission_energy_multiplier = 2.4
		_accent_mesh.material_override = amat


func _trigger_muzzle_flash(col: Color) -> void:
	if not _muzzle_flash:
		return
	var mat := (_muzzle_flash.mesh as SphereMesh).material as StandardMaterial3D
	if mat:
		mat.albedo_color = col
	_muzzle_flash.scale = Vector3.ONE * 1.15
	_muzzle_flash.visible = true
	_muzzle_flash_timer = 0.10


func _spawn_beam_tracer(from_pos: Vector3, to_pos: Vector3, col: Color) -> void:
	var world := hero.get_parent()
	if not world or world.is_queued_for_deletion():
		return
	var diff := to_pos - from_pos
	var dist := diff.length()
	if dist < 0.05:
		return
	var prof := get_current_weapon()
	var rad := 0.062 if (prof and prof.weapon_id == "precision_railgun") else (0.026 if (prof and prof.weapon_id == "rapid_smg") else 0.038)

	var cyl := CylinderMesh.new()
	cyl.top_radius = rad
	cyl.bottom_radius = rad * 1.25
	cyl.height = dist
	cyl.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(col.r, col.g, col.b, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cyl.material = mat

	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	var mid := (from_pos + to_pos) * 0.5
	mi.global_position = mid
	var up_dir := Vector3.RIGHT if absf(diff.normalized().dot(Vector3.UP)) > 0.96 else Vector3.UP
	mi.look_at(to_pos, up_dir)
	mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.14)
	tw.tween_property(mi, "scale", Vector3(0.35, 1.0, 0.35), 0.14)
	tw.chain().tween_callback(mi.queue_free)


func _spawn_impact_sparks(pos: Vector3, col: Color) -> void:
	var world := hero.get_parent()
	if not world or world.is_queued_for_deletion():
		return
	var sp := CPUParticles3D.new()
	sp.one_shot = true
	sp.explosiveness = 0.9
	sp.amount = 10
	sp.lifetime = 0.25
	var m := BoxMesh.new()
	m.size = Vector3(0.05, 0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	m.material = mat
	sp.mesh = m
	sp.spread = 160.0
	sp.initial_velocity_min = 2.0
	sp.initial_velocity_max = 5.0
	sp.gravity = Vector3(0.0, -4.0, 0.0)
	world.add_child(sp)
	sp.global_position = pos
	sp.emitting = true
	var t := Timer.new()
	t.wait_time = 0.35
	t.one_shot = true
	t.autostart = true
	sp.add_child(t)
	t.timeout.connect(sp.queue_free)


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)

	_hit_player = AudioStreamPlayer.new()
	if ResourceLoader.exists(HIT_SFX_PATH):
		_hit_player.stream = load(HIT_SFX_PATH) as AudioStream
	_hit_player.volume_db = -5.0
	add_child(_hit_player)


func _play_stream(path: String, vol_db: float) -> void:
	if DisplayServer.get_name() == "headless" or path.is_empty():
		return
	if not _sfx_cache.has(path) and ResourceLoader.exists(path):
		_sfx_cache[path] = load(path) as AudioStream
	var st := _sfx_cache.get(path) as AudioStream
	if st and _sfx_player:
		_sfx_player.stream = st
		_sfx_player.volume_db = vol_db
		_sfx_player.play()
