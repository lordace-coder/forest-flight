extends Node3D

const Bird = preload("res://bird.gd")
const Habitats = preload("res://habitats.gd")
const Terrain = preload("res://terrain_stream.gd")
const BUILD_TRIPS := 4
const WATCH_RADIUS := 115.0

enum Phase { REST, FLY_TO_TWIG, PICK_TWIG, RETURN_TWIG, FLY_TO_FOOD, SEARCH, RETURN_FOOD }

class Territory:
	var key: Vector2i
	var habitat: Habitats.Kind
	var species: String
	var has_resident := true
	var nest_at: Vector3
	var twig_at: Vector3
	var food_at: Vector3
	var water_at := Vector3.INF
	var phase: Phase = Phase.REST
	var wait := 0.4
	var twigs := 0
	var meals := 0
	var food_clock := 0.0
	var fled_today := 0.0
	var predator_kind := ""
	var predator_phase := 0.0
	var predator_alert := 0.0
	var pursuit := 0.0
	var predator_rest := 0.0
	var root: Node3D
	var adult: Node3D
	var nest: Node3D
	var food: Node3D
	var bundle: Node3D
	var brood: Node3D
	var predator: Node3D
	var song: AudioStreamPlayer3D
	var next_song := 0.0
	var fish: Array[Node3D] = []

var world: Node3D
var ecology: Node3D
var living: Dictionary[Vector2i, Territory] = {}
var known: Dictionary[Vector2i, Territory] = {}
var empty: Dictionary[Vector2i, bool] = {}
var check_clock := 0.0
var hour := 0.0
var threat := 0.0
var threat_name := ""
var attacker: Node3D
var attacker_kind := ""
var travelers: Array[Node3D] = []
var traveler_clock := 13.0
var passing_predator: Node3D
var passing_destination := Vector3.ZERO
var passing_clock := 20.0
var passing_alert := 0.0
var passing_lifetime := 0.0
var call_sounds: Dictionary[String, AudioStreamWAV] = {}

func setup(woodland: Node3D, local_ecology: Node3D) -> void:
	world = woodland
	ecology = local_ecology
	call_sounds["sparrow"] = song_wave(1280.0, 0.34)
	call_sounds["thrush"] = song_wave(1020.0, 0.47)
	call_sounds["woodpecker"] = song_wave(510.0, 0.28)
	call_sounds["kingfisher"] = song_wave(1740.0, 0.26)

func step(delta: float, time: float, observer: Vector3, targetable: bool) -> void:
	hour = time
	check_clock -= delta
	if check_clock <= 0.0:
		check_clock = 0.23
		stream(observer)
	threat = 0.0
	threat_name = ""
	attacker = null
	attacker_kind = ""
	update_travelers(observer, targetable, delta)
	update_passing_predator(observer, targetable, delta)
	for colony in living.values():
		var visible_here: bool = colony.nest_at.distance_to(observer) < WATCH_RADIUS
		colony.root.visible = visible_here
		if not visible_here:
			continue
		update_fish(colony, time)
		update_predator(colony, observer, targetable, delta)
		if colony.has_resident:
			update_resident(colony, delta)
			if observer.distance_to(colony.adult.position) < 31.0 and colony.adult.visible and hour >= colony.next_song and colony.phase == Phase.REST:
				colony.song.play()
				colony.next_song = hour + 8.0 + sin(colony.key.x * 31.0 + hour) * 3.0

func stream(observer: Vector3) -> void:
	var key := Vector2i(floori(observer.x / Terrain.TILE), floori(observer.z / Terrain.TILE))
	for candidate in living.keys():
		if maxi(absi(candidate.x - key.x), absi(candidate.y - key.y)) > 1:
			despawn(living[candidate])
	for offset in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var candidate: Vector2i = key + offset
		if living.has(candidate) or empty.has(candidate):
			continue
		var tile: Node3D = world.terrain.active.get(candidate)
		if not is_instance_valid(tile) or not tile.get_meta("detail", false):
			continue
		var colony: Territory = known.get(candidate)
		if colony == null:
			colony = find_territory(candidate, tile.get_meta("perches", PackedVector3Array()))
			if colony == null:
				empty[candidate] = true
				continue
			known[candidate] = colony
		spawn(colony)
		break

