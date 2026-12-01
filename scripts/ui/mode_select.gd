class_name ModeSelectMenu
extends Control
## Main Game Mode Hub for GALAXYX: INFINITY CITY (Phase 4):
## Routes between Six-Crystal Story Campaign (Continue / New Game), Alien Invasion
## Survival, Guardian Showdown 2P Split-Screen, City Free Roam, Hero Selection,
## Settings Menu, and the preserved Test Arena.

const CITY_SCENE := "res://scenes/world/infinity_city/infinity_city.tscn"
const SURVIVAL_SCENE := "res://scenes/modes/survival_arena.tscn"
const SHOWDOWN_SCENE := "res://scenes/modes/guardian_showdown.tscn"
const CHAR_SELECT_SCENE := "res://scenes/ui/character_select.tscn"
const SETTINGS_SCENE := "res://scenes/ui/settings_menu.tscn"
const TEST_ARENA_SCENE := "res://scenes/world/test_arena.tscn"

@onready var active_hero_lbl: Label = %ActiveHeroLabel
@onready var hub_level_lbl: Label = get_node_or_null("%HubLevelLabel")
@onready var hub_xp_bar: ProgressBar = get_node_or_null("%HubXpBar")
@onready var campaign_status_lbl: Label = %CampaignStatusLabel
@onready var continue_btn: Button = %ContinueCampaignBtn
@onready var new_game_btn: Button = %NewCampaignBtn
@onready var survival_btn: Button = %SurvivalPlayBtn
@onready var showdown_btn: Button = %ShowdownPlayBtn
@onready var free_roam_btn: Button = %FreeRoamPlayBtn

@onready var p1_hero_opt: OptionButton = %P1HeroOption
@onready var p2_hero_opt: OptionButton = %P2HeroOption

@onready var hero_custom_btn: Button = %HeroCustomizeBtn
@onready var settings_btn: Button = %SettingsBtn
@onready var test_arena_btn: Button = %TestArenaBtn
@onready var quit_btn: Button = %QuitBtn

@onready var profile_nav_btn: Button = get_node_or_null("%ProfileNavBtn")
@onready var suits_nav_btn: Button = get_node_or_null("%SuitsNavBtn")
@onready var arsenal_nav_btn: Button = get_node_or_null("%ArsenalNavBtn")
@onready var crystals_nav_btn: Button = get_node_or_null("%CrystalsNavBtn")
@onready var ach_nav_btn: Button = get_node_or_null("%AchievementsNavBtn")
@onready var lb_nav_btn: Button = get_node_or_null("%LeaderboardNavBtn")

var _heroes: Array[HeroProfile] = []


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	SettingsManager.apply_to_engine(get_tree())
	_heroes = HeroDatabase.get_all_heroes()

	_populate_showdown_pickers()
	_refresh_active_hero_banner()
	_refresh_campaign_status()
	_connect_signals()
	UISfx.wire_tree(self, get_tree())
	if continue_btn and not continue_btn.disabled:
		continue_btn.grab_focus()
	elif new_game_btn:
		new_game_btn.grab_focus()


func _populate_showdown_pickers() -> void:
	if not p1_hero_opt or not p2_hero_opt:
		return
	p1_hero_opt.clear()
	p2_hero_opt.clear()
	for prof in _heroes:
		p1_hero_opt.add_item(prof.display_name)
		p2_hero_opt.add_item(prof.display_name)
	var saved := GameModeConfig.get_showdown_heroes()
	var p1_id := String(saved.get("p1_hero", "hero_nova"))
	var p2_id := String(saved.get("p2_hero", "volt_striker"))
	for i in range(_heroes.size()):
		if _heroes[i].hero_id == p1_id:
			p1_hero_opt.selected = i
		if _heroes[i].hero_id == p2_id:
			p2_hero_opt.selected = i


func _refresh_active_hero_banner() -> void:
	var loadout := HeroDatabase.load_loadout()
	var prof := HeroDatabase.get_hero(String(loadout.get("hero_id", "hero_nova")))
	if active_hero_lbl and prof:
		active_hero_lbl.text = "ACTIVE HERO: %s" % prof.display_name
		active_hero_lbl.add_theme_color_override("font_color", prof.accent_color)
	var pm: Variant = ProgressionCatalog.pm()
	if pm:
		var lv: int = int(pm.get_level())
		var xpi: int = int(pm.get_xp_in_level())
		var xpn: int = int(pm.get_xp_needed_for_next())
		if hub_level_lbl:
			hub_level_lbl.text = "%s  •  LV.%d (%d / %d XP)" % [String(pm.get_player_name()), lv, xpi, xpn]
		if hub_xp_bar:
			hub_xp_bar.max_value = maxf(float(xpn), 1.0)
			hub_xp_bar.value = float(xpi)


