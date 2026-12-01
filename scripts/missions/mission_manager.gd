class_name MissionManager
extends Node
## Coordinates both Free Roam district objectives and the Six-Crystal Story
## Campaign (missions 1-6), spawning interactive terminals, Energy Crystals,
## mission enemy encounters, world beacons, and saving campaign progress.

signal objectives_updated(objectives: Array[MissionObjective])
signal objective_completed(objective: MissionObjective)
signal all_objectives_completed()
signal crystal_collected(crystal_idx: int, total_collected: int)
signal campaign_mission_briefing(tag: String, title: String, dialogue: String)
signal campaign_mission_completed(mission_idx: int, title: String, summary: String, is_final: bool)

const COMPLETE_SFX_PATH := "res://assets/audio/combat/mission_complete.tres"
const CRYSTAL_SCENE := preload("res://scenes/missions/energy_crystal.tscn")

const CRYSTAL_COLORS := [
	Color(0.1, 0.95, 1.0, 1.0),
	Color(1.0, 0.25, 0.72, 1.0),
	Color(1.0, 0.62, 0.14, 1.0),
	Color(0.28, 1.0, 0.56, 1.0),
	Color(0.75, 0.28, 1.0, 1.0),
	Color(1.0, 0.92, 0.35, 1.0),
]

const CAMPAIGN_DATA := [
	{
		"idx": 0,
		"id": "mission_1_first_signal",
		"title": "MISSION 1: THE FIRST SIGNAL",
		"tag": "INFINITY CENTRAL DISTRICT • CRYSTAL 1 / 6",
		"briefing": "HERO COMMAND: An anomalous cosmic pulse just ruptured Central Plaza! Hostile scout drones have locked onto the plaza signal relay.\n\n1. Activate the Plaza Signal Terminal.\n2. Defeat 3 Combat Drones.\n3. Recover Energy Crystal 1.",
		"summary": "Central Plaza signal stabilized and Energy Crystal 1 secured!\nNext threat detected along Neon Shopping Street.",
		"crystal_pos": Vector3(0.0, 0.14, -2.0),
	},
	{
		"idx": 1,
		"id": "mission_2_neon_assault",
		"title": "MISSION 2: NEON STREET ASSAULT",
		"tag": "NEON SHOPPING STREET • CRYSTAL 2 / 6",
		"briefing": "CITIZEN ALERT: Heavy Assault Robots are advancing down Neon Shopping Street! Citizens are sheltering inside Neon Tech Exchange.\n\n1. Defeat the Assault Robot squad.\n2. Activate the Civilian Shield Relay.\n3. Collect Energy Crystal 2.",
		"summary": "Neon Shopping Street civilians are safe and Energy Crystal 2 is yours!\nCosmic spikes are now surging inside Quantum Industrial Docks.",
		"crystal_pos": Vector3(50.0, 0.14, 0.0),
	},
	{
		"idx": 2,
		"id": "mission_3_lost_reactor",
		"title": "MISSION 3: THE LOST REACTOR",
		"tag": "QUANTUM INDUSTRIAL DOCKS • CRYSTAL 3 / 6",
		"briefing": "DOCK CONTROL: Alien vanguard units seized the East Quantum Reactor! Travel East into Quantum Industrial Docks.\n\n1. Activate 2 Reactor Power Terminals.\n2. Clear the reactor guard force.\n3. Collect Energy Crystal 3.",
		"summary": "Quantum Reactor power stabilized and Energy Crystal 3 recovered!\nDecoded telemetry points to the Alien Research Sector.",
		"crystal_pos": Vector3(200.0, 0.14, 10.0),
	},
	{
		"idx": 3,
		"id": "mission_4_shadow_protocol",
		"title": "MISSION 4: SHADOW PROTOCOL",
		"tag": "RESEARCH SECTOR • CRYSTAL 4 / 6",
		"briefing": "INTEL BRIEF: Elite Guardians have fortified the Alien Tech Research Facility north of the docks.\n\n1. Disable 2 Research Security Terminals.\n2. Defeat 2 Elite Guardians.\n3. Recover Energy Crystal 4.",
		"summary": "Research security broken and Energy Crystal 4 acquired!\nWarning: Massive void energy detected inside North Containment Arena!",
		"crystal_pos": Vector3(150.0, 0.14, -46.0),
	},
	{
		"idx": 4,
		"id": "mission_5_void_awakens",
		"title": "MISSION 5: THE VOID AWAKENS",
		"tag": "NORTH CONTAINMENT ARENA • CRYSTAL 5 / 6",
		"briefing": "EMERGENCY BROADCAST: THE VOID COLOSSUS has awakened inside North Containment Arena! Enter the containment ring and bring it down.\n\n1. Defeat THE VOID COLOSSUS.\n2. Claim Energy Crystal 5 from the fallen colossus.",
		"summary": "THE VOID COLOSSUS shattered and Energy Crystal 5 secured!\nOnly one crystal remains to unlock the Cosmic Portal.",
		"crystal_pos": Vector3(0.0, 0.14, -95.0),
	},
	{
		"idx": 5,
		"id": "mission_6_final_convergence",
		"title": "MISSION 6: FINAL CONVERGENCE",
		"tag": "QUANTUM REACTOR CORE • FINALE",
		"briefing": "FINAL STAND: Bring the recovered crystals to the Quantum Reactor Core!\n\n1. Claim the 6th Energy Crystal.\n2. Activate the Six-Crystal Cosmic Portal.\n3. Defeat the Final Alien Vanguard and seal the rift!",
		"summary": "COSMIC PORTAL SEALED! All 6 Energy Crystals converged cleanly at Quantum Reactor Core.\nInfinity City and the GALAXYX universe are saved — Four Heroes, One Legend!",
		"crystal_pos": Vector3(200.0, 0.14, 6.0),
	},
]

