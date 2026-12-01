class_name CityStreamingManager
extends Node3D
## Distance-based modular world streaming controller for Infinity City.
## Evaluates CityCell distances around the active player with hysteresis and
## caps per-frame instantiations to keep frame pacing smooth on Intel UHD 620.

signal cell_loaded(grid_coords: Vector2i, zone_label: String)
signal cell_unloaded(grid_coords: Vector2i, zone_label: String)
signal active_zone_changed(district_name: String, zone_label: String)

@export var full_load_radius: float = 90.0
@export var unload_radius: float = 122.0
@export var max_loads_per_frame: int = 1
@export var update_interval: float = 0.2

var _cells: Array[CityCell] = []
var _target_node: Node3D = null
var _timer: float = 0.0
var _current_zone: String = ""


func register_cells() -> void:
	_cells.clear()
	for child in get_children():
		if child is CityCell:
			_cells.append(child as CityCell)


func set_target(target: Node3D) -> void:
	_target_node = target


func warmup_around(world_pos: Vector3) -> void:
	if _cells.is_empty():
		register_cells()
	for cell in _cells:
		if not is_instance_valid(cell):
			continue
		var dist := _dist_xz(world_pos, cell.get_world_center())
		if cell.keep_always_loaded or dist <= full_load_radius:
			if cell.load_full_detail():
				cell_loaded.emit(cell.grid_coords, cell.zone_label)
		elif dist >= unload_radius:
			cell.show_proxy_only()
	_update_active_zone(world_pos)


func step_streaming(world_pos: Vector3) -> void:
	if _cells.is_empty():
		register_cells()

	var loads_this_step := 0
	# Sort candidates by distance so closest cells stream in first
	var load_candidates: Array[Dictionary] = []

	for cell in _cells:
		if not is_instance_valid(cell) or cell.keep_always_loaded:
			continue
		var dist := _dist_xz(world_pos, cell.get_world_center())
		if dist <= full_load_radius and not cell.is_full_loaded():
			load_candidates.append({"cell": cell, "dist": dist})
		elif dist >= unload_radius and cell.is_full_loaded():
			cell.show_proxy_only()
			cell_unloaded.emit(cell.grid_coords, cell.zone_label)

	load_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) < float(b["dist"])
	)

	for entry in load_candidates:
		if loads_this_step >= max_loads_per_frame:
			break
		var cell: CityCell = entry["cell"]
		if cell.load_full_detail():
			loads_this_step += 1
			cell_loaded.emit(cell.grid_coords, cell.zone_label)

	_update_active_zone(world_pos)


func _process(delta: float) -> void:
	if not _target_node or not is_instance_valid(_target_node):
		return
	_timer += delta
	if _timer < update_interval:
		return
	_timer = 0.0
	step_streaming(_target_node.global_position)


func get_streaming_stats() -> Dictionary:
	var loaded_count := 0
	var proxy_count := 0
	var duplicate_count := 0
	for cell in _cells:
		if not is_instance_valid(cell):
			continue
		if cell.is_full_loaded():
			loaded_count += 1
		else:
			proxy_count += 1
		if cell.get_loaded_detail_count() > 1:
			duplicate_count += cell.get_loaded_detail_count() - 1
	return {
		"total_cells": _cells.size(),
		"loaded_full": loaded_count,
		"proxy_far": proxy_count,
		"duplicates": duplicate_count,
	}


func get_cell_at_grid(coords: Vector2i) -> CityCell:
	for cell in _cells:
		if is_instance_valid(cell) and cell.grid_coords == coords:
			return cell
	return null


func _update_active_zone(world_pos: Vector3) -> void:
	var best_cell: CityCell = null
	var best_dist := INF
	for cell in _cells:
		if not is_instance_valid(cell):
			continue
		var d := _dist_xz(world_pos, cell.get_world_center())
		if d < best_dist:
			best_dist = d
			best_cell = cell
	if best_cell and best_cell.zone_label != _current_zone:
		_current_zone = best_cell.zone_label
		active_zone_changed.emit(best_cell.district_name, best_cell.zone_label)


func _dist_xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
