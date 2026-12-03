class_name MainMenuScreen
extends Control
## Cinematic 3D Main Menu & Lobby Hub (Phase 6 Final Polish):
## Displays a live 3D futuristic Infinity City skyline + full-body animated
## superhero showcase with smooth camera orbit, neon particles, procedural
## sci-fi synth background music, Continue / New Campaign confirmation,
## hover animations, click SFX, and quick links to all modes & progression.

const MODE_SELECT_SCENE := "res://scenes/ui/mode_select.tscn"
const CITY_SCENE := "res://scenes/world/infinity_city/infinity_city.tscn"
const CHAR_SELECT_SCENE := "res://scenes/ui/character_select.tscn"
const PROFILE_SCENE := "res://scenes/ui/profile_screen.tscn"
const SUITS_SCENE := "res://scenes/ui/suit_collection.tscn"
const ARSENAL_SCENE := "res://scenes/ui/arsenal_screen.tscn"
const CRYSTALS_SCENE := "res://scenes/ui/crystal_collection.tscn"
const ACHIEVEMENTS_SCENE := "res://scenes/ui/achievements_screen.tscn"
const LEADERBOARD_SCENE := "res://scenes/ui/leaderboard_screen.tscn"
const SETTINGS_SCENE := "res://scenes/ui/settings_menu.tscn"
const CREDITS_SCENE := "res://scenes/ui/credits_screen.tscn"

@onready var vp_3d: SubViewport = %Menu3DViewport
@onready var stage_3d: Node3D = %Menu3DStage
@onready var anim_bg: Control = %AnimatedBackdrop
@onready var status_label: Label = %LobbyStatusLabel
@onready var xp_bar: ProgressBar = %LobbyXpBar
@onready var hero_showcase_lbl: Label = get_node_or_null("%HeroShowcaseName")
@onready var campaign_hint: Label = %CampaignHintLabel
@onready var cycle_hero_btn: Button = get_node_or_null("%CycleHeroBtn")

@onready var play_btn: Button = %PlayGameBtn
@onready var continue_btn: Button = %ContinueBtn
@onready var new_camp_btn: Button = %NewCampaignBtn
@onready var char_btn: Button = %CharSelectBtn
@onready var modes_btn: Button = %GameModesBtn
@onready var profile_btn: Button = %ProfileBtn
@onready var suits_btn: Button = %SuitsBtn
@onready var arsenal_btn: Button = %ArsenalBtn
@onready var crystals_btn: Button = %CrystalsBtn
@onready var ach_btn: Button = %AchievementsBtn
@onready var lb_btn: Button = %LeaderboardsBtn
@onready var settings_btn: Button = %SettingsBtn
@onready var credits_btn: Button = %CreditsBtn
@onready var exit_btn: Button = %ExitBtn

@onready var confirm_modal: ColorRect = %ConfirmNewModal
@onready var confirm_yes_btn: Button = %ConfirmNewYesBtn
@onready var confirm_no_btn: Button = %ConfirmNewNoBtn

var _anim_t: float = 0.0
var _menu_cam: Camera3D = null
var _hero_anchor: Node3D = null
var _hero_node: HeroCharacter = null
var _podium_ring: MeshInstance3D = null
var _heroes: Array[HeroProfile] = []
var _showcase_idx: int = 0
var _bgm_player: AudioStreamPlayer = null


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	SettingsManager.apply_to_engine(get_tree())
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.28)

	_heroes = HeroDatabase.get_all_heroes()
	var loadout := HeroDatabase.load_loadout()
	var saved_id: String = String(loadout.get("hero_id", "hero_nova"))
	for i in range(_heroes.size()):
		if _heroes[i].hero_id == saved_id:
			_showcase_idx = i
			break

	_build_3d_city_showcase()
	_spawn_showcase_hero(_showcase_idx, true)
	_start_menu_music()

	if anim_bg:
		anim_bg.draw.connect(_draw_subtle_hud_accents)

	_refresh_lobby_state()
	_connect_buttons()
	_wire_hover_feedback(self)
	UISfx.wire_tree(self, get_tree())
	if play_btn:
		play_btn.grab_focus()


