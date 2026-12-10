class_name ApexPredator
extends Creature
## The boss. Always bigger than the player, so it can never be eaten by
## size alone: a Stage 3 player has to bite it down to zero health.
## Killing it wins the game.


func _ready() -> void:
	super()
	add_to_group("boss")
	GameState.boss_health_changed.emit(health, max_health)


func _get_desired_velocity() -> Vector3:
	var player := get_player()
	if player != null and distance_to_player() < detection_range and not is_scared():
		return _seek(player.global_position)
	return _wander()


func take_damage(amount: float) -> void:
	# Only a Stage 3 player can hurt the boss (bites or spikes).
	if _dead or GameState.stage.stage_number < 3:
		return
	health = maxf(health - amount, 0.0)
	GameState.boss_health_changed.emit(health, max_health)
	if health <= 0.0:
		_dead = true
		GameState.add_food(evo_value, score_value)
		GameState.end_game(true)
		queue_free()


func eaten() -> void:
	pass  # Can only be defeated through take_damage().
