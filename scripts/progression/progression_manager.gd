extends Node
## Global Autoload singleton (ProgressionManager) coordinating all Phase 5 systems:
## Player XP & levels, versioned progression save + migration + corruption recovery,
## 20 hero suits, 12 weapon skins, 8 balanced PvE ability upgrades, 6 Energy Crystals,
## 10 achievements, landmark exploration, Top-10 local leaderboards, and global unlock toasts.

signal xp_changed(total_xp: int, level: int, xp_in_level: int, xp_needed: int)
signal leveled_up(new_level: int)
signal achievement_unlocked(ach_id: String, title: String, xp_reward: int)
signal reward_unlocked(category: String, item_id: String, title: String)
signal stats_updated()
signal powerup_changed(active_map: Dictionary)

const SAVE_PATH := "user://player_progression.json"
const BACKUP_PATH := "user://player_progression.bak"
const LEADERBOARD_PATH := "user://leaderboards.json"
const SAVE_VERSION := 1

const NOTIFICATION_SFX := "res://assets/audio/combat/mission_complete.tres"

var data: Dictionary = {}
var leaderboards: Dictionary = {}

var _toast_layer: CanvasLayer = null
var _toast_panel: PanelContainer = null
var _toast_tag: Label = null
var _toast_title: Label = null
var _toast_sub: Label = null
var _toast_queue: Array[Dictionary] = []
var _toast_timer: float = 0.0
var _sfx_player: AudioStreamPlayer = null
var _playtime_accum: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_all()
	_setup_notifications()


func _process(delta: float) -> void:
	_playtime_accum += delta
	if _playtime_accum >= 15.0:
		data["playtime_sec"] = float(data.get("playtime_sec", 0.0)) + _playtime_accum
		_playtime_accum = 0.0
		save_progression()

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_show_next_toast()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		flush_playtime_and_save()
		if what == NOTIFICATION_EXIT_TREE:
			UISfx.cleanup()
			if _sfx_player and is_instance_valid(_sfx_player):
				_sfx_player.stop()
				_sfx_player.stream = null


func flush_playtime_and_save() -> void:
	if data.is_empty():
		return
	data["playtime_sec"] = float(data.get("playtime_sec", 0.0)) + _playtime_accum
	_playtime_accum = 0.0
	save_progression()


# ------------------------------------------------------------------------------
# SAVE / LOAD / VALIDATION / MIGRATION
# ------------------------------------------------------------------------------

static func get_default_data() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"player_name": "Guardian",
		"total_xp": 0,
		"level": 1,
		"xp_in_level": 0,
		"playtime_sec": 0.0,
		"enemies_eliminated": 0,
		"elites_eliminated": 0,
		"precision_eliminations": 0,
		"boss_victories": 0,
		"missions_completed": 0,
		"completed_mission_ids": [],
		"survival_high_wave": 0,
		"survival_high_score": 0,
		"showdown_wins": 0,
		"showdown_p2_wins": 0,
		"showdown_matches": [],
		"crystals_collected_list": [],
		"crystals_collected": 0,
		"discovered_landmarks": [],
		"landmarks_count": 0,
		"unlocked_achievements": [],
		"unlocked_suits": ["nova_obsidian", "volt_storm", "frost_cryo", "shadow_night"],
		"equipped_suits": {
			"hero_nova": "nova_obsidian",
			"volt_striker": "volt_storm",
			"frost_guardian": "frost_cryo",
			"shadow_x": "shadow_night",
		},
		"unlocked_weapon_skins": ["pulse_standard", "plasma_standard", "smg_standard", "rail_standard"],
		"equipped_weapon_skins": {
			"pulse_rifle": "pulse_standard",
			"plasma_blaster": "plasma_standard",
			"rapid_smg": "smg_standard",
			"precision_railgun": "rail_standard",
		},
		"unlocked_upgrades": [],
		"equipped_upgrades": {
			"hero_nova": [],
			"volt_striker": [],
			"frost_guardian": [],
			"shadow_x": [],
		},
		"awarded_events": {},
		"campaign_migrated": false,
	}


