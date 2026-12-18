extends Node3D

const Bird = preload("res://bird.gd")
const Woods = preload("res://woodland.gd")
const Habitats = preload("res://habitats.gd")
const FORAGE := [Vector3(-6, 0.13, 5), Vector3(7, 0.13, -6), Vector3(-9, 0.13, -13)]

var game: Node3D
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


func populate(woodland: Node3D) -> void:
	water = woodland
	for i in range(FORAGE.size()):
		var worm := Node3D.new()
		add_child(worm)
		worm.position = FORAGE[i]
		worm.position.y = woodland.ground_at(worm.position) - 0.29
		for j in range(7):
			Bird.ellipsoid(worm, Vector3(j * 0.1 - 0.3, sin(j * 0.9) * 0.066, cos(j * 0.7) * 0.099), Vector3(0.16, 0.13, 0.133), Color("df9c82"))
		worms.append(worm)
		for j in range(11):
			var angle := j * 2.4
			var scatter := Vector3(cos(angle) * (0.45 + j * 0.16), -0.11, sin(angle) * (0.45 + j * 0.16))
			var spot: Vector3 = FORAGE[i] + scatter
			spot.y = woodland.ground_at(spot) - 0.33
			var seed_piece := Bird.ellipsoid(self, spot, Vector3(0.11, 0.055, 0.18), Color("ead195"))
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
		swimmer.set_meta("species", "fish")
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
		point.y = woodland.ground_at(point) - 0.325
		seeds.append(Bird.ellipsoid(self, point, Vector3(0.13, 0.07, 0.22), Color("ead195")))
	populate_flock()
	make_prospect("sparrow", "Female", Vector3(5.8, 0.42, 2.0))
	make_prospect("sparrow", "Male", Vector3(-7.9, 0.42, 4.0))
	make_prospect("kingfisher", "Female", Vector3(42.2, 0.47, -123.5))
	make_prospect("kingfisher", "Male", Vector3(41, 0.47, -114))
	var pools := [-181.0, 272.0, -517.0]
	pools.shuffle()
	var expected := pools.size() * Habitats.WILDLIFE_DENSITY
	for z in pools.slice(0, floori(expected + randf())):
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
	routines[bird] = Routine.new(species)

func seed_prospects_near(species: String, home: Vector3) -> void:
	var index := 0
	for sex in ["Female", "Male"]:
		if is_instance_valid(game) and sex == game.player_sex:
			continue
		var at := home + Vector3(5.2 if index == 0 else -5.2, 0, 6.8 + index * 2.1)
		if water.water_at(at):
			at = water.bank_point(at, 2.6)
		at.y = water.ground_at(at) + 0.36
		var nearby: Node3D
		for bird in prospects:
			if bird.get_meta("species") == species and bird.get_meta("sex") == sex:
				nearby = bird
				break
		for slot in vacancies.duplicate():
			if slot.kind == species and slot.sex == sex:
				vacancies.erase(slot)
		if is_instance_valid(nearby):
			nearby.set_meta("perch", at)
			nearby.position = at
			routines[nearby] = Routine.new(species)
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
	update_flock(delta, time)

class Routine:
	var kind: String
	var pace := 6.0
	var goal := Vector3.INF
	var action := "explore"
	var pause := 0.0
	var scan := 0.0
	var alert := 0.0
	var hunt_after := 0.0
	var quarry: Node3D
	var food: Node3D
	var call_spot := Vector3.INF
	var call_time := 0.0
	var courage := 0.0
	var heading := 0.0

	func _init(species: String) -> void:
		kind = species
		courage = randf_range(0.7, 1.3)
		heading = randf_range(0.0, TAU)
		hunt_after = randf_range(3.0, 18.0)
		scan = randf() * 0.18

const RAPTORS := ["goshawk", "owl", "falcon", "eagle", "hawk", "kestrel", "harrier"]
var routines: Dictionary[Node3D, Routine] = {}
var vacancies: Array[Dictionary] = []
var clock := 0.0

