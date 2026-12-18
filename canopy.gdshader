shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap, specular_disabled;
uniform vec4 leaf_tint : source_color = vec4(0.3, 0.46, 0.29, 1.0);
uniform float wind_strength = 0.13;
uniform float detail_range = 0.0;
uniform vec2 wind = vec2(0.45, 0.13);
varying vec3 dye;
varying vec3 position;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	if (detail_range > 0.0) {
		float far_lod = smoothstep(detail_range * 0.42, detail_range * 0.78, distance(CAMERA_POSITION_WORLD, origin));
		VERTEX = mix(origin, VERTEX, mix(0.62, 1.0, far_lod));
	}
	float gust = sin(TIME * 1.7 + dot(origin.xz, vec2(0.11, 0.074)));
	float tip = clamp((VERTEX.y - origin.y) / max(0.02, length(MODEL_MATRIX[1].xyz)) + 0.5, 0.0, 1.0);
	float grove = sin(dot(origin.xz, vec2(0.42, 0.38))) * 0.13;
	float flutter = sin(TIME * 3.35 + dot(VERTEX.xz, vec2(2.8, 2.1)));
	VERTEX.xz += wind_strength * (0.16 * wind + vec2(0.17, 0.09)) * tip * (1.0 + gust + 0.33 * flutter);
	position = VERTEX;
	dye = leaf_tint.rgb * COLOR.rgb * (0.77 + tip * 0.49 + grove);
	dye += vec3(0.033, 0.032, 0.002) * tip * tip;
}

void fragment() {
	float detail = sin(position.x * 15.0 + position.y * 9.0) * sin(position.z * 11.0 - position.y * 16.0);
	if (wind_strength == 0.0) {
		detail = sin(position.x * 42.0 + position.z * 27.0 + sin(position.y * 1.7 + position.z * 11.0));
	}
	ALBEDO = dye * (1.0 + detail * 0.064);
	ROUGHNESS = 0.92;
	BACKLIGHT = dye * 0.33;
}
