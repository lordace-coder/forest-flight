extends RefCounted

const Bird = preload("res://bird.gd")

enum Task { REST, GATHER, RETURN_TWIG, SCOUT, RETURN_FOOD, INCUBATE }

var game: Node3D
var craft := preload("res://nest_craft.gd").new()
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
var hunt_time := 0.0
var meal_pending := false
var meal_wait := 0.0
var meal_cooldown := 0.0
var payload_kind := ""

func setup(owner: Node3D) -> void:
	game = owner
	craft.game = owner

func depart() -> void:
	# Release local foraging and practice targets before the scene is replaced.
	clear_patch(food)
	food = null
	hunt_time = 0.0
	craft.raid_warning = false
	craft.last_source = Vector3.INF
	if is_instance_valid(twig_supply):
		twig_supply.queue_free()
	twig_supply = null
	for chick: Node3D in game.chicks:
		for field in ["prey", "refuge", "practice_goal"]:
			if chick.has_meta(field):
				chick.remove_meta(field)

func reset() -> void:
	craft.reset()
	lose_mate()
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
	task = Task.GATHER
	game.show_message("Gather sticks by tree trunks with Nest (N). Your mate helps after bonding.")

func finish_nest() -> void:
	if gathered < 3 or game.eggs_laid or not is_instance_valid(game.mate) or game.mate_bond < 2:
		return
	if task == Task.RETURN_TWIG:
		clear_payload()
	if is_instance_valid(twig_supply):
		twig_supply.queue_free()
	twig_supply = null
	task = Task.REST
	lay_eggs()
	game.show_message("Nest complete. Two eggs to incubate!")

func request_meal() -> void:
	if not is_instance_valid(game.mate) or game.player_sex != "Female":
		return
	if meal_pending:
		game.show_message("Your mate is bringing food. Stay nearby with an empty beak.")
	elif not game.carried_food.is_empty():
		game.show_message("Empty your beak before asking for food.")
	elif meal_cooldown > 0.0:
		game.show_message("Your mate needs %d seconds before another trip." % ceili(meal_cooldown))
	elif game.mate.position.distance_to(game.player.position) > 60.0:
		game.show_message("Fly closer so your mate can hear you.")
	else:
		meal_pending = true
		meal_wait = 0.0
		game.show_message("Your mate heard you and will bring food.")

func deliver_meal(mate: Node3D, delta: float) -> void:
	var goal: Vector3 = game.player.position + Vector3(0.7, 0.16, 0.35)
	if not move_companion(mate, goal, 10.5, delta):
		return
	if not game.carried_food.is_empty():
		meal_wait += delta
		if meal_wait >= 15.0:
			meal_pending = false
			meal_cooldown = 5.0
			if not home.is_finite():
				clear_payload()
				task = Task.REST
			game.show_message("Your beak was full. Call again when you are ready.")
		return
	game.carry_food(payload_kind)
	clear_payload()
	meal_pending = false
	meal_cooldown = 20.0
	task = Task.REST
	rest_time = 1.3
	if game.mate_bond < 2:
		game.mate_bond = 2
		game.show_message("Your mate brought food. Bond formed. Choose a nest together." if not home.is_finite() else "Bond formed. Your mate will help at the nest.")
	else:
		game.show_message("Your mate brought food. Swallow it or share it with a chick.")

func lose_mate() -> void:
	meal_pending = false
	meal_wait = 0.0
	meal_cooldown = 0.0
	hunt_time = 0.0
	clear_payload()
	if is_instance_valid(twig_supply):
		twig_supply.queue_free()
	twig_supply = null
	clear_patch(food)
	food = null
	task = Task.REST
	rest_time = 0.0

func clear_patch(patch: Node3D) -> void:
	if is_instance_valid(patch) and patch.has_meta("family_food"):
		game.food_drops.erase(patch)
		patch.queue_free()

