class_name StoryOverlay
extends Control
## Lightweight skippable in-engine story briefing, dialogue, mission complete,
## and Cosmic Portal ending overlay for the Six-Crystal Story Campaign.

signal dismissed()
signal next_mission_requested()
signal return_menu_requested()

var _panel: PanelContainer = null
var _tag_lbl: Label = null
var _title_lbl: Label = null
var _body_lbl: Label = null
var _primary_btn: Button = null
var _skip_btn: Button = null
var _menu_btn: Button = null
var _mode: String = "briefing"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _exit_tree() -> void:
	if visible and get_tree():
		get_tree().paused = false


func show_briefing(tag_text: String, title_text: String, dialogue_lines: String) -> void:
	_mode = "briefing"
	_tag_lbl.text = tag_text
	_title_lbl.text = title_text
	_body_lbl.text = dialogue_lines
	_primary_btn.text = "BEGIN MISSION"
	_skip_btn.visible = true
	_menu_btn.visible = false
	visible = true
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_primary_btn.grab_focus()


func show_mission_complete(title_text: String, summary_text: String, is_final: bool) -> void:
	_mode = "ending" if is_final else "complete"
	_tag_lbl.text = "GALAXYX CAMPAIGN VICTORY" if is_final else "MISSION COMPLETE"
	_title_lbl.text = title_text
	_body_lbl.text = summary_text
	_primary_btn.text = "REPLAY CAMPAIGN" if is_final else "NEXT MISSION"
	_skip_btn.visible = false
	_menu_btn.visible = true
	visible = true
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_primary_btn.grab_focus()


func dismiss_overlay() -> void:
	visible = false
	if get_tree():
		get_tree().paused = false
	if get_viewport():
		get_viewport().gui_release_focus()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	dismissed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _mode == "briefing" and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			dismiss_overlay()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.08, 0.72)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(620, 290)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.065, 0.13, 0.95)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.0, 0.88, 1.0, 0.85)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_right = 10
	sb.corner_radius_bottom_left = 10
	_panel.add_theme_stylebox_override("panel", sb)
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	_tag_lbl = Label.new()
	_tag_lbl.add_theme_color_override("font_color", Color(1.0, 0.35, 0.74, 1.0))
	_tag_lbl.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_tag_lbl)

	_title_lbl = Label.new()
	_title_lbl.add_theme_color_override("font_color", Color(0.0, 0.94, 1.0, 1.0))
	_title_lbl.add_theme_font_size_override("font_size", 24)
	vbox.add_child(_title_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0, 0.95))
	_body_lbl.add_theme_font_size_override("font_size", 15)
	vbox.add_child(_body_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	_menu_btn = Button.new()
	_menu_btn.text = "MODE SELECT"
	_menu_btn.custom_minimum_size = Vector2(140, 38)
	_menu_btn.pressed.connect(func():
		visible = false
		if get_tree():
			get_tree().paused = false
		return_menu_requested.emit()
	)
	row.add_child(_menu_btn)

	_skip_btn = Button.new()
	_skip_btn.text = "SKIP [SPACE]"
	_skip_btn.custom_minimum_size = Vector2(130, 38)
	_skip_btn.pressed.connect(dismiss_overlay)
	row.add_child(_skip_btn)

	_primary_btn = Button.new()
	_primary_btn.text = "BEGIN MISSION"
	_primary_btn.custom_minimum_size = Vector2(170, 38)
	_primary_btn.pressed.connect(func():
		if _mode == "briefing":
			dismiss_overlay()
		else:
			visible = false
			if get_tree():
				get_tree().paused = false
			next_mission_requested.emit()
	)
	row.add_child(_primary_btn)