static func get_default_leaderboards() -> Dictionary:
	return {
		"level": [],
		"survival_score": [],
		"eliminations": [],
		"showdown_wins": [],
	}


func load_all() -> void:
	data = _load_validated_progression()
	leaderboards = _load_validated_leaderboards()
	_migrate_from_phase4_if_needed()
	_recheck_all_unlocks(false)
	save_progression()


func _load_validated_progression() -> Dictionary:
	for path in [SAVE_PATH, BACKUP_PATH]:
		if not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		if not f:
			continue
		var raw := f.get_as_text()
		f.close()
		if raw.strip_edges().is_empty():
			continue
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary and _validate_progression_dict(parsed as Dictionary):
			return _normalize_progression_dict(parsed as Dictionary)
	return get_default_data()


func _validate_progression_dict(d: Dictionary) -> bool:
	if not d.has("save_version") or not d.has("level") or not d.has("total_xp"):
		return false
	if int(d.get("level", 0)) < 1 or int(d.get("total_xp", -1)) < 0:
		return false
	return true


func _normalize_progression_dict(loaded: Dictionary) -> Dictionary:
	var base := get_default_data()
	for k in base.keys():
		if loaded.has(k):
			var def_val: Variant = base[k]
			var in_val: Variant = loaded[k]
			if typeof(def_val) == typeof(in_val):
				base[k] = in_val
			elif (def_val is int or def_val is float) and (in_val is int or in_val is float):
				base[k] = int(in_val) if def_val is int else float(in_val)
	# Ensure starter suits & skins are always unlocked
	for starter_s in ["nova_obsidian", "volt_storm", "frost_cryo", "shadow_night"]:
		_append_unique(base["unlocked_suits"], starter_s)
	for starter_w in ["pulse_standard", "plasma_standard", "smg_standard", "rail_standard"]:
		_append_unique(base["unlocked_weapon_skins"], starter_w)
	base["save_version"] = SAVE_VERSION
	base["level"] = maxi(1, int(base["level"]))
	base["total_xp"] = maxi(0, int(base["total_xp"]))
	base["xp_in_level"] = maxi(0, int(base["xp_in_level"]))
	var clean_crystals: Array = []
	for cv in (base["crystals_collected_list"] as Array):
		var ci := clampi(int(cv), 1, 6)
		_append_unique(clean_crystals, ci)
	base["crystals_collected_list"] = clean_crystals
	base["crystals_collected"] = clean_crystals.size()
	base["landmarks_count"] = (base["discovered_landmarks"] as Array).size()
	return base


func _migrate_from_phase4_if_needed() -> void:
	if bool(data.get("campaign_migrated", false)):
		return
	data["campaign_migrated"] = true
	if not CampaignSave.has_valid_save():
		return
	var cdata := CampaignSave.load_campaign()
	var comp: Array = cdata.get("completed_missions", [])
	for mid in comp:
		var m_str := String(mid)
		_append_unique(data["completed_mission_ids"], m_str)
		(data["awarded_events"] as Dictionary)["story_mission_" + m_str] = true
	data["missions_completed"] = (data["completed_mission_ids"] as Array).size()
	var c_count := clampi(int(cdata.get("crystals_collected", 0)), 0, 6)
	for ci in range(1, c_count + 1):
		_append_unique(data["crystals_collected_list"], ci)
		(data["awarded_events"] as Dictionary)["crystal_%d" % ci] = true
	data["crystals_collected"] = (data["crystals_collected_list"] as Array).size()


func save_progression() -> void:
	if data.is_empty():
		return
	var json_str := JSON.stringify(data, "\t")
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(json_str)
		f.close()
	var fb := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
	if fb:
		fb.store_string(json_str)
		fb.close()