func step(delta: float) -> void:
	craft.step(delta)
	if home.is_finite():
		finish_nest()
	if is_instance_valid(game.mate):
		var mate: Node3D = game.mate
		var before := mate.position
		meal_cooldown = maxf(0.0, meal_cooldown - delta)
		if game.player_sex == "Female" and game.mate_bond == 1 and not meal_pending and meal_cooldown <= 0.0 and game.carried_food.is_empty() and mate.position.distance_to(game.player.position) <= 60.0:
			meal_pending = true
			meal_wait = 0.0
		if meal_pending and mate.position.distance_to(game.player.position) > 85.0:
			meal_pending = false
			clear_patch(food)
			food = null
			clear_payload()
			task = Task.REST
			game.show_message("Your mate lost sight of you. Call again nearby.")
		if meal_pending or (home.is_finite() and game.mate_bond >= 2):
			move_mate(delta)
		else:
			game.ecology.roam(mate, mate.get_meta("perch", mate.position), delta)
		mate.set_meta("velocity", (mate.position - before) / maxf(delta, 0.001))
	update_incubation(delta)
	update_chicks(delta)

func move_mate(delta: float) -> void:
	var mate: Node3D = game.mate
	var anchor: Vector3 = home if home.is_finite() else mate.get_meta("perch", mate.position)
	var at_nest := anchor + Vector3(0.71, 0.28, 0.13)
	var nestkeeper: bool = mate.get_meta("sex") == "Female"
	var hunter: Node3D = game.ecology.find_threat(mate, 10.0)
	if is_instance_valid(hunter):
		var refuge: Vector3 = mate.get_meta("refuge", Vector3.INF)
		if not refuge.is_finite() or mate.position.distance_to(refuge) < 0.48:
			refuge = game.wildlife.escape_goal(mate.position, hunter)
			mate.set_meta("refuge", refuge)
		move_companion(mate, refuge, 11.2, delta)
		return
	if mate.has_meta("refuge"):
		mate.remove_meta("refuge")
	if meal_pending and task == Task.RETURN_FOOD:
		deliver_meal(mate, delta)
		return
	if meal_pending and task != Task.SCOUT:
		rest_time -= delta
		if rest_time <= 0.0:
			task = Task.SCOUT
		else:
			game.ecology.roam(mate, anchor, delta)
			return
	if not meal_pending and game.world.night != (game.species == "owl") and task not in [Task.RETURN_TWIG, Task.RETURN_FOOD]:
		move_companion(mate, at_nest, 6.1, delta)
		return
	if not game.eggs_laid and not meal_pending and home.is_finite():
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
			finish_nest()
		return
	if nestkeeper and not game.clutch.is_empty():
		task = Task.INCUBATE
		var settle := anchor + Vector3(cos(game.elapsed*0.71)*0.27, 0.24, sin(game.elapsed*0.71)*0.27)
		if move_companion(mate, settle, 6.0, delta):
			mate.rotation.x = -0.19 - 0.18 * pow(maxf(0.0, sin(game.elapsed * 2.1)), 4.0)
		return
	match task:
		Task.SCOUT:
			if not meal_pending and not is_instance_valid(hungry_chick()):
				clear_patch(food)
				food = null
				task = Task.REST
				return
			if not is_instance_valid(food) or food.is_queued_for_deletion():
				food = select_food(anchor, gathered)
			if not is_instance_valid(food):
				task = Task.REST
				rest_time = 3.0
				return
			if not food.visible:
				food = null
				return
			if game.is_raptor():
				hunt_time += delta
				if hunt_time > 5.0:
					hunt_time = 0.0
					food = null
					task = Task.REST
					rest_time = randf_range(1.0, 2.5)
					return
				var fish := preload("res://diet.gd").kind(food) == "fish"
				var aim := food.position
				if fish:
					aim.y = 0.12
				if move_companion(mate, aim, 16.5, delta):
					if game.wildlife.capture(food):
						set_payload("fish" if fish else "meat")
						task = Task.RETURN_FOOD
					food = null
					hunt_time = 0.0
				return
			var target := food.position + Vector3.UP * 0.24
			if move_companion(mate, target, 8.7 if game.species == "kingfisher" else 6.9, delta):
				var kind: String = food.get_meta("kind", food.get_meta("family_food", "fish"))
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
				rest_time = randf_range(1.8, 4.3)
		_:
			rest_time -= delta
			if rest_time > 0.0 or not is_instance_valid(hungry_chick()):
				game.ecology.roam(mate, anchor, delta)
				return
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
	at.y = game.world.ground_at(at) - 0.27
	return at

