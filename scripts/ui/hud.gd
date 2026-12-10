extends CanvasLayer
## HUD: health, score, evolution meter, diet meter and evolution preview,
## stage, ability status, boss health, evolution toast and the game-over /
## victory screen.
## Runs while the tree is paused (process_mode = Always) so menus work.

const ABILITY_HINTS := {
	EvolutionStage.Ability.NONE: "",
	EvolutionStage.Ability.DASH: "New ability: Dash (E / right mouse)",
	EvolutionStage.Ability.SPIKES: "New ability: Spikes (biters get hurt, you take half damage)",
}

@onready var health_bar: ProgressBar = %HealthBar
@onready var evo_bar: ProgressBar = %EvoBar
@onready var evo_label: Label = %EvoLabel
@onready var score_label: Label = %ScoreLabel
@onready var stage_label: Label = %StageLabel
@onready var ability_label: Label = %AbilityLabel
@onready var boss_box: Control = %BossBox
@onready var boss_bar: ProgressBar = %BossBar
@onready var diet_box: Control = %DietBox
@onready var diet_bar: ProgressBar = %DietBar
@onready var prediction_label: Label = %PredictionLabel
@onready var evolve_toast: Control = %EvolveToast
@onready var toast_title: Label = %ToastTitle
@onready var toast_reason: Label = %ToastReason
@onready var game_over_panel: Control = %GameOverPanel
@onready var result_label: Label = %ResultLabel
@onready var final_score_label: Label = %FinalScoreLabel
@onready var high_score_label: Label = %HighScoreLabel
@onready var restart_button: Button = %RestartButton


func _ready() -> void:
	GameState.health_changed.connect(_on_health_changed)
	GameState.score_changed.connect(_on_score_changed)
	GameState.evo_points_changed.connect(_on_evo_points_changed)
	GameState.stage_changed.connect(_on_stage_changed)
	GameState.diet_changed.connect(_on_diet_changed)
	GameState.evolved.connect(_on_evolved)
	GameState.boss_health_changed.connect(_on_boss_health_changed)
	GameState.game_over.connect(_on_game_over)
	restart_button.pressed.connect(GameState.restart)
	# Sync with current state (GameState initialises before this scene).
	_on_health_changed(GameState.health, GameState.stage.max_health)
	_on_score_changed(GameState.score)
	_on_evo_points_changed(GameState.evo_points, GameState.stage.evo_points_to_evolve)
	_on_stage_changed(GameState.stage)
	_on_diet_changed(GameState.diet_lean(), GameState.predicted_next_stage())
	var boss := get_tree().get_first_node_in_group("boss") as Creature
	if boss:
		_on_boss_health_changed(boss.health, boss.max_health)


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	match player.ability:
		EvolutionStage.Ability.DASH:
			ability_label.text = (
				"Dash: ready" if player.dash_cooldown_left <= 0.0
				else "Dash: %.1fs" % player.dash_cooldown_left
			)
		EvolutionStage.Ability.SPIKES:
			ability_label.text = "Spikes: active"
		_:
			ability_label.text = ""


func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current


func _on_score_changed(score: int) -> void:
	score_label.text = "Score: %d" % score


func _on_evo_points_changed(current: int, required: int) -> void:
	evo_bar.max_value = maxi(required, 1)
	evo_bar.value = current


func _on_stage_changed(stage: EvolutionStage) -> void:
	stage_label.text = "Stage %d: %s" % [stage.stage_number, stage.display_name]
	evo_bar.visible = not stage.is_final()
	evo_label.text = "Evolution" if not stage.is_final() else "Hunt the Apex Predator!"
	boss_box.visible = stage.stage_number >= 3


func _on_boss_health_changed(current: float, maximum: float) -> void:
	boss_bar.max_value = maximum
	boss_bar.value = current


func _on_diet_changed(_lean: float, predicted: EvolutionStage) -> void:
	# Only meaningful when the diet actually chooses between forms.
	diet_box.visible = GameState.stage.next_stages.size() > 1
	diet_bar.value = GameState.hunting_share()
	prediction_label.text = "Evolving into: %s" % (predicted.display_name if predicted else "?")


func _on_evolved(_from: EvolutionStage, to_stage: EvolutionStage, reason: String) -> void:
	toast_title.text = "Evolved into %s!" % to_stage.display_name
	var lines := PackedStringArray()
	if reason != "":
		lines.append(reason + ".")
	if ABILITY_HINTS[to_stage.ability] != "":
		lines.append(ABILITY_HINTS[to_stage.ability])
	toast_reason.text = "\n".join(lines)
	var tween := create_tween()
	evolve_toast.modulate.a = 1.0
	tween.tween_interval(3.0)
	tween.tween_property(evolve_toast, "modulate:a", 0.0, 1.0)


func _on_game_over(victory: bool) -> void:
	result_label.text = "The Apex Predator is no more!" if victory else "You were eaten."
	final_score_label.text = "Score: %d  (%d eating + %d survival)" % [
		GameState.last_final_score, GameState.score, int(GameState.time_survived),
	]
	high_score_label.text = (
		"New high score!" if GameState.is_new_high_score
		else "High score: %d" % GameState.high_score
	)
	_show_menu(game_over_panel)
	restart_button.grab_focus()


func _show_menu(panel: Control) -> void:
	panel.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
