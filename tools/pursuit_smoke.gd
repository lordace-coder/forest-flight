extends SceneTree
const Game = preload("res://forest_flight.tscn")
const Wildlife = preload("res://woodland_wildlife.gd")
var g: Node3D
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		print("FAIL ", message)
		failures += 1

func trial(kind: String, evade: bool, dt: float) -> void:
	var w = g.wildlife
	var ground := kind in Wildlife.LAND_HUNTERS
	var at := Vector3(0,12,-12)
	if ground:
		at.y = g.world.ground_at(at)
	var start := at + Vector3(0,0,7 if ground else 20)
	var predator: Node3D
	if ground:
		var colony := Wildlife.Territory.new()
		colony.predator_kind = kind
		colony.nest_at = at
		colony.root = w
		w.make_predator(colony)
		predator = colony.predator
		predator.position = start
	else:
		predator = w.new_bird(w, kind, start, 1.35)
	var hunt := Wildlife.Hunt.new()
	hunt.hunger = 0.9
	w.attacker = null
	w.player_safe_until = 0.0
	w.player_pursuit = null
	w.observer_velocity = Vector3.ZERO
	w.hour = 10.0
	var start_charge := 0.0
	for i in range(ceili(5.0 / dt)):
		w.hour += dt
		if hunt.mode == Wildlife.HuntMode.CHASE:
			if start_charge == 0.0:
				start_charge = w.hour
			if evade and w.hour - start_charge > 0.20:
				at += (Vector3.UP * 6.0 if ground else Vector3.RIGHT * 10.0) * dt
		w.hunt_step(predator, kind, hunt, start, true, at, true, dt)
		if is_instance_valid(w.attacker) or hunt.mode == Wildlife.HuntMode.SEARCH:
			break
	var hit := is_instance_valid(w.attacker)
	check(start_charge > 10.8, kind + " missing warning")
	check(hit != evade, kind + " evade=" + str(evade) + " hit=" + str(hit))
	check(w.player_pursuit == null and w.player_safe_until >= w.hour+9.9, kind+" missing cooldown")
	predator.queue_free()

func pike_trial(evade: bool, dt: float) -> void:
	var pike: Node3D = g.ecology.river_predators[0]
	var at := Vector3(g.world.river_center(0.0), 0, 0)
	g.wildlife.player_safe_until = 0.0
	for other in g.ecology.river_predators:
		other.set_meta("ready", 999.0)
	pike.position = at + Vector3.DOWN * 1.6
	pike.set_meta("alarm", 0.0)
	pike.set_meta("ready", 0.0)
	var hit := false
	for tick in range(ceili(2.2 / dt)):
		if evade and tick * dt > 0.9:
			at.x += dt * 6.0
		g.ecology.simulate_water_hunt(dt, 10 + tick * dt, at)
		if g.ecology.water_strike:
			hit = true
			break
	check(hit != evade and pike.get_meta("ready") > 20.0, "pike contact or cooldown")

func run() -> void:
	g = Game.instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	g.begin()
	for rate in [30,60]:
		for kind in ["fox","marten","viper","goshawk","owl","falcon","eagle","harrier","kestrel"]:
			for evade in [false,true]:
				trial(kind, evade, 1.0 / rate)
		for evade in [false,true]:
			pike_trial(evade, 1.0 / rate)
	await create_timer(0.6).timeout
	g.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: 36 rushes and 4 pike attacks at 30 and 60 Hz, warning, hit, dodge and recovery")
	quit(failures)