func select_food(anchor: Vector3, sequence: int) -> Node3D:
	if game.is_raptor():
		var prey: Node3D
		var reach := 35.0
		for candidate: Node3D in game.wildlife.prey_for(game.species):
			if not is_instance_valid(candidate) or candidate.is_queued_for_deletion() or not candidate.is_visible_in_tree():
				continue
			if candidate == game.mate or candidate in game.chicks or not preload("res://diet.gd").can_hunt(game.species, candidate):
				continue
			var gap := candidate.position.distance_to(anchor)
			if gap < reach:
				reach = gap
				prey = candidate
		return prey
	if game.species == "kingfisher":
		var selected: Node3D
		var distance := 75.0
		for fish: Node3D in game.ecology.fish + game.foraging.fish:
			if fish.visible and fish.position.distance_to(anchor) < distance:
				selected = fish
				distance = fish.position.distance_to(anchor)
		var river: Node3D = game.wildlife.closest_fish(anchor, distance)
		return river if is_instance_valid(river) else selected
	var local: Node3D = game.foraging.nearest_food(anchor, 28.0)
	if is_instance_valid(local):
		return local
	var spot := foraging_spot(anchor, sequence + randi_range(0, 12))
	var kind := "seed" if game.species in ["sparrow", "finch", "jay"] else "worm"
	var patch: Node3D = game.draw_food(game.world, spot, kind)
	patch.scale = Vector3.ONE * 2.0
	patch.set_meta("family_food", kind)
	patch.set_meta("kind", kind)
	game.food_drops.append(patch)
	return patch

func consume_patch(patch: Node3D, kind: String) -> void:
	if patch.has_meta("site"):
		game.foraging.harvest(patch, game.elapsed)
	elif kind == "fish":
		game.ecology.catch_fish(patch, game.elapsed)
	else:
		game.food_drops.erase(patch)
		patch.queue_free()

func set_payload(kind: String) -> void:
	clear_payload()
	payload_kind = kind
	if kind == "twig":
		in_beak = Bird.ellipsoid(game.mate, Vector3(0, 0.15, -0.84), Vector3(0.64, 0.09, 0.11), Color("c29c66"))
	else:
		in_beak = game.draw_food(game.mate, Vector3(0, 0.11, -0.91), kind)

func clear_payload() -> void:
	payload_kind = ""
	if is_instance_valid(in_beak):
		in_beak.queue_free()
	in_beak = null

