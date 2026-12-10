extends Node
## Headless smoke test for the core gameplay loop. Run with:
##   godot --headless --path . res://tests/smoke_test.tscn
## Exits with code 0 if every check passes, 1 otherwise.

const MAIN := preload("res://scenes/main.tscn")
const DART := preload("res://resources/evolution/dart.tres")
const URCHIN := preload("res://resources/evolution/urchin.tres")

var failures := 0
var main: Node
var player: Player
var spawner: Node
var hud: CanvasLayer


func _ready() -> void:
	GameState.save_enabled = false
	GameState.high_score = 0
	main = MAIN.instantiate()
	add_child(main)
	player = main.get_node("Player")
	spawner = main.get_node("Spawner")
	hud = main.get_node("HUD")
	await _physics_frames(5)

	_test_spawning()
	await _test_nearby_food()
	await _test_eat_prey()
	await _test_eat_food()
	await _test_heal()
	await _test_diet_evolution()
	await _test_dash()
	await _test_predator_damage()
	await _test_predator_gives_up()
	await _test_spikes()
	await _test_boss_fight()

	print("\n%s (%d failure%s)" % ["PASSED" if failures == 0 else "FAILED", failures, "" if failures == 1 else "s"])
	get_tree().quit(1 if failures else 0)


func check(condition: bool, label: String) -> void:
	print(("  PASS  " if condition else "  FAIL  ") + label)
	if not condition:
		failures += 1


func _physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _first(group_root: String) -> Node3D:
	for child in spawner.get_node(group_root).get_children():
		if not child.is_queued_for_deletion():
			return child
	return null


## Moves a node onto the player and lets physics register the overlap.
func _touch_player(node: Node3D) -> void:
	node.global_position = player.global_position
	await _physics_frames(3)


func _test_spawning() -> void:
	print("Spawning")
	check(spawner.get_node("Food").get_child_count() >= spawner.food_count, "food stocked")
	check(spawner.get_node("Prey").get_child_count() == spawner.prey_count, "prey stocked")
	check(spawner.get_node("Predators").get_child_count() == spawner.base_predator_count, "predators stocked")
	check(spawner.get_node("Pickups").get_child_count() == spawner.kelp_count, "kelp placed")
	check(get_tree().get_nodes_in_group("boss").size() == 1, "apex predator spawned")
	var p := player.global_position
	var too_close := false
	for c in get_tree().get_nodes_in_group("creatures"):
		if c.global_position.distance_to(p) < spawner.min_spawn_distance - 2.0:
			too_close = true
	check(not too_close, "creatures spawn away from the player")


func _test_nearby_food() -> void:
	print("Orbs near the player")
	await _physics_frames(90)  # a few refill ticks
	var near: int = spawner._count_food_near_player()
	check(near >= spawner.nearby_food_target, "at least %d orbs within %d units (got %d)" % [spawner.nearby_food_target, spawner.nearby_food_radius, near])
	check(spawner._count(spawner.get_node("Food")) <= spawner.food_count + spawner.nearby_food_target, "total orbs stay under the cap")


func _test_eat_prey() -> void:
	print("Eating prey")
	var prey := _first("Prey") as Creature
	check(prey.evo_value >= 12, "Blob-stage prey worth at least 12 evo (got %d)" % prey.evo_value)
	var score_before := GameState.score
	await _touch_player(prey)
	check(not is_instance_valid(prey) or prey.is_queued_for_deletion(), "prey removed when eaten")
	check(GameState.score > score_before, "score increased")


func _test_eat_food() -> void:
	print("Eating food")
	var food := _first("Food") as Food
	var evo_before := GameState.evo_points
	var expected := food.evo_value()
	await _touch_player(food)
	check(GameState.evo_points == evo_before + expected, "orb gives its full evolution value")
	check(expected >= 20, "orb fills at least 20%% of the Stage 1 meter (got %d/100)" % expected)

	print("No orb magnet")
	var orb := _first("Food") as Food
	orb.global_position = player.global_position + Vector3(2.5, 0, 0)
	var start := orb.global_position
	await _physics_frames(30)
	check(is_instance_valid(orb) and not orb.is_queued_for_deletion(), "nearby orb is not sucked in")
	# Half a second of normal drift is ~0.6 units; the old magnet moved ~7.
	check(orb.global_position.distance_to(start) < 1.0, "orb only drifts (moved %.2f)" % orb.global_position.distance_to(start))


func _test_heal() -> void:
	print("Healing kelp")
	GameState.damage(40)
	var hurt := GameState.health
	var kelp := _first("Pickups")
	await _touch_player(kelp)
	check(GameState.health > hurt, "kelp restored health")
	check(not kelp.visible, "kelp hidden until it regrows")


