class_name WorldManager
extends Node3D
## Master coordinator for Infinity City:
## Builds the modular road network & skyline, streams CityCell districts,
## manages ambient hover traffic & sidewalk pedestrians, spawns the selected hero
## with weapons & abilities, runs enemy encounter zones, Void Colossus boss,
## MissionManager objectives, Respawn lifecycle, and unified HUD.

const CHARACTER_SELECT_PATH := "res://scenes/ui/character_select.tscn"
const MODE_SELECT_PATH := "res://scenes/ui/mode_select.tscn"
const BOSS_ARENA_SCENE_PATH := "res://scenes/combat/boss/boss_arena_zone.tscn"

const ROAD_STRAIGHT_SCENE := preload("res://scenes/world/infinity_city/roads/road_straight.tscn")
const ROAD_INTERSECTION_SCENE := preload("res://scenes/world/infinity_city/roads/road_intersection.tscn")
const ROAD_CURVE_SCENE := preload("res://scenes/world/infinity_city/roads/road_curve.tscn")
const PROP_BARRIER_SCENE := preload("res://scenes/world/infinity_city/props/prop_city_barrier.tscn")

const BLOCK_SCENES := {
	Vector2i(0, 0): {"scene": "res://scenes/world/infinity_city/districts/block_central_plaza.tscn", "zone": "Central Plaza", "keep": true, "proxy_h": 14.0},
	Vector2i(0, -1): {"scene": "res://scenes/world/infinity_city/districts/block_nexus_landmark.tscn", "zone": "Nexus Spire Plaza", "keep": true, "proxy_h": 76.0},
	Vector2i(-1, 0): {"scene": "res://scenes/world/infinity_city/districts/block_cyber_park.tscn", "zone": "Verdant Cyber Park", "keep": true, "proxy_h": 8.0},
	Vector2i(1, 0): {"scene": "res://scenes/world/infinity_city/districts/block_shopping_street.tscn", "zone": "Neon Shopping Street", "keep": true, "proxy_h": 24.0},
	Vector2i(0, 1): {"scene": "res://scenes/world/infinity_city/districts/block_south_gateway.tscn", "zone": "Hero Command Gateway", "keep": true, "proxy_h": 24.0},
	Vector2i(-1, -1): {"scene": "res://scenes/world/infinity_city/districts/block_corporate_heights.tscn", "zone": "Northwest Corporate Heights", "keep": true, "proxy_h": 54.0},
	Vector2i(1, -1): {"scene": "res://scenes/world/infinity_city/districts/block_corporate_heights.tscn", "zone": "Northeast Tech Quarter", "keep": true, "proxy_h": 54.0},
	Vector2i(-1, 1): {"scene": "res://scenes/world/infinity_city/districts/block_midtown_civic.tscn", "zone": "Southwest Civic Sector", "keep": true, "proxy_h": 26.0},
	Vector2i(1, 1): {"scene": "res://scenes/world/infinity_city/districts/block_midtown_civic.tscn", "zone": "Southeast Midtown Arcade", "keep": true, "proxy_h": 26.0},
	Vector2i(0, -2): {"scene": BOSS_ARENA_SCENE_PATH, "zone": "Void Containment Arena", "keep": false, "proxy_h": 12.0},
	Vector2i(4, 0): {"scene": "res://scenes/world/infinity_city/districts/block_industrial_reactor.tscn", "zone": "Quantum Reactor Core", "keep": false, "proxy_h": 22.0},
	Vector2i(3, -1): {"scene": "res://scenes/world/infinity_city/districts/block_industrial_research.tscn", "zone": "Alien Research Sector", "keep": false, "proxy_h": 18.0},
}

@onready var road_network: Node3D = $RoadNetwork
@onready var distant_skyline: Node3D = $DistantSkyline
@onready var streaming_manager: CityStreamingManager = $CityStreaming
@onready var hero_spawn_point: Marker3D = $HeroSpawnPoint

@onready var subtitle_label: Label = %SubtitleLabel
@onready var hud_hero_name: Label = %HudHeroName
@onready var hud_health_label: Label = %HudHealthLabel
@onready var hud_health_bar: ProgressBar = %HudHealthBar
@onready var hud_ability_name: Label = %HudAbilityName
@onready var hud_cooldown_label: Label = %HudCooldownLabel
@onready var hud_cooldown_bar: ProgressBar = %HudCooldownBar
@onready var hud_status_badge: Label = %HudStatusBadge

@onready var hud_weapon_name: Label = %HudWeaponName
@onready var hud_ammo_label: Label = %HudAmmoLabel
@onready var mission_header: Label = %MissionHeader
@onready var mission_list_box: VBoxContainer = %MissionListBox
@onready var toast_banner: Label = %ToastBanner
@onready var crosshair: Control = %Crosshair
@onready var hud_layer: CanvasLayer = $HUD

