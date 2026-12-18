shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D foliage : source_color, filter_linear_mipmap;
uniform vec2 wind = vec2(0.45,0.13);
uniform float reach = 54.0;
uniform vec3 tint = vec3(1.0);
varying float light;

void vertex(){
	vec3 center = MODEL_MATRIX[3].xyz;
	float d = distance(center, CAMERA_POSITION_WORLD);
	float scale = 1.0 - smoothstep(reach * 0.65, reach, d);
	VERTEX *= scale;
	float gust = sin(dot(center.xz, vec2(0.24,0.19)) + TIME * 1.9);
	VERTEX.xz += wind * 0.004 * gust * (1.0 - UV.y) * scale;
	light = 0.78 + 0.27 * (1.0 - UV.y) + 0.1 * sin(center.x * 1.28);
}

void fragment(){
	vec4 leaf = texture(foliage, UV);
	if (leaf.a < 0.36) { discard; }
	ALBEDO = leaf.rgb * tint * light;
	ROUGHNESS = 0.93;
	BACKLIGHT = ALBEDO * 0.38;
}
