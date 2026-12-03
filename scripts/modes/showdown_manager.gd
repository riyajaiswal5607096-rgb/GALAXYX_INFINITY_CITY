class_name ShowdownManager
extends Control
## Local Two-Player Split-Screen Mode ("GUARDIAN SHOWDOWN"):
## Runs two 640x720 SubViewports sharing one World3D, routes P1 (Mouse/KB) and
## P2 (Gamepad device 0 + Arrow/JKL/Enter/K/I/O/P fallback) independently, tracks
## eliminations to 5 with a 3:00 match timer, respawns cleanly, and crowns a winner.

signal elimination_scored(scorer_player: int, p1_score: int, p2_score: int)
signal match_finished(winner_player: int, p1_score: int, p2_score: int)

const MODE_SELECT_PATH := "res://scenes/ui/mode_select.tscn"
const ELIMS_TO_WIN: int = 5
const MATCH_DURATION_SEC: float = 180.0
const RESPAWN_DELAY_SEC: float = 1.8

const SPAWN_P1 := Vector3(-13.5, 0.14, 0.0)
const SPAWN_P2 := Vector3(13.5, 0.14, 0.0)

@onready var vp1: SubViewport = %ViewportP1
@onready var vp2: SubViewport = %ViewportP2
@onready var world_root: Node3D = %ArenaWorld

@onready var score_p1_label: Label = %ScoreP1Label
@onready var score_p2_label: Label = %ScoreP2Label
@onready var timer_label: Label = %MatchTimerLabel
@onready var feed_label: Label = %FeedLabel
@onready var pad_status_label: Label = %PadStatusLabel

@onready var p1_name_lbl: Label = %P1NameLabel
@onready var p1_hp_lbl: Label = %P1HpLabel
@onready var p1_hp_bar: ProgressBar = %P1HpBar
@onready var p1_cd_lbl: Label = %P1CdLabel
@onready var p1_wpn_lbl: Label = %P1WpnLabel
@onready var p1_respawn_lbl: Label = %P1RespawnLabel

@onready var p2_name_lbl: Label = %P2NameLabel
@onready var p2_hp_lbl: Label = %P2HpLabel
@onready var p2_hp_bar: ProgressBar = %P2HpBar
@onready var p2_cd_lbl: Label = %P2CdLabel
@onready var p2_wpn_lbl: Label = %P2WpnLabel
@onready var p2_respawn_lbl: Label = %P2RespawnLabel

@onready var victory_overlay: ColorRect = %VictoryOverlay
@onready var victory_title: Label = %VictoryTitleLabel
@onready var victory_stats: Label = %VictoryStatsLabel
@onready var rematch_btn: Button = %RematchButton
@onready var menu_btn: Button = %MenuButton

var hero_p1: HeroCharacter = null
var hero_p2: HeroCharacter = null
var p1_score: int = 0
var p2_score: int = 0
var time_remaining: float = MATCH_DURATION_SEC
var match_over: bool = false

var _p1_respawn_t: float = 0.0
var _p2_respawn_t: float = 0.0
var _feed_timer: float = 0.0
var pause_menu: PauseMenu = null
var result_overlay: ResultOverlay = null
var _session_snap: Dictionary = {}


func _ready() -> void:
	SettingsManager.apply_to_engine(get_tree())
	_session_snap = ProgressionCatalog.capture_session_snapshot()
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.mode_title_text = "GUARDIAN SHOWDOWN — 2P"
	pause_menu.custom_restart_callback = restart_match
	add_child(pause_menu)
	result_overlay = ResultOverlay.new()
	result_overlay.name = "ResultOverlay"
	add_child(result_overlay)
	# Share a single World3D across left/right viewports and disable MSAA for UHD 620 FPS
	vp1.msaa_3d = Viewport.MSAA_DISABLED
	vp2.msaa_3d = Viewport.MSAA_DISABLED
	vp2.world_3d = vp1.world_3d

	var picks := GameModeConfig.get_showdown_heroes()
	_spawn_duelist(1, String(picks.get("p1_hero", "hero_nova")), SPAWN_P1, -PI * 0.5)
	_spawn_duelist(2, String(picks.get("p2_hero", "volt_striker")), SPAWN_P2, PI * 0.5)
	if hero_p1 and hero_p1.player_camera:
		hero_p1.player_camera.make_current()
	var shud := get_node_or_null("SplitHUD")
	if shud:
		WeaponManager.ensure_hud_passthrough(shud)

	if rematch_btn:
		rematch_btn.pressed.connect(restart_match)
	if menu_btn:
		menu_btn.pressed.connect(_return_to_menu)

	_refresh_scoreboard()
	_update_controller_banner()
	if DisplayServer.get_name() != "headless" and hero_p1:
		hero_p1.set_mouse_captured(true)


