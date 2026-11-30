extends Node3D
## Controller for the GALAXYX: INFINITY CITY 3D test arena.
## Spawns the selected customized hero from HeroDatabase, animates the
## central energy beacon, manages mouse capture, and returns to Hero Select on Tab.

const CHARACTER_SELECT_PATH := "res://scenes/ui/character_select.tscn"

@export var beacon_spin_speed: float = 1.2

@onready var energy_core: Node3D = $ArenaGeometry/CentralPlatform/EnergyCore
@onready var hero: HeroCharacter = get_node_or_null("HeroNova") as HeroCharacter
@onready var subtitle_label: Label = get_node_or_null("HUD/MarginContainer/VBoxContainer/SubtitleLabel")


func _ready() -> void:
	_spawn_selected_hero()
	print("GALAXYX: INFINITY CITY - Test Arena ready! Active Hero: ", hero.hero_profile.display_name if hero and hero.hero_profile else "HeroNova")
	if hero and hero.has_signal("mouse_capture_changed"):
		hero.mouse_capture_changed.connect(_on_mouse_capture_changed)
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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and hero:
			hero.set_mouse_captured(false)
		else:
			get_tree().quit()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_tree().change_scene_to_file(CHARACTER_SELECT_PATH)


func _on_mouse_capture_changed(captured: bool) -> void:
	if not subtitle_label:
		return
	if captured:
		subtitle_label.text = "WASD: Move | Shift: Sprint | Space: Jump | Q: Power | Tab: Hero Select | Esc: Free Mouse"
	else:
		subtitle_label.text = "Mouse Free - Click to lock camera | Tab: Hero Select | Esc again: Quit"
