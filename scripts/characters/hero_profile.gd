class_name HeroProfile
extends Resource
## Data-driven configuration for a playable GALAXYX superhero, including
## display metadata, balanced stats, movement tuning, customization variants,
## and special ability parameters.

@export var hero_id: String = "hero_nova"
@export var display_name: String = "HERO NOVA"
@export var role: String = "Balanced Superhero"
@export_multiline var description: String = ""

@export_group("Stats")
@export var max_health: int = 100
@export var speed_stat: int = 80
@export var defence_stat: int = 75
@export var power_stat: int = 85

@export_group("Movement")
@export var walk_speed: float = 6.0
@export var sprint_speed: float = 10.5
@export var jump_velocity: float = 9.0

@export_group("Ability")
@export var ability_id: String = "energy_blast"
@export var ability_name: String = "Energy Blast"
@export_multiline var ability_description: String = ""
@export var ability_cooldown: float = 3.0

@export_group("Presentation & Customization")
@export var scene_path: String = "res://scenes/characters/hero_nova.tscn"
@export var accent_color: Color = Color(0.0, 0.92, 1.0, 1.0)
@export var secondary_color: Color = Color(1.0, 0.2, 0.62, 1.0)
@export var suit_variants: Array[Dictionary] = []
@export var outfit_presets: PackedStringArray = PackedStringArray(["Tactical Armor", "Recon Suit"])
