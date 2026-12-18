extends Node3D

# Forecasts roll at dawn. A wet day can have several showers with clear spells.
const CYCLE := 480.0
const DROPS := 1500
var game: Node3D
var wind := Vector3.ZERO
var rain := 0.0
var forecast_day := -1
var rainy_day := false
var shower_time := 0.0
var shower_strength := 0.0
var prevailing := Vector3.ZERO
var gust := Vector3.ZERO
var gust_time := 0.0
var streaks: MultiMeshInstance3D
var material: ShaderMaterial
var drift := Vector3.ZERO

func setup(owner_game: Node3D) -> void:
	game = owner_game
	var shader := Shader.new()
	# Draw a wrapped volume around the camera. World-space drops keep moving
	# independently of the bird when it banks, dives or flies into the wind.
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform vec3 drift;
uniform vec3 fall;
uniform float intensity;
varying float fade;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 volume = vec3(29.0, 18.0, 29.0);
	vec3 offset = mod(center + drift - eye, volume) - 0.5 * volume;
	vec3 at = eye + offset;
	vec3 side = cross(normalize(offset + vec3(0.001)), fall);
	at += normalize(side + vec3(0.001)) * VERTEX.x + fall * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	fade = smoothstep(0.65, 2.0, length(offset)) * (1.0 - smoothstep(9.0, 14.5, length(offset)));
}
void fragment() {
	ALBEDO = vec3(0.72, 0.84, 0.93);
	ALPHA = intensity * fade * (0.07 + 0.38 * UV.y);
}
"""
	material = ShaderMaterial.new()
	material.shader = shader
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.51)
	quad.material = material
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.mesh = quad
	drops.instance_count = DROPS
	for i in range(DROPS):
		var at := Vector3(randf() * 29.0, randf() * 18.0, randf() * 29.0)
		drops.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
	streaks = MultiMeshInstance3D.new()
	streaks.multimesh = drops
	streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streaks.custom_aabb = AABB(Vector3(-1100, -120, -1100), Vector3(2200, 350, 2200))
	streaks.hide()
	add_child(streaks)

func step(delta: float) -> void:
	var day := floori(game.elapsed / CYCLE + 0.235)
	if day != forecast_day:
		forecast_day = day
		rainy_day = randf() < 0.51
		shower_time = randf_range(8.0, 42.0)
		shower_strength = 0.0
		prevailing = Vector3.FORWARD.rotated(Vector3.UP, randf_range(-PI, PI)) * randf_range(0.6, 2.8)
		gust_time = 0.0
	shower_time -= delta
	if rainy_day and shower_time <= 0.0:
		if shower_strength > 0.0:
			shower_strength = 0.0
			shower_time = randf_range(19.0, 90.0)
		else:
			shower_strength = randf_range(0.48, 1.0)
			shower_time = randf_range(28.0, 102.0)
	rain = move_toward(rain, shower_strength, delta * 0.12)
	gust_time -= delta
	if gust_time <= 0.0:
		gust_time = randf_range(2.4, 8.2)
		var swing := randf_range(-1.16, 1.16)
		var strength := randf_range(0.22, 1.45) + rain * 0.95
		gust = prevailing.rotated(Vector3.UP, swing) * strength
	wind = wind.lerp(gust, 1.0 - exp(-delta * 1.2))
	game.world.foliage.set_wind(wind)
	streaks.visible = rain > 0.02 and game.camera.position.y >= -0.04
	if streaks.visible:
		var velocity := wind + Vector3.DOWN * 19.0
		drift = (drift + velocity * delta).posmodv(Vector3(29.0, 18.0, 29.0))
		material.set_shader_parameter("fall", velocity.normalized())
		material.set_shader_parameter("drift", drift)
		material.set_shader_parameter("intensity", rain)
		streaks.multimesh.visible_instance_count = roundi(DROPS * rain)
	# Apply cloud cover once per daylight refresh, after the sky resets its base values.
	if is_equal_approx(game.world.sky_clock, 0.18):
		var atmosphere: Sky3D = game.world.atmosphere
		atmosphere.wind_speed = wind.length() * 2.1
		atmosphere.wind_direction = atan2(-wind.x, wind.z)
		atmosphere.sky.cirrus_coverage = lerpf(0.45, 0.85, rain)
		atmosphere.sky.cumulus_coverage = lerpf(0.52, 0.93, rain)
		atmosphere.sky.cumulus_intensity = lerpf(0.62, 0.26, rain)
		atmosphere.sky.atm_day_tint = Color("cee8ff").lerp(Color("8394a5"), rain)
		atmosphere.sky.sun_disk_intensity = lerpf(30.0, 0.25, rain)
		atmosphere.sun_energy = lerpf(1.12, 0.22, rain)
		var environment := atmosphere.environment
		var cloud := Color("344357") if game.world.night else Color("8495a5")
		environment.fog_light_color = environment.fog_light_color.lerp(cloud, rain * 0.84)
		environment.fog_density = 0.0038 + 0.009 * rain
