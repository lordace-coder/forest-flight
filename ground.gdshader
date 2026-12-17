shader_type spatial;
render_mode cull_disabled;

uniform vec3 ponds[4];

varying vec3 terrain_position;

void vertex() {
	terrain_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = terrain_position.xz;
	float bends = smoothstep(173.0, 325.0, abs(p.y));
	float river_x = 31.0 + 5.0 * sin(p.y * 0.046) + bends * (44.0 * sin(p.y * 0.009) + 23.0 * sin(p.y * 0.017));
	float shore = abs(p.x - river_x) - 4.0;
	for (int i = 0; i < 4; i++) {
		shore = min(shore, distance(p, ponds[i].xy) - ponds[i].z);
	}
	if (shore < 0.0) { discard; }
	float mottling = sin(p.x * 0.25 + p.y * 0.36) * sin(p.y * 0.19 - p.x * 0.41);
	float grain = sin(p.x * 12.53) * sin(p.y * 16.29);
	vec3 grass = mix(vec3(0.22, 0.37, 0.27), vec3(0.36, 0.51, 0.33), 0.56 + 0.33 * mottling + 0.06 * grain);
	ALBEDO = mix(vec3(0.65, 0.59, 0.37) + grain * 0.045, grass, smoothstep(0.25, 2.3 + mottling * 0.43, shore));
	ROUGHNESS = 0.94;
}
