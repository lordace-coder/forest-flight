extends SceneTree

const Game = preload("res://forest_flight.tscn")
const Flight = preload("res://flight.gd")
const Woods = preload("res://woodland.gd")
const Raptor = preload("res://raptor.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func run() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.begin()
	var friendly: int = game.ecology.prospects.size()
	var hunters := 1 # The roaming hawk is separate from the flock.
	for bird in game.ecology.flock:
		if bird.get_meta("species") in game.ecology.RAPTORS:
			hunters += 1
		else:
			friendly += 1
	check(friendly == 9 and hunters == 4, "Unexpected starter population")
	for sex in ["Female", "Male"]:
		game.player_sex = sex
		game.ecology.seed_prospects_near("jay", Woods.NEW_NEST)
		check(is_instance_valid(game.ecology.courtship_candidate("jay", sex, Woods.NEW_NEST, 25.0)), "Missing mate for " + sex)
	game.life = Flight.Life.FLEDGLING
	check(game.bloom_markers().size() == 17, "Expected 17 evolution flowers")
	for kind in game.world.evolution_blooms:
		game.player.position = game.world.evolution_blooms[kind].position
		game.pinned_bloom = kind
		game.update_blooms()
		game.accept_bloom(kind)
		check(game.unlocked_species.has(kind) and game.pinned_bloom.is_empty(), "Failed to unlock " + kind)
	game.life = Flight.Life.EGG
	game.player.position = Woods.NEW_NEST
	game.first_hatch_choice("falcon", "Female")
	check(game.is_raptor(), "Predator selection failed")
	for kind in Raptor.KINDS:
		game.species = kind
		game.attack_cooldown = 0.0
		game.motion = Vector3.ZERO
		game.player.position = Vector3(0, 14, 0)
		game.facing = Vector3.FORWARD
		var prey: Node3D = game.make_bird("sparrow", Vector3(0, 14, -4), 0.8)
		game.wildlife.travelers.append(prey)
		game.wildlife.huntable_birds.append(prey)
		game.hunting.track(0.02)
		game.ground_interact()
		for i in range(24):
			game.hunting.track(0.02)
		check(game.carried_food == "meat" and prey.is_queued_for_deletion(), "Missed prey as " + kind)
		game.choose_food_action(0)
	game.activities.toggle_course()
	check(game.activities.gates.size() == 7, "Course failed to start")
	for i in range(7):
		game.player.position = game.activities.gates[0].position
		game.activities.step(0.1)
	check(game.activities.gates.is_empty() and game.activities.record < 1.0, "Course did not finish")
	for location in [Vector3(-590, 4, -520), Vector3(340, 8, 390), Vector3(580, 2, 540)]:
		game.elapsed += 1.0
		game.foraging.update(location, game.elapsed, 0.05)
		var patch: Node3D = game.foraging.cells.values()[0]
		check(not game.foraging.forage(patch.position, 10.0).is_empty(), "Missing distant food")
		check(game.foraging.forage(patch.position, 10.0).is_empty(), "Food harvested twice")
	game.foraging.update(Vector3(-30, 0, -31), 61.0, 0.05)
	check(not game.foraging.fish.is_empty(), "No pond fish")
	await create_timer(0.6).timeout
	game.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: evolution, six playable hunters, flight course, distant food and pond fish")
	quit(failures)
