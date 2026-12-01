class_name SuitCollectionScreen
extends Control
## Suit Collection & Hero Customization Screen (Milestone 2):
## Displays all 4 heroes with 5 futuristic suits each (Common, Rare, Epic, Legendary),
## allows 3D turntable previewing before unlocking, blocks locked suits with exact
## requirements, and equips/unequips unlocked outfits per hero cleanly.

@onready var top_nav: HBoxContainer = %TopNav
@onready var hero_tabs_box: VBoxContainer = %HeroTabsBox
@onready var suit_list_box: VBoxContainer = %SuitListBox
@onready var preview_stage: Control = %PreviewStage
@onready var preview_root: Node3D = %HeroPreviewRoot
@onready var podium_ring: CSGCylinder3D = %PodiumRing
@onready var rotate_left_btn: Button = %RotateLeftBtn
@onready var rotate_right_btn: Button = %RotateRightBtn
@onready var reset_rot_btn: Button = %ResetRotBtn

@onready var suit_name_lbl: Label = %SuitNameLabel
@onready var rarity_lbl: Label = %RarityLabel
@onready var req_lbl: Label = %RequirementLabel
@onready var status_lbl: Label = %SuitStatusLabel
@onready var equip_btn: Button = %EquipSuitBtn
@onready var unequip_btn: Button = %UnequipSuitBtn

var _heroes: Array[HeroProfile] = []
var _selected_hero_id: String = "hero_nova"
var _selected_suit_id: String = ""
var _preview_hero: HeroCharacter = null
var _dragging: bool = false
var _last_mouse_x: float = 0.0
var _target_yaw: float = 0.35


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	ProgressionNav.populate_top_bar(top_nav, "suits", self)
	_heroes = HeroDatabase.get_all_heroes()
	var loadout := HeroDatabase.load_loadout()
	_selected_hero_id = String(loadout.get("hero_id", "hero_nova"))

	rotate_left_btn.pressed.connect(func(): _target_yaw -= 0.65)
	rotate_right_btn.pressed.connect(func(): _target_yaw += 0.65)
	reset_rot_btn.pressed.connect(func(): _target_yaw = 0.35)
	preview_stage.gui_input.connect(_on_preview_gui_input)
	equip_btn.pressed.connect(_on_equip_pressed)
	unequip_btn.pressed.connect(_on_unequip_pressed)

	_build_hero_tabs()
	_select_hero(_selected_hero_id)


func _process(delta: float) -> void:
	if preview_root:
		preview_root.rotation.y = lerp_angle(preview_root.rotation.y, _target_yaw, clampf(10.0 * delta, 0.0, 1.0))


func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_last_mouse_x = event.position.x
	elif event is InputEventMouseMotion and _dragging:
		var dx: float = event.position.x - _last_mouse_x
		_last_mouse_x = event.position.x
		_target_yaw += dx * 0.012


func _build_hero_tabs() -> void:
	for c in hero_tabs_box.get_children():
		c.queue_free()
	for prof in _heroes:
		var btn := Button.new()
		btn.text = prof.display_name
		btn.custom_minimum_size = Vector2(0, 48)
		var hid := prof.hero_id
		btn.pressed.connect(func(): _select_hero(hid))
		hero_tabs_box.add_child(btn)


func _select_hero(hero_id: String) -> void:
	_selected_hero_id = hero_id
	_spawn_preview_hero(hero_id)
	var pm: Variant = ProgressionCatalog.pm()
	var eq_id: String = String(pm.get_equipped_suit_id(hero_id)) if pm else "nova_obsidian"
	_selected_suit_id = eq_id
	_build_suit_cards()
	_select_suit(_selected_suit_id)


