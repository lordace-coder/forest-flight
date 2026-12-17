shader_type spatial;
render_mode cull_disabled;

varying vec3 world_position;
uniform bool pond = false;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	p.y += pond ? 0.0 : TIME * 1.44;
	float motion = pond ? TIME * 0.3 : TIME * 0.62;
	float cross_wave = sin(p.x * 1.24 + p.y * 0.66 + motion);
	float long_wave = sin(p.x * 2.3 - p.y * 0.88 + motion + cross_wave * 0.8);
	float small_wave = sin(p.x * 4.1 + p.y * 2.05 - motion);
	float edge = pond ? length(UV - vec2(0.5)) * 2.0 : abs(UV.x * 2.0 - 1.0);
	float current = 0.53 + cross_wave * 0.15 + long_wave * 0.17;
	vec3 deep = vec3(0.075, 0.35, 0.40);
	vec3 shallow = vec3(0.27, 0.67, 0.63);
	vec3 tint = mix(deep, shallow, current + smoothstep(0.58, 1.0, edge) * 0.24);
	float shimmer = smoothstep(0.74, 1.0, long_wave) * smoothstep(0.25, 0.98, small_wave) * (pond ? 0.38 : 1.0);
	float foam = smoothstep(0.87, 0.99, edge + 0.03 * cross_wave) * (0.28 + 0.64 * shimmer);
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = mix(tint, vec3(0.78, 0.91, 0.79), clamp(foam + shimmer * 0.30 + fresnel * 0.28, 0.0, 1.0));
	ROUGHNESS = 0.25 + shimmer * 0.19;
	SPECULAR = 0.70;
	EMISSION = tint * 0.075;
	ALPHA = 0.47 + fresnel * 0.32 + foam * 0.08;
}
