class_name WorldManager
extends Node3D
## Master coordinator for Infinity City:
## Builds the modular road network and distant horizon skyline, initializes
## CityStreamingManager cells around HeroSpawnPoint, spawns the selected hero
## loadout, and wires Phase 1 combat/ability HUD + Phase 2 CityNavigation HUD.

const CHARACTER_SELECT_PATH := "res://scenes/ui/character_select.tscn"

const ROAD_STRAIGHT_SCENE := preload("res://scenes/world/infinity_city/roads/road_straight.tscn")
const ROAD_INTERSECTION_SCENE := preload("res://scenes/world/infinity_city/roads/road_intersection.tscn")
const ROAD_CURVE_SCENE := preload("res://scenes/world/infinity_city/roads/road_curve.tscn")
const PROP_BARRIER_SCENE := preload("res://scenes/world/infinity_city/props/prop_city_barrier.tscn")

const BLOCK_SCENES := {
	Vector2i(0, 0): {"scene": "res://scenes/world/infinity_city/districts/block_central_plaza.tscn", "zone": "Central Plaza", "keep": true, "proxy_h": 14.0},
	Vector2i(0, -1): {"scene": "res://scenes/world/infinity_city/districts/block_nexus_landmark.tscn", "zone": "Nexus Spire Plaza", "keep": true, "proxy_h": 76.0},
	Vector2i(-1, 0): {"scene": "res://scenes/world/infinity_city/districts/block_cyber_park.tscn", "zone": "Verdant Cyber Park", "keep": true, "proxy_h": 8.0},
	Vector2i(1, 0): {"scene": "res://scenes/world/infinity_city/districts/block_shopping_street.tscn", "zone": "Neon Shopping Street", "keep": true, "proxy_h": 24.0},
	Vector2i(0, 1): {"scene": "res://scenes/world/infinity_city/districts/block_south_gateway.tscn", "zone": "Hero Command Gateway", "keep": true, "proxy_h": 24.0},
	Vector2i(-1, -1): {"scene": "res://scenes/world/infinity_city/districts/block_corporate_heights.tscn", "zone": "Northwest Corporate Heights", "keep": true, "proxy_h": 54.0},
	Vector2i(1, -1): {"scene": "res://scenes/world/infinity_city/districts/block_corporate_heights.tscn", "zone": "Northeast Tech Quarter", "keep": true, "proxy_h": 54.0},
	Vector2i(-1, 1): {"scene": "res://scenes/world/infinity_city/districts/block_midtown_civic.tscn", "zone": "Southwest Civic Sector", "keep": true, "proxy_h": 26.0},
	Vector2i(1, 1): {"scene": "res://scenes/world/infinity_city/districts/block_midtown_civic.tscn", "zone": "Southeast Midtown Arcade", "keep": true, "proxy_h": 26.0},
}

@onready var road_network: Node3D = $RoadNetwork
@onready var distant_skyline: Node3D = $DistantSkyline
@onready var streaming_manager: CityStreamingManager = $CityStreaming
@onready var hero_spawn_point: Marker3D = $HeroSpawnPoint

@onready var subtitle_label: Label = %SubtitleLabel
@onready var hud_hero_name: Label = %HudHeroName
@onready var hud_health_label: Label = %HudHealthLabel
@onready var hud_health_bar: ProgressBar = %HudHealthBar
@onready var hud_ability_name: Label = %HudAbilityName
@onready var hud_cooldown_label: Label = %HudCooldownLabel
@onready var hud_cooldown_bar: ProgressBar = %HudCooldownBar
@onready var hud_status_badge: Label = %HudStatusBadge

@onready var city_navigation: CityNavigation = %MinimapWidget
@onready var nav_district_label: Label = %DistrictNameLabel
@onready var nav_zone_label: Label = %ZoneNameLabel
@onready var nav_coords_label: Label = %CoordsLabel
@onready var nav_nearest_label: Label = %NearestLabel

var hero: HeroCharacter = null
var _spawned_once: bool = false


