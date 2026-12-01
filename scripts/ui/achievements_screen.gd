class_name AchievementsScreen
extends Control
## Achievements & Badges Showcase (Milestone 5):
## Lists all 10 milestones with original badge medallions, live progress bars,
## XP rewards, and unlocked status across all game modes.

@onready var top_nav: HBoxContainer = %TopNav
@onready var summary_lbl: Label = %AchSummaryLabel
@onready var grid: GridContainer = %AchGrid


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	ProgressionNav.populate_top_bar(top_nav, "achievements", self)
	_refresh()


func _refresh() -> void:
	var pm: Variant = ProgressionCatalog.pm()
	if not pm:
		return
	var achs := ProgressionCatalog.get_achievements()
	var unlocked_cnt := (pm.data.get("unlocked_achievements", []) as Array).size()
	if summary_lbl:
		summary_lbl.text = "ACHIEVEMENTS & HERO BADGES: %d / %d UNLOCKED" % [unlocked_cnt, achs.size()]
	if not grid:
		return
	for c in grid.get_children():
		c.queue_free()

	for a in achs:
		var aid := String(a["id"])
		var unlocked := bool(pm.has_achievement(aid))
		var target := int(a["target"])
		var cur_val := mini(target, int(pm.data.get(String(a["stat"]), 0)))
		var col: Color = a["color"] as Color

		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", ProgressionNav.make_panel_style(col if unlocked else Color(0.28, 0.34, 0.44, 0.55)))
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 12)
		m.add_theme_constant_override("margin_top", 10)
		m.add_theme_constant_override("margin_right", 12)
		m.add_theme_constant_override("margin_bottom", 10)
		panel.add_child(m)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		m.add_child(row)

		# Original circular/rounded Badge Medallion
		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(54, 54)
		var bsb := ProgressionNav.make_panel_style(col if unlocked else Color(0.4, 0.45, 0.55), Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.9) if unlocked else Color(0.1, 0.12, 0.18), 26)
		bsb.border_width_left = 2
		bsb.border_width_top = 2
		bsb.border_width_right = 2
		bsb.border_width_bottom = 2
		badge.add_theme_stylebox_override("panel", bsb)
		var gl := Label.new()
		gl.text = String(a["glyph"])
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		gl.add_theme_font_size_override("font_size", 18)
		gl.add_theme_color_override("font_color", col if unlocked else Color(0.55, 0.6, 0.68))
		badge.add_child(gl)
		row.add_child(badge)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 4)
		row.add_child(vb)

		var top_r := HBoxContainer.new()
		vb.add_child(top_r)
		var t_lbl := Label.new()
		t_lbl.text = String(a["title"]).to_upper()
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_lbl.add_theme_font_size_override("font_size", 15)
		t_lbl.add_theme_color_override("font_color", col if unlocked else Color(0.72, 0.78, 0.86))
		top_r.add_child(t_lbl)

		var st_lbl := Label.new()
		st_lbl.text = "UNLOCKED (+%d XP)" % int(a["xp"]) if unlocked else "+%d XP" % int(a["xp"])
		st_lbl.add_theme_font_size_override("font_size", 12)
		st_lbl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.68) if unlocked else Color(1.0, 0.85, 0.35))
		top_r.add_child(st_lbl)

		var desc := Label.new()
		desc.text = String(a["desc"])
		desc.add_theme_font_size_override("font_size", 12)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(desc)

		var pr := HBoxContainer.new()
		pr.add_theme_constant_override("separation", 8)
		vb.add_child(pr)
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(0, 10)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.max_value = float(target)
		pb.value = float(cur_val)
		pb.show_percentage = false
		pr.add_child(pb)
		var p_txt := Label.new()
		p_txt.text = "%d / %d" % [cur_val, target]
		p_txt.add_theme_font_size_override("font_size", 12)
		pr.add_child(p_txt)

		grid.add_child(panel)
