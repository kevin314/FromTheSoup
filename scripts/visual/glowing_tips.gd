extends Node3D
## Applies shaders/glowing_tips.gdshader to every mesh under this node,
## reusing each mesh's original albedo and normal textures. Lets one Meshy
## model serve as a variant form (e.g. Leviathan Urchin from the Urchin).

const GLOW_SHADER := preload("res://shaders/glowing_tips.gdshader")

@export var tint := Color(0.45, 0.3, 0.65)
@export var glow_color := Color(0.35, 1.0, 0.9)
@export var glow_energy := 4.0
@export var glow_start := 0.43
@export var glow_end := 0.5


func _ready() -> void:
	for mesh_instance: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for surface in mesh_instance.mesh.get_surface_count():
			var original := mesh_instance.get_active_material(surface) as BaseMaterial3D
			var material := ShaderMaterial.new()
			material.shader = GLOW_SHADER
			if original:
				material.set_shader_parameter("albedo_texture", original.albedo_texture)
				material.set_shader_parameter("normal_texture", original.normal_texture)
			material.set_shader_parameter("tint", tint)
			material.set_shader_parameter("glow_color", glow_color)
			material.set_shader_parameter("glow_energy", glow_energy)
			material.set_shader_parameter("glow_start", glow_start)
			material.set_shader_parameter("glow_end", glow_end)
			mesh_instance.set_surface_override_material(surface, material)
