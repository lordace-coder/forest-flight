shader_type spatial;
render_mode cull_disabled;

varying vec3 world_position;
uniform bool pond = false;
uniform float rainfall : hint_range(0, 1) = 0.0;
uniform vec2 breeze = vec2(0.0);

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float speed = pond ? 0.28 : 1.2;
	vec2 flow = p + vec2(0.0, TIME * speed) - breeze * 0.08;
	flow += sin(flow.yx * vec2(0.41, 0.27) + TIME * 0.22) * 0.84;
	float swell = sin(dot(flow, vec2(1.05, 1.81)) + TIME * 0.37);
	float riffle = sin(dot(flow, vec2(-3.74, 5.07)) + swell * 1.8);
	float ripple = sin(dot(flow, vec2(9.24, 6.73)) + riffle + TIME * 1.4);
	vec2 gradient = vec2(swell * 0.4 + riffle, ripple * 0.55 + swell);
	float edge = pond ? length(UV - vec2(0.5)) * 2.0 : abs(UV.x * 2.0 - 1.0);
	float shoal = smoothstep(0.54, 1.0, edge + 0.04 * riffle);
	if (rainfall > 0.01) {
		vec2 cell = floor(p * 2.1);
		float age = fract(TIME * 1.95 + fract(sin(dot(cell, vec2(42.2, 17.3))) * 4312.5));
		vec2 offset = fract(p * 2.1) - 0.5;
		float dist = length(offset) - age * 0.46;
		gradient += offset * rainfall * 16.0 * (1.0 - age) * (1.0 - smoothstep(0.0, 0.065, abs(dist)));
	}
	float amplitude = (pond ? 0.019 : 0.036) + length(breeze) * 0.004;
	vec3 up = normalize(vec3(gradient.x * amplitude, 1.0, gradient.y * amplitude));
	NORMAL = normalize(mat3(VIEW_MATRIX) * up);
	if (dot(NORMAL, VIEW) < 0.0) { NORMAL = -NORMAL; }
	float fresnel = pow(1.0 - max(0.0, dot(NORMAL, VIEW)), 4.0);
	vec3 deep = pond ? vec3(0.036, 0.112, 0.095) : vec3(0.027, 0.141, 0.153);
	vec3 tint = mix(deep, vec3(0.18, 0.29, 0.195), shoal);
	float glint = smoothstep(0.8, 1.0, riffle * ripple);
	ALBEDO = tint * (1.0 + swell * 0.07) + vec3(0.12, 0.18, 0.18) * fresnel + vec3(0.13) * shoal * glint;
	ROUGHNESS = 0.17 + rainfall * 0.15;
	SPECULAR = 0.68;
	ALPHA = 0.55 + 0.33 * fresnel - 0.12 * shoal;
}
