class_name MissionObjective
extends Resource
## Data-driven mission objective entry for GALAXYX: INFINITY CITY.

enum Status {
	PENDING,
	ACTIVE,
	COMPLETED,
}

@export var objective_id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var target_enemy_id: String = ""
@export var target_zone_tag: String = ""
@export var target_count: int = 1
@export var current_count: int = 0
@export var target_location: Vector3 = Vector3.ZERO
@export var reward_text: String = ""
@export var status: int = Status.ACTIVE


func is_completed() -> bool:
	return status == Status.COMPLETED


func register_progress(amount: int = 1) -> bool:
	if is_completed():
		return false
	current_count = mini(target_count, current_count + amount)
	if current_count >= target_count:
		status = Status.COMPLETED
		return true
	return false