@onready var boss_hud_panel: PanelContainer = %BossHudPanel
@onready var boss_hp_label: Label = %BossHpLabel
@onready var boss_shield_bar: ProgressBar = %BossShieldBar
@onready var boss_hp_bar: ProgressBar = %BossHpBar
@onready var boss_status_label: Label = %BossStatusLabel

@onready var death_overlay: ColorRect = %DeathOverlay
@onready var respawn_btn: Button = %RespawnButton
@onready var return_select_btn: Button = %ReturnSelectButton

@onready var city_navigation: CityNavigation = %MinimapWidget
@onready var nav_district_label: Label = %DistrictNameLabel
@onready var nav_zone_label: Label = %ZoneNameLabel
@onready var nav_coords_label: Label = %CoordsLabel
@onready var nav_nearest_label: Label = %NearestLabel
@onready var nav_obj_dist_label: Label = %ObjDistLabel

var hero: HeroCharacter = null
var traffic_manager: CityTrafficManager = null
var pedestrian_manager: CityPedestrianManager = null
var enemy_spawner: EnemySpawnManager = null
var mission_manager: MissionManager = null
var story_overlay: StoryOverlay = null
var pause_menu: PauseMenu = null
var result_overlay: ResultOverlay = null

var _spawned_once: bool = false
var _toast_timer: float = 0.0
var _landmark_timer: float = 0.0
var _connected_boss: VoidColossus = null
var _active_mode: int = GameModeConfig.Mode.FREE_ROAM
var _active_mission_idx: int = 0
var _session_snap: Dictionary = {}
var _session_start_msec: int = 0


func _ready() -> void:
	SettingsManager.apply_to_engine(get_tree())
	_active_mode = GameModeConfig.get_active_mode()
	_active_mission_idx = GameModeConfig.get_mission_idx()
	_session_snap = ProgressionCatalog.capture_session_snapshot()
	_session_start_msec = Time.get_ticks_msec()
	_apply_quality_budgets()

	_build_road_network()
	_build_distant_skyline()
	_setup_world_cells()

	var spawn_pos := _get_initial_spawn_position()
	streaming_manager.warmup_around(spawn_pos)
	streaming_manager.active_zone_changed.connect(_on_active_zone_changed)
	streaming_manager.cell_loaded.connect(_on_cell_loaded)

	_spawn_selected_hero(spawn_pos)
	_setup_city_life()
	_spawn_world_powerups()
	_setup_story_overlay()
	_setup_pause_and_result_ui()
	_setup_combat_and_missions()
	_connect_ui_buttons()
	if hud_layer:
		WeaponManager.ensure_hud_passthrough(hud_layer)
	_try_bind_boss()

	if hero:
		hero.grant_spawn_protection(4.0)
		streaming_manager.set_target(hero)
		if city_navigation:
			city_navigation.bind_hud(hero, nav_district_label, nav_zone_label, nav_coords_label, nav_nearest_label, nav_obj_dist_label)
			var gx: int = int(round(spawn_pos.x / 50.0))
			var gz: int = int(round(spawn_pos.z / 50.0))
			var init_cell := streaming_manager.get_cell_at_grid(Vector2i(gx, gz))
			if init_cell:
				city_navigation.set_zone_text(init_cell.district_name, init_cell.zone_label)
			else:
				city_navigation.set_zone_text("Infinity Central District", "Central Plaza")
			if mission_manager:
				city_navigation.set_active_objectives(mission_manager.get_active_objectives())
		print("GALAXYX: INFINITY CITY READY! Mode=", _active_mode, " Hero=", hero.hero_profile.display_name if hero.hero_profile else "Hero", " Pos=", hero.global_position)


func _apply_quality_budgets() -> void:
	var cfg := SettingsManager.load_settings()
	var q: int = int(cfg.get("graphics_quality", 1))
	if streaming_manager:
		match q:
			0:
				streaming_manager.full_load_radius = 75.0
				streaming_manager.unload_radius = 105.0
			2:
				streaming_manager.full_load_radius = 110.0
				streaming_manager.unload_radius = 142.0
			_:
				streaming_manager.full_load_radius = 90.0
				streaming_manager.unload_radius = 122.0
	if traffic_manager:
		traffic_manager.max_active_distance = 110.0 if q == 0 else (175.0 if q == 2 else 145.0)
	if pedestrian_manager:
		pedestrian_manager.max_active_distance = 60.0 if q == 0 else (96.0 if q == 2 else 82.0)


