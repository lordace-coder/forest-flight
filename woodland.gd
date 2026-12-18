extends Node3D

const Model = preload("res://bird.gd")
const RiverShader = preload("res://river.gdshader")
const CanopyShader = preload("res://canopy.gdshader")
const Terrain = preload("res://terrain_stream.gd")
const HOME := Vector3(0, 2.3, 11)
const COVER := Vector3(-4, 2.3, -73)
const BLOOM := Vector3(23, 1.8, -105)
const NEW_NEST := Vector3(37, 2.1, -119)
const RINGS := [Vector3(0, 4, -6), Vector3(6, 6.1, -21), Vector3(-3, 6.5, -38)]
const PONDS := [Vector3(-30, -31, 10.0), Vector3(73, -131, 17.5), Vector3(-229, 34, 22.0), Vector3(254, -293, 26.0)]

var rng := RandomNumberGenerator.new()
var flower: Node3D
var evolution_blooms := {}
var nests: Array[Node3D] = []
var waymarks: Array[Node3D] = []
var trunks: Array[Vector3] = []
var perches: Array[Vector3] = []
var terrain: Node3D
var night := false
var sun: DirectionalLight3D
var sun_disc: MeshInstance3D
var sun_direction := Vector3(0.0, 0.8, -0.6)
var sky_environment: Environment
var sky_material: ProceduralSkyMaterial
var sky_clock := 0.0

func build() -> void:
	rng.seed = 73045
	make_sky()
	terrain = Terrain.new()
	add_child(terrain)
	terrain.start(self, HOME)
	make_river()
	for pond in PONDS:
		make_pond(pond)
	make_trees()
	make_branching_trees()
	make_meadow()
	make_nest(HOME)
	make_nest(NEW_NEST)
	make_flower()
	add_species_bloom("thrush", Vector3(-228, 0, -103), Color("ffbd64"))
	add_species_bloom("woodpecker", Vector3(224, 0, -180), Color("ef846b"))
	add_species_bloom("jay", Vector3(-143, 0, 114), Color("84b9ff"))
	add_species_bloom("finch", Vector3(183, 0, 137), Color("ffec68"))
	add_species_bloom("goshawk", Vector3(112, 0, -72), Color("ffb07d"))
	add_species_bloom("swallow", Vector3(-411, 0, 353), Color("67ddd1"))
	add_species_bloom("raven", Vector3(478, 0, 389), Color("be8cf0"))
	add_species_bloom("owl", Vector3(-462, 0, -395), Color("fff1c8"))
	add_species_bloom("falcon", Vector3(428, 0, -539), Color("81d5f7"))
	add_species_bloom("eagle", Vector3(-92, 0, -708), Color("ff9b42"))
	add_species_bloom("swift", Vector3(690, 0, -129), Color("b9ccef"))
	add_species_bloom("dove", Vector3(-708, 0, 87), Color("fff8ea"))
	add_species_bloom("magpie", Vector3(-720, 0, 680), Color("90e8cc"))
	add_species_bloom("oriole", Vector3(716, 0, 685), Color("ffbd27"))
	add_species_bloom("kestrel", Vector3(-137, 0, 597), Color("f0ae89"))
	add_species_bloom("harrier", Vector3(738, 0, -709), Color("d2e8ff"))
	for center in RINGS:
		var ring := TorusMesh.new()
		ring.inner_radius = 2.02
		ring.outer_radius = 2.16
		ring.rings = 32
		ring.ring_segments = 8
		var marker := Model.piece(self, ring, center, Color("ffe2a0"))
		marker.rotation.x = PI / 2.0
		var glow := marker.material_override as StandardMaterial3D
		glow.emission_enabled = true
		glow.emission = Color("ffba51")
		glow.emission_energy_multiplier = 0.55
		waymarks.append(marker)
	for i in range(9):
		var p := Vector3(-7.6 + i * 0.9, 0.3, -73.5 + sin(i) * 2.5)
		Model.ellipsoid(self, p, Vector3(2.3, 0.95, 2.2), Color("95ad59") if i % 2 else Color("557b3c"))

