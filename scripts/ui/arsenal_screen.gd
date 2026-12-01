class_name ArsenalScreen
extends Control
## Weapon Skins & Hero Ability Upgrades Screen (Milestone 3):
## Lets players inspect, unlock-check, equip & unequip progression weapon skins
## across all 4 weapons and balanced PvE hero ability upgrades across all 4 heroes.

@onready var top_nav: HBoxContainer = %TopNav
@onready var weapon_list_box: VBoxContainer = %WeaponListBox
@onready var upgrade_list_box: VBoxContainer = %UpgradeListBox


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	ProgressionNav.populate_top_bar(top_nav, "arsenal", self)
	_refresh()


func _refresh() -> void:
	_build_weapon_skins()
	_build_ability_upgrades()


func _build_weapon_skins() -> void:
	for c in weapon_list_box.get_children():
		c.queue_free()
	var pm: Variant = ProgressionCatalog.pm()
	if not pm:
		return

	for wp in ProgressionCatalog.get_weapon_skins():
		var sid := String(wp["id"])
		var wid := String(wp["weapon_id"])
		var unlocked := bool(pm.is_weapon_skin_unlocked(sid))
		var is_eq := (String(pm.get_equipped_weapon_skin_id(wid)) == sid)
		var rar := String(wp["rarity"])
		var rar_col: Color = ProgressionCatalog.RARITY_COLORS.get(rar, Color.CYAN)

		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ProgressionNav.make_panel_style(rar_col if unlocked else Color(0.28, 0.32, 0.42, 0.55)))
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 10)
		m.add_theme_constant_override("margin_top", 8)
		m.add_theme_constant_override("margin_right", 10)
		m.add_theme_constant_override("margin_bottom", 8)
		panel.add_child(m)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		m.add_child(row)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(18, 42)
		swatch.color = wp["beam_color"] as Color
		row.add_child(swatch)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(vb)

		var title := Label.new()
		title.text = "[%s] %s (%s)" % [wid.replace("_", " ").to_upper(), String(wp["name"]), rar]
		title.add_theme_font_size_override("font_size", 14)
		title.add_theme_color_override("font_color", rar_col if unlocked else Color(0.65, 0.7, 0.78))
		vb.add_child(title)

		var req := Label.new()
		req.text = String(wp["req_text"])
		req.add_theme_font_size_override("font_size", 11)
		req.add_theme_color_override("font_color", Color(0.8, 0.88, 0.96, 0.85))
		vb.add_child(req)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(120, 34)
		if is_eq:
			btn.text = "EQUIPPED"
			btn.disabled = true
		elif unlocked:
			btn.text = "EQUIP SKIN"
			btn.pressed.connect(func():
				var pmm: Variant = ProgressionCatalog.pm()
				if pmm:
					pmm.equip_weapon_skin(wid, sid)
				_refresh()
			)
		else:
			btn.text = "LOCKED"
			btn.disabled = true
		row.add_child(btn)
		weapon_list_box.add_child(panel)


func _build_ability_upgrades() -> void:
	for c in upgrade_list_box.get_children():
		c.queue_free()
	var pm: Variant = ProgressionCatalog.pm()
	if not pm:
		return

	for upg in ProgressionCatalog.get_ability_upgrades():
		var uid := String(upg["id"])
		var hid := String(upg["hero_id"])
		var unlocked := bool(pm.is_upgrade_unlocked(uid))
		var is_eq := bool(pm.is_upgrade_equipped(hid, uid))

		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ProgressionNav.make_panel_style(Color(0.28, 1.0, 0.72, 0.75) if unlocked else Color(0.28, 0.32, 0.42, 0.55)))
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 10)
		m.add_theme_constant_override("margin_top", 8)
		m.add_theme_constant_override("margin_right", 10)
		m.add_theme_constant_override("margin_bottom", 8)
		panel.add_child(m)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		m.add_child(row)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(vb)

		var title := Label.new()
		title.text = "%s  —  %s" % [hid.replace("_", " ").to_upper(), String(upg["name"])]
		title.add_theme_font_size_override("font_size", 14)
		title.add_theme_color_override("font_color", Color(0.25, 0.98, 0.75) if unlocked else Color(0.65, 0.7, 0.78))
		vb.add_child(title)

		var desc := Label.new()
		desc.text = "%s\nUnlock: %s" % [String(upg["desc"]), String(upg["req_text"])]
		desc.add_theme_font_size_override("font_size", 11)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(desc)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(120, 34)
		if not unlocked:
			btn.text = "LOCKED"
			btn.disabled = true
		elif is_eq:
			btn.text = "UNEQUIP"
			btn.pressed.connect(func():
				var pmm: Variant = ProgressionCatalog.pm()
				if pmm:
					pmm.toggle_upgrade(hid, uid, false)
				_refresh()
			)
		else:
			btn.text = "EQUIP MOD"
			btn.pressed.connect(func():
				var pmm: Variant = ProgressionCatalog.pm()
				if pmm:
					pmm.toggle_upgrade(hid, uid, true)
				_refresh()
			)
		row.add_child(btn)
		upgrade_list_box.add_child(panel)
