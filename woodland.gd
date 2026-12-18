extends Node3D

const Model = preload("res://bird.gd")
var water_surfaces: Array[ShaderMaterial] = []
const RiverShader = preload("res://river.gdshader")
const Vegetation = preload("res://vegetation.gd")
const Terrain = preload("res://terrain_stream.gd")
const HOME := Vector3(0, 2.3, 11)
const COVER := Vector3(-4, 2.3, -73)
const BLOOM := Vector3(29.5, 1.4, -105)
const NEW_NEST := Vector3(42, 2.1, -119)
const RINGS := [Vector3(0, 4, -6), Vector3(6, 6.1, -21), Vector3(-3, 6.5, -38)]
const VALLEY_PONDS := [Vector3(-30, -31, 10.0), Vector3(73, -131, 17.5), Vector3(-229, 34, 22.0), Vector3(254, -293, 26.0)]

const LAKES := [VALLEY_PONDS,
	[Vector3(-320, 196, 24), Vector3(86, -242, 38), Vector3(183, 334, 13), Vector3(-400, -334, 19)],
	[Vector3(-85, -125, 44), Vector3(-352, 39, 17), Vector3(343, -182, 29), Vector3(48, 377, 36)]]
var PONDS: Array:
	get: return LAKES[region_index]
var home := HOME
var river_nest := NEW_NEST
var river_bloom := BLOOM
var rng := RandomNumberGenerator.new()
var region_index := 0
var flower: Node3D
var evolution_blooms := {}
var nests: Array[Node3D] = []
var waymarks: Array[Node3D] = []
var foliage := Vegetation.new()
var trunks: Array[Vector3] = []
var trunk_cells := {}
var branch_cells := {}

func index_points(points: Array[Vector3], cells: Dictionary) -> void:
	for point in points:
		var key := Vector2i(floori(point.x/48), floori(point.z/48))
		if not cells.has(key):
			cells[key] = PackedVector3Array()
		cells[key].append(point)

func local_points(at: Vector3, cells: Dictionary) -> PackedVector3Array:
	var result := PackedVector3Array()
	var key := Vector2i(floori(at.x/48), floori(at.z/48))
	for x in range(key.x - 1, key.x + 2):
		for z in range(key.y - 1, key.y + 2):
			var cell := Vector2i(x,z)
			if cells.has(cell):
				result.append_array(cells[cell])
	return result
var perches: Array[Vector3] = []
var terrain: Node3D
var night := false
var sun: DirectionalLight3D
var atmosphere: Sky3D
var sun_direction := Vector3(0.0, 0.8, -0.6)
var sky_environment: Environment
var sky_day := 0
var sky_clock := 0.0

func build(arrival := HOME) -> void:
	rng.seed = 73045 + 177 * region_index
	make_sky()
	terrain = Terrain.new()
	add_child(terrain)
	if region_index == 1:
		home = Vector3(-286,0,155)
		river_nest = bank_point(Vector3(-280,0,95), 6.0)
		river_bloom = bank_point(Vector3(0,0,77), 3.0)
	elif region_index == 2:
		home = Vector3(315,0,-225)
		river_nest = bank_point(Vector3(340,0,-90), 7.0)
		river_bloom = bank_point(Vector3(-150,0,-68), 4.0)
	terrain.start(self, arrival)
	if region_index != 0:
		home.y = ground_at(home) + 2.6
		river_nest.y = ground_at(river_nest) + 1.8
		river_bloom.y = ground_at(river_bloom) + 1.0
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
	terrain.warm_up()
	make_river()
	for pond in PONDS:
		make_pond(pond)
	make_branching_trees()
	if region_index == 0:
		make_trees()
		make_meadow()
	index_points(trunks, trunk_cells)
	index_points(perches, branch_cells)
	make_nest(home)
	make_nest(river_nest)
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
		marker.visible = region_index == 0