func _build_suit_cards() -> void:
	for c in suit_list_box.get_children():
		c.queue_free()
	var pm: Variant = ProgressionCatalog.pm()
	if not pm:
		return
	var eq_id: String = String(pm.get_equipped_suit_id(_selected_hero_id))
	for s in ProgressionCatalog.get_suits():
		if String(s["hero_id"]) != _selected_hero_id:
			continue
		var sid := String(s["id"])
		var unlocked: bool = bool(pm.is_suit_unlocked(sid))
		var is_eq := (sid == eq_id)
		var btn := Button.new()
		var badge := "[EQUIPPED]" if is_eq else ("[UNLOCKED]" if unlocked else "[LOCKED]")
		btn.text = "%s (%s)  %s\n%s" % [String(s["name"]), String(s["rarity"]), badge, String(s["req_text"])]
		btn.custom_minimum_size = Vector2(0, 58)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 13)
		var rar_col: Color = ProgressionCatalog.RARITY_COLORS.get(String(s["rarity"]), Color.CYAN)
		var sb := ProgressionNav.make_panel_style(rar_col if unlocked else Color(0.3, 0.35, 0.45, 0.6))
		btn.add_theme_stylebox_override("normal", sb)
		btn.pressed.connect(func(): _select_suit(sid))
		suit_list_box.add_child(btn)


func _select_suit(suit_id: String) -> void:
	_selected_suit_id = suit_id
	var pm: Variant = ProgressionCatalog.pm()
	if not pm:
		return
	var suit: Dictionary = pm.get_suit_by_id(suit_id)
	var unlocked: bool = bool(pm.is_suit_unlocked(suit_id))
	var eq_id: String = String(pm.get_equipped_suit_id(_selected_hero_id))
	var is_eq := (suit_id == eq_id)

	suit_name_lbl.text = String(suit["name"]).to_upper()
	var rar := String(suit["rarity"])
	rarity_lbl.text = "%s RARITY  •  COSMETIC ONLY" % rar.to_upper()
	rarity_lbl.add_theme_color_override("font_color", ProgressionCatalog.RARITY_COLORS.get(rar, Color.CYAN))
	req_lbl.text = "Requirement: %s" % String(suit["req_text"])

	if is_eq:
		status_lbl.text = "STATUS: CURRENTLY EQUIPPED"
		status_lbl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.68))
	elif unlocked:
		status_lbl.text = "STATUS: UNLOCKED & READY TO EQUIP"
		status_lbl.add_theme_color_override("font_color", Color(0.2, 0.92, 1.0))
	else:
		status_lbl.text = "STATUS: LOCKED — PREVIEW ONLY"
		status_lbl.add_theme_color_override("font_color", Color(1.0, 0.48, 0.56))

	equip_btn.disabled = not unlocked or is_eq
	equip_btn.text = "EQUIPPED" if is_eq else ("EQUIP SUIT" if unlocked else "LOCKED")
	unequip_btn.disabled = (String(suit["unlock_type"]) == "free" and is_eq) or (eq_id.ends_with("_obsidian") or eq_id.ends_with("_storm") or eq_id.ends_with("_cryo") or eq_id.ends_with("_night"))

	if _preview_hero:
		_preview_hero.apply_suit_dict(suit, int(suit.get("preset_idx", 0)))
	if podium_ring:
		var rm := podium_ring.material_override as StandardMaterial3D
		if rm:
			var ac: Color = suit.get("accent_tint", Color.CYAN)
			rm.albedo_color = ac
			rm.emission = ac


func _on_equip_pressed() -> void:
	var pm: Variant = ProgressionCatalog.pm()
	if pm and pm.equip_suit(_selected_hero_id, _selected_suit_id):
		_build_suit_cards()
		_select_suit(_selected_suit_id)


func _on_unequip_pressed() -> void:
	var pm: Variant = ProgressionCatalog.pm()
	if not pm:
		return
	pm.unequip_suit(_selected_hero_id)
	var eq_id := String(pm.get_equipped_suit_id(_selected_hero_id))
	_build_suit_cards()
	_select_suit(eq_id)


func _spawn_preview_hero(hero_id: String) -> void:
	if _preview_hero and is_instance_valid(_preview_hero):
		_preview_hero.queue_free()
		_preview_hero = null
	var prof := HeroDatabase.get_hero(hero_id)
	if not prof:
		return
	var packed := load(prof.scene_path) as PackedScene
	if not packed:
		return
	var inst := packed.instantiate() as HeroCharacter
	if not inst:
		return
	inst.preview_mode = true
	preview_root.add_child(inst)
	var vr := inst.get_node_or_null("VisualRoot") as Node3D
	if vr:
		vr.rotation.y = PI
	_preview_hero = inst
