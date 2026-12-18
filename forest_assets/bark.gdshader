shader_type spatial;
render_mode specular_disabled;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 bark_uv;

void vertex() {
	bark_uv = vec2(UV.x * 1.6, VERTEX.y * length(MODEL_MATRIX[1].xyz) * 0.54);
}

void fragment() {
	ALBEDO = texture(bark, bark_uv).rgb * vec3(0.83, 0.79, 0.72);
	ROUGHNESS = 0.96;
}