func make_sky() -> void:
	atmosphere = Sky3D.new()
	atmosphere.name = "ValleySky"
	add_child(atmosphere)
	# One clock drives the sun, roosts, predators and weather, including after pause.
	atmosphere.game_time_enabled = false
	atmosphere.tod.latitude = deg_to_rad(32.0)
	atmosphere.tod.longitude = 0.0
	atmosphere.tod.utc = 0.0
	atmosphere.tod.year = 2025
	atmosphere.tod.month = 3
	atmosphere.tod.day = 14
	atmosphere.fog_enabled = false
	atmosphere.sky_contribution = 0.75
	atmosphere.night_sky_contribution = 0.32
	atmosphere.moon_energy = 0.29
	atmosphere.sky.sun_disk_size = 0.021
	atmosphere.sky.moon_size = 0.043
	atmosphere.sky.sun_light_color = Color("fff3da")
	atmosphere.sky.atm_night_tint = Color("344e72")
	atmosphere.sky.ground_color = [Color("6c8482"), Color("7892ac"), Color("bc9e65")][region_index]
	atmosphere.sky.cirrus_size = 0.84
	atmosphere.sky.cirrus_intensity = 1.25
	atmosphere.sky.cumulus_size = 0.64
	atmosphere.sky.cumulus_coverage = 0.52
	atmosphere.sky.cumulus_visible = not OS.has_feature("mobile")
	sun = atmosphere.sun
	sun.directional_shadow_max_distance = 57
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	atmosphere.moon.shadow_enabled = false
	atmosphere.moon.directional_shadow_max_distance = 60
	sky_environment = atmosphere.environment
	sky_environment.sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky_environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky_environment.fog_enabled = true
	sky_environment.fog_sky_affect = 0.035
	sky_environment.fog_density = 0.0068
	sky_environment.fog_light_color = Color("b8d2df")
	sky_environment.fog_aerial_perspective = 0.62
	update_daylight(0.0, 1.0)

func update_daylight(time: float, delta: float, _viewpoint := Vector3.ZERO) -> void:
	sky_clock -= delta
	if sky_clock > 0.0:
		return
	sky_clock = 0.18
	# Start shortly before midday. Advance the lunar calendar only at midnight.
	var hours := time * (24.0 / 480.0) + 11.64
	var day := floori(hours / 24.0)
	if day != sky_day:
		atmosphere.tod.day += day - sky_day
		sky_day = day
	atmosphere.current_time = fposmod(hours, 24.0)
	sun_direction = sun.basis.z
	night = sun_direction.y < -0.10
	var daylight := smoothstep(-0.2, 0.32, sun_direction.y)
	var dusk := 1.0 - smoothstep(0.0, 0.34, absf(sun_direction.y))
	var mist: Color = [Color("b8d2df"), Color("b4cdea"), Color("f2dcb0")][region_index]
	var haze := Color("34465f").lerp(mist, daylight)
	sky_environment.fog_light_color = haze.lerp(Color("efb88a"), dusk * 0.54)
	sky_environment.ambient_light_energy = lerpf(0.60, 0.90, daylight)
	sky_environment.ambient_light_color = Color("809dc8").lerp(Color("dfecff"), daylight)

func river_center(z: float) -> float:
	if region_index == 1:
		return -155.0 + 88.0 * sin(z * 0.008) + 13.0 * sin(z * 0.032)
	if region_index == 2:
		return 148.0 + 116.0 * sin(z * 0.006 + 1.4) - 35.0 * sin(z * 0.016)
	var bends := smoothstep(173.0, 325.0, absf(z))
	return 31.0 + 5.0 * sin(z * 0.046) + bends * (44.0 * sin(z * 0.009) + 23.0 * sin(z * 0.017))

func shore_gap(at: Vector3) -> float:
	var gap := absf(at.x - river_center(at.z)) - 4.0
	for pond in PONDS:
		gap = minf(gap, Vector2(at.x - pond.x, at.z - pond.y).length() - pond.z)
	return gap

func water_at(at: Vector3) -> bool:
	return shore_gap(at) <= -0.08

func bed_height(at: Vector3) -> float:
	for pond in PONDS:
		var radius := Vector2(at.x - pond.x, at.z - pond.y).length()
		if radius <= pond.z:
			return lerpf(-3.0, -0.14, radius / (pond.z + 0.38))
	return -2.95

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
	var nearby := local_points(at, trunk_cells)
	nearby.append_array(terrain.nearby(at, "trunks"))
	return nearby