func _ready() -> void:
	_build_road_network()
	_build_distant_skyline()
	_setup_world_cells()

	var spawn_pos := hero_spawn_point.global_position if hero_spawn_point else Vector3(0.0, 0.14, 12.5)
	streaming_manager.warmup_around(spawn_pos)
	streaming_manager.active_zone_changed.connect(_on_active_zone_changed)

	_spawn_selected_hero(spawn_pos)
	if hero:
		streaming_manager.set_target(hero)
		if city_navigation:
			city_navigation.bind_hud(hero, nav_district_label, nav_zone_label, nav_coords_label, nav_nearest_label)
			city_navigation.set_zone_text("Infinity Central District", "Central Plaza")
		print("GALAXYX: INFINITY CITY READY! Hero=", hero.hero_profile.display_name if hero.hero_profile else "Hero", " Pos=", hero.global_position)


func _build_road_network() -> void:
	if not road_network:
		return
	var inner_roads := [-75.0, -25.0, 25.0, 75.0]
	var outer_ring := [-125.0, 125.0]
	var all_roads := [-125.0, -75.0, -25.0, 25.0, 75.0, 125.0]

	# Grid intersections at inner 4x4 crossings plus ring T-junctions
	for rx in all_roads:
		for rz in all_roads:
			if absf(rx) > 100.0 and absf(rz) > 100.0:
				continue
			var junc := ROAD_INTERSECTION_SCENE.instantiate()
			junc.position = Vector3(rx, 0.0, rz)
			road_network.add_child(junc)

	# Straight segments along inner streets (spanning -100, -50, 0, +50, +100)
	var block_coords := [-100.0, -50.0, 0.0, 50.0, 100.0]
	for rx in inner_roads:
		for bz in block_coords:
			var seg_ns := ROAD_STRAIGHT_SCENE.instantiate()
			seg_ns.position = Vector3(rx, 0.0, bz)
			road_network.add_child(seg_ns)

	for rz in inner_roads:
		for bx in block_coords:
			var seg_ew := ROAD_STRAIGHT_SCENE.instantiate()
			seg_ew.position = Vector3(bx, 0.0, rz)
			seg_ew.rotation.y = PI * 0.5
			road_network.add_child(seg_ew)

	# Outer boulevard ring straights along X=±125 and Z=±125 (spanning -50, 0, +50 + connectors [81..107])
	for rx in outer_ring:
		for bz in [-50.0, 0.0, 50.0]:
			var ring_ns := ROAD_STRAIGHT_SCENE.instantiate()
			ring_ns.position = Vector3(rx, 0.0, bz)
			road_network.add_child(ring_ns)
		for sign_z in [-1.0, 1.0]:
			var conn_ns := ROAD_STRAIGHT_SCENE.instantiate()
			conn_ns.position = Vector3(rx, 0.0, sign_z * 94.0)
			conn_ns.scale = Vector3(1.0, 1.0, 26.0 / 38.0)
			road_network.add_child(conn_ns)

	for rz in outer_ring:
		for bx in [-50.0, 0.0, 50.0]:
			var ring_ew := ROAD_STRAIGHT_SCENE.instantiate()
			ring_ew.position = Vector3(bx, 0.0, rz)
			ring_ew.rotation.y = PI * 0.5
			road_network.add_child(ring_ew)
		for sign_x in [-1.0, 1.0]:
			var conn_ew := ROAD_STRAIGHT_SCENE.instantiate()
			conn_ew.position = Vector3(sign_x * 94.0, 0.0, rz)
			conn_ew.rotation.y = PI * 0.5
			conn_ew.scale = Vector3(1.0, 1.0, 26.0 / 38.0)
			road_network.add_child(conn_ew)

	# Four seamless 90-degree curved boulevard corners connecting ±125 outer loop
	var curve_defs := [
		{"pos": Vector3(107.0, 0.0, 107.0), "rot": 0.0},
		{"pos": Vector3(-107.0, 0.0, 107.0), "rot": -PI * 0.5},
		{"pos": Vector3(-107.0, 0.0, -107.0), "rot": PI},
		{"pos": Vector3(107.0, 0.0, -107.0), "rot": PI * 0.5},
	]
	for cd in curve_defs:
		var rc := ROAD_CURVE_SCENE.instantiate() as RoadCurveBuilder
		rc.inner_radius = 12.0
		rc.road_width = 12.0
		rc.position = cd["pos"]
		rc.rotation.y = cd["rot"]
		road_network.add_child(rc)

	# Outer district perimeter energy barriers along ±131.5m avenues
	for offset in [-50.0, 0.0, 50.0]:
		for side in [-1.0, 1.0]:
			var bar_ns := PROP_BARRIER_SCENE.instantiate()
			bar_ns.position = Vector3(offset, 0.0, side * 131.6)
			road_network.add_child(bar_ns)
			var bar_ew := PROP_BARRIER_SCENE.instantiate()
			bar_ew.position = Vector3(side * 131.6, 0.0, offset)
			bar_ew.rotation.y = PI * 0.5
			road_network.add_child(bar_ew)


