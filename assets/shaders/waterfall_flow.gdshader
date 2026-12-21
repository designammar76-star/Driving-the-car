shader_type spatial;
render_mode unshaded, blend_mix, depth_prepass_alpha, cull_disabled;

uniform vec4 flow_color : source_color = vec4(0.3, 0.72, 0.88, 0.88);
uniform float flow_speed : hint_range(0.1, 3.0) = 1.25;

void fragment() {
	vec2 flow_uv = UV;
	flow_uv.y -= TIME * flow_speed;
	float streaks = 0.5 + 0.5 * sin(flow_uv.y * 42.0 + sin(flow_uv.x * 18.0) * 2.0);
	float vertical_fade = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));
	float edge_fade = smoothstep(0.0, 0.12, UV.x) * (1.0 - smoothstep(0.88, 1.0, UV.x));
	ALBEDO = flow_color.rgb * (0.72 + streaks * 0.32);
	ALPHA = flow_color.a * vertical_fade * edge_fade;
}