func _exit_tree() -> void:
	if _bgm_player and is_instance_valid(_bgm_player):
		_bgm_player.stop()
		_bgm_player.stream = null


func _process(delta: float) -> void:
	_anim_t += delta
	if _menu_cam:
		var cx: float = -0.35 + sin(_anim_t * 0.34) * 0.26
		var cy: float = 1.24 + sin(_anim_t * 0.52) * 0.05
		var cz: float = 3.55 + cos(_anim_t * 0.28) * 0.14
		_menu_cam.position = Vector3(cx, cy, cz)
		_menu_cam.look_at(Vector3(-0.36, 1.02, 0.0), Vector3.UP)
	if _podium_ring:
		_podium_ring.rotate_y(delta * 0.45)
	if _hero_node and is_instance_valid(_hero_node):
		_hero_node.rotation.y = PI + 0.26 + sin(_anim_t * 0.45) * 0.14
	if anim_bg:
		anim_bg.queue_redraw()


func _build_3d_city_showcase() -> void:
	if not stage_3d or not vp_3d:
		return
	var s := SettingsManager.load_settings()
	var q: int = clampi(int(s.get("graphics_quality", 1)), 0, 2)
	var msaa_modes := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
	vp_3d.msaa_3d = msaa_modes[q]
	vp_3d.scaling_3d_scale = 0.85 if q == 0 else 1.0

	# Sky & Environment matching Infinity City twilight aesthetic
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.025, 0.048, 0.125)
	sky_mat.sky_horizon_color = Color(0.085, 0.22, 0.38)
	sky_mat.ground_bottom_color = Color(0.015, 0.028, 0.068)
	sky_mat.ground_horizon_color = Color(0.05, 0.12, 0.24)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.glow_enabled = bool(s.get("glow_enabled", true))
	env.glow_intensity = 0.48
	env.glow_bloom = 0.12
	env.fog_enabled = bool(s.get("ambient_effects_enabled", true))
	env.fog_light_color = Color(0.06, 0.14, 0.28)
	env.fog_density = 0.011
	we.environment = env
	stage_3d.add_child(we)

	# Cinematic Key & Rim Lighting
	var key := DirectionalLight3D.new()
	key.light_color = Color(0.84, 0.92, 1.0)
	key.light_energy = 1.45
	key.shadow_enabled = false
	key.rotation_degrees = Vector3(-32.0, -32.0, 0.0)
	stage_3d.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.34, 0.74)
	rim.light_energy = 0.75
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-18.0, 145.0, 0.0)
	stage_3d.add_child(rim)

	var hero_fill := OmniLight3D.new()
	hero_fill.light_color = Color(0.25, 0.92, 1.0)
	hero_fill.light_energy = 1.35
	hero_fill.omni_range = 6.5
	hero_fill.position = Vector3(-0.6, 1.85, 2.0)
	stage_3d.add_child(hero_fill)

	# Futuristic Rooftop / Plaza Deck + Glowing Hero Podium
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(26.0, 0.4, 24.0)
	dm.material = load("res://assets/materials/city/mat_plaza_floor.tres") as Material
	deck.mesh = dm
	deck.position = Vector3(0.0, -0.2, -3.0)
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage_3d.add_child(deck)

	_hero_anchor = Node3D.new()
	_hero_anchor.position = Vector3(-1.05, 0.0, 0.0)
	stage_3d.add_child(_hero_anchor)

	var pod_base := MeshInstance3D.new()
	var pbm := CylinderMesh.new()
	pbm.top_radius = 1.05
	pbm.bottom_radius = 1.25
	pbm.height = 0.14
	pbm.radial_segments = 24
	pbm.material = load("res://assets/materials/city/mat_building_cladding.tres") as Material
	pod_base.mesh = pbm
	pod_base.position = Vector3(0.0, 0.06, 0.0)
	pod_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hero_anchor.add_child(pod_base)

	_podium_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.96
	tm.outer_radius = 1.06
	tm.rings = 24
	tm.ring_segments = 6
	tm.material = load("res://assets/materials/city/mat_neon_cyan.tres") as Material
	_podium_ring.mesh = tm
	_podium_ring.position = Vector3(0.0, 0.13, 0.0)
	_podium_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hero_anchor.add_child(_podium_ring)

	# Background Illuminated Infinity City Skyline (lightweight low-poly silhouettes)
	var win_mat := load("res://assets/materials/city/mat_building_windows.tres") as Material
	var clad_mat := load("res://assets/materials/city/mat_building_cladding.tres") as Material
	var cyan_mat := load("res://assets/materials/city/mat_neon_cyan.tres") as Material
	var mag_mat := load("res://assets/materials/city/mat_neon_magenta.tres") as Material
	var towers := [
		Vector4(-12.0, -14.0, 4.5, 22.0),
		Vector4(-7.2, -16.5, 5.2, 30.0),
		Vector4(-2.2, -20.0, 5.8, 36.0),
		Vector4(3.2, -17.5, 4.8, 28.0),
		Vector4(8.5, -14.5, 5.4, 24.0),
		Vector4(13.0, -18.0, 6.0, 32.0),
		Vector4(-16.0, -21.0, 6.0, 27.0),
		Vector4(0.4, -26.0, 7.2, 44.0),
	]
	for idx in range(towers.size()):
		var td: Vector4 = towers[idx]
		var t_mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(td.z, td.w, td.z)
		bm.material = win_mat if (idx % 2 == 0) else clad_mat
		t_mi.mesh = bm
		t_mi.position = Vector3(td.x, td.w * 0.5 - 3.5, td.y)
		t_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage_3d.add_child(t_mi)

		var trim := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(td.z + 0.15, 0.35, td.z + 0.15)
		cm.material = cyan_mat if (idx % 2 == 0) else mag_mat
		trim.mesh = cm
		trim.position = Vector3(td.x, td.w - 3.4, td.y)
		trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage_3d.add_child(trim)

	# Subtle Energy Particles floating behind pedestal
	if bool(s.get("ambient_effects_enabled", true)):
		var pts := CPUParticles3D.new()
		pts.amount = 28
		pts.lifetime = 3.2
		pts.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		pts.emission_box_extents = Vector3(4.2, 1.5, 2.5)
		pts.direction = Vector3(0.0, 1.0, 0.0)
		pts.spread = 20.0
		pts.initial_velocity_min = 0.35
		pts.initial_velocity_max = 0.9
		pts.gravity = Vector3.ZERO
		var pm_mesh := SphereMesh.new()
		pm_mesh.radius = 0.032
		pm_mesh.height = 0.064
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = Color(0.25, 0.95, 1.0, 0.85)
		pm_mesh.material = pmat
		pts.mesh = pm_mesh
		pts.position = Vector3(-0.8, 0.6, -1.2)
		stage_3d.add_child(pts)

	_menu_cam = Camera3D.new()
	_menu_cam.fov = 46.0
	_menu_cam.position = Vector3(-0.35, 1.24, 3.55)
	stage_3d.add_child(_menu_cam)
	_menu_cam.make_current()


