extends RefCounted

const Terrain = preload("res://terrain_stream.gd")
const Bird = preload("res://bird.gd")
const CELL := 20.0
const RADIUS := 2

var game: Node3D
var center := Vector2i.MAX
var cells: Dictionary[Vector2i, Node3D] = {}
var depleted: Dictionary[Vector2i, float] = {}
var fish: Array[Node3D] = []
var foliage: Dictionary[Vector2i, Node3D] = {}
var next_check := 0.0

func leave_region() -> Dictionary:
	for site in cells:
		var patch := cells[site]
		if patch.has_meta("returns") and float(patch.get_meta("returns")) > game.elapsed:
			depleted[site] = patch.get_meta("returns")
	var snapshot := depleted
	depleted = {}
	center = Vector2i.MAX
	next_check = 0.0
	fish.clear()
	foliage.clear()
	cells.clear()
	return snapshot

func update(observer: Vector3, time: float, delta: float) -> void:
	if time >= next_check:
		next_check = time + 0.23
		var key := Vector2i(floori(observer.x / CELL), floori(observer.z / CELL))
		if key != center:
			stream(key)
		for site in depleted.keys():
			if time >= depleted[site]:
				depleted.erase(site)
				if cells.has(site):
					cells[site].show()
	for swimmer in fish:
		if not swimmer.visible:
			if time < float(swimmer.get_meta("returns", INF)):
				continue
			swimmer.show()
		var home: Vector3 = swimmer.get_meta("home")
		var phase := time * 0.68 + home.x + home.z
		var goal := home + Vector3(sin(phase) * 2.2, sin(phase * 1.7) * 0.25, cos(phase * 0.74) * 3.0)
		var offset := swimmer.global_position - observer
		if offset.length_squared() < 6.0:
			goal = swimmer.global_position + offset.normalized() * 2.6
			goal.y = -1.45
		if game.world.shore_gap(goal) > -0.5:
			goal = home
		var before := swimmer.global_position
		var step := before.move_toward(goal, delta * (3.4 if offset.length_squared() < 6.0 else 1.9))
		if game.world.water_at(step):
			step.y = maxf(step.y, game.world.bed_height(step) + 0.16)
			swimmer.global_position = step
		var heading := step - before
		if heading.length_squared() > 0.00001:
			swimmer.rotation.y = atan2(-heading.x, -heading.z)

func stream(key: Vector2i) -> void:
	center = key
	for site in cells.keys():
		var offset: Vector2i = site - key
		if maxi(absi(offset.x), absi(offset.y)) > RADIUS:
			var patch := cells[site]
			fish.erase(patch)
			if patch.has_meta("returns"):
				var ready: float = patch.get_meta("returns")
				if ready > game.elapsed:
					depleted[site] = ready
			patch.queue_free()
			if foliage.has(site):
				foliage[site].queue_free()
				foliage.erase(site)
			cells.erase(site)
	for x in range(-RADIUS, RADIUS + 1):
		for z in range(-RADIUS, RADIUS + 1):
			var site := key + Vector2i(x, z)
			if not cells.has(site):
				make_patch(site)

