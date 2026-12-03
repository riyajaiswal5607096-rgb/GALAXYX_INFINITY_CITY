class_name SurvivalManager
extends Node3D
## Manages Alien Invasion — Survival Mode:
## Spawns the selected hero inside a compact containment arena, triggers escalating
## waves of Drones, Assault Robots, Elite Guardians, and Boss waves, tracks
## survival score & elapsed time, and presents Game Over / Restart / Mode Select.

signal wave_started(wave_number: int, enemy_count: int)
signal wave_cleared(wave_number: int)
signal survival_game_over(waves_survived: int, final_score: int)

const MODE_SELECT_PATH := "res://scenes/ui/mode_select.tscn"
const DRONE_SCENE := preload("res://scenes/combat/enemies/enemy_combat_drone.tscn")
const ROBOT_SCENE := preload("res://scenes/combat/enemies/enemy_assault_robot.tscn")
const ELITE_SCENE := preload("res://scenes/combat/enemies/enemy_elite_guardian.tscn")
const BOSS_SCENE := preload("res://scenes/combat/boss/void_colossus.tscn")

const SPAWN_PADS := [
	Vector3(-18.0, 0.25, -18.0),
	Vector3(18.0, 0.25, -18.0),
	Vector3(0.0, 0.25, -20.5),
	Vector3(-11.0, 0.25, -19.5),
	Vector3(11.0, 0.25, -19.5),
	Vector3(-19.5, 0.25, -4.0),
	Vector3(19.5, 0.25, -4.0),
]

@onready var enemy_container: Node3D = $EnemyContainer
@onready var hero_spawn: Marker3D = $HeroSpawnPoint

@onready var wave_label: Label = %WaveLabel
@onready var remaining_label: Label = %RemainingLabel
@onready var score_label: Label = %ScoreLabel
@onready var time_label: Label = %TimeLabel
@onready var banner_label: Label = %BannerLabel

@onready var hud_hero_name: Label = %HudHeroName
@onready var hud_health_label: Label = %HudHealthLabel
@onready var hud_health_bar: ProgressBar = %HudHealthBar
@onready var hud_ability_name: Label = %HudAbilityName
@onready var hud_cooldown_label: Label = %HudCooldownLabel
@onready var hud_cooldown_bar: ProgressBar = %HudCooldownBar
@onready var hud_weapon_name: Label = %HudWeaponName
@onready var hud_ammo_label: Label = %HudAmmoLabel
@onready var crosshair: Control = %Crosshair

@onready var boss_hud_panel: PanelContainer = %BossHudPanel
@onready var boss_hp_bar: ProgressBar = %BossHpBar
@onready var boss_shield_bar: ProgressBar = %BossShieldBar
@onready var boss_hp_label: Label = %BossHpLabel

@onready var game_over_overlay: ColorRect = %GameOverOverlay
@onready var final_stats_label: Label = %FinalStatsLabel
@onready var restart_btn: Button = %RestartButton
@onready var menu_btn: Button = %MenuButton

var hero: HeroCharacter = null
var current_wave: int = 0
var score: int = 0
var elapsed_time: float = 0.0
var enemies_remaining: int = 0
var is_game_over: bool = false

var _wave_delay_timer: float = 0.0
var _banner_timer: float = 0.0
var pause_menu: PauseMenu = null
var result_overlay: ResultOverlay = null
var _session_snap: Dictionary = {}


func _ready() -> void:
	SettingsManager.apply_to_engine(get_tree())
	_session_snap = ProgressionCatalog.capture_session_snapshot()
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.mode_title_text = "ALIEN INVASION SURVIVAL"
	pause_menu.custom_restart_callback = restart_survival
	add_child(pause_menu)
	result_overlay = ResultOverlay.new()
	result_overlay.name = "ResultOverlay"
	add_child(result_overlay)
	_spawn_hero()
	var hud_node := get_node_or_null("HUD")
	if hud_node:
		WeaponManager.ensure_hud_passthrough(hud_node)
	if hero:
		hero.grant_spawn_protection(3.5)
	if restart_btn:
		restart_btn.pressed.connect(restart_survival)
	if menu_btn:
		menu_btn.pressed.connect(_return_to_menu)
	_start_next_wave()


func _process(delta: float) -> void:
	if is_game_over:
		return
	elapsed_time += delta
	_refresh_top_hud()

	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and banner_label:
			banner_label.visible = false

	if _wave_delay_timer > 0.0:
		_wave_delay_timer -= delta
		if _wave_delay_timer <= 0.0:
			_start_next_wave()