func _spawn_showcase_hero(idx: int, use_equipped_suit: bool) -> void:
	if not _hero_anchor or _heroes.is_empty():
		return
	var prof := _heroes[posmod(idx, _heroes.size())]
	if _hero_node and is_instance_valid(_hero_node):
		_hero_node.queue_free()
		_hero_node = null

	var packed := load(prof.scene_path) as PackedScene
	if not packed:
		return
	var inst := packed.instantiate() as HeroCharacter
	if not inst:
		return
	inst.preview_mode = true
	inst.position = Vector3(0.0, 0.13, 0.0)
	inst.rotation.y = PI + 0.26
	_hero_anchor.add_child(inst)
	_hero_node = inst

	var loadout := HeroDatabase.load_loadout()
	var pm: Variant = ProgressionCatalog.pm()
	if use_equipped_suit and pm:
		var eq: Dictionary = pm.get_equipped_suit(prof.hero_id)
		inst.apply_suit_dict(eq, int(loadout.get("preset_idx", 0)))
	elif prof.hero_id == String(loadout.get("hero_id", "")):
		inst.apply_customization(int(loadout.get("variant_idx", 0)), int(loadout.get("preset_idx", 0)))
	else:
		inst.apply_customization(0, 0)

	if hero_showcase_lbl:
		hero_showcase_lbl.text = "ACTIVE GUARDIAN: %s  •  [Q] %s" % [prof.display_name, prof.ability_name]
		hero_showcase_lbl.add_theme_color_override("font_color", prof.accent_color)


