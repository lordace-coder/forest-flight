shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Terrain3D 1.1 clipmap uniforms and vertex morphing, adapted from its MIT
// shader (addons/terrain_3d/LICENSE.txt). The valley uses no tessellation.
uniform vec3 _target_pos;
uniform float _mesh_size;
uniform float _vertex_spacing;
uniform float _vertex_density;
uniform float _region_size;
uniform float _region_texel_size;
uniform int _region_map_size;
uniform int _region_map[1024];
uniform highp sampler2DArray _height_maps : repeat_disable;
uniform sampler2D soil_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 ponds[4];
uniform int region_index = 0;
varying vec3 world_at;
varying vec3 surface_up;

float elevation(vec2 coord) {
	vec2 vertex = round(coord);
	ivec2 slot = ivec2(floor(vertex * _region_texel_size)) + _region_map_size / 2;
	int layer = _region_map[slot.y * _region_map_size + slot.x] - 1;
	if (layer < 0) {
		return 0.0;
	}
	ivec2 pixel = ivec2(mod(vertex, _region_size));
	return texelFetch(_height_maps, ivec3(pixel, layer), 0).r;
}

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 distance_xz = abs(world_at.xz - _target_pos.xz);
	float scale = MODEL_MATRIX[0][0];
	float extent = max(distance_xz.x, distance_xz.y) / scale;
	float blend = smoothstep(_mesh_size + 4.0, 2.0 * _mesh_size, extent);
	vec2 odd = fract(VERTEX.xz * 0.5) * 2.0;
	vec2 grid = world_at.xz / scale;
	vec2 shift;
	if (scale <= _vertex_spacing + 0.00001) {
		vec2 parity = round(mod(grid, 4.0));
		shift = mix(odd, vec2(odd.x, -odd.y), round(fract(parity.x * parity.y * 0.25)));
	} else {
		shift = odd * round((fract(grid * 0.25) - 0.5) * 4.0);
	}
	vec2 first = world_at.xz * _vertex_density;
	vec2 second = (world_at.xz - shift * scale) * _vertex_density;
	world_at.xz -= shift * scale * blend;
	world_at.y = mix(elevation(first), elevation(second), blend);
	vec2 center = mix(first, second, blend);
	vec2 step_uv = vec2(1.0, 0.0);
	float dx = elevation(center - step_uv.xy) - elevation(center + step_uv.xy);
	float dz = elevation(center - step_uv.yx) - elevation(center + step_uv.yx);
	surface_up = normalize(vec3(dx, 2.0 * _vertex_spacing, dz));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_at, 1.0)).xyz;
	NORMAL = surface_up;
}

void fragment() {
	vec2 p = world_at.xz;
	float bends = smoothstep(173.0, 325.0, abs(p.y));
	float river_x = 31.0 + 5.0 * sin(p.y * 0.046) + bends * (44.0 * sin(p.y * 0.009) + 23.0 * sin(p.y * 0.017));
	float shore = abs(p.x - river_x) - 4.0;
	for (int i = 0; i < 4; i++) {
		shore = min(shore, distance(p, ponds[i].xy) - ponds[i].z);
	}
	if (shore < 0.0) { discard; }

	// Vary patch size and orientation so the ground reads at both walking and flying height.
	vec2 cross_uv = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	float canopy = texture(soil_noise, p * 0.003).r;
	float moss = texture(soil_noise, cross_uv * 0.018).r;
	float litter = texture(soil_noise, p * 0.137).r;
	float grain = texture(soil_noise, cross_uv * 0.72).r;
	float exposed = smoothstep(0.48, 0.72, moss * 0.55 + litter * 0.3 + canopy * 0.15);
	float stone = smoothstep(0.045, 0.22, 1.0 - surface_up.y + (litter - 0.5) * 0.15);
	vec3 grass = mix(vec3(0.125, 0.235, 0.125), vec3(0.49, 0.565, 0.26), smoothstep(0.15, 0.8, canopy * 0.64 + moss * 0.36));
	vec3 earth = mix(vec3(0.245, 0.196, 0.128), vec3(0.47, 0.375, 0.215), litter);
	vec3 bank = mix(vec3(0.32, 0.26, 0.18), vec3(0.69, 0.605, 0.425), smoothstep(0.0, 1.3, shore + litter * 0.38));
	vec3 granite = vec3(0.34, 0.345, 0.32);
	if (region_index == 1) {
		grass *= vec3(0.63, 0.78, 0.98);
		float ridge = smoothstep(22.0, 44.0, world_at.y + 9.0 * (moss - 0.5));
		stone = max(stone, ridge);
		granite = mix(vec3(0.24, 0.28, 0.32), vec3(0.44, 0.46, 0.49), canopy);
		float snow = smoothstep(45.0, 55.0, world_at.y + litter * 6.0);
		granite = mix(granite, vec3(0.85, 0.9, 0.96), snow * smoothstep(0.73, 0.95, surface_up.y));
	} else if (region_index == 2) {
		vec3 hay = mix(vec3(0.39, 0.32, 0.09), vec3(0.85, 0.66, 0.27), moss * 0.7 + canopy * 0.3);
		grass = mix(grass, hay, smoothstep(4.0, 19.0, shore));
		earth *= vec3(1.3, 1.14, 0.85);
	}
	vec3 ground = mix(grass, earth, exposed * 0.82);
	ground = mix(ground, granite, stone);
	ground = mix(bank, ground, smoothstep(0.65, 1.5 + 2.0 * moss, shore + litter * 0.68));
	ALBEDO = ground * (0.58 + 0.40 * litter + 0.44 * grain);
	ROUGHNESS = mix(0.48, 0.96, smoothstep(0.0, 1.5, shore));
}
