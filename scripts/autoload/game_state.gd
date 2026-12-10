extends Node
## Global run state (autoloaded as `GameState`). Owns health, score,
## evolution progress, diet, win/lose and the saved high score. Scenes react
## to its signals.
##
## Diet-driven evolution: everything eaten adds weighted "diet points" to
## its category. When the evolution meter fills and there are several next
## stages, the one whose diet_lean is closest to the player's lean is picked.

signal health_changed(current: float, maximum: float)
signal score_changed(score: int)
signal evo_points_changed(current: int, required: int)
signal stage_changed(stage: EvolutionStage)
signal diet_changed(lean: float, predicted: EvolutionStage)
signal evolved(from_stage: EvolutionStage, to_stage: EvolutionStage, reason: String)
signal boss_health_changed(current: float, maximum: float)
signal game_over(victory: bool)

const STARTING_STAGE: EvolutionStage = preload("res://resources/evolution/blob.tres")
const SAVE_PATH := "user://save.cfg"
## Hunting is harder than grazing, so it counts for more toward your diet.
const DIET_WEIGHTS := {
	EvolutionStage.Diet.PLANKTON: 1.0,
	EvolutionStage.Diet.PREY: 2.5,
	EvolutionStage.Diet.PREDATOR: 3.0,
}

var stage: EvolutionStage
var health := 0.0
var score := 0
var evo_points := 0
var time_survived := 0.0
var is_running := false
## Weighted diet points per EvolutionStage.Diet since the last evolution.
var diet := {}

## Tests turn this off so they don't overwrite the real high score.
var save_enabled := true
var high_score := 0
var last_final_score := 0
var is_new_high_score := false


func _ready() -> void:
	_load_high_score()
	reset()


func _process(delta: float) -> void:
	if is_running:
		time_survived += delta


func reset() -> void:
	score = 0
	evo_points = 0
	time_survived = 0.0
	is_running = true
	is_new_high_score = false
	_set_stage(STARTING_STAGE)
	score_changed.emit(score)


## Unpauses, resets state and reloads the main scene.
func restart() -> void:
	get_tree().paused = false
	reset()
	get_tree().reload_current_scene()


## Final score = points from eating + 1 point per second survived.
func final_score() -> int:
	return score + int(time_survived)


func add_food(evo_value: int, score_value: int,
		diet_type: EvolutionStage.Diet = EvolutionStage.Diet.PLANKTON) -> void:
	if not is_running:
		return
	score += score_value
	score_changed.emit(score)
	if stage.is_final():
		return
	diet[diet_type] += evo_value * DIET_WEIGHTS[diet_type]
	diet_changed.emit(diet_lean(), predicted_next_stage())
	evo_points = mini(evo_points + evo_value, stage.evo_points_to_evolve)
	evo_points_changed.emit(evo_points, stage.evo_points_to_evolve)
	if evo_points >= stage.evo_points_to_evolve:
		_try_evolve()


func evolve_to(next_stage: EvolutionStage, reason := "") -> void:
	assert(next_stage in stage.next_stages, "Not a valid next stage")
	var from_stage := stage
	_set_stage(next_stage)
	evolved.emit(from_stage, next_stage, reason)


## -1 = pure grazer (plankton), +1 = pure hunter (prey and predators).
func diet_lean() -> float:
	var grazing: float = diet[EvolutionStage.Diet.PLANKTON]
	var hunting: float = diet[EvolutionStage.Diet.PREY] + diet[EvolutionStage.Diet.PREDATOR]
	var total := grazing + hunting
	return 0.0 if total <= 0.0 else (hunting - grazing) / total


## Share of diet points that came from hunting, 0..1.
func hunting_share() -> float:
	return (diet_lean() + 1.0) * 0.5


## The next stage the current diet leads to (null on final stages).
## Ties go to the first option listed in the stage's next_stages.
func predicted_next_stage() -> EvolutionStage:
	var best: EvolutionStage = null
	var best_distance := INF
	var lean := diet_lean()
	for option in stage.next_stages:
		var distance := absf(option.diet_lean - lean)
		if distance < best_distance:
			best = option
			best_distance = distance
	return best


func damage(amount: float) -> void:
	if not is_running:
		return
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, stage.max_health)
	if health <= 0.0:
		end_game(false)


func heal(amount: float) -> void:
	if not is_running:
		return
	health = minf(health + amount, stage.max_health)
	health_changed.emit(health, stage.max_health)


func end_game(victory: bool) -> void:
	if not is_running:
		return
	is_running = false
	last_final_score = final_score()
	is_new_high_score = last_final_score > high_score
	if is_new_high_score:
		high_score = last_final_score
		_save_high_score()
	game_over.emit(victory)


func _try_evolve() -> void:
	var next_stage := predicted_next_stage()
	if next_stage == null:
		return
	var reason := ""
	if stage.next_stages.size() > 1:
		var share := roundi(hunting_share() * 100.0)
		reason = (
			"You got %d%% of your growth from hunting" % share if share >= 50
			else "You got %d%% of your growth from grazing plankton" % (100 - share)
		)
	evolve_to(next_stage, reason)


func _set_stage(new_stage: EvolutionStage) -> void:
	stage = new_stage
	evo_points = 0
	for diet_type in EvolutionStage.Diet.values():
		diet[diet_type] = 0.0
	health = stage.max_health  # Evolving fully heals.
	stage_changed.emit(stage)
	health_changed.emit(health, stage.max_health)
	evo_points_changed.emit(evo_points, stage.evo_points_to_evolve)
	diet_changed.emit(diet_lean(), predicted_next_stage())


func _load_high_score() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		high_score = int(config.get_value("scores", "high_score", 0))


func _save_high_score() -> void:
	if not save_enabled:
		return
	var config := ConfigFile.new()
	config.set_value("scores", "high_score", high_score)
	config.save(SAVE_PATH)