func _get_initial_spawn_position() -> Vector3:
	if _active_mode == GameModeConfig.Mode.STORY_CAMPAIGN:
		match _active_mission_idx:
			1:
				return Vector3(34.0, 0.14, 0.0)
			2:
				return Vector3(176.0, 0.14, 0.0)
			3:
				return Vector3(150.0, 0.14, -26.0)
			4:
				return Vector3(0.0, 0.14, -76.0)
			5:
				return Vector3(176.0, 0.14, 6.0)
	return hero_spawn_point.global_position if hero_spawn_point else Vector3(0.0, 0.14, 12.5)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and toast_banner:
			toast_banner.visible = false
	_landmark_timer += delta
	if _landmark_timer >= 0.45 and hero and is_instance_valid(hero):
		var pm: Variant = ProgressionCatalog.pm()
		if pm:
			_landmark_timer = 0.0
			var hp := hero.global_position
			for lm in ProgressionCatalog.EXPLORER_LANDMARKS:
				var lpos := lm["pos"] as Vector3
				if Vector2(hp.x - lpos.x, hp.z - lpos.z).length() <= 18.0:
					pm.discover_landmark(String(lm["id"]), String(lm["name"]))


func _spawn_world_powerups() -> void:
	var spots := [
		{"type": PowerUpPickup.PowerUpType.HEALTH_RESTORE, "pos": Vector3(-12.0, 0.14, 12.0)},
		{"type": PowerUpPickup.PowerUpType.DAMAGE_BOOST, "pos": Vector3(50.0, 0.14, -14.0)},
		{"type": PowerUpPickup.PowerUpType.ENERGY_BOOST, "pos": Vector3(186.0, 0.14, 10.0)},
	]
	for sp in spots:
		var pu := PowerUpPickup.new()
		pu.powerup_type = int(sp["type"])
		pu.lifetime_sec = 0.0
		pu.position = sp["pos"] as Vector3
		add_child(pu)


func _setup_city_life() -> void:
	var cfg := SettingsManager.load_settings()
	var q: int = int(cfg.get("graphics_quality", 1))
	traffic_manager = CityTrafficManager.new()
	traffic_manager.name = "CityTraffic"
	traffic_manager.max_active_distance = 110.0 if q == 0 else (175.0 if q == 2 else 145.0)
	add_child(traffic_manager)
	traffic_manager.set_target(hero)

	pedestrian_manager = CityPedestrianManager.new()
	pedestrian_manager.name = "CityPedestrians"
	pedestrian_manager.max_active_distance = 60.0 if q == 0 else (96.0 if q == 2 else 82.0)
	add_child(pedestrian_manager)
	pedestrian_manager.set_target(hero)


func _setup_story_overlay() -> void:
	if not hud_layer:
		return
	story_overlay = StoryOverlay.new()
	story_overlay.name = "StoryOverlay"
	hud_layer.add_child(story_overlay)
	story_overlay.dismissed.connect(_on_story_overlay_dismissed)
	story_overlay.next_mission_requested.connect(_on_next_campaign_mission_requested)
	story_overlay.return_menu_requested.connect(_return_to_mode_select)


func _setup_pause_and_result_ui() -> void:
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.mode_title_text = "STORY CAMPAIGN" if _active_mode == GameModeConfig.Mode.STORY_CAMPAIGN else "CITY FREE ROAM"
	add_child(pause_menu)

	result_overlay = ResultOverlay.new()
	result_overlay.name = "ResultOverlay"
	add_child(result_overlay)


func _format_session_time() -> String:
	var sec: int = int(maxi(0, (Time.get_ticks_msec() - _session_start_msec) / 1000))
	return "%02d:%02d" % [sec / 60, sec % 60]


func _setup_combat_and_missions() -> void:
	enemy_spawner = EnemySpawnManager.new()
	enemy_spawner.name = "EnemySpawnManager"
	add_child(enemy_spawner)
	enemy_spawner.setup(streaming_manager, hero)

	mission_manager = MissionManager.new()
	mission_manager.name = "MissionManager"
	add_child(mission_manager)
	mission_manager.objectives_updated.connect(_on_objectives_updated)
	mission_manager.objective_completed.connect(_on_objective_completed)
	mission_manager.all_objectives_completed.connect(_on_all_objectives_completed)
	mission_manager.crystal_collected.connect(_on_crystal_collected)
	mission_manager.campaign_mission_briefing.connect(_on_campaign_briefing)
	mission_manager.campaign_mission_completed.connect(_on_campaign_mission_completed)

	if _active_mode == GameModeConfig.Mode.STORY_CAMPAIGN:
		mission_manager.setup_campaign_mission(_active_mission_idx, self, enemy_spawner)
	else:
		if mission_header:
			mission_header.text = "ACTIVE DISTRICT OBJECTIVES"
		mission_manager.setup(self, enemy_spawner)


func _connect_ui_buttons() -> void:
	if respawn_btn:
		respawn_btn.pressed.connect(respawn_player)
	if return_select_btn:
		return_select_btn.pressed.connect(_return_to_mode_select)


func _on_cell_loaded(grid_coords: Vector2i, _zone_label: String) -> void:
	if grid_coords == Vector2i(0, -2):
		call_deferred("_try_bind_boss")