func _process(delta: float) -> void:
	if match_over:
		return

	time_remaining = maxf(0.0, time_remaining - delta)
	_refresh_scoreboard()
	if time_remaining <= 0.0:
		_resolve_timeout()
		return

	if _feed_timer > 0.0:
		_feed_timer -= delta
		if _feed_timer <= 0.0 and feed_label:
			feed_label.visible = false

	if _p1_respawn_t > 0.0:
		_p1_respawn_t -= delta
		if p1_respawn_lbl:
			p1_respawn_lbl.visible = _p1_respawn_t > 0.0
			p1_respawn_lbl.text = "RESPAWNING %.1fs" % maxf(0.0, _p1_respawn_t)
		if _p1_respawn_t <= 0.0 and hero_p1:
			hero_p1.respawn_at(SPAWN_P1)
			_face_yaw(hero_p1, -PI * 0.5)

	if _p2_respawn_t > 0.0:
		_p2_respawn_t -= delta
		if p2_respawn_lbl:
			p2_respawn_lbl.visible = _p2_respawn_t > 0.0
			p2_respawn_lbl.text = "RESPAWNING %.1fs" % maxf(0.0, _p2_respawn_t)
		if _p2_respawn_t <= 0.0 and hero_p2:
			hero_p2.respawn_at(SPAWN_P2)
			_face_yaw(hero_p2, PI * 0.5)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if pause_menu and not match_over:
			pause_menu.open_pause("GUARDIAN SHOWDOWN — 2P", true)
		return
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		_return_to_menu()
		return

	if match_over:
		return
	if hero_p1 and is_instance_valid(hero_p1):
		hero_p1.process_player_input(event)
	if hero_p2 and is_instance_valid(hero_p2):
		hero_p2.process_player_input(event)


func restart_match() -> void:
	get_tree().reload_current_scene()


func get_showdown_state() -> Dictionary:
	return {
		"p1_score": p1_score,
		"p2_score": p2_score,
		"time_remaining": time_remaining,
		"match_over": match_over,
		"p1_hp": hero_p1.current_health if hero_p1 else 0,
		"p2_hp": hero_p2.current_health if hero_p2 else 0,
	}