func populate_flock() -> void:
	# Include the four courtship birds and the roaming hawk in the budget.
	var songbirds := ["finch", "jay", "woodpecker", "swallow", "thrush", "raven", "kingfisher", "sparrow", "swift", "dove", "magpie", "oriole"]
	var hunters := RAPTORS.duplicate()
	hunters.erase("hawk")
	songbirds.shuffle()
	hunters.shuffle()
	var species := songbirds.slice(0, roundi((songbirds.size() + 4) * Habitats.WILDLIFE_DENSITY) - 4)
	species.append_array(hunters.slice(0, roundi(RAPTORS.size() * Habitats.WILDLIFE_DENSITY) - 1))
	species.shuffle()
	for i in range(species.size()):
		var perch := Vector3(randf_range(-14, 14), 0, -5.0 - 98.6 * i / (species.size() - 1))
		if species[i] == "kingfisher":
			perch = Woods.NEW_NEST
		make_wild_bird(species[i], perch)
	kite = make_wild_bird("hawk", Vector3(42, 0, -96))
	kite.scale = Vector3.ONE * 1.65

func make_wild_bird(kind: String, home: Vector3) -> Node3D:
	var bird := Bird.new()
	add_child(bird)
	bird.build(kind)
	bird.set_meta("species", kind)
	bird.set_meta("kind", kind)
	bird.set_meta("perch", home)
	bird.scale = Vector3.ONE * (1.24 if kind in RAPTORS else randf_range(0.71, 0.96))
	bird.position = home + Vector3(randf_range(-6.0, 6.0), 0, randf_range(-5.0, 5.0))
	bird.position.y = water.ground_at(bird.position) + randf_range(3.0, 11.0)
	routines[bird] = Routine.new(kind)
	if kind != "hawk":
		flock.append(bird)
	return bird

func lose_bird(bird: Node3D) -> void:
	if not is_instance_valid(bird) or not (bird in prospects or bird in flock):
		return
	vacancies.append({
		"at": bird.get_meta("perch"),
		"kind": bird.get_meta("species"),
		"sex": bird.get_meta("sex", ""),
		"return_at": clock + randf_range(13.0, 28.0)
	})
	routines.erase(bird)
	prospects.erase(bird)
	flock.erase(bird)
	bird.hide()
	bird.queue_free()

func update_flock(delta: float, time: float) -> void:
	clock = time
	for slot in vacancies.duplicate():
		if time < slot.return_at:
			continue
		vacancies.erase(slot)
		if slot.sex == "":
			make_wild_bird(slot.kind, slot.at)
		else:
			make_prospect(slot.kind, slot.sex, slot.at)
			prospects.back().position += Vector3(randf_range(-10.0, 10.0), 8, 4)
	for seed_piece in seeds:
		if not seed_piece.visible and time >= float(seed_piece.get_meta("returns", INF)):
			seed_piece.show()
	for bird in flock.duplicate():
		if not bird.is_queued_for_deletion() and (not is_instance_valid(game) or bird.position.distance_squared_to(game.player.position) < 22500.0):
			roam(bird, bird.get_meta("perch"), delta)
	roam(kite, kite.get_meta("perch"), delta)
	for bird in prospects.duplicate():
		if not bird.get_meta("bonded", false) and not bird.is_queued_for_deletion() and (not is_instance_valid(game) or bird.position.distance_squared_to(game.player.position) < 22500.0):
			roam(bird, bird.get_meta("perch"), delta)

func choose_perch(at: Vector3, range_limit: float) -> Vector3:
	var choice := Vector3.INF
	var best := range_limit
	for site: Vector3 in water.branches_near(at):
		var distance := site.distance_to(at)
		if distance < best and distance > 1.8:
			best = distance
			choice = site
	return choice

func plan_route(bird: Node3D, routine: Routine, home: Vector3) -> void:
	var kind := routine.kind
	var raptor := kind in RAPTORS
	var roll := randf()
	routine.heading += randf_range(0.85, 4.9)
	var heading := Vector3.FORWARD.rotated(Vector3.UP, routine.heading)
	var radius := randf_range(4.5, 15.0)
	if raptor:
		radius *= 1.9
	elif bird.get_meta("bonded", false):
		radius *= 0.65
	var goal := home + heading * radius
	var altitude := randf_range(1.7, 6.8)
	routine.pace = randf_range(5.0, 8.2)
	routine.action = "explore"
	routine.food = null
	if raptor or kind in ["raven", "magpie"]:
		routine.action = "soar"
		routine.pace = randf_range(8.8, 14.0)
		altitude = randf_range(5.0, 14.0)
		if kind == "harrier":
			altitude = randf_range(1.2, 4.5)
		elif kind == "kestrel":
			routine.action = "hover"
			altitude = randf_range(4.0, 8.0)
		elif kind == "eagle":
			altitude = randf_range(10.0, 19.0)
	elif kind in ["swallow", "swift"]:
		routine.action = "skim"
		routine.pace = randf_range(13.0, 18.0) if kind == "swift" else randf_range(10.0, 15.0)
		altitude = randf_range(0.55, 3.2)
	elif kind == "kingfisher":
		if roll < 0.42:
			for swimmer in fish:
				if swimmer.visible and swimmer.position.distance_to(home) < 22.0:
					routine.food = swimmer
					routine.action = "fish"
					routine.pace = 11.5
					routine.goal = swimmer.position
					return
		altitude = randf_range(1.0, 4.0)
	elif roll < (0.56 if kind in ["finch", "sparrow", "thrush", "dove"] else 0.24):
		routine.action = "forage"
		altitude = 0.02
		if water.water_at(goal):
			goal = water.bank_point(goal, 1.5)
		for seed_piece in seeds:
			if seed_piece.visible and seed_piece.position.distance_squared_to(goal) < 12.0:
				goal = seed_piece.position
				routine.food = seed_piece
				break
	if kind in ["woodpecker", "oriole"] or roll > 0.82:
		var perch := choose_perch(goal, 10.0)
		if perch.is_finite():
			routine.goal = perch
			routine.action = "tap" if kind == "woodpecker" else "watch"
			return
	goal.y = water.ground_at(goal) + altitude
	routine.goal = goal

