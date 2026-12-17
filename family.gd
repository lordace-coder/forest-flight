extends RefCounted

const Bird = preload("res://bird.gd")

enum Task { REST, GATHER, RETURN_TWIG, SCOUT, RETURN_FOOD, INCUBATE }

var game: Node3D
var home := Vector3.INF
var task := Task.REST
var rest_time := 0.0
var gathered := 0
var in_beak: Node3D
var food: Node3D
var twig_supply: Node3D
var site_visual: Node3D
var incubation := 0.0
var chicks_ready := false

func setup(owner: Node3D) -> void:
	game = owner

func reset() -> void:
	home = Vector3.INF
	task = Task.REST
	rest_time = 0.0
	gathered = 0
	incubation = 0.0
	chicks_ready = false
	clear_payload()
	if is_instance_valid(twig_supply):
		twig_supply.queue_free()
	twig_supply = null
	food = null
	site_visual = null

func pick_site(at: Vector3) -> void:
	if home.is_finite():
		return
	home = at
	site_visual = Node3D.new()
	game.world.add_child(site_visual)
	site_visual.position = home
	if game.player_sex == "Female":
		for i in range(3):
			place_twig()
		lay_eggs()
		game.show_message("You laid eggs. Return to the nest to brood while your mate forages.")
	else:
		task = Task.GATHER
		game.show_message("Nest site chosen. Your mate will gather twigs and lay the eggs.")

func step(delta: float) -> void:
	if not is_instance_valid(game.mate):
		return
	if home.is_finite() and game.mate_bond >= 2:
		move_mate(delta)
	else:
		var mate: Node3D = game.mate
		var perch: Vector3 = mate.get_meta("perch", mate.position)
		move_companion(mate, perch, 3.0, delta)
	update_incubation(delta)
	update_chicks(delta)

func move_mate(delta: float) -> void:
	var mate: Node3D = game.mate
	var anchor := home
	var at_nest := anchor + Vector3(0.71, 0.28, 0.13)
	var nestkeeper: bool = mate.get_meta("sex") == "Female"
	var hunter: Node3D = game.wildlife.nearest_hunter(mate.position, 10.0)
	if is_instance_valid(hunter) and not (nestkeeper and not game.clutch.is_empty()):
		var refuge: Vector3 = mate.get_meta("refuge", Vector3.INF)
		if not refuge.is_finite() or mate.position.distance_to(refuge) < 0.48:
			refuge = game.wildlife.escape_goal(mate.position, hunter)
			mate.set_meta("refuge", refuge)
		move_companion(mate, refuge, 11.2, delta)
		return
	if mate.has_meta("refuge"):
		mate.remove_meta("refuge")
	if game.world.night and task not in [Task.RETURN_TWIG, Task.RETURN_FOOD]:
		move_companion(mate, at_nest, 6.1, delta)
		return
	if nestkeeper and not game.eggs_laid:
		var patch := foraging_spot(anchor, gathered)
		if task != Task.RETURN_TWIG:
			if not is_instance_valid(twig_supply) or twig_supply.is_queued_for_deletion():
				twig_supply = Bird.ellipsoid(game.world, patch - Vector3.UP * 0.11, Vector3(0.74, 0.085, 0.13), Color("b39466"))
			if move_companion(mate, patch, 7.5, delta):
				twig_supply.queue_free()
				twig_supply = null
				set_payload("twig")
				task = Task.RETURN_TWIG
		elif move_companion(mate, at_nest, 7.4, delta):
			clear_payload()
			place_twig()
			task = Task.GATHER
			if gathered >= 3:
				lay_eggs()
				game.show_message("Your mate built the nest and is incubating two eggs.")
		return
	if nestkeeper and not game.clutch.is_empty():
		task = Task.INCUBATE
		move_companion(mate, at_nest, 6.0, delta)
		return
	match task:
		Task.SCOUT:
			if not is_instance_valid(hungry_chick()):
				task = Task.REST
				return
			if not is_instance_valid(food):
				food = select_food(anchor, gathered)
			if not is_instance_valid(food):
				task = Task.REST
				rest_time = 3.0
				return
			if not food.visible:
				food = null
				return
			var target := food.position + Vector3.UP * 0.24
			if move_companion(mate, target, 8.7 if game.species == "kingfisher" else 6.9, delta):
				var kind: String = food.get_meta("family_food", "fish")
				consume_patch(food, kind)
				food = null
				set_payload(kind)
				task = Task.RETURN_FOOD
		Task.RETURN_FOOD:
			if move_companion(mate, at_nest, 8.1, delta):
				clear_payload()
				var youngest := hungry_chick()
				if is_instance_valid(youngest):
					feed_chick(youngest)
				gathered += 1
				task = Task.REST
				rest_time = 4.0
		_:
			rest_time -= delta
			var post := foraging_spot(anchor, 1) if game.chicks.is_empty() or not is_instance_valid(hungry_chick()) else at_nest
			move_companion(mate, post, 5.4, delta)
			if rest_time <= 0.0 and is_instance_valid(hungry_chick()):
				task = Task.SCOUT

