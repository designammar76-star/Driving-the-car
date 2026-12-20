shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform vec3 base_color : source_color = vec3(0.14, 0.15, 0.17);
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float dry_roughness : hint_range(0.1, 1.0) = 0.88;
uniform float wet_roughness : hint_range(0.05, 0.6) = 0.16;

void fragment() {
	float grain = fract(sin(dot(UV * 120.0, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = base_color * (0.94 + 0.06 * grain);
	// Wet roads darken and gain crisp specular response
	ALBEDO = mix(col, col * 0.48, wetness);
	ROUGHNESS = mix(dry_roughness, wet_roughness, wetness);
	METALLIC = mix(0.02, 0.18, wetness);
}
