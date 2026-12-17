extends Node3D

const Bird = preload("res://bird.gd")
const Woods = preload("res://woodland.gd")
const FORAGE := [Vector3(-6, 0.13, 5), Vector3(7, 0.13, -6), Vector3(-9, 0.13, -13)]

var water: Node3D
var worms: Array[Node3D] = []
var fish: Array[Node3D] = []
var flock: Array[Node3D] = []
var insects: Array[Node3D] = []
var seeds: Array[Node3D] = []
var kite: Node3D
var prospects: Array[Node3D] = []
var river_predators: Array[Node3D] = []
var water_threat := 0.0
var water_strike := false
var chase_clock := 0.0
var caught_cooldown := 0.0

func populate(woodland: Node3D) -> void:
	water = woodland
	for i in range(FORAGE.size()):
		var worm := Node3D.new()
		add_child(worm)
		worm.position = FORAGE[i]
		for j in range(7):
			Bird.ellipsoid(worm, Vector3(j * 0.1 - 0.3, sin(j * 0.9) * 0.066, cos(j * 0.7) * 0.099), Vector3(0.16, 0.13, 0.133), Color("df9c82"))
		worms.append(worm)
		for j in range(11):
			var angle := j * 2.4
			var scatter := Vector3(cos(angle) * (0.45 + j * 0.16), -0.11, sin(angle) * (0.45 + j * 0.16))
			var seed_piece := Bird.ellipsoid(self, FORAGE[i] + scatter, Vector3(0.11, 0.055, 0.18), Color("ead195"))
			seeds.append(seed_piece)
		for j in range(3):
			var glow := Bird.ellipsoid(self, FORAGE[i], Vector3.ONE * (0.15 + j * 0.025), Color("f4e68d"))
			var material := glow.material_override as StandardMaterial3D
			material.emission_enabled = true
			material.emission = Color("ffe288")
			material.emission_energy_multiplier = 0.48
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			insects.append(glow)
	for i in range(16):
		var swimmer := Node3D.new()
		add_child(swimmer)
		var pattern := Color("aad8a7") if i % 3 else Color("e5b66e")
		var body := Bird.ellipsoid(swimmer, Vector3.ZERO, Vector3(0.46, 0.35, 0.87), pattern)
		var shine := body.material_override as StandardMaterial3D
		shine.emission_enabled = true
		shine.emission = pattern
		shine.emission_energy_multiplier = 0.18
		var tail := PrismMesh.new()
		tail.size = Vector3(0.08, 0.27, 0.36)
		Bird.piece(swimmer, tail, Vector3(0, 0, 0.47), Color("65ac99"))
		for side in [-1.0, 1.0]:
			Bird.ellipsoid(swimmer, Vector3(side * 0.16, 0.07, -0.27), Vector3.ONE * 0.085, Color("1f403d"))
		fish.append(swimmer)
	for i in range(13):
		var point := Woods.NEW_NEST + Vector3(3.6 + sin(i * 1.9) * 1.7, 0, -3.2 + cos(i * 1.9) * 2.8)
		point.y = woodland.ground_at(point) - 0.15
		seeds.append(Bird.ellipsoid(self, point, Vector3(0.13, 0.07, 0.22), Color("ead195")))
	for i in range(6):
		var animal := Bird.new()
		add_child(animal)
		animal.build("sparrow" if i < 5 else "kingfisher")
		animal.scale = Vector3.ONE * (0.68 + float(i % 3) * 0.12)
		flock.append(animal)
	kite = Bird.new()
	add_child(kite)
	kite.build("hawk")
	kite.scale = Vector3.ONE * 1.75
	kite.position = Vector3(42, 13, -96)
	make_prospect("sparrow", "Female", Vector3(5.8, 0.42, 2.0))
	make_prospect("sparrow", "Male", Vector3(-7.9, 0.42, 4.0))
	make_prospect("kingfisher", "Female", Vector3(42.2, 0.47, -123.5))
	make_prospect("kingfisher", "Male", Vector3(41, 0.47, -114))
	for z in [-181.0, 272.0, -517.0]:
		var predator := Node3D.new()
		add_child(predator)
		predator.position = Vector3(water.river_center(z), -1.48, z)
		predator.set_meta("pool", z)
		predator.set_meta("alarm", 0.0)
		Bird.ellipsoid(predator, Vector3.ZERO, Vector3(0.76, 0.56, 2.15), Color("526a44"))
		Bird.ellipsoid(predator, Vector3(0, 0.04, -0.89), Vector3(0.53, 0.30, 0.61), Color("728259"))
		Bird.ellipsoid(predator, Vector3(0, 0.38, 0.14), Vector3(0.12, 0.51, 0.72), Color("455b49"))
		Bird.ellipsoid(predator, Vector3(0, 0, 1.08), Vector3(0.12, 0.71, 0.39), Color("455b49"))
		river_predators.append(predator)

