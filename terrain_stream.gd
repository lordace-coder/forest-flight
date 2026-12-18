extends Node3D

const Habitats = preload("res://habitats.gd")
const TILE := 112.0
const Valley = preload("res://valley.tscn")
const REGION_PATHS := ["res://valley", "res://peaks", "res://plains"]
const RADIUS := 1
const DISTANT_RADIUS := 2
const SEED := 148921
const BOUNDS := 640.0

var world: Node3D
var active := {}
var wanted: Array[Vector2i] = []
var center := Vector2i(9999, 9999)
var valley: Terrain3D
var meadow: Node3D
var pine: CylinderMesh
var bark: CylinderMesh
var broadleaf: SphereMesh

func start(woodland: Node3D, at: Vector3) -> void:
	world = woodland
	# Terrain3D owns both rendered heights and the heights used for gameplay.
	# Its physics collider is off because flight, swimming and foraging sample the data directly.
	valley = Valley.instantiate()
	valley.data_directory = REGION_PATHS[world.region_index]
	add_child(valley)
	valley.material.set_shader_param("ponds", PackedVector3Array(world.PONDS))
	valley.material.set_shader_param("region_index", world.region_index)
	if DisplayServer.get_name() != "headless":
		plant_grass()
	pine = CylinderMesh.new()
	pine.top_radius = 0.02
	pine.bottom_radius = 1.0
	pine.height = 1.0
	pine.radial_segments = 6
	pine.rings = 1
	bark = CylinderMesh.new()
	bark.top_radius = 0.20
	bark.bottom_radius = 0.46
	bark.radial_segments = 5
	bark.height = 1.0
	bark.rings = 1
	broadleaf = SphereMesh.new()
	broadleaf.radial_segments = 8
	broadleaf.rings = 4
	refresh(at)

func plant_grass() -> void:
	meadow = preload("res://addons/terrain_3d/extras/particle_example/Terrain3DParticles.tscn").instantiate()
	var mobile := OS.has_feature("mobile") or OS.has_feature("android")
	meadow.grid_width = 3
	meadow.cell_width = 8.0 if mobile else 10.0
	meadow.instance_spacing = 0.4375 if mobile else 0.34375
	meadow.process_fixed_fps = 12 if mobile else 18
	meadow.shadow_mode = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	meadow.mesh = grass_clump()
	var mat: ShaderMaterial = meadow.process_material.duplicate()
	mat.set_shader_parameter("ponds", PackedVector3Array(world.PONDS))
	mat.set_shader_parameter("region_index", world.region_index)
	mat.set_shader_parameter("texture_filter", -1)
	mat.set_shader_parameter("clod_scale_boost", 0.13)
	mat.set_shader_parameter("min_scale", Vector3(0.12, 0.12, 0.12))
	mat.set_shader_parameter("max_scale", Vector3(0.18, 0.27, 0.18))
	mat.set_shader_parameter("wind_strength", 0.38)
	meadow.process_material = mat
	valley.add_child(meadow)

# Five blades per Terrain3D particle. No ribbon trails or alpha blending.
func grass_clump() -> ArrayMesh:
	var blades := SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(5):
		var out := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var side := out.cross(Vector3.UP) * 0.065
		var foot := out * 0.18 - Vector3.UP * 0.49
		var bend := foot + out * 0.07 + Vector3.UP * 0.43
		var tip := foot + out * (0.21 + 0.04 * i) + Vector3.UP * (0.92 - i * 0.07)
		for p in [foot - side, foot + side, bend - side, bend - side, foot + side, bend + side, bend - side, bend + side, tip]:
			blades.set_normal((out + Vector3.UP).normalized())
			blades.add_vertex(p)
	return blades.commit()

func warm_up() -> void:
	for i in range(mini(5, wanted.size())):
		build_tile(wanted.pop_front())

