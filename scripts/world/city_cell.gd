class_name CityCell
extends Node3D
## Represents one modular 50m x 50m Infinity City world cell.
## Supports distance-based streaming between lightweight far skyline proxy
## meshes and full detailed district/block scenes without duplicating instances.

enum CellState {
	UNLOADED,
	PROXY_FAR,
	LOADED_FULL,
}

@export var grid_coords: Vector2i = Vector2i.ZERO
@export var district_name: String = "Infinity Central District"
@export var zone_label: String = "City Sector"
@export_file("*.tscn") var detail_scene_path: String = ""
@export var keep_always_loaded: bool = false
@export var proxy_height: float = 28.0
@export var proxy_footprint: Vector2 = Vector2(22.0, 22.0)

var state: int = CellState.UNLOADED
var _detail_instance: Node3D = null
var _proxy_mesh: MeshInstance3D = null


func _ready() -> void:
	_ensure_proxy_visual()
	if keep_always_loaded:
		load_full_detail()
	else:
		show_proxy_only()


func get_world_center() -> Vector3:
	return global_position


func is_full_loaded() -> bool:
	return state == CellState.LOADED_FULL and is_instance_valid(_detail_instance)


func show_proxy_only() -> void:
	if keep_always_loaded:
		return
	if _detail_instance and is_instance_valid(_detail_instance):
		_detail_instance.queue_free()
		_detail_instance = null
	_ensure_proxy_visual()
	if _proxy_mesh:
		_proxy_mesh.visible = true
	state = CellState.PROXY_FAR


func load_full_detail() -> bool:
	if state == CellState.LOADED_FULL and is_instance_valid(_detail_instance):
		return false
	if detail_scene_path.is_empty():
		state = CellState.LOADED_FULL
		if _proxy_mesh:
			_proxy_mesh.visible = false
		return false

	# Never create duplicate instances
	if _detail_instance and is_instance_valid(_detail_instance):
		_detail_instance.queue_free()
		_detail_instance = null

	var packed := load(detail_scene_path) as PackedScene
	if not packed:
		push_warning("CityCell failed to load scene: " + detail_scene_path)
		return false

	var inst := packed.instantiate() as Node3D
	if not inst:
		return false
	inst.name = "DetailBlock"
	add_child(inst)
	_detail_instance = inst
	if _proxy_mesh:
		_proxy_mesh.visible = false
	state = CellState.LOADED_FULL
	return true


func get_loaded_detail_count() -> int:
	var count := 0
	for child in get_children():
		if child.name.begins_with("DetailBlock") and is_instance_valid(child) and not child.is_queued_for_deletion():
			count += 1
	return count


func _ensure_proxy_visual() -> void:
	if _proxy_mesh and is_instance_valid(_proxy_mesh):
		return
	_proxy_mesh = MeshInstance3D.new()
	_proxy_mesh.name = "FarSkylineProxy"
	var box := BoxMesh.new()
	box.size = Vector3(proxy_footprint.x, proxy_height, proxy_footprint.y)
	var mat := load("res://assets/materials/city/mat_building_windows.tres") as Material
	if mat:
		box.material = mat
	_proxy_mesh.mesh = box
	_proxy_mesh.position = Vector3(0.0, proxy_height * 0.5, 0.0)
	_proxy_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_proxy_mesh)
