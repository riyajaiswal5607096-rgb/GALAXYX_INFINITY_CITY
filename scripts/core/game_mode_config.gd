class_name GameModeConfig
extends RefCounted
## Lightweight persisted session router passing active game mode and 2P hero
## choices cleanly across scene transitions.

const SESSION_PATH := "user://game_session.cfg"

enum Mode {
	STORY_CAMPAIGN,
	FREE_ROAM,
	SURVIVAL,
	GUARDIAN_SHOWDOWN,
}


static func set_active_mode(mode: int, mission_idx: int = 0) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SESSION_PATH)
	cfg.set_value("session", "mode", mode)
	cfg.set_value("session", "mission_idx", mission_idx)
	cfg.save(SESSION_PATH)


static func get_active_mode() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SESSION_PATH) == OK:
		return int(cfg.get_value("session", "mode", Mode.FREE_ROAM))
	return Mode.FREE_ROAM


static func get_mission_idx() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SESSION_PATH) == OK:
		return clampi(int(cfg.get_value("session", "mission_idx", 0)), 0, 5)
	return 0


static func set_showdown_heroes(p1_id: String, p2_id: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SESSION_PATH)
	cfg.set_value("showdown", "p1_hero", p1_id)
	cfg.set_value("showdown", "p2_hero", p2_id)
	cfg.save(SESSION_PATH)


static func get_showdown_heroes() -> Dictionary:
	var cfg := ConfigFile.new()
	var res := {"p1_hero": "hero_nova", "p2_hero": "volt_striker"}
	if cfg.load(SESSION_PATH) == OK:
		res["p1_hero"] = String(cfg.get_value("showdown", "p1_hero", "hero_nova"))
		res["p2_hero"] = String(cfg.get_value("showdown", "p2_hero", "volt_striker"))
	return res


static var _return_scene: String = "res://scenes/ui/main_menu.tscn"


static func set_return_scene(path: String) -> void:
	_return_scene = path


static func get_return_scene(fallback: String = "res://scenes/ui/main_menu.tscn") -> String:
	if _return_scene != "" and ResourceLoader.exists(_return_scene):
		return _return_scene
	return fallback