func make_sky() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	var env := world.environment
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky_environment = env
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sun_angle_max = 0.0
	sky_material.sky_top_color = Color("4f91bd")
	sky_material.sky_horizon_color = Color("e4efd6")
	sky_material.ground_horizon_color = Color("c7dfb4")
	sky_material.ground_bottom_color = Color("56774c")
	env.sky.sky_material = sky_material
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e5f2ff")
	env.ambient_light_energy = 0.48
	env.fog_enabled = true
	env.fog_light_color = Color("b4d6bf")
	env.fog_density = 0.0048
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, -36, 0)
	sun.light_color = Color("fff0d3")
	sun.light_energy = 0.92
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110
	add_child(sun)
	var sphere := SphereMesh.new()
	sphere.radius = 6.0
	sphere.height = 12.0
	sun_disc = MeshInstance3D.new()
	sun_disc.mesh = sphere
	sun_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.disable_fog = true
	surface.albedo_color = Color("ffe5a0")
	sun_disc.material_override = surface
	add_child(sun_disc)
	for i in range(28):
		var spot := Vector3(rng.randf_range(-265, 265), rng.randf_range(37, 58), rng.randf_range(-305, 65))
		for l in range(3):
			var cloud := Model.ellipsoid(self, spot + Vector3(l * 9, sin(l) * 1.6, 0), Vector3(19 + l * 5, 4.5 + l * 0.8, 8.5), Color("f5f4df"))
			cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func update_daylight(time: float, delta: float, viewpoint := Vector3.ZERO) -> void:
	sun_disc.position = viewpoint + sun_direction * 380.0
	sky_clock -= delta
	if sky_clock > 0.0:
		return
	sky_clock = 0.18
	var orbit := fposmod(time / 480.0 + 0.235, 1.0) * TAU
	var height := sin(orbit)
	night = height < -0.10
	var daylight := smoothstep(-0.20, 0.32, height)
	var twilight := (1.0 - smoothstep(0.0, 0.45, absf(height))) * 0.74
	sun_direction = Vector3(cos(orbit) * 0.87, height, -0.49).normalized()
	sun.look_at(sun.position - sun_direction)
	sun_disc.position = viewpoint + sun_direction * 380.0
	sun_disc.visible = height > -0.012
	sun.light_energy = 1.03 * smoothstep(0.0, 0.39, height)
	sun.light_color = Color("fff2d8").lerp(Color("ffc287"), twilight)
	sky_material.sky_top_color = Color("152342").lerp(Color("4f91bd"), daylight)
	sky_material.sky_horizon_color = Color("414e68").lerp(Color("e4efd6"), daylight).lerp(Color("e6a17d"), twilight)
	sky_material.ground_horizon_color = sky_material.sky_horizon_color
	sky_material.ground_bottom_color = Color("151e2c").lerp(Color("56774c"), daylight)
	sky_environment.fog_light_color = Color("313e58").lerp(Color("b4d6bf"), daylight)
	sky_environment.ambient_light_color = Color("9cb8ec").lerp(Color("e5f2ff"), daylight)
	sky_environment.ambient_light_energy = lerpf(0.32, 0.51, daylight)

func river_center(z: float) -> float:
	var bends := smoothstep(173.0, 325.0, absf(z))
	return 31.0 + 5.0 * sin(z * 0.046) + bends * (44.0 * sin(z * 0.009) + 23.0 * sin(z * 0.017))

func shore_gap(at: Vector3) -> float:
	var gap := absf(at.x - river_center(at.z)) - 4.0
	for pond in PONDS:
		gap = minf(gap, Vector2(at.x - pond.x, at.z - pond.y).length() - pond.z)
	return gap

func water_at(at: Vector3) -> bool:
	return shore_gap(at) <= -0.08

func current_at(at: Vector3) -> Vector3:
	if absf(at.x - river_center(at.z)) >= 4.0:
		return Vector3.ZERO
	var downstream := river_center(at.z - 2.0) - river_center(at.z)
	return Vector3(downstream, 0, -2.0).normalized() * (1.44 + 0.32 * sin(at.z * 0.078))

