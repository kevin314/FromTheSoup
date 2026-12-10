class_name EvolutionStage
extends Resource
## One node in the evolution tree. Stages are data (.tres files in
## res://resources/evolution/) so the tree can be tuned without code changes.

enum Ability { NONE, DASH, SPIKES }
enum Diet { PLANKTON, PREY, PREDATOR }

@export var display_name := ""
@export var stage_number := 1
## Meshy GLB scene for this form. Null = use the placeholder mesh.
@export var model_scene: PackedScene
## Relative size used for eat/be-eaten comparisons and visual scale.
@export var size := 1.0
@export var speed := 6.0
@export var max_health := 100.0
## Evolution points needed to leave this stage. Ignored on final stages.
@export var evo_points_to_evolve := 100
@export var ability: Ability = Ability.NONE
## Placeholder look used until model_scene is set.
@export var placeholder_color := Color.WHITE
@export var placeholder_stretch := Vector3.ONE
## Where this form sits on the diet spectrum: -1 = grazer, +1 = hunter.
## When several next forms are possible, the closest to the player's diet wins.
@export_range(-1.0, 1.0) var diet_lean := 0.0
## Possible next forms. Empty = final stage; 2+ = diet decides.
@export var next_stages: Array[EvolutionStage] = []


func is_final() -> bool:
	return next_stages.is_empty()