var objectives: Array[MissionObjective] = []
var is_campaign_mode: bool = false
var current_mission_idx: int = 0
var crystals_count: int = 0

var _beacons: Dictionary = {}
var _mission_nodes: Array[Node] = []
var _world_root: Node3D = null
var _spawn_manager: EnemySpawnManager = null
var _sfx_player: AudioStreamPlayer = null
var _crystal_spawned: bool = false
var _mission_finished: bool = false


func setup(world_root: Node3D, spawn_manager: EnemySpawnManager) -> void:
	is_campaign_mode = false
	_world_root = world_root
	_spawn_manager = spawn_manager
	_setup_audio()
	_clear_mission_props()
	_create_free_roam_objectives()
	_spawn_world_beacons()

	if spawn_manager and not spawn_manager.enemy_defeated.is_connected(_on_enemy_defeated):
		spawn_manager.enemy_defeated.connect(_on_enemy_defeated)
	objectives_updated.emit(objectives)


func setup_campaign_mission(mission_idx: int, world_root: Node3D, spawn_manager: EnemySpawnManager) -> void:
	is_campaign_mode = true
	current_mission_idx = clampi(mission_idx, 0, CAMPAIGN_DATA.size() - 1)
	_world_root = world_root
	_spawn_manager = spawn_manager
	_crystal_spawned = false
	_mission_finished = false
	_setup_audio()
	_clear_mission_props()

	var save_data := CampaignSave.load_campaign()
	crystals_count = int(save_data.get("crystals_collected", current_mission_idx))

	if spawn_manager and not spawn_manager.enemy_defeated.is_connected(_on_enemy_defeated):
		spawn_manager.enemy_defeated.connect(_on_enemy_defeated)

	_build_campaign_objectives(current_mission_idx)
	_spawn_world_beacons()
	objectives_updated.emit(objectives)

	var mcfg: Dictionary = CAMPAIGN_DATA[current_mission_idx]
	campaign_mission_briefing.emit(String(mcfg["tag"]), String(mcfg["title"]), String(mcfg["briefing"]))


func on_boss_defeated_in_campaign() -> void:
	if not is_campaign_mode or current_mission_idx != 4:
		return
	var obj := get_objective_by_id("m5_defeat_boss")
	if obj and not obj.is_completed():
		obj.register_progress(1)
		_remove_beacon(obj.objective_id)
		objective_completed.emit(obj)
		objectives_updated.emit(objectives)
		_check_crystal_unlock()