func _spawn_duelist(p_idx: int, hero_id: String, pos: Vector3, yaw: float) -> void:
	var prof := HeroDatabase.get_hero(hero_id)
	if not prof:
		prof = HeroDatabase.get_hero("hero_nova")
	var packed := load(prof.scene_path) as PackedScene
	if not packed:
		return
	var h := packed.instantiate() as HeroCharacter
	if not h:
		return

	h.name = "HeroP%d" % p_idx
	h.player_index = p_idx
	h.is_pvp_match = true
	h.external_input_only = true
	h.position = pos

	if p_idx == 1:
		h.collision_layer = 2
		h.collision_mask = 1 | 8
		h.pvp_target_mask = 1 | 8
		h.enemy_hero_group = "p2_hero"
		h.add_to_group("p1_hero")
	else:
		h.collision_layer = 8
		h.collision_mask = 1 | 2
		h.pvp_target_mask = 1 | 2
		h.enemy_hero_group = "p1_hero"
		h.add_to_group("p2_hero")

	world_root.add_child(h)
	h.apply_customization(0 if p_idx == 1 else 1, 0)
	_face_yaw(h, yaw)
	if h.camera_pivot:
		h.camera_pivot.position.y = 1.66
		h.camera_pivot.rotation.x = deg_to_rad(-11.0)
	if h.spring_arm:
		h.spring_arm.spring_length = 3.9
		h.spring_arm.collision_mask = 1

	if p_idx == 1:
		hero_p1 = h
		if h.player_camera:
			h.player_camera.make_current()
		h.health_changed.connect(func(c: int, m: int): _upd_hp(1, c, m))
		h.ability_cooldown_updated.connect(func(r: float, _t: float, _n: String): _upd_cd(1, r))
		h.died.connect(func(): _on_hero_eliminated(1))
		if h.weapon_manager:
			h.weapon_manager.weapon_changed.connect(func(wp: WeaponProfile, a: int, ms: int): _upd_wpn(1, wp, a, ms))
			h.weapon_manager.ammo_changed.connect(func(a: int, ms: int, rel: bool): _upd_ammo(1, a, ms, rel))
			var cw := h.weapon_manager.get_current_weapon()
			if cw:
				_upd_wpn(1, cw, h.weapon_manager.get_current_ammo(), cw.mag_size)
		if p1_name_lbl:
			p1_name_lbl.text = "P1 • " + prof.display_name
		_upd_hp(1, h.current_health, h.max_health)
	else:
		hero_p2 = h
		if h.player_camera:
			# Ensure VP2 camera is set current inside VP2 World3D viewport camera tracking:
			# Because VP2 shares VP1 world_3d, instantiate a mirrored RemoteTransform Camera3D directly inside VP2!
			h.player_camera.current = false
			var p2_cam := Camera3D.new()
			p2_cam.name = "P2SplitCamera"
			p2_cam.fov = h.base_fov
			vp2.add_child(p2_cam)
			p2_cam.make_current()
			var rt := RemoteTransform3D.new()
			rt.name = "CamRemoteP2"
			h.player_camera.add_child(rt)
			rt.remote_path = rt.get_path_to(p2_cam)
			h.player_camera = p2_cam
		h.health_changed.connect(func(c: int, m: int): _upd_hp(2, c, m))
		h.ability_cooldown_updated.connect(func(r: float, _t: float, _n: String): _upd_cd(2, r))
		h.died.connect(func(): _on_hero_eliminated(2))
		if h.weapon_manager:
			h.weapon_manager.weapon_changed.connect(func(wp: WeaponProfile, a: int, ms: int): _upd_wpn(2, wp, a, ms))
			h.weapon_manager.ammo_changed.connect(func(a: int, ms: int, rel: bool): _upd_ammo(2, a, ms, rel))
			var cw2 := h.weapon_manager.get_current_weapon()
			if cw2:
				_upd_wpn(2, cw2, h.weapon_manager.get_current_ammo(), cw2.mag_size)
		if p2_name_lbl:
			p2_name_lbl.text = "P2 • " + prof.display_name
		_upd_hp(2, h.current_health, h.max_health)


func _face_yaw(h: HeroCharacter, yaw: float) -> void:
	if h.camera_pivot:
		h.camera_pivot.rotation.y = yaw
	if h.visual_root:
		h.visual_root.rotation.y = yaw


func _on_hero_eliminated(victim_idx: int) -> void:
	if match_over:
		return
	if victim_idx == 1:
		p2_score += 1
		_p1_respawn_t = RESPAWN_DELAY_SEC
		_show_feed("PLAYER 2 ELIMINATED PLAYER 1!")
		elimination_scored.emit(2, p1_score, p2_score)
	else:
		p1_score += 1
		_p2_respawn_t = RESPAWN_DELAY_SEC
		_show_feed("PLAYER 1 ELIMINATED PLAYER 2!")
		elimination_scored.emit(1, p1_score, p2_score)

	_refresh_scoreboard()
	if p1_score >= ELIMS_TO_WIN:
		_finish_match(1, "PLAYER 1 WINS THE SHOWDOWN!")
	elif p2_score >= ELIMS_TO_WIN:
		_finish_match(2, "PLAYER 2 WINS THE SHOWDOWN!")


func _resolve_timeout() -> void:
	if p1_score > p2_score:
		_finish_match(1, "TIME UP — PLAYER 1 WINS!")
	elif p2_score > p1_score:
		_finish_match(2, "TIME UP — PLAYER 2 WINS!")
	else:
		var hp1: int = hero_p1.current_health if hero_p1 else 0
		var hp2: int = hero_p2.current_health if hero_p2 else 0
		if hp1 > hp2:
			_finish_match(1, "TIEBREAKER HP — PLAYER 1 WINS!")
		elif hp2 > hp1:
			_finish_match(2, "TIEBREAKER HP — PLAYER 2 WINS!")
		else:
			_finish_match(0, "TIME UP — DRAW MATCH!")