func _try_bind_boss() -> void:
	var boss := find_child("VoidColossus", true, false) as VoidColossus
	if not boss or boss == _connected_boss:
		return
	_connected_boss = boss
	boss.boss_engaged.connect(func(_b: VoidColossus):
		if boss_hud_panel:
			boss_hud_panel.visible = true
	)
	boss.boss_disengaged.connect(func():
		if boss_hud_panel:
			boss_hud_panel.visible = false
	)
	boss.boss_health_changed.connect(_on_boss_health_changed)
	boss.boss_defeated.connect(_on_boss_defeated)


func _on_boss_health_changed(hp: int, max_hp: int, shield: int, max_sh: int, status_text: String) -> void:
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
	if boss_status_label:
		boss_status_label.text = status_text


func _on_boss_defeated() -> void:
	if boss_hud_panel:
		boss_hud_panel.visible = false
	_show_toast("VICTORY! THE VOID COLOSSUS DEFEATED!", 4.5)
	if mission_manager and mission_manager.is_campaign_mode:
		mission_manager.on_boss_defeated_in_campaign()
	elif result_overlay:
		var diff: Dictionary = ProgressionCatalog.diff_session_snapshot(_session_snap)
		var hname: String = hero.hero_profile.display_name if hero and hero.hero_profile else "Guardian"
		result_overlay.show_result({
			"victory": true,
			"badge": "BOSS ENCOUNTER VICTORY",
			"title": "THE VOID COLOSSUS DEFEATED",
			"subtitle": "%s neutralized the apex threat in North Containment Arena." % hname,
			"stats": [
				["ACTIVE HERO", hname],
				["TIME ELAPSED", _format_session_time()],
				["ELIMINATIONS THIS SESSION", str(int(diff.get("kills_gained", 0)))],
				["XP EARNED", "+%d XP (LV.%d)" % [int(diff.get("xp_gained", 0)), int(diff.get("level", 1))]],
			],
			"diff": diff,
			"primary_text": "CONTINUE FREE ROAM",
			"primary_cb": func():
				if hero and DisplayServer.get_name() != "headless":
					hero.set_mouse_captured(true),
			"secondary_text": "MODE SELECT",
		})


func _on_campaign_briefing(tag: String, title: String, dialogue: String) -> void:
	if mission_header and mission_manager:
		mission_header.text = "CRYSTALS: %d / 6  •  %s" % [mission_manager.crystals_count, title]
	if story_overlay:
		story_overlay.show_briefing(tag, title, dialogue)
	if hero and DisplayServer.get_name() != "headless":
		hero.set_mouse_captured(false)


func _on_story_overlay_dismissed() -> void:
	if hero and DisplayServer.get_name() != "headless":
		hero.set_mouse_captured(true)


func _on_crystal_collected(crystal_idx: int, total_collected: int) -> void:
	if mission_header:
		var mcfg: Dictionary = MissionManager.CAMPAIGN_DATA[mission_manager.current_mission_idx]
		mission_header.text = "CRYSTALS: %d / 6  •  %s" % [total_collected, String(mcfg["title"])]
	_show_toast("ENERGY CRYSTAL %d / 6 RECOVERED!" % crystal_idx, 3.8)


func _on_campaign_mission_completed(mission_idx: int, title: String, summary: String, is_final: bool) -> void:
	_active_mission_idx = mission_idx
	if hero:
		hero.set_mouse_captured(false)
	if result_overlay:
		var diff: Dictionary = ProgressionCatalog.diff_session_snapshot(_session_snap)
		var hname: String = hero.hero_profile.display_name if hero and hero.hero_profile else "Guardian"
		var crystals: int = mission_manager.crystals_count if mission_manager else (mission_idx + 1)
		result_overlay.show_result({
			"victory": true,
			"badge": "GALAXYX CAMPAIGN VICTORY" if is_final else "MISSION %d / 6 COMPLETE" % (mission_idx + 1),
			"title": title,
			"subtitle": summary,
			"stats": [
				["ACTIVE HERO", hname],
				["ENERGY CRYSTALS", "%d / 6 RECOVERED" % crystals],
				["TIME ELAPSED", _format_session_time()],
				["XP EARNED", "+%d XP (LV.%d)" % [int(diff.get("xp_gained", 0)), int(diff.get("level", 1))]],
			],
			"diff": diff,
			"primary_text": "REPLAY CAMPAIGN" if is_final else "NEXT MISSION",
			"primary_cb": _on_next_campaign_mission_requested,
			"secondary_text": "MODE SELECT",
		})
	elif story_overlay:
		story_overlay.show_mission_complete(title, summary, is_final)