func restart_survival() -> void:
	get_tree().reload_current_scene()


func get_survival_state() -> Dictionary:
	return {
		"wave": current_wave,
		"score": score,
		"elapsed_time": elapsed_time,
		"enemies_remaining": enemies_remaining,
		"is_game_over": is_game_over,
		"hero_hp": hero.current_health if hero else 0,
	}


func _spawn_hero() -> void:
	for old in get_tree().get_nodes_in_group("active_player_hero"):
		old.queue_free()

	var loadout := HeroDatabase.load_loadout()
	var prof := HeroDatabase.get_hero(String(loadout.get("hero_id", "hero_nova")))
	if not prof:
		return
	var packed := load(prof.scene_path) as PackedScene
	if not packed:
		return
	var h := packed.instantiate() as HeroCharacter
	if not h:
		return
	h.name = "SurvivalHero"
	h.add_to_group("active_player_hero")
	h.position = hero_spawn.global_position if hero_spawn else Vector3(0.0, 0.14, 12.0)
	add_child(h)
	h.apply_customization(int(loadout.get("variant_idx", 0)), int(loadout.get("preset_idx", 0)))
	var pm: Variant = ProgressionCatalog.pm()
	if pm:
		var eq_suit: Dictionary = pm.get_equipped_suit(prof.hero_id)
		if int(loadout.get("variant_idx", 0)) == int(eq_suit.get("variant_idx", 0)):
			h.apply_suit_dict(eq_suit, int(loadout.get("preset_idx", 0)))
	hero = h

	hero.health_changed.connect(_on_hero_health_changed)
	hero.ability_cooldown_updated.connect(_on_ability_cooldown_updated)
	hero.died.connect(_on_hero_died)
	hero.powerups_updated.connect(func(summary: String, _map: Dictionary):
		if not summary.is_empty():
			_show_banner(summary, 1.8)
	)
	if hero.weapon_manager:
		hero.weapon_manager.weapon_changed.connect(_on_weapon_changed)
		hero.weapon_manager.ammo_changed.connect(_on_ammo_changed)
		hero.weapon_manager.hit_confirmed.connect(_on_hit_confirmed)
		var cw := hero.weapon_manager.get_current_weapon()
		if cw:
			_on_weapon_changed(cw, hero.weapon_manager.get_current_ammo(), cw.mag_size)

	if hud_hero_name:
		hud_hero_name.text = prof.display_name
		hud_hero_name.add_theme_color_override("font_color", prof.accent_color)
	if hud_ability_name:
		hud_ability_name.text = "[Q] " + prof.ability_name
	_on_hero_health_changed(hero.current_health, hero.max_health)
	_on_ability_cooldown_updated(0.0, prof.ability_cooldown, prof.ability_name)


func _start_next_wave() -> void:
	if is_game_over:
		return
	current_wave += 1
	enemies_remaining = 0
	if boss_hud_panel:
		boss_hud_panel.visible = false

	var plan := _build_wave_composition(current_wave)
	for i in range(plan.size()):
		var unit_type: String = String(plan[i])
		var pad: Vector3 = SPAWN_PADS[i % SPAWN_PADS.size()]
		var jitter := Vector3(randf_range(-1.4, 1.4), 0.0, randf_range(-1.4, 1.4))
		if unit_type == "void_colossus":
			_spawn_boss_unit(Vector3(0.0, 0.14, -14.0))
		else:
			_spawn_enemy_unit(unit_type, pad + jitter, i)

	_show_banner("WAVE %d INCOMING! (%d HOSTILES)" % [current_wave, enemies_remaining], 2.4)
	_spawn_wave_powerups()
	_refresh_top_hud()
	wave_started.emit(current_wave, enemies_remaining)


func _spawn_wave_powerups() -> void:
	for c in enemy_container.get_children():
		if c is PowerUpPickup:
			c.queue_free()
	var left_pu := PowerUpPickup.new()
	left_pu.powerup_type = PowerUpPickup.PowerUpType.HEALTH_RESTORE if (current_wave % 2 == 1) else PowerUpPickup.PowerUpType.TEMP_SHIELD
	left_pu.lifetime_sec = 0.0
	left_pu.position = Vector3(-15.0, 0.14, 0.0)
	enemy_container.add_child(left_pu)

	var right_pu := PowerUpPickup.new()
	right_pu.powerup_type = PowerUpPickup.PowerUpType.DAMAGE_BOOST if (current_wave % 2 == 1) else PowerUpPickup.PowerUpType.SPEED_BOOST
	right_pu.lifetime_sec = 0.0
	right_pu.position = Vector3(15.0, 0.14, 0.0)
	enemy_container.add_child(right_pu)


