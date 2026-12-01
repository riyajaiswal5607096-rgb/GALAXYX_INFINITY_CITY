extends Control
## Futuristic 3D Character Selection & Customization screen for GALAXYX: INFINITY CITY.
## Lets players inspect all 4 heroes in an interactive 3D turntable, compare stats
## and abilities, customize suit color variants and outfit presets, persist their
## loadout locally, and deploy straight into the test arena.

signal hero_confirmed(hero_id: String, variant_idx: int, preset_idx: int)

const CITY_SCENE_PATH := "res://scenes/world/infinity_city/infinity_city.tscn"
const ARENA_SCENE_PATH := "res://scenes/world/test_arena.tscn"
const MODE_SELECT_PATH := "res://scenes/ui/mode_select.tscn"

@onready var hero_list_box: VBoxContainer = %HeroListBox
@onready var hero_name_label: Label = %HeroNameLabel
@onready var hero_role_label: Label = %HeroRoleLabel
@onready var hero_desc_label: Label = %HeroDescLabel
@onready var ability_name_label: Label = %AbilityNameLabel
@onready var ability_desc_label: Label = %AbilityDescLabel
@onready var ability_cd_label: Label = %AbilityCooldownLabel

@onready var health_bar: ProgressBar = %HealthBar
@onready var speed_bar: ProgressBar = %SpeedBar
@onready var defence_bar: ProgressBar = %DefenceBar
@onready var power_bar: ProgressBar = %PowerBar
@onready var health_val_label: Label = %HealthVal
@onready var speed_val_label: Label = %SpeedVal
@onready var defence_val_label: Label = %DefenceVal
@onready var power_val_label: Label = %PowerVal

@onready var variant_box: HBoxContainer = %VariantBox
@onready var preset_box: HBoxContainer = %PresetBox
@onready var preview_stage: Control = %PreviewStage
@onready var preview_root: Node3D = %HeroPreviewRoot
@onready var podium_ring: CSGCylinder3D = %PodiumRing
@onready var deploy_button: Button = %DeployButton
@onready var test_arena_button: Button = get_node_or_null("%TestArenaButton")
@onready var mode_select_button: Button = get_node_or_null("%ModeSelectButton")
@onready var suit_collection_button: Button = get_node_or_null("%SuitCollectionButton")
@onready var rotate_left_btn: Button = %RotateLeftBtn
@onready var rotate_right_btn: Button = %RotateRightBtn
@onready var reset_rot_btn: Button = %ResetRotBtn

var _heroes: Array[HeroProfile] = []
var _selected_idx: int = 0
var _variant_idx: int = 0
var _preset_idx: int = 0
var _preview_hero: HeroCharacter = null
var _dragging: bool = false
var _last_mouse_x: float = 0.0
var _target_yaw: float = 0.35
var _hero_buttons: Array[Button] = []


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_heroes = HeroDatabase.get_all_heroes()
	if _heroes.is_empty():
		return

	var saved := HeroDatabase.load_loadout()
	var saved_id: String = saved.get("hero_id", "hero_nova")
	for i in range(_heroes.size()):
		if _heroes[i].hero_id == saved_id:
			_selected_idx = i
			break
	_variant_idx = int(saved.get("variant_idx", 0))
	_preset_idx = int(saved.get("preset_idx", 0))

	_build_hero_list()
	_connect_controls()
	_select_hero(_selected_idx, false)
	UISfx.wire_tree(self, get_tree())


func _process(delta: float) -> void:
	if preview_root:
		preview_root.rotation.y = lerp_angle(preview_root.rotation.y, _target_yaw, clampf(10.0 * delta, 0.0, 1.0))


func _connect_controls() -> void:
	if deploy_button:
		deploy_button.pressed.connect(_on_deploy_pressed)
	if test_arena_button:
		test_arena_button.pressed.connect(_on_test_arena_pressed)
	if mode_select_button:
		mode_select_button.pressed.connect(_on_mode_select_pressed)
	if suit_collection_button:
		suit_collection_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/suit_collection.tscn"))
	if rotate_left_btn:
		rotate_left_btn.pressed.connect(func(): _target_yaw -= 0.65)
	if rotate_right_btn:
		rotate_right_btn.pressed.connect(func(): _target_yaw += 0.65)
	if reset_rot_btn:
		reset_rot_btn.pressed.connect(func(): _target_yaw = 0.35)
	if preview_stage:
		preview_stage.gui_input.connect(_on_preview_gui_input)