func find_territory(key: Vector2i, perches: PackedVector3Array) -> Territory:
	if perches.is_empty():
		return null
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector3i(key.x, key.y, Terrain.SEED + 91))
	var has_resident := random.randf() < 0.48
	var has_predator := random.randf() < 0.21
	if not has_resident and not has_predator:
		return null
	var center := Vector3(key.x * Terrain.TILE + 56.0, 0, key.y * Terrain.TILE + 56.0)
	var wet := find_water(center)
	var preference := center + Vector3(random.randf_range(-17, 17), 0, random.randf_range(-17, 17))
	if wet.is_finite() and random.randf() < 0.62:
		preference = world.bank_point(wet, 8.0)
	var site := Vector3.INF
	var distance := 72.0
	for perch in perches:
		if world.terrain.habitat_at(perch) == Habitats.Kind.STARTER:
			continue
		var range_to_site := Vector2(perch.x - preference.x, perch.z - preference.z).length()
		if range_to_site < distance:
			site = perch
			distance = range_to_site
	if not site.is_finite():
		return null
	var colony := Territory.new()
	colony.key = key
	colony.has_resident = has_resident
	colony.nest_at = site
	colony.water_at = wet if wet.is_finite() and wet.distance_to(site) < 38.0 else Vector3.INF
	colony.habitat = Habitats.Kind.WILLOW if colony.water_at.is_finite() else world.terrain.habitat_at(site)
	colony.species = Habitats.species_for(colony.habitat, colony.water_at.is_finite())
	colony.twig_at = dry_patch(site, Vector3(-9, 0, 6))
	colony.food_at = dry_patch(site, Vector3(8, 0, -9))
	if colony.species == "woodpecker":
		colony.food_at = site + Vector3(0.4, 0.9, 0.3)
	elif colony.species == "kingfisher":
		colony.food_at = colony.water_at
	colony.twigs = BUILD_TRIPS if random.randf() < 0.27 else random.randi_range(0, 2)
	colony.meals = random.randi_range(0, 2) if colony.twigs == BUILD_TRIPS else 0
	colony.wait = random.randf_range(0.35, 3.5)
	if has_predator:
		colony.predator_kind = ["fox", "goshawk", "owl", "marten"][random.randi_range(0, 3)]
		colony.predator_phase = random.randf_range(0, 39)
	return colony

func dry_patch(site: Vector3, offset: Vector3) -> Vector3:
	var point := site + offset
	if world.shore_gap(point) < 2.5:
		point = world.bank_point(point, 4.0)
	point.y = world.ground_at(point) - 0.29
	return point

func find_water(center: Vector3) -> Vector3:
	var water := Vector3(world.river_center(center.z), -0.68, center.z)
	var gap := water.distance_to(center)
	for pond: Vector3 in world.PONDS:
		var towards := Vector2(center.x - pond.x, center.z - pond.y).normalized()
		var near_bank := Vector3(pond.x + towards.x * (pond.z - 3.5), -0.71, pond.y + towards.y * (pond.z - 3.5))
		if near_bank.distance_to(center) < gap:
			water = near_bank
			gap = water.distance_to(center)
	return water if gap < 64.0 else Vector3.INF

func spawn(colony: Territory) -> void:
	var root := Node3D.new()
	add_child(root)
	colony.root = root
	living[colony.key] = colony
	if not colony.predator_kind.is_empty():
		make_predator(colony)
	if not colony.has_resident:
		return
	colony.adult = new_bird(root, colony.species, colony.nest_at + Vector3.UP * 0.24, 0.88)
	colony.song = AudioStreamPlayer3D.new()
	colony.adult.add_child(colony.song)
	colony.song.stream = call_sounds[colony.species]
	colony.song.max_distance = 38.0
	colony.song.unit_size = 7.0
	colony.song.volume_db = -15.0
	colony.next_song = hour + 2.0 + fposmod(colony.key.x + colony.key.y * 6.0, 7.0)
	colony.nest = Node3D.new()
	root.add_child(colony.nest)
	colony.nest.position = colony.nest_at - Vector3.UP * 0.16
	for i in range(colony.twigs):
		add_twig(colony, i)
	if colony.twigs == BUILD_TRIPS:
		grow_brood(colony)
	colony.bundle = Bird.ellipsoid(colony.adult, Vector3(0, 0.16, -0.88), Vector3(0.51, 0.09, 0.12), Color("b89a68"))
	colony.bundle.hide()
	if colony.species == "kingfisher":
		for i in range(3):
			var fish := Node3D.new()
			root.add_child(fish)
			Bird.ellipsoid(fish, Vector3.ZERO, Vector3(0.42, 0.26, 0.82), Color("bed8a2"))
			Bird.ellipsoid(fish, Vector3(0, 0, 0.44), Vector3(0.09, 0.32, 0.31), Color("82b289"))
			colony.fish.append(fish)
	else:
		make_food_patch(colony)
	colony.phase = Phase.REST
	colony.wait = maxf(colony.wait, 1.0)

