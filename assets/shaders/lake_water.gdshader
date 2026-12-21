shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform vec4 deep_color : source_color = vec4(0.015, 0.18, 0.27, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.48, 0.59, 1.0);
uniform float wave_strength : hint_range(0.0, 0.3) = 0.12;
uniform float wave_scale : hint_range(0.01, 0.2) = 0.075;

void vertex() {
	float wave_a = sin((VERTEX.x + TIME * 1.25) * wave_scale);
	float wave_b = cos((VERTEX.z - TIME * 0.85) * wave_scale * 1.35);
	VERTEX.y += (wave_a + wave_b) * wave_strength * 0.35;
}

void fragment() {
	float ripple = 0.5 + 0.5 * sin((UV.x * 26.0 + UV.y * 18.0) + TIME * 1.4);
	float depth_mix = clamp(0.36 + ripple * 0.22, 0.0, 1.0);
	ALBEDO = mix(deep_color.rgb, shallow_color.rgb, depth_mix);
	METALLIC = 0.22;
	ROUGHNESS = 0.18;
}
