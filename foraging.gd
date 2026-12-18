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
var next_check := 0.0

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
			cells.erase(site)
	for x in range(-RADIUS, RADIUS + 1):
		for z in range(-RADIUS, RADIUS + 1):
			var site := key + Vector2i(x, z)
			if not cells.has(site):
				make_patch(site)

func make_patch(site: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(site.x, site.y, Terrain.SEED + 402))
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
		at.y = -0.76
		patch.position = at
		patch.set_meta("home", at)
		patch.set_meta("returns", depleted.get(site, 0.0))
		fish.append(patch)
		Bird.ellipsoid(patch, Vector3.ZERO, Vector3(0.37, 0.27, 0.89), Color("aecfbc"))
		Bird.ellipsoid(patch, Vector3(0, 0, 0.46), Vector3(0.09, 0.36, 0.34), Color("588c88"))
		return
	at.y = game.world.ground_at(at) - 0.25
	patch.position = at
	var food := "worm" if game.world.shore_gap(at) < 4 or rng.randf() < 0.32 else "seed"
	if food == "seed" and rng.randf() < 0.42:
		food = "berry"
	patch.set_meta("kind", food)
	for i in range(3):
		var piece: Node3D = game.draw_food(patch, Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 0.27, food)
		piece.scale = Vector3.ONE * 1.65
		piece.rotation.y = rng.randf_range(-PI, PI)

func forage(at: Vector3, time: float) -> String:
	for site in cells:
		var patch := cells[site]
		if patch.visible and patch.has_meta("kind") and patch.position.distance_squared_to(at) < 2.25:
			patch.hide()
			depleted[site] = time + 48.0
			return patch.get_meta("kind")
	return ""

func find_fish(at: Vector3, facing: Vector3, reach: float) -> Node3D:
	var best: Node3D
	for swimmer in fish:
		var offset := swimmer.position - at
		if swimmer.visible and offset.length() < reach and (offset.length() < 1.5 or offset.normalized().dot(facing) > 0.2):
			best = swimmer
			reach = offset.length()
	return best