func _build_wave_composition(wave_num: int) -> Array[String]:
	var units: Array[String] = []
	match wave_num:
		1:
			units = ["combat_drone", "combat_drone", "combat_drone", "combat_drone"]
		2:
			units = ["combat_drone", "combat_drone", "combat_drone", "assault_robot", "assault_robot"]
		3:
			units = ["combat_drone", "combat_drone", "combat_drone", "assault_robot", "assault_robot", "elite_guardian"]
		4:
			units = ["combat_drone", "combat_drone", "combat_drone", "assault_robot", "assault_robot", "assault_robot", "elite_guardian", "elite_guardian"]
		_:
			var total := mini(10, 4 + wave_num)
			var is_boss_wave := (wave_num % 5 == 0)
			if is_boss_wave:
				total = mini(6, total)
			for i in range(total):
				if i % 4 == 3:
					units.append("elite_guardian")
				elif i % 2 == 1:
					units.append("assault_robot")
				else:
					units.append("combat_drone")
			if is_boss_wave:
				units.append("void_colossus")
	return units


func _spawn_enemy_unit(enemy_type: String, spawn_pos: Vector3, idx: int) -> void:
	var packed := DRONE_SCENE
	var pts := 100
	match enemy_type:
		"assault_robot":
			packed = ROBOT_SCENE
			pts = 200
		"elite_guardian":
			packed = ELITE_SCENE
			pts = 350

	var enemy := packed.instantiate() as EnemyBase
	if not enemy:
		return
	enemy.name = "Wave%d_%s_%d" % [current_wave, enemy_type, idx]
	enemy.position = Vector3(spawn_pos.x, 2.0 if enemy_type == "combat_drone" else 0.14, spawn_pos.z)
	enemy.detection_range = 48.0
	enemy.patrol_radius = 14.0
	enemy.defeated.connect(func(_e: EnemyBase):
		_on_unit_defeated(pts)
	)
	enemy_container.add_child(enemy)
	enemy.apply_wave_scaling(current_wave)
	enemies_remaining += 1


func _spawn_boss_unit(spawn_pos: Vector3) -> void:
	var boss := BOSS_SCENE.instantiate() as VoidColossus
	if not boss:
		return
	boss.name = "Wave%d_VoidColossus" % current_wave
	boss.position = spawn_pos
	boss.engage_radius = 48.0
	boss.reset_radius = 80.0
	boss.boss_health_changed.connect(_on_boss_health_changed)
	boss.boss_defeated.connect(func():
		if boss_hud_panel:
			boss_hud_panel.visible = false
		_on_unit_defeated(1000)
	)
	enemy_container.add_child(boss)
	enemies_remaining += 1
	if boss_hud_panel:
		boss_hud_panel.visible = true
	_on_boss_health_changed(boss.max_hp, boss.max_hp, boss.max_shield, boss.max_shield, "BOSS WAVE")


func _on_unit_defeated(points: int) -> void:
	if is_game_over:
		return
	score += points
	enemies_remaining = maxi(0, enemies_remaining - 1)
	if enemies_remaining == 0:
		score += 250 * current_wave
		_show_banner("WAVE %d CLEARED! +%d BONUS" % [current_wave, 250 * current_wave], 2.2)
		var pm: Variant = ProgressionCatalog.pm()
		if pm:
			pm.record_survival_wave_cleared(current_wave, score)
		wave_cleared.emit(current_wave)
		_wave_delay_timer = 2.4
	_refresh_top_hud()


