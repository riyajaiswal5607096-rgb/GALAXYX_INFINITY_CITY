extends Node3D
## Controller for the GALAXYX: INFINITY CITY 3D test arena.
## Spawns the selected customized hero from HeroDatabase, wires ability & health HUD,
## runs the Hazard Pulse test zone, animates the central beacon, and switches back to Hero Select on Tab.

const CHARACTER_SELECT_PATH := "res://scenes/ui/character_select.tscn"

@export var beacon_spin_speed: float = 1.2

@onready var energy_core: Node3D = $ArenaGeometry/CentralPlatform/EnergyCore
@onready var hero: HeroCharacter = get_node_or_null("HeroNova") as HeroCharacter
@onready var subtitle_label: Label = get_node_or_null("HUD/MarginContainer/VBoxContainer/SubtitleLabel")
@onready var hazard_pad: Node3D = get_node_or_null("HazardTestPad")

@onready var hud_hero_name: Label = %HudHeroName
@onready var hud_health_label: Label = %HudHealthLabel
@onready var hud_health_bar: ProgressBar = %HudHealthBar
@onready var hud_ability_name: Label = %HudAbilityName
@onready var hud_cooldown_label: Label = %HudCooldownLabel
@onready var hud_cooldown_bar: ProgressBar = %HudCooldownBar
@onready var hud_status_badge: Label = %HudStatusBadge

var _hazard_timer: float = 0.0
var _regen_timer: float = 0.0
var pause_menu: PauseMenu = null


func _ready() -> void:
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.mode_title_text = "HERO TRAINING ARENA"
	add_child(pause_menu)
	var thud := get_node_or_null("HUD")
	if thud:
		WeaponManager.ensure_hud_passthrough(thud)
	_spawn_selected_hero()
	print("GALAXYX: INFINITY CITY - Test Arena ready! Active Hero: ", hero.hero_profile.display_name if hero and hero.hero_profile else "HeroNova")
	if hero:
		hero.mouse_capture_changed.connect(_on_mouse_capture_changed)
		hero.health_changed.connect(_on_hero_health_changed)
		hero.ability_cooldown_updated.connect(_on_ability_cooldown_updated)
		var ab := hero.get_node_or_null("HeroAbility") as HeroAbility
		if ab:
			ab.state_badge_changed.connect(_on_ability_state_badge_changed)
		_refresh_hud_initial()
		_on_mouse_capture_changed(Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED)


func _spawn_selected_hero() -> void:
	var loadout := HeroDatabase.load_loadout()
	var profile := HeroDatabase.get_hero(String(loadout.get("hero_id", "hero_nova")))
	if not profile:
		return

	var spawn_xform := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0))
	if hero:
		spawn_xform = hero.global_transform
		remove_child(hero)
		hero.queue_free()
		hero = null

	var packed := load(profile.scene_path) as PackedScene
	if not packed:
		return
	var spawned := packed.instantiate() as HeroCharacter
	if not spawned:
		return
	spawned.name = "HeroNova"
	spawned.global_transform = spawn_xform
	add_child(spawned)
	spawned.apply_customization(int(loadout.get("variant_idx", 0)), int(loadout.get("preset_idx", 0)))
	hero = spawned


func _process(delta: float) -> void:
	if energy_core:
		energy_core.rotate_y(beacon_spin_speed * delta)
		energy_core.position.y = 2.4 + sin(Time.get_ticks_msec() * 0.003) * 0.2

	if hero and hazard_pad:
		var dist := Vector2(hero.global_position.x - hazard_pad.global_position.x, hero.global_position.z - hazard_pad.global_position.z).length()
		if dist <= 2.1:
			_hazard_timer += delta
			if _hazard_timer >= 1.5:
				_hazard_timer = 0.0
				if not hero.is_cloaked:
					var dealt := hero.take_damage(20)
					if hud_status_badge:
						hud_status_badge.text = "HAZARD HIT: -%d HP" % dealt
						hud_status_badge.visible = true
		else:
			_hazard_timer = 0.0
			if hero.current_health < hero.max_health:
				_regen_timer += delta
				if _regen_timer >= 1.2:
					_regen_timer = 0.0
					hero.current_health = mini(hero.max_health, hero.current_health + 10)
					hero.health_changed.emit(hero.current_health, hero.max_health)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P):
		if pause_menu:
			pause_menu.open_pause("HERO TRAINING ARENA", true)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_tree().change_scene_to_file(CHARACTER_SELECT_PATH)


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
		subtitle_label.text = "WASD: Move | Shift: Sprint | Space: Jump | Q: Power | Tab: Hero Select | Esc: Pause"
	else:
		subtitle_label.text = "Mouse Free - Click to lock camera | Tab: Hero Select | Esc / P: Pause"