func _create_free_roam_objectives() -> void:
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


func _build_campaign_objectives(idx: int) -> void:
	objectives.clear()
	match idx:
		0:  # Mission 1 — THE FIRST SIGNAL
			_add_obj("m1_signal", "Scan Signal Terminal", "Activate the Plaza Signal Relay.", "terminal", "m1_term_1", 1, Vector3(0.0, 0.08, -6.0), "Signal Decoded")
			_add_obj("m1_drones", "Defeat Plaza Drones", "Destroy 3 Combat Drones in Central Plaza.", "combat_drone", "plaza", 3, Vector3(11.0, 0.08, -5.0), "Sector Cleared")
			_add_obj("m1_crystal", "Collect Energy Crystal 1", "Recover Energy Crystal 1 at Central Plaza.", "crystal", "crystal_1", 1, Vector3(0.0, 0.08, -2.0), "Crystal 1 / 6")
			_spawn_terminal("m1_term_1", Vector3(0.0, 0.08, -6.0), "SIGNAL TERMINAL")

		1:  # Mission 2 — NEON STREET ASSAULT
			_add_obj("m2_robots", "Defeat Invasion Robots", "Eliminate 2 Assault Robots in Neon Shopping Street.", "assault_robot", "market_m2", 2, Vector3(50.0, 0.08, 2.0), "Street Secured")
			_add_obj("m2_shield", "Activate Civilian Relay", "Enable the Civilian Shield Relay.", "terminal", "m2_term_1", 1, Vector3(50.0, 0.08, -10.0), "Civilians Protected")
			_add_obj("m2_crystal", "Collect Energy Crystal 2", "Collect Crystal 2 on Neon Street.", "crystal", "crystal_2", 1, Vector3(50.0, 0.08, 0.0), "Crystal 2 / 6")
			_spawn_terminal("m2_term_1", Vector3(50.0, 0.08, -10.0), "CIVILIAN SHIELD RELAY")
			if _spawn_manager:
				_spawn_manager.spawn_mission_enemy("assault_robot", "market_m2", Vector3(48.0, 0.14, 6.0), "m2_r1")
				_spawn_manager.spawn_mission_enemy("assault_robot", "market_m2", Vector3(52.0, 0.14, -4.0), "m2_r2")

		2:  # Mission 3 — THE LOST REACTOR
			_add_obj("m3_terms", "Activate Power Terminals", "Power up 2 Reactor Terminals in Quantum Docks.", "terminal", "m3_term", 2, Vector3(200.0, 0.08, 0.0), "Reactor Online")
			_add_obj("m3_guards", "Defeat Reactor Guards", "Eliminate 3 enemy units guarding the Reactor.", "", "reactor", 3, Vector3(200.0, 0.08, 10.0), "Perimeter Clear")
			_add_obj("m3_crystal", "Collect Energy Crystal 3", "Claim Energy Crystal 3 at Reactor Core.", "crystal", "crystal_3", 1, Vector3(200.0, 0.08, 10.0), "Crystal 3 / 6")
			_spawn_terminal("m3_term_1", Vector3(192.0, 0.08, 0.0), "REACTOR TERMINAL A")
			_spawn_terminal("m3_term_2", Vector3(208.0, 0.08, 0.0), "REACTOR TERMINAL B")

		3:  # Mission 4 — SHADOW PROTOCOL
			_add_obj("m4_sec", "Disable Security Terminals", "Hack 2 Research Facility security locks.", "terminal", "m4_term", 2, Vector3(150.0, 0.08, -55.0), "Locks Disabled")
			_add_obj("m4_elites", "Defeat Elite Guardians", "Eliminate 2 Elite Guardians at Research Sector.", "elite_guardian", "research", 2, Vector3(150.0, 0.08, -40.0), "Facility Cleared")
			_add_obj("m4_crystal", "Collect Energy Crystal 4", "Collect Energy Crystal 4 inside the lab.", "crystal", "crystal_4", 1, Vector3(150.0, 0.08, -46.0), "Crystal 4 / 6")
			_spawn_terminal("m4_term_1", Vector3(146.0, 0.08, -55.0), "SECURITY NODE ALPHA")
			_spawn_terminal("m4_term_2", Vector3(154.0, 0.08, -55.0), "SECURITY NODE BETA")

		4:  # Mission 5 — THE VOID AWAKENS
			_add_obj("m5_defeat_boss", "Defeat THE VOID COLOSSUS", "Enter North Containment Arena & defeat the Boss.", "boss", "void_arena", 1, Vector3(0.0, 0.08, -100.0), "Void Threat Broken")
			_add_obj("m5_crystal", "Collect Energy Crystal 5", "Claim Energy Crystal 5 at North Arena.", "crystal", "crystal_5", 1, Vector3(0.0, 0.08, -95.0), "Crystal 5 / 6")

		5:  # Mission 6 — FINAL CONVERGENCE
			_add_obj("m6_crystal", "Collect Crystal 6", "Retrieve the final Crystal at Quantum Reactor.", "crystal", "crystal_6", 1, Vector3(200.0, 0.08, 6.0), "6 / 6 Crystals")
			_add_obj("m6_portal", "Activate Cosmic Portal", "Trigger the Six-Crystal Convergence Terminal.", "terminal", "m6_portal_term", 1, Vector3(200.0, 0.08, 12.0), "Portal Charged")
			_add_obj("m6_vanguard", "Defeat Final Vanguard", "Destroy the final 3 hostile defenders.", "", "final_wave", 3, Vector3(200.0, 0.08, 16.0), "Cosmic Portal Sealed")
			_spawn_crystal_pickup(6, Vector3(200.0, 0.14, 6.0))
			_spawn_terminal("m6_portal_term", Vector3(200.0, 0.08, 12.0), "SIX-CRYSTAL PORTAL CONSOLE")
			if _spawn_manager:
				_spawn_manager.spawn_mission_enemy("combat_drone", "final_wave", Vector3(193.0, 2.0, 14.0), "m6_d1")
				_spawn_manager.spawn_mission_enemy("combat_drone", "final_wave", Vector3(207.0, 2.0, 14.0), "m6_d2")
				_spawn_manager.spawn_mission_enemy("elite_guardian", "final_wave", Vector3(200.0, 0.14, 17.0), "m6_e1")


