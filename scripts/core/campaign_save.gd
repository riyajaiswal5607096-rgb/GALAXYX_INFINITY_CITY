class_name CampaignSave
extends RefCounted
## Reliable local JSON campaign save manager with schema validation and
## corrupted-file recovery for the Six-Crystal Story Campaign.

const SAVE_PATH := "user://campaign_save.json"
const SAVE_VERSION := 1
const TOTAL_CRYSTALS := 6

const MISSION_IDS := [
	"mission_1_first_signal",
	"mission_2_neon_assault",
	"mission_3_lost_reactor",
	"mission_4_shadow_protocol",
	"mission_5_void_awakens",
	"mission_6_final_convergence",
]


static func get_default_data() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"current_mission_idx": 0,
		"crystals_collected": 0,
		"completed_missions": [],
		"unlocked_missions": [MISSION_IDS[0]],
		"selected_hero_id": "hero_nova",
		"variant_idx": 0,
		"preset_idx": 0,
		"campaign_completed": false,
	}


static func has_valid_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return false
	var raw := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return false
	var d := parsed as Dictionary
	return d.has("current_mission_idx") and d.has("crystals_collected") and d.has("unlocked_missions")


static func load_campaign() -> Dictionary:
	var defaults := get_default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		return defaults
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return defaults
	var raw := f.get_as_text()
	f.close()

	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_warning("CampaignSave detected corrupted save file; using safe defaults.")
		return defaults

	var d := parsed as Dictionary
	var validated := defaults.duplicate(true)
	validated["current_mission_idx"] = clampi(int(d.get("current_mission_idx", 0)), 0, MISSION_IDS.size() - 1)
	validated["crystals_collected"] = clampi(int(d.get("crystals_collected", 0)), 0, TOTAL_CRYSTALS)
	validated["selected_hero_id"] = String(d.get("selected_hero_id", "hero_nova"))
	validated["variant_idx"] = maxi(0, int(d.get("variant_idx", 0)))
	validated["preset_idx"] = maxi(0, int(d.get("preset_idx", 0)))
	validated["campaign_completed"] = bool(d.get("campaign_completed", false))

	var comp: Array = []
	if d.get("completed_missions") is Array:
		for m in d["completed_missions"]:
			if String(m) in MISSION_IDS and not (String(m) in comp):
				comp.append(String(m))
	validated["completed_missions"] = comp

	var unl: Array = [MISSION_IDS[0]]
	if d.get("unlocked_missions") is Array:
		for m in d["unlocked_missions"]:
			if String(m) in MISSION_IDS and not (String(m) in unl):
				unl.append(String(m))
	validated["unlocked_missions"] = unl
	return validated


static func save_campaign(data: Dictionary) -> bool:
	var safe := data.duplicate(true)
	safe["save_version"] = SAVE_VERSION
	safe["current_mission_idx"] = clampi(int(safe.get("current_mission_idx", 0)), 0, MISSION_IDS.size() - 1)
	safe["crystals_collected"] = clampi(int(safe.get("crystals_collected", 0)), 0, TOTAL_CRYSTALS)

	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(safe, "\t"))
	f.close()
	return true


static func start_new_game(hero_id: String = "hero_nova", variant_idx: int = 0, preset_idx: int = 0) -> Dictionary:
	var fresh := get_default_data()
	fresh["selected_hero_id"] = hero_id
	fresh["variant_idx"] = variant_idx
	fresh["preset_idx"] = preset_idx
	save_campaign(fresh)
	HeroDatabase.save_loadout(hero_id, variant_idx, preset_idx)
	return fresh


static func record_mission_complete(mission_idx: int) -> Dictionary:
	var data := load_campaign()
	var idx: int = clampi(mission_idx, 0, MISSION_IDS.size() - 1)
	var mid: String = String(MISSION_IDS[idx])

	var comp: Array = data["completed_missions"]
	if not (mid in comp):
		comp.append(mid)
	data["completed_missions"] = comp
	data["crystals_collected"] = clampi(maxi(int(data["crystals_collected"]), idx + 1), 0, TOTAL_CRYSTALS)

	var unl: Array = data["unlocked_missions"]
	if idx + 1 < MISSION_IDS.size():
		var next_id: String = String(MISSION_IDS[idx + 1])
		if not (next_id in unl):
			unl.append(next_id)
		data["current_mission_idx"] = maxi(int(data["current_mission_idx"]), idx + 1)
	else:
		data["campaign_completed"] = true
	data["unlocked_missions"] = unl

	var loadout := HeroDatabase.load_loadout()
	data["selected_hero_id"] = String(loadout.get("hero_id", "hero_nova"))
	data["variant_idx"] = int(loadout.get("variant_idx", 0))
	data["preset_idx"] = int(loadout.get("preset_idx", 0))
	save_campaign(data)
	return data