func despawn(colony: Territory) -> void:
	living.erase(colony.key)
	colony.root.queue_free()
	colony.root = null
	colony.adult = null
	colony.food = null
	colony.bundle = null
	colony.brood = null
	colony.predator = null
	colony.song = null
	colony.fish.clear()

func new_bird(parent: Node3D, kind: String, at: Vector3, body_scale: float) -> Node3D:
	var bird := Bird.new()
	parent.add_child(bird)
	bird.position = at
	bird.scale = Vector3.ONE * body_scale
	bird.build(kind)
	return bird

func add_twig(colony: Territory, trip: int) -> void:
	for i in range(3):
		var angle := (trip * 3 + i) * TAU / 12.0
		var at := Vector3(cos(angle) * 0.35, 0.03 + float(trip) * 0.026, sin(angle) * 0.35)
		var stick := Bird.ellipsoid(colony.nest, at, Vector3(0.56, 0.105, 0.14), Color("b2915e") if i % 2 else Color("77573b"))
		stick.rotation.y = -angle + PI * 0.5
	if trip == BUILD_TRIPS - 1:
		Bird.ellipsoid(colony.nest, Vector3(0, -0.002, 0), Vector3(0.90, 0.24, 0.92), Color("92734f"))

func grow_brood(colony: Territory) -> void:
	if is_instance_valid(colony.brood):
		colony.brood.queue_free()
	var at := colony.nest_at + Vector3.UP * 0.08
	if colony.meals >= 2:
		colony.brood = new_bird(colony.root, colony.species, at, minf(0.68, 0.35 + 0.045 * colony.meals))
		colony.brood.rotation.y = 0.5
	else:
		colony.brood = Node3D.new()
		colony.root.add_child(colony.brood)
		colony.brood.position = at
		for i in range(2):
			Bird.ellipsoid(colony.brood, Vector3(-0.13 + i * 0.24, 0, 0), Vector3(0.18, 0.27, 0.19), Color("f0e5c5"))

func make_food_patch(colony: Territory) -> void:
	var patch := Node3D.new()
	colony.root.add_child(patch)
	patch.position = colony.food_at
	colony.food = patch
	var food_type := "seed" if colony.species == "sparrow" else "worm"
	if colony.species == "woodpecker":
		food_type = "insect"
	patch.set_meta("kind", food_type)
	for i in range(5):
		var point := Vector3(cos(i * 2.4) * 0.26, 0.06, sin(i * 2.4) * 0.26)
		var color := Color("e5cc83") if food_type == "seed" else Color("dba981")
		Bird.ellipsoid(patch, point, Vector3(0.14, 0.08, 0.23), color)
	patch.visible = colony.food_clock <= 0.0
	var twig := Bird.ellipsoid(colony.root, colony.twig_at + Vector3.UP * 0.035, Vector3(0.71, 0.088, 0.12), Color("9c764d"))
	twig.rotation.y = 0.44

func update_fish(colony: Territory, time: float) -> void:
	for i in range(colony.fish.size()):
		var swimmer := colony.fish[i]
		var wave := time * 0.59 + i * 2.14
		var at := colony.water_at + Vector3(sin(wave) * 1.69, -0.14 - i * 0.16, cos(wave) * 2.7)
		if not world.water_at(at):
			at = world.bank_point(at, -0.9)
		var direction := at - swimmer.position
		swimmer.position = at
		if Vector2(direction.x, direction.z).length_squared() > 0.001:
			swimmer.rotation.y = atan2(-direction.x, -direction.z)
		if not swimmer.visible and time > float(swimmer.get_meta("returns", INF)):
			swimmer.show()

