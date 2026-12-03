class_name EnemySpawnManager
extends Node3D
## Manages encounter zones across Infinity Central District, integrated with
## CityStreamingManager to cap active enemies, prevent duplicates, avoid
## spawning on top of the player, and unload enemies in distant cells.

signal enemy_defeated(enemy_id: String, zone_tag: String, world_pos: Vector3)

const DRONE_SCENE := preload("res://scenes/combat/enemies/enemy_combat_drone.tscn")
const ROBOT_SCENE := preload("res://scenes/combat/enemies/enemy_assault_robot.tscn")
const ELITE_SCENE := preload("res://scenes/combat/enemies/enemy_elite_guardian.tscn")

@export var max_active_enemies: int = 12
@export var min_spawn_dist_from_player: float = 18.0
@export var respawn_delay: float = 18.0

var _streaming: CityStreamingManager = null
var _player: Node3D = null
var _slots: Array[Dictionary] = []


func setup(streaming: CityStreamingManager, player: Node3D) -> void:
	_streaming = streaming
	_player = player
	_define_encounter_slots()

	if _streaming:
		if not _streaming.cell_loaded.is_connected(_on_cell_loaded):
			_streaming.cell_loaded.connect(_on_cell_loaded)
		if not _streaming.cell_unloaded.is_connected(_on_cell_unloaded):
			_streaming.cell_unloaded.connect(_on_cell_unloaded)

	# Initial spawn across currently loaded cells
	_evaluate_slots(true)


func set_player(player: Node3D) -> void:
	_player = player


func _define_encounter_slots() -> void:
	_slots.clear()
	var defs := [
		# Objective 1: Clear the Plaza (3 Combat Drones in Central Plaza cell (0,0), safe perimeter around spawn)
		{"slot": "plaza_drone_1", "zone": "plaza", "cell": Vector2i(0, 0), "type": "combat_drone", "pos": Vector3(16.5, 2.0, -13.5)},
		{"slot": "plaza_drone_2", "zone": "plaza", "cell": Vector2i(0, 0), "type": "combat_drone", "pos": Vector3(-16.5, 2.0, -13.5)},
		{"slot": "plaza_drone_3", "zone": "plaza", "cell": Vector2i(0, 0), "type": "combat_drone", "pos": Vector3(0.0, 2.0, -21.0)},
		# Objective 2: Protect the Command Hub (2 Assault Robots near Hub cell (0,1))
		{"slot": "hub_robot_1", "zone": "hub", "cell": Vector2i(0, 1), "type": "assault_robot", "pos": Vector3(-10.5, 0.14, 39.5)},
		{"slot": "hub_robot_2", "zone": "hub", "cell": Vector2i(0, 1), "type": "assault_robot", "pos": Vector3(10.5, 0.14, 39.5)},
		# Objective 3: Eliminate the Elite Guardian in Neon Shopping Street cell (1,0)
		{"slot": "market_elite_1", "zone": "market", "cell": Vector2i(1, 0), "type": "elite_guardian", "pos": Vector3(50.0, 0.14, 2.0)},
		# Side patrols: Verdant Cyber Park (-1,0) & Civic Sector (-1,1)
		{"slot": "park_drone_1", "zone": "park", "cell": Vector2i(-1, 0), "type": "combat_drone", "pos": Vector3(-50.0, 2.0, -10.0)},
		{"slot": "park_robot_1", "zone": "park", "cell": Vector2i(-1, 0), "type": "assault_robot", "pos": Vector3(-50.0, 0.14, 12.0)},
		{"slot": "civic_robot_1", "zone": "civic", "cell": Vector2i(-1, 1), "type": "assault_robot", "pos": Vector3(-50.0, 0.14, 50.0)},
		# Quantum Industrial Docks: Reactor Core (4,0), Research Facility (3,-1), Docks (3,0)
		{"slot": "reactor_robot_1", "zone": "reactor", "cell": Vector2i(4, 0), "type": "assault_robot", "pos": Vector3(191.0, 0.14, 10.0)},
		{"slot": "reactor_robot_2", "zone": "reactor", "cell": Vector2i(4, 0), "type": "assault_robot", "pos": Vector3(209.0, 0.14, 10.0)},
		{"slot": "reactor_drone_1", "zone": "reactor", "cell": Vector2i(4, 0), "type": "combat_drone", "pos": Vector3(200.0, 2.1, -13.0)},
		{"slot": "research_elite_1", "zone": "research", "cell": Vector2i(3, -1), "type": "elite_guardian", "pos": Vector3(145.0, 0.14, -40.0)},
		{"slot": "research_elite_2", "zone": "research", "cell": Vector2i(3, -1), "type": "elite_guardian", "pos": Vector3(155.0, 0.14, -40.0)},
		{"slot": "docks_drone_1", "zone": "docks", "cell": Vector2i(3, 0), "type": "combat_drone", "pos": Vector3(150.0, 2.1, 8.0)},
	]
	for d in defs:
		d["instance"] = null
		d["cooldown"] = 0.0
		d["never_cleared"] = true
		_slots.append(d)


