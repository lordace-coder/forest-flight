shader_type canvas_item;
render_mode unshaded;

uniform float speed = 0.0;
uniform float threat = 0.0;
uniform float wingbeat = 0.0;
uniform float underwater = 0.0;

void fragment() {
	vec2 p = UV - vec2(0.5, 0.48);
	p.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float radius = length(p);
	float radial = smoothstep(0.26, 0.92, radius);
	float streaks = 0.0;
	if (radius > 0.45 && (speed > 0.15 || wingbeat > 0.15)) {
	float theta = atan(p.y, p.x);
	float spokes = pow(max(sin(theta * 71.0 + floor(theta * 19.0) * 2.0), 0.0), 26.0);
	streaks = spokes * smoothstep(0.45, 0.92, radius) * smoothstep(0.58, 0.96, sin(radius * 47.0 - TIME * (10.0 + speed * 15.0) + theta * 7.0));
	}
	vec3 vignette = mix(vec3(0.066, 0.16, 0.19), vec3(0.56, 0.15, 0.09), threat);
	vec3 streak_color = vec3(0.82, 0.95, 0.89);
	float trail = streaks * (speed * 0.18 + wingbeat * 0.07);
	float sunlight = 0.0;
	if (underwater > 0.0) sunlight = sin(UV.x * 57.0 + TIME * 1.9 + sin(UV.y * 16.0 - TIME) * 1.9) * 0.045;
	vec3 air = mix(vignette, streak_color, clamp(trail * 5.0, 0.0, 1.0));
	vec3 water = vec3(0.045, 0.43, 0.47) + vec3(0.4, 0.65, 0.32) * sunlight;
	COLOR = vec4(mix(air, water, underwater * 0.83), radial * (0.30 + threat * 0.31) + trail + underwater * (0.19 + sunlight));
}
