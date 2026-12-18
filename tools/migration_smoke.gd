extends SceneTree
const Game = preload("res://forest_flight.tscn")
const Flight = preload("res://flight.gd")
const Woods = preload("res://woodland.gd")
var g: Node3D
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", reason)

func run() -> void:
	seed(3378)
	g = Game.instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	g.begin()
	var ui: Control = g.game_hud
	check(not g.travel.unlocked(), "nestling allowed through border")
	g.life = Flight.Life.GENERATION
	g.generation_meals = 2
	g.has_fish = true
	g.generation = 2
	g.update_mission()
	g.elapsed = 30.0
	g.ecology.clock = g.elapsed
	var id: int = g.ecology.flock[0].get_meta("wild_id")
	var mate: Node3D = g.ecology.prospects[1]
	g.mate = mate
	mate.set_meta("bonded", true)
	g.mate_bond = 2
	var home: Vector3 = g.world.perches[3]
	g.family.pick_site(home)
	for i in range(3):
		g.family.place_twig()
	g.family.finish_nest()
	g.foraging.update(home, g.elapsed, 0.01)
	var patch: Node3D = g.foraging.cells.values()[0]
	var site: Vector2i = patch.get_meta("site")
	g.foraging.harvest(patch,g.elapsed)
	g.wildlife.step(0.1,g.elapsed,home,false)
	var saved_world: WeakRef = weakref(g.world)
	for leg in range(3):
		ui.open_dialog("map")
		ui.press_dialog(ui.EAST.get_center())
		check(g.travel.route == 1 and not paused, "map selection")
		g.player.position = Vector3(616,100,8)
		g.motion = Vector3.RIGHT * 18
		g.travel.step()
		check(paused and ui.dialog == "travel", "border")
		if leg == 0:
			ui.back()
			g.travel.step()
			check(not paused and ui.dialog == "", "cancel travel")
			g.travel.select_route(1)
			g.travel.step()
		var start := Time.get_ticks_msec()
		ui.press_dialog(ui.CONFIRM_RECT.get_center())
		for i in range(15):
			await process_frame
			if not g.travel.busy:
				break
		print("CHECK: region ",g.travel.index," travel ms ",Time.get_ticks_msec()-start, " ground ",g.world.ground_at(g.player.position))
		check(not paused and not g.travel.busy, "migration stuck")
		check(g.travel.index == (leg + 1) % 3 and g.world.region_index == g.travel.index, "wrong world")
		check(saved_world.get_ref() == null, "old world still loaded")
		saved_world = weakref(g.world)
		check(g.mate == mate and g.ecology.prospects.has(mate), "lost mate")
		check(g.player.position.y > g.world.ground_at(g.player.position), "arrival underground")
		check(g.bloom_markers().size() == 17, "bloom count")
		for marker in g.bloom_markers():
			var height: float = marker.position.y - g.world.terrain.height_at(marker.position.x,marker.position.z)
			check(is_finite(height) and height > 0.5 and height < 2.0 and not g.world.water_at(marker.position), "invalid flower " + marker.kind)
		if leg < 2:
			check(not g.family.home.is_finite() and g.clutch.is_empty(), "foreign nest")
			check(not g.foraging.depleted.has(site), "food leakage")
			check(not g.ecology.flock.any(func(b): return b.get_meta("wild_id") == id), "foreign flock")
			g.begin_respawn("test")
			g.respawn_timer = 0.0
			g.return_to_nest()
			check(g.travel.index == leg + 1 and g.player.position.distance_to(g.world.home) < 1.0 and g.player.position.distance_to(Woods.HOME) > 100, "wrong regional respawn")
			for i in range(70):
				g._physics_process(0.05)
				if i % 20 == 0:
					await process_frame
	check(g.family.home == home and g.clutch.size() == 2 and g.family.incubation > 0.9, "family progress")
	check(g.foraging.depleted.has(site), "lost harvest timer")
	check(g.ecology.flock.any(func(b): return b.get_meta("wild_id") == id), "lost flock identity")
	check(g.wildlife.player_safe_until >= g.elapsed + 10, "no arrival protection")
	g.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: three crossings, cancellation, identity, terrain, food, mate, incubation and safe arrival")
	quit(failures)
