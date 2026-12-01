class_name ProfileScreen
extends Control
## Player Profile & Progression Overview Screen (Milestones 1 & 6):
## Shows Player Level, smooth XP bar, editable Player Name, active Hero & Suit,
## playtime, and all combat/campaign/survival/showdown lifetime statistics.

@onready var top_nav: HBoxContainer = %TopNav
@onready var name_edit: LineEdit = %PlayerNameEdit
@onready var save_name_btn: Button = %SaveNameBtn
@onready var level_lbl: Label = %LevelBadgeLabel
@onready var xp_lbl: Label = %XpProgressLabel
@onready var xp_bar: ProgressBar = %XpProgressBar
@onready var hero_suit_lbl: Label = %EquippedHeroSuitLabel
@onready var stats_grid: GridContainer = %StatsGrid


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	ProgressionNav.populate_top_bar(top_nav, "profile", self)
	if save_name_btn:
		save_name_btn.pressed.connect(_on_save_name)
	_refresh()


func _on_save_name() -> void:
	var pm: Variant = ProgressionCatalog.pm()
	if name_edit and pm:
		pm.set_player_name(name_edit.text)
		ProgressionNav.populate_top_bar(top_nav, "profile", self)
		_refresh()


func _refresh() -> void:
	var pm: Variant = ProgressionCatalog.pm()
	if not pm:
		return
	var d: Dictionary = pm.data
	if name_edit:
		name_edit.text = String(pm.get_player_name())
	var lv: int = int(pm.get_level())
	var xp_in: int = int(pm.get_xp_in_level())
	var xp_need: int = int(pm.get_xp_needed_for_next())
	var tot_xp: int = int(pm.get_total_xp())

	if level_lbl:
		level_lbl.text = "LEVEL %d" % lv
	if xp_lbl:
		xp_lbl.text = "%d / %d XP TO LEVEL %d  (Total XP: %d)" % [xp_in, xp_need, lv + 1, tot_xp]
	if xp_bar:
		xp_bar.max_value = maxf(float(xp_need), 1.0)
		xp_bar.value = 0.0
		var tw := create_tween()
		tw.tween_property(xp_bar, "value", float(xp_in), 0.35)

	var loadout := HeroDatabase.load_loadout()
	var hid := String(loadout.get("hero_id", "hero_nova"))
	var prof := HeroDatabase.get_hero(hid)
	var suit: Dictionary = pm.get_equipped_suit(hid)
	if hero_suit_lbl:
		hero_suit_lbl.text = "ACTIVE HERO: %s  |  SUIT: %s (%s)" % [
			prof.display_name if prof else hid,
			String(suit.get("name", "Default")),
			String(suit.get("rarity", "Common")),
		]

	if stats_grid:
		for c in stats_grid.get_children():
			c.queue_free()
		var playtime := int(float(d.get("playtime_sec", 0.0)))
		var p_str := "%02d:%02d:%02d" % [playtime / 3600, (playtime % 3600) / 60, playtime % 60]
		var rows := [
			["TOTAL PLAYTIME", p_str],
			["ENEMIES ELIMINATED", str(int(d.get("enemies_eliminated", 0)))],
			["ELITES ELIMINATED", str(int(d.get("elites_eliminated", 0)))],
			["PRECISION KILLS", str(int(d.get("precision_eliminations", 0)))],
			["BOSS VICTORIES", str(int(d.get("boss_victories", 0)))],
			["MISSIONS COMPLETED", "%d / 6" % int(d.get("missions_completed", 0))],
			["ENERGY CRYSTALS", "%d / 6" % int(d.get("crystals_collected", 0))],
			["SURVIVAL BEST WAVE", "Wave %d" % int(d.get("survival_high_wave", 0))],
			["SURVIVAL HIGH SCORE", str(int(d.get("survival_high_score", 0)))],
			["SHOWDOWN WINS (P1)", str(int(d.get("showdown_wins", 0)))],
			["ACHIEVEMENTS", "%d / %d" % [(d.get("unlocked_achievements", []) as Array).size(), ProgressionCatalog.get_achievements().size()]],
			["CITY LANDMARKS", "%d / %d" % [int(d.get("landmarks_count", 0)), ProgressionCatalog.EXPLORER_LANDMARKS.size()]],
		]
		for r in rows:
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel", ProgressionNav.make_panel_style(Color(0.0, 0.82, 1.0, 0.35)))
			var m := MarginContainer.new()
			m.add_theme_constant_override("margin_left", 12)
			m.add_theme_constant_override("margin_top", 8)
			m.add_theme_constant_override("margin_right", 12)
			m.add_theme_constant_override("margin_bottom", 8)
			card.add_child(m)
			var vb := VBoxContainer.new()
			m.add_child(vb)
			var k_lbl := Label.new()
			k_lbl.text = String(r[0])
			k_lbl.add_theme_font_size_override("font_size", 11)
			k_lbl.add_theme_color_override("font_color", Color(0.62, 0.82, 0.96))
			vb.add_child(k_lbl)
			var v_lbl := Label.new()
			v_lbl.text = String(r[1])
			v_lbl.add_theme_font_size_override("font_size", 20)
			v_lbl.add_theme_color_override("font_color", Color(0.18, 0.96, 1.0))
			vb.add_child(v_lbl)
			stats_grid.add_child(card)
