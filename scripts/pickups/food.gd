class_name Food
extends Area3D
## Drifting plankton orb. Drifts and bobs, and is collected when it touches
## the player's mouth.
## Its value scales with the player's size so it stays useful at every stage.

## Evolution points per orb at size 1 (multiplied by the player's size).
@export var base_evo_value := 20
@export var score_value := 1
@export var drift_speed := 1.2
@export var bob_amplitude := 0.4

var _drift := Vector3.ZERO
var _phase := 0.0


func _ready() -> void:
	_drift = Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), randf_range(-1, 1)).normalized() * drift_speed
	_phase = randf() * TAU


func _process(delta: float) -> void:
	_phase += delta
	position += _drift * delta
	position.y += cos(_phase) * bob_amplitude * delta
	position.y = clampf(position.y, 0.5, 30.0)


func evo_value() -> int:
	return roundi(base_evo_value * GameState.stage.size)


func collect() -> void:
	if is_queued_for_deletion():
		return
	GameState.add_food(evo_value(), score_value, EvolutionStage.Diet.PLANKTON)
	queue_free()
