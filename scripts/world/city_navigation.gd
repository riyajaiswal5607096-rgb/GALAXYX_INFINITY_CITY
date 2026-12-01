class_name CityNavigation
extends Control
## Lightweight 2D minimap and landmark/mission compass HUD for Infinity City.
## Draws city avenues, blocks, player heading, landmarks (P,N,H,K,M,S),
## Boss Arena marker (B), and active Mission Objective diamonds without 3D GPU cost.

const LANDMARKS := [
	{"id": "P", "name": "Central Plaza", "pos": Vector3(0.0, 0.0, 0.0), "color": Color(0.0, 0.94, 1.0, 1.0)},
	{"id": "N", "name": "Nexus Tower", "pos": Vector3(0.0, 0.0, -50.0), "color": Color(1.0, 0.28, 0.72, 1.0)},
	{"id": "H", "name": "Hero Hub", "pos": Vector3(0.0, 0.0, 44.0), "color": Color(0.35, 0.98, 0.72, 1.0)},
	{"id": "K", "name": "Cyber Park", "pos": Vector3(-50.0, 0.0, 0.0), "color": Color(0.45, 0.95, 0.45, 1.0)},
	{"id": "M", "name": "Neon Market", "pos": Vector3(50.0, 0.0, 0.0), "color": Color(1.0, 0.72, 0.25, 1.0)},
	{"id": "S", "name": "Spawn", "pos": Vector3(0.0, 0.0, 12.5), "color": Color(0.85, 0.92, 1.0, 0.9)},
	{"id": "B", "name": "Void Arena", "pos": Vector3(0.0, 0.0, -100.0), "color": Color(0.88, 0.25, 1.0, 1.0)},
	{"id": "Q", "name": "Quantum Reactor", "pos": Vector3(200.0, 0.0, 0.0), "color": Color(1.0, 0.58, 0.16, 1.0)},
	{"id": "R", "name": "Research Lab", "pos": Vector3(150.0, 0.0, -50.0), "color": Color(0.25, 0.85, 1.0, 1.0)},
]

@export var radar_range_meters: float = 95.0

var _player: HeroCharacter = null
var _district_label: Label = null
var _zone_label: Label = null
var _coords_label: Label = null
var _nearest_label: Label = null
var _obj_dist_label: Label = null
var _active_objectives: Array[MissionObjective] = []


func bind_hud(
	player: HeroCharacter,
	district_lbl: Label,
	zone_lbl: Label,
	coords_lbl: Label,
	nearest_lbl: Label,
	obj_dist_lbl: Label = null
) -> void:
	_player = player
	_district_label = district_lbl
	_zone_label = zone_lbl
	_coords_label = coords_lbl
	_nearest_label = nearest_lbl
	_obj_dist_label = obj_dist_lbl
	queue_redraw()


func set_zone_text(district_name: String, zone_name: String) -> void:
	if _district_label:
		_district_label.text = district_name.to_upper()
	if _zone_label:
		_zone_label.text = zone_name


func set_active_objectives(objs: Array[MissionObjective]) -> void:
	_active_objectives.clear()
	for o in objs:
		if not o.is_completed():
			_active_objectives.append(o)
	queue_redraw()


func get_active_marker_count() -> int:
	return _active_objectives.size()


