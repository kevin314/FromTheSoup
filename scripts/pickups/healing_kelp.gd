class_name HealingKelp
extends Area3D
## Restores health when collected, then regrows somewhere else on the seafloor.

@export var heal_amount := 35.0
@export var respawn_delay := 8.0

var arena_half_extents := Vector3(45, 30, 45)
var _active := true


func collect() -> void:
	if not _active:
		return
	_active = false
	GameState.heal(heal_amount)
	visible = false
	set_deferred("monitorable", false)
	await get_tree().create_timer(respawn_delay, false).timeout
	position = random_floor_point()
	visible = true
	monitorable = true
	_active = true


func random_floor_point() -> Vector3:
	return Vector3(
		randf_range(-arena_half_extents.x, arena_half_extents.x),
		1.5,
		randf_range(-arena_half_extents.z, arena_half_extents.z)
	)