func _on_next_campaign_mission_requested() -> void:
	if not mission_manager:
		return
	if mission_manager.current_mission_idx >= MissionManager.CAMPAIGN_DATA.size() - 1:
		var loadout := HeroDatabase.load_loadout()
		CampaignSave.start_new_game(
			String(loadout.get("hero_id", "hero_nova")),
			int(loadout.get("variant_idx", 0)),
			int(loadout.get("preset_idx", 0))
		)
		GameModeConfig.set_active_mode(GameModeConfig.Mode.STORY_CAMPAIGN, 0)
	else:
		GameModeConfig.set_active_mode(GameModeConfig.Mode.STORY_CAMPAIGN, mission_manager.current_mission_idx + 1)
	get_tree().reload_current_scene()


func _return_to_mode_select() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if ResourceLoader.exists(MODE_SELECT_PATH):
		get_tree().change_scene_to_file(MODE_SELECT_PATH)
	else:
		get_tree().change_scene_to_file(CHARACTER_SELECT_PATH)


func _build_road_network() -> void:
	if not road_network:
		return
	var inner_roads := [-75.0, -25.0, 25.0, 75.0]
	var outer_ring := [-125.0, 125.0]
	var all_roads := [-125.0, -75.0, -25.0, 25.0, 75.0, 125.0]

	for rx in all_roads:
		for rz in all_roads:
			if absf(rx) > 100.0 and absf(rz) > 100.0:
				continue
			var junc := ROAD_INTERSECTION_SCENE.instantiate()
			junc.position = Vector3(rx, 0.0, rz)
			road_network.add_child(junc)

	var block_coords := [-100.0, -50.0, 0.0, 50.0, 100.0]
	for rx in inner_roads:
		for bz in block_coords:
			var seg_ns := ROAD_STRAIGHT_SCENE.instantiate()
			seg_ns.position = Vector3(rx, 0.0, bz)
			road_network.add_child(seg_ns)

	for rz in inner_roads:
		for bx in block_coords:
			var seg_ew := ROAD_STRAIGHT_SCENE.instantiate()
			seg_ew.position = Vector3(bx, 0.0, rz)
			seg_ew.rotation.y = PI * 0.5
			road_network.add_child(seg_ew)

	for rx in outer_ring:
		for bz in [-50.0, 0.0, 50.0]:
			var ring_ns := ROAD_STRAIGHT_SCENE.instantiate()
			ring_ns.position = Vector3(rx, 0.0, bz)
			road_network.add_child(ring_ns)
		for sign_z in [-1.0, 1.0]:
			var conn_ns := ROAD_STRAIGHT_SCENE.instantiate()
			conn_ns.position = Vector3(rx, 0.0, sign_z * 94.0)
			conn_ns.scale = Vector3(1.0, 1.0, 26.0 / 38.0)
			road_network.add_child(conn_ns)

	for rz in outer_ring:
		for bx in [-50.0, 0.0, 50.0]:
			var ring_ew := ROAD_STRAIGHT_SCENE.instantiate()
			ring_ew.position = Vector3(bx, 0.0, rz)
			ring_ew.rotation.y = PI * 0.5
			road_network.add_child(ring_ew)
		for sign_x in [-1.0, 1.0]:
			var conn_ew := ROAD_STRAIGHT_SCENE.instantiate()
			conn_ew.position = Vector3(sign_x * 94.0, 0.0, rz)
			conn_ew.rotation.y = PI * 0.5
			conn_ew.scale = Vector3(1.0, 1.0, 26.0 / 38.0)
			road_network.add_child(conn_ew)

	var curve_defs := [
		{"pos": Vector3(107.0, 0.0, 107.0), "rot": 0.0},
		{"pos": Vector3(-107.0, 0.0, 107.0), "rot": -PI * 0.5},
		{"pos": Vector3(-107.0, 0.0, -107.0), "rot": PI},
		{"pos": Vector3(107.0, 0.0, -107.0), "rot": PI * 0.5},
	]
	for cd in curve_defs:
		var rc := ROAD_CURVE_SCENE.instantiate() as RoadCurveBuilder
		rc.inner_radius = 12.0
		rc.road_width = 12.0
		rc.position = cd["pos"]
		rc.rotation.y = cd["rot"]
		road_network.add_child(rc)

	for offset in [-50.0, 0.0, 50.0]:
		for side in [-1.0, 1.0]:
			var bar_ns := PROP_BARRIER_SCENE.instantiate()
			bar_ns.position = Vector3(offset, 0.0, side * 131.6)
			road_network.add_child(bar_ns)
		var bar_w := PROP_BARRIER_SCENE.instantiate()
		bar_w.position = Vector3(-131.6, 0.0, offset)
		bar_w.rotation.y = PI * 0.5
		road_network.add_child(bar_w)

		var bar_e := PROP_BARRIER_SCENE.instantiate()
		bar_e.position = Vector3(281.6, 0.0, offset)
		bar_e.rotation.y = PI * 0.5
		road_network.add_child(bar_e)

	# Quantum Industrial Docks East Road Grid (X=125..275, Z=-75..+75)
	var docks_roads_x := [175.0, 225.0, 275.0]
	var docks_roads_z := [-75.0, -25.0, 25.0, 75.0]
	for dx in docks_roads_x:
		for dz in docks_roads_z:
			var dj := ROAD_INTERSECTION_SCENE.instantiate()
			dj.position = Vector3(dx, 0.0, dz)
			road_network.add_child(dj)
		for dbz in [-50.0, 0.0, 50.0]:
			var d_ns := ROAD_STRAIGHT_SCENE.instantiate()
			d_ns.position = Vector3(dx, 0.0, dbz)
			road_network.add_child(d_ns)

	for dz in docks_roads_z:
		for dbx in [150.0, 200.0, 250.0]:
			var d_ew := ROAD_STRAIGHT_SCENE.instantiate()
			d_ew.position = Vector3(dbx, 0.0, dz)
			d_ew.rotation.y = PI * 0.5
			road_network.add_child(d_ew)

	for dbx in [150.0, 200.0, 250.0]:
		for side in [-1.0, 1.0]:
			var d_bar := PROP_BARRIER_SCENE.instantiate()
			d_bar.position = Vector3(dbx, 0.0, side * 81.6)
			road_network.add_child(d_bar)


