class_name VoidColossus
extends CharacterBody3D
## Original Boss Encounter: THE VOID COLOSSUS.
## Stays dormant inside its dedicated containment arena until a hero enters.
## Features 3 distinct attack patterns: Void Bolt Barrage, telegraphed Void Nova Slam,
## and Temporal Void Barrier defense phase, plus large Boss HUD signals & Victory state.

signal boss_engaged(boss: VoidColossus)
signal boss_disengaged()
signal boss_health_changed(hp: int, max_hp: int, shield: int, max_shield: int, status_text: String)
signal boss_defeated()

enum BossPhase {
	DORMANT,
	ACTIVE_COMBAT,
	TELEGRAPH_SLAM,
	DEFENSIVE_BARRIER,
	DEFEATED,
}

@export var max_hp: int = 850
@export var max_shield: int = 200
@export var engage_radius: float = 22.0
@export var reset_radius: float = 38.0
@export var nova_radius: float = 11.5
@export var nova_damage: int = 28

var current_hp: int = 850
var current_shield: int = 200
var phase: int = BossPhase.DORMANT

var _player: HeroCharacter = null
var _home_pos: Vector3 = Vector3.ZERO
var _attack_timer: float = 1.6
var _pattern_step: int = 0
var _phase_timer: float = 0.0
var _telegraph_ring: MeshInstance3D = null
var _barrier_dome: MeshInstance3D = null
var _core_halo: MeshInstance3D = null
var _body_meshes: Array[MeshInstance3D] = []
var _flash_timer: float = 0.0
var _used_mid_barrier: bool = false
var _sfx_player: AudioStreamPlayer3D = null


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	add_to_group("enemies")
	add_to_group("damageable_targets")
	add_to_group("boss_enemies")

	current_hp = max_hp
	current_shield = max_shield
	_home_pos = global_position
	_telegraph_ring = get_node_or_null("NovaTelegraphRing") as MeshInstance3D
	_barrier_dome = get_node_or_null("VoidBarrierDome") as MeshInstance3D
	_core_halo = get_node_or_null("CoreHalo") as MeshInstance3D
	if _telegraph_ring:
		_telegraph_ring.visible = false
	if _barrier_dome:
		_barrier_dome.visible = false
	_cache_meshes(self)
	_setup_audio()


func _physics_process(delta: float) -> void:
	if phase == BossPhase.DEFEATED:
		return

	if _core_halo:
		_core_halo.rotate_z(1.8 * delta)
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_set_hit_flash(false)

	_find_player()
	if not _player or not is_instance_valid(_player):
		return

	var dist := Vector2(_player.global_position.x - _home_pos.x, _player.global_position.z - _home_pos.z).length()

	if phase == BossPhase.DORMANT:
		if not _player.is_dead and dist <= engage_radius:
			_enter_combat()
		return

	if _player.is_dead or dist > reset_radius:
		_reset_boss()
		return

	# Face player smoothly during combat
	var dir := _player.global_position - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(4.5 * delta, 0.0, 1.0))

	match phase:
		BossPhase.ACTIVE_COMBAT:
			_attack_timer -= delta
			if _attack_timer <= 0.0:
				_choose_next_attack()

		BossPhase.TELEGRAPH_SLAM:
			_phase_timer -= delta
			if _telegraph_ring:
				var prog := clampf(1.0 - (_phase_timer / 1.5), 0.1, 1.0)
				_telegraph_ring.scale = Vector3(prog, 1.0, prog)
			if _phase_timer <= 0.0:
				_execute_void_nova_slam()

		BossPhase.DEFENSIVE_BARRIER:
			_phase_timer -= delta
			if _barrier_dome:
				_barrier_dome.rotate_y(1.6 * delta)
			if _phase_timer <= 0.0:
				_end_defensive_barrier()


func take_damage(raw_amount: int, _source: String = "Weapon") -> void:
	if phase == BossPhase.DEFEATED or current_hp <= 0:
		return
	if phase == BossPhase.DORMANT:
		_find_player()
		if _player:
			_enter_combat()

	var dmg := raw_amount
	if phase == BossPhase.DEFENSIVE_BARRIER:
		dmg = maxi(1, int(round(float(raw_amount) * 0.25)))

	if current_shield > 0:
		var abs_amt := mini(current_shield, dmg)
		current_shield -= abs_amt
		dmg -= abs_amt
	if dmg > 0:
		current_hp = maxi(0, current_hp - dmg)

	_flash_timer = 0.12
	_set_hit_flash(true)
	_spawn_dmg_popup(dmg if dmg > 0 else raw_amount)

	# Trigger signature defensive barrier at 50% HP
	if not _used_mid_barrier and current_hp > 0 and float(current_hp) <= float(max_hp) * 0.55:
		_used_mid_barrier = true
		_start_defensive_barrier()

	if current_hp == 0:
		_trigger_victory_defeat()
	else:
		_emit_hud_state()


func _enter_combat() -> void:
	phase = BossPhase.ACTIVE_COMBAT
	_attack_timer = 1.2
	_play_boss_sfx("res://assets/audio/combat/boss_roar.tres")
	boss_engaged.emit(self)
	_emit_hud_state()


func _reset_boss() -> void:
	phase = BossPhase.DORMANT
	current_hp = max_hp
	current_shield = max_shield
	_used_mid_barrier = false
	if _telegraph_ring:
		_telegraph_ring.visible = false
	if _barrier_dome:
		_barrier_dome.visible = false
	boss_disengaged.emit()


func _choose_next_attack() -> void:
	_pattern_step = (_pattern_step + 1) % 3
	if _pattern_step == 0 or _pattern_step == 1:
		_fire_void_bolt_barrage()
		_attack_timer = 2.1
	else:
		_start_nova_telegraph()