func _test_diet_evolution() -> void:
	const PLANKTON := EvolutionStage.Diet.PLANKTON
	const PREY := EvolutionStage.Diet.PREY
	var diet_bar: ProgressBar = hud.get_node("%DietBar")
	var prediction: Label = hud.get_node("%PredictionLabel")

	print("Diet tracking")
	GameState.reset()
	check(hud.get_node("%DietBox").visible, "diet meter shown at Stage 1")
	var prey := _first("Prey") as Creature
	prey.eaten()
	check(GameState.diet[PREY] > 0.0, "eating prey counts as hunting")
	var predator := _first("Predators") as Creature
	predator.eaten()
	check(GameState.diet[EvolutionStage.Diet.PREDATOR] > 0.0, "eating a predator counts as hunting")
	var food := _first("Food") as Food
	food.collect()
	check(GameState.diet[PLANKTON] > 0.0, "eating an orb counts as grazing")

	print("Grazing -> Urchin")
	GameState.reset()
	for i in 4:
		GameState.add_food(20, 1, PLANKTON)
	check(GameState.predicted_next_stage() == URCHIN, "pure grazing predicts Urchin")
	check(diet_bar.value < 0.5 and prediction.text.contains("Urchin"), "HUD shows grazer lean and Urchin preview")
	GameState.add_food(20, 1, PLANKTON)
	check(GameState.stage == URCHIN, "grazer evolves into Urchin automatically")
	check(not get_tree().paused, "evolving doesn't pause the game")
	check(hud.get_node("%ToastTitle").text.contains("Urchin") and hud.get_node("%ToastReason").text.contains("grazing"),
		"toast explains the evolution")
	check(not hud.get_node("%DietBox").visible, "diet meter hidden when there's only one path")

	print("Mixed diet, mostly hunting -> Dart")
	GameState.reset()
	for i in 3:
		GameState.add_food(20, 1, PLANKTON)  # 60 evo, 60 grazing points
	for i in 4:
		GameState.add_food(8, 5, PREY)  # 32 evo, 80 hunting points
	check(GameState.predicted_next_stage() == DART, "~57%% hunting predicts Dart (share %.2f)" % GameState.hunting_share())
	GameState.add_food(8, 5, PREY)
	check(GameState.stage == DART, "hunter evolves into Dart")
	check(hud.get_node("%ToastReason").text.contains("hunting"), "toast credits hunting")
	await _physics_frames(2)
	check(is_equal_approx(player.size, 2.0) and is_equal_approx(player.speed, 9.0), "player stats updated")


func _test_dash() -> void:
	print("Dash")
	player.velocity = Vector3.ZERO
	player.use_ability()
	check(player.velocity.length() > player.speed * 2.5, "dash bursts speed")
	check(player.dash_cooldown_left > 0.0, "dash on cooldown")
	var before := player.velocity
	player.use_ability()
	check(player.velocity == before, "can't dash during cooldown")
	await _physics_frames(30)


func _test_predator_damage() -> void:
	print("Predator damage")
	var predator := _first("Predators") as Creature
	predator.size = player.size * 3.0
	var hp := GameState.health
	await _touch_player(predator)
	check(GameState.health == hp - predator.contact_damage, "bigger predator deals contact damage")
	var hp_after := GameState.health
	await _touch_player(predator)
	check(GameState.health == hp_after, "invulnerability prevents instant re-hit")
	check(player.velocity.length() > 0.0, "player knocked back")
	check(predator.is_scared(), "attacker backs off after landing a hit")
	predator.queue_free()

	print("Outgrown predator")
	var small := _first("Predators") as Creature
	if small == null:
		spawner._spawn_predator()
		small = _first("Predators")
	small.size = player.size * 0.5
	await _touch_player(small)
	check(not is_instance_valid(small) or small.is_queued_for_deletion(), "smaller predator gets eaten")
	await _physics_frames(60)  # let invulnerability wear off


func _test_predator_gives_up() -> void:
	print("Predator chase limit")
	spawner._spawn_predator()
	var predator: Predator
	for c in spawner.get_node("Predators").get_children():
		if not c.is_queued_for_deletion():
			predator = c
	predator.size = player.size * 3.0
	predator.speed = 0.5  # slow, so it never reaches the player during the test
	predator.global_position = player.global_position + Vector3(predator.detection_range - 2.0, 0, 0)
	await _physics_frames(30)
	check(predator.is_chasing(), "predator starts chasing in range")
	await _physics_frames(roundi((predator.max_chase_time + 0.5) * 60))
	check(not predator.is_chasing() and predator.is_resting(), "predator gives up after max_chase_time")
	await _physics_frames(60)
	check(not predator.is_chasing(), "resting predator ignores the player")
	predator.queue_free()


func _test_spikes() -> void:
	print("Spikes (Urchin path)")
	GameState.reset()
	GameState.add_food(1000, 0, EvolutionStage.Diet.PLANKTON)
	check(GameState.stage == URCHIN, "grazing straight to Urchin")
	await _physics_frames(60)
	spawner._spawn_predator()
	var predator: Creature
	for c in spawner.get_node("Predators").get_children():
		if not c.is_queued_for_deletion():
			predator = c
	predator.size = player.size * 3.0
	predator.max_health = 1000.0
	predator.health = 1000.0
	var hp := GameState.health
	await _touch_player(predator)
	check(is_equal_approx(GameState.health, hp - predator.contact_damage * player.spike_damage_taken), "urchin takes reduced damage")
	check(predator.health < 1000.0, "biter takes spike damage")
	check(predator.is_scared(), "biter flees after hitting spikes")
	predator.queue_free()
	await _physics_frames(60)


func _test_boss_fight() -> void:
	print("Boss fight")
	var boss := get_tree().get_first_node_in_group("boss") as Creature
	var boss_hp := boss.health
	await _touch_player(boss)
	check(boss.health == boss_hp, "stage 2 player can't hurt the boss")
	await _physics_frames(60)
	GameState.add_food(1000, 0)  # Urchin -> Leviathan Urchin
	check(GameState.stage.stage_number == 3, "reached stage 3")
	check(hud.get_node("%BossBox").visible, "boss health bar shown at stage 3")
	await _touch_player(boss)
	check(boss.health < boss_hp, "stage 3 bite damages the boss")
	boss.health = 1.0
	await _physics_frames(40)  # next bite lands once the cooldown ends
	if is_instance_valid(boss) and not boss.is_queued_for_deletion():
		await _touch_player(boss)
	check(not GameState.is_running, "killing the boss ends the run")
	check(hud.get_node("%GameOverPanel").visible, "victory screen shown")
	check(hud.get_node("%ResultLabel").text.contains("Apex"), "victory message")
	check(get_tree().paused, "game paused on victory")