func make_patch(site: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(site.x, site.y, Terrain.SEED + 402 + game.travel.index * 7919))
	var at := Vector3(site.x * CELL + rng.randf_range(3, 17), 0, site.y * CELL + rng.randf_range(3, 17))
	var river: float = game.world.river_center(at.z)
	if floori(river / CELL) == site.x:
		at.x = river
	for pond: Vector3 in game.world.PONDS:
		if Vector2i(floori(pond.x / CELL), floori(pond.y / CELL)) == site:
			at = Vector3(pond.x, 0, pond.y)
	var patch := Node3D.new()
	game.world.add_child(patch)
	cells[site] = patch
	patch.visible = not depleted.has(site)
	if game.world.water_at(at):
		if game.world.shore_gap(at) > -1.2:
			at = game.world.bank_point(at, -1.6)
		at.y = maxf(-0.76, game.world.bed_height(at) + 0.16)
		patch.set_meta("species", "fish")
		patch.position = at
		patch.set_meta("home", at)
		patch.set_meta("returns", depleted.get(site, 0.0))
		fish.append(patch)
		Bird.ellipsoid(patch, Vector3.ZERO, Vector3(0.37, 0.27, 0.89), Color("aecfbc"))
		Bird.ellipsoid(patch, Vector3(0, 0, 0.46), Vector3(0.09, 0.36, 0.34), Color("588c88"))
		return
	# Sample a patch of woodland for sheltered soil, meadow or forest edge.
	var trunks: PackedVector3Array = game.world.trunks_near(at)
	var best := INF
	var chosen := at
	var food := "seed"
	var prefer_edge := rng.randf() < 0.54
	for i in range(9):
		var candidate := Vector3(site.x * CELL + rng.randf_range(1, 19), 0, site.y * CELL + rng.randf_range(1, 19))
		var bank: float = game.world.shore_gap(candidate)
		if bank < 1.1 or game.world.near_bloom(candidate, 2.2):
			continue
		var shade := 100.0
		for trunk in trunks:
			if absf(trunk.x - candidate.x) < 10.0:
				shade = minf(shade, Vector2(trunk.x - candidate.x, trunk.z - candidate.z).length())
		if shade < 1.6:
			continue
		var slope: float = absf(game.world.ground_at(candidate + Vector3.RIGHT) - game.world.ground_at(candidate - Vector3.RIGHT))
		slope += absf(game.world.ground_at(candidate + Vector3.BACK) - game.world.ground_at(candidate - Vector3.BACK))
		var penalty := 0.0
		if prefer_edge and shade > 6.5 and bank > 5.0:
			penalty = 0.42
		var score := slope + penalty + rng.randf_range(0.0, 0.23)
		if score < best:
			chosen = candidate
			best = score
			food = "worm" if bank < 4.8 or shade < 3.1 else ("berry" if shade < 6.5 else "seed")
	if best == INF and game.world.shore_gap(chosen) < 1.1:
		chosen = game.world.bank_point(chosen, 1.7)
	chosen.y = game.world.ground_at(chosen) - 0.37
	var bush := Node3D.new()
	game.world.add_child(bush)
	foliage[site] = bush
	bush.position = chosen
	var plant := preload("res://botany.gd").new()
	plant.forage_plant(food, rng)
	plant.attach(bush, 40.0)
	patch.position = chosen
	patch.set_meta("kind", food)
	patch.set_meta("site", site)
	if food == "berry":
		patch.position.y += 0.43
	for i in range(4 if food == "berry" else 3):
		var angle := i * 2.4
		var offset := Vector3(cos(angle), 0, sin(angle)) * (0.35 if food == "berry" else 0.22)
		offset.y = rng.randf_range(-0.05, 0.08) if food == "berry" else game.world.ground_at(chosen + offset) - 0.31 - chosen.y
		var piece: Node3D = game.draw_food(patch, offset, food)
		piece.scale = Vector3.ONE * (0.86 if food == "berry" else 1.32)
		piece.rotation.y = rng.randf_range(-PI, PI)

func nearest_food(at: Vector3, reach: float) -> Node3D:
	var closest: Node3D
	for patch: Node3D in cells.values():
		if patch.visible and patch.has_meta("kind"):
			var gap := patch.position.distance_to(at)
			if gap < reach:
				closest = patch
				reach = gap
	return closest

func harvest(patch: Node3D, time: float) -> String:
	if not is_instance_valid(patch) or patch.is_queued_for_deletion() or not patch.visible:
		return ""
	patch.hide()
	depleted[patch.get_meta("site")] = time + 48.0
	return patch.get_meta("kind")

func forage(at: Vector3, time: float) -> String:
	return harvest(nearest_food(at, 1.5), time)

func find_fish(at: Vector3, facing: Vector3, reach: float) -> Node3D:
	var best: Node3D
	for swimmer in fish:
		var offset := swimmer.position - at
		if swimmer.visible and offset.length() < reach and (offset.length() < 1.5 or offset.normalized().dot(facing) > 0.2):
			best = swimmer
			reach = offset.length()
	return best
