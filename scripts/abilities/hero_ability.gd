class_name HeroAbility
extends Node
## Base class for modular superhero special abilities.
## Handles cooldown gating, audio feedback, and HUD status signals.

signal activated(ability_name: String)
signal cooldown_changed(remaining: float, total: float)
signal state_badge_changed(text: String, active: bool)

@export var ability_name: String = "Special Power"
@export var cooldown: float = 3.0
@export var sfx_path: String = ""

var hero: HeroCharacter = null
var _cooldown_remaining: float = 0.0
var _sfx_player: AudioStreamPlayer = null
var _ability_mods: Dictionary = {"cooldown_mult": 1.0, "damage_mult": 1.0, "radius_bonus": 0.0, "duration_bonus": 0.0}


func _ready() -> void:
	if hero and hero.hero_profile:
		ability_name = hero.hero_profile.ability_name
		cooldown = hero.hero_profile.ability_cooldown
		var pm: Variant = ProgressionCatalog.pm()
		if pm:
			_ability_mods = pm.get_hero_ability_modifiers(hero.hero_profile.hero_id, hero.is_pvp_match)
			cooldown = maxf(0.5, cooldown * float(_ability_mods.get("cooldown_mult", 1.0)))
	_setup_audio()
	cooldown_changed.emit(0.0, cooldown)


func _process(delta: float) -> void:
	if _cooldown_remaining > 0.0:
		var tick_mult := hero.get_cooldown_tick_multiplier() if hero and is_instance_valid(hero) else 1.0
		_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta * tick_mult)
		cooldown_changed.emit(_cooldown_remaining, cooldown)
		if hero:
			hero.ability_cooldown_updated.emit(_cooldown_remaining, cooldown, ability_name)


func reset_cooldown() -> void:
	_cooldown_remaining = 0.0
	cooldown_changed.emit(0.0, cooldown)
	if hero:
		hero.ability_cooldown_updated.emit(0.0, cooldown, ability_name)


func _setup_audio() -> void:
	if sfx_path.is_empty() or not ResourceLoader.exists(sfx_path):
		return
	var stream := load(sfx_path) as AudioStream
	if not stream:
		return
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.stream = stream
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)


func is_ready() -> bool:
	return _cooldown_remaining <= 0.0


func get_cooldown_remaining() -> float:
	return _cooldown_remaining


func try_activate() -> bool:
	if not hero or not is_ready():
		return false
	_cooldown_remaining = cooldown
	cooldown_changed.emit(_cooldown_remaining, cooldown)
	hero.ability_cooldown_updated.emit(_cooldown_remaining, cooldown, ability_name)
	if _sfx_player and DisplayServer.get_name() != "headless":
		_sfx_player.play()
	_execute()
	activated.emit(ability_name)
	return true


func _execute() -> void:
	pass
