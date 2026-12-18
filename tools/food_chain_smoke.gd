extends SceneTree

const Game = preload("res://forest_flight.tscn")
const Flight = preload("res://flight.gd")
const Wildlife = preload("res://woodland_wildlife.gd")
const Diet = preload("res://diet.gd")
var game: Node3D
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", reason)

func strike(prey: Node3D, height: float) -> void:
	game.player.position = prey.position + Vector3.UP * height
	game.motion = Vector3.ZERO
	game.attack_cooldown = 0.0
	game.hunt_target = prey
	game.hunting.strike()
	for i in range(22):
		if game.hunting.remaining <= 0:
			break
		game.hunting.track(0.02)

func run() -> void:
	game = Game.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.begin()
	game.life = Flight.Life.GENERATION
	game.species = "eagle"
	game.player.build("eagle")
	var w = game.wildlife
	var f = game.family
	var craft = f.craft
	var den := Wildlife.Territory.new()
	den.root = Node3D.new()
	w.add_child(den.root)
	den.predator_kind = "viper"
	den.nest_at = Vector3(-19,0,-14)
	w.wanderer = den
	w.make_predator(den)
	w.visible_hunters.append(den.predator)
	check(not Diet.can_hunt("falcon", den.predator), "Falcon selects snake")
	game.hit_grace = 0.0
	strike(den.predator, 0.9)
	check(game.health < 100 and game.carried_food.is_empty(), "Snake failed to repel level strike")
	strike(den.predator, 3.0)
	check(game.carried_food == "meat" and w.wanderer == null, "Eagle strike on viper")
	game.clear_food()
	var pond := Vector3(-30,0,-31)
	game.foraging.update(pond, 1.0, 0.01)
	var fish: Node3D = game.foraging.fish[0]
	game.player.position = fish.position + Vector3.UP * 3
	game.hunting.track(0.02)
	check(game.hunt_target == fish, "Fish targeting")
	strike(fish, 3.0)
	check(not fish.visible and game.carried_food == "fish", "Fish capture")
	game.clear_food()
	var site: Vector3 = game.world.perches[0]
	game.player.position = site
	game.motion = Vector3.ZERO
	craft.act()
	check(f.home == site, "Branch selection")
	for i in range(3):
		var patch: Vector3 = game.world.trunks[i] + Vector3.RIGHT * 1.3
		patch.y = game.world.ground_at(patch)
		game.player.position = patch
		craft.act()
		check(craft.bundle == "stick", "Gather stick")
		game.player.position = site
		craft.act()
	check(f.gathered == 3, "Build rim")
	game.mate = game.ecology.prospects[0]
	game.mate_bond = 2
	f.finish_nest()
	check(game.clutch.size() == 2, "Lay eggs")
	game.weather.rain = 0.9
	craft.step(9.0)
	check(craft.damage == 1, "Storm damage")
	var bank: Vector3 = game.world.bank_point(pond + Vector3.RIGHT, 1.0)
	for patch: Vector3 in [bank, bank + Vector3.RIGHT * 1.9, game.world.perches[40], Vector3(0,0,15)]:
		if patch.y == 0:
			patch.y = game.world.ground_at(patch)
		game.player.position = patch
		craft.act()
		game.player.position = site
		craft.act()
	check(craft.damage == 0 and craft.lining.has("mud") and craft.lining.has("leaf") and craft.lining.has("feather"), "Repair and line nest " + str(craft.lining))
	var raider: Node3D = w.new_bird(w, "hawk", site + Vector3.UP, 1.2)
	w.passing_predator = raider
	w.visible_hunters.append(raider)
	game.mate.position = site + Vector3.RIGHT * 25
	w.raid(raider, 0.1)
	check(craft.raid_warning, "Raid warning")
	game.bird_call()
	check(not craft.raid_warning and game.clutch.size() == 2, "Alarm defense")
	w.hour = 110.0
	w.raid(raider, 9.0)
	check(game.clutch.size() == 1 and raider.has_node("Catch"), "Unguarded raid")
	var rival: Node3D = w.new_bird(w, "eagle", site + Vector3.RIGHT, 1.1)
	w.visible_hunters.append(rival)
	w.encounters(0.35)
	check(rival.has_node("Catch") and not raider.has_node("Catch"), "Rival failed to steal")
	check(w.raid_or_steal() and game.carried_food == "meat", "Player theft")
	game.clear_food()
	for i in range(2):
		w.huntable_birds.append(w.new_bird(w, "sparrow", site + Vector3.RIGHT * i, 0.9))
	game.world.night = false
	for i in range(30):
		w.hour += 0.06
		w.encounters(0.06)
	check(float(rival.get_meta("retreat_until", 0.0)) > w.hour, "Mob did not repel predator")
	var nest := Wildlife.Territory.new()
	nest.key = Vector2i(6, 4)
	nest.species = "sparrow"
	nest.nest_at = site + Vector3.RIGHT * 12
	nest.food_at = nest.nest_at
	nest.twigs = 4
	w.spawn(nest)
	game.player.position = nest.nest_at
	check(w.raid_or_steal() and game.carried_food.is_empty(), "Guarded nest should repel raid")
	nest.adult.position += Vector3.RIGHT * 8
	check(w.raid_or_steal() and nest.brood_departed and game.carried_food == "meat", "Raid on wild nest")
	game.clear_food()
	var small: Node3D = w.new_bird(w, "kestrel", site + Vector3.UP * 4, 0.8)
	w.visible_hunters.append(small)
	w.passing_predator = small
	strike(small, 3.0)
	check(game.carried_food == "meat", "Eagle failed to catch smaller predator")
	await create_timer(0.8).timeout
	game.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: diet, counterattack, fish, nest construction, upgrades, weather, raids, defense, rivalry, theft and mobbing")
	quit(failures)
