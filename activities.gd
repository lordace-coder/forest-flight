extends Node3D

const Bird = preload("res://bird.gd")
const Terrain = preload("res://terrain_stream.gd")
var game: Node3D
var gates: Array[Node3D] = []
var clock := 0.0
var record := INF
var sightings := {}
var observed: Node3D
var focus := 0.0

func toggle_course() -> void:
	if not gates.is_empty():
		clear_course()
		game.show_message("Time trial ended.")
		return
	if game.life == 0 or game.respawn_timer > 0.0:
		return
	var start: Vector3 = game.player.position
	var heading: Vector3 = game.facing
	var end := start + heading * 150.0
	if maxf(absf(end.x), absf(end.z)) > Terrain.BOUNDS - 30.0:
		heading = Vector3(-start.x, 0, -start.z).normalized()
	var side := heading.cross(Vector3.UP)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8293
	clock = 0.0
	for i in range(7):
		var at := start + heading * (18.0 + i * 21.0) + side * rng.randf_range(-7.0, 7.0)
		at.y = game.world.ground_at(at) + rng.randf_range(6.0, 12.0)
		for trunk: Vector3 in game.world.trunks_near(at):
			if Vector2(at.x - trunk.x, at.z - trunk.z).length() < 3.8:
				at.y = maxf(at.y, trunk.y + 3.5)
		var ring := TorusMesh.new()
		ring.inner_radius = 3.2
		ring.outer_radius = 3.46
		var gate := Bird.piece(self, ring, at, Color("5ae8de"))
		gate.quaternion = Quaternion(Vector3.UP, heading)
		gates.append(gate)
	highlight()
	game.show_message("Time trial! Fly through the bright hoops in order.")

func highlight() -> void:
	var glow := gates[0].material_override as StandardMaterial3D
	glow.emission_enabled = true
	glow.emission = Color("38ffe0")

func clear_course() -> void:
	for gate in gates:
		gate.queue_free()
	gates.clear()

func step(delta: float) -> void:
	if gates.is_empty():
		watch_birds(delta)
		return
	clock += delta
	if clock >= 60.0:
		clear_course()
		game.show_message("Time’s up. Try the course again.")
	elif game.player.position.distance_to(gates[0].position) < 3.25:
		gates.pop_front().queue_free()
		game.chirp(780, 0.13)
		if gates.is_empty():
			record = minf(record, clock)
			game.show_message("Finish %.1fs   ·   Best %.1fs" % [clock, record])
		else:
			highlight()

func watch_birds(delta: float) -> void:
	var best := 0.968
	var subject: Node3D
	for group in [game.ecology.flock, game.ecology.prospects, game.wildlife.travelers, game.wildlife.visible_hunters]:
		for bird: Node3D in group:
			if not is_instance_valid(bird) or bird.is_queued_for_deletion() or not bird.is_visible_in_tree():
				continue
			var kind: String = bird.get_meta("species", bird.get_meta("kind", ""))
			if kind.is_empty() or sightings.has(kind):
				continue
			var offset: Vector3 = bird.position - game.camera.position
			if offset.length_squared() > 38.0 * 38.0:
				continue
			var alignment: float = (-game.camera.global_basis.z).dot(offset.normalized())
			if alignment > best:
				best = alignment
				subject = bird
	if subject != observed:
		observed = subject
		focus = 0.0
	if not is_instance_valid(subject):
		return
	focus += delta
	if focus >= 1.1:
		var kind: String = subject.get_meta("species", subject.get_meta("kind", ""))
		sightings[kind] = true
		focus = 0.0
		if game.message_timer <= 0:
			game.show_message("Spotted %s   ·   %d species recorded" % [kind.capitalize(), sightings.size()])
		game.stamina = minf(1.0, game.stamina + 0.12)
