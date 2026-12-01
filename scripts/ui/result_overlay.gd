class_name ResultOverlay
extends CanvasLayer
## Shared Phase 6 polished Victory / Defeat / Showdown Summary overlay.
## Displays mission/mode stats, live ProgressionManager XP delta & new unlocks
## without re-awarding XP, plus clean Retry / Rematch / Mode Select / Main Menu actions.

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const MODE_SELECT_SCENE := "res://scenes/ui/mode_select.tscn"

var _root: Control = null
var _panel: PanelContainer = null
var _badge_lbl: Label = null
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _stats_grid: GridContainer = null
var _unlocks_lbl: Label = null

var primary_btn: Button = null
var secondary_btn: Button = null
var main_menu_btn: Button = null

var _primary_cb: Callable = Callable()
var _secondary_cb: Callable = Callable()


func _ready() -> void:
	layer = 75
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.visible = false
	UISfx.wire_tree(self, get_tree())


func show_result(cfg: Dictionary) -> void:
	var is_victory: bool = bool(cfg.get("victory", true))
	var accent: Color = cfg.get("accent_color", Color(0.0, 0.92, 1.0) if is_victory else Color(1.0, 0.34, 0.62))
	_panel.add_theme_stylebox_override("panel", ProgressionNav.make_panel_style(accent, Color(0.035, 0.055, 0.125, 0.96), 12))

	_badge_lbl.text = String(cfg.get("badge", "MISSION COMPLETE" if is_victory else "DEFEATED"))
	_badge_lbl.add_theme_color_override("font_color", accent)
	_title_lbl.text = String(cfg.get("title", "GALAXYX: INFINITY CITY"))
	_sub_lbl.text = String(cfg.get("subtitle", ""))

	for c in _stats_grid.get_children():
		c.queue_free()

	var stats: Array = cfg.get("stats", [])
	for pair in stats:
		var k_lbl := Label.new()
		k_lbl.text = String(pair[0])
		k_lbl.add_theme_color_override("font_color", Color(0.68, 0.82, 0.96, 0.88))
		k_lbl.add_theme_font_size_override("font_size", 14)
		_stats_grid.add_child(k_lbl)

		var v_lbl := Label.new()
		v_lbl.text = String(pair[1])
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
		v_lbl.add_theme_font_size_override("font_size", 15)
		_stats_grid.add_child(v_lbl)

	var diff: Dictionary = cfg.get("diff", {})
	var unlocks: Array[String] = []
	for a in diff.get("new_achs", []):
		unlocks.append("Achievement Unlocked: " + String(a))
	for r in diff.get("new_rewards", []):
		unlocks.append("Reward Unlocked: " + String(r))
	if unlocks.is_empty():
		_unlocks_lbl.text = "No new unlocks this run — Keep battling to rank up!"
		_unlocks_lbl.add_theme_color_override("font_color", Color(0.65, 0.78, 0.9, 0.75))
	else:
		_unlocks_lbl.text = "\n".join(unlocks)
		_unlocks_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))

	primary_btn.text = String(cfg.get("primary_text", "CONTINUE"))
	_primary_cb = cfg.get("primary_cb", Callable())
	secondary_btn.text = String(cfg.get("secondary_text", "MODE SELECT"))
	secondary_btn.visible = not String(cfg.get("secondary_text", "")).is_empty()
	_secondary_cb = cfg.get("secondary_cb", func():
		get_tree().paused = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_tree().change_scene_to_file(MODE_SELECT_SCENE)
	)

	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.22)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	primary_btn.grab_focus()


func hide_result() -> void:
	_root.visible = false


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "ResultRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.025, 0.075, 0.80)
	_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(600, 0)
	_root.add_child(_panel)
	_panel.reparent(center)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 30)
	m.add_theme_constant_override("margin_top", 24)
	m.add_theme_constant_override("margin_right", 30)
	m.add_theme_constant_override("margin_bottom", 24)
	_panel.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)

	_badge_lbl = Label.new()
	_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_lbl.add_theme_font_size_override("font_size", 14)
	v.add_child(_badge_lbl)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	_title_lbl.add_theme_font_size_override("font_size", 28)
	v.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_color_override("font_color", Color(0.78, 0.88, 0.98, 0.9))
	_sub_lbl.add_theme_font_size_override("font_size", 14)
	v.add_child(_sub_lbl)

	v.add_child(HSeparator.new())

	_stats_grid = GridContainer.new()
	_stats_grid.columns = 2
	_stats_grid.add_theme_constant_override("h_separation", 18)
	_stats_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(_stats_grid)

	v.add_child(HSeparator.new())

	_unlocks_lbl = Label.new()
	_unlocks_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_unlocks_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unlocks_lbl.add_theme_font_size_override("font_size", 13)
	v.add_child(_unlocks_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	v.add_child(btn_row)

	primary_btn = Button.new()
	primary_btn.name = "ResultPrimaryBtn"
	primary_btn.custom_minimum_size = Vector2(0, 46)
	primary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	primary_btn.add_theme_stylebox_override("normal", ProgressionNav.make_cta_style(Color(0.0, 0.85, 1.0), 8))
	primary_btn.add_theme_stylebox_override("hover", ProgressionNav.make_cta_style(Color(0.25, 0.95, 1.0), 8))
	primary_btn.add_theme_color_override("font_color", Color(0.02, 0.05, 0.1))
	primary_btn.pressed.connect(func():
		get_tree().paused = false
		hide_result()
		if _primary_cb.is_valid():
			_primary_cb.call()
	)
	btn_row.add_child(primary_btn)

	secondary_btn = Button.new()
	secondary_btn.name = "ResultSecondaryBtn"
	secondary_btn.custom_minimum_size = Vector2(0, 46)
	secondary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	secondary_btn.add_theme_stylebox_override("normal", ProgressionNav.make_panel_style(Color(0.24, 0.62, 0.88, 0.7), Color(0.08, 0.12, 0.24, 0.95), 8))
	secondary_btn.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	secondary_btn.pressed.connect(func():
		get_tree().paused = false
		hide_result()
		if _secondary_cb.is_valid():
			_secondary_cb.call()
	)
	btn_row.add_child(secondary_btn)

	main_menu_btn = Button.new()
	main_menu_btn.name = "ResultMainMenuBtn"
	main_menu_btn.text = "MAIN MENU"
	main_menu_btn.custom_minimum_size = Vector2(140, 46)
	main_menu_btn.add_theme_stylebox_override("normal", ProgressionNav.make_panel_style(Color(0.55, 0.45, 0.85, 0.7), Color(0.08, 0.10, 0.22, 0.95), 8))
	main_menu_btn.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	main_menu_btn.pressed.connect(func():
		get_tree().paused = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)
	)
	btn_row.add_child(main_menu_btn)