func _process(delta: float) -> void:
	var dirty := false
	for s in _slots:
		var inst := s["instance"] as Node
		if inst != null and not is_instance_valid(inst):
			s["instance"] = null
		if s["instance"] == null and float(s["cooldown"]) > 0.0:
			s["cooldown"] = maxf(0.0, float(s["cooldown"]) - delta)
			if float(s["cooldown"]) <= 0.0:
				dirty = true
	if dirty:
		_evaluate_slots(false)


func _evaluate_slots(ignore_cooldown: bool) -> void:
	for s in _slots:
		if get_active_enemy_count() >= max_active_enemies:
			return
		if s["instance"] != null and is_instance_valid(s["instance"]):
			continue
		if not ignore_cooldown and float(s["cooldown"]) > 0.0:
			continue
		if _streaming:
			var cell := _streaming.get_cell_at_grid(s["cell"])
			if not cell or not cell.is_full_loaded():
				continue
		if _player and is_instance_valid(_player):
			var d := _player.global_position.distance_to(s["pos"])
			if d < min_spawn_dist_from_player:
				continue
		_spawn_slot(s)


func _spawn_slot(s: Dictionary) -> void:
	if s["instance"] != null and is_instance_valid(s["instance"]):
		return
	var packed: PackedScene = DRONE_SCENE
	match String(s["type"]):
		"assault_robot":
			packed = ROBOT_SCENE
		"elite_guardian":
			packed = ELITE_SCENE
	var enemy := packed.instantiate() as EnemyBase
	if not enemy:
		return
	enemy.name = "Enemy_" + String(s["slot"])
	enemy.zone_tag = String(s["zone"])
	enemy.position = s["pos"]
	var slot_ref := s
	enemy.defeated.connect(func(e: EnemyBase):
		slot_ref["instance"] = null
		slot_ref["cooldown"] = respawn_delay
		enemy_defeated.emit(e.enemy_id, e.zone_tag, e.global_position)
	)
	add_child(enemy)
	s["instance"] = enemy


func _on_cell_loaded(grid_coords: Vector2i, _zone: String) -> void:
	for s in _slots:
		if s["cell"] == grid_coords and s["instance"] == null and float(s["cooldown"]) <= 0.0:
			if get_active_enemy_count() < max_active_enemies:
				if not _player or not is_instance_valid(_player) or _player.global_position.distance_to(s["pos"]) >= min_spawn_dist_from_player:
					_spawn_slot(s)


func _on_cell_unloaded(grid_coords: Vector2i, _zone: String) -> void:
	for s in _slots:
		if s["cell"] == grid_coords and s["instance"] != null and is_instance_valid(s["instance"]):
			var inst: Node = s["instance"]
			s["instance"] = null
			inst.queue_free()


func get_active_enemy_count() -> int:
	var count := 0
	for s in _slots:
		if s["instance"] != null and is_instance_valid(s["instance"]) and not (s["instance"] as Node).is_queued_for_deletion():
			count += 1
	return count


func get_spawn_stats() -> Dictionary:
	return {
		"total_slots": _slots.size(),
		"active_enemies": get_active_enemy_count(),
		"max_cap": max_active_enemies,
	}


func spawn_mission_enemy(enemy_type: String, zone_tag: String, world_pos: Vector3, slot_name: String) -> EnemyBase:
	var packed: PackedScene = DRONE_SCENE
	match enemy_type:
		"assault_robot":
			packed = ROBOT_SCENE
		"elite_guardian":
			packed = ELITE_SCENE
	var enemy := packed.instantiate() as EnemyBase
	if not enemy:
		return null
	enemy.name = "MissionEnemy_" + slot_name
	enemy.zone_tag = zone_tag
	enemy.position = world_pos
	enemy.defeated.connect(func(e: EnemyBase):
		enemy_defeated.emit(e.enemy_id, e.zone_tag, e.global_position)
	)
	add_child(enemy)
	return enemy