func reset_all_for_test(wipe_disk: bool = true) -> void:
	data = get_default_data()
	leaderboards = get_default_leaderboards()
	_playtime_accum = 0.0
	if wipe_disk:
		if FileAccess.file_exists(SAVE_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
		if FileAccess.file_exists(BACKUP_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(BACKUP_PATH))
		if FileAccess.file_exists(LEADERBOARD_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(LEADERBOARD_PATH))
	save_progression()
	save_leaderboards()


func _load_validated_leaderboards() -> Dictionary:
	var base := get_default_leaderboards()
	if not FileAccess.file_exists(LEADERBOARD_PATH):
		return base
	var f := FileAccess.open(LEADERBOARD_PATH, FileAccess.READ)
	if not f:
		return base
	var raw := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return base
	var pd := parsed as Dictionary
	for cat in base.keys():
		if pd.has(cat) and pd[cat] is Array:
			var clean_arr: Array = []
			for item in (pd[cat] as Array):
				if item is Dictionary and item.has("name") and item.has("score"):
					clean_arr.append({
						"name": String(item["name"]),
						"score": int(item["score"]),
						"detail": String(item.get("detail", "")),
					})
			clean_arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return int(a["score"]) > int(b["score"])
			)
			if clean_arr.size() > 10:
				clean_arr.resize(10)
			base[cat] = clean_arr
	return base


func save_leaderboards() -> void:
	var f := FileAccess.open(LEADERBOARD_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(leaderboards, "\t"))
		f.close()


# ------------------------------------------------------------------------------
# PLAYER NAME & LEADERBOARD
# ------------------------------------------------------------------------------

func get_player_name() -> String:
	var n := String(data.get("player_name", "Guardian")).strip_edges()
	return "Guardian" if n.is_empty() else n


func set_player_name(new_name: String) -> void:
	var clean := new_name.strip_edges().substr(0, 18)
	if clean.is_empty():
		clean = "Guardian"
	data["player_name"] = clean
	_upsert_cumulative_boards()
	save_progression()
	save_leaderboards()
	stats_updated.emit()


func submit_leaderboard_score(category: String, player_name_val: String, score_val: int, detail: String, upsert_by_name: bool = false) -> void:
	if not leaderboards.has(category):
		return
	var clean_name := player_name_val.strip_edges().substr(0, 18)
	if clean_name.is_empty():
		clean_name = "Guardian"
	var entries: Array = leaderboards[category]
	if upsert_by_name:
		var updated := false
		for i in range(entries.size()):
			var e: Dictionary = entries[i]
			if String(e.get("name", "")) == clean_name:
				if score_val >= int(e.get("score", 0)):
					entries[i] = {"name": clean_name, "score": score_val, "detail": detail}
				updated = true
				break
		if not updated:
			entries.append({"name": clean_name, "score": score_val, "detail": detail})
	else:
		entries.append({"name": clean_name, "score": score_val, "detail": detail})

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["score"]) > int(b["score"])
	)
	if entries.size() > 10:
		entries.resize(10)
	leaderboards[category] = entries
	save_leaderboards()


func get_leaderboard(category: String) -> Array:
	return (leaderboards.get(category, []) as Array).duplicate(true)


func _upsert_cumulative_boards() -> void:
	var pname := get_player_name()
	submit_leaderboard_score("level", pname, int(data.get("level", 1)), "%d XP" % int(data.get("total_xp", 0)), true)
	submit_leaderboard_score("eliminations", pname, int(data.get("enemies_eliminated", 0)), "%d Elites" % int(data.get("elites_eliminated", 0)), true)
	var swins := int(data.get("showdown_wins", 0))
	if swins > 0:
		submit_leaderboard_score("showdown_wins", pname, swins, "Guardian Showdown", true)


# ------------------------------------------------------------------------------
# XP & LEVEL PROGRESSION
# ------------------------------------------------------------------------------

func get_level() -> int:
	return int(data.get("level", 1))


func get_total_xp() -> int:
	return int(data.get("total_xp", 0))