func update_resident(colony: Territory, delta: float) -> void:
	if colony.food_clock > 0.0:
		colony.food_clock = maxf(0, colony.food_clock - delta)
		if colony.food_clock <= 0 and is_instance_valid(colony.food):
			colony.food.show()
	if colony.fled_today > 0.0:
		colony.fled_today -= delta
		if colony.fled_today <= 0:
			colony.adult.position = colony.nest_at + Vector3.UP * 0.24
			colony.adult.show()
		return
	var home := colony.nest_at + Vector3.UP * 0.23
	if is_instance_valid(colony.predator) and colony.adult.position.distance_to(colony.predator.position) < 8.0:
		move_resident(colony, home + Vector3.UP * 1.3, 10.8, delta)
		return
	match colony.phase:
		Phase.REST:
			colony.wait -= delta
			if colony.wait <= 0:
				colony.phase = Phase.FLY_TO_TWIG if colony.twigs < BUILD_TRIPS else Phase.FLY_TO_FOOD
		Phase.FLY_TO_TWIG:
			if move_resident(colony, colony.twig_at + Vector3.UP * 2.2, 6.6, delta):
				colony.phase = Phase.PICK_TWIG
				colony.wait = 0.65
		Phase.PICK_TWIG:
			if peck(colony, colony.twig_at + Vector3.UP * 0.13, delta):
				show_bundle(colony, false)
				colony.phase = Phase.RETURN_TWIG
		Phase.RETURN_TWIG:
			if move_resident(colony, home, 6.8, delta):
				colony.bundle.hide()
				add_twig(colony, colony.twigs)
				colony.twigs += 1
				if colony.twigs == BUILD_TRIPS:
					grow_brood(colony)
				rest(colony, 2.15)
		Phase.FLY_TO_FOOD:
			if move_resident(colony, colony.food_at + Vector3.UP * 2.3, 6.2, delta):
				colony.phase = Phase.SEARCH
				colony.wait = 0.85
		Phase.SEARCH:
			if colony.species == "kingfisher":
				fish_for_brood(colony, delta)
			elif is_instance_valid(colony.food) and colony.food.visible:
				if peck(colony, colony.food_at + Vector3.UP * 0.21, delta):
					colony.food.hide()
					colony.food_clock = 14.0
					show_bundle(colony, true)
					colony.phase = Phase.RETURN_FOOD
			elif move_resident(colony, home, 6.3, delta):
				rest(colony, 3.0)
		Phase.RETURN_FOOD:
			if move_resident(colony, home, 7.5, delta):
				colony.bundle.hide()
				colony.meals += 1
				if colony.meals <= 5:
					grow_brood(colony)
				rest(colony, 5.0)

func fish_for_brood(colony: Territory, delta: float) -> void:
	for swimmer in colony.fish:
		if swimmer.visible:
			if move_resident(colony, swimmer.position + Vector3.UP * 0.13, 10.2, delta, 0.47):
				ecology.catch_fish(swimmer, hour)
				show_bundle(colony, true)
				colony.phase = Phase.RETURN_FOOD
			return
	if move_resident(colony, colony.nest_at, 7.5, delta):
		rest(colony, 3.0)

func move_resident(colony: Territory, to: Vector3, pace: float, delta: float, reach := 0.17) -> bool:
	var bird := colony.adult
	var heading := to - bird.position
	if Vector2(heading.x, heading.z).length_squared() > 0.001:
		bird.rotation.y = lerp_angle(bird.rotation.y, atan2(-heading.x, -heading.z), minf(1.0, delta * 7.0))
	bird.rotation.x = lerpf(bird.rotation.x, clampf(heading.y * 0.12, -0.54, 0.37), minf(1.0, delta * 7.0))
	bird.position = bird.position.move_toward(to, pace * delta)
	var reached := bird.position.distance_to(to) <= reach
	bird.pose(delta, not reached, 0.37)
	return reached

func peck(colony: Territory, ground: Vector3, delta: float) -> bool:
	if not move_resident(colony, ground, 3.45, delta):
		return false
	colony.adult.rotation.x = -0.19 - 0.51 * pow(sin(hour * 7.2), 2.0)
	colony.wait -= delta
	return colony.wait <= 0.0

func rest(colony: Territory, duration: float) -> void:
	colony.adult.rotation.x = 0.0
	colony.adult.pose(0.0, false, 0.0)
	colony.phase = Phase.REST
	colony.wait = duration