func _finish_match(winner: int, title: String) -> void:
	match_over = true
	var p1_id: String = hero_p1.hero_profile.hero_id if hero_p1 and hero_p1.hero_profile else "hero_nova"
	var p2_id: String = hero_p2.hero_profile.hero_id if hero_p2 and hero_p2.hero_profile else "volt_striker"
	var p1_name: String = hero_p1.hero_profile.display_name if hero_p1 and hero_p1.hero_profile else "Player 1"
	var p2_name: String = hero_p2.hero_profile.display_name if hero_p2 and hero_p2.hero_profile else "Player 2"
	var pm: Variant = ProgressionCatalog.pm()
	if pm:
		pm.record_showdown_match(winner, p1_score, p2_score, p1_id, p2_id)
	if victory_title:
		victory_title.text = title
	if victory_stats:
		victory_stats.text = "FINAL SCORE:  P1  %d  —  %d  P2" % [p1_score, p2_score]
	if victory_overlay:
		victory_overlay.modulate.a = 0.0
		victory_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		victory_overlay.visible = true
	if result_overlay:
		var diff: Dictionary = ProgressionCatalog.diff_session_snapshot(_session_snap)
		var elapsed_s: int = int(maxf(0.0, MATCH_DURATION_SEC - time_remaining))
		result_overlay.show_result({
			"victory": true,
			"badge": "2P GUARDIAN SHOWDOWN COMPLETE",
			"title": title,
			"subtitle": "P1 (%s)  vs  P2 (%s)" % [p1_name, p2_name],
			"stats": [
				["P1 • " + p1_name, "%d ELIMINATIONS" % p1_score],
				["P2 • " + p2_name, "%d ELIMINATIONS" % p2_score],
				["MATCH DURATION", "%02d:%02d" % [elapsed_s / 60, elapsed_s % 60]],
				["XP EARNED", "+%d XP (LV.%d)" % [int(diff.get("xp_gained", 0)), int(diff.get("level", 1))]],
			],
			"diff": diff,
			"primary_text": "REMATCH",
			"primary_cb": restart_match,
			"secondary_text": "MODE SELECT",
		})
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	match_finished.emit(winner, p1_score, p2_score)


func _refresh_scoreboard() -> void:
	if score_p1_label:
		score_p1_label.text = "P1: %d / %d" % [p1_score, ELIMS_TO_WIN]
	if score_p2_label:
		score_p2_label.text = "P2: %d / %d" % [p2_score, ELIMS_TO_WIN]
	if timer_label:
		var sec := int(ceilf(time_remaining))
		timer_label.text = "%02d:%02d" % [sec / 60, sec % 60]


func _show_feed(msg: String) -> void:
	if not feed_label:
		return
	feed_label.text = msg
	feed_label.visible = true
	_feed_timer = 2.0


func _update_controller_banner() -> void:
	if not pad_status_label:
		return
	if Input.get_connected_joypads().size() > 0:
		pad_status_label.text = "P1: Mouse+WASD  |  P2: Gamepad + Arrow/JKL/KO Fallback"
	else:
		pad_status_label.text = "P1: Mouse+WASD  |  P2: Arrows + J/L Look + K Fire + I Sprint + Enter Jump + O Power + P Gun"


func _upd_hp(p: int, cur: int, mx: int) -> void:
	var lbl := p1_hp_lbl if p == 1 else p2_hp_lbl
	var bar := p1_hp_bar if p == 1 else p2_hp_bar
	if lbl:
		lbl.text = "%d/%d" % [cur, mx]
	if bar:
		bar.max_value = mx
		bar.value = cur


func _upd_cd(p: int, rem: float) -> void:
	var lbl := p1_cd_lbl if p == 1 else p2_cd_lbl
	if lbl:
		lbl.text = "POWER: READY" if rem <= 0.01 else "POWER: %.1fs" % rem


func _upd_wpn(p: int, wp: WeaponProfile, a: int, ms: int) -> void:
	var lbl := p1_wpn_lbl if p == 1 else p2_wpn_lbl
	if lbl and wp:
		lbl.text = "%s (%d/%d)" % [wp.display_name, a, ms]


func _upd_ammo(p: int, a: int, ms: int, rel: bool) -> void:
	var lbl := p1_wpn_lbl if p == 1 else p2_wpn_lbl
	if lbl:
		var prefix := lbl.text.split(" (")[0]
		lbl.text = "%s (RELOADING)" % prefix if rel else "%s (%d/%d)" % [prefix, a, ms]


func _return_to_menu() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if ResourceLoader.exists(MODE_SELECT_PATH):
		get_tree().change_scene_to_file(MODE_SELECT_PATH)
	else:
		get_tree().change_scene_to_file("res://scenes/ui/character_select.tscn")
