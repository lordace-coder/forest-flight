extends RefCounted
const Diet = preload("res://diet.gd")

const KINDS := ["goshawk", "owl", "falcon", "eagle", "kestrel", "harrier"]
const RANGE := {"goshawk": 6.2, "owl": 5.5, "falcon": 7.5, "eagle": 6.8, "kestrel": 5.7, "harrier": 6.6}
var game: Node3D
var quarry: Node3D
var remaining := 0.0
var from_above := false

func clear() -> void:
	quarry = null
	remaining = 0.0
	game.hunt_target = null

func eligible(bird: Node3D) -> bool:
	if not is_instance_valid(bird) or bird.is_queued_for_deletion() or not bird.is_visible_in_tree():
		return false
	if bird == game.mate or bird == game.courtship or bird == game.player:
		return false
	if not Diet.can_hunt(game.species, bird):
		return false
	return bird in game.wildlife.huntable_birds or bird in game.wildlife.visible_hunters or Diet.kind(bird) == "fish"

func track(delta: float) -> void:
	if remaining > 0.0:
		pursue(delta)
		return
	game.hunt_target = null
	if not game.carried_food.is_empty() or game.roosting:
		return
	var best := INF
	for bird: Node3D in game.wildlife.prey_for(game.species):
		if not eligible(bird):
			continue
		var offset: Vector3 = bird.position - game.player.position
		var distance := offset.length()
		var alignment: float = Vector3(offset.x, 0, offset.z).normalized().dot(game.facing)
		if distance > 38.0 or (distance > 2.0 and alignment < 0.32 and offset.y > -distance * 0.85):
			continue
		var score := distance * (1.4 - alignment * 0.4)
		if score < best:
			game.hunt_target = bird
			best = score

func ready() -> bool:
	return remaining <= 0 and game.attack_cooldown <= 0 and game.carried_food.is_empty() and eligible(game.hunt_target) and game.hunt_target.position.distance_to(game.player.position) <= game.hunt_range()

func strike() -> void:
	if not ready():
		return
	quarry = game.hunt_target
	from_above = game.player.position.y > quarry.position.y + 1.6
	remaining = 0.39
	game.attack_cooldown = 0.88
	game.stamina = maxf(0.0, game.stamina - 0.055)

func pursue(delta: float) -> void:
	if not eligible(quarry) or not game.carried_food.is_empty():
		clear()
		return
	var at: Vector3 = game.player.position
	var speed := 39.0 if game.species == "falcon" else 31.0
	var toward := at.move_toward(quarry.position, speed * minf(delta, remaining))
	var fish := Diet.kind(quarry) == "fish"
	toward.y = maxf(toward.y, 0.08 if fish and game.world.water_at(toward) else game.world.ground_at(toward))
	game.player.position = game.slide_off_trunks(at, toward)
	remaining -= delta
	if game.player.position.distance_to(quarry.position) < (1.65 if fish else 1.42):
		if not from_above and Diet.kind(quarry) in ["marten","viper"] and float(quarry.get_meta("repelled_until", 0.0)) <= game.elapsed:
			quarry.set_meta("repelled_until", game.elapsed + 5.0)
			game.take_predator_hit(24.0, Diet.kind(quarry))
			game.motion = Vector3.UP * 5.0
			game.show_message("Prey fought back! Strike from above or retry quickly.")
			clear()
			return
		if not game.wildlife.capture(quarry):
			clear()
			return
		clear()
		game.motion *= 0.45
		game.carry_food("fish" if fish else "meat")
	elif remaining <= 0:
		clear()
		game.show_message("Prey escaped. Approach from above and strike closer.")
