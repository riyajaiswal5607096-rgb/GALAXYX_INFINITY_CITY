class_name SettingsManager
extends RefCounted
## Persists and applies graphics, display, audio, and mouse sensitivity settings
## optimized for Intel(R) UHD Graphics 620 on Windows Desktop.

const SETTINGS_PATH := "user://settings.cfg"

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
]

const QUALITY_NAMES := ["Low", "Medium", "High"]


static func get_defaults() -> Dictionary:
	return {
		"graphics_quality": 1,  # 0=Low, 1=Medium, 2=High
		"resolution_index": 0,  # 1280x720
		"fullscreen": false,
		"vsync": true,
		"shadows_enabled": true,
		"glow_enabled": true,
		"ambient_effects_enabled": true,
		"master_volume": 0.9,
		"music_volume": 0.75,
		"sfx_volume": 0.85,
		"mouse_sensitivity": 1.0,
	}


static func load_settings() -> Dictionary:
	var data := get_defaults()
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return data

	data["graphics_quality"] = clampi(int(cfg.get_value("graphics", "quality", 1)), 0, 2)
	data["resolution_index"] = clampi(int(cfg.get_value("display", "resolution_index", 0)), 0, RESOLUTIONS.size() - 1)
	data["fullscreen"] = bool(cfg.get_value("display", "fullscreen", false))
	data["vsync"] = bool(cfg.get_value("display", "vsync", true))
	data["shadows_enabled"] = bool(cfg.get_value("graphics", "shadows_enabled", true))
	data["glow_enabled"] = bool(cfg.get_value("graphics", "glow_enabled", true))
	data["ambient_effects_enabled"] = bool(cfg.get_value("graphics", "ambient_effects_enabled", true))
	data["master_volume"] = clampf(float(cfg.get_value("audio", "master_volume", 0.9)), 0.0, 1.0)
	data["music_volume"] = clampf(float(cfg.get_value("audio", "music_volume", 0.75)), 0.0, 1.0)
	data["sfx_volume"] = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
	data["mouse_sensitivity"] = clampf(float(cfg.get_value("controls", "mouse_sensitivity", 1.0)), 0.3, 2.5)
	return data


static func save_settings(data: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "quality", clampi(int(data.get("graphics_quality", 1)), 0, 2))
	cfg.set_value("display", "resolution_index", clampi(int(data.get("resolution_index", 0)), 0, RESOLUTIONS.size() - 1))
	cfg.set_value("display", "fullscreen", bool(data.get("fullscreen", false)))
	cfg.set_value("display", "vsync", bool(data.get("vsync", true)))
	cfg.set_value("graphics", "shadows_enabled", bool(data.get("shadows_enabled", true)))
	cfg.set_value("graphics", "glow_enabled", bool(data.get("glow_enabled", true)))
	cfg.set_value("graphics", "ambient_effects_enabled", bool(data.get("ambient_effects_enabled", true)))
	cfg.set_value("audio", "master_volume", clampf(float(data.get("master_volume", 0.9)), 0.0, 1.0))
	cfg.set_value("audio", "music_volume", clampf(float(data.get("music_volume", 0.75)), 0.0, 1.0))
	cfg.set_value("audio", "sfx_volume", clampf(float(data.get("sfx_volume", 0.85)), 0.0, 1.0))
	cfg.set_value("controls", "mouse_sensitivity", clampf(float(data.get("mouse_sensitivity", 1.0)), 0.3, 2.5))
	cfg.save(SETTINGS_PATH)


static func apply_preset(data: Dictionary, quality: int) -> Dictionary:
	var q := clampi(quality, 0, 2)
	data["graphics_quality"] = q
	match q:
		0:  # Low (Maximum FPS for Intel UHD 620)
			data["shadows_enabled"] = false
			data["glow_enabled"] = false
			data["ambient_effects_enabled"] = false
		1:  # Medium (Balanced default)
			data["shadows_enabled"] = true
			data["glow_enabled"] = true
			data["ambient_effects_enabled"] = true
		2:  # High
			data["shadows_enabled"] = true
			data["glow_enabled"] = true
			data["ambient_effects_enabled"] = true
	return data


static func apply_to_engine(tree: SceneTree, data: Dictionary = {}) -> void:
	var s := load_settings() if data.is_empty() else data
	var q := clampi(int(s.get("graphics_quality", 1)), 0, 2)
	var res_idx := clampi(int(s.get("resolution_index", 0)), 0, RESOLUTIONS.size() - 1)
	var target_size := RESOLUTIONS[res_idx]

	# AudioServer master volume
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var mv := clampf(float(s.get("master_volume", 0.9)), 0.0, 1.0)
		AudioServer.set_bus_mute(master_idx, mv <= 0.01)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(mv, 0.001)))

	# Window & Rendering settings (skip destructive window resizes in headless)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if bool(s.get("vsync", true)) else DisplayServer.VSYNC_DISABLED
		)
		var is_full := bool(s.get("fullscreen", false))
		var cur_mode := DisplayServer.window_get_mode()
		if is_full and cur_mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif not is_full:
			if cur_mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(target_size)

	if tree and tree.root:
		var msaa_modes := [
			Viewport.MSAA_DISABLED,
			Viewport.MSAA_2X,
			Viewport.MSAA_4X,
		]
		var render_scales := [0.85, 1.0, 1.0]
		tree.root.msaa_3d = msaa_modes[q]
		tree.root.scaling_3d_scale = render_scales[q]
		_apply_to_active_world(tree, s)


static func _apply_to_active_world(tree: SceneTree, s: Dictionary) -> void:
	var root_scene := tree.current_scene
	if not root_scene:
		return
	var q := clampi(int(s.get("graphics_quality", 1)), 0, 2)
	var shadows := bool(s.get("shadows_enabled", true)) and q > 0
	var glow := bool(s.get("glow_enabled", true))
	var ambient := bool(s.get("ambient_effects_enabled", true))

	var dir_light := root_scene.find_child("KeyTwilightSun", true, false) as DirectionalLight3D
	if dir_light:
		dir_light.shadow_enabled = shadows
		dir_light.directional_shadow_mode = (
			DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
		)
		dir_light.directional_shadow_max_distance = 86.0 if q == 2 else (45.0 if q == 0 else 62.0)

	var we := root_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we and we.environment:
		we.environment.glow_enabled = glow
		we.environment.fog_enabled = ambient

	var amb_player := root_scene.find_child("CityAmbiencePlayer", true, false) as AudioStreamPlayer
	if amb_player:
		var mus_vol := clampf(float(s.get("music_volume", 0.75)), 0.0, 1.0)
		amb_player.volume_db = -80.0 if (not ambient or mus_vol <= 0.01) else linear_to_db(mus_vol) - 9.0

	if root_scene.has_method("_apply_quality_budgets"):
		root_scene.call("_apply_quality_budgets")