func _build_distant_skyline() -> void:
	if not distant_skyline:
		return
	var clad_mat := load("res://assets/materials/city/mat_building_cladding.tres") as Material
	var win_mat := load("res://assets/materials/city/mat_building_windows.tres") as Material
	var cyan_mat := load("res://assets/materials/city/mat_neon_cyan.tres") as Material

	var count := 20
	for i in range(count):
		var ang := float(i) * TAU / float(count)
		var rad := 185.0 + float((i * 29) % 45)
		var h := 48.0 + float((i * 37) % 68)
		var w := 18.0 + float((i * 11) % 12)
		var tower := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(w, h, w)
		bmesh.material = win_mat if (i % 2 == 0) else clad_mat
		tower.mesh = bmesh
		tower.position = Vector3(cos(ang) * rad, h * 0.5 - 1.0, sin(ang) * rad)
		tower.rotation.y = ang
		tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tower.visibility_range_begin = 60.0
		distant_skyline.add_child(tower)

		if i % 3 == 0 and cyan_mat:
			var crown := MeshInstance3D.new()
			var cmesh := BoxMesh.new()
			cmesh.size = Vector3(w * 1.02, 0.6, w * 1.02)
			cmesh.material = cyan_mat
			crown.mesh = cmesh
			crown.position = Vector3(tower.position.x, h - 2.0, tower.position.z)
			crown.rotation.y = ang
			crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			distant_skyline.add_child(crown)


func _setup_world_cells() -> void:
	if not streaming_manager:
		return
	for cx in range(-2, 6):
		for cz in range(-2, 3):
			if cx <= 2:
				if abs(cx) == 2 and abs(cz) == 2:
					continue
			else:
				if abs(cz) > 1:
					continue
			var coords := Vector2i(cx, cz)
			var cell := CityCell.new()
			cell.name = "CityCell_%d_%d" % [cx, cz]
			cell.grid_coords = coords
			cell.position = Vector3(float(cx) * 50.0, 0.0, float(cz) * 50.0)
			cell.district_name = "Quantum Industrial Docks" if cx >= 3 else "Infinity Central District"

			if BLOCK_SCENES.has(coords):
				var cfg: Dictionary = BLOCK_SCENES[coords]
				cell.detail_scene_path = String(cfg["scene"])
				cell.zone_label = String(cfg["zone"])
				cell.keep_always_loaded = bool(cfg["keep"])
				cell.proxy_height = float(cfg["proxy_h"])
			elif cx >= 3:
				cell.detail_scene_path = "res://scenes/world/infinity_city/districts/block_industrial_docks.tscn"
				cell.zone_label = "East Quantum Docks"
				cell.keep_always_loaded = false
				cell.proxy_height = 14.0
			else:
				var use_a := ((cx + cz) & 1) == 0
				cell.detail_scene_path = (
					"res://scenes/world/infinity_city/districts/block_outer_skyline_a.tscn"
					if use_a
					else "res://scenes/world/infinity_city/districts/block_outer_skyline_b.tscn"
				)
				cell.zone_label = "Outer City Ring"
				cell.keep_always_loaded = false
				cell.proxy_height = 52.0 if use_a else 26.0

			streaming_manager.add_child(cell)
	streaming_manager.register_cells()


