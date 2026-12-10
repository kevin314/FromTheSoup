extends Node3D
## Keeps the arena stocked with food, prey, predators and kelp, spawns the
## apex predator, and ramps difficulty (predator count and speed) over time.
## Creature sizes are rolled relative to the player's current stage so there
## is always something to eat and something to fear.

@export var arena_half_extents := Vector3(45, 30, 45)

@export_group("Scenes")
@export var food_scene: PackedScene
@export var prey_scene: PackedScene
@export var predator_scene: PackedScene
@export var kelp_scene: PackedScene
@export var boss_scene: PackedScene

@export_group("Population")
@export var food_count := 80
## Orbs kept within nearby_food_radius of the player, on top of the arena-wide count.
@export var nearby_food_target := 15
@export var nearby_food_radius := 20.0
@export var prey_count := 12
## Evolution points per unit of prey size (Blob-stage prey give ~12-30).
@export var prey_evo_per_size := 40.0
@export var kelp_count := 3
@export var base_predator_count := 3
@export var max_predator_count := 12
@export var min_spawn_distance := 15.0
@export var refill_interval := 0.5

@export_group("Difficulty ramp")
@export var seconds_per_extra_predator := 30.0
@export var max_speed_multiplier := 1.6
@export var seconds_to_max_speed := 300.0

var elapsed := 0.0
var _refill_left := 0.0

var _food_root: Node3D
var _prey_root: Node3D
var _predator_root: Node3D
var _pickup_root: Node3D


func _ready() -> void:
	_food_root = _make_root("Food")
	_prey_root = _make_root("Prey")
	_predator_root = _make_root("Predators")
	_pickup_root = _make_root("Pickups")
	for i in kelp_count:
		_spawn_kelp()
	for i in food_count:
		_spawn_food()
	for i in prey_count:
		_spawn_prey()
	for i in base_predator_count:
		_spawn_predator()
	_spawn_boss()


func _physics_process(delta: float) -> void:
	elapsed += delta
	_refill_left -= delta
	if _refill_left > 0.0:
		return
	_refill_left = refill_interval
	# Top up a few at a time to avoid spawn hitches.
	for i in 5:
		if _count(_food_root) < food_count:
			_spawn_food()
	# Keep orbs close to the player so there's always something to grab.
	var missing_nearby := nearby_food_target - _count_food_near_player()
	var room := food_count + nearby_food_target - _count(_food_root)  # hard cap
	for i in mini(mini(missing_nearby, room), 4):
		_spawn_food(_random_point_near_player())
	if _count(_prey_root) < prey_count:
		_spawn_prey()
	if _count(_predator_root) < target_predator_count():
		_spawn_predator()


func target_predator_count() -> int:
	return mini(base_predator_count + int(elapsed / seconds_per_extra_predator), max_predator_count)


func speed_multiplier() -> float:
	return lerpf(1.0, max_speed_multiplier, clampf(elapsed / seconds_to_max_speed, 0.0, 1.0))


func random_point_in_arena() -> Vector3:
	return Vector3(
		randf_range(-arena_half_extents.x, arena_half_extents.x),
		randf_range(1.0, arena_half_extents.y),
		randf_range(-arena_half_extents.z, arena_half_extents.z)
	)


## A random point at least min_spawn_distance away from the player.
func random_spawn_point() -> Vector3:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var point := random_point_in_arena()
	for attempt in 10:
		if player == null or point.distance_to(player.global_position) >= min_spawn_distance:
			break
		point = random_point_in_arena()
	return point


func _spawn_food(at: Variant = null) -> void:
	var food := food_scene.instantiate() as Node3D
	food.position = random_point_in_arena() if at == null else at
	_food_root.add_child(food)


func _get_player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _count_food_near_player() -> int:
	var player := _get_player()
	if player == null:
		return nearby_food_target
	var n := 0
	for food in _food_root.get_children():
		if not food.is_queued_for_deletion() and \
				food.global_position.distance_to(player.global_position) < nearby_food_radius:
			n += 1
	return n


## A point 6..nearby_food_radius units from the player, inside the arena.
func _random_point_near_player() -> Vector3:
	var player := _get_player()
	var offset := Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)).normalized()
	var point := player.global_position + offset * randf_range(6.0, nearby_food_radius)
	return Vector3(
		clampf(point.x, -arena_half_extents.x, arena_half_extents.x),
		clampf(point.y, 1.0, arena_half_extents.y),
		clampf(point.z, -arena_half_extents.z, arena_half_extents.z)
	)


func _spawn_prey() -> void:
	var prey := prey_scene.instantiate() as Creature
	var s := GameState.stage.size * randf_range(0.3, 0.75)
	prey.size = s
	prey.speed = randf_range(3.5, 5.0)
	prey.max_health = 10.0 * s
	prey.evo_value = maxi(1, roundi(prey_evo_per_size * s))
	prey.score_value = maxi(1, roundi(10.0 * s))
	_add_creature(prey, _prey_root)


func _spawn_predator() -> void:
	var predator := predator_scene.instantiate() as Creature
	var s := clampf(GameState.stage.size * randf_range(0.6, 2.0), 1.3, 7.0)
	predator.size = s
	predator.speed = randf_range(3.5, 5.0) * speed_multiplier()
	predator.max_health = 20.0 * s
	predator.contact_damage = 10.0 + 5.0 * s
	predator.evo_value = roundi(25.0 * s)
	predator.score_value = roundi(25.0 * s)
	_add_creature(predator, _predator_root)


func _spawn_boss() -> void:
	var boss := boss_scene.instantiate() as Creature
	_add_creature(boss, self)
	boss.position = Vector3(arena_half_extents.x * 0.7, 10.0, arena_half_extents.z * 0.7)


func _spawn_kelp() -> void:
	var kelp := kelp_scene.instantiate() as HealingKelp
	kelp.arena_half_extents = arena_half_extents
	kelp.position = kelp.random_floor_point()
	_pickup_root.add_child(kelp)


func _add_creature(creature: Creature, root: Node3D) -> void:
	creature.arena_half_extents = arena_half_extents
	creature.position = random_spawn_point()
	root.add_child(creature)


func _make_root(root_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = root_name
	add_child(root)
	return root


func _count(root: Node) -> int:
	var n := 0
	for child in root.get_children():
		if not child.is_queued_for_deletion():
			n += 1
	return n