func _fire_void_bolt_barrage() -> void:
	if not _player or not is_instance_valid(_player) or _player.is_cloaked:
		return
	var world := get_parent()
	if not world:
		return
	var origin := global_position + Vector3(0.0, 2.8, 0.0)
	var base_dir := (_player.global_position + Vector3(0.0, 1.0, 0.0) - origin).normalized()
	for angle_deg in [-14.0, 0.0, 14.0]:
		var dir := base_dir.rotated(Vector3.UP, deg_to_rad(angle_deg))
		var proj := EnemyProjectile.new()
		proj.shooter = self
		proj.direction = dir
		proj.speed = 23.0
		proj.damage = 16
		proj.projectile_color = Color(0.85, 0.22, 1.0, 1.0)
		if world is Node3D:
			proj.position = (world as Node3D).to_local(origin + dir * 1.6)
		world.add_child(proj)
		proj.global_position = origin + dir * 1.6
	_play_boss_sfx("res://assets/audio/weapons/plasma_blaster.tres")


func _start_nova_telegraph() -> void:
	phase = BossPhase.TELEGRAPH_SLAM
	_phase_timer = 1.5
	if _telegraph_ring:
		_telegraph_ring.visible = true
		_telegraph_ring.scale = Vector3(0.15, 1.0, 0.15)
	_emit_hud_state("WARNING: VOID NOVA SLAM INCOMING!")


func _execute_void_nova_slam() -> void:
	if _telegraph_ring:
		_telegraph_ring.visible = false
	phase = BossPhase.ACTIVE_COMBAT
	_attack_timer = 2.4
	if _player and is_instance_valid(_player) and not _player.is_dead:
		var d := Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
		if d <= nova_radius:
			_player.take_damage(nova_damage)
	_play_boss_sfx("res://assets/audio/combat/enemy_explode.tres")
	_emit_hud_state("VOID NOVA DETONATED!")


func _start_defensive_barrier() -> void:
	phase = BossPhase.DEFENSIVE_BARRIER
	_phase_timer = 3.8
	current_shield = mini(max_shield, current_shield + 100)
	if _telegraph_ring:
		_telegraph_ring.visible = false
	if _barrier_dome:
		_barrier_dome.visible = true
	_emit_hud_state("TEMPORAL BARRIER ACTIVE (-75% DMG)")


func _end_defensive_barrier() -> void:
	phase = BossPhase.ACTIVE_COMBAT
	_attack_timer = 1.5
	if _barrier_dome:
		_barrier_dome.visible = false
	_emit_hud_state("BARRIER DOWN — STRIKE THE CORE!")


func _trigger_victory_defeat() -> void:
	phase = BossPhase.DEFEATED
	if _telegraph_ring:
		_telegraph_ring.visible = false
	if _barrier_dome:
		_barrier_dome.visible = false
	collision_layer = 0
	remove_from_group("enemies")
	remove_from_group("damageable_targets")
	var pm: Variant = ProgressionCatalog.pm()
	if pm:
		pm.record_boss_victory()
	_play_boss_sfx("res://assets/audio/combat/mission_complete.tres")
	_emit_hud_state("VOID COLOSSUS DEFEATED!")
	boss_defeated.emit()
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(0.05, 0.05, 0.05), 0.7)
	tw.tween_callback(queue_free)


func _emit_hud_state(custom_status: String = "") -> void:
	var txt := custom_status
	if txt.is_empty():
		match phase:
			BossPhase.DEFENSIVE_BARRIER:
				txt = "TEMPORAL BARRIER ACTIVE (-75% DMG)"
			BossPhase.TELEGRAPH_SLAM:
				txt = "WARNING: VOID NOVA SLAM!"
			_:
				txt = "PHASE: ENGAGED"
	boss_health_changed.emit(current_hp, max_hp, current_shield, max_shield, txt)


func _find_player() -> void:
	if _player and is_instance_valid(_player):
		return
	var players := get_tree().get_nodes_in_group("active_player_hero")
	if not players.is_empty():
		_player = players[0] as HeroCharacter


func _spawn_dmg_popup(dmg: int) -> void:
	var world := get_parent()
	if not world or world.is_queued_for_deletion():
		return
	var lbl := Label3D.new()
	lbl.text = "-%d" % dmg
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.42, 0.92, 1.0)
	lbl.font_size = 48
	lbl.outline_size = 10
	world.add_child(lbl)
	lbl.global_position = global_position + Vector3(randf_range(-0.6, 0.6), 5.6, 0.0)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.1, 0.55)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.tween_callback(lbl.queue_free)


func _cache_meshes(node: Node) -> void:
	if node is MeshInstance3D and node.name != "NovaTelegraphRing" and node.name != "VoidBarrierDome":
		var mi := node as MeshInstance3D
		if mi.mesh:
			var m := mi.get_active_material(0)
			if m:
				mi.material_override = m.duplicate()
		_body_meshes.append(mi)
	for c in node.get_children():
		_cache_meshes(c)


func _set_hit_flash(active: bool) -> void:
	for mi in _body_meshes:
		if not is_instance_valid(mi):
			continue
		var mat := mi.material_override as StandardMaterial3D
		if mat:
			mat.emission_enabled = active or (mat.albedo_color.r > 0.6 and mat.albedo_color.b > 0.6)
			if active:
				mat.emission = Color(1.0, 0.35, 0.6, 1.0)
				mat.emission_energy_multiplier = 1.8


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.max_distance = 65.0
	_sfx_player.volume_db = -4.0
	add_child(_sfx_player)


func _play_boss_sfx(path: String) -> void:
	if DisplayServer.get_name() == "headless" or not _sfx_player:
		return
	if ResourceLoader.exists(path):
		_sfx_player.stream = load(path) as AudioStream
		_sfx_player.play()