func get_xp_in_level() -> int:
	return int(data.get("xp_in_level", 0))


func get_xp_needed_for_next() -> int:
	return ProgressionCatalog.get_xp_for_next_level(get_level())


func award_xp(amount: int, reason: String = "", event_id: String = "") -> bool:
	if amount <= 0:
		return false
	if not event_id.is_empty():
		var awarded: Dictionary = data.get("awarded_events", {})
		if awarded.has(event_id):
			return false
		awarded[event_id] = true
		data["awarded_events"] = awarded

	data["total_xp"] = int(data.get("total_xp", 0)) + amount
	var cur_xp: int = int(data.get("xp_in_level", 0)) + amount
	var lv: int = int(data.get("level", 1))
	var leveled := false

	while cur_xp >= ProgressionCatalog.get_xp_for_next_level(lv):
		cur_xp -= ProgressionCatalog.get_xp_for_next_level(lv)
		lv += 1
		leveled = true
		leveled_up.emit(lv)
		queue_notification("LEVEL UP!", "PLAYER LEVEL %d" % lv, "New rewards & gear check unlocked!", Color(0.18, 0.96, 1.0))

	data["xp_in_level"] = cur_xp
	data["level"] = lv

	if leveled:
		_recheck_achievements(true)
	_recheck_all_unlocks(true)
	_upsert_cumulative_boards()
	save_progression()
	xp_changed.emit(int(data["total_xp"]), lv, cur_xp, ProgressionCatalog.get_xp_for_next_level(lv))
	stats_updated.emit()
	return true


# ------------------------------------------------------------------------------
# GAMEPLAY EVENT RECORDING & ACHIEVEMENTS
# ------------------------------------------------------------------------------

func record_enemy_kill(enemy_id: String, is_precision: bool = false) -> void:
	data["enemies_eliminated"] = int(data.get("enemies_eliminated", 0)) + 1
	var xp_amt := 25
	if enemy_id == "assault_robot":
		xp_amt = 40
	elif enemy_id == "elite_guardian":
		xp_amt = 70
		data["elites_eliminated"] = int(data.get("elites_eliminated", 0)) + 1

	if is_precision:
		xp_amt += 15
		data["precision_eliminations"] = int(data.get("precision_eliminations", 0)) + 1

	_recheck_achievements(true)
	award_xp(xp_amt, "Enemy Eliminated")


func record_boss_victory() -> void:
	data["boss_victories"] = int(data.get("boss_victories", 0)) + 1
	_recheck_achievements(true)
	award_xp(220, "Void Colossus Defeated")


func record_story_mission_complete(mission_idx: int, mission_id: String) -> void:
	var comp: Array = data.get("completed_mission_ids", [])
	_append_unique(comp, mission_id)
	data["completed_mission_ids"] = comp
	data["missions_completed"] = comp.size()
	_recheck_achievements(true)
	_recheck_all_unlocks(true)
	award_xp(160 + mission_idx * 25, "Story Mission Complete", "story_mission_" + mission_id)


func record_crystal_collected(crystal_idx: int) -> void:
	var idx := clampi(crystal_idx, 1, 6)
	var clist: Array = data.get("crystals_collected_list", [])
	_append_unique(clist, idx)
	data["crystals_collected_list"] = clist
	data["crystals_collected"] = clist.size()
	var c_info: Dictionary = ProgressionCatalog.CRYSTAL_CATALOG[idx - 1]
	_recheck_achievements(true)
	_recheck_all_unlocks(true)
	award_xp(int(c_info["xp"]), String(c_info["name"]), "crystal_%d" % idx)


func record_survival_wave_cleared(wave_num: int, score_val: int) -> void:
	if wave_num > int(data.get("survival_high_wave", 0)):
		data["survival_high_wave"] = wave_num
	if score_val > int(data.get("survival_high_score", 0)):
		data["survival_high_score"] = score_val
	submit_leaderboard_score("survival_score", get_player_name(), score_val, "Wave %d" % wave_num, false)
	_recheck_achievements(true)
	award_xp(45 + wave_num * 15, "Wave %d Cleared" % wave_num)


