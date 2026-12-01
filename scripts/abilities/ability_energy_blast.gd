class_name AbilityEnergyBlast
extends HeroAbility
## HeroNova's Energy Blast: launches a glowing cyan plasma projectile forward.

@export var projectile_damage: int = 35
@export var projectile_speed: float = 24.0


func _init() -> void:
	ability_name = "Energy Blast"
	cooldown = 2.5
	sfx_path = "res://assets/audio/energy_blast.wav"


func _execute() -> void:
	var world := hero.get_parent()
	if not world:
		return

	var forward := hero.get_facing_forward()
	var spawn_pos := hero.global_position + Vector3(0.0, 1.32, 0.0) + forward * 1.0
	var proj := EnergyBlastProjectile.new()
	proj.shooter = hero
	proj.target_mask = hero.pvp_target_mask
	proj.damage = projectile_damage
	proj.speed = projectile_speed
	proj.direction = forward
	if world is Node3D:
		proj.position = (world as Node3D).to_local(spawn_pos)
	world.add_child(proj)
	proj.global_position = spawn_pos