func find_threat(bird: Node3D, radius: float) -> Node3D:
	var nearest: Node3D
	if is_instance_valid(game):
		nearest = game.wildlife.nearest_hunter(bird.position, radius)
		if nearest == game.player and (bird == game.mate or bird == game.courtship or bird.get_meta("species", "") == game.species):
			nearest = null
		if is_instance_valid(nearest):
			radius = nearest.position.distance_to(bird.position)
		if game.is_raptor() and not (game.species == "owl" and game.skill_timer > 0.0) and bird != game.mate and game.courtship != bird and bird.get_meta("species", "") != game.species:
			var gap := bird.position.distance_to(game.player.position)
			if gap < radius:
				nearest = game.player
				radius = gap
	for predator: Node3D in flock + [kite]:
		if predator == bird or not routines.has(predator):
			continue
		var state := routines[predator]
		if state.quarry == bird and bird.position.distance_to(predator.position) < radius:
			return predator
	return nearest

func hunt(bird: Node3D, state: Routine, delta: float) -> bool:
	if not is_instance_valid(game) or not game.started or clock < state.hunt_after or bird.position.distance_squared_to(game.player.position) > 22500.0:
		return false
	if not is_instance_valid(state.quarry) or state.quarry.is_queued_for_deletion() or not state.quarry.is_visible_in_tree():
		var range_limit := 28.0
		state.quarry = null
		for prey: Node3D in game.wildlife.prey_for(state.kind):
			if not is_instance_valid(prey) or prey == bird or prey.is_queued_for_deletion() or not prey.is_visible_in_tree():
				continue
			if not preload("res://diet.gd").can_hunt(state.kind, prey) or game.wildlife.is_mobbing(prey):
				continue
			var gap := prey.position.distance_to(bird.position)
			if gap < range_limit and prey.position.distance_to(bird.get_meta("perch")) < 44.0:
				range_limit = gap
				state.quarry = prey
		if state.quarry == null:
			state.hunt_after = clock + randf_range(1.0, 2.8)
			return false
		state.alert = randf_range(2.1, 4.0)
	var prey := state.quarry
	var point := prey.position
	if preload("res://diet.gd").kind(prey) == "fish":
		point.y = 0.12
	var offset := point - bird.position
	state.alert -= delta
	if state.alert <= 0 or offset.length() < 1.05:
		if offset.length() < 1.05 and game.wildlife.capture(prey):
			game.wildlife.award_kill(bird)
		state.quarry = null
		state.hunt_after = clock + randf_range(18, 38)
		state.goal = Vector3.INF
		return false
	var lead: Vector3 = prey.get_meta("velocity", Vector3.ZERO)
	var aim := point + lead.limit_length(13.0) * minf(offset.length() * 0.024, 0.3)
	move_bird(bird, aim, 21.0 if state.kind == "falcon" else 15.5, delta)
	bird.rotation.x = clampf(offset.normalized().y, -0.85, 0.42)
	return true

func roam(bird: Node3D, home: Vector3, delta: float) -> void:
	if not routines.has(bird):
		routines[bird] = Routine.new(bird.get_meta("species", "sparrow"))
	var state := routines[bird]
	var before := bird.position
	update_routine(bird, state, home, delta)
	bird.set_meta("velocity", (bird.position - before) / maxf(delta, 0.001))