func record_survival_run_end(wave_reached: int, final_score: int) -> void:
	if wave_reached > int(data.get("survival_high_wave", 0)):
		data["survival_high_wave"] = wave_reached
	if final_score > int(data.get("survival_high_score", 0)):
		data["survival_high_score"] = final_score
	if final_score > 0:
		submit_leaderboard_score("survival_score", get_player_name(), final_score, "Wave %d" % wave_reached, false)
	_recheck_achievements(true)
	save_progression()
	stats_updated.emit()


func record_showdown_match(winner_player: int, p1_score: int, p2_score: int, p1_hero: String, p2_hero: String) -> void:
	var matches: Array = data.get("showdown_matches", [])
	matches.push_front({
		"winner": winner_player,
		"p1_score": p1_score,
		"p2_score": p2_score,
		"p1_hero": p1_hero,
		"p2_hero": p2_hero,
	})
	if matches.size() > 20:
		matches.resize(20)
	data["showdown_matches"] = matches

	if winner_player == 1:
		data["showdown_wins"] = int(data.get("showdown_wins", 0)) + 1
		submit_leaderboard_score("showdown_wins", get_player_name(), int(data["showdown_wins"]), "2P Showdown", true)
		_recheck_achievements(true)
		award_xp(120, "Guardian Showdown Victory")
	elif winner_player == 2:
		data["showdown_p2_wins"] = int(data.get("showdown_p2_wins", 0)) + 1
		submit_leaderboard_score("showdown_wins", "Player 2 (Local)", int(data["showdown_p2_wins"]), "2P Showdown", true)
		_recheck_achievements(true)
		award_xp(40, "Guardian Showdown Match")
	else:
		save_progression()
		stats_updated.emit()


func discover_landmark(landmark_id: String, landmark_name: String) -> bool:
	var llist: Array = data.get("discovered_landmarks", [])
	if landmark_id in llist:
		return false
	llist.append(landmark_id)
	data["discovered_landmarks"] = llist
	data["landmarks_count"] = llist.size()
	queue_notification("LANDMARK DISCOVERED", landmark_name.to_upper(), "%d / %d Landmarks Found (+35 XP)" % [llist.size(), ProgressionCatalog.EXPLORER_LANDMARKS.size()], Color(0.28, 0.94, 1.0))
	_recheck_achievements(true)
	award_xp(35, "Landmark: " + landmark_name, "landmark_" + landmark_id)
	return true


func record_free_roam_objective(obj_id: String) -> void:
	award_xp(65, "District Objective", "freeroam_obj_" + obj_id)


func _recheck_achievements(notify: bool) -> void:
	var unlocked: Array = data.get("unlocked_achievements", [])
	var pending_xp := 0
	for ach in ProgressionCatalog.get_achievements():
		var aid := String(ach["id"])
		if aid in unlocked:
			continue
		var stat_key := String(ach["stat"])
		var target := int(ach["target"])
		var cur_val := int(data.get(stat_key, 0))
		if cur_val >= target:
			unlocked.append(aid)
			data["unlocked_achievements"] = unlocked
			var rew_xp := int(ach["xp"])
			pending_xp += rew_xp
			achievement_unlocked.emit(aid, String(ach["title"]), rew_xp)
			if notify:
				queue_notification("ACHIEVEMENT UNLOCKED!", String(ach["title"]).to_upper(), "+%d XP • %s" % [rew_xp, String(ach["desc"])], ach["color"] as Color)
	if pending_xp > 0:
		# Award achievement XP safely without infinite recursion
		data["total_xp"] = int(data.get("total_xp", 0)) + pending_xp
		var cur_xp: int = int(data.get("xp_in_level", 0)) + pending_xp
		var lv: int = int(data.get("level", 1))
		while cur_xp >= ProgressionCatalog.get_xp_for_next_level(lv):
			cur_xp -= ProgressionCatalog.get_xp_for_next_level(lv)
			lv += 1
			leveled_up.emit(lv)
			if notify:
				queue_notification("LEVEL UP!", "PLAYER LEVEL %d" % lv, "Achievement XP boost!", Color(0.18, 0.96, 1.0))
		data["xp_in_level"] = cur_xp
		data["level"] = lv
		# Re-check Legendary Hero if achievement XP pushed player to Level 5
		_recheck_achievements(notify)