func _build_distant_skyline() -> void:
	if not distant_skyline:
		return
	var clad_mat := load("res://assets/materials/city/mat_building_cladding.tres") as Material
	var win_mat := load("res://assets/materials/city/mat_building_windows.tres") as Material
	var cyan_mat := load("res://assets/materials/city/mat_neon_cyan.tres") as Material

	var count := 20
	for i in range(count):
		var ang := float(i) * TAU / float(count)
		var rad := 185.0 + float((i * 29) % 45)
		var h := 48.0 + float((i * 37) % 68)
		var w := 18.0 + float((i * 11) % 12)
		var tower := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(w, h, w)
		bmesh.material = win_mat if (i % 2 == 0) else clad_mat
		tower.mesh = bmesh
		tower.position = Vector3(cos(ang) * rad, h * 0.5 - 1.0, sin(ang) * rad)
		tower.rotation.y = ang
		tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tower.visibility_range_begin = 60.0
		distant_skyline.add_child(tower)

		if i % 3 == 0 and cyan_mat:
			var crown := MeshInstance3D.new()
			var cmesh := BoxMesh.new()
			cmesh.size = Vector3(w * 1.02, 0.6, w * 1.02)
			cmesh.material = cyan_mat
			crown.mesh = cmesh
			crown.position = Vector3(tower.position.x, h - 2.0, tower.position.z)
			crown.rotation.y = ang
			crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			distant_skyline.add_child(crown)


func _setup_world_cells() -> void:
	if not streaming_manager:
		return
	for cx in range(-2, 3):
		for cz in range(-2, 3):
			# Skip 4 far corners where perimeter curves sit
			if abs(cx) == 2 and abs(cz) == 2:
				continue
			var coords := Vector2i(cx, cz)
			var cell := CityCell.new()
			cell.name = "CityCell_%d_%d" % [cx, cz]
			cell.grid_coords = coords
			cell.position = Vector3(float(cx) * 50.0, 0.0, float(cz) * 50.0)
			cell.district_name = "Infinity Central District"

			if BLOCK_SCENES.has(coords):
				var cfg: Dictionary = BLOCK_SCENES[coords]
				cell.detail_scene_path = String(cfg["scene"])
				cell.zone_label = String(cfg["zone"])
				cell.keep_always_loaded = bool(cfg["keep"])
				cell.proxy_height = float(cfg["proxy_h"])
			else:
				var use_a := ((cx + cz) & 1) == 0
				cell.detail_scene_path = (
					"res://scenes/world/infinity_city/districts/block_outer_skyline_a.tscn"
					if use_a
					else "res://scenes/world/infinity_city/districts/block_outer_skyline_b.tscn"
				)
				cell.zone_label = "Outer City Ring"
				cell.keep_always_loaded = false
				cell.proxy_height = 52.0 if use_a else 26.0

			streaming_manager.add_child(cell)
	streaming_manager.register_cells()