func _start_menu_music() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var s := SettingsManager.load_settings()
	var m_vol := clampf(float(s.get("music_volume", 0.70)), 0.0, 1.0)
	if m_vol <= 0.01:
		return
	# Lightweight procedural looping sci-fi ambient pad (4 seconds @ 11025 Hz)
	var rate := 11025
	var dur := 4.0
	var count := int(float(rate) * dur)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := 0.5 + 0.5 * sin(TAU * t / dur - PI * 0.5) * 0.25
		var chord := sin(TAU * 110.0 * t) * 0.42 + sin(TAU * 164.81 * t) * 0.28 + sin(TAU * 220.0 * t) * 0.18 + sin(TAU * 277.18 * t) * 0.12
		var sample := int(clampf(chord * env * 0.18, -1.0, 1.0) * 32767.0)
		pcm.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	wav.data = pcm

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "MainMenuBGM"
	_bgm_player.stream = wav
	_bgm_player.volume_db = linear_to_db(m_vol) - 10.0
	add_child(_bgm_player)
	_bgm_player.play()


func _draw_subtle_hud_accents() -> void:
	if not anim_bg:
		return
	var sz := anim_bg.size
	anim_bg.draw_line(Vector2(34.0, 128.0), Vector2(485.0, 128.0), Color(0.0, 0.9, 1.0, 0.45), 2.0)
	anim_bg.draw_line(Vector2(34.0, 128.0), Vector2(180.0, 128.0), Color(1.0, 0.26, 0.72, 0.9), 2.5)
	anim_bg.draw_line(Vector2(0.0, sz.y - 2.0), Vector2(sz.x, sz.y - 2.0), Color(0.0, 0.85, 1.0, 0.25), 2.0)


func _wire_hover_feedback(node: Node) -> void:
	if node is Button:
		var b := node as Button
		b.mouse_entered.connect(func():
			b.pivot_offset = b.size * 0.5
			b.create_tween().tween_property(b, "scale", Vector2(1.025, 1.025), 0.08)
		)
		b.mouse_exited.connect(func():
			b.pivot_offset = b.size * 0.5
			b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.08)
		)
	for ch in node.get_children():
		_wire_hover_feedback(ch)