func show_bundle(colony: Territory, is_food: bool) -> void:
	var shape := Vector3(0.51, 0.09, 0.12)
	var color := Color("b89a68")
	if is_food:
		shape = Vector3(0.38, 0.34, 0.18) if colony.species == "kingfisher" else Vector3(0.26, 0.14, 0.15)
		color = Color("a9d8b7") if colony.species == "kingfisher" else Color("edac8a")
	colony.bundle.scale = shape
	(colony.bundle.material_override as StandardMaterial3D).albedo_color = color
	colony.bundle.show()

func make_predator(colony: Territory) -> void:
	var at := colony.nest_at + Vector3(19, 11, 14)
	if colony.predator_kind not in ["fox", "marten"]:
		colony.predator = new_bird(colony.root, "hawk" if colony.predator_kind == "goshawk" else "owl", at, 1.44)
		return
	var fox := Node3D.new()
	colony.root.add_child(fox)
	at.y = world.ground_at(at) + 0.55
	fox.position = at
	var coat := Color("b56337") if colony.predator_kind == "fox" else Color("704a33")
	fox.scale = Vector3.ONE if colony.predator_kind == "fox" else Vector3.ONE * 0.68
	Bird.ellipsoid(fox, Vector3.ZERO, Vector3(0.53, 0.53, 1.48), coat)
	Bird.ellipsoid(fox, Vector3(0, 0.15, -0.71), Vector3(0.44, 0.44, 0.47), coat)
	Bird.ellipsoid(fox, Vector3(0, 0.08, -0.96), Vector3(0.25, 0.22, 0.37), Color("ecd5b4"))
	for side in [-1.0, 1.0]:
		Bird.ellipsoid(fox, Vector3(side * 0.14, 0.41, -0.67), Vector3(0.14, 0.34, 0.16), coat)
		for z in [-0.47, 0.43]:
			Bird.ellipsoid(fox, Vector3(side * 0.18, -0.35, z), Vector3(0.11, 0.56, 0.14), Color("574137"))
	Bird.ellipsoid(fox, Vector3(0.11, 0.14, 0.91), Vector3(0.38, 0.43, 0.86), coat)
	Bird.ellipsoid(fox, Vector3(0.12, 0.16, 1.26), Vector3(0.24, 0.29, 0.39), Color("ecd5b4"))
	colony.predator = fox

func update_predator(colony: Territory, observer: Vector3, targetable: bool, delta: float) -> void:
	var predator := colony.predator
	if not is_instance_valid(predator):
		return
	var ground_hunter := colony.predator_kind in ["fox", "marten"]
	var clock := fmod(hour + colony.predator_phase, 47.0)
	colony.predator_rest = maxf(0, colony.predator_rest - delta)
	colony.pursuit = maxf(0.0, colony.pursuit - delta)
	var hunting := (clock > 21.0 or colony.pursuit > 0.0) and colony.predator_rest <= 0.0
	var angle := hour * 0.21 + colony.predator_phase
	var target := colony.nest_at + Vector3(cos(angle) * 23, 9, sin(angle) * 19)
	var bird_visible := is_instance_valid(colony.adult) and colony.adult.visible and predator.position.distance_to(colony.adult.position) < 20.0
	var traveler := nearby_traveler(predator.position, ground_hunter)
	var player_low: bool = observer.y - world.ground_at(observer) < (1.05 if ground_hunter else 18.0)
	var prefer_traveler := is_instance_valid(traveler) and traveler.position.distance_to(predator.position) < observer.distance_to(predator.position) * 0.78
	var committed := colony.pursuit > 0.0
	var reach := (20.0 if ground_hunter else 39.0) if committed else (14.0 if ground_hunter else 25.0)
	var player_near := targetable and player_low and (committed or not prefer_traveler) and predator.position.distance_to(observer) < reach
	if player_near and not ground_hunter:
		player_near = not beneath_cover(observer)
	if hunting and player_near:
		var before := colony.predator_alert
		colony.predator_alert = minf(1.0, colony.predator_alert + delta * 0.84)
		if colony.predator_alert > 0.45:
			if before <= 0.45:
				colony.pursuit = 4.8
			target = observer
		if colony.predator_alert > threat:
			threat = colony.predator_alert
			threat_name = colony.predator_kind
		if colony.predator_alert > 0.65 and predator.position.distance_to(observer) < 1.48:
			attacker = predator
			attacker_kind = colony.predator_kind
			colony.predator_rest = 15.0
			colony.predator_alert = 0.0
			colony.pursuit = 0.0
	else:
		colony.predator_alert = maxf(0.0, colony.predator_alert - delta * 0.7)
		if hunting and is_instance_valid(traveler):
			target = traveler.position
			if predator.position.distance_to(target) < 1.13:
				travelers.erase(traveler)
				traveler.queue_free()
				colony.predator_rest = 13.0
		elif hunting and bird_visible and (not ground_hunter or colony.adult.position.y - world.ground_at(colony.adult.position) < 1.0):
			target = colony.adult.position
			if predator.position.distance_to(target) < 1.13:
				colony.adult.hide()
				colony.bundle.hide()
				colony.fled_today = 28.0
				rest(colony, 2.0)
				colony.predator_rest = 17.0
	if ground_hunter:
		if world.water_at(target):
			target = world.bank_point(target, 1.8)
		target.y = world.ground_at(target) + 0.5
		var heading := target - predator.position
		predator.position = predator.position.move_toward(target, (11.0 if hunting else 3.75) * delta)
		predator.position.y = world.ground_at(predator.position) + 0.51 + absf(sin(hour * (14.0 if hunting else 9.0))) * 0.08
		if Vector2(heading.x, heading.z).length_squared() > 0.02:
			predator.rotation.y = lerp_angle(predator.rotation.y, atan2(-heading.x, -heading.z), minf(1.0, delta * 6.2))
	else:
		var pursuit_speed := 30.5 if colony.predator_kind == "goshawk" else 25.5
		ecology.move_bird(predator, target, pursuit_speed if hunting else 8.6, delta)

