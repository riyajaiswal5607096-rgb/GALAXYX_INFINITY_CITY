class_name HeroDatabase
extends RefCounted
## Central registry and local persistence helper for the playable hero roster
## and the player's selected customization loadout.

const LOADOUT_PATH := "user://hero_loadout.cfg"

const PROFILE_PATHS: Array[String] = [
	"res://resources/heroes/hero_nova.tres",
	"res://resources/heroes/volt_striker.tres",
	"res://resources/heroes/frost_guardian.tres",
	"res://resources/heroes/shadow_x.tres",
]


static func get_all_heroes() -> Array[HeroProfile]:
	var list: Array[HeroProfile] = []
	for path in PROFILE_PATHS:
		if ResourceLoader.exists(path):
			var profile := load(path) as HeroProfile
			if profile:
				list.append(profile)
	return list


static func get_hero(hero_id: String) -> HeroProfile:
	for profile in get_all_heroes():
		if profile.hero_id == hero_id:
			return profile
	var all_heroes := get_all_heroes()
	return all_heroes[0] if not all_heroes.is_empty() else null


static func save_loadout(hero_id: String, variant_idx: int, preset_idx: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("loadout", "hero_id", hero_id)
	cfg.set_value("loadout", "variant_idx", variant_idx)
	cfg.set_value("loadout", "preset_idx", preset_idx)
	cfg.save(LOADOUT_PATH)


static func load_loadout() -> Dictionary:
	var result := {
		"hero_id": "hero_nova",
		"variant_idx": 0,
		"preset_idx": 0,
	}
	var cfg := ConfigFile.new()
	if cfg.load(LOADOUT_PATH) == OK:
		result["hero_id"] = String(cfg.get_value("loadout", "hero_id", "hero_nova"))
		result["variant_idx"] = int(cfg.get_value("loadout", "variant_idx", 0))
		result["preset_idx"] = int(cfg.get_value("loadout", "preset_idx", 0))
	return result
