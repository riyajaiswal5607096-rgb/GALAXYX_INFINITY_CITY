class_name MainMenuScreen
extends Control
## Professional Main Menu & Lobby Hub (Phase 6 Milestone 1):
## Features an animated sci-fi canvas backdrop, Continue / New Campaign confirmation
## (preserving meta progression), quick navigation to all Phase 1-5 systems,
## active hero & XP badge, keyboard navigation, and procedural click/hover audio.

const MODE_SELECT_SCENE := "res://scenes/ui/mode_select.tscn"
const CITY_SCENE := "res://scenes/world/infinity_city/infinity_city.tscn"
const CHAR_SELECT_SCENE := "res://scenes/ui/character_select.tscn"
const PROFILE_SCENE := "res://scenes/ui/profile_screen.tscn"
const SUITS_SCENE := "res://scenes/ui/suit_collection.tscn"
const ARSENAL_SCENE := "res://scenes/ui/arsenal_screen.tscn"
const CRYSTALS_SCENE := "res://scenes/ui/crystal_collection.tscn"
const ACHIEVEMENTS_SCENE := "res://scenes/ui/achievements_screen.tscn"
const LEADERBOARD_SCENE := "res://scenes/ui/leaderboard_screen.tscn"
const SETTINGS_SCENE := "res://scenes/ui/settings_menu.tscn"
const CREDITS_SCENE := "res://scenes/ui/credits_screen.tscn"

@onready var anim_bg: Control = %AnimatedBackdrop
@onready var status_label: Label = %LobbyStatusLabel
@onready var xp_bar: ProgressBar = %LobbyXpBar
@onready var campaign_hint: Label = %CampaignHintLabel

@onready var play_btn: Button = %PlayGameBtn
@onready var continue_btn: Button = %ContinueBtn
@onready var new_camp_btn: Button = %NewCampaignBtn
@onready var char_btn: Button = %CharSelectBtn
@onready var modes_btn: Button = %GameModesBtn
@onready var profile_btn: Button = %ProfileBtn
@onready var suits_btn: Button = %SuitsBtn
@onready var arsenal_btn: Button = %ArsenalBtn
@onready var crystals_btn: Button = %CrystalsBtn
@onready var ach_btn: Button = %AchievementsBtn
@onready var lb_btn: Button = %LeaderboardsBtn
@onready var settings_btn: Button = %SettingsBtn
@onready var credits_btn: Button = %CreditsBtn
@onready var exit_btn: Button = %ExitBtn

@onready var confirm_modal: ColorRect = %ConfirmNewModal
@onready var confirm_yes_btn: Button = %ConfirmNewYesBtn
@onready var confirm_no_btn: Button = %ConfirmNewNoBtn

var _anim_t: float = 0.0


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	SettingsManager.apply_to_engine(get_tree())
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)

	if anim_bg:
		anim_bg.draw.connect(_draw_sci_fi_backdrop)

	_refresh_lobby_state()
	_connect_buttons()
	UISfx.wire_tree(self, get_tree())
	if play_btn:
		play_btn.grab_focus()


func _process(delta: float) -> void:
	_anim_t += delta
	if anim_bg:
		anim_bg.queue_redraw()


func _draw_sci_fi_backdrop() -> void:
	if not anim_bg:
		return
	var sz := anim_bg.size
	var horizon_y := sz.y * 0.54
	# Subtle drifting cyber perspective grid
	var grid_col := Color(0.0, 0.72, 1.0, 0.08)
	for i in range(14):
		var t := float(i) / 13.0
		var y := horizon_y + pow(t, 1.7) * (sz.y - horizon_y)
		anim_bg.draw_line(Vector2(0.0, y), Vector2(sz.x, y), grid_col, 1.0)
	var drift := fmod(_anim_t * 36.0, 80.0)
	for j in range(-8, 9):
		var x_bot := sz.x * 0.5 + float(j) * 140.0 + drift - 40.0
		var x_top := sz.x * 0.5 + float(j) * 34.0
		anim_bg.draw_line(Vector2(x_top, horizon_y), Vector2(x_bot, sz.y), grid_col, 1.0)

	# Glowing orbital rings + pulse nodes on left hero showcase zone
	var orb_center := Vector2(sz.x * 0.25, sz.y * 0.52)
	var pulse := sin(_anim_t * 1.8) * 6.0
	anim_bg.draw_arc(orb_center, 155.0 + pulse, 0.0, TAU, 48, Color(0.0, 0.9, 1.0, 0.16), 2.0)
	anim_bg.draw_arc(orb_center, 118.0 - pulse * 0.6, _anim_t * 0.5, _anim_t * 0.5 + PI * 1.4, 36, Color(1.0, 0.25, 0.72, 0.22), 2.5)
	for k in range(16):
		var ang := float(k) * 0.7 + _anim_t * 0.18
		var px := fmod(absf(sin(float(k) * 12.98 + _anim_t * 0.06)), 1.0) * sz.x
		var py := fmod(absf(cos(float(k) * 7.23) + _anim_t * 0.025), 1.0) * horizon_y
		var a := 0.14 + 0.12 * sin(ang * 2.0)
		anim_bg.draw_circle(Vector2(px, py), 2.2, Color(0.25, 0.92, 1.0, a))