func move_companion(bird: Node3D, target: Vector3, speed: float, delta: float) -> bool:
	var difference := target - bird.position
	var heading := Vector3(difference.x, 0, difference.z)
	if heading.length_squared() > 0.002:
		bird.rotation.y = lerp_angle(bird.rotation.y, atan2(-heading.x, -heading.z), 1.0 - exp(-6.0 * delta))
	var height: float = game.world.ground_at(bird.position)
	var step := bird.position.move_toward(target, speed * delta)
	if difference.length() > 4.0:
		step.y = maxf(step.y, height + 0.62)
	bird.position = step
	var reached := bird.position.distance_to(target) < 0.46
	var walking := (bird.position.y - height < 0.42) and target.y - height < 0.5
	if walking:
		bird.flight_pose(false, false, false, 0.0, 0.0 if reached else 2.1, game.elapsed)
	else:
		bird.pose(delta, not reached, 0.31)
	return reached

func foraging_spot(anchor: Vector3, sequence: int) -> Vector3:
	var angle := float(sequence) * 1.93 + 0.34
	var at := anchor + Vector3(cos(angle) * 13.5, 0, sin(angle) * 13.5)
	if game.world.water_at(at):
		at = game.world.bank_point(at, 2.7)
	at.y = game.world.ground_at(at) + 0.07
	return at

func select_food(anchor: Vector3, sequence: int) -> Node3D:
	if game.species == "kingfisher":
		var selected: Node3D
		var distance := 75.0
		for fish: Node3D in game.ecology.fish:
			if fish.visible and fish.position.distance_to(anchor) < distance:
				selected = fish
				distance = fish.position.distance_to(anchor)
		var river: Node3D = game.wildlife.closest_fish(anchor, distance)
		return river if is_instance_valid(river) else selected
	var spot := foraging_spot(anchor, sequence)
	var kind := "seed" if game.species == "sparrow" else "worm"
	var patch: Node3D = game.draw_food(game.world, spot, kind)
	patch.scale = Vector3.ONE * 2.0
	patch.set_meta("family_food", kind)
	patch.set_meta("kind", kind)
	game.food_drops.append(patch)
	return patch

func consume_patch(patch: Node3D, kind: String) -> void:
	if kind == "fish":
		game.ecology.catch_fish(patch, game.elapsed)
	else:
		game.food_drops.erase(patch)
		patch.queue_free()

func set_payload(kind: String) -> void:
	clear_payload()
	if kind == "twig":
		in_beak = Bird.ellipsoid(game.mate, Vector3(0, 0.15, -0.84), Vector3(0.64, 0.09, 0.11), Color("c29c66"))
	else:
		in_beak = game.draw_food(game.mate, Vector3(0, 0.11, -0.91), kind)

func clear_payload() -> void:
	if is_instance_valid(in_beak):
		in_beak.queue_free()
	in_beak = null

func place_twig() -> void:
	var angle := gathered * TAU / 3.0
	for i in range(3):
		var bearing := angle + i * 0.58
		var twig := Bird.ellipsoid(site_visual, Vector3(cos(bearing) * 0.38, -0.07 + i * 0.015, sin(bearing) * 0.38), Vector3(0.74, 0.11, 0.13), Color("9b784e"))
		twig.rotation.y = PI / 2.0 - bearing
	gathered += 1

func lay_eggs() -> void:
	game.eggs_laid = true
	incubation = 0.0
	for i in range(2):
		var at := home + Vector3(-0.23 + 0.45 * i, 0.17, 0.07)
		var egg := Bird.ellipsoid(game.world, at, Vector3(0.23, 0.34, 0.24), Color("ebefd5"))
		game.clutch.append(egg)

