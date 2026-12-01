class_name PauseMenu
extends CanvasLayer
## Unified Phase 6 Pause Menu with inline Settings modal (preserves live match
## or campaign state), restart & exit confirmations, tree pause management,
## and full keyboard/mouse navigation.

signal resumed()
signal restart_requested()

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const MODE_SELECT_SCENE := "res://scenes/ui/mode_select.tscn"

var mode_title_text: String = "ACTIVE MISSION"
var is_open: bool = false
var custom_restart_callback: Callable = Callable()

var _root: Control = null
var _header_lbl: Label = null
var _sub_lbl: Label = null
var _settings_overlay: ColorRect = null
var _confirm_overlay: ColorRect = null
var _confirm_msg: Label = null
var _pending_action: String = ""

var resume_btn: Button = null
var restart_btn: Button = null
var settings_btn: Button = null
var mode_select_btn: Button = null
var main_menu_btn: Button = null
var exit_btn: Button = null

# Inline settings widgets
var _qual_opt: OptionButton = null
var _shadows_chk: CheckBox = null
var _glow_chk: CheckBox = null
var _ambient_chk: CheckBox = null
var _master_slider: HSlider = null
var _music_slider: HSlider = null
var _sfx_slider: HSlider = null
var _sens_slider: HSlider = null
var _settings_status: Label = null
var _restore_mouse_capture: bool = true


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.visible = false
	UISfx.wire_tree(self, get_tree())


func _exit_tree() -> void:
	if is_open and get_tree():
		get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _confirm_overlay and _confirm_overlay.visible:
			_confirm_overlay.visible = false
			if resume_btn:
				resume_btn.grab_focus()
		elif _settings_overlay and _settings_overlay.visible:
			_settings_overlay.visible = false
			if resume_btn:
				resume_btn.grab_focus()
		else:
			close_pause(_restore_mouse_capture)


func open_pause(subtitle: String = "", capture_on_resume: bool = true) -> void:
	if is_open:
		return
	is_open = true
	_restore_mouse_capture = capture_on_resume
	if subtitle != "":
		mode_title_text = subtitle
	_refresh_header()
	if _settings_overlay:
		_settings_overlay.visible = false
	if _confirm_overlay:
		_confirm_overlay.visible = false
	_root.visible = true
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	UISfx.play_click(get_tree())
	if resume_btn:
		resume_btn.grab_focus()


func close_pause(capture_mouse: bool = true) -> void:
	if not is_open:
		return
	is_open = false
	if _settings_overlay:
		_settings_overlay.visible = false
	if _confirm_overlay:
		_confirm_overlay.visible = false
	_root.visible = false
	get_tree().paused = false
	if capture_mouse and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	resumed.emit()


