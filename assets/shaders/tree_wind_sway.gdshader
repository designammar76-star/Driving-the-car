shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform vec3 foliage_color : source_color = vec3(0.14, 0.42, 0.19);
uniform vec2 wind_dir = vec2(0.85, 0.35);
uniform float wind_strength : hint_range(0.0, 2.5) = 0.65;
uniform float wind_speed : hint_range(0.1, 5.0) = 1.6;
uniform float height_pivot : hint_range(0.0, 5.0) = 0.6;

void vertex() {
	float weight = clamp((VERTEX.y - height_pivot) * 0.25, 0.0, 1.0);
	float phase = TIME * wind_speed + MODEL_MATRIX[3].x * 0.31 + MODEL_MATRIX[3].z * 0.47;
	float gust = sin(phase) * 0.65 + cos(phase * 2.15 + VERTEX.x * 0.5) * 0.35;
	vec2 offset = normalize(wind_dir) * gust * wind_strength * 0.24 * weight * weight;
	VERTEX.x += offset.x;
	VERTEX.z += offset.y;
}

void fragment() {
	ALBEDO = foliage_color;
	ROUGHNESS = 0.82;
	METALLIC = 0.0;
}
