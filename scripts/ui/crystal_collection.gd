class_name CrystalCollectionScreen
extends Control
## Cosmic Energy Crystal Collection Showcase (Milestone 4):
## Displays all 6 storyline crystals (collected vs missing), their district origins,
## XP progression bonuses, and Cosmic Convergence Portal completion status.

@onready var top_nav: HBoxContainer = %TopNav
@onready var summary_lbl: Label = %CrystalSummaryLabel
@onready var grid: GridContainer = %CrystalGrid


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	ProgressionNav.populate_top_bar(top_nav, "crystals", self)
	_refresh()


func _refresh() -> void:
	var pm: Variant = ProgressionCatalog.pm()
	if not pm:
		return
	var count := int(pm.data.get("crystals_collected", 0))
	if summary_lbl:
		summary_lbl.text = "%d / 6 ENERGY CRYSTALS RECOVERED  •  %s" % [
			count,
			"COSMIC PORTAL SEALED!" if count >= 6 else "Collect crystals in Story Campaign Missions 1-6"
		]
	if not grid:
		return
	for c in grid.get_children():
		c.queue_free()

	for cinfo in ProgressionCatalog.CRYSTAL_CATALOG:
		var idx := int(cinfo["index"])
		var owned := bool(pm.has_crystal(idx))
		var col: Color = cinfo["color"] as Color

		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", ProgressionNav.make_panel_style(col if owned else Color(0.28, 0.34, 0.44, 0.55)))
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 14)
		m.add_theme_constant_override("margin_top", 12)
		m.add_theme_constant_override("margin_right", 14)
		m.add_theme_constant_override("margin_bottom", 12)
		panel.add_child(m)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		m.add_child(vb)

		var hdr_row := HBoxContainer.new()
		hdr_row.add_theme_constant_override("separation", 10)
		vb.add_child(hdr_row)

		var gem := ColorRect.new()
		gem.custom_minimum_size = Vector2(22, 34)
		gem.color = col if owned else Color(0.22, 0.25, 0.32, 0.7)
		hdr_row.add_child(gem)

		var title := Label.new()
		title.text = "CRYSTAL %d: %s" % [idx, String(cinfo["name"]).to_upper()]
		title.add_theme_font_size_override("font_size", 16)
		title.add_theme_color_override("font_color", col if owned else Color(0.6, 0.66, 0.74))
		hdr_row.add_child(title)

		var dist := Label.new()
		dist.text = "Sector: %s  |  Reward: +%d XP" % [String(cinfo["district"]), int(cinfo["xp"])]
		dist.add_theme_font_size_override("font_size", 12)
		dist.add_theme_color_override("font_color", Color(0.82, 0.9, 1.0, 0.85))
		vb.add_child(dist)

		var desc := Label.new()
		desc.text = String(cinfo["desc"])
		desc.add_theme_font_size_override("font_size", 12)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(desc)

		var st := Label.new()
		st.text = "STATUS: COLLECTED" if owned else "STATUS: MISSING (MISSION %d)" % idx
		st.add_theme_font_size_override("font_size", 13)
		st.add_theme_color_override("font_color", Color(0.28, 1.0, 0.68) if owned else Color(1.0, 0.48, 0.56))
		vb.add_child(st)

		grid.add_child(panel)