func place_twig() -> void:
	if not site_visual.has_node("Rim"):
		var rim := Node3D.new()
		rim.name = "Rim"
		site_visual.add_child(rim)
		Bird.ellipsoid(site_visual, Vector3(0,-0.12,0), Vector3(0.94,0.23,0.86), Color("705039"))
	var angle := gathered * TAU / 3.0
	for i in range(7):
		var bearing := angle + i * 0.31
		var twig := Bird.ellipsoid(site_visual.get_node("Rim"), Vector3(cos(bearing) * 0.44, 0.02 + i * 0.009, sin(bearing) * 0.44), Vector3(0.55, 0.085, 0.095), Color("9b784e") if i % 2 else Color("795238"))
		twig.rotation.y = PI / 2.0 - bearing
		twig.rotation.z = 0.17 if i % 2 else -0.14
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
	var other_parent: bool = game.player_sex == "Male" and is_instance_valid(game.mate) and game.mate_bond >= 2
	var sitting: bool = (game.mate.position.distance_to(home) < 2.0) if other_parent else (game.player.position.distance_to(home) < 2.3 and game.motion.length() < 1.2)
	var warmth := 1.4 if craft.lining.has("feather") else 1.0
	incubation += delta * (1.0 if sitting else 0.18) * warmth * (0.5 if craft.damage else 1.0)
	if incubation < 12.0:
		return
	for egg: Node3D in game.clutch:
		var chick: Node3D = game.make_bird(game.species, egg.position + Vector3.UP * 0.02, 0.43)
		chick.set_meta("species", game.species)
		chick.set_meta("meals", 0)
		chick.set_meta("home", egg.position)
		chick.set_meta("age", 0.0)
		chick.set_meta("brood_index", game.chicks.size())
		var call := AudioStreamPlayer3D.new()
		chick.add_child(call)
		call.stream = game.wildlife.call_sounds.get(game.species, game.wildlife.call_sounds.sparrow)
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
		chick.set_meta("forage_at", float(chick.get_meta("age", 0.0)) + randf_range(1.0, 3.0))
		chick.set_meta("departure_age", maxf(22.0, float(chick.get_meta("age", 0.0)) + randf_range(11.0, 17.0)))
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
		if game.world.night != (game.species == "owl"):
			if move_companion(chick, spot, 6.2, delta):
				chick.rotation.x = -0.19
			continue
		if meals < 2:
			var nearby: bool = game.player.position.distance_to(chick.position) < 6.0 or (is_instance_valid(game.mate) and game.mate.position.distance_to(chick.position) < 3.4)
			var bob := pow(maxf(0.0, sin(age * (6.3 if nearby else 2.4) + index * 2.0)), 3.0)
			var hop := Vector3(sin(arc) * 0.11, bob * (0.18 if nearby else 0.05), cos(arc) * 0.11)
			chick.position = spot + hop
			chick.pose(delta, nearby and bob > 0.5, 0.25)
			chick.rotation.x = bob * (0.25 if nearby else -0.12)
			var target: Vector3 = game.player.position if nearby else spot + Vector3(cos(arc), 0, sin(arc))
			if is_instance_valid(game.mate) and game.mate.position.distance_to(spot) < 2.0:
				target = game.mate.position
			var heading := target - chick.position
			chick.rotation.y = lerp_angle(chick.rotation.y, atan2(-heading.x, -heading.z), 1.0 - exp(-delta * 4.5))
			if nearby and age > float(chick.get_meta("next_call", INF)):
				chick.get_meta("call").play()
				chick.set_meta("next_call", age + randf_range(5.5, 10.0))
			continue
		var hunter: Node3D = game.ecology.find_threat(chick, 10.0)
		if is_instance_valid(hunter):
			var refuge: Vector3 = chick.get_meta("refuge", Vector3.INF)
			if not refuge.is_finite() or chick.position.distance_squared_to(refuge) < 0.3:
				refuge = game.wildlife.escape_goal(chick.position, hunter)
				chick.set_meta("refuge", refuge)
			move_companion(chick, refuge, 10.0, delta)
			continue
		if chick.has_meta("refuge"):
			chick.remove_meta("refuge")
		if meals >= 3 and age >= float(chick.get_meta("departure_age", INF)):
			if chick.has_meta("prey"):
				if is_instance_valid(chick.get_meta("prey")):
					clear_patch(chick.get_meta("prey"))
				chick.remove_meta("prey")
			game.chicks.erase(chick)
			game.wildlife.adopt_fledgling(chick, spot)
			continue
		if meals >= 3 and age >= float(chick.get_meta("forage_at", 0.0)):
			var prey: Node3D
			if chick.has_meta("prey") and is_instance_valid(chick.get_meta("prey")):
				prey = chick.get_meta("prey")
			if not is_instance_valid(prey) or prey.is_queued_for_deletion() or not prey.visible:
				prey = select_food(spot, index + floori(age / 21.0))
				if not is_instance_valid(prey):
					chick.set_meta("forage_at", age + randf_range(1.0, 3.0))
					continue
				chick.set_meta("prey", prey)
			if is_instance_valid(prey) and move_companion(chick, prey.position + Vector3.UP * 0.18, 7.1, delta):
				if game.is_raptor():
					game.wildlife.capture(prey)
				else:
					consume_patch(prey, prey.get_meta("family_food", "fish"))
				chick.remove_meta("prey")
				chick.set_meta("forage_at", age + randf_range(5.5, 8.0))
				game.leave_dropping(chick.position)
			continue
		var flight: Vector3 = chick.get_meta("practice_goal", Vector3.INF)
		if not flight.is_finite() or chick.position.distance_to(flight) < 0.4:
			if flight.is_finite() and flight != spot and randf() < 0.48:
				flight = spot
			else:
				var distance := randf_range(1.5, 4.7) if meals == 2 else randf_range(4.0, 11.0)
				flight = spot + Vector3.FORWARD.rotated(Vector3.UP, randf_range(-PI, PI)) * distance
				flight.y += randf_range(0.6, 3.1)
			chick.set_meta("practice_goal", flight)
		move_companion(chick, flight, 4.7 if meals == 2 else 7.8, delta)
