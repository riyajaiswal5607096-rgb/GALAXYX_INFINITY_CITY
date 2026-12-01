class_name ProgressionNav
extends RefCounted
## Shared lightweight navigation header & UI styling helpers across Phase 5 screens.

const ROUTES := [
	{"id": "profile", "label": "PROFILE", "scene": "res://scenes/ui/profile_screen.tscn"},
	{"id": "suits", "label": "SUITS", "scene": "res://scenes/ui/suit_collection.tscn"},
	{"id": "arsenal", "label": "WEAPONS & POWERS", "scene": "res://scenes/ui/arsenal_screen.tscn"},
	{"id": "crystals", "label": "CRYSTALS", "scene": "res://scenes/ui/crystal_collection.tscn"},
	{"id": "achievements", "label": "ACHIEVEMENTS", "scene": "res://scenes/ui/achievements_screen.tscn"},
	{"id": "leaderboard", "label": "LEADERBOARD", "scene": "res://scenes/ui/leaderboard_screen.tscn"},
]

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const MODE_SELECT_SCENE := "res://scenes/ui/mode_select.tscn"


static func make_panel_style(border_col: Color = Color(0.0, 0.85, 1.0, 0.52), bg_col: Color = Color(0.045, 0.072, 0.145, 0.92), radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = border_col
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	return sb


static func make_cta_style(bg_col: Color = Color(0.0, 0.78, 0.96, 1.0), radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	return sb


static func populate_top_bar(bar: HBoxContainer, active_id: String, host: Node) -> void:
	if not bar or not host:
		return
	for c in bar.get_children():
		c.queue_free()

	var menu_btn := Button.new()
	menu_btn.name = "BackToMainMenuBtn"
	menu_btn.text = "< MAIN MENU"
	menu_btn.custom_minimum_size = Vector2(124, 36)
	menu_btn.pressed.connect(func(): host.get_tree().change_scene_to_file(MAIN_MENU_SCENE))
	bar.add_child(menu_btn)

	var back_btn := Button.new()
	back_btn.name = "BackToModesBtn"
	back_btn.text = "MODE SELECT"
	back_btn.custom_minimum_size = Vector2(120, 36)
	back_btn.pressed.connect(func(): host.get_tree().change_scene_to_file(MODE_SELECT_SCENE))
	bar.add_child(back_btn)

	for r in ROUTES:
		var rid := String(r["id"])
		var btn := Button.new()
		btn.name = "NavTab_" + rid
		btn.text = String(r["label"])
		btn.custom_minimum_size = Vector2(108, 36)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var is_cur := (rid == active_id)
		if is_cur:
			var sb := make_cta_style(Color(0.0, 0.78, 0.96, 1.0))
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("hover", sb)
			btn.add_theme_color_override("font_color", Color(0.02, 0.05, 0.1))
		var target_scene := String(r["scene"])
		btn.pressed.connect(func():
			if not is_cur:
				host.get_tree().change_scene_to_file(target_scene)
		)
		bar.add_child(btn)

	var lv_lbl := Label.new()
	lv_lbl.name = "NavLevelLabel"
	var pm: Variant = ProgressionCatalog.pm()
	if pm:
		lv_lbl.text = "LV.%d  (%d/%d XP)" % [int(pm.get_level()), int(pm.get_xp_in_level()), int(pm.get_xp_needed_for_next())]
	lv_lbl.add_theme_color_override("font_color", Color(0.28, 0.96, 1.0))
	lv_lbl.add_theme_font_size_override("font_size", 13)
	lv_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(lv_lbl)

	UISfx.wire_tree(host, host.get_tree())