func _refresh_header() -> void:
	var loadout := HeroDatabase.load_loadout()
	var prof := HeroDatabase.get_hero(String(loadout.get("hero_id", "hero_nova")))
	var hname := prof.display_name if prof else "HERO NOVA"
	var pm: Variant = ProgressionCatalog.pm()
	var lv_txt := "LV.%d" % int(pm.get_level()) if pm else "LV.1"
	if _header_lbl:
		_header_lbl.text = "PAUSED — %s" % mode_title_text
	if _sub_lbl:
		_sub_lbl.text = "Active Guardian: %s  •  %s  •  Simulation Frozen" % [hname, lv_txt]


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "PauseRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.025, 0.07, 0.78)
	_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(470, 0)
	panel.add_theme_stylebox_override("panel", ProgressionNav.make_panel_style(Color(0.0, 0.88, 1.0, 0.78), Color(0.035, 0.055, 0.125, 0.96), 12))
	center.add_child(panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 28)
	m.add_theme_constant_override("margin_top", 24)
	m.add_theme_constant_override("margin_right", 28)
	m.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)

	_header_lbl = Label.new()
	_header_lbl.text = "GAME PAUSED"
	_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header_lbl.add_theme_color_override("font_color", Color(0.0, 0.94, 1.0))
	_header_lbl.add_theme_font_size_override("font_size", 24)
	v.add_child(_header_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "Simulation Paused"
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.add_theme_color_override("font_color", Color(0.75, 0.86, 0.98, 0.88))
	_sub_lbl.add_theme_font_size_override("font_size", 13)
	v.add_child(_sub_lbl)

	var sep := HSeparator.new()
	v.add_child(sep)

	resume_btn = _make_btn("ResumeBtn", "RESUME GAME", true)
	resume_btn.pressed.connect(func(): close_pause(_restore_mouse_capture))
	v.add_child(resume_btn)

	restart_btn = _make_btn("RestartBtn", "RESTART MISSION / MATCH", false)
	restart_btn.pressed.connect(func(): _ask_confirm("restart", "Restart current session cleanly from the beginning?"))
	v.add_child(restart_btn)

	settings_btn = _make_btn("PauseSettingsBtn", "SETTINGS (IN-GAME)", false)
	settings_btn.pressed.connect(_open_inline_settings)
	v.add_child(settings_btn)

	mode_select_btn = _make_btn("PauseModeSelectBtn", "RETURN TO MODE SELECT", false)
	mode_select_btn.pressed.connect(func(): _ask_confirm("modes", "Leave current session and return to Game Modes?"))
	v.add_child(mode_select_btn)

	main_menu_btn = _make_btn("PauseMainMenuBtn", "RETURN TO MAIN MENU", false)
	main_menu_btn.pressed.connect(func(): _ask_confirm("main_menu", "Return to Main Menu? Unlocked XP & awards remain saved."))
	v.add_child(main_menu_btn)

	exit_btn = _make_btn("PauseExitBtn", "EXIT TO DESKTOP", false)
	exit_btn.pressed.connect(func(): _ask_confirm("exit", "Quit GALAXYX: INFINITY CITY to Windows desktop?"))
	v.add_child(exit_btn)

	_build_settings_modal()
	_build_confirm_modal()


func _make_btn(bname: String, label_txt: String, is_primary: bool) -> Button:
	var b := Button.new()
	b.name = bname
	b.text = label_txt
	b.custom_minimum_size = Vector2(0, 44)
	if is_primary:
		b.add_theme_stylebox_override("normal", ProgressionNav.make_cta_style(Color(0.0, 0.84, 1.0), 8))
		b.add_theme_stylebox_override("hover", ProgressionNav.make_cta_style(Color(0.22, 0.94, 1.0), 8))
		b.add_theme_color_override("font_color", Color(0.02, 0.05, 0.1))
	else:
		b.add_theme_stylebox_override("normal", ProgressionNav.make_panel_style(Color(0.24, 0.62, 0.88, 0.65), Color(0.07, 0.11, 0.22, 0.94), 8))
		b.add_theme_stylebox_override("hover", ProgressionNav.make_panel_style(Color(0.0, 0.92, 1.0, 0.95), Color(0.11, 0.18, 0.34, 0.96), 8))
		b.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	b.add_theme_font_size_override("font_size", 15)
	return b


func _build_confirm_modal() -> void:
	_confirm_overlay = ColorRect.new()
	_confirm_overlay.visible = false
	_confirm_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.color = Color(0.01, 0.02, 0.06, 0.82)
	_root.add_child(_confirm_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(cc)

	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(440, 0)
	p.add_theme_stylebox_override("panel", ProgressionNav.make_panel_style(Color(1.0, 0.35, 0.72, 0.9), Color(0.06, 0.07, 0.15, 0.98), 10))
	cc.add_child(p)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_bottom", 20)
	p.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)

	var title := Label.new()
	title.text = "CONFIRM ACTION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(1.0, 0.42, 0.76))
	title.add_theme_font_size_override("font_size", 20)
	v.add_child(title)

	_confirm_msg = Label.new()
	_confirm_msg.text = "Confirm?"
	_confirm_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_confirm_msg)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)

	var cancel := _make_btn("ConfirmCancelBtn", "CANCEL", false)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(func():
		_confirm_overlay.visible = false
		if resume_btn:
			resume_btn.grab_focus()
	)
	row.add_child(cancel)

	var ok := _make_btn("ConfirmOkBtn", "CONFIRM", true)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(_execute_confirmed_action)
	row.add_child(ok)


func _ask_confirm(action_id: String, msg: String) -> void:
	_pending_action = action_id
	_confirm_msg.text = msg
	_confirm_overlay.visible = true


func _execute_confirmed_action() -> void:
	var act := _pending_action
	_confirm_overlay.visible = false
	get_tree().paused = false
	is_open = false
	_root.visible = false
	var pm: Variant = ProgressionCatalog.pm()
	if pm:
		pm.flush_playtime_and_save()
	match act:
		"restart":
			restart_requested.emit()
			if custom_restart_callback.is_valid():
				custom_restart_callback.call()
			else:
				get_tree().reload_current_scene()
		"modes":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			get_tree().change_scene_to_file(MODE_SELECT_SCENE)
		"main_menu":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			get_tree().change_scene_to_file(MAIN_MENU_SCENE)
		"exit":
			get_tree().quit()