func update_water(rain: float, wind: Vector3) -> void:
	for surface in water_surfaces:
		surface.set_shader_parameter("rainfall", rain)
		surface.set_shader_parameter("breeze", Vector2(wind.x, wind.z))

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
			water_surfaces.append(surface)
		else:
			(river.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var local := RandomNumberGenerator.new()
	local.seed = 972
	for section in range(-16, 16):
		var center := Vector3(river_center(section * 64 + 32), 0, section * 64 + 32)
		var reeds := preload("res://botany.gd").new()
		for clump in range(11):
			var z := section * 64.0 + local.randf_range(0, 64)
			var side := -1.0 if clump % 2 == 0 else 1.0
			var root := Vector3(river_center(z) + side * 4.26, 0, z)
			root.y = ground_at(root) - 0.41
			reeds.rushes(root - center, local)
		reeds.attach(self, 85.0).position = center

func make_pond(pond: Vector3) -> void:
	var local := RandomNumberGenerator.new()
	local.seed = hash(pond)
	var reeds := preload("res://botany.gd").new()
	var center := Vector3(pond.x, 0, pond.y)
	for i in range(20):
		var angle := local.randf_range(0, TAU)
		var root := Vector3(cos(angle), 0, sin(angle)) * (pond.z + 0.28)
		root.y = ground_at(center + root) - 0.41
		reeds.rushes(root, local)
	reeds.attach(self, 85.0).position = center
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
			water_surfaces.append(calm)
		else:
			(patch.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED

func blocks_landing(point: Vector3) -> bool:
	for site in perches:
		if absf(site.x - point.x) < 1.3 and absf(site.z - point.z) < 1.3:
			return true
	return false

func make_trees() -> void:
	var stems: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	var leaves: Array[Transform3D] = []
	for i in range(530):
		var point := Vector3(rng.randf_range(-171, 171), 0, rng.randf_range(-240, 48))
		if shore_gap(point) < 3.5 or (absf(point.x) < 11.5 and point.z > -53) or (absf(point.x + 1) < 9 and point.z < -53 and point.z > -84):
			continue
		if near_bloom(point, 4.5) or point.distance_to(NEW_NEST) < 6 or blocks_landing(point):
			continue
		point.y = terrain.height_at(point.x, point.z)
		var h := rng.randf_range(5.3, 15.9)
		var w := rng.randf_range(1.7, 3.4)
		var radius := 0.7 + h * 0.025
		stems.append(transform_at(point + Vector3.UP * (h * 0.32 - 0.14), Vector3(radius, h * 0.64 + 0.28, radius)))
		trunks.append(point + Vector3.UP * h * 0.64)
		if i % 5 == 0 or shore_gap(point) < 10.0:
			for lobe in range(3):
				var heading := Vector3.FORWARD.rotated(Vector3.UP, lobe * 2.399 + point.x)
				var at := point + heading * w * 0.54 + Vector3.UP * h * (0.62 + lobe * 0.06)
				leaves.append(transform_at(at, Vector3(w * 1.5, h * 0.51, w * 1.6)))
		else:
			for tier in range(4):
				var span := w * (1.19 - tier * 0.205)
				var at := point + Vector3.UP * h * (0.44 + tier * 0.126)
				crowns.append(transform_at(at, Vector3(span, h * 0.42, span)))
	batch(terrain.bark, stems, Color("665244"))
	batch(foliage.conifer, crowns, Color("38644c"), 0.17)
	batch(foliage.broadleaf, leaves, Color("6d8f46"), 0.14)

func make_meadow() -> void:
	# The fern thicket provides cover on the introductory hawk route.
	var thicket: Array[Transform3D] = []
	for i in range(64):
		var at := COVER + Vector3(rng.randf_range(-4.0, 4.0), 0, rng.randf_range(-2.2, 2.2))
		at.y = terrain.height_at(at.x, at.z)
		thicket.append(transform_at(at, Vector3(1.3, rng.randf_range(1.4, 2.1), 1.3)))
	batch(foliage.fern, thicket, Color("809d46"), 0.12)

func scatter_understory(tile: Node3D, key: Vector2i) -> void:
	var local := RandomNumberGenerator.new()
	local.seed = hash(Vector3i(key.x, key.y, Terrain.SEED + 26 + region_index * 331))
	var grass: Array[Transform3D] = []
	var fronds: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []
	var corner := Vector2(key) * Terrain.TILE
	var patches: int = [98, 70, 84][region_index]
	for i in range(patches):
		var center := corner + Vector2(local.randf(), local.randf()) * Terrain.TILE
		var anchor := Vector3(center.x, 0, center.y)
		if near_bloom(anchor, 5.6):
			continue
		var shore := shore_gap(anchor)
		var is_rock := i % (4 if region_index == 1 else 11) == 0
		var is_fern := not is_rock and ((region_index != 2 and i % 5 == 0) or shore < 8.0)
		var count := 4 if is_rock or is_fern else 11
		for j in range(count):
			var yaw := TAU * local.randf()
			var spread := local.randf_range(0.0, 1.7 if is_rock or is_fern else 3.4)
			var point := Vector3(center.x + cos(yaw) * spread, 0, center.y + sin(yaw) * spread)
			if shore_gap(point) < 1.4:
				continue
			point.y = terrain.height_at(point.x, point.z)
			var scale_factor := local.randf_range(0.79, 1.55)
			var shape := Basis(Vector3.UP, yaw)
			if is_rock:
				shape = shape.scaled_local(Vector3(0.56, 0.29, 0.37) * scale_factor)
				rocks.append(Transform3D(shape, point))
			elif is_fern:
				fronds.append(Transform3D(shape.scaled_local(Vector3.ONE * scale_factor), point))
			else:
				grass.append(Transform3D(shape.scaled_local(Vector3(1.52, 1.06, 1.52) * scale_factor), point))
	var tuft_color: Color = [Color("8e9d52"), Color("748369"), Color("d8ac4f")][region_index]
	batch(foliage.tuft, grass, tuft_color, 0.08, tile)
	batch(foliage.fern, fronds, Color("628636"), 0.11, tile)
	batch(foliage.stone, rocks, Color("858376"), 0.0, tile)

func make_branching_trees() -> void:
	var crowns: Array[Transform3D] = []
	var landmarks := [Vector3(-9, 0, 4), Vector3(10, 0, -14), Vector3(-12, 0, -29), Vector3(14, 0, -52), Vector3(-13, 0, -74), Vector3(17, 0, -96), Vector3(41, 0, -115), Vector3(-26, 0, -118), Vector3(48, 0, -149)]
	if region_index != 0:
		landmarks = [home + Vector3(9,0,6), home + Vector3(-11,0,4), river_nest + Vector3(0,0,13), home + Vector3(22,0,-20)]
	for i in range(landmarks.size()):
		var base: Vector3 = landmarks[i]
		base.y = terrain.height_at(base.x, base.z)
		var height := 9.3 + (i % 3) * 2.4
		stick(base, base + Vector3(0, height, 0), 0.80, 0.32)
		trunks.append(Vector3(base.x, base.y + height, base.z))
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
			crowns.append(transform_at(tip + Vector3.UP * 0.45, Vector3(3.8, 2.7, 3.8)))
		crowns.append(transform_at(base + Vector3.UP * height, Vector3(4.1, 3.1, 4.3)))
	batch(foliage.broadleaf, crowns, Color("648a41"), 0.14)

func stick(from: Vector3, to: Vector3, root_radius: float, tip_radius: float, parent: Node3D = null) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = tip_radius
	trunk.bottom_radius = root_radius
	trunk.height = from.distance_to(to)
	trunk.radial_segments = 6
	trunk.rings = 1
	var mesh := Model.piece(self if parent == null else parent, trunk, (from + to) * 0.5, Color("685442"))
	mesh.visibility_range_end = 105.0
	mesh.material_override = foliage.bark
	mesh.quaternion = Quaternion(Vector3.UP, (to - from).normalized())

func branches_near(at: Vector3) -> PackedVector3Array:
	var sites := local_points(at, branch_cells)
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
	if parent == null and transforms.size() > 200:
		var chunks := {}
		for transform: Transform3D in transforms:
			var key := Vector2i(floori(transform.origin.x / 66), floori(transform.origin.z / 66))
			if not chunks.has(key):
				chunks[key] = []
			chunks[key].append(transform)
		for group in chunks.values():
			batch(mesh, group, color, wind, self)
		return
	var instance := MultiMeshInstance3D.new()
	var batch_mesh := MultiMesh.new()
	batch_mesh.transform_format = MultiMesh.TRANSFORM_3D
	if mesh == terrain.pine:
		mesh = foliage.conifer
	elif mesh == terrain.broadleaf:
		mesh = foliage.broadleaf
	batch_mesh.mesh = mesh
	if (mesh == foliage.conifer or mesh == foliage.broadleaf) and (parent == null or parent == self or parent.get_meta("detail", false)):
		foliage.add_sprays(self if parent == null else parent, transforms, mesh == foliage.conifer)
	batch_mesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		batch_mesh.set_instance_transform(i, transforms[i])
	instance.multimesh = batch_mesh
	instance.visibility_range_end = 230.0
	if mesh == foliage.tuft or mesh == foliage.fern or mesh == foliage.stone:
		instance.visibility_range_end = 104.0
		instance.visibility_range_end_margin = 8.0
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.material_override = foliage.bark if mesh == terrain.bark else foliage.material_for(color, wind)
	(self if parent == null else parent).add_child(instance)

func make_nest(at: Vector3) -> void:
	var nest := Node3D.new()
	add_child(nest)
	nest.position = at
	var support := at.y - ground_at(at) + 0.65
	Model.ellipsoid(nest, Vector3(0, -support * 0.5, 0), Vector3(1.9, support, 1.65), Color("655348"))
	Model.ellipsoid(nest, Vector3(0, -0.19, 0), Vector3(2.4, 0.50, 2.24), Color("94754c"))
	for i in range(18):
		var angle := TAU * i / 18.0
		var stick := Model.ellipsoid(nest, Vector3(cos(angle), 0.05 + sin(i * 2.0) * 0.085, sin(angle)), Vector3(0.77, 0.18, 0.19), Color("b78b56") if i % 2 else Color("765141"))
		stick.rotation.y = -angle - PI / 2.0 - sin(i) * 0.2
	nests.append(nest)
	if at == river_nest:
		Model.ellipsoid(nest, Vector3(0, 0.16, 0), Vector3(0.48, 0.68, 0.48), Color("ecf4dc"))

func near_bloom(at: Vector3, radius: float) -> bool:
	var origin := Vector2(at.x, at.z)
	if origin.distance_squared_to(Vector2(river_bloom.x, river_bloom.z)) < radius * radius:
		return true
	for plant: Node3D in evolution_blooms.values():
		if absf(plant.position.x - at.x) < radius and absf(plant.position.z - at.z) < radius:
			return true
	return false

func make_flower() -> void:
	flower = blossom(river_bloom, Color("f7a7f2"))
	flower.hide()

func add_species_bloom(species: String, at: Vector3, color: Color) -> void:
	# Find a level patch near each landmark, favouring high ground for soaring birds.
	if region_index == 1:
		at = Vector3(-at.z, 0, at.x)
	elif region_index == 2:
		at = Vector3(at.z, 0, -at.x)
	at *= 0.74
	var best := INF
	var origin := at
	for i in range(33):
		var angle := i * 2.39996
		var point := origin + Vector3(cos(angle), 0, sin(angle)) * sqrt(i) * 4.0
		if shore_gap(point) < 3.0:
			continue
		var slope := absf(ground_at(point + Vector3.RIGHT) - ground_at(point - Vector3.RIGHT))
		slope += absf(ground_at(point + Vector3.BACK) - ground_at(point - Vector3.BACK))
		var cost := slope + origin.distance_to(point) * 0.014
		if species in ["falcon", "eagle", "swift", "raven"]:
			cost -= ground_at(point) * 0.11
		if cost < best:
			best = cost
			at = point
	if best == INF:
		at = bank_point(origin, 4.0)
	at.y = ground_at(at) + 0.95
	var plant := blossom(at, color)
	plant.hide()
	evolution_blooms[species] = plant

func blossom(at: Vector3, color: Color) -> Node3D:
	var plant := Node3D.new()
	add_child(plant)
	plant.position = at
	var botany := preload("res://botany.gd").new()
	var height := at.y - ground_at(at) + 0.37
	botany.flower(Vector3.DOWN * height, height, 0.58, color, at.x * 0.17)
	for i in range(9):
		var angle := i * 2.4
		var offset := Vector3(cos(angle), 0, sin(angle)) * (0.51 + i * 0.145)
		offset.y = ground_at(at + offset) - 0.39 - at.y
		botany.flower(offset, 0.38 + 0.3 * absf(sin(angle)), 0.12 + 0.013 * i, color.lightened(0.22), angle)
	botany.attach(plant, 135.0)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.54
	shaft.bottom_radius = 1.1
	shaft.height = 27.0
	shaft.cap_top = false
	shaft.cap_bottom = false
	shaft.radial_segments = 10
	shaft.rings = 1
	var glow := Model.piece(plant, shaft, Vector3(0, 13.4, 0), color)
	var beam := ShaderMaterial.new()
	beam.shader = preload("res://bloom_signal.gdshader")
	beam.set_shader_parameter("tint", color)
	glow.material_override = beam
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.visibility_range_begin = 12.0
	glow.visibility_range_begin_margin = 3.0
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = 0.68
	lamp.omni_range = 3.5
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 14.0
	lamp.distance_fade_length = 6.0
	plant.add_child(lamp)
	return plant
