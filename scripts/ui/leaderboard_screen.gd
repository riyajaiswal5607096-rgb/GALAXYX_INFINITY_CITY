class_name LeaderboardScreen
extends Control
## Local Top-10 Leaderboard & 2P Match Log Screen (Milestone 6):
## Sorts up to 10 entries across Highest Level, Highest Survival Score,
## Most Enemies Eliminated, and Most Guardian Showdown Wins, lets players
## customize their Callsign, and displays local 2P head-to-head results separately.

const CATEGORIES := [
	{"id": "level", "label": "HIGHEST LEVEL"},
	{"id": "survival_score", "label": "SURVIVAL SCORE"},
	{"id": "eliminations", "label": "ENEMIES ELIMINATED"},
	{"id": "showdown_wins", "label": "SHOWDOWN WINS"},
]

@onready var top_nav: HBoxContainer = %TopNav
@onready var cat_row: HBoxContainer = %CategoryRow
@onready var entries_box: VBoxContainer = %LeaderboardEntriesBox
@onready var matches_box: VBoxContainer = %ShowdownMatchesBox
@onready var name_edit: LineEdit = %LbNameEdit
@onready var save_btn: Button = %LbSaveNameBtn

var _active_cat: String = "level"


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	ProgressionNav.populate_top_bar(top_nav, "leaderboard", self)
	var pm: Variant = ProgressionCatalog.pm()
	if name_edit and pm:
		name_edit.text = String(pm.get_player_name())
	if save_btn:
		save_btn.pressed.connect(_on_save_name)
	_build_category_tabs()
	_refresh_table()
	_refresh_matches()


func _on_save_name() -> void:
	var pm: Variant = ProgressionCatalog.pm()
	if name_edit and pm:
		pm.set_player_name(name_edit.text)
		_refresh_table()


func _build_category_tabs() -> void:
	for c in cat_row.get_children():
		c.queue_free()
	for cat in CATEGORIES:
		var cid := String(cat["id"])
		var btn := Button.new()
		btn.text = String(cat["label"])
		btn.custom_minimum_size = Vector2(0, 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if cid == _active_cat:
			var sb := ProgressionNav.make_cta_style(Color(1.0, 0.25, 0.68))
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("hover", sb)
		btn.pressed.connect(func():
			_active_cat = cid
			_build_category_tabs()
			_refresh_table()
		)
		cat_row.add_child(btn)


func _refresh_table() -> void:
	for c in entries_box.get_children():
		c.queue_free()
	var pm: Variant = ProgressionCatalog.pm()
	var list: Array = pm.get_leaderboard(_active_cat) if pm else []
	if list.is_empty():
		var emp := Label.new()
		emp.text = "No local records in this category yet. Play a mode to claim Rank #1!"
		emp.add_theme_color_override("font_color", Color(0.7, 0.8, 0.94))
		entries_box.add_child(emp)
		return

	for i in range(list.size()):
		var item: Dictionary = list[i]
		var row_panel := PanelContainer.new()
		var rank_col := Color(1.0, 0.85, 0.25) if i == 0 else (Color(0.2, 0.92, 1.0) if i < 3 else Color(0.32, 0.4, 0.54, 0.6))
		row_panel.add_theme_stylebox_override("panel", ProgressionNav.make_panel_style(rank_col))
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 12)
		m.add_theme_constant_override("margin_top", 7)
		m.add_theme_constant_override("margin_right", 12)
		m.add_theme_constant_override("margin_bottom", 7)
		row_panel.add_child(m)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		m.add_child(hb)

		var r_lbl := Label.new()
		r_lbl.text = "#%d" % (i + 1)
		r_lbl.custom_minimum_size = Vector2(44, 0)
		r_lbl.add_theme_color_override("font_color", rank_col)
		r_lbl.add_theme_font_size_override("font_size", 16)
		hb.add_child(r_lbl)

		var n_lbl := Label.new()
		n_lbl.text = String(item["name"])
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.add_theme_font_size_override("font_size", 15)
		hb.add_child(n_lbl)

		var d_lbl := Label.new()
		d_lbl.text = String(item.get("detail", ""))
		d_lbl.add_theme_color_override("font_color", Color(0.72, 0.84, 0.98))
		d_lbl.add_theme_font_size_override("font_size", 13)
		hb.add_child(d_lbl)

		var s_lbl := Label.new()
		s_lbl.text = str(int(item["score"]))
		s_lbl.custom_minimum_size = Vector2(90, 0)
		s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		s_lbl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.72))
		s_lbl.add_theme_font_size_override("font_size", 16)
		hb.add_child(s_lbl)

		entries_box.add_child(row_panel)


func _refresh_matches() -> void:
	for c in matches_box.get_children():
		c.queue_free()
	var pm: Variant = ProgressionCatalog.pm()
	var matches: Array = pm.data.get("showdown_matches", []) if pm else []
	if matches.is_empty():
		var emp := Label.new()
		emp.text = "No local 2P Showdown matches played yet."
		emp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		matches_box.add_child(emp)
		return
	for m in matches:
		var md: Dictionary = m
		var w := int(md.get("winner", 0))
		var wtxt := "P1 WIN" if w == 1 else ("P2 WIN" if w == 2 else "DRAW")
		var lbl := Label.new()
		lbl.text = "[%s] %d - %d (%s vs %s)" % [
			wtxt,
			int(md.get("p1_score", 0)),
			int(md.get("p2_score", 0)),
			String(md.get("p1_hero", "nova")),
			String(md.get("p2_hero", "volt")),
		]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.2, 0.92, 1.0) if w == 1 else Color(1.0, 0.36, 0.78))
		matches_box.add_child(lbl)
