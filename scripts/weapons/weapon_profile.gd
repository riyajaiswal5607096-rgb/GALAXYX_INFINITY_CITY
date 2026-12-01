class_name WeaponProfile
extends Resource
## Data-driven definition for a futuristic hero weapon in GALAXYX: INFINITY CITY.

@export var weapon_id: String = "pulse_rifle"
@export var display_name: String = "Pulse Rifle"
@export var weapon_type: String = "Automatic Rifle"
@export var slot_index: int = 1

@export_group("Combat Stats")
@export var damage: int = 18
@export var fire_rate: float = 6.5
@export var automatic: bool = true
@export var mag_size: int = 28
@export var reload_time: float = 1.4
@export var max_range: float = 85.0
@export var spread_deg: float = 0.8
@export var recoil_kick: float = 0.08
@export var aim_fov: float = 52.0

@export_group("Projectile Mode")
@export var is_projectile: bool = false
@export var projectile_speed: float = 32.0
@export var splash_radius: float = 0.0

@export_group("Visuals & Audio")
@export var beam_color: Color = Color(0.05, 0.92, 1.0, 1.0)
@export var body_color: Color = Color(0.14, 0.18, 0.26, 1.0)
@export var barrel_length: float = 0.62
@export var sfx_path: String = "res://assets/audio/weapons/pulse_rifle.tres"