func _refresh_lobby_state() -> void:
	var loadout := HeroDatabase.load_loadout()
	var prof := HeroDatabase.get_hero(String(loadout.get("hero_id", "hero_nova")))
	var hero_name := prof.display_name if prof else "HERO NOVA"
	var pm: Variant = ProgressionCatalog.pm()
	if pm:
		var lv: int = int(pm.get_level())
		var xpi: int = int(pm.get_xp_in_level())
		var xpn: int = int(pm.get_xp_needed_for_next())
		if status_label:
			status_label.text = "%s  •  LV.%d (%d/%d XP)  •  %s" % [String(pm.get_player_name()), lv, xpi, xpn, hero_name]
		if xp_bar:
			xp_bar.max_value = maxf(float(xpn), 1.0)
			xp_bar.value = float(xpi)

	var has_save := CampaignSave.has_valid_save()
	var cdata := CampaignSave.load_campaign()
	var midx := int(cdata.get("current_mission_idx", 0))
	var crystals := int(cdata.get("crystals_collected", 0))
	var done := bool(cdata.get("campaign_completed", false))
	if continue_btn:
		continue_btn.disabled = not has_save
		continue_btn.text = "REPLAY MISSION 6" if (has_save and done) else ("CONTINUE CAMPAIGN (M%d/6)" % (midx + 1) if has_save else "CONTINUE CAMPAIGN [NO SAVE]")
	if campaign_hint:
		if has_save and done:
			campaign_hint.text = "Story Complete • 6/6 Crystals • Level & Unlocks Saved"
		elif has_save:
			campaign_hint.text = "Saved Campaign: Mission %d / 6 • %d / 6 Crystals" % [midx + 1, crystals]
		else:
			campaign_hint.text = "No active story save — Start New Campaign or Play Any Mode"


func _go(scene_path: String) -> void:
	GameModeConfig.set_return_scene("res://scenes/ui/main_menu.tscn")
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.14)
	await tw.finished
	get_tree().change_scene_to_file(scene_path)


func _connect_buttons() -> void:
	play_btn.pressed.connect(func(): _go(MODE_SELECT_SCENE))
	modes_btn.pressed.connect(func(): _go(MODE_SELECT_SCENE))
	continue_btn.pressed.connect(_on_continue_pressed)
	new_camp_btn.pressed.connect(_on_new_campaign_requested)
	char_btn.pressed.connect(func(): _go(CHAR_SELECT_SCENE))
	profile_btn.pressed.connect(func(): _go(PROFILE_SCENE))
	suits_btn.pressed.connect(func(): _go(SUITS_SCENE))
	arsenal_btn.pressed.connect(func(): _go(ARSENAL_SCENE))
	crystals_btn.pressed.connect(func(): _go(CRYSTALS_SCENE))
	ach_btn.pressed.connect(func(): _go(ACHIEVEMENTS_SCENE))
	lb_btn.pressed.connect(func(): _go(LEADERBOARD_SCENE))
	settings_btn.pressed.connect(func(): _go(SETTINGS_SCENE))
	credits_btn.pressed.connect(func(): _go(CREDITS_SCENE))
	exit_btn.pressed.connect(func(): get_tree().quit())
	if cycle_hero_btn:
		cycle_hero_btn.pressed.connect(func():
			if not _heroes.is_empty():
				_showcase_idx = (_showcase_idx + 1) % _heroes.size()
				_spawn_showcase_hero(_showcase_idx, true)
		)

	confirm_yes_btn.pressed.connect(_confirm_start_new_campaign)
	confirm_no_btn.pressed.connect(func():
		confirm_modal.visible = false
		new_camp_btn.grab_focus()
	)


func _on_continue_pressed() -> void:
	if not CampaignSave.has_valid_save():
		return
	var data := CampaignSave.load_campaign()
	var idx: int = clampi(int(data.get("current_mission_idx", 0)), 0, 5)
	GameModeConfig.set_active_mode(GameModeConfig.Mode.STORY_CAMPAIGN, idx)
	get_tree().change_scene_to_file(CITY_SCENE)


func _on_new_campaign_requested() -> void:
	if CampaignSave.has_valid_save():
		confirm_modal.visible = true
		confirm_no_btn.grab_focus()
	else:
		_confirm_start_new_campaign()


func _confirm_start_new_campaign() -> void:
	confirm_modal.visible = false
	var loadout := HeroDatabase.load_loadout()
	CampaignSave.start_new_game(
		String(loadout.get("hero_id", "hero_nova")),
		int(loadout.get("variant_idx", 0)),
		int(loadout.get("preset_idx", 0))
	)
	GameModeConfig.set_active_mode(GameModeConfig.Mode.STORY_CAMPAIGN, 0)
	get_tree().change_scene_to_file(CITY_SCENE)