func bank_point(at: Vector3, margin := 1.1) -> Vector3:
	for pond in PONDS:
		var offset := Vector2(at.x - pond.x, at.z - pond.y)
		if offset.length() < pond.z + 0.6:
			var normal := offset.normalized() if offset.length_squared() > 0.01 else Vector2.RIGHT
			return Vector3(pond.x + normal.x * (pond.z + margin), at.y, pond.y + normal.y * (pond.z + margin))
	var center := river_center(at.z)
	var side := -1.0 if at.x < center else 1.0
	return Vector3(center + side * (4.0 + margin), at.y, at.z)

func ground_at(at: Vector3) -> float:
	return terrain.height_at(at.x, at.z) + 0.37

func trunks_near(at: Vector3) -> PackedVector3Array:
	var nearby := PackedVector3Array(trunks)
	nearby.append_array(terrain.nearby(at, "trunks"))
	return nearby

func make_river() -> void:
	for strip_i in range(2):
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		var half_width := 4.12 if strip_i else 5.1
		var y := -0.025 if strip_i else -2.95
		for i in range(346):
			var z := 1038.0 - i * 6.0
			var a := Vector3(river_center(z) - half_width, y, z)
			var b := Vector3(river_center(z) + half_width, y, z)
			var c := Vector3(river_center(z - 6.0) - half_width, y, z - 6.0)
			var d := Vector3(river_center(z - 6.0) + half_width, y, z - 6.0)
			for vertex in [a, c, b, b, c, d]:
				var shore: float = (vertex.x - river_center(vertex.z)) / (2.0 * half_width) + 0.5
				mesh.set_uv(Vector2(shore, i / 346.0))
				mesh.set_normal(Vector3.UP)
				mesh.add_vertex(vertex)
		var river := Model.piece(self, mesh.commit(), Vector3.ZERO, Color("446956"))
		if strip_i:
			var surface := ShaderMaterial.new()
			surface.shader = RiverShader
			river.material_override = surface
		else:
			(river.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func make_pond(pond: Vector3) -> void:
	for layer in range(2):
		var fan := SurfaceTool.new()
		fan.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(54):
			var a := TAU * i / 54.0
			var b := TAU * (i + 1) / 54.0
			var rim := pond.z + (0.27 if layer else 0.38)
			var points := [Vector3(0, -0.025 if layer else -3.0, 0), Vector3(cos(a) * rim, -0.025 if layer else -0.14, sin(a) * rim), Vector3(cos(b) * rim, -0.025 if layer else -0.14, sin(b) * rim)]
			for vertex in points:
				fan.set_uv(Vector2(vertex.x, vertex.z) / (2.0 * rim) + Vector2.ONE * 0.5)
				fan.set_normal(Vector3.UP)
				fan.add_vertex(vertex)
		var patch := Model.piece(self, fan.commit(), Vector3(pond.x, 0, pond.y), Color("4f6552"))
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if layer:
			var calm := ShaderMaterial.new()
			calm.shader = RiverShader
			calm.set_shader_parameter("pond", true)
			patch.material_override = calm
		else:
			(patch.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED

func make_trees() -> void:
	var bark := CylinderMesh.new()
	bark.top_radius = 0.29
	bark.bottom_radius = 0.58
	bark.radial_segments = 6
	bark.rings = 1
	bark.height = 1.0
	var foliage := CylinderMesh.new()
	foliage.top_radius = 0.04
	foliage.bottom_radius = 1.0
	foliage.radial_segments = 6
	foliage.rings = 1
	foliage.height = 1.0
	var stems: Array[Transform3D] = []
	var crowns: Array = [[], [], []]
	for i in range(780):
		var x := rng.randf_range(-171, 171)
		var z := rng.randf_range(-240, 48)
		if shore_gap(Vector3(x, 0, z)) < 3.5 or (absf(x) < 11.5 and z > -53) or (absf(x + 1) < 9 and z < -53 and z > -84):
			continue
		if Vector2(x, z).distance_to(Vector2(BLOOM.x, BLOOM.z)) < 6 or Vector2(x, z).distance_to(Vector2(NEW_NEST.x, NEW_NEST.z)) < 6:
			continue
		var h := rng.randf_range(5.3, 15.9)
		var w := rng.randf_range(1.4, 3.35)
		stems.append(transform_at(Vector3(x, h * 0.30, z), Vector3(1, h * 0.62, 1)))
		if absf(x) < 90 and z > -165:
			trunks.append(Vector3(x, h * 0.62, z))
		for l in range(3):
			var spread := w * (1.17 - l * 0.21)
			crowns[(i + l) % 3].append(transform_at(Vector3(x, h * (0.53 + l * 0.17), z), Vector3(spread, h * 0.56, spread)))
	batch(bark, stems, Color("665244"))
	var palette := [Color("254f45"), Color("366455"), Color("4d7758")]
	for group in range(3):
		batch(foliage, crowns[group], palette[group], 0.17)

func make_meadow() -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 5
	mesh.rings = 3
	var grass: Array[Transform3D] = []
	var clover: Array[Transform3D] = []
	for i in range(1800):
		var p := Vector3(rng.randf_range(-62, 65), 0, rng.randf_range(-150, 30))
		if shore_gap(p) < 1.8:
			continue
		if i % 6:
			grass.append(transform_at(p, Vector3(rng.randf_range(0.22, 0.7), rng.randf_range(0.39, 0.91), 0.27)))
		else:
			clover.append(transform_at(p + Vector3.UP * 0.08, Vector3(0.43, 0.27, 0.35)))
	batch(mesh, grass, Color("5f8149"), 0.24)
	batch(mesh, clover, Color("b6bd64"))
	for i in range(11):
		Model.ellipsoid(self, Vector3(10 + sin(i * 2.0) * 10, 0.07, 12 - i * 14), Vector3(1.9, 1.1, 1.5), Color("9a9e83"))

func make_branching_trees() -> void:
	var landmarks := [Vector3(-9, 0, 4), Vector3(10, 0, -14), Vector3(-12, 0, -29), Vector3(14, 0, -52), Vector3(-13, 0, -74), Vector3(17, 0, -96), Vector3(41, 0, -115), Vector3(-26, 0, -118), Vector3(48, 0, -149)]
	for i in range(landmarks.size()):
		var base: Vector3 = landmarks[i]
		var height := 9.3 + (i % 3) * 2.4
		stick(base, base + Vector3(0, height, 0), 0.80, 0.32)
		trunks.append(Vector3(base.x, height, base.z))
		for j in range(5):
			var yaw := i * 1.8 + j * 2.399
			var heading := Vector3(cos(yaw), 0, sin(yaw))
			var start := base + Vector3.UP * (3.0 + j * height * 0.133)
			var fork := start + heading * (2.6 + j * 0.19) + Vector3.UP * 0.25
			var tip := fork + heading * 2.1 + Vector3.UP * (0.85 + j * 0.19)
			stick(start, fork, 0.33 - j * 0.023, 0.19)
			stick(fork, tip, 0.19, 0.035)
			stick(fork - heading * 0.72, fork + heading.rotated(Vector3.UP, 0.8) * 1.45 + Vector3.UP * 0.9, 0.15, 0.035)
			for sample in range(2, 6):
				perches.append(start.lerp(fork, sample / 5.0) + Vector3.UP * 0.30)
			for sample in range(1, 5):
				perches.append(fork.lerp(tip, sample / 5.0) + Vector3.UP * 0.19)
			var leaves := Model.ellipsoid(self, tip + Vector3.UP * 1.2, Vector3(4.8, 2.8, 4.1), Color("4e7b4b") if j % 2 else Color("3d6544"))
			leaves.rotation.y = yaw

func stick(from: Vector3, to: Vector3, root_radius: float, tip_radius: float, parent: Node3D = null) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = tip_radius
	trunk.bottom_radius = root_radius
	trunk.height = from.distance_to(to)
	trunk.radial_segments = 7
	var mesh := Model.piece(self if parent == null else parent, trunk, (from + to) * 0.5, Color("685442"))
	mesh.quaternion = Quaternion(Vector3.UP, (to - from).normalized())

func branches_near(at: Vector3) -> PackedVector3Array:
	var sites := PackedVector3Array(perches)
	sites.append_array(terrain.nearby(at, "perches"))
	return sites

func branch_at(at: Vector3, tolerance := 0.6) -> Vector3:
	var nearest := Vector3.INF
	var distance := tolerance
	for perch in branches_near(at):
		if at.y < perch.y - 0.11:
			continue
		var gap := at.distance_to(perch)
		if gap < distance:
			nearest = perch
			distance = gap
	return nearest

func transform_at(at: Vector3, size: Vector3) -> Transform3D:
	var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled_local(size)
	return Transform3D(basis, at)

func batch(mesh: Mesh, transforms: Array, color: Color, wind := 0.0, parent: Node3D = null) -> void:
	if transforms.is_empty():
		return
	var instance := MultiMeshInstance3D.new()
	var batch_mesh := MultiMesh.new()
	batch_mesh.transform_format = MultiMesh.TRANSFORM_3D
	batch_mesh.mesh = mesh
	batch_mesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		batch_mesh.set_instance_transform(i, transforms[i])
	instance.multimesh = batch_mesh
	if wind > 0.0:
		var material := ShaderMaterial.new()
		material.shader = CanopyShader
		material.set_shader_parameter("leaf_tint", color)
		material.set_shader_parameter("wind_strength", wind)
		instance.material_override = material
	else:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 1.0
		instance.material_override = material
	(self if parent == null else parent).add_child(instance)

func make_nest(at: Vector3) -> void:
	var nest := Node3D.new()
	add_child(nest)
	nest.position = at
	Model.ellipsoid(nest, Vector3(0, -at.y * 0.53, 0), Vector3(1.9, at.y * 1.11, 1.65), Color("655348"))
	Model.ellipsoid(nest, Vector3(0, -0.19, 0), Vector3(2.4, 0.50, 2.24), Color("94754c"))
	for i in range(18):
		var angle := TAU * i / 18.0
		var stick := Model.ellipsoid(nest, Vector3(cos(angle), 0.05 + sin(i * 2.0) * 0.085, sin(angle)), Vector3(0.77, 0.18, 0.19), Color("b78b56") if i % 2 else Color("765141"))
		stick.rotation.y = -angle - PI / 2.0 - sin(i) * 0.2
	nests.append(nest)
	if at == NEW_NEST:
		Model.ellipsoid(nest, Vector3(0, 0.16, 0), Vector3(0.48, 0.68, 0.48), Color("ecf4dc"))

func make_flower() -> void:
	flower = blossom(BLOOM, Color("f7a7f2"))
	flower.hide()

func add_species_bloom(species: String, at: Vector3, color: Color) -> void:
	at.y = ground_at(at) + 1.5
	var plant := blossom(at, color)
	plant.hide()
	evolution_blooms[species] = plant

func blossom(at: Vector3, color: Color) -> Node3D:
	var plant := Node3D.new()
	add_child(plant)
	plant.position = at
	Model.ellipsoid(plant, Vector3(0, -0.9, 0), Vector3(0.22, 1.9, 0.22), Color("65bc67"))
	for i in range(7):
		var angle := i * TAU / 7.0
		var petal := Model.ellipsoid(plant, Vector3(cos(angle), 0.13, sin(angle)) * 0.63, Vector3(0.92, 0.25, 0.57), color)
		petal.rotation.y = -angle
		var material := petal.material_override as StandardMaterial3D
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.05
	Model.ellipsoid(plant, Vector3(0, 0.12, 0), Vector3(0.7, 0.29, 0.7), Color("ffe7a2"))
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.54
	shaft.bottom_radius = 1.1
	shaft.height = 27.0
	shaft.radial_segments = 16
	var glow := Model.piece(plant, shaft, Vector3(0, 13.4, 0), color)
	var beam := ShaderMaterial.new()
	beam.shader = preload("res://bloom_signal.gdshader")
	beam.set_shader_parameter("tint", color)
	glow.material_override = beam
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(8):
		var swirl := i * 2.399
		var light := Model.ellipsoid(plant, Vector3(cos(swirl), 1.5 + i * 1.72, sin(swirl)), Vector3.ONE * (0.17 + (i % 2) * 0.13), color)
		var gem := light.material_override as StandardMaterial3D
		gem.emission_enabled = true
		gem.emission = color
		gem.emission_energy_multiplier = 1.4
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = 2.0
	lamp.omni_range = 10
	plant.add_child(lamp)
	return plant
