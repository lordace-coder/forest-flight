shader_type spatial;

uniform vec4 leaf_tint : source_color = vec4(0.3, 0.46, 0.29, 1.0);
uniform float wind_strength = 0.13;
varying float tip;
varying float grove;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float gust = sin(TIME * 1.7 + origin.x * 0.11 + origin.z * 0.074);
	float flutter = sin(TIME * 3.35 + origin.z * 0.23);
	tip = clamp(VERTEX.y + 0.52, 0.0, 1.0);
	grove = sin(origin.x * 0.42 + origin.z * 0.38) * 0.15;
	VERTEX.x += gust * tip * wind_strength;
	VERTEX.z += flutter * tip * wind_strength * 0.43;
}

void fragment() {
	float vein = sin(UV.x * 92.0 + UV.y * 34.0) * 0.023;
	vec3 shaded = leaf_tint.rgb * (0.76 + tip * 0.41 + grove + vein);
	ALBEDO = shaded + vec3(0.045, 0.055, 0.0) * pow(tip, 3.0);
	ROUGHNESS = 0.86;
	BACKLIGHT = leaf_tint.rgb * 0.28;
}
