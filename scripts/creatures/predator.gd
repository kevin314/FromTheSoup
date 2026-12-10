class_name Predator
extends Creature
## Chases the player while it is big enough to hurt them, and flees once
## the player has outgrown it. Chases are limited: after max_chase_time the
## predator gives up and rests (ignores the player) for rest_time, so the
## player gets breathing room instead of being hounded forever.

## Seconds a predator will chase before giving up.
@export var max_chase_time := 4.0
## Seconds it ignores the player after giving up.
@export var rest_time := 6.0
## Once a chase has started, it ends early if the player gets this far away.
@export var give_up_distance := 20.0

var _chasing := false
var _chase_left := 0.0
var _rest_left := 0.0


func _ready() -> void:
	diet_type = EvolutionStage.Diet.PREDATOR
	super()
	_chase_left = max_chase_time


func is_chasing() -> bool:
	return _chasing


func is_resting() -> bool:
	return _rest_left > 0.0


func _get_desired_velocity() -> Vector3:
	var delta := get_physics_process_delta_time()
	_rest_left = maxf(_rest_left - delta, 0.0)
	var player := get_player()
	if player == null:
		_chasing = false
		return _wander()
	var distance := distance_to_player()

	if distance < detection_range and (is_scared() or Creature.can_eat(player.size, size)):
		_chasing = false
		return _flee_from(player.global_position)

	var can_hunt := not is_resting() and not is_scared() and Creature.can_eat(size, player.size)
	if can_hunt and (distance < detection_range or (_chasing and distance < give_up_distance)):
		_chasing = true
		_chase_left -= delta
		if _chase_left <= 0.0:
			_give_up()
			return _wander()
		return _seek(player.global_position)

	# Not chasing: stamina slowly recovers.
	_chasing = false
	_chase_left = minf(_chase_left + delta * 0.5, max_chase_time)
	return _wander()


func _give_up() -> void:
	_chasing = false
	_rest_left = rest_time
	_chase_left = max_chase_time
	_pick_wander_target()