func _build_settings_modal() -> void:
	_settings_overlay = ColorRect.new()
	_settings_overlay.visible = false
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.color = Color(0.01, 0.02, 0.06, 0.85)
	_root.add_child(_settings_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(cc)

	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(540, 0)
	p.add_theme_stylebox_override("panel", ProgressionNav.make_panel_style(Color(0.0, 0.88, 1.0, 0.88), Color(0.04, 0.06, 0.14, 0.98), 10))
	cc.add_child(p)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_bottom", 20)
	p.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)

	var title := Label.new()
	title.text = "IN-GAME GRAPHICS & AUDIO SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.0, 0.94, 1.0))
	title.add_theme_font_size_override("font_size", 19)
	v.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)

	var ql := Label.new()
	ql.text = "Graphics Quality"
	grid.add_child(ql)
	_qual_opt = OptionButton.new()
	_qual_opt.name = "PauseQualityOption"
	for qname in SettingsManager.QUALITY_NAMES:
		_qual_opt.add_item(qname)
	_qual_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(_qual_opt)

	_shadows_chk = CheckBox.new()
	_shadows_chk.text = "Dynamic Shadows"
	grid.add_child(_shadows_chk)
	_glow_chk = CheckBox.new()
	_glow_chk.text = "Neon Glow / Bloom"
	grid.add_child(_glow_chk)

	_ambient_chk = CheckBox.new()
	_ambient_chk.text = "Ambient Fog & Particles"
	grid.add_child(_ambient_chk)
	grid.add_child(Control.new())

	_master_slider = _add_slider_row(grid, "Master Volume")
	_music_slider = _add_slider_row(grid, "Music Volume")
	_sfx_slider = _add_slider_row(grid, "SFX Volume")
	_sens_slider = _add_slider_row(grid, "Mouse Sensitivity", 0.3, 2.5, 0.1)

	_qual_opt.item_selected.connect(func(idx: int):
		var preset := SettingsManager.apply_preset(SettingsManager.load_settings(), idx)
		_shadows_chk.button_pressed = bool(preset.get("shadows_enabled", true))
		_glow_chk.button_pressed = bool(preset.get("glow_enabled", true))
		_ambient_chk.button_pressed = bool(preset.get("ambient_effects_enabled", true))
	)

	_settings_status = Label.new()
	_settings_status.text = "Changes apply live without losing progress."
	_settings_status.add_theme_color_override("font_color", Color(0.28, 0.96, 0.68))
	_settings_status.add_theme_font_size_override("font_size", 12)
	v.add_child(_settings_status)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	v.add_child(btn_row)

	var back := _make_btn("PauseSettingsCloseBtn", "CLOSE", false)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(func():
		_settings_overlay.visible = false
		if resume_btn:
			resume_btn.grab_focus()
	)
	btn_row.add_child(back)

	var apply := _make_btn("PauseSettingsApplyBtn", "APPLY LIVE", true)
	apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	apply.pressed.connect(_apply_inline_settings)
	btn_row.add_child(apply)


func _add_slider_row(grid: GridContainer, label_txt: String, mn: float = 0.0, mx: float = 1.0, st: float = 0.05) -> HSlider:
	var lbl := Label.new()
	lbl.text = label_txt
	grid.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = st
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(sl)
	return sl


func _open_inline_settings() -> void:
	var d := SettingsManager.load_settings()
	_qual_opt.selected = clampi(int(d.get("graphics_quality", 1)), 0, 2)
	_shadows_chk.button_pressed = bool(d.get("shadows_enabled", true))
	_glow_chk.button_pressed = bool(d.get("glow_enabled", true))
	_ambient_chk.button_pressed = bool(d.get("ambient_effects_enabled", true))
	_master_slider.value = float(d.get("master_volume", 0.85))
	_music_slider.value = float(d.get("music_volume", 0.70))
	_sfx_slider.value = float(d.get("sfx_volume", 0.85))
	_sens_slider.value = float(d.get("mouse_sensitivity", 1.0))
	_settings_status.text = "Changes apply live without losing progress."
	_settings_overlay.visible = true


func _apply_inline_settings() -> void:
	var d := SettingsManager.load_settings()
	d["graphics_quality"] = _qual_opt.selected
	d["shadows_enabled"] = _shadows_chk.button_pressed
	d["glow_enabled"] = _glow_chk.button_pressed
	d["ambient_effects_enabled"] = _ambient_chk.button_pressed
	d["master_volume"] = _master_slider.value
	d["music_volume"] = _music_slider.value
	d["sfx_volume"] = _sfx_slider.value
	d["mouse_sensitivity"] = _sens_slider.value
	SettingsManager.save_settings(d)
	SettingsManager.apply_to_engine(get_tree(), d)
	_settings_status.text = "Applied and saved!"
	UISfx.play_click(get_tree())
