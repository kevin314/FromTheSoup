class_name Prey
extends Creature
## Small fish. Wanders, and flees whenever the player is nearby.


func _get_desired_velocity() -> Vector3:
	if distance_to_player() < detection_range:
		return _flee_from(get_player().global_position)
	return _wander()