func _spawn_selected_hero(spawn_pos: Vector3) -> void:
	if _spawned_once and hero and is_instance_valid(hero):
		return
	for existing in get_tree().get_nodes_in_group("active_player_hero"):
		existing.queue_free()

	var loadout := HeroDatabase.load_loadout()
	var profile := HeroDatabase.get_hero(String(loadout.get("hero_id", "hero_nova")))
	if not profile:
		return
	var packed := load(profile.scene_path) as PackedScene
	if not packed:
		return
	var spawned := packed.instantiate() as HeroCharacter
	if not spawned:
		return

	_spawned_once = true
	spawned.name = "ActiveHero"
	spawned.add_to_group("active_player_hero")
	spawned.position = spawn_pos
	add_child(spawned)
	spawned.apply_customization(int(loadout.get("variant_idx", 0)), int(loadout.get("preset_idx", 0)))
	var pm: Variant = ProgressionCatalog.pm()
	if pm:
		var eq_suit: Dictionary = pm.get_equipped_suit(profile.hero_id)
		if int(loadout.get("variant_idx", 0)) == int(eq_suit.get("variant_idx", 0)):
			spawned.apply_suit_dict(eq_suit, int(loadout.get("preset_idx", 0)))
	hero = spawned

	hero.mouse_capture_changed.connect(_on_mouse_capture_changed)
	hero.health_changed.connect(_on_hero_health_changed)
	hero.ability_cooldown_updated.connect(_on_ability_cooldown_updated)
	hero.died.connect(_on_hero_died)
	hero.respawned.connect(_on_hero_respawned)
	hero.powerups_updated.connect(func(summary: String, _map: Dictionary):
		if hud_status_badge and not hero.is_dead:
			if summary.is_empty():
				if not hero.is_cloaked and hero.damage_reduction <= 0.01:
					hud_status_badge.visible = false
			else:
				hud_status_badge.text = summary
				hud_status_badge.visible = true
	)

	var ab := hero.get_node_or_null("HeroAbility") as HeroAbility
	if ab:
		ab.state_badge_changed.connect(_on_ability_state_badge_changed)
	if hero.weapon_manager:
		hero.weapon_manager.weapon_changed.connect(_on_weapon_changed)
		hero.weapon_manager.ammo_changed.connect(_on_ammo_changed)
		hero.weapon_manager.hit_confirmed.connect(_on_weapon_hit_confirmed)
		var cw := hero.weapon_manager.get_current_weapon()
		if cw:
			_on_weapon_changed(cw, hero.weapon_manager.get_current_ammo(), cw.mag_size)

	_refresh_hud_initial()
	_on_mouse_capture_changed(Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED)


func respawn_player() -> void:
	if not hero or not is_instance_valid(hero):
		return
	var spawn_pos := _get_initial_spawn_position()
	hero.respawn_at(spawn_pos)
	hero.grant_spawn_protection(4.0)
	if death_overlay:
		death_overlay.visible = false
	if result_overlay:
		result_overlay.hide_result()
	if boss_hud_panel:
		boss_hud_panel.visible = false
	if DisplayServer.get_name() != "headless":
		hero.set_mouse_captured(true)


func _on_hero_died() -> void:
	if death_overlay:
		death_overlay.modulate.a = 0.0
		death_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		death_overlay.visible = true
	if hud_status_badge:
		hud_status_badge.text = "DEFEATED"
		hud_status_badge.visible = true
	if result_overlay:
		var diff: Dictionary = ProgressionCatalog.diff_session_snapshot(_session_snap)
		var hname: String = hero.hero_profile.display_name if hero and hero.hero_profile else "Guardian"
		result_overlay.show_result({
			"victory": false,
			"badge": "HERO INCAPACITATED",
			"title": "GUARDIAN DOWN",
			"subtitle": "%s fell in combat. Emergency teleportation beacon standing by at Central Plaza." % hname,
			"stats": [
				["ACTIVE HERO", hname],
				["TIME ELAPSED", _format_session_time()],
				["ELIMINATIONS", str(int(diff.get("kills_gained", 0)))],
				["SESSION XP", "+%d XP (LV.%d)" % [int(diff.get("xp_gained", 0)), int(diff.get("level", 1))]],
			],
			"diff": diff,
			"primary_text": "RESPAWN HERO",
			"primary_cb": respawn_player,
			"secondary_text": "MODE SELECT",
		})


func _on_hero_respawned() -> void:
	if death_overlay:
		death_overlay.visible = false
	if result_overlay:
		result_overlay.hide_result()
	if hud_status_badge:
		hud_status_badge.visible = false
	_show_toast("HERO RESPAWNED AT CENTRAL PLAZA", 2.2)


func _on_weapon_changed(prof: WeaponProfile, ammo: int, mag_size: int) -> void:
	if hud_weapon_name and prof:
		hud_weapon_name.text = "[%d] %s" % [prof.slot_index, prof.display_name]
		hud_weapon_name.add_theme_color_override("font_color", prof.beam_color)
	_on_ammo_changed(ammo, mag_size, false)


func _on_ammo_changed(ammo: int, mag_size: int, is_reloading: bool) -> void:
	if not hud_ammo_label:
		return
	if is_reloading:
		hud_ammo_label.text = "RELOADING..."
		hud_ammo_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25, 1.0))
	else:
		hud_ammo_label.text = "%d / %d" % [ammo, mag_size]
		hud_ammo_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85, 1.0))