func make_prospect(species: String, sex: String, at: Vector3) -> void:
	var bird := Bird.new()
	add_child(bird)
	bird.build(species)
	bird.position = at
	bird.set_meta("species", species)
	bird.set_meta("sex", sex)
	bird.set_meta("perch", at)
	prospects.append(bird)

func seed_prospects_near(species: String, home: Vector3) -> void:
	var index := 0
	for sex in ["Female", "Male"]:
		var at := home + Vector3(5.2 if index == 0 else -5.2, 0, 6.8 + index * 2.1)
		if water.water_at(at):
			at = water.bank_point(at, 2.6)
		at.y = water.ground_at(at) + 0.36
		var nearby: Node3D
		for bird in prospects:
			if bird.get_meta("species") == species and bird.get_meta("sex") == sex:
				nearby = bird
				break
		if is_instance_valid(nearby):
			nearby.set_meta("perch", at)
			nearby.position = at
		else:
			make_prospect(species, sex, at)
		index += 1

func simulate(delta: float, time: float, hunter: Node3D = null) -> void:
	for i in range(insects.size()):
		var loop := time * (1.5 + (i % 3) * 0.42) + i * 1.8
		insects[i].position = FORAGE[floori(i / 3.0)] + Vector3(cos(loop) * 2.5, 0.9 + sin(loop * 1.4) * 0.58, sin(loop) * 1.7)
	for i in range(worms.size()):
		var worm := worms[i]
		worm.rotation.y = sin(time * 2.5 + i) * 0.56
		if not worm.visible and time >= float(worm.get_meta("returns", INF)):
			worm.show()
	for i in range(fish.size()):
		var swimmer := fish[i]
		var pool := -105.0 - floorf(i / 4.0) * 15.0
		var beat := time * (0.54 + i % 3 * 0.095) + i * 1.93
		var z := pool + cos(beat) * 6.1
		var x: float = water.river_center(z) + sin(beat) * (1.65 + i % 4 * 0.27)
		var target := Vector3(x, -0.63 - (i % 3) * 0.44 + sin(beat * 1.6) * 0.14, z)
		var avoid: Vector3 = swimmer.get_meta("avoidance", Vector3.ZERO)
		if is_instance_valid(hunter) and hunter.position.y < 0.55 and hunter.position.distance_to(swimmer.position) < 3.0:
			var away := (swimmer.position - hunter.position).normalized()
			away.y = -0.48
			avoid = avoid.move_toward(away * 1.8, delta * 3.2)
		else:
			avoid = avoid.move_toward(Vector3.ZERO, delta * 0.9)
		swimmer.set_meta("avoidance", avoid)
		target += avoid
		target.x = clampf(target.x, water.river_center(target.z) - 3.6, water.river_center(target.z) + 3.6)
		target.y = clampf(target.y, -2.42, -0.30)
		var step := target - swimmer.position
		swimmer.position = target
		if Vector2(step.x, step.z).length_squared() > 0.00001:
			swimmer.rotation.y = atan2(-step.x, -step.z)
		swimmer.get_child(1).rotation.y = sin(time * 14.0 + i) * 0.29
		if not swimmer.visible and time >= float(swimmer.get_meta("returns", INF)):
			swimmer.show()
	var hunt := Vector3(36 + cos(time * 0.34) * 22, 13 + sin(time * 0.55) * 4, -108 + sin(time * 0.32) * 17)
	chase_clock = fmod(time + 13.0, 23.0)
	caught_cooldown = maxf(0.0, caught_cooldown - delta)
	for i in range(flock.size()):
		var bird := flock[i]
		var glen := Vector3(-37.0 + (i % 3) * 30, 0, -19.0 - floorf(i / 3.0) * 58)
		var angle := time * 0.34 + i * 2.1
		var target := glen + Vector3(cos(angle) * 10, 1.0 + 10.2 * pow(maxf(0, sin(angle)), 2.0), sin(angle) * 14)
		if water.night:
			if not bird.has_meta("roost"):
				var roost: Vector3 = glen + Vector3(0, 0, 5)
				roost.y = water.ground_at(roost) + 0.03
				var nearest := 16.0
				for perch: Vector3 in water.branches_near(roost):
					var distance := perch.distance_to(roost)
					if distance < nearest:
						nearest = distance
						bird.set_meta("roost", perch)
				if not bird.has_meta("roost"):
					bird.set_meta("roost", roost)
			var roost: Vector3 = bird.get_meta("roost")
			move_bird(bird, roost, 6.5, delta)
			if bird.position.distance_squared_to(roost) < 0.05:
				bird.pose(delta, false, 0.0)
				bird.rotation.x = -0.17
			continue
		bird.rotation.x = 0.0
		if i < 2:
			var seed_index := i * 11 + posmod(floori(time / 16.0), 11)
			var meal := seeds[seed_index]
			var meal_clock := fmod(time + i * 3.0, 16.0)
			if meal_clock > 11.0 and meal.visible:
				target = meal.position + Vector3.UP * 0.18
				if bird.position.distance_to(target) < 0.37:
					meal.hide()
					meal.set_meta("returns", time + 55.0)
			elif not meal.visible and time >= float(meal.get_meta("returns", INF)):
				meal.show()
		if i == 5:
			target = Vector3(water.river_center(-108.0) + sin(time) * 3.1, 0.85 + absf(sin(time * 0.66)) * 2.3, -108.0 + cos(time * 0.64) * 5.6)
			if chase_clock > 15.0 and caught_cooldown == 0.0:
				hunt = bird.position + Vector3.UP * 0.22
				if kite.position.distance_to(bird.position) < 1.25:
					caught_cooldown = 11.0
			bird.visible = caught_cooldown == 0.0
		elif bird.position.distance_to(kite.position) < 6.0:
			var escape := (bird.position - kite.position).normalized()
			target = bird.position + escape * 10.0 + Vector3.UP * 3.1
		move_bird(bird, target, 5.7, delta)
	if water.night:
		hunt = Vector3(43, 5.6, -125)
	move_bird(kite, hunt, 8.0 if water.night else 12.6, delta)
	if water.night and kite.position.distance_squared_to(hunt) < 0.05:
		kite.pose(delta, false, 0.0)
	for prospect in prospects:
		if prospect.get_meta("bonded", false):
			continue
		var perch: Vector3 = prospect.get_meta("perch")
		var wander := Vector3(sin(time * 0.8 + perch.x) * 0.82, 0, cos(time * 0.8 + perch.z) * 0.69)
		move_bird(prospect, perch if water.night else perch + wander, 1.7, delta)
		if water.night:
			prospect.pose(delta, false, 0.0)