func _on_hero_died() -> void:
	is_game_over = true
	if boss_hud_panel:
		boss_hud_panel.visible = false
	var pm: Variant = ProgressionCatalog.pm()
	if pm:
		pm.record_survival_run_end(current_wave, score)
	if final_stats_label:
		final_stats_label.text = "WAVES REACHED: %d\nFINAL SCORE: %d\nTIME SURVIVED: %s" % [current_wave, score, _format_time(elapsed_time)]
	if game_over_overlay:
		game_over_overlay.modulate.a = 0.0
		game_over_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		game_over_overlay.visible = true
	if result_overlay:
		var diff: Dictionary = ProgressionCatalog.diff_session_snapshot(_session_snap)
		var hname: String = hero.hero_profile.display_name if hero and hero.hero_profile else "Guardian"
		result_overlay.show_result({
			"victory": false,
			"badge": "SURVIVAL RUN COMPLETE",
			"title": "FALLEN IN THE ARENA",
			"subtitle": "%s defended Infinity Containment against escalating alien waves." % hname,
			"stats": [
				["ACTIVE HERO", hname],
				["WAVES REACHED", "WAVE %d" % current_wave],
				["FINAL SCORE", str(score)],
				["TIME SURVIVED", _format_time(elapsed_time)],
				["XP EARNED", "+%d XP (LV.%d)" % [int(diff.get("xp_gained", 0)), int(diff.get("level", 1))]],
			],
			"diff": diff,
			"primary_text": "RETRY SURVIVAL",
			"primary_cb": restart_survival,
			"secondary_text": "MODE SELECT",
		})
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	survival_game_over.emit(current_wave, score)


func _refresh_top_hud() -> void:
	if wave_label:
		wave_label.text = "WAVE %d" % current_wave
	if remaining_label:
		remaining_label.text = "HOSTILES: %d" % enemies_remaining
	if score_label:
		score_label.text = "SCORE: %d" % score
	if time_label:
		time_label.text = "TIME %s" % _format_time(elapsed_time)


func _format_time(sec: float) -> String:
	var total := int(sec)
	return "%02d:%02d" % [total / 60, total % 60]


func _show_banner(msg: String, duration: float) -> void:
	if not banner_label:
		return
	banner_label.text = msg
	banner_label.visible = true
	_banner_timer = duration


func _on_hero_health_changed(cur: int, max_hp: int) -> void:
	if hud_health_label:
		hud_health_label.text = "%d / %d HP" % [cur, max_hp]
	if hud_health_bar:
		hud_health_bar.max_value = max_hp
		hud_health_bar.value = cur


func _on_ability_cooldown_updated(rem: float, total: float, _aname: String) -> void:
	if hud_cooldown_bar:
		hud_cooldown_bar.max_value = maxf(total, 0.01)
		hud_cooldown_bar.value = maxf(0.0, total - rem)
	if hud_cooldown_label:
		hud_cooldown_label.text = "READY" if rem <= 0.01 else "%.1fs" % rem


func _on_weapon_changed(prof: WeaponProfile, ammo: int, mag_size: int) -> void:
	if hud_weapon_name and prof:
		hud_weapon_name.text = "[%d] %s" % [prof.slot_index, prof.display_name]
		hud_weapon_name.add_theme_color_override("font_color", prof.beam_color)
	_on_ammo_changed(ammo, mag_size, false)


func _on_ammo_changed(ammo: int, mag_size: int, is_reloading: bool) -> void:
	if hud_ammo_label:
		hud_ammo_label.text = "RELOADING..." if is_reloading else "%d / %d" % [ammo, mag_size]


func _on_hit_confirmed(_dmg: int, _killed: bool) -> void:
	if not crosshair:
		return
	for rect in crosshair.get_children():
		if rect is ColorRect:
			(rect as ColorRect).color = Color(1.0, 0.3, 0.55, 1.0)
	var t := get_tree().create_timer(0.08)
	t.timeout.connect(func():
		if is_instance_valid(crosshair):
			for rect in crosshair.get_children():
				if rect is ColorRect:
					(rect as ColorRect).color = Color(0.15, 0.95, 1.0, 0.8)
	)


func _on_boss_health_changed(hp: int, max_hp: int, shield: int, max_sh: int, _status: String) -> void:
	if boss_hud_panel:
		boss_hud_panel.visible = true
	if boss_hp_label:
		boss_hp_label.text = "%d / %d" % [hp, max_hp]
	if boss_hp_bar:
		boss_hp_bar.max_value = max_hp
		boss_hp_bar.value = hp
	if boss_shield_bar:
		boss_shield_bar.max_value = max_sh
		boss_shield_bar.value = shield
		boss_shield_bar.visible = shield > 0


func _return_to_menu() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if ResourceLoader.exists(MODE_SELECT_PATH):
		get_tree().change_scene_to_file(MODE_SELECT_PATH)
	else:
		get_tree().change_scene_to_file("res://scenes/ui/character_select.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P):
		if pause_menu and not is_game_over:
			pause_menu.open_pause("ALIEN INVASION SURVIVAL", true)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		_return_to_menu()