func update_incubation(delta: float) -> void:
	if game.clutch.is_empty():
		return
	var sitting: bool = (game.mate.position.distance_to(home) < 2.0) if game.player_sex == "Male" else (game.player.position.distance_to(home) < 2.3 and game.motion.length() < 1.2)
	incubation += delta * (1.0 if sitting else 0.18)
	if incubation < 12.0:
		return
	for egg: Node3D in game.clutch:
		var chick: Node3D = game.make_bird(game.species, egg.position + Vector3.UP * 0.02, 0.43)
		chick.set_meta("meals", 0)
		chick.set_meta("home", egg.position)
		chick.set_meta("age", 0.0)
		chick.set_meta("brood_index", game.chicks.size())
		var call := AudioStreamPlayer3D.new()
		chick.add_child(call)
		call.stream = game.wildlife.call_sounds[game.species]
		call.pitch_scale = 1.32
		call.max_distance = 16.0
		call.unit_size = 4.0
		call.volume_db = -18.0
		chick.set_meta("call", call)
		chick.set_meta("next_call", 2.0 + game.chicks.size() * 2.8)
		game.chicks.append(chick)
		egg.queue_free()
	game.clutch.clear()
	game.show_message("Your chicks hatched. Bring them food to help them grow and fly.")

func hungry_chick() -> Node3D:
	var youngest: Node3D
	var fewest := 3
	for chick: Node3D in game.chicks:
		var meals: int = chick.get_meta("meals", 0)
		if meals < fewest:
			youngest = chick
			fewest = meals
	return youngest

func feed_chick(chick: Node3D) -> void:
	var meals: int = chick.get_meta("meals", 0) + 1
	chick.set_meta("meals", meals)
	if meals == 3:
		chick.set_meta("departure_age", maxf(22.0, float(chick.get_meta("age", 0.0)) + 10.0))
	chick.scale = Vector3.ONE * minf(0.94, 0.43 + 0.165 * meals)
	if meals >= 2 and not chicks_ready:
		chicks_ready = true
		game.show_message("A chick fledged. Return to its nest to begin another generation.")

func update_chicks(delta: float) -> void:
	for chick: Node3D in game.chicks.duplicate():
		var age: float = float(chick.get_meta("age", 0.0)) + delta
		chick.set_meta("age", age)
		var meals: int = chick.get_meta("meals", 0)
		var spot: Vector3 = chick.get_meta("home")
		var index: int = chick.get_meta("brood_index", 0)
		var arc := age * 0.91 + index * PI
		if game.world.night:
			if move_companion(chick, spot, 6.2, delta):
				chick.rotation.x = -0.19
			continue
		if meals < 2:
			var nearby: bool = game.player.position.distance_to(chick.position) < 6.0 or game.mate.position.distance_to(chick.position) < 3.4
			var bob := pow(maxf(0.0, sin(age * (6.3 if nearby else 2.4) + index * 2.0)), 3.0)
			var hop := Vector3(sin(arc) * 0.11, bob * (0.18 if nearby else 0.05), cos(arc) * 0.11)
			chick.position = spot + hop
			chick.pose(delta, nearby and bob > 0.5, 0.25)
			chick.rotation.x = bob * (0.25 if nearby else -0.12)
			if nearby and age > float(chick.get_meta("next_call", INF)):
				chick.get_meta("call").play()
				chick.set_meta("next_call", age + 7.0 + index)
			continue
		var hunter: Node3D = game.wildlife.nearest_hunter(chick.position, 10.0)
		if is_instance_valid(hunter):
			var refuge: Vector3 = chick.get_meta("refuge", Vector3.INF)
			if not refuge.is_finite():
				refuge = game.wildlife.escape_goal(chick.position, hunter)
				chick.set_meta("refuge", refuge)
			move_companion(chick, refuge, 10.0, delta)
			continue
		if chick.has_meta("refuge"):
			chick.remove_meta("refuge")
		if meals >= 3 and age >= float(chick.get_meta("departure_age", INF)):
			if chick.has_meta("prey"):
				var unused: Node3D = chick.get_meta("prey")
				if is_instance_valid(unused) and unused.has_meta("family_food"):
					consume_patch(unused, unused.get_meta("family_food"))
				chick.remove_meta("prey")
			game.chicks.erase(chick)
			game.wildlife.adopt_fledgling(chick, spot)
			continue
		if meals >= 3 and fmod(age + index * 6.0, 21.0) > 13.0:
			var prey: Node3D = chick.get_meta("prey") if chick.has_meta("prey") else null
			if not is_instance_valid(prey) or not prey.visible:
				prey = select_food(spot, index + floori(age / 21.0))
				chick.set_meta("prey", prey)
			if is_instance_valid(prey) and move_companion(chick, prey.position + Vector3.UP * 0.18, 7.1, delta):
				consume_patch(prey, prey.get_meta("family_food", "fish"))
				chick.remove_meta("prey")
				game.leave_dropping(chick.position)
			continue
		var rise := pow(maxf(0, sin(arc * 0.55)), 2.0)
		var spread := (4.2 if meals == 2 else 10.5) * rise
		var flight := spot + Vector3(cos(arc) * spread, rise * (3.0 if meals == 2 else 6.5), sin(arc) * spread)
		move_companion(chick, flight, 4.7 if meals == 2 else 7.8, delta)