func move_bird(bird: Node3D, target: Vector3, speed: float, delta: float) -> void:
	var heading := target - bird.position
	if Vector2(heading.x, heading.z).length_squared() > 0.002:
		bird.rotation.y = lerp_angle(bird.rotation.y, atan2(-heading.x, -heading.z), minf(1.0, delta * 5.2))
	bird.position = bird.position.move_toward(target, speed * delta)
	bird.pose(delta, bird.position.y > 0.95, 0.28)

func take_worm(index: int, time: float) -> void:
	worms[index].hide()
	worms[index].set_meta("returns", time + 24.0)

func find_fish(origin: Vector3, facing: Vector3, reach: float) -> Node3D:
	var nearest: Node3D
	var closest := reach
	for swimmer in fish:
		if not swimmer.visible:
			continue
		var offset := swimmer.position - origin
		var horizontal := Vector3(offset.x, 0, offset.z)
		if offset.length() < closest and (horizontal.length() < 0.65 or horizontal.normalized().dot(facing) > 0.27):
			nearest = swimmer
			closest = offset.length()
	return nearest

func catch_fish(swimmer: Node3D, time: float) -> void:
	swimmer.hide()
	swimmer.set_meta("returns", time + 28.0)

func forage_at(at: Vector3, time: float) -> String:
	for i in range(worms.size()):
		if worms[i].visible and at.distance_to(worms[i].position) < 1.05:
			take_worm(i, time)
			return "worm"
	for seed_piece in seeds:
		if seed_piece.visible and at.distance_to(seed_piece.position) < 0.87:
			seed_piece.hide()
			seed_piece.set_meta("returns", time + 55.0)
			return "seed"
	return ""

func courtship_candidate(species: String, player_sex: String, at: Vector3, radius: float) -> Node3D:
	var selected: Node3D
	var distance := radius
	for bird in prospects:
		if bird.get_meta("species") != species or bird.get_meta("sex") == player_sex or bird.get_meta("bonded", false):
			continue
		if bird.position.distance_to(at) < distance:
			selected = bird
			distance = bird.position.distance_to(at)
	return selected

func simulate_water_hunt(delta: float, time: float, bird_position: Vector3) -> void:
	water_threat = 0.0
	water_strike = false
	for predator in river_predators:
		var pool: float = predator.get_meta("pool")
		var z := pool + sin(time * 0.17 + pool) * 8.4
		var target := Vector3(water.river_center(z) + sin(time * 0.51) * 1.03, -1.64, z)
		var active_hunt := fmod(time + absf(pool) * 0.21, 27.0) > 18.0
		var exposure: float = predator.get_meta("alarm")
		if active_hunt and bird_position.y < 0.26 and predator.position.distance_to(bird_position) < 6.2 and absf(water.current_at(bird_position).z) > 0.1:
			exposure = minf(2.0, exposure + delta)
			if exposure > 0.85:
				target = bird_position + Vector3.DOWN * 0.27
				if exposure > 1.12 and predator.position.distance_to(bird_position) < 0.72:
					water_strike = true
					exposure = 0.0
			water_threat = maxf(water_threat, exposure / 2.0)
		else:
			exposure = maxf(0.0, exposure - delta * 1.45)
		predator.set_meta("alarm", exposure)
		var direction := target - predator.position
		if Vector2(direction.x, direction.z).length_squared() > 0.01:
			predator.rotation.y = lerp_angle(predator.rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 3.7))
		predator.position = predator.position.move_toward(target, delta * (6.6 if exposure > 0.85 else 1.6))