func _meets_unlock_rule(item: Dictionary) -> bool:
	var utype := String(item.get("unlock_type", "free"))
	var uval: Variant = item.get("unlock_value", 0)
	match utype:
		"free":
			return true
		"level":
			return get_level() >= int(uval)
		"crystals":
			return int(data.get("crystals_collected", 0)) >= int(uval)
		"missions":
			return int(data.get("missions_completed", 0)) >= int(uval)
		"achievement":
			return String(uval) in (data.get("unlocked_achievements", []) as Array)
	return false


func _recheck_all_unlocks(notify: bool) -> void:
	var u_suits: Array = data.get("unlocked_suits", [])
	for s in ProgressionCatalog.get_suits():
		var sid := String(s["id"])
		if not (sid in u_suits) and _meets_unlock_rule(s):
			u_suits.append(sid)
			reward_unlocked.emit("suit", sid, String(s["name"]))
			if notify:
				queue_notification("SUIT UNLOCKED!", String(s["name"]).to_upper(), "%s %s Suit" % [String(s["rarity"]), String(s["hero_id"]).to_upper()], ProgressionCatalog.RARITY_COLORS.get(String(s["rarity"]), Color.CYAN))
	data["unlocked_suits"] = u_suits

	var u_skins: Array = data.get("unlocked_weapon_skins", [])
	for w in ProgressionCatalog.get_weapon_skins():
		var wid := String(w["id"])
		if not (wid in u_skins) and _meets_unlock_rule(w):
			u_skins.append(wid)
			reward_unlocked.emit("weapon_skin", wid, String(w["name"]))
			if notify:
				queue_notification("WEAPON SKIN UNLOCKED!", String(w["name"]).to_upper(), String(w["rarity"]) + " Skin", ProgressionCatalog.RARITY_COLORS.get(String(w["rarity"]), Color.CYAN))
	data["unlocked_weapon_skins"] = u_skins

	var u_upgs: Array = data.get("unlocked_upgrades", [])
	for u in ProgressionCatalog.get_ability_upgrades():
		var uid := String(u["id"])
		if not (uid in u_upgs) and _meets_unlock_rule(u):
			u_upgs.append(uid)
			reward_unlocked.emit("ability_upgrade", uid, String(u["name"]))
			if notify:
				queue_notification("ABILITY UPGRADE UNLOCKED!", String(u["name"]).to_upper(), String(u["desc"]), Color(0.28, 1.0, 0.72))
	data["unlocked_upgrades"] = u_upgs


# ------------------------------------------------------------------------------
# SUITS / WEAPON SKINS / ABILITY UPGRADES EQUIP API
# ------------------------------------------------------------------------------

func get_suit_by_id(suit_id: String) -> Dictionary:
	for s in ProgressionCatalog.get_suits():
		if String(s["id"]) == suit_id:
			return s
	return ProgressionCatalog.get_suits()[0]


func is_suit_unlocked(suit_id: String) -> bool:
	return suit_id in (data.get("unlocked_suits", []) as Array)


func get_equipped_suit_id(hero_id: String) -> String:
	var eq: Dictionary = data.get("equipped_suits", {})
	if eq.has(hero_id) and is_suit_unlocked(String(eq[hero_id])):
		return String(eq[hero_id])
	for s in ProgressionCatalog.get_suits():
		if String(s["hero_id"]) == hero_id:
			return String(s["id"])
	return "nova_obsidian"