func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_last_mouse_x = event.position.x
	elif event is InputEventMouseMotion and _dragging:
		var dx: float = event.position.x - _last_mouse_x
		_last_mouse_x = event.position.x
		_target_yaw += dx * 0.012


func _build_hero_list() -> void:
	for child in hero_list_box.get_children():
		child.queue_free()
	_hero_buttons.clear()

	for i in range(_heroes.size()):
		var prof := _heroes[i]
		var btn := Button.new()
		btn.text = "%s\n%s" % [prof.display_name, prof.role]
		btn.custom_minimum_size = Vector2(0, 62)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.toggle_mode = true
		btn.add_theme_font_size_override("font_size", 16)
		var idx := i
		btn.pressed.connect(func(): _select_hero(idx, true))
		_style_hero_button(btn, prof.accent_color, i == _selected_idx)
		hero_list_box.add_child(btn)
		_hero_buttons.append(btn)


func _style_hero_button(btn: Button, accent: Color, active: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.06, 0.09, 0.16, 0.92) if not active else Color(0.09, 0.16, 0.28, 0.98)
	normal.border_width_left = 4 if active else 2
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.border_color = accent if active else Color(0.18, 0.28, 0.42, 0.7)
	normal.corner_radius_top_left = 6
	normal.corner_radius_top_right = 6
	normal.corner_radius_bottom_left = 6
	normal.corner_radius_bottom_right = 6
	normal.content_margin_left = 14
	normal.content_margin_right = 12
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", normal)
	btn.button_pressed = active


func _select_hero(index: int, reset_customization: bool) -> void:
	if _heroes.is_empty():
		return
	_selected_idx = clampi(index, 0, _heroes.size() - 1)
	if reset_customization:
		_variant_idx = 0
		_preset_idx = 0

	var prof := _heroes[_selected_idx]
	_variant_idx = clampi(_variant_idx, 0, maxi(0, prof.suit_variants.size() - 1))
	_preset_idx = clampi(_preset_idx, 0, maxi(0, prof.outfit_presets.size() - 1))

	for i in range(_hero_buttons.size()):
		_style_hero_button(_hero_buttons[i], _heroes[i].accent_color, i == _selected_idx)

	_update_info_panel(prof)
	_build_customization_buttons(prof)
	_spawn_preview_hero(prof)
	HeroDatabase.save_loadout(prof.hero_id, _variant_idx, _preset_idx)


func _update_info_panel(prof: HeroProfile) -> void:
	hero_name_label.text = prof.display_name
	hero_name_label.add_theme_color_override("font_color", prof.accent_color)
	hero_role_label.text = prof.role.to_upper()
	hero_desc_label.text = prof.description

	ability_name_label.text = prof.ability_name
	ability_desc_label.text = prof.ability_description
	ability_cd_label.text = "KEY [Q]  •  COOLDOWN %.1fs" % prof.ability_cooldown

	_set_stat_bar(health_bar, health_val_label, prof.max_health, 140)
	_set_stat_bar(speed_bar, speed_val_label, prof.speed_stat, 100)
	_set_stat_bar(defence_bar, defence_val_label, prof.defence_stat, 100)
	_set_stat_bar(power_bar, power_val_label, prof.power_stat, 100)

	if podium_ring and podium_ring.material_override is StandardMaterial3D:
		var mat := podium_ring.material_override as StandardMaterial3D
		mat.albedo_color = prof.accent_color
		mat.emission = prof.accent_color


func _set_stat_bar(bar: ProgressBar, lbl: Label, val: int, max_val: int) -> void:
	bar.max_value = max_val
	bar.value = val
	lbl.text = str(val)