func _spawn_selected_hero(spawn_pos: Vector3) -> void:
	if _spawned_once and hero and is_instance_valid(hero):
		return
	for existing in get_tree().get_nodes_in_group("active_player_hero"):
		existing.queue_free()

	var loadout := HeroDatabase.load_loadout()
	var profile := HeroDatabase.get_hero(String(loadout.get("hero_id", "hero_nova")))
	if not profile:
		return
	var packed := load(profile.scene_path) as PackedScene
	if not packed:
		return
	var spawned := packed.instantiate() as HeroCharacter
	if not spawned:
		return

	_spawned_once = true
	spawned.name = "ActiveHero"
	spawned.add_to_group("active_player_hero")
	spawned.position = spawn_pos
	add_child(spawned)
	spawned.apply_customization(int(loadout.get("variant_idx", 0)), int(loadout.get("preset_idx", 0)))
	hero = spawned

	hero.mouse_capture_changed.connect(_on_mouse_capture_changed)
	hero.health_changed.connect(_on_hero_health_changed)
	hero.ability_cooldown_updated.connect(_on_ability_cooldown_updated)
	var ab := hero.get_node_or_null("HeroAbility") as HeroAbility
	if ab:
		ab.state_badge_changed.connect(_on_ability_state_badge_changed)
	_refresh_hud_initial()
	_on_mouse_capture_changed(Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED)


func get_active_hero_count() -> int:
	return get_tree().get_nodes_in_group("active_player_hero").size()


func _on_active_zone_changed(district_name: String, zone_label: String) -> void:
	if city_navigation:
		city_navigation.set_zone_text(district_name, zone_label)


func _refresh_hud_initial() -> void:
	if not hero or not hero.hero_profile:
		return
	var prof := hero.hero_profile
	if hud_hero_name:
		hud_hero_name.text = prof.display_name
		hud_hero_name.add_theme_color_override("font_color", prof.accent_color)
	if hud_ability_name:
		hud_ability_name.text = "[Q] " + prof.ability_name
	_on_hero_health_changed(hero.current_health, hero.max_health)
	_on_ability_cooldown_updated(0.0, prof.ability_cooldown, prof.ability_name)


func _on_hero_health_changed(cur: int, max_hp: int) -> void:
	if hud_health_label:
		hud_health_label.text = "%d / %d HP" % [cur, max_hp]
	if hud_health_bar:
		hud_health_bar.max_value = max_hp
		hud_health_bar.value = cur


func _on_ability_cooldown_updated(remaining: float, total: float, _ability_name: String) -> void:
	if hud_cooldown_bar:
		hud_cooldown_bar.max_value = maxf(total, 0.01)
		hud_cooldown_bar.value = maxf(0.0, total - remaining)
	if hud_cooldown_label:
		if remaining <= 0.01:
			hud_cooldown_label.text = "READY"
			hud_cooldown_label.add_theme_color_override("font_color", Color(0.2, 0.96, 1.0, 1.0))
		else:
			hud_cooldown_label.text = "%.1fs" % remaining
			hud_cooldown_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.68, 1.0))


func _on_ability_state_badge_changed(text: String, active: bool) -> void:
	if not hud_status_badge:
		return
	hud_status_badge.text = text
	hud_status_badge.visible = active and not text.is_empty()


func _on_mouse_capture_changed(captured: bool) -> void:
	if not subtitle_label:
		return
	if captured:
		subtitle_label.text = "WASD: Move | Shift: Sprint | Space: Jump | Q: Power | Tab: Hero Select | Esc: Free Mouse"
	else:
		subtitle_label.text = "Mouse Free - Click to lock camera | Tab: Hero Select | Esc again: Quit"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and hero:
			hero.set_mouse_captured(false)
		else:
			get_tree().quit()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_tree().change_scene_to_file(CHARACTER_SELECT_PATH)