func beneath_cover(at: Vector3) -> bool:
	for trunk: Vector3 in world.trunks_near(at):
		if at.y < trunk.y + 1.3 and Vector2(at.x - trunk.x, at.z - trunk.z).length_squared() < 6.25:
			return true
	return false

func update_passing_predator(observer: Vector3, targetable: bool, delta: float) -> void:
	if not is_instance_valid(passing_predator):
		if not targetable or world.terrain.habitat_at(observer) == Habitats.Kind.STARTER:
			return
		passing_clock -= delta
		if passing_clock > 0.0:
			return
		passing_clock = 26.0 + fposmod(hour * 11.9, 15.0)
		passing_lifetime = 17.0
		passing_alert = 0.0
		var direction := Vector3.FORWARD.rotated(Vector3.UP, hour * 0.53)
		var start := observer + direction * 67.0
		passing_destination = observer - direction * 78.0 + direction.cross(Vector3.UP) * 9.0
		start.y = world.ground_at(start) + 13.0
		passing_destination.y = world.ground_at(passing_destination) + 11.0
		passing_predator = new_bird(self, "hawk", start, 1.55)
		return
	var predator := passing_predator
	passing_lifetime -= delta
	var distance_to_observer := predator.position.distance_to(observer)
	if passing_lifetime <= 0.0 or distance_to_observer > 150.0 or predator.position.distance_to(passing_destination) < 1.0:
		predator.queue_free()
		passing_predator = null
		return
	var target := passing_destination
	var speed := 13.8
	var traveler := nearby_traveler(predator.position, false)
	if is_instance_valid(traveler) and passing_alert < 0.5:
		target = traveler.position
		speed = 32.2
		if predator.position.distance_to(target) < 1.3:
			travelers.erase(traveler)
			traveler.queue_free()
			passing_lifetime = minf(passing_lifetime, 4.0)
	elif targetable and passing_lifetime > 4.0 and distance_to_observer < (40.0 if passing_alert > 0.50 else 29.0) and not beneath_cover(observer):
		passing_alert = minf(1.0, passing_alert + delta * 0.73)
		if passing_alert > threat:
			threat = passing_alert
			threat_name = "goshawk"
		if passing_alert > 0.50:
			target = observer
			speed = 32.2
		if passing_alert > 0.70 and distance_to_observer < 1.45:
			attacker = predator
			attacker_kind = "goshawk"
			passing_alert = 0.0
			passing_lifetime = 4.0
	else:
		passing_alert = maxf(0, passing_alert - delta)
	ecology.move_bird(predator, target, speed, delta)