func get_equipped_suit(hero_id: String) -> Dictionary:
	return get_suit_by_id(get_equipped_suit_id(hero_id))


func equip_suit(hero_id: String, suit_id: String) -> bool:
	if not is_suit_unlocked(suit_id):
		return false
	var suit := get_suit_by_id(suit_id)
	if String(suit.get("hero_id", "")) != hero_id:
		return false
	var eq: Dictionary = data.get("equipped_suits", {})
	eq[hero_id] = suit_id
	data["equipped_suits"] = eq
	# Keep HeroDatabase variant synced cleanly when hero matches
	var loadout := HeroDatabase.load_loadout()
	if String(loadout.get("hero_id", "")) == hero_id:
		HeroDatabase.save_loadout(hero_id, int(suit.get("variant_idx", 0)), int(suit.get("preset_idx", 0)))
	save_progression()
	stats_updated.emit()
	return true


func unequip_suit(hero_id: String) -> void:
	for s in ProgressionCatalog.get_suits():
		if String(s["hero_id"]) == hero_id and String(s["unlock_type"]) == "free":
			equip_suit(hero_id, String(s["id"]))
			return


func get_weapon_skin_by_id(skin_id: String) -> Dictionary:
	for w in ProgressionCatalog.get_weapon_skins():
		if String(w["id"]) == skin_id:
			return w
	return {}


func is_weapon_skin_unlocked(skin_id: String) -> bool:
	return skin_id in (data.get("unlocked_weapon_skins", []) as Array)


func get_equipped_weapon_skin_id(weapon_id: String) -> String:
	var eq: Dictionary = data.get("equipped_weapon_skins", {})
	if eq.has(weapon_id) and is_weapon_skin_unlocked(String(eq[weapon_id])):
		return String(eq[weapon_id])
	for w in ProgressionCatalog.get_weapon_skins():
		if String(w["weapon_id"]) == weapon_id:
			return String(w["id"])
	return ""


func get_equipped_weapon_skin(weapon_id: String) -> Dictionary:
	return get_weapon_skin_by_id(get_equipped_weapon_skin_id(weapon_id))


func equip_weapon_skin(weapon_id: String, skin_id: String) -> bool:
	if not is_weapon_skin_unlocked(skin_id):
		return false
	var sk := get_weapon_skin_by_id(skin_id)
	if String(sk.get("weapon_id", "")) != weapon_id:
		return false
	var eq: Dictionary = data.get("equipped_weapon_skins", {})
	eq[weapon_id] = skin_id
	data["equipped_weapon_skins"] = eq
	save_progression()
	stats_updated.emit()
	return true


func unequip_weapon_skin(weapon_id: String) -> void:
	for w in ProgressionCatalog.get_weapon_skins():
		if String(w["weapon_id"]) == weapon_id and String(w["unlock_type"]) == "free":
			equip_weapon_skin(weapon_id, String(w["id"]))
			return


func is_upgrade_unlocked(upgrade_id: String) -> bool:
	return upgrade_id in (data.get("unlocked_upgrades", []) as Array)


func is_upgrade_equipped(hero_id: String, upgrade_id: String) -> bool:
	var eq: Dictionary = data.get("equipped_upgrades", {})
	var arr: Array = eq.get(hero_id, [])
	return upgrade_id in arr and is_upgrade_unlocked(upgrade_id)


func toggle_upgrade(hero_id: String, upgrade_id: String, enable: bool) -> bool:
	if enable and not is_upgrade_unlocked(upgrade_id):
		return false
	var eq: Dictionary = data.get("equipped_upgrades", {})
	var arr: Array = (eq.get(hero_id, []) as Array).duplicate()
	if enable:
		_append_unique(arr, upgrade_id)
	else:
		arr.erase(upgrade_id)
	eq[hero_id] = arr
	data["equipped_upgrades"] = eq
	save_progression()
	stats_updated.emit()
	return true