func _refresh_campaign_status() -> void:
	var has_save := CampaignSave.has_valid_save()
	var data := CampaignSave.load_campaign()
	var idx: int = int(data.get("current_mission_idx", 0))
	var crystals: int = int(data.get("crystals_collected", 0))
	var done: bool = bool(data.get("campaign_completed", false))

	if continue_btn:
		continue_btn.disabled = not has_save
		if has_save:
			continue_btn.text = "REPLAY MISSION 6" if done else "CONTINUE (MISSION %d / 6)" % (idx + 1)
		else:
			continue_btn.text = "CONTINUE (NO SAVE)"
	if campaign_status_lbl:
		if done:
			campaign_status_lbl.text = "Campaign Completed • 6 / 6 Energy Crystals Recovered"
		elif has_save:
			campaign_status_lbl.text = "Saved Progress: Mission %d / 6 • %d / 6 Crystals" % [idx + 1, crystals]
		else:
			campaign_status_lbl.text = "Six-Crystal Story Arc • 6 Missions • Central City & Quantum Docks"


func _go_sub(path: String) -> void:
	GameModeConfig.set_return_scene("res://scenes/ui/mode_select.tscn")
	get_tree().change_scene_to_file(path)


func _connect_signals() -> void:
	if continue_btn:
		continue_btn.pressed.connect(start_continue_campaign)
	if new_game_btn:
		new_game_btn.pressed.connect(start_new_campaign)
	if survival_btn:
		survival_btn.pressed.connect(start_survival_mode)
	if showdown_btn:
		showdown_btn.pressed.connect(start_showdown_mode)
	if free_roam_btn:
		free_roam_btn.pressed.connect(start_free_roam)
	if hero_custom_btn:
		hero_custom_btn.pressed.connect(func(): _go_sub(CHAR_SELECT_SCENE))
	if settings_btn:
		settings_btn.pressed.connect(func(): _go_sub(SETTINGS_SCENE))
	if test_arena_btn:
		test_arena_btn.pressed.connect(func(): _go_sub(TEST_ARENA_SCENE))
	if quit_btn:
		quit_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	if profile_nav_btn:
		profile_nav_btn.pressed.connect(func(): _go_sub("res://scenes/ui/profile_screen.tscn"))
	if suits_nav_btn:
		suits_nav_btn.pressed.connect(func(): _go_sub("res://scenes/ui/suit_collection.tscn"))
	if arsenal_nav_btn:
		arsenal_nav_btn.pressed.connect(func(): _go_sub("res://scenes/ui/arsenal_screen.tscn"))
	if crystals_nav_btn:
		crystals_nav_btn.pressed.connect(func(): _go_sub("res://scenes/ui/crystal_collection.tscn"))
	if ach_nav_btn:
		ach_nav_btn.pressed.connect(func(): _go_sub("res://scenes/ui/achievements_screen.tscn"))
	if lb_nav_btn:
		lb_nav_btn.pressed.connect(func(): _go_sub("res://scenes/ui/leaderboard_screen.tscn"))


func start_continue_campaign() -> void:
	var data := CampaignSave.load_campaign()
	var idx: int = clampi(int(data.get("current_mission_idx", 0)), 0, 5)
	GameModeConfig.set_active_mode(GameModeConfig.Mode.STORY_CAMPAIGN, idx)
	get_tree().change_scene_to_file(CITY_SCENE)


func start_new_campaign() -> void:
	var loadout := HeroDatabase.load_loadout()
	CampaignSave.start_new_game(
		String(loadout.get("hero_id", "hero_nova")),
		int(loadout.get("variant_idx", 0)),
		int(loadout.get("preset_idx", 0))
	)
	GameModeConfig.set_active_mode(GameModeConfig.Mode.STORY_CAMPAIGN, 0)
	get_tree().change_scene_to_file(CITY_SCENE)


func start_survival_mode() -> void:
	GameModeConfig.set_active_mode(GameModeConfig.Mode.SURVIVAL, 0)
	get_tree().change_scene_to_file(SURVIVAL_SCENE)


func start_showdown_mode() -> void:
	var p1_id := "hero_nova"
	var p2_id := "volt_striker"
	if p1_hero_opt and p1_hero_opt.selected >= 0 and p1_hero_opt.selected < _heroes.size():
		p1_id = _heroes[p1_hero_opt.selected].hero_id
	if p2_hero_opt and p2_hero_opt.selected >= 0 and p2_hero_opt.selected < _heroes.size():
		p2_id = _heroes[p2_hero_opt.selected].hero_id
	GameModeConfig.set_showdown_heroes(p1_id, p2_id)
	GameModeConfig.set_active_mode(GameModeConfig.Mode.GUARDIAN_SHOWDOWN, 0)
	get_tree().change_scene_to_file(SHOWDOWN_SCENE)


func start_free_roam() -> void:
	GameModeConfig.set_active_mode(GameModeConfig.Mode.FREE_ROAM, 0)
	get_tree().change_scene_to_file(CITY_SCENE)