func _build_customization_buttons(prof: HeroProfile) -> void:
	for c in variant_box.get_children():
		c.queue_free()
	for i in range(prof.suit_variants.size()):
		var v: Dictionary = prof.suit_variants[i]
		var btn := Button.new()
		btn.text = String(v.get("name", "Variant %d" % (i + 1)))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 34)
		btn.add_theme_font_size_override("font_size", 12)
		var accent: Color = v.get("accent_tint", prof.accent_color)
		_style_chip_button(btn, accent, i == _variant_idx)
		var v_idx := i
		btn.pressed.connect(func(): _on_variant_selected(v_idx))
		variant_box.add_child(btn)

	for c in preset_box.get_children():
		c.queue_free()
	for i in range(prof.outfit_presets.size()):
		var btn := Button.new()
		btn.text = prof.outfit_presets[i]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 34)
		btn.add_theme_font_size_override("font_size", 12)
		_style_chip_button(btn, prof.secondary_color, i == _preset_idx)
		var p_idx := i
		btn.pressed.connect(func(): _on_preset_selected(p_idx))
		preset_box.add_child(btn)


func _style_chip_button(btn: Button, accent: Color, active: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.17, 0.29, 0.96) if active else Color(0.05, 0.08, 0.14, 0.85)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = accent if active else Color(0.2, 0.28, 0.42, 0.6)
	sb.corner_radius_top_left = 5
	sb.corner_radius_top_right = 5
	sb.corner_radius_bottom_left = 5
	sb.corner_radius_bottom_right = 5
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)


func _on_variant_selected(idx: int) -> void:
	_variant_idx = idx
	var prof := _heroes[_selected_idx]
	_build_customization_buttons(prof)
	if _preview_hero:
		_preview_hero.apply_customization(_variant_idx, _preset_idx)
	HeroDatabase.save_loadout(prof.hero_id, _variant_idx, _preset_idx)


func _on_preset_selected(idx: int) -> void:
	_preset_idx = idx
	var prof := _heroes[_selected_idx]
	_build_customization_buttons(prof)
	if _preview_hero:
		_preview_hero.apply_customization(_variant_idx, _preset_idx)
	HeroDatabase.save_loadout(prof.hero_id, _variant_idx, _preset_idx)


func _spawn_preview_hero(prof: HeroProfile) -> void:
	if _preview_hero and is_instance_valid(_preview_hero):
		_preview_hero.queue_free()
		_preview_hero = null

	var packed := load(prof.scene_path) as PackedScene
	if not packed:
		return
	var instance := packed.instantiate() as HeroCharacter
	if not instance:
		return
	instance.preview_mode = true
	preview_root.add_child(instance)
	# Orient hero facing forward toward preview camera (+Z)
	var vr := instance.get_node_or_null("VisualRoot") as Node3D
	if vr:
		vr.rotation.y = PI
	instance.apply_customization(_variant_idx, _preset_idx)
	_preview_hero = instance


func get_selected_loadout() -> Dictionary:
	var prof := _heroes[_selected_idx] if not _heroes.is_empty() else null
	return {
		"hero_id": prof.hero_id if prof else "hero_nova",
		"variant_idx": _variant_idx,
		"preset_idx": _preset_idx,
	}


func select_hero_by_id(hero_id: String) -> void:
	for i in range(_heroes.size()):
		if _heroes[i].hero_id == hero_id:
			_select_hero(i, true)
			return


func _on_deploy_pressed() -> void:
	if _heroes.is_empty():
		return
	var prof := _heroes[_selected_idx]
	HeroDatabase.save_loadout(prof.hero_id, _variant_idx, _preset_idx)
	GameModeConfig.set_active_mode(GameModeConfig.Mode.FREE_ROAM, 0)
	hero_confirmed.emit(prof.hero_id, _variant_idx, _preset_idx)
	get_tree().change_scene_to_file(CITY_SCENE_PATH)


func _on_mode_select_pressed() -> void:
	if not _heroes.is_empty():
		var prof := _heroes[_selected_idx]
		HeroDatabase.save_loadout(prof.hero_id, _variant_idx, _preset_idx)
	get_tree().change_scene_to_file(MODE_SELECT_PATH)


func _on_test_arena_pressed() -> void:
	if _heroes.is_empty():
		return
	var prof := _heroes[_selected_idx]
	HeroDatabase.save_loadout(prof.hero_id, _variant_idx, _preset_idx)
	hero_confirmed.emit(prof.hero_id, _variant_idx, _preset_idx)
	get_tree().change_scene_to_file(ARENA_SCENE_PATH)