func _process(_delta: float) -> void:
	if not _player or not is_instance_valid(_player):
		return
	var p := _player.global_position
	if _coords_label:
		_coords_label.text = "POS  X:%+.0f  Z:%+.0f" % [p.x, p.z]
	if _nearest_label:
		var best_name := "Central Plaza"
		var best_d := INF
		for lm in LANDMARKS:
			var d := Vector2(p.x - lm["pos"].x, p.z - lm["pos"].z).length()
			if d < best_d:
				best_d = d
				best_name = String(lm["name"])
		_nearest_label.text = "NEAREST: %s (%dm)" % [best_name, int(round(best_d))]
	if _obj_dist_label:
		if _active_objectives.is_empty():
			_obj_dist_label.text = "OBJ: All District Tasks Complete"
		else:
			var best_obj: MissionObjective = _active_objectives[0]
			var best_od := INF
			for o in _active_objectives:
				var od := Vector2(p.x - o.target_location.x, p.z - o.target_location.z).length()
				if od < best_od:
					best_od = od
					best_obj = o
			_obj_dist_label.text = "OBJ: %s (%dm)" % [best_obj.title, int(round(best_od))]
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.04, 0.07, 0.14, 0.86), true)
	draw_rect(r, Color(0.0, 0.86, 1.0, 0.65), false, 2.0)

	var center := size * 0.5
	var scale_px := (minf(size.x, size.y) * 0.46) / radar_range_meters
	var p_pos := _player.global_position if (_player and is_instance_valid(_player)) else Vector3.ZERO
	var max_r := minf(size.x, size.y) * 0.44

	# City blocks (Infinity Central District + Quantum Industrial Docks)
	for bx in range(-2, 6):
		for bz in range(-2, 3):
			if (abs(bx) == 2 and abs(bz) == 2) or (bx >= 3 and abs(bz) == 2):
				continue
			var b_center := Vector3(bx * 50.0, 0.0, bz * 50.0)
			var rel := Vector2(b_center.x - p_pos.x, b_center.z - p_pos.z) * scale_px + center
			var half_b := 19.0 * scale_px
			var brect := Rect2(rel - Vector2(half_b, half_b), Vector2(half_b * 2.0, half_b * 2.0))
			var clipped := brect.intersection(r.grow(-3.0))
			if clipped.size.x > 1.0 and clipped.size.y > 1.0:
				var fill := Color(0.11, 0.24, 0.20, 0.72) if (bx == -1 and bz == 0) else (
					Color(0.24, 0.10, 0.28, 0.72) if (bx == 0 and bz == -2) else (
						Color(0.26, 0.17, 0.10, 0.74) if bx >= 3 else Color(0.13, 0.19, 0.30, 0.68)
					)
				)
				draw_rect(clipped, fill, true)
				draw_rect(clipped, Color(0.2, 0.65, 0.85, 0.35), false, 1.0)

	# Landmarks (circles)
	var font := ThemeDB.fallback_font
	for lm in LANDMARKS:
		var lpos: Vector3 = lm["pos"]
		var offset := Vector2(lpos.x - p_pos.x, lpos.z - p_pos.z) * scale_px
		if offset.length() > max_r:
			offset = offset.normalized() * max_r
		var pt := center + offset
		var col: Color = lm["color"]
		draw_circle(pt, 3.8, col)
		if font:
			draw_string(font, pt + Vector2(5.0, -3.0), String(lm["id"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)

	# Active Mission Objective markers (gold diamonds, clearly distinct from landmarks)
	var obj_col := Color(1.0, 0.85, 0.18, 1.0)
	for obj in _active_objectives:
		var o_offset := Vector2(obj.target_location.x - p_pos.x, obj.target_location.z - p_pos.z) * scale_px
		if o_offset.length() > max_r:
			o_offset = o_offset.normalized() * max_r
		var opt := center + o_offset
		var dsize := 5.5
		var diamond := PackedVector2Array([
			opt + Vector2(0.0, -dsize),
			opt + Vector2(dsize, 0.0),
			opt + Vector2(0.0, dsize),
			opt + Vector2(-dsize, 0.0),
		])
		draw_colored_polygon(diamond, obj_col)
		if font:
			draw_string(font, opt + Vector2(6.0, 4.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, obj_col)

	# Player directional triangle
	var fwd := _player.get_facing_forward() if (_player and is_instance_valid(_player)) else Vector3.FORWARD
	var dir2 := Vector2(fwd.x, fwd.z).normalized()
	if dir2.length_squared() < 0.01:
		dir2 = Vector2(0.0, -1.0)
	var side2 := Vector2(-dir2.y, dir2.x)
	var tri := PackedVector2Array([
		center + dir2 * 8.0,
		center - dir2 * 5.0 + side2 * 5.0,
		center - dir2 * 5.0 - side2 * 5.0,
	])
	draw_colored_polygon(tri, Color(0.15, 0.98, 1.0, 1.0))