func _add_obj(id: String, title: String, desc: String, enemy_id: String, zone_tag: String, count: int, loc: Vector3, reward: String) -> void:
	var obj := MissionObjective.new()
	obj.objective_id = id
	obj.title = title
	obj.description = desc
	obj.target_enemy_id = enemy_id
	obj.target_zone_tag = zone_tag
	obj.target_count = count
	obj.target_location = loc
	obj.reward_text = reward
	obj.status = MissionObjective.Status.ACTIVE
	objectives.append(obj)


func _spawn_terminal(term_id: String, pos: Vector3, prompt: String) -> void:
	if not _world_root:
		return
	var term := ObjectiveTerminal.new()
	term.name = "Terminal_" + term_id
	term.terminal_id = term_id
	term.prompt_text = prompt
	term.position = pos
	term.activated.connect(_on_terminal_activated)
	_world_root.add_child(term)
	_mission_nodes.append(term)


func _spawn_crystal_pickup(crystal_idx: int, pos: Vector3) -> void:
	if not _world_root or _crystal_spawned:
		return
	_crystal_spawned = true
	var c := CRYSTAL_SCENE.instantiate() as EnergyCrystal
	if not c:
		return
	c.name = "EnergyCrystal_%d" % crystal_idx
	c.crystal_index = crystal_idx
	c.crystal_color = CRYSTAL_COLORS[(crystal_idx - 1) % CRYSTAL_COLORS.size()]
	c.position = pos
	c.collected.connect(_on_crystal_collected)
	_world_root.add_child(c)
	_mission_nodes.append(c)