func get_hero_ability_modifiers(hero_id: String, is_pvp: bool = false) -> Dictionary:
	var mods := {"cooldown_mult": 1.0, "damage_mult": 1.0, "radius_bonus": 0.0, "duration_bonus": 0.0}
	if is_pvp:
		return mods  # Strict competitive parity in 2P Guardian Showdown!
	for u in ProgressionCatalog.get_ability_upgrades():
		if String(u["hero_id"]) == hero_id and is_upgrade_equipped(hero_id, String(u["id"])):
			mods["cooldown_mult"] = clampf(float(mods["cooldown_mult"]) * float(u["cooldown_mult"]), 0.75, 1.0)
			mods["damage_mult"] = clampf(float(mods["damage_mult"]) * float(u["damage_mult"]), 1.0, 1.25)
			mods["radius_bonus"] = minf(2.0, float(mods["radius_bonus"]) + float(u["radius_bonus"]))
			mods["duration_bonus"] = minf(1.5, float(mods["duration_bonus"]) + float(u["duration_bonus"]))
	return mods


func has_crystal(crystal_idx: int) -> bool:
	for v in (data.get("crystals_collected_list", []) as Array):
		if int(v) == crystal_idx:
			return true
	return false


func has_achievement(ach_id: String) -> bool:
	return ach_id in (data.get("unlocked_achievements", []) as Array)


# ------------------------------------------------------------------------------
# GLOBAL NOTIFICATION OVERLAY
# ------------------------------------------------------------------------------

func queue_notification(tag: String, title: String, subtitle: String, border_col: Color = Color(0.0, 0.9, 1.0)) -> void:
	_toast_queue.append({
		"tag": tag,
		"title": title,
		"sub": subtitle,
		"color": border_col,
	})
	if _toast_timer <= 0.0:
		_show_next_toast()


func _show_next_toast() -> void:
	if _toast_queue.is_empty():
		if _toast_panel:
			_toast_panel.visible = false
		return
	var item: Dictionary = _toast_queue.pop_front()
	if _toast_panel:
		var sb := _toast_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if sb:
			sb.border_color = item["color"] as Color
		_toast_tag.text = String(item["tag"])
		_toast_tag.add_theme_color_override("font_color", item["color"] as Color)
		_toast_title.text = String(item["title"])
		_toast_sub.text = String(item["sub"])
		_toast_panel.visible = true
		_toast_panel.modulate.a = 1.0
	if _sfx_player and _sfx_player.stream and DisplayServer.get_name() != "headless":
		_sfx_player.play()
	_toast_timer = 3.2


func _setup_notifications() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -7.0
	if ResourceLoader.exists(NOTIFICATION_SFX):
		_sfx_player.stream = load(NOTIFICATION_SFX) as AudioStream
	add_child(_sfx_player)

	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 95
	add_child(_toast_layer)

	var anchor := MarginContainer.new()
	anchor.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	anchor.offset_left = -210
	anchor.offset_top = -110
	anchor.offset_right = 210
	anchor.offset_bottom = -14
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(anchor)

	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.065, 0.14, 0.94)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.0, 0.9, 1.0, 0.95)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_right = 8
	sb.corner_radius_bottom_left = 8
	_toast_panel.add_theme_stylebox_override("panel", sb)
	anchor.add_child(_toast_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_bottom", 10)
	_toast_panel.add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	m.add_child(vb)

	_toast_tag = Label.new()
	_toast_tag.add_theme_font_size_override("font_size", 11)
	vb.add_child(_toast_tag)

	_toast_title = Label.new()
	_toast_title.add_theme_font_size_override("font_size", 16)
	_toast_title.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	vb.add_child(_toast_title)

	_toast_sub = Label.new()
	_toast_sub.add_theme_font_size_override("font_size", 12)
	_toast_sub.add_theme_color_override("font_color", Color(0.8, 0.88, 0.98))
	_toast_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_toast_sub)


func _append_unique(arr: Array, val: Variant) -> void:
	if not (val in arr):
		arr.append(val)
