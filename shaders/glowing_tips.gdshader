shader_type spatial;
// Re-skins a radially spiky model (e.g. the urchin): tints the original
// textures and adds a pulsing emissive glow that ramps up with distance from
// the model's centre, so spike tips glow and the body stays dark.
// Distances are in model space; Meshy models are normalised to a 1-unit
// diameter by tools/meshy_to_glb.py, so tips sit around 0.5.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.45, 0.3, 0.65, 1.0);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.5;

uniform vec4 glow_color : source_color = vec4(0.35, 1.0, 0.9, 1.0);
uniform float glow_energy = 4.0;
// Glow fades in between these distances from the centre.
uniform float glow_start = 0.43;
uniform float glow_end = 0.5;
uniform float pulse_speed = 2.0;
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.3;

varying float radial_distance;

void vertex() {
	radial_distance = length(VERTEX);
}

void fragment() {
	float glow = smoothstep(glow_start, glow_end, radial_distance);
	float pulse = 1.0 - pulse_amount * 0.5 * (1.0 + sin(TIME * pulse_speed));
	vec3 base = texture(albedo_texture, UV).rgb * tint.rgb;
	ALBEDO = mix(base, glow_color.rgb, glow * 0.6);
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	ROUGHNESS = roughness_value;
	EMISSION = glow_color.rgb * glow * glow_energy * pulse;
}