func _on_terminal_activated(term_id: String) -> void:
	if not is_campaign_mode:
		return
	var changed := false
	for obj in objectives:
		if obj.is_completed() or obj.target_enemy_id != "terminal":
			continue
		if term_id.begins_with(obj.target_zone_tag):
			var done := obj.register_progress(1)
			changed = true
			if done:
				_remove_beacon(obj.objective_id)
				_play_complete_sfx()
				objective_completed.emit(obj)
	if changed:
		objectives_updated.emit(objectives)
		_check_crystal_unlock()
		_check_campaign_mission_finished()


func _on_crystal_collected(crystal_idx: int) -> void:
	crystals_count = maxi(crystals_count, crystal_idx)
	crystal_collected.emit(crystal_idx, crystals_count)
	_play_complete_sfx()
	var pm: Variant = ProgressionCatalog.pm()
	if pm:
		pm.record_crystal_collected(crystal_idx)

	for obj in objectives:
		if obj.is_completed() or obj.target_enemy_id != "crystal":
			continue
		if obj.register_progress(1):
			_remove_beacon(obj.objective_id)
			objective_completed.emit(obj)
	objectives_updated.emit(objectives)
	_check_campaign_mission_finished()


func _on_enemy_defeated(enemy_id: String, zone_tag: String, _world_pos: Vector3) -> void:
	var changed := false
	for obj in objectives:
		if obj.is_completed():
			continue
		if obj.target_enemy_id in ["terminal", "crystal", "boss"]:
			continue
		var id_match := obj.target_enemy_id.is_empty() or obj.target_enemy_id == enemy_id
		var zone_match := obj.target_zone_tag.is_empty() or obj.target_zone_tag == zone_tag
		if id_match and zone_match:
			var completed_now := obj.register_progress(1)
			changed = true
			if completed_now:
				_remove_beacon(obj.objective_id)
				_play_complete_sfx()
				var pm_fr: Variant = ProgressionCatalog.pm()
				if not is_campaign_mode and pm_fr:
					pm_fr.record_free_roam_objective(obj.objective_id)
				objective_completed.emit(obj)
	if changed:
		objectives_updated.emit(objectives)
		if is_campaign_mode:
			_check_crystal_unlock()
			_check_campaign_mission_finished()
		elif are_all_completed():
			all_objectives_completed.emit()


func _check_crystal_unlock() -> void:
	if not is_campaign_mode or _crystal_spawned or current_mission_idx >= 5:
		return
	# Spawn Crystal once all non-crystal objectives for this mission are done
	for obj in objectives:
		if obj.target_enemy_id != "crystal" and not obj.is_completed():
			return
	var mcfg: Dictionary = CAMPAIGN_DATA[current_mission_idx]
	_spawn_crystal_pickup(current_mission_idx + 1, mcfg["crystal_pos"])


func _check_campaign_mission_finished() -> void:
	if not is_campaign_mode or _mission_finished:
		return
	if are_all_completed():
		_mission_finished = true
		CampaignSave.record_mission_complete(current_mission_idx)
		var mcfg: Dictionary = CAMPAIGN_DATA[current_mission_idx]
		var pm: Variant = ProgressionCatalog.pm()
		if pm:
			pm.record_story_mission_complete(current_mission_idx, String(mcfg["id"]))
		var is_final := (current_mission_idx == CAMPAIGN_DATA.size() - 1)
		all_objectives_completed.emit()
		campaign_mission_completed.emit(current_mission_idx, String(mcfg["title"]), String(mcfg["summary"]), is_final)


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


func _clear_mission_props() -> void:
	for k in _beacons.keys():
		var b := _beacons[k] as Node
		if b and is_instance_valid(b):
			b.queue_free()
	_beacons.clear()
	for n in _mission_nodes:
		if n and is_instance_valid(n):
			n.queue_free()
	_mission_nodes.clear()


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
	if _sfx_player:
		return
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -5.0
	if ResourceLoader.exists(COMPLETE_SFX_PATH):
		_sfx_player.stream = load(COMPLETE_SFX_PATH) as AudioStream
	add_child(_sfx_player)


func _play_complete_sfx() -> void:
	if DisplayServer.get_name() != "headless" and _sfx_player and _sfx_player.stream:
		_sfx_player.play()
