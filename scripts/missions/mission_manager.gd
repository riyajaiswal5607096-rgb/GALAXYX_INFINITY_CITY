class_name MissionManager
extends Node
## Coordinates Infinity City combat objectives, 3D world beacons, enemy defeat
## tracking, completion rewards/feedback, and minimap marker synchronization.

signal objectives_updated(objectives: Array[MissionObjective])
signal objective_completed(objective: MissionObjective)
signal all_objectives_completed()

const COMPLETE_SFX_PATH := "res://assets/audio/combat/mission_complete.tres"

var objectives: Array[MissionObjective] = []
var _beacons: Dictionary = {}  # objective_id -> Node3D
var _world_root: Node3D = null
var _sfx_player: AudioStreamPlayer = null


func setup(world_root: Node3D, spawn_manager: EnemySpawnManager) -> void:
	_world_root = world_root
	_setup_audio()
	_create_initial_objectives()
	_spawn_world_beacons()

	if spawn_manager and not spawn_manager.enemy_defeated.is_connected(_on_enemy_defeated):
		spawn_manager.enemy_defeated.connect(_on_enemy_defeated)

	objectives_updated.emit(objectives)


func _create_initial_objectives() -> void:
	objectives.clear()

	var o1 := MissionObjective.new()
	o1.objective_id = "clear_plaza"
	o1.title = "Clear the Plaza"
	o1.description = "Defeat 3 hostile Combat Drones invading Central Plaza."
	o1.target_enemy_id = "combat_drone"
	o1.target_zone_tag = "plaza"
	o1.target_count = 3
	o1.target_location = Vector3(0.0, 0.08, -6.0)
	o1.reward_text = "+150 Hero Merit | Central Plaza Secured"
	o1.status = MissionObjective.Status.ACTIVE
	objectives.append(o1)

	var o2 := MissionObjective.new()
	o2.objective_id = "protect_hub"
	o2.title = "Protect the Command Hub"
	o2.description = "Defeat 2 Assault Robots threatening Hero Command & Info Hub."
	o2.target_enemy_id = "assault_robot"
	o2.target_zone_tag = "hub"
	o2.target_count = 2
	o2.target_location = Vector3(0.0, 0.08, 32.0)
	o2.reward_text = "+200 Hero Merit | Command Hub Defended"
	o2.status = MissionObjective.Status.ACTIVE
	objectives.append(o2)

	var o3 := MissionObjective.new()
	o3.objective_id = "eliminate_elite"
	o3.title = "Eliminate the Elite Guardian"
	o3.description = "Locate and defeat the Elite Guardian in Neon Shopping Street."
	o3.target_enemy_id = "elite_guardian"
	o3.target_zone_tag = "market"
	o3.target_count = 1
	o3.target_location = Vector3(50.0, 0.08, 2.0)
	o3.reward_text = "+350 Hero Merit | Sector Threat Neutralized"
	o3.status = MissionObjective.Status.ACTIVE
	objectives.append(o3)


func _on_enemy_defeated(enemy_id: String, zone_tag: String, _world_pos: Vector3) -> void:
	var changed := false
	for obj in objectives:
		if obj.is_completed():
			continue
		var id_match := obj.target_enemy_id.is_empty() or obj.target_enemy_id == enemy_id
		var zone_match := obj.target_zone_tag.is_empty() or obj.target_zone_tag == zone_tag
		if id_match and zone_match:
			var completed_now := obj.register_progress(1)
			changed = true
			if completed_now:
				_remove_beacon(obj.objective_id)
				_play_complete_sfx()
				objective_completed.emit(obj)
				if are_all_completed():
					all_objectives_completed.emit()

	if changed:
		objectives_updated.emit(objectives)


func are_all_completed() -> bool:
	for obj in objectives:
		if not obj.is_completed():
			return false
	return not objectives.is_empty()


func get_active_objectives() -> Array[MissionObjective]:
	var out: Array[MissionObjective] = []
	for obj in objectives:
		if not obj.is_completed():
			out.append(obj)
	return out


func get_objective_by_id(id: String) -> MissionObjective:
	for obj in objectives:
		if obj.objective_id == id:
			return obj
	return null


func _spawn_world_beacons() -> void:
	if not _world_root:
		return
	for obj in objectives:
		if obj.is_completed():
			continue
		var beacon := Node3D.new()
		beacon.name = "MissionBeacon_" + obj.objective_id
		beacon.position = obj.target_location

		var ring := MeshInstance3D.new()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var torus := TorusMesh.new()
		torus.inner_radius = 1.15
		torus.outer_radius = 1.35
		torus.rings = 18
		torus.ring_segments = 6
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.84, 0.22, 0.9)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		torus.material = mat
		ring.mesh = torus
		ring.position = Vector3(0.0, 0.14, 0.0)
		beacon.add_child(ring)

		var beam := MeshInstance3D.new()
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.14
		cyl.height = 14.0
		cyl.radial_segments = 8
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.albedo_color = Color(1.0, 0.85, 0.25, 0.36)
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cyl.material = bmat
		beam.mesh = cyl
		beam.position = Vector3(0.0, 7.0, 0.0)
		beacon.add_child(beam)

		_world_root.add_child(beacon)
		_beacons[obj.objective_id] = beacon


func _remove_beacon(objective_id: String) -> void:
	if _beacons.has(objective_id):
		var node := _beacons[objective_id] as Node
		_beacons.erase(objective_id)
		if node and is_instance_valid(node):
			node.queue_free()


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -5.0
	if ResourceLoader.exists(COMPLETE_SFX_PATH):
		_sfx_player.stream = load(COMPLETE_SFX_PATH) as AudioStream
	add_child(_sfx_player)


func _play_complete_sfx() -> void:
	if DisplayServer.get_name() != "headless" and _sfx_player and _sfx_player.stream:
		_sfx_player.play()
