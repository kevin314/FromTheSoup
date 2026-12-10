class_name Creature
extends CharacterBody3D
## Base class for every non-player creature (prey, predators, apex boss).
## Subclasses override _get_desired_velocity() to choose a steering behaviour.

## How much bigger one creature must be to eat another (1.15 = 15% bigger).
const EAT_SIZE_RATIO := 1.15

## Relative size compared against the player's stage size.
@export var size := 0.5
@export var speed := 4.0
@export var evo_value := 10
@export var score_value := 10
## Which diet category eating this creature counts toward.
@export var diet_type := EvolutionStage.Diet.PREY
@export var max_health := 20.0
## Damage dealt to the player on contact when this creature is bigger.
@export var contact_damage := 20.0
## How close the player must be before this creature reacts.
@export var detection_range := 12.0
@export var acceleration := 3.0
@export var turn_speed := 5.0

var health := 0.0
var arena_half_extents := Vector3(45, 30, 45)

var _wander_target := Vector3.ZERO
var _scared_left := 0.0
var _dead := false
var _player: Player

@onready var model: Node3D = $Model


static func can_eat(eater_size: float, target_size: float) -> bool:
	return eater_size >= target_size * EAT_SIZE_RATIO


func _ready() -> void:
	health = max_health
	model.scale = Vector3.ONE * size
	$CollisionShape3D.scale = Vector3.ONE * size
	_pick_wander_target()


func _physics_process(delta: float) -> void:
	_scared_left = maxf(_scared_left - delta, 0.0)
	var desired := _get_desired_velocity()
	velocity = velocity.lerp(desired, clampf(acceleration * delta, 0.0, 1.0))
	move_and_slide()
	_keep_in_bounds()
	_face_velocity(delta)


## Override in subclasses. Default: wander.
func _get_desired_velocity() -> Vector3:
	return _wander()


func get_player() -> Player:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
	return _player


func distance_to_player() -> float:
	var player := get_player()
	return INF if player == null else global_position.distance_to(player.global_position)


## Called when the player eats this creature.
func eaten() -> void:
	if _dead:
		return
	_dead = true
	GameState.add_food(evo_value, score_value, diet_type)
	queue_free()


func take_damage(amount: float) -> void:
	if _dead:
		return
	health -= amount
	if health <= 0.0:
		eaten()  # Killed (e.g. by spikes): same reward as eating it.


## Makes the creature flee from the player for a while (e.g. after hitting spikes).
func scare(duration := 2.0) -> void:
	_scared_left = duration


func is_scared() -> bool:
	return _scared_left > 0.0


# --- Steering helpers -------------------------------------------------------

func _wander() -> Vector3:
	if global_position.distance_to(_wander_target) < 2.0:
		_pick_wander_target()
	return global_position.direction_to(_wander_target) * speed * 0.5


func _seek(target: Vector3) -> Vector3:
	return global_position.direction_to(target) * speed


func _flee_from(target: Vector3) -> Vector3:
	var away := (global_position - target).normalized()
	# Bias toward the arena centre so fleeing creatures don't pin themselves to walls.
	var to_centre := Vector3(-global_position.x / arena_half_extents.x, 0.0,
		-global_position.z / arena_half_extents.z)
	return (away + to_centre * 0.6).normalized() * speed


func _pick_wander_target() -> void:
	_wander_target = Vector3(
		randf_range(-arena_half_extents.x, arena_half_extents.x),
		randf_range(1.0, arena_half_extents.y),
		randf_range(-arena_half_extents.z, arena_half_extents.z)
	)


func _keep_in_bounds() -> void:
	var margin := 0.5 * size
	global_position = Vector3(
		clampf(global_position.x, -arena_half_extents.x, arena_half_extents.x),
		clampf(global_position.y, margin + 0.2, arena_half_extents.y),
		clampf(global_position.z, -arena_half_extents.z, arena_half_extents.z)
	)


func _face_velocity(delta: float) -> void:
	if velocity.length_squared() < 0.01:
		return
	var dir := velocity.normalized()
	if absf(dir.dot(Vector3.UP)) > 0.99:
		return
	var target := Basis.looking_at(dir)
	var current := model.basis.orthonormalized()
	model.basis = current.slerp(target, clampf(turn_speed * delta, 0.0, 1.0)).scaled(Vector3.ONE * size)