func update_travelers(observer: Vector3, active: bool, delta: float) -> void:
	for i in range(travelers.size() - 1, -1, -1):
		var bird := travelers[i]
		var to: Vector3 = bird.get_meta("destination")
		if bird.position.distance_to(observer) > 147.0 or bird.position.distance_to(to) < 0.30:
			travelers.remove_at(i)
			bird.queue_free()
		else:
			ecology.move_bird(bird, to, float(bird.get_meta("speed")), delta)
	if not active or world.terrain.habitat_at(observer) == Habitats.Kind.STARTER:
		return
	traveler_clock -= delta
	if traveler_clock > 0.0 or travelers.size() >= 2:
		return
	traveler_clock = 13.0 + 10.0 * (0.5 + 0.5 * sin(hour * 0.831))
	var direction := Vector3.FORWARD.rotated(Vector3.UP, hour * 0.87)
	var start := observer + direction * 55.0
	var finish := observer - direction * 61.0 + direction.cross(Vector3.UP) * 12.0
	start.y = world.ground_at(start) + 12.0
	finish.y = world.ground_at(finish) + 8.9
	var region: Habitats.Kind = world.terrain.habitat_at(observer)
	var kind := Habitats.species_for(region, region == Habitats.Kind.WILLOW)
	var bird := new_bird(self, kind, start, 0.82)
	bird.set_meta("destination", finish)
	bird.set_meta("speed", 12.6)
	travelers.append(bird)

func nearby_traveler(at: Vector3, ground_hunter: bool) -> Node3D:
	for bird in travelers:
		if bird.position.distance_to(at) < 17.0 and (not ground_hunter or bird.position.y - world.ground_at(bird.position) < 1.0):
			return bird
	return null

func forage_at(at: Vector3) -> String:
	for colony in living.values():
		if is_instance_valid(colony.food) and colony.food.visible and colony.food.position.distance_to(at) < 1.05:
			colony.food.hide()
			colony.food_clock = 23.0
			return colony.food.get_meta("kind")
	return ""

func find_fish(at: Vector3, facing: Vector3, reach: float) -> Node3D:
	var nearest: Node3D
	var distance := reach
	for colony in living.values():
		for swimmer in colony.fish:
			if not swimmer.visible:
				continue
			var offset: Vector3 = swimmer.position - at
			var horizontal := Vector3(offset.x, 0, offset.z)
			if offset.length() < distance and (horizontal.length() < 0.65 or horizontal.normalized().dot(facing) > 0.27):
				nearest = swimmer
				distance = offset.length()
	return nearest

func answer_call(at: Vector3) -> String:
	for colony in living.values():
		if is_instance_valid(colony.adult) and colony.adult.visible and colony.adult.position.distance_to(at) <= 21.0:
			colony.song.play()
			colony.next_song = hour + 7.0
			return colony.species
	return ""

func closest_fish(at: Vector3, reach: float) -> Node3D:
	var closest: Node3D
	for colony in living.values():
		for swimmer: Node3D in colony.fish:
			var distance := swimmer.position.distance_to(at)
			if swimmer.visible and distance < reach:
				closest = swimmer
				reach = distance
	return closest

func warning_near(at: Vector3) -> String:
	if is_instance_valid(passing_predator) and passing_predator.position.distance_to(at) < 25.0:
		return "goshawk"
	for colony in living.values():
		if not is_instance_valid(colony.predator):
			continue
		var ground: bool = colony.predator_kind in ["fox", "marten"]
		if colony.predator.position.distance_to(at) < (11.0 if ground else 23.0):
			return colony.predator_kind
	return ""

func adopt_fledgling(chick: Node3D, origin: Vector3) -> void:
	chick.reparent(self, true)
	var destination := origin + Vector3(27, 9, -22)
	destination.y = maxf(destination.y, world.ground_at(destination) + 6.5)
	chick.set_meta("destination", destination)
	chick.set_meta("speed", 8.3)
	travelers.append(chick)

func song_wave(pitch: float, length: float) -> AudioStreamWAV:
	const RATE := 22050
	var samples := PackedByteArray()
	var count := roundi(RATE * length)
	samples.resize(count * 2)
	for i in range(count):
		var t := float(i) / RATE
		var progress := t / length
		var trill := pow(absf(sin(progress * TAU * 2.3)), 1.8)
		var signal_strength := sin(TAU * (pitch * t + 280.0 * sin(t * 3.0) * t)) * sin(progress * PI) * trill
		samples.encode_s16(i * 2, roundi(signal_strength * 5800.0))
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = RATE
	audio.data = samples
	return audio