func _refresh_lobby_state() -> void:
	var loadout := HeroDatabase.load_loadout()
	var prof := HeroDatabase.get_hero(String(loadout.get("hero_id", "hero_nova")))
	var hero_name := prof.display_name if prof else "HERO NOVA"
	var pm: Variant = ProgressionCatalog.pm()
	if pm:
		var lv: int = int(pm.get_level())
		var xpi: int = int(pm.get_xp_in_level())
		var xpn: int = int(pm.get_xp_needed_for_next())
		if status_label:
			status_label.text = "%s  •  LV.%d (%d/%d XP)  •  %s" % [String(pm.get_player_name()), lv, xpi, xpn, hero_name]
		if xp_bar:
			xp_bar.max_value = maxf(float(xpn), 1.0)
			xp_bar.value = float(xpi)

	var has_save := CampaignSave.has_valid_save()
	var cdata := CampaignSave.load_campaign()
	var midx := int(cdata.get("current_mission_idx", 0))
	var crystals := int(cdata.get("crystals_collected", 0))
	var done := bool(cdata.get("campaign_completed", false))
	if continue_btn:
		continue_btn.disabled = not has_save
		continue_btn.text = "REPLAY MISSION 6" if (has_save and done) else ("CONTINUE CAMPAIGN (M%d/6)" % (midx + 1) if has_save else "CONTINUE CAMPAIGN [NO SAVE]")
	if campaign_hint:
		if has_save and done:
			campaign_hint.text = "Story Complete • 6/6 Crystals • Level & Unlocks Saved"
		elif has_save:
			campaign_hint.text = "Saved Campaign: Mission %d / 6 • %d / 6 Crystals" % [midx + 1, crystals]
		else:
			campaign_hint.text = "No active story save — Start New Campaign or Play Any Mode"


func _go(scene_path: String) -> void:
	GameModeConfig.set_return_scene("res://scenes/ui/main_menu.tscn")
	get_tree().change_scene_to_file(scene_path)


func _connect_buttons() -> void:
	play_btn.pressed.connect(func(): _go(MODE_SELECT_SCENE))
	modes_btn.pressed.connect(func(): _go(MODE_SELECT_SCENE))
	continue_btn.pressed.connect(_on_continue_pressed)
	new_camp_btn.pressed.connect(_on_new_campaign_requested)
	char_btn.pressed.connect(func(): _go(CHAR_SELECT_SCENE))
	profile_btn.pressed.connect(func(): _go(PROFILE_SCENE))
	suits_btn.pressed.connect(func(): _go(SUITS_SCENE))
	arsenal_btn.pressed.connect(func(): _go(ARSENAL_SCENE))
	crystals_btn.pressed.connect(func(): _go(CRYSTALS_SCENE))
	ach_btn.pressed.connect(func(): _go(ACHIEVEMENTS_SCENE))
	lb_btn.pressed.connect(func(): _go(LEADERBOARD_SCENE))
	settings_btn.pressed.connect(func(): _go(SETTINGS_SCENE))
	credits_btn.pressed.connect(func(): _go(CREDITS_SCENE))
	exit_btn.pressed.connect(func(): get_tree().quit())

	confirm_yes_btn.pressed.connect(_confirm_start_new_campaign)
	confirm_no_btn.pressed.connect(func():
		confirm_modal.visible = false
		new_camp_btn.grab_focus()
	)


func _on_continue_pressed() -> void:
	if not CampaignSave.has_valid_save():
		return
	var data := CampaignSave.load_campaign()
	var idx: int = clampi(int(data.get("current_mission_idx", 0)), 0, 5)
	GameModeConfig.set_active_mode(GameModeConfig.Mode.STORY_CAMPAIGN, idx)
	get_tree().change_scene_to_file(CITY_SCENE)


func _on_new_campaign_requested() -> void:
	if CampaignSave.has_valid_save() and confirm_modal:
		confirm_modal.visible = true
		confirm_no_btn.grab_focus()
	else:
		_confirm_start_new_campaign()


func _confirm_start_new_campaign() -> void:
	if confirm_modal:
		confirm_modal.visible = false
	var loadout := HeroDatabase.load_loadout()
	CampaignSave.start_new_game(
		String(loadout.get("hero_id", "hero_nova")),
		int(loadout.get("variant_idx", 0)),
		int(loadout.get("preset_idx", 0))
	)
	# Note: ProgressionManager level, XP, achievements, leaderboards & suits are intentionally preserved!
	GameModeConfig.set_active_mode(GameModeConfig.Mode.STORY_CAMPAIGN, 0)
	get_tree().change_scene_to_file(CITY_SCENE)