func refresh(at: Vector3) -> void:
	var next := Vector2i(floori(at.x / TILE), floori(at.z / TILE))
	if next == center:
		return
	center = next
	wanted.clear()
	for key in active.keys():
		if tile_distance(key) > DISTANT_RADIUS:
			active[key].queue_free()
			active.erase(key)
	for radius in range(DISTANT_RADIUS + 1):
		for z in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				var key := center + Vector2i(x, z)
				if maxi(absi(x), absi(z)) == radius:
					# Downgrade tiles once they leave the detail ring. Otherwise every
					# visited strip keeps the expensive grass and branch geometry.
					if not active.has(key) or (radius <= RADIUS) != active[key].get_meta("detail"):
						wanted.append(key)

func tile_distance(key: Vector2i) -> int:
	return maxi(absi(key.x - center.x), absi(key.y - center.y))

func update(at: Vector3) -> void:
	refresh(at)
	if is_instance_valid(meadow):
		var low: bool = at.y - height_at(at.x,at.z) < meadow.calculated_distance + 4.0
		if meadow.visible != low:
			meadow.visible = low
			meadow.set_physics_process(low)
	if not wanted.is_empty():
		build_tile(wanted.pop_front())

func height_at(x: float, z: float) -> float:
	# Decorations at the distant tile fringe can extend past the last region.
	const EDGE := 1530.0
	return valley.data.get_height(Vector3(clampf(x, -EDGE, EDGE), 0, clampf(z, -EDGE, EDGE)))

func habitat_at(at: Vector3) -> Habitats.Kind:
	if world.region_index == 0 and absf(at.x) < 138.0 and at.z > -212.0 and at.z < 48.0:
		return Habitats.Kind.STARTER
	if world.shore_gap(at) < 25.0:
		return Habitats.Kind.WILLOW
	if world.region_index == 1:
		return Habitats.Kind.ALPINE if height_at(at.x, at.z) > 31.0 else Habitats.Kind.PINE
	if world.region_index == 2:
		return Habitats.Kind.SCRUB if sin(at.x * 0.012) + cos(at.z * 0.015) > 0.76 else Habitats.Kind.PRAIRIE
	if at.x < -65.0 and sin(at.z * 0.006 + at.x * 0.004) < 0.29:
		return Habitats.Kind.BIRCH
	if height_at(at.x, at.z) > 12.6 or at.z < -480.0:
		return Habitats.Kind.PINE
	return Habitats.Kind.OLDWOOD

