shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0, 0.45, 0.82, 1.0);

void fragment() {
	float fade = smoothstep(0.0, 0.18, UV.y) * (1.0 - smoothstep(0.69, 1.0, UV.y));
	float pulse = sin(UV.y * 25.0 + UV.x * 12.566 - TIME * 2.1) * 0.045;
	ALBEDO = tint.rgb * 0.89;
	ALPHA = fade * (0.20 + pulse);
}