func update_routine(bird: Node3D, state: Routine, home: Vector3, delta: float) -> void:
	if is_instance_valid(game) and game.wildlife.is_mobbing(bird):
		return
	if is_instance_valid(game) and game.wildlife.diverted(bird, delta):
		state.quarry = null
		state.hunt_after = clock + 3.0
		return
	var raptor := state.kind in RAPTORS
	state.scan -= delta
	if state.scan <= 0.0 and not raptor:
		state.scan = randf_range(0.11, 0.24)
		var hunter := find_threat(bird, 9.0 * state.courage)
		if is_instance_valid(hunter):
			if state.alert <= 0.0 or bird.position.distance_to(state.goal) < 1.0:
				state.goal = game.wildlife.escape_goal(bird.position, hunter)
				state.goal += Vector3(randf_range(-2, 2), randf_range(0.1, 2.1), randf_range(-2, 2))
			state.alert = 1.2
			state.action = "evade"
			state.pause = 0.0
	if not raptor and state.alert > 0.0:
		state.alert -= delta
		move_bird(bird, state.goal, 13.0 * state.courage, delta)
		return
	if clock < state.call_time:
		move_bird(bird, state.call_spot, 8.5, delta)
		if bird.position.distance_to(state.call_spot) < 0.25:
			bird.pose(delta, false, 0.0)
			bird.rotation.x = sin(clock * 6.5) * 0.13
		return
	var asleep: bool = water.night != (state.kind == "owl")
	bird.set_meta("roosting", asleep)
	if asleep:
		if state.action != "sleep":
			state.action = "sleep"
			state.quarry = null
			state.goal = choose_perch(home, 20.0)
			if not state.goal.is_finite():
				state.goal = home
				state.goal.y = water.ground_at(home)
		move_bird(bird, state.goal, 8.0, delta)
		if bird.position.distance_to(state.goal) < 0.18:
			bird.pose(delta, false, 0.0)
			bird.rotation.x = -0.2
		return
	if raptor and hunt(bird, state, delta):
		return
	if state.action in ["sleep", "evade"]:
		state.goal = Vector3.INF
	if state.pause > 0.0:
		state.pause -= delta
		bird.pose(delta, state.action == "hover", 0.8)
		if state.action in ["tap", "forage"]:
			bird.rotation.x = -absf(sin(clock * (12.0 if state.action == "tap" else 6.0))) * 0.57
		else:
			bird.rotation.y += sin(clock * 4.6 + state.heading) * delta * 1.8
		return
	if not state.goal.is_finite():
		plan_route(bird, state, home)
	if state.action == "fish" and is_instance_valid(state.food):
		state.goal = state.food.position + Vector3.UP * 0.19
	var gap := bird.position.distance_to(state.goal)
	var previous_yaw := bird.rotation.y
	var target := state.goal
	if gap > 2.0 and state.action not in ["skim", "fish"]:
		target.y = maxf(target.y, water.ground_at(bird.position) + minf(2.8, gap * 0.30))
	move_bird(bird, target, state.pace, delta)
	var bank := wrapf(bird.rotation.y - previous_yaw, -PI, PI)
	bird.rotation.z = lerpf(bird.rotation.z, clampf(bank / maxf(delta, 0.001) * 0.12, -0.52, 0.52), minf(1.0, delta * 6.0))
	bird.rotation.x = clampf((target.y - bird.position.y) * 0.16, -0.64, 0.42)
	if state.action == "soar" and gap > 4.0:
		bird.flight_pose(true, true, false, 0.0)
	if bird.position.distance_to(state.goal) > 0.35:
		return
	if is_instance_valid(state.food) and state.food.visible and bird.position.distance_to(state.food.position) < 0.85:
		if state.action == "fish":
			catch_fish(state.food, clock)
		else:
			state.food.hide()
			state.food.set_meta("returns", clock + 29.0)
	if state.action in ["tap", "watch", "forage", "hover"]:
		state.pause = randf_range(0.65, 2.6)
	state.goal = Vector3.INF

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
	if is_instance_valid(selected):
		var state := routines[selected]
		state.call_spot = at + Vector3(1.6, 0, -0.4)
		state.call_spot.y = water.ground_at(state.call_spot)
		if water.water_at(state.call_spot):
			state.call_spot = water.bank_point(state.call_spot, 1.5)
			state.call_spot.y = water.ground_at(state.call_spot)
		state.call_time = clock + 9.0
		state.goal = Vector3.INF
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