func build_tile(key: Vector2i) -> void:
	var detailed := tile_distance(key) <= RADIUS
	if active.has(key):
		active[key].queue_free()
	var tile := Node3D.new()
	tile.set_meta("detail", detailed)
	add_child(tile)
	active[key] = tile
	var corner := Vector2(key) * TILE
	var rng := RandomNumberGenerator.new()
	rng.seed = int(hash(Vector3i(key.x, key.y, SEED + 673 * world.region_index)))
	var trunks: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	var leaves: Array[Transform3D] = []
	var local_trunks := PackedVector3Array()
	var local_perches := PackedVector3Array()
	var mid := corner + Vector2.ONE * TILE * 0.5
	var habitat := habitat_at(Vector3(mid.x, 0, mid.y))
	var density := 51 if habitat == Habitats.Kind.PINE else (32 if habitat == Habitats.Kind.BIRCH else 40)
	if world.region_index == 1:
		density = 19 if habitat == Habitats.Kind.ALPINE else 42
	elif world.region_index == 2:
		density = 10 if habitat == Habitats.Kind.PRAIRIE else 27
	if not detailed:
		density /= 3
	for i in range(density):
		var at := corner + Vector2(rng.randf_range(2.0, TILE - 2.0), rng.randf_range(2.0, TILE - 2.0))
		if (world.region_index == 0 and absf(at.x) < 174.0 and at.y > -243.0 and at.y < 48.0) or world.shore_gap(Vector3(at.x, 0, at.y)) < 3.4:
			continue
		var base := Vector3(at.x, height_at(at.x, at.y), at.y)
		if world.region_index != 0:
			if world.blocks_landing(base) or base.distance_to(world.home) < 6.0 or base.distance_to(world.river_nest) < 6.0:
				continue
		var tree_kind := habitat_at(base)
		var h := rng.randf_range(6.5, 17.2)
		var spread := rng.randf_range(1.55, 3.3)
		var angle := rng.randf() * TAU
		if world.near_bloom(base, 3.8):
			continue
		var conifer := tree_kind in [Habitats.Kind.PINE, Habitats.Kind.STARTER, Habitats.Kind.ALPINE]
		if tree_kind == Habitats.Kind.ALPINE:
			h *= 0.76
			spread *= 0.83
		elif tree_kind in [Habitats.Kind.PRAIRIE, Habitats.Kind.SCRUB]:
			h *= 0.72
			spread *= 1.4
		if tree_kind == Habitats.Kind.WILLOW:
			h *= 0.80
			spread *= 1.25
		elif tree_kind == Habitats.Kind.BIRCH:
			spread *= 0.84
		if detailed:
			trunks.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1, h * 0.68, 1)), base + Vector3.UP * h * 0.34))
			local_trunks.append(Vector3(base.x, base.y + h * 0.68, base.z))
		if conifer:
			for tier in range(3 if detailed else 1):
				var width := spread * (1.15 - tier * 0.21)
				var shape := Basis(Vector3.UP, angle).scaled_local(Vector3(width, h * 0.53, width))
				crowns.append(Transform3D(shape, base + Vector3.UP * h * (0.56 + tier * 0.17 if detailed else 0.67)))
		else:
			for lobe in range(3 if detailed else 1):
				var sweep := angle + lobe * TAU / 3.0
				var crown_offset := Vector3(cos(sweep) * spread * 0.49, h * (0.73 + lobe * 0.038), sin(sweep) * spread * 0.49)
				var shape := Basis(Vector3.UP, sweep).scaled_local(Vector3(spread * 1.76, h * (0.55 if tree_kind == Habitats.Kind.WILLOW else 0.38), spread * 1.7))
				leaves.append(Transform3D(shape, base + crown_offset))
		var branch_interval := 5 if world.region_index == 2 else 11
		if detailed and i % branch_interval == 0:
			var branch := base + Vector3.UP * (h * 0.35)
			var tip := branch + Vector3(cos(angle) * 3.4, 0.55, sin(angle) * 3.4)
			if world.region_index == 1 and height_at(tip.x, tip.z) > tip.y - 1.0:
				tip = branch - (tip - branch) + Vector3.UP * 1.1
			world.stick(branch, tip, 0.26, 0.065, tile)
			for step in range(2, 7):
				var site := branch.lerp(tip, step / 6.0) + Vector3.UP * 0.25
				if world.region_index != 1 or site.y > height_at(site.x, site.z) + 0.9:
					local_perches.append(site)
	# Do not offer NPCs or the player a landing inside another tree.
	for i in range(local_perches.size() - 1, -1, -1):
		var site := local_perches[i]
		for trunk in local_trunks:
			if Vector2(trunk.x - site.x, trunk.z - site.z).length_squared() < 1.0:
				local_perches.remove_at(i)
				break
	tile.set_meta("trunks", local_trunks)
	tile.set_meta("perches", local_perches)
	world.batch(bark, trunks, Habitats.bark_tint(habitat), 0.0, tile)
	var forest_tint := Habitats.tree_tint(habitat).lerp(Color("78944f"), 0.14 + 0.14 * cos(corner.x * 0.011 - corner.y * 0.006))
	world.batch(pine, crowns, forest_tint, 0.17, tile)
	world.batch(broadleaf, leaves, forest_tint.lightened(0.06), 0.11, tile)
	if detailed:
		world.scatter_understory(tile, key)

func nearby(at: Vector3, field: String) -> PackedVector3Array:
	var points := PackedVector3Array()
	var key := Vector2i(floori(at.x / TILE), floori(at.z / TILE))
	var x := fposmod(at.x, TILE)
	var z := fposmod(at.z, TILE)
	var edge_x := -1 if x < 12.0 else (1 if x > TILE - 12.0 else 0)
	var edge_z := -1 if z < 12.0 else (1 if z > TILE - 12.0 else 0)
	for i in range(2 if edge_x else 1):
		for j in range(2 if edge_z else 1):
			var neighbor := key + Vector2i(i * edge_x, j * edge_z)
			if active.has(neighbor):
				points.append_array(active[neighbor].get_meta(field, PackedVector3Array()))
	return points
