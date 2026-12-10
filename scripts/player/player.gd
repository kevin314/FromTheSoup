class_name Player
extends CharacterBody3D
## Free-swimming player controller with a mouse-look follow camera.
## Stats, model and ability come from the current EvolutionStage via GameState.
## A "Mouth" Area3D (slightly larger than the body) handles eating, pickups
## and contact damage.

@export var mouse_sensitivity := 0.003
@export var acceleration := 6.0
@export var water_drag := 3.0
@export var turn_speed := 8.0

@export_group("Combat")
@export var invulnerability_time := 0.8
@export var knockback_strength := 12.0
@export var knockback_time := 0.25
## Seconds an attacker swims away after hitting the player.
@export var hit_scare_time := 1.5
## Stage 3 bites on the apex predator deal this × player size.
@export var bite_damage_per_size := 20.0
@export var bite_cooldown := 0.5

@export_group("Dash (Dart path)")
@export var dash_speed_multiplier := 3.0
@export var dash_duration := 0.25
@export var dash_cooldown := 1.5

@export_group("Spikes (Urchin path)")
## Damage dealt to anything that bites the player.
@export var spike_damage := 25.0
## Multiplier on damage the player takes.
@export var spike_damage_taken := 0.5

var speed := 6.0
var size := 1.0
var ability := EvolutionStage.Ability.NONE
var dash_cooldown_left := 0.0

## While > 0, velocity is locked (dash or knockback) instead of steered.
var _locked_velocity_left := 0.0
var _invulnerable_left := 0.0
var _bite_cooldown_left := 0.0
var _model_instance: Node3D
var _placeholder_material := StandardMaterial3D.new()

@onready var model: Node3D = $Model
@onready var placeholder: MeshInstance3D = $Model/Placeholder
@onready var mouth: Area3D = $Mouth
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	placeholder.material_override = _placeholder_material
	GameState.stage_changed.connect(_on_stage_changed)
	mouth.area_entered.connect(_on_mouth_area_entered)
	_on_stage_changed(GameState.stage)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotate_y(-event.relative.x * mouse_sensitivity)
		spring_arm.rotate_x(-event.relative.y * mouse_sensitivity)
		spring_arm.rotation.x = clampf(spring_arm.rotation.x, -1.3, 1.3)
	elif event.is_action_pressed("pause"):
		Input.mouse_mode = (
			Input.MOUSE_MODE_VISIBLE
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			else Input.MOUSE_MODE_CAPTURED
		)
	elif event.is_action_pressed("ability"):
		use_ability()


func _physics_process(delta: float) -> void:
	_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	_bite_cooldown_left = maxf(_bite_cooldown_left - delta, 0.0)
	dash_cooldown_left = maxf(dash_cooldown_left - delta, 0.0)

	if _locked_velocity_left > 0.0:
		_locked_velocity_left -= delta
	else:
		_steer(delta)
	move_and_slide()
	_check_contacts()
	_face_velocity(delta)
	# Blink while invulnerable.
	model.visible = _invulnerable_left <= 0.0 or fmod(_invulnerable_left, 0.2) > 0.1


func use_ability() -> void:
	if ability == EvolutionStage.Ability.DASH and dash_cooldown_left <= 0.0:
		var forward := -spring_arm.global_basis.z
		velocity = forward * speed * dash_speed_multiplier
		_locked_velocity_left = dash_duration
		dash_cooldown_left = dash_cooldown


func _steer(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var vertical := Input.get_axis("descend", "ascend")
	# Swim toward where the camera is looking (pitch included).
	var wish := spring_arm.global_basis * Vector3(input.x, 0.0, input.y)
	wish += Vector3.UP * vertical
	if wish.length_squared() > 0.0:
		velocity = velocity.lerp(wish.normalized() * speed, clampf(acceleration * delta, 0.0, 1.0))
	else:
		velocity = velocity.lerp(Vector3.ZERO, clampf(water_drag * delta, 0.0, 1.0))


## Eat smaller creatures, get hurt by bigger ones, bite the boss at Stage 3.
func _check_contacts() -> void:
	if not GameState.is_running:
		return
	for body in mouth.get_overlapping_bodies():
		var creature := body as Creature
		if creature == null or creature.is_queued_for_deletion():
			continue
		if creature is ApexPredator:
			if GameState.stage.stage_number >= 3:
				_bite(creature)
			_take_hit(creature)
		elif Creature.can_eat(size, creature.size):
			creature.eaten()
		elif Creature.can_eat(creature.size, size):
			_take_hit(creature)


func _bite(creature: Creature) -> void:
	if _bite_cooldown_left > 0.0:
		return
	_bite_cooldown_left = bite_cooldown
	creature.take_damage(bite_damage_per_size * size)


func _take_hit(attacker: Creature) -> void:
	if _invulnerable_left > 0.0 or not GameState.is_running:
		return
	var amount := attacker.contact_damage
	# Attackers back off after landing a hit so they can't pin the player.
	attacker.scare(hit_scare_time)
	if ability == EvolutionStage.Ability.SPIKES:
		amount *= spike_damage_taken
		attacker.scare(hit_scare_time * 2.0)
		attacker.take_damage(spike_damage)
	_invulnerable_left = invulnerability_time
	var away := attacker.global_position.direction_to(global_position)
	velocity = away * knockback_strength
	_locked_velocity_left = knockback_time
	GameState.damage(amount)


func _on_mouth_area_entered(area: Area3D) -> void:
	if area.has_method("collect"):
		area.collect()


func _face_velocity(delta: float) -> void:
	if velocity.length_squared() < 0.01:
		return
	var dir := velocity.normalized()
	if absf(dir.dot(Vector3.UP)) > 0.99:
		return  # looking_at is degenerate when swimming straight up/down.
	var target := Basis.looking_at(dir)
	var current := model.basis.orthonormalized()
	model.basis = current.slerp(target, clampf(turn_speed * delta, 0.0, 1.0)).scaled(Vector3.ONE * size)


func _on_stage_changed(stage: EvolutionStage) -> void:
	speed = stage.speed
	size = stage.size
	ability = stage.ability
	dash_cooldown_left = 0.0
	model.basis = model.basis.orthonormalized().scaled(Vector3.ONE * size)
	$CollisionShape3D.scale = Vector3.ONE * size
	$Mouth/CollisionShape3D.scale = Vector3.ONE * size
	spring_arm.spring_length = 4.0 + size * 1.5
	_set_model(stage)


## Uses the stage's Meshy model if it has one, otherwise a tinted placeholder.
func _set_model(stage: EvolutionStage) -> void:
	if is_instance_valid(_model_instance):
		_model_instance.queue_free()
		_model_instance = null
	if stage.model_scene:
		_model_instance = stage.model_scene.instantiate() as Node3D
		model.add_child(_model_instance)
		placeholder.visible = false
	else:
		placeholder.visible = true
		placeholder.scale = stage.placeholder_stretch
		_placeholder_material.albedo_color = stage.placeholder_color