func _on_weapon_hit_confirmed(_damage: int, _was_kill: bool) -> void:
	if not crosshair:
		return
	for rect in crosshair.get_children():
		if rect is ColorRect:
			(rect as ColorRect).color = Color(1.0, 0.3, 0.55, 1.0)
	var t := Timer.new()
	t.wait_time = 0.08
	t.one_shot = true
	t.autostart = true
	crosshair.add_child(t)
	t.timeout.connect(func():
		if is_instance_valid(crosshair):
			for rect in crosshair.get_children():
				if rect is ColorRect:
					(rect as ColorRect).color = Color(0.15, 0.95, 1.0, 0.8)
		t.queue_free()
	)


func _on_objectives_updated(objs: Array[MissionObjective]) -> void:
	if mission_list_box:
		for c in mission_list_box.get_children():
			c.queue_free()
		for obj in objs:
			var lbl := Label.new()
			lbl.add_theme_font_size_override("font_size", 11)
			if obj.is_completed():
				lbl.text = "[DONE] %s" % obj.title
				lbl.add_theme_color_override("font_color", Color(0.3, 0.95, 0.62, 0.95))
			else:
				lbl.text = "• %s (%d/%d)" % [obj.title, obj.current_count, obj.target_count]
				lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0, 0.95))
			mission_list_box.add_child(lbl)

	if city_navigation:
		city_navigation.set_active_objectives(objs)


func _on_objective_completed(obj: MissionObjective) -> void:
	_show_toast("COMPLETE: %s (%s)" % [obj.title, obj.reward_text], 3.2)


func _on_all_objectives_completed() -> void:
	if mission_manager and mission_manager.is_campaign_mode:
		_show_toast("STORY MISSION COMPLETE!", 3.5)
	else:
		_show_toast("ALL DISTRICT OBJECTIVES SECURED! CHALLENGE BOSS AT NORTH ARENA!", 4.5)


func _show_toast(msg: String, duration: float = 2.8) -> void:
	if not toast_banner:
		return
	toast_banner.text = msg
	toast_banner.visible = true
	_toast_timer = duration


func get_active_hero_count() -> int:
	return get_tree().get_nodes_in_group("active_player_hero").size()


func _on_active_zone_changed(district_name: String, zone_label: String) -> void:
	if city_navigation:
		city_navigation.set_zone_text(district_name, zone_label)


func _refresh_hud_initial() -> void:
	if not hero or not hero.hero_profile:
		return
	var prof := hero.hero_profile
	if hud_hero_name:
		hud_hero_name.text = prof.display_name
		hud_hero_name.add_theme_color_override("font_color", prof.accent_color)
	if hud_ability_name:
		hud_ability_name.text = "[Q] " + prof.ability_name
	_on_hero_health_changed(hero.current_health, hero.max_health)
	_on_ability_cooldown_updated(0.0, prof.ability_cooldown, prof.ability_name)


func _on_hero_health_changed(cur: int, max_hp: int) -> void:
	if hud_health_label:
		hud_health_label.text = "%d / %d HP" % [cur, max_hp]
	if hud_health_bar:
		hud_health_bar.max_value = max_hp
		hud_health_bar.value = cur


func _on_ability_cooldown_updated(remaining: float, total: float, _ability_name: String) -> void:
	if hud_cooldown_bar:
		hud_cooldown_bar.max_value = maxf(total, 0.01)
		hud_cooldown_bar.value = maxf(0.0, total - remaining)
	if hud_cooldown_label:
		if remaining <= 0.01:
			hud_cooldown_label.text = "READY"
			hud_cooldown_label.add_theme_color_override("font_color", Color(0.2, 0.96, 1.0, 1.0))
		else:
			hud_cooldown_label.text = "%.1fs" % remaining
			hud_cooldown_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.68, 1.0))


func _on_ability_state_badge_changed(text: String, active: bool) -> void:
	if not hud_status_badge:
		return
	hud_status_badge.text = text
	hud_status_badge.visible = active and not text.is_empty()


func _on_mouse_capture_changed(captured: bool) -> void:
	if not subtitle_label:
		return
	if captured:
		subtitle_label.text = "LMB/F: Fire | 1-4: Guns | R: Reload | Q: Power | Esc: Pause | Tab: Heroes"
	else:
		subtitle_label.text = "Click: Lock Mouse | F: Fire | Q: Power | Esc: Pause | Tab: Heroes"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P):
		if story_overlay and story_overlay.visible:
			story_overlay.dismiss_overlay()
		elif pause_menu and not (death_overlay and death_overlay.visible) and not (result_overlay and result_overlay._root.visible):
			pause_menu.open_pause(pause_menu.mode_title_text, true)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_tree().change_scene_to_file(CHARACTER_SELECT_PATH)
