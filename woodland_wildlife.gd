extends Node3D
const Diet = preload("res://diet.gd")

const Bird = preload("res://bird.gd")
const Habitats = preload("res://habitats.gd")
const Terrain = preload("res://terrain_stream.gd")
const LAND_HUNTERS := ["fox", "marten", "viper"]
const RESIDENT_PREDATORS := [
	["fox", "goshawk", "owl", "marten", "viper"],
	["eagle", "falcon", "owl", "marten", "goshawk"],
	["fox", "harrier", "owl", "viper", "kestrel"]
]
const PASSING_RAPTORS := [
	["hawk", "goshawk", "kestrel", "eagle", "falcon", "harrier"],
	["eagle", "eagle", "falcon", "goshawk", "kestrel"],
	["harrier", "harrier", "kestrel", "falcon", "hawk"]
]
const BUILD_TRIPS := 4
const WATCH_RADIUS := 115.0
const DENSITY := Habitats.WILDLIFE_DENSITY
const TRAVELER_LIMIT := roundi(5 * DENSITY)

enum Phase { REST, FLY_TO_TWIG, PICK_TWIG, RETURN_TWIG, FLY_TO_FOOD, SEARCH, RETURN_FOOD, EXPLORE }

enum HuntMode { PATROL, STALK, CHASE, SEARCH, RECOVER }

class Hunt:
	var strike_line := Vector3.ZERO
	var strike_goal := Vector3.ZERO
	var windup := 0.0
	var ground_attack := false
	var hunger := 0.65
	var stamina := 1.0
	var mode := HuntMode.PATROL
	var quarry: Node3D
	var player := false
	var timer := 0.0
	var sense := 0.0
	var alert := 0.0
	var lost := 0.0
	var last_seen := Vector3.ZERO
	var waypoint := Vector3.INF
	var next_turn := 0.0
	var flank := 1.0

class Territory:
	var dormant_at := -1.0
	var errands := 0.0
	var last_perch := Vector3.INF
	var last_patrol := Vector3.INF
	var last_hare := Vector3.INF
	var fish_until: Array[float] = []
	var excursion := Vector3.INF
	var temperament := 1.0
	var hare_pause := 0.0
	var hare_stride := 0.0
	var next_step := 0.0
	var key: Vector2i
	var habitat: Habitats.Kind
	var species: String
	var has_resident := true
	var nest_at: Vector3
	var twig_at: Vector3
	var twig: Node3D
	var food_at: Vector3
	var water_at := Vector3.INF
	var phase: Phase = Phase.REST
	var wait := 0.4
	var twigs := 0
	var meals := 0
	var food_clock := 0.0
	var fled_today := 0.0
	var predator_kind := ""
	var hunter_return := 0.0
	var predator_phase := 0.0
	var hunt := Hunt.new()
	var flee_time := 0.0
	var flee_goal := Vector3.INF
	var prey_scan := 0.0
	var hare: Node3D
	var hare_home := Vector3.ZERO
	var hare_goal := Vector3.ZERO
	var hare_scan := 0.0
	var hare_return := 0.0
	var root: Node3D
	var adult: Node3D
	var nest: Node3D
	var food: Node3D
	var bundle: Node3D
	var brood_departed := false
	var brood: Node3D
	var predator: Node3D
	var song: AudioStreamPlayer3D
	var next_song := 0.0
	var fish: Array[Node3D] = []

var game: Node3D
var wanderer: Territory
var wander_age := 0.0
var ground_delay := 5.0 / DENSITY
var world: Node3D
var ecology: Node3D
var living: Dictionary[Vector2i, Territory] = {}
var known: Dictionary[Vector2i, Territory] = {}
var empty: Dictionary[Vector2i, bool] = {}
var check_clock := 0.0
var hour := 0.0
var threat := 0.0
var threat_name := ""
var attacker: Node3D
var attacker_kind := ""
var travelers: Array[Node3D] = []
var traveler_clock := 2.0 / DENSITY
var passing_predator: Node3D
var passing_destination := Vector3.ZERO
var passing_clock := 6.0 / DENSITY
var passing_age := 0.0
var passing_hunt := Hunt.new()
var observer_velocity := Vector3.ZERO
var visible_hunters: Array[Node3D] = []
var huntable_birds: Array[Node3D] = []
var resident_birds: Dictionary[Node3D, Territory] = {}
var ground_prey: Dictionary[Node3D, Territory] = {}
var passing_lifetime := 0.0
var call_sounds: Dictionary[String, AudioStreamWAV] = {}
var region_index := 0
var regions := {}
var player_safe_until := 0.0
var player_pursuit: Hunt

func pressure_break(min_seconds: float) -> void:
	player_safe_until = maxf(player_safe_until, maxf(hour, game.elapsed) + min_seconds)
	if player_pursuit != null:
		var pending := player_pursuit
		player_pursuit = null
		if pending.player:
			start_search(pending)

func leave_region() -> void:
	for colony in living.values():
		despawn(colony)
	regions[region_index] = {
		"known": known, "empty": empty, "ground": ground_delay, "passing": passing_clock,
		"travelers": traveler_clock, "raid": raid_after, "mob": mob_after
	}
	known = {}
	empty = {}
	for traveler in travelers:
		if is_instance_valid(traveler):
			traveler.queue_free()
	travelers.clear()
	if wanderer != null:
		wanderer.root.queue_free()
		wanderer = null
	if is_instance_valid(passing_predator):
		passing_predator.queue_free()
	passing_predator = null
	passing_hunt = Hunt.new()
	visible_hunters.clear()
	huntable_birds.clear()
	resident_birds.clear()
	ground_prey.clear()
	mobbers.clear()
	mob_target = null
	player_pursuit = null
	attacker = null
	threat = 0.0
	threat_name = ""
	game.family.craft.raid_warning = false

func enter_region(index: int, away_seconds: float) -> void:
	region_index = index
	hour = game.elapsed
	check_clock = 0.0
	wander_age = 0.0
	passing_age = 0.0
	next_mob_scan = hour
	next_contest = hour
	pressure_break(9.0)
	ground_delay = randf_range(10.0, 22.0)
	passing_clock = randf_range(8.0, 17.0)
	traveler_clock = randf_range(0.9, 3.8)
	raid_after = hour + 18.0
	mob_after = hour
	if regions.has(index):
		var state: Dictionary = regions[index]
		known = state.known
		empty = state.empty
		ground_delay = maxf(ground_delay, state.ground - away_seconds)
		passing_clock = maxf(passing_clock, state.passing - away_seconds)
		traveler_clock = maxf(traveler_clock, state.travelers - away_seconds)
		raid_after = maxf(raid_after, state.raid)
		mob_after = maxf(mob_after, state.mob)
		regions.erase(index)

# Integrate daylight only. No off-screen physics ticks, regardless of trip length.
func daylight_seconds(time: float) -> float:
	var sun := time + (11.64 - 6.0) * 20.0
	return floorf(sun / 480.0) * 240.0 + minf(240.0, fposmod(sun, 480.0))

func suspend_colony(colony: Territory) -> void:
	if colony.dormant_at >= 0.0:
		return
	colony.dormant_at = hour
	if colony.hunt == player_pursuit:
		pressure_break(9.0)
	colony.hunt.player = false
	colony.hunt.quarry = null
	if colony.hunt.mode != HuntMode.RECOVER:
		colony.hunt.mode = HuntMode.PATROL
	if is_instance_valid(colony.adult):
		colony.last_perch = colony.adult.position
	if is_instance_valid(colony.predator):
		colony.last_patrol = colony.predator.position
	if is_instance_valid(colony.hare):
		colony.last_hare = colony.hare.position
	colony.fish_until.clear()
	for swimmer in colony.fish:
		colony.fish_until.append(float(swimmer.get_meta("returns", 0.0)))

func resume_colony(colony: Territory) -> void:
	if colony.dormant_at < 0.0:
		return
	var away := maxf(0.0, hour - colony.dormant_at)
	var active_start := minf(hour, colony.dormant_at + maxf(0, colony.fled_today))
	colony.dormant_at = -1.0
	colony.next_step = 0.0
	colony.fled_today = maxf(0, colony.fled_today - away)
	colony.food_clock = maxf(0, colony.food_clock - away)
	var hunt := colony.hunt
	hunt.hunger = minf(1.0, hunt.hunger + away * 0.019)
	hunt.stamina = minf(1.0, hunt.stamina + away * 0.08)
	hunt.timer = maxf(0.0, hunt.timer - away)
	if away > 9.0:
		colony.last_perch = Vector3.INF
		colony.last_hare = Vector3.INF
		colony.last_patrol = Vector3.INF
	if not colony.has_resident or colony.brood_departed:
		return
	colony.errands += (daylight_seconds(hour) - daylight_seconds(active_start)) / (12.0 * colony.temperament)
	var visits := floori(colony.errands)
	colony.errands -= visits
	var construction := mini(visits, BUILD_TRIPS - colony.twigs)
	colony.twigs += construction
	colony.meals = mini(5, colony.meals + visits - construction)
	colony.brood_departed = colony.meals >= 5

func setup(woodland: Node3D, local_ecology: Node3D) -> void:
	world = woodland
	ecology = local_ecology
	call_sounds["sparrow"] = song_wave(1280.0, 0.34)
	call_sounds["thrush"] = song_wave(1020.0, 0.47)
	call_sounds["woodpecker"] = song_wave(510.0, 0.28)
	call_sounds["kingfisher"] = song_wave(1740.0, 0.26)
	call_sounds["finch"] = song_wave(1650.0, 0.39)
	call_sounds["raven"] = song_wave(330.0, 0.52)
	call_sounds["dove"] = song_wave(475.0, 0.68)

func step(delta: float, time: float, observer: Vector3, targetable: bool, velocity := Vector3.ZERO) -> void:
	hour = time
	observer_velocity = velocity
	if player_pursuit != null and not player_pursuit.player:
		player_pursuit = null
	check_clock -= delta
	if check_clock <= 0.0:
		check_clock = 0.23
		stream(observer)
	threat = 0.0
	threat_name = ""
	attacker = null
	attacker_kind = ""
	visible_hunters.clear()
	huntable_birds.clear()
	resident_birds.clear()
	ground_prey.clear()
	if is_instance_valid(passing_predator):
		visible_hunters.append(passing_predator)
	if is_instance_valid(game) and game.is_raptor() and not (game.species == "owl" and game.skill_timer > 0.0):
		visible_hunters.append(game.player)
	if is_instance_valid(game):
		for group in [ecology.prospects, ecology.flock]:
			for bird: Node3D in group:
				if is_instance_valid(bird) and bird.is_visible_in_tree() and bird.position.distance_squared_to(observer) < WATCH_RADIUS * WATCH_RADIUS:
					if bird.get_meta("species", "") in ["goshawk", "owl", "falcon", "eagle", "hawk", "kestrel", "harrier"]:
						if group == ecology.flock and not bird.get_meta("roosting", false):
							visible_hunters.append(bird)
					else:
						huntable_birds.append(bird)
	update_wanderer(observer, targetable, delta)
	var nearby: Array[Territory] = []
	for colony in living.values():
		var offset: Vector3 = colony.nest_at - observer
		var range_sq := offset.x * offset.x + offset.z * offset.z
		if range_sq > (WATCH_RADIUS + 18.0) * (WATCH_RADIUS + 18.0):
			despawn(colony)
			continue
		nearby.append(colony)
		colony.next_step += delta
		if is_instance_valid(colony.predator) and hour >= colony.hunter_return:
			visible_hunters.append(colony.predator)
		if colony.has_resident:
			huntable_birds.append(colony.adult)
			resident_birds[colony.adult] = colony
		if is_instance_valid(colony.hare):
			huntable_birds.append(colony.hare)
			ground_prey[colony.hare] = colony
	update_travelers(observer, targetable, delta)
	huntable_birds.append_array(travelers)
	for colony in nearby:
		# Far birds use the elapsed interval instead of repeating physics work.
		var tick := colony.next_step
		if tick < 0.11 and observer.distance_squared_to(colony.nest_at) > 68.0 * 68.0 and not colony.hunt.player:
			continue
		colony.next_step = 0.0
		if is_instance_valid(colony.hare):
			update_hare(colony, observer, tick)
		update_fish(colony, time)
		if colony.has_resident:
			var before: Vector3 = colony.adult.position
			if not is_mobbing(colony.adult):
				update_resident(colony, tick)
			colony.adult.set_meta("velocity", (colony.adult.position - before) / maxf(tick, 0.001))
			update_brood(colony, tick)
			if observer.distance_to(colony.adult.position) < 31.0 and colony.adult.visible and hour >= colony.next_song and colony.phase == Phase.REST and colony.flee_time <= 0.0 and not world.night:
				colony.song.play()
				colony.next_song = hour + 8.0 + sin(colony.key.x * 31.0 + hour) * 3.0
	for colony in nearby:
		# A resident hunter can travel well outside the home tile.
		update_predator(colony, observer, targetable, delta)
	if wanderer != null:
		update_predator(wanderer, observer, targetable, delta)
	update_passing_predator(observer, targetable, delta)
	encounters(delta)

func stream(observer: Vector3) -> void:
	var key := Vector2i(floori(observer.x / Terrain.TILE), floori(observer.z / Terrain.TILE))
	for candidate in living.keys():
		if maxi(absi(candidate.x - key.x), absi(candidate.y - key.y)) > 1:
			despawn(living[candidate])
	for offset in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var candidate: Vector2i = key + offset
		if living.has(candidate) or empty.has(candidate):
			continue
		var tile: Node3D = world.terrain.active.get(candidate)
		if not is_instance_valid(tile) or not tile.get_meta("detail", false):
			continue
		var colony: Territory = known.get(candidate)
		if colony == null:
			colony = find_territory(candidate, tile.get_meta("perches", PackedVector3Array()))
			if colony == null:
				empty[candidate] = true
				continue
			known[candidate] = colony
		var offset_to_site := colony.nest_at - observer
		if Vector2(offset_to_site.x, offset_to_site.z).length_squared() > WATCH_RADIUS * WATCH_RADIUS:
			continue
		spawn(colony)
		break

func find_territory(key: Vector2i, perches: PackedVector3Array) -> Territory:
	if perches.is_empty():
		return null
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector3i(key.x, key.y, Terrain.SEED + 91 + 997 * region_index))
	var has_resident := random.randf() < 0.72 * DENSITY
	var has_predator := random.randf() < 0.52 * DENSITY
	if not has_resident and not has_predator:
		return null
	var center := Vector3(key.x * Terrain.TILE + 56.0, 0, key.y * Terrain.TILE + 56.0)
	var wet := find_water(center)
	var preference := center + Vector3(random.randf_range(-17, 17), 0, random.randf_range(-17, 17))
	if wet.is_finite() and random.randf() < 0.62:
		preference = world.bank_point(wet, 8.0)
	var site := Vector3.INF
	var distance := 72.0
	for perch in perches:
		if world.terrain.habitat_at(perch) == Habitats.Kind.STARTER:
			continue
		var range_to_site := Vector2(perch.x - preference.x, perch.z - preference.z).length()
		if range_to_site < distance:
			site = perch
			distance = range_to_site
	if not site.is_finite():
		return null
	var colony := Territory.new()
	colony.temperament = random.randf_range(0.75, 1.24)
	colony.hunt.hunger = random.randf_range(0.31, 0.92)
	colony.dormant_at = hour
	colony.key = key
	colony.has_resident = has_resident
	colony.nest_at = site
	colony.water_at = wet if wet.is_finite() and wet.distance_to(site) < 38.0 else Vector3.INF
	colony.habitat = Habitats.Kind.WILLOW if colony.water_at.is_finite() else world.terrain.habitat_at(site)
	colony.species = Habitats.species_for(colony.habitat, colony.water_at.is_finite())
	colony.twig_at = dry_patch(site, Vector3(-9, 0, 6))
	colony.food_at = dry_patch(site, Vector3(8, 0, -9))
	if colony.species == "woodpecker":
		colony.food_at = site + Vector3(0.4, 0.9, 0.3)
	elif colony.species == "kingfisher":
		colony.food_at = colony.water_at
	colony.twigs = BUILD_TRIPS if random.randf() < 0.27 else random.randi_range(0, 2)
	colony.meals = random.randi_range(0, 2) if colony.twigs == BUILD_TRIPS else 0
	colony.wait = random.randf_range(0.35, 3.5)
	if has_predator:
		colony.predator_kind = RESIDENT_PREDATORS[region_index][random.randi_range(0, 4)]
		colony.predator_phase = random.randf_range(0, 39)
	return colony

func dry_patch(site: Vector3, offset: Vector3) -> Vector3:
	var point := site + offset
	if world.shore_gap(point) < 2.5:
		point = world.bank_point(point, 4.0)
	point.y = world.ground_at(point) - 0.29
	return point

func find_water(center: Vector3) -> Vector3:
	var water := Vector3(world.river_center(center.z), -0.68, center.z)
	var gap := water.distance_to(center)
	for pond: Vector3 in world.PONDS:
		var towards := Vector2(center.x - pond.x, center.z - pond.y).normalized()
		var near_bank := Vector3(pond.x + towards.x * (pond.z - 3.5), -0.71, pond.y + towards.y * (pond.z - 3.5))
		if near_bank.distance_to(center) < gap:
			water = near_bank
			gap = water.distance_to(center)
	return water if gap < 64.0 else Vector3.INF

func spawn(colony: Territory) -> void:
	resume_colony(colony)
	var root := Node3D.new()
	add_child(root)
	colony.root = root
	living[colony.key] = colony
	if not colony.predator_kind.is_empty():
		make_predator(colony)
		if colony.last_patrol.is_finite():
			colony.predator.position = colony.last_patrol
		colony.predator.visible = hour >= colony.hunter_return
	if colony.predator_kind in LAND_HUNTERS or colony.habitat in [Habitats.Kind.BIRCH, Habitats.Kind.PRAIRIE]:
		make_hare(colony)
		if colony.last_hare.is_finite():
			colony.hare.position = colony.last_hare
	if not colony.has_resident:
		return
	colony.adult = new_bird(root, colony.species, colony.nest_at + Vector3.UP * 0.24, 0.88)
	if colony.last_perch.is_finite():
		colony.adult.position = colony.last_perch
	colony.adult.visible = colony.fled_today <= 0.0
	colony.flee_goal = Vector3.INF
	colony.flee_time = 0.0
	colony.song = AudioStreamPlayer3D.new()
	colony.adult.add_child(colony.song)
	colony.song.stream = call_sounds.get(colony.species, call_sounds.sparrow)
	colony.song.max_distance = 38.0
	colony.song.unit_size = 7.0
	colony.song.volume_db = -15.0
	colony.next_song = hour + 2.0 + fposmod(colony.key.x + colony.key.y * 6.0, 7.0)
	colony.nest = Node3D.new()
	root.add_child(colony.nest)
	colony.nest.position = colony.nest_at - Vector3.UP * 0.16
	for i in range(colony.twigs):
		add_twig(colony, i)
	if colony.twigs == BUILD_TRIPS:
		grow_brood(colony)
	colony.bundle = Bird.ellipsoid(colony.adult, Vector3(0, 0.16, -0.88), Vector3(0.51, 0.09, 0.12), Color("b89a68"))
	colony.bundle.hide()
	if colony.species == "kingfisher":
		for i in range(3):
			var fish := Node3D.new()
			fish.set_meta("species", "fish")
			if i < colony.fish_until.size() and colony.fish_until[i] > hour:
				fish.hide()
				fish.set_meta("returns", colony.fish_until[i])
			root.add_child(fish)
			Bird.ellipsoid(fish, Vector3.ZERO, Vector3(0.42, 0.26, 0.82), Color("bed8a2"))
			Bird.ellipsoid(fish, Vector3(0, 0, 0.44), Vector3(0.09, 0.32, 0.31), Color("82b289"))
			colony.fish.append(fish)
	else:
		make_food_patch(colony)
	colony.phase = Phase.REST
	colony.wait = clampf(colony.wait, 0.35, 1.7)

func despawn(colony: Territory) -> void:
	suspend_colony(colony)
	living.erase(colony.key)
	colony.root.hide()
	colony.root.queue_free()
	colony.root = null
	colony.twig = null
	colony.nest = null
	colony.adult = null
	colony.food = null
	colony.bundle = null
	colony.brood = null
	colony.predator = null
	colony.hare = null
	colony.song = null
	colony.fish.clear()

func new_bird(parent: Node3D, kind: String, at: Vector3, body_scale: float) -> Node3D:
	var bird := Bird.new()
	parent.add_child(bird)
	bird.position = at
	bird.scale = Vector3.ONE * body_scale
	bird.build(kind)
	bird.set_meta("species", kind)
	return bird

func add_twig(colony: Territory, trip: int) -> void:
	for i in range(3):
		var angle := (trip * 3 + i) * TAU / 12.0
		var at := Vector3(cos(angle) * 0.35, 0.03 + float(trip) * 0.026, sin(angle) * 0.35)
		var stick := Bird.ellipsoid(colony.nest, at, Vector3(0.56, 0.105, 0.14), Color("b2915e") if i % 2 else Color("77573b"))
		stick.rotation.y = -angle + PI * 0.5
	if trip == BUILD_TRIPS - 1:
		Bird.ellipsoid(colony.nest, Vector3(0, -0.002, 0), Vector3(0.90, 0.24, 0.92), Color("92734f"))

func grow_brood(colony: Territory) -> void:
	if colony.brood_departed:
		return
	if is_instance_valid(colony.brood):
		colony.brood.queue_free()
	var at := colony.nest_at + Vector3.UP * 0.08
	if colony.meals >= 2:
		colony.brood = new_bird(colony.root, colony.species, at, minf(0.68, 0.35 + 0.045 * colony.meals))
		colony.brood.rotation.y = 0.5
	else:
		colony.brood = Node3D.new()
		colony.root.add_child(colony.brood)
		colony.brood.position = at
		for i in range(2):
			Bird.ellipsoid(colony.brood, Vector3(-0.13 + i * 0.24, 0, 0), Vector3(0.18, 0.27, 0.19), Color("f0e5c5"))

func update_brood(colony: Territory, delta: float) -> void:
	if colony.meals < 2 or not is_instance_valid(colony.brood):
		return
	var chick := colony.brood
	var nest := colony.nest_at + Vector3.UP * 0.08
	var wiggle := hour * 2.3 + colony.key.x
	if world.night:
		chick.position = chick.position.move_toward(nest, delta * 5.5)
		chick.pose(delta, false, 0.0)
		chick.rotation.x = -0.18
		return
	if colony.meals >= 5:
		colony.brood_departed = true
		colony.brood = null
		adopt_fledgling(chick, nest)
		return
	var rise := pow(maxf(0.0, sin(wiggle * 0.32)), 2.0)
	var practice := (colony.meals - 2) * 1.25 * rise
	var destination := nest + Vector3(cos(wiggle) * practice, maxf(practice * 0.65, 0.07 * absf(sin(wiggle * 2.0))), sin(wiggle) * practice)
	ecology.move_bird(chick, destination, 4.5, delta)
	chick.pose(delta, practice > 0.16, 0.3)
	chick.rotation.x = sin(wiggle * 1.5) * 0.15

func make_food_patch(colony: Territory) -> void:
	var patch := Node3D.new()
	colony.root.add_child(patch)
	patch.position = colony.food_at
	colony.food = patch
	var food_type := "seed" if colony.species in ["sparrow", "finch", "dove"] else "worm"
	if colony.species == "woodpecker":
		food_type = "insect"
	patch.set_meta("kind", food_type)
	for i in range(5):
		var point := Vector3(cos(i * 2.4) * 0.26, 0.06, sin(i * 2.4) * 0.26)
		var color := Color("e5cc83") if food_type == "seed" else Color("dba981")
		Bird.ellipsoid(patch, point, Vector3(0.14, 0.08, 0.23), color)
	patch.visible = colony.food_clock <= 0.0
	var twig := Bird.ellipsoid(colony.root, colony.twig_at + Vector3.UP * 0.035, Vector3(0.71, 0.088, 0.12), Color("9c764d"))
	twig.rotation.y = 0.44
	colony.twig = twig

func update_fish(colony: Territory, time: float) -> void:
	for i in range(colony.fish.size()):
		var swimmer := colony.fish[i]
		var wave := time * 0.59 + i * 2.14
		var at := colony.water_at + Vector3(sin(wave) * 1.69, -0.14 - i * 0.16, cos(wave) * 2.7)
		if not world.water_at(at):
			at = world.bank_point(at, -0.9)
		var direction := at - swimmer.position
		swimmer.position = at
		if Vector2(direction.x, direction.z).length_squared() > 0.001:
			swimmer.rotation.y = atan2(-direction.x, -direction.z)
		if not swimmer.visible and time > float(swimmer.get_meta("returns", INF)):
			swimmer.show()

func update_resident(colony: Territory, delta: float) -> void:
	if colony.food_clock > 0.0:
		colony.food_clock = maxf(0, colony.food_clock - delta)
		if colony.food_clock <= 0 and is_instance_valid(colony.food):
			if colony.species != "woodpecker":
				var heading := Vector3.FORWARD.rotated(Vector3.UP, randf_range(-PI, PI))
				colony.food_at = dry_patch(colony.nest_at, heading * randf_range(5.0, 17.0))
				colony.food.position = colony.food_at
			colony.food.show()
	if colony.fled_today > 0.0:
		colony.fled_today -= delta
		if colony.fled_today <= 0:
			colony.adult.position = colony.nest_at + Vector3.UP * 0.24
			colony.adult.show()
		return
	var home := colony.nest_at + Vector3.UP * 0.23
	if evade(colony, delta):
		return
	if world.night and colony.phase not in [Phase.RETURN_TWIG, Phase.RETURN_FOOD]:
		if move_resident(colony, home, 7.3, delta):
			rest(colony, 0.7)
			colony.adult.rotation.x = -0.18
		return
	match colony.phase:
		Phase.REST:
			colony.wait -= delta
			var action := colony.wait * 3.8 + colony.key.x
			colony.adult.rotation.y += cos(action) * delta * 1.45
			colony.adult.rotation.x = -0.24 * pow(maxf(0, sin(action * 1.7)), 4.0)
			colony.adult.pose(delta, false, 0.0)
			if colony.wait <= 0:
				var hungry := colony.twigs == BUILD_TRIPS and not colony.brood_departed
				if colony.food_clock > 1.2 or randf() < (0.13 if hungry else (0.65 if colony.brood_departed else 0.25)):
					# Scouting from a different branch instead of waiting for a patch to regrow.
					colony.phase = Phase.EXPLORE
					var heading := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
					var destination := home + heading * randf_range(6.0, 19.0)
					colony.excursion = destination
					colony.excursion.y = world.ground_at(destination) + randf_range(2.7, 7.2)
					if colony.species == "kingfisher":
						colony.excursion = colony.water_at + Vector3.UP * randf_range(2.2, 4.2) + heading * 3.0
					else:
						var best := 9.0
						for branch: Vector3 in world.branches_near(destination):
							if branch.distance_to(destination) < best and branch.distance_to(home) > 2.0:
								colony.excursion = branch
								best = branch.distance_to(destination)
					return
				if colony.twigs < BUILD_TRIPS:
					var heading := Vector3.FORWARD.rotated(Vector3.UP, randf_range(-PI, PI))
					colony.twig_at = dry_patch(home, heading * randf_range(5.0, 13.0))
					if is_instance_valid(colony.twig):
						colony.twig.position = colony.twig_at + Vector3.UP * 0.035
				colony.phase = Phase.FLY_TO_TWIG if colony.twigs < BUILD_TRIPS else Phase.FLY_TO_FOOD
		Phase.EXPLORE:
			if move_resident(colony, colony.excursion, 8.1, delta, 0.30):
				var perch: Vector3 = world.branch_at(colony.adult.position, 0.4)
				if perch.is_finite():
					colony.adult.position = perch
					rest(colony, 1.25)
				else:
					colony.phase = Phase.FLY_TO_TWIG if colony.twigs < BUILD_TRIPS else Phase.FLY_TO_FOOD
		Phase.FLY_TO_TWIG:
			if move_resident(colony, colony.twig_at + Vector3.UP * 2.2, 6.6, delta):
				colony.phase = Phase.PICK_TWIG
				colony.wait = randf_range(0.25, 0.78)
		Phase.PICK_TWIG:
			if peck(colony, colony.twig_at + Vector3.UP * 0.13, delta):
				show_bundle(colony, false)
				colony.phase = Phase.RETURN_TWIG
		Phase.RETURN_TWIG:
			if move_resident(colony, home, 6.8, delta):
				colony.bundle.hide()
				add_twig(colony, colony.twigs)
				colony.twigs += 1
				if colony.twigs == BUILD_TRIPS:
					grow_brood(colony)
				rest(colony, 2.15)
		Phase.FLY_TO_FOOD:
			if move_resident(colony, colony.food_at + Vector3.UP * 2.3, 6.2, delta):
				colony.phase = Phase.SEARCH
				colony.wait = randf_range(0.34, 1.12)
		Phase.SEARCH:
			if colony.species == "kingfisher":
				fish_for_brood(colony, delta)
			elif is_instance_valid(colony.food) and colony.food.visible:
				if peck(colony, colony.food_at + Vector3.UP * 0.21, delta):
					colony.food.hide()
					colony.food_clock = randf_range(6.0, 12.0)
					show_bundle(colony, true)
					colony.phase = Phase.RETURN_FOOD
			elif move_resident(colony, home, 6.3, delta):
				rest(colony, 3.0)
		Phase.RETURN_FOOD:
			if move_resident(colony, home, 7.5, delta):
				colony.bundle.hide()
				colony.meals += 1
				if colony.meals <= 5:
					grow_brood(colony)
				rest(colony, 1.8 if colony.brood_departed else 2.4)

func fish_for_brood(colony: Territory, delta: float) -> void:
	for swimmer in colony.fish:
		if swimmer.visible:
			if move_resident(colony, swimmer.position + Vector3.UP * 0.13, 10.2, delta, 0.47):
				ecology.catch_fish(swimmer, hour)
				show_bundle(colony, true)
				colony.phase = Phase.RETURN_FOOD
			return
	if move_resident(colony, colony.nest_at, 7.5, delta):
		rest(colony, 3.0)

func move_resident(colony: Territory, to: Vector3, pace: float, delta: float, reach := 0.17) -> bool:
	var bird := colony.adult
	var heading := to - bird.position
	if Vector2(heading.x, heading.z).length_squared() > 0.001:
		bird.rotation.y = lerp_angle(bird.rotation.y, atan2(-heading.x, -heading.z), minf(1.0, delta * 7.0))
	bird.rotation.x = lerpf(bird.rotation.x, clampf(heading.y * 0.12, -0.54, 0.37), minf(1.0, delta * 7.0))
	bird.position = bird.position.move_toward(to, pace * delta / colony.temperament)
	if heading.length_squared() > 2.25 and not world.water_at(bird.position):
		bird.position.y = maxf(bird.position.y, world.ground_at(bird.position) + 0.4)
	var reached := bird.position.distance_to(to) <= reach
	bird.pose(delta, not reached, 0.37)
	return reached

func peck(colony: Territory, ground: Vector3, delta: float) -> bool:
	if not move_resident(colony, ground, 3.45, delta):
		return false
	colony.adult.rotation.x = -0.19 - 0.51 * pow(sin(hour * 7.2), 2.0)
	colony.wait -= delta
	return colony.wait <= 0.0

func rest(colony: Territory, duration: float) -> void:
	colony.adult.rotation.x = 0.0
	colony.adult.pose(0.0, false, 0.0)
	colony.phase = Phase.REST
	colony.wait = duration * colony.temperament * randf_range(0.60, 1.10)

func show_bundle(colony: Territory, is_food: bool) -> void:
	var shape := Vector3(0.51, 0.09, 0.12)
	var color := Color("b89a68")
	if is_food:
		shape = Vector3(0.38, 0.34, 0.18) if colony.species == "kingfisher" else Vector3(0.26, 0.14, 0.15)
		color = Color("a9d8b7") if colony.species == "kingfisher" else Color("edac8a")
	colony.bundle.scale = shape
	(colony.bundle.material_override as StandardMaterial3D).albedo_color = color
	colony.bundle.show()

func make_hare(colony: Territory) -> void:
	var at := dry_patch(colony.nest_at, Vector3(12.0, 0.0, 9.0))
	at.y = world.ground_at(at)
	colony.hare_home = at
	colony.hare_goal = at
	var hare := Node3D.new()
	hare.set_meta("kind", "hare")
	colony.root.add_child(hare)
	colony.hare = hare
	hare.position = at
	hare.visible = hour >= colony.hare_return
	var coat := Color("92765a")
	Bird.ellipsoid(hare, Vector3.ZERO, Vector3(0.58, 0.59, 0.94), coat)
	Bird.ellipsoid(hare, Vector3(0, 0.20, -0.40), Vector3(0.40, 0.45, 0.48), coat)
	Bird.ellipsoid(hare, Vector3(0, 0.03, 0.46), Vector3(0.22, 0.23, 0.27), Color("d6c6a6"))
	for side in [-1.0, 1.0]:
		var ear := Bird.ellipsoid(hare, Vector3(side * 0.12, 0.51, -0.37), Vector3(0.13, 0.46, 0.14), coat)
		ear.rotation.z = side * -0.16
		Bird.ellipsoid(hare, Vector3(side * 0.17, 0.24, -0.53), Vector3(0.08, 0.08, 0.08), Color("302724"))

func update_hare(colony: Territory, observer: Vector3, delta: float) -> void:
	var hare := colony.hare
	if not hare.visible:
		if hour < colony.hare_return:
			return
		hare.position = colony.hare_home
		hare.show()
	var at := hare.position
	if hour >= colony.hare_scan:
		colony.hare_scan = hour + 0.22
		var hunter := nearest_hunter(at, 14.0)
		var escape_from := hunter.position if is_instance_valid(hunter) else observer
		var fleeing := is_instance_valid(hunter) or at.distance_to(observer) < 5.0
		if fleeing:
			var away := Vector3(at.x - escape_from.x, 0, at.z - escape_from.z).normalized()
			if away.is_zero_approx():
				away = Vector3.RIGHT
			# Keep an escape route even when the threat approaches from across a river.
			colony.hare_goal = at + away * 13.0
			hare.set_meta("sprint_until", hour + 1.4)
		elif hour >= float(hare.get_meta("sprint_until", 0.0)) and hour >= colony.hare_pause:
			var angle := randf() * TAU
			var forage := Vector3(cos(angle), 0, sin(angle)) * randf_range(2.0, 9.0)
			colony.hare_goal = dry_patch(colony.hare_home, forage)
			colony.hare_pause = hour + randf_range(1.7, 4.8)
	var sprint := hour < float(hare.get_meta("sprint_until", 0.0))
	var walking := Vector2(at.x - colony.hare_goal.x, at.z - colony.hare_goal.z).length_squared() > 0.12
	colony.hare_stride += delta * (14.0 if sprint else 8.0)
	var hop := maxf(0.0, sin(colony.hare_stride)) if walking else 0.0
	var stride := 10.8 if sprint else (1.45 + hop * 2.75)
	move_ground_hunter(hare, colony.hare_goal, stride, delta)
	hare.position.y -= 0.45
	hare.position.y += hop * (0.38 if sprint else 0.18)
	hare.rotation.x = 0.15 * cos(colony.hare_stride) if walking else -0.22 * absf(sin(hour * 3.0))
	hare.set_meta("velocity", (hare.position - at) / maxf(delta, 0.001))

# One ground hunter can range between territories, including the starting valley.
func update_wanderer(observer: Vector3, active: bool, delta: float) -> void:
	if wanderer != null:
		wander_age += delta
		var distance := wanderer.predator.position.distance_to(observer)
		if distance > 105.0 or (wander_age > 52.0 and distance > 24.0):
			if wanderer.hunt.player:
				start_search(wanderer.hunt)
			wanderer.root.queue_free()
			wanderer = null
			ground_delay = Habitats.next_visit(wander_age, randf_range(2.5, 6.0))
		else:
			visible_hunters.append(wanderer.predator)
		return
	if not active:
		return
	ground_delay -= delta
	if ground_delay > 0.0:
		return
	wanderer = Territory.new()
	wander_age = 0.0
	wanderer.root = Node3D.new()
	add_child(wanderer.root)
	wanderer.predator_kind = LAND_HUNTERS.pick_random()
	wanderer.nest_at = dry_patch(observer, observer_velocity.limit_length(8.0))
	make_predator(wanderer)
	var heading := Vector3.FORWARD.rotated(Vector3.UP, randf_range(0.0, TAU))
	var start := dry_patch(wanderer.nest_at, heading * randf_range(18.0, 30.0))
	wanderer.predator.position = start + Vector3.UP * 0.8
	wanderer.predator.rotation.y = atan2(heading.x, heading.z)
	wanderer.hunt.waypoint = wanderer.nest_at
	wanderer.hunt.next_turn = hour + 10.0
	visible_hunters.append(wanderer.predator)

func make_viper(parent: Node3D, at: Vector3) -> Node3D:
	var snake := Node3D.new()
	parent.add_child(snake)
	snake.position = at
	for i in range(10):
		var width := 0.23 - 0.014 * i
		var color := Color("a09046") if i % 2 else Color("625835")
		Bird.ellipsoid(snake, Vector3(0, 0, 0.18 * i), Vector3(width, width, 0.30), color)
	Bird.ellipsoid(snake, Vector3(0, 0.1, -0.16), Vector3(0.36, 0.23, 0.44), Color("8a833d"))
	for side in [-1.0, 1.0]:
		Bird.ellipsoid(snake, Vector3(side * 0.135, 0.16, -0.23), Vector3(0.08, 0.08, 0.08), Color("ffa439"))
	snake.set_meta("kind", "viper")
	return snake

func make_predator(colony: Territory) -> void:
	var at := colony.nest_at + Vector3(19, 11, 14)
	if colony.predator_kind not in LAND_HUNTERS:
		at.y = maxf(at.y, world.ground_at(at) + 5.0)
		colony.predator = new_bird(colony.root, colony.predator_kind, at, 1.44)
		colony.predator.set_meta("kind", colony.predator_kind)
		return
	if colony.predator_kind == "viper":
		at.y = world.ground_at(at) - 0.21
		colony.predator = make_viper(colony.root, at)
		return
	var fox := Node3D.new()
	colony.root.add_child(fox)
	at.y = world.ground_at(at) + 0.55
	fox.position = at
	var coat := Color("b56337") if colony.predator_kind == "fox" else Color("704a33")
	fox.scale = Vector3.ONE if colony.predator_kind == "fox" else Vector3.ONE * 0.68
	Bird.ellipsoid(fox, Vector3.ZERO, Vector3(0.53, 0.53, 1.48), coat)
	Bird.ellipsoid(fox, Vector3(0, 0.15, -0.71), Vector3(0.44, 0.44, 0.47), coat)
	Bird.ellipsoid(fox, Vector3(0, 0.08, -0.96), Vector3(0.25, 0.22, 0.37), Color("ecd5b4"))
	for side in [-1.0, 1.0]:
		Bird.ellipsoid(fox, Vector3(side * 0.14, 0.41, -0.67), Vector3(0.14, 0.34, 0.16), coat)
		for z in [-0.47, 0.43]:
			Bird.ellipsoid(fox, Vector3(side * 0.18, -0.35, z), Vector3(0.11, 0.56, 0.14), Color("574137"))
	Bird.ellipsoid(fox, Vector3(0.11, 0.14, 0.91), Vector3(0.38, 0.43, 0.86), coat)
	Bird.ellipsoid(fox, Vector3(0.12, 0.16, 1.26), Vector3(0.24, 0.29, 0.39), Color("ecd5b4"))
	fox.set_meta("kind", colony.predator_kind)
	colony.predator = fox

func update_predator(colony: Territory, observer: Vector3, targetable: bool, delta: float) -> void:
	if not is_instance_valid(colony.predator):
		return
	colony.predator.visible = hour >= colony.hunter_return
	if not colony.predator.visible:
		return
	var ground := colony.predator_kind in LAND_HUNTERS
	var asleep: bool = not ground and (world.night != (colony.predator_kind == "owl"))
	var predator := colony.predator
	if asleep:
		if not predator.get_meta("roosting", false):
			if colony.hunt.player:
				start_search(colony.hunt)
			colony.hunt.quarry = null
			colony.hunt.mode = HuntMode.PATROL
			colony.hunt.stamina = minf(1.0, colony.hunt.stamina + 0.4)
			predator.set_meta("roosting", true)
			var preferred := colony.nest_at + Vector3(11, 2, 4)
			var perch := preferred
			var best := 22.0
			for site: Vector3 in world.branches_near(preferred):
				var distance := site.distance_to(preferred)
				if distance < best and site.distance_to(colony.nest_at) > 5.0:
					best = distance
					perch = site
			predator.set_meta("roost", perch)
		var roost: Vector3 = predator.get_meta("roost")
		ecology.move_bird(predator, roost, 9.0, delta)
		if predator.position.distance_squared_to(roost) < 0.06:
			predator.pose(delta, false, 0.0)
		return
	predator.set_meta("roosting", false)
	var hunt := colony.hunt
	var planar := predator.position - hunt.waypoint
	if hour >= hunt.next_turn or Vector2(planar.x, planar.z).length() < 1.3:
		hunt.next_turn = hour + randf_range(3.2, 7.5)
		var radius := randf_range(8.0, 28.0) if ground else randf_range(15.0, 41.0)
		var angle := randf_range(-PI, PI)
		hunt.waypoint = colony.nest_at + Vector3(cos(angle) * radius, randf_range(4.5, 12.0), sin(angle) * radius)
		if ground:
			hunt.waypoint = dry_patch(hunt.waypoint, Vector3.ZERO)
	hunt_step(predator, colony.predator_kind, hunt, hunt.waypoint, true, observer, targetable, delta)

func hunt_step(predator: Node3D, kind: String, hunt: Hunt, patrol: Vector3, active: bool, observer: Vector3, targetable: bool, delta: float) -> void:
	var charging := hunt.mode == HuntMode.CHASE
	hunt.stamina = clampf(hunt.stamina + delta * (-0.14 if charging else 0.078), 0.0, 1.0)
	hunt.hunger = minf(1.0, hunt.hunger + delta * (0.026 if charging else 0.019))
	if diverted(predator, delta):
		if hunt.player:
			start_search(hunt)
		hunt.mode = HuntMode.PATROL
		hunt.player = false
		hunt.quarry = null
		return
	var ground := kind in LAND_HUNTERS
	var speed := 3.75 if ground else (7.6 if kind == "owl" else (13.5 if predator == passing_predator else 9.0))
	var chase_speed := 30.5
	match kind:
		"owl": chase_speed = 25.5
		"fox": chase_speed = 13.0
		"marten": chase_speed = 15.0
		"viper":
			speed = 2.7
			chase_speed = 12.6
	var target := patrol
	if hunt.mode == HuntMode.RECOVER and predator == passing_predator and hunt.timer <= 4.1:
		var circle := Vector3(cos(hour * 0.95), 0.0, sin(hour * 0.95))
		target = hunt.last_seen + circle * 14.0 + Vector3.UP * 8.0
	hunt.timer = maxf(0.0, hunt.timer - delta)
	hunt.sense -= delta
	if hunt.mode == HuntMode.RECOVER and hunt.timer <= 0:
		hunt.mode = HuntMode.PATROL
	if hunt.mode == HuntMode.PATROL and active and hunt.sense <= 0 and hunt.stamina >= 0.58 and hunt.hunger >= 0.47:
		hunt.sense = randf_range(0.14, 0.29)
		choose_quarry(predator, kind, hunt, observer, targetable)
	if hunt.mode in [HuntMode.STALK, HuntMode.CHASE]:
		var trackable := targetable and not is_instance_valid(attacker) if hunt.player else is_instance_valid(hunt.quarry) and hunt.quarry.is_visible_in_tree() and not hunt.quarry.is_queued_for_deletion()
		if not trackable or hunt.timer <= 0 or hunt.stamina <= 0.06:
			start_search(hunt)
		else:
			var at := observer if hunt.player else hunt.quarry.position
			var distance := at.distance_to(predator.position)
			if hunt.sense <= 0 or (distance < 1.5 and hunt.lost == 0.0):
				hunt.sense = 0.12
				if can_track(predator, kind, at, true):
					if not hunt.player or hunt.mode != HuntMode.CHASE:
						hunt.last_seen = at
					hunt.lost = 0.0
				else:
					hunt.lost += 0.12
					if hunt.lost >= 0.48:
						start_search(hunt)
			if hunt.mode in [HuntMode.STALK, HuntMode.CHASE]:
				if hunt.mode == HuntMode.STALK and hunt.lost == 0.0:
					hunt.alert = minf(1.0, hunt.alert + delta * (0.48 if hunt.player else 1.15) * (0.75 + 0.4 * hunt.hunger))
					if hunt.alert >= 0.56 or (not hunt.player and distance < 1.15):
						hunt.mode = HuntMode.CHASE
						hunt.timer = 5.2 if ground else 6.4
						if hunt.player:
							# Commit to one pass. Anticipate steady flight but never steer
							# back onto a bird that banks or dives after the warning.
							hunt.ground_attack = ground
							hunt.windup = 0.44 if ground else 0.38
							var lead_time := minf(1.25, hunt.windup + distance / (chase_speed * 0.85))
							hunt.last_seen = at + observer_velocity.limit_length(18.0) * lead_time
							hunt.strike_line = predator.position.direction_to(hunt.last_seen)
							hunt.strike_goal = hunt.last_seen + hunt.strike_line * (2.0 if ground else 5.0)
							hunt.timer = hunt.windup + clampf(distance / chase_speed + 0.6, 0.65, 2.0)
							game.chirp(540, 0.16)
				if hunt.player and hunt.alert > threat:
					threat = hunt.alert
					threat_name = kind
				target = hunt.last_seen
				if hunt.mode == HuntMode.CHASE:
					speed = chase_speed
					if hunt.player:
						hunt.windup -= delta
						target = hunt.strike_goal
						speed *= 0.85
						var offset := at - predator.position
						if hunt.windup > 0.0:
							speed = minf(speed * 0.20, maxf(0, distance - 3.0))
						elif distance < (0.99 if ground else 1.10) and hunt.lost == 0.0 and can_track(predator,kind,at,true):
							take_quarry(predator,kind,hunt)
						elif offset.dot(hunt.strike_line) < -1.2 or predator.position.distance_to(target) < 0.55 or hunt.lost > 0.0:
							start_search(hunt)
							hunt.stamina = minf(hunt.stamina, 0.25)
					elif hunt.lost == 0.0:
						var velocity: Vector3 = hunt.quarry.get_meta("velocity", Vector3.ZERO)
						var lead := clampf(distance / chase_speed * 0.64, 0.0, 0.70) * smoothstep(1.2, 5.0, distance)
						target = at + velocity.limit_length(34.0) * lead
						if distance < (1.18 if ground else 1.45):
							take_quarry(predator, kind, hunt)
							target = patrol
							speed = 4.0 if ground else 10.0
				else:
					var flank := (target - predator.position).cross(Vector3.UP).normalized() * hunt.flank
					match kind:
						"marten":
							target += flank * 4.5
							speed = 6.0
						"viper":
							speed = 0.6
						"owl":
							target.y += 0.8
							speed = 13.0
						"goshawk":
							target += flank * 3.5 + Vector3.UP * 3.5
							speed = 15.0
						_:
							speed = 3.0
	if hunt.mode == HuntMode.SEARCH:
		if hunt.timer <= 0.0:
			hunt.mode = HuntMode.RECOVER
			hunt.timer = randf_range(5.0, 9.0)
		else:
			var spread := 2.3 if ground else 5.2
			target = hunt.last_seen + Vector3(cos(hour * 2.1) * spread, 0.0 if ground else 4.0, sin(hour * 2.1) * spread)
			speed = 4.8 if ground else 11.0
	if ground:
		move_ground_hunter(predator, target, speed, delta)
	else:
		target.y = maxf(target.y, world.ground_at(target) + 0.47)
		ecology.move_bird(predator, target, speed, delta)
		predator.position.y = maxf(predator.position.y, world.ground_at(predator.position) + 0.47)

func choose_quarry(predator: Node3D, kind: String, hunt: Hunt, observer: Vector3, targetable: bool) -> void:
	var best := INF
	var distinct_species: bool = not is_instance_valid(game) or (game.species != kind and not (game.species == "owl" and game.skill_timer > 0.0))
	if targetable and distinct_species and player_pursuit == null and hour >= player_safe_until and not is_instance_valid(attacker) and can_track(predator, kind, observer, false):
		best = observer.distance_to(predator.position) * (0.72 if predator == passing_predator else 0.94)
		hunt.player = true
	for bird in huntable_birds:
		if not is_instance_valid(bird) or not bird.is_visible_in_tree() or bird.is_queued_for_deletion() or is_mobbing(bird):
			continue
		var distance := predator.position.distance_to(bird.position)
		if distance < best and Diet.can_hunt(kind, bird) and can_track(predator, kind, bird.position, false):
			best = distance
			hunt.player = false
			hunt.quarry = bird
	if hunt.player or is_instance_valid(hunt.quarry):
		if hunt.player:
			player_pursuit = hunt
		hunt.last_seen = observer if hunt.player else hunt.quarry.position
		hunt.flank = [-1.0, 1.0].pick_random()
		hunt.mode = HuntMode.STALK
		hunt.timer = 3.0
		hunt.alert = 0.0
		hunt.lost = 0.0

func can_track(predator: Node3D, kind: String, at: Vector3, locked: bool) -> bool:
	var ground := kind in LAND_HUNTERS
	var offset := at - predator.position
	var distance := offset.length()
	var reach := 23.0 if ground else (32.0 if kind == "owl" else 39.0)
	if kind == "viper":
		reach = 9.0
	if distance > reach * (1.48 if locked else 1.0):
		return false
	if not locked and distance > 8.0 and (-predator.basis.z.normalized()).dot(offset.normalized()) < -0.28:
		return false
	if ground:
		var height: float = at.y - world.ground_at(at)
		if height > (1.75 if kind == "marten" else 1.25) or world.water_at(at):
			return false
		for sample in [0.25, 0.5, 0.75]:
			if world.water_at(predator.position.lerp(at, sample)):
				return false
		return true
	return not (world.water_at(at) and at.y < -0.08) and not beneath_cover(at)

func start_search(hunt: Hunt) -> void:
	if hunt == player_pursuit:
		player_pursuit = null
		player_safe_until = maxf(player_safe_until, hour + randf_range(10.0, 15.0))
	hunt.player = false
	hunt.quarry = null
	hunt.alert = 0.0
	hunt.mode = HuntMode.SEARCH
	hunt.timer = randf_range(2.0, 3.4)

func prey_for(kind: String) -> Array:
	var choices: Array = huntable_birds.duplicate()
	if kind in ["eagle", "kestrel", "harrier", "owl"]:
		for hunter in visible_hunters:
			if hunter != game.player and is_instance_valid(hunter) and Diet.can_hunt(kind, hunter):
				choices.append(hunter)
	if kind == "eagle":
		choices.append_array(ecology.fish)
		choices.append_array(game.foraging.fish)
		for colony in living.values():
			choices.append_array(colony.fish)
	return choices

func capture(animal: Node3D) -> bool:
	if not is_instance_valid(animal) or not animal.is_visible_in_tree() or animal.is_queued_for_deletion():
		return false
	if Diet.kind(animal) == "fish":
		ecology.catch_fish(animal, game.elapsed)
		return true
	if animal in huntable_birds or animal in ecology.flock:
		return catch_prey(animal)
	if animal == passing_predator:
		if passing_hunt.player:
			start_search(passing_hunt)
		passing_clock = Habitats.next_visit(passing_age, 7.0)
		passing_predator = null
		game.family.craft.raid_warning = false
		animal.queue_free()
	elif wanderer != null and animal == wanderer.predator:
		if wanderer.hunt.player:
			start_search(wanderer.hunt)
		ground_delay = Habitats.next_visit(wander_age, 5.0)
		wanderer.root.queue_free()
		wanderer = null
	else:
		for colony in living.values():
			if colony.predator == animal:
				if colony.hunt.player:
					start_search(colony.hunt)
				colony.hunter_return = hour + 54.0
				colony.hunt = Hunt.new()
				animal.hide()
				visible_hunters.erase(animal)
				return true
		return false
	visible_hunters.erase(animal)
	animal.hide()
	return true

func catch_prey(bird: Node3D) -> bool:
	if not is_instance_valid(bird) or not bird.is_visible_in_tree() or bird.is_queued_for_deletion():
		return false
	var colony: Territory = resident_birds.get(bird)
	if colony != null:
		colony.adult.hide()
		colony.bundle.hide()
		colony.fled_today = randf_range(32.0, 53.0)
		colony.flee_time = 0.0
		colony.flee_goal = Vector3.INF
		rest(colony, 2.0)
	elif ground_prey.has(bird):
		var territory := ground_prey[bird]
		territory.hare.hide()
		territory.hare_return = hour + randf_range(34.0, 60.0)
	elif travelers.has(bird):
		travelers.erase(bird)
		bird.queue_free()
	elif is_instance_valid(game) and (ecology.prospects.has(bird) or ecology.flock.has(bird)):
		game.lose_bird(bird)
	else:
		return false
	huntable_birds.erase(bird)
	return true

func take_quarry(predator: Node3D, kind: String, hunt: Hunt) -> void:
	var hit_player := hunt.player
	if hit_player:
		attacker = predator
		attacker_kind = kind
	else:
		if catch_prey(hunt.quarry):
			award_kill(predator)
	start_search(hunt)
	hunt.mode = HuntMode.RECOVER
	hunt.timer = randf_range(12.0, 19.0) if hit_player else randf_range(14.0, 21.0)
	hunt.hunger = 0.30 if hit_player else 0.0
	if hit_player:
		pressure_break(randf_range(16.0, 23.0))

func move_ground_hunter(predator: Node3D, target: Vector3, speed: float, delta: float) -> void:
	var at := predator.position
	if world.water_at(at):
		at = world.bank_point(at, 0.8)
	var direction := Vector3(target.x - at.x, 0, target.z - at.z)
	var stride := minf(direction.length(), speed * delta)
	var forward := direction.normalized()
	for angle in [0.0, -0.55, 0.55, -1.15, 1.15, -1.6, 1.6]:
		var heading := forward.rotated(Vector3.UP, angle)
		var next := at + heading * stride
		if world.water_at(next) or world.water_at(at.lerp(next, 0.5)):
			continue
		at = next
		if stride > 0.001:
			predator.rotation.y = lerp_angle(predator.rotation.y, atan2(-heading.x, -heading.z), minf(1.0, delta * 8.0))
		break
	var kind: String = predator.get_meta("kind", "hare")
	var gait := hour * speed * 1.5
	at.y = world.ground_at(at) + 0.51 + absf(sin(gait)) * 0.07
	if kind == "viper":
		at.y = world.ground_at(at) - 0.21
		for i in range(10):
			predator.get_child(i).position.x = sin(hour * 7.0 - i * 0.74) * 0.19
	elif kind in ["marten", "fox"]:
		for i in [4, 5, 7, 8]:
			predator.get_child(i).rotation.x = sin(gait + (PI if i in [4, 8] else 0.0)) * 0.59
	predator.position = at

func beneath_cover(at: Vector3) -> bool:
	for trunk: Vector3 in world.trunks_near(at):
		if at.y < trunk.y + 1.3 and Vector2(at.x - trunk.x, at.z - trunk.z).length_squared() < 6.25:
			return true
	return false

func nearest_hunter(at: Vector3, radius: float) -> Node3D:
	var nearest: Node3D
	for hunter in visible_hunters:
		if not is_instance_valid(hunter) or hunter.is_queued_for_deletion() or hunter.get_meta("roosting", false):
			continue
		var distance := hunter.position.distance_to(at)
		var ground: bool = hunter.get_meta("kind", "") in LAND_HUNTERS
		if distance < radius and (not ground or at.y - world.ground_at(at) < 2.1):
			radius = distance
			nearest = hunter
	return nearest

func escape_goal(at: Vector3, hunter: Node3D) -> Vector3:
	var offset := at - hunter.position
	var away := Vector3(offset.x, 0, offset.z).normalized()
	if away.is_zero_approx():
		away = Vector3.RIGHT
	var ground: bool = hunter.get_meta("kind", "") in LAND_HUNTERS
	var goal := at + away * (7.5 if ground else 14.0)
	goal.y = maxf(at.y + 4.5, world.ground_at(goal) + 3.5) if ground else world.ground_at(goal) + 2.2
	if ground:
		return goal
	var best := 22.0
	for trunk: Vector3 in world.trunks_near(at):
		if absf(trunk.x - at.x) > 30.0 or absf(trunk.z - at.z) > 30.0:
			continue
		var refuge := trunk + away * 1.65
		refuge.y = clampf(at.y - 1.0, world.ground_at(refuge) + 1.5, maxf(world.ground_at(refuge) + 1.5, trunk.y - 0.5))
		var cost := at.distance_to(refuge) - maxf(0.0, (refuge - at).dot(away)) * 0.38
		if cost < best and refuge.distance_to(hunter.position) > 5.5:
			best = cost
			goal = refuge
	return goal

func evade(colony: Territory, delta: float) -> bool:
	colony.flee_time = maxf(0.0, colony.flee_time - delta)
	colony.prey_scan -= delta
	if colony.prey_scan <= 0:
		colony.prey_scan = 0.18
		var bird := colony.adult
		var hunter := nearest_hunter(bird.position, 12.0)
		if is_instance_valid(hunter):
			colony.flee_time = 2.1
			if not colony.flee_goal.is_finite() or (bird.position.distance_to(colony.flee_goal) < 0.6 and (not beneath_cover(bird.position) or bird.position.distance_to(hunter.position) < 5.0)):
				colony.flee_goal = escape_goal(bird.position, hunter)
	if colony.flee_time > 0.0:
		move_resident(colony, colony.flee_goal, 13.6, delta, 0.42)
		return true
	if colony.flee_goal.is_finite():
		if colony.phase == Phase.REST and not move_resident(colony, colony.nest_at + Vector3.UP * 0.23, 8.0, delta):
			return true
		colony.flee_goal = Vector3.INF
	return false

func update_passing_predator(observer: Vector3, targetable: bool, delta: float) -> void:
	if not is_instance_valid(passing_predator):
		if not targetable:
			return
		passing_clock -= delta
		if passing_clock > 0.0:
			return
		passing_age = 0.0
		passing_lifetime = randf_range(14.0, 19.0)
		passing_hunt = Hunt.new()
		var heading := Vector3(observer_velocity.x, 0.0, observer_velocity.z)
		if heading.length_squared() < 1.0:
			heading = game.facing if is_instance_valid(game) else Vector3.FORWARD
		var direction := heading.normalized().rotated(Vector3.UP, randf_range(-0.88, 0.88))
		var start := observer + direction * randf_range(37.0, 50.0)
		passing_destination = observer - direction * 75.0 + direction.cross(Vector3.UP) * randf_range(-13.0, 13.0)
		start.y = maxf(world.ground_at(start) + 10.0, observer.y + randf_range(3.0, 10.0))
		passing_destination.y = maxf(world.ground_at(passing_destination) + 8.0, observer.y)
		# Visitors keep species absent from this session's smaller flock discoverable.
		var visitor: String = "owl" if world.night else PASSING_RAPTORS[region_index].pick_random()
		passing_predator = new_bird(self, visitor, start, 1.55)
		passing_predator.set_meta("kind", "goshawk" if visitor == "hawk" else visitor)
		passing_predator.rotation.y = atan2(direction.x, direction.z)
		return
	var predator := passing_predator
	passing_age += delta
	passing_lifetime -= delta
	if passing_lifetime <= 0.0 or predator.position.distance_to(observer) > 150.0 or predator.position.distance_to(passing_destination) < 1.0:
		if passing_hunt.player:
			start_search(passing_hunt)
		passing_clock = Habitats.next_visit(passing_age, randf_range(4.5, 9.0))
		game.family.craft.raid_warning = false
		predator.queue_free()
		passing_predator = null
		return
	var kind: String = predator.get_meta("kind", "goshawk")
	if float(predator.get_meta("retreat_until", 0.0)) <= hour and raid(predator, delta):
		return
	hunt_step(predator, kind, passing_hunt, passing_destination, passing_lifetime > 2.0, observer, targetable, delta)
	if passing_hunt.mode == HuntMode.RECOVER and passing_hunt.timer > 6.0:
		passing_lifetime = minf(passing_lifetime, 6.0)

func update_travelers(observer: Vector3, active: bool, delta: float) -> void:
	for i in range(travelers.size() - 1, -1, -1):
		var bird := travelers[i]
		if is_mobbing(bird):
			continue
		var to: Vector3 = bird.get_meta("destination")
		if bird.position.distance_to(observer) > 147.0 or bird.position.distance_to(to) < 0.30:
			travelers.remove_at(i)
			bird.queue_free()
		else:
			var before := bird.position
			if hour >= float(bird.get_meta("next_scan", 0.0)):
				bird.set_meta("next_scan", hour + 0.18)
				var hunter := nearest_hunter(before, 14.0)
				if is_instance_valid(hunter):
					var refuge: Vector3 = bird.get_meta("refuge", Vector3.INF)
					if hour >= float(bird.get_meta("safe_until", 0.0)) or (before.distance_to(refuge) < 0.6 and not beneath_cover(before)):
						bird.set_meta("refuge", escape_goal(before, hunter))
					bird.set_meta("safe_until", hour + 1.8)
			var escaping := hour < float(bird.get_meta("safe_until", 0.0))
			var goal: Vector3 = bird.get_meta("refuge") if escaping else to
			if escaping and before.distance_to(goal) < 0.5:
				bird.rotation.y += sin(hour * 6.1) * delta * 2.1
				bird.pose(delta, false, 0.0)
				continue
			if not escaping and bird.has_meta("bend"):
				var wave := hour * 1.7 + float(bird.get_meta("speed"))
				var bend: Vector3 = bird.get_meta("bend")
				var species: String = bird.get_meta("species")
				var bob := sin(wave) * 1.5
				match species:
					"woodpecker":
						bob = absf(sin(wave * 1.5)) * 4.0
					"swift", "swallow":
						bob = 2.3 * sin(wave * 1.7)
						goal += bend * sin(wave * 1.3) * 1.6
					"raven", "magpie":
						bob = 3.5 * sin(wave * 0.4) + 3.5
				if species == "kingfisher" and world.water_at(before):
					bob = 0.8 - goal.y
				goal += (bend * sin(wave * 0.5) + Vector3.UP * bob) * smoothstep(2.0, 17.0, before.distance_to(to))
				goal.y = maxf(goal.y, world.ground_at(before) + 0.65)
			ecology.move_bird(bird, goal, 15.2 if escaping else float(bird.get_meta("speed")), delta)
			bird.set_meta("velocity", (bird.position - before) / delta)
	if not active or world.night:
		return
	traveler_clock -= delta
	if traveler_clock > 0.0 or travelers.size() >= TRAVELER_LIMIT:
		return
	traveler_clock = randf_range(3.0, 7.5) / DENSITY
	var direction := Vector3.FORWARD.rotated(Vector3.UP, randf_range(0.0, TAU))
	var start := observer + direction * randf_range(33.0, 58.0)
	var finish := observer - direction * 61.0 + direction.cross(Vector3.UP) * 12.0
	start.y = maxf(world.ground_at(start) + 5.0, observer.y + randf_range(-3.0, 9.0))
	finish.y = world.ground_at(finish) + 8.9
	var region: Habitats.Kind = world.terrain.habitat_at(observer)
	var kind := Habitats.species_for(region, region == Habitats.Kind.WILLOW)
	if randf() < 0.43:
		kind = ["sparrow", "kingfisher", "thrush", "woodpecker", "jay", "finch", "swallow", "swift", "dove", "magpie", "oriole", "raven"].pick_random()
	var count := mini(TRAVELER_LIMIT - travelers.size(), randi_range(1, 3) if kind in ["sparrow", "thrush"] else 1)
	for i in range(count):
		var spacing := direction.cross(Vector3.UP) * (i * 1.35) + direction * absf(i * 1.7)
		var bird := new_bird(self, kind, start + spacing, randf_range(0.73, 0.93))
		bird.set_meta("destination", finish + spacing)
		bird.set_meta("speed", randf_range(14.0, 18.0) if kind in ["swift","swallow"] else randf_range(8.4, 12.0))
		bird.set_meta("bend", direction.cross(Vector3.UP) * randf_range(-7.0, 7.0))
		travelers.append(bird)

func forage_at(at: Vector3) -> String:
	for colony in living.values():
		if is_instance_valid(colony.food) and colony.food.visible and colony.food.position.distance_to(at) < 1.05:
			colony.food.hide()
			colony.food_clock = 23.0
			return colony.food.get_meta("kind")
	return ""

func find_fish(at: Vector3, facing: Vector3, reach: float) -> Node3D:
	var nearest: Node3D
	var distance := reach
	for colony in living.values():
		for swimmer in colony.fish:
			if not swimmer.visible:
				continue
			var offset: Vector3 = swimmer.position - at
			var horizontal := Vector3(offset.x, 0, offset.z)
			if offset.length() < distance and (horizontal.length() < 0.65 or horizontal.normalized().dot(facing) > 0.27):
				nearest = swimmer
				distance = offset.length()
	return nearest

func answer_call(at: Vector3) -> String:
	for colony in living.values():
		if is_instance_valid(colony.adult) and colony.adult.is_visible_in_tree() and colony.flee_time <= 0.0 and not world.night and colony.adult.position.distance_to(at) <= 21.0:
			colony.song.play()
			colony.next_song = hour + 7.0
			return colony.species
	return ""

func closest_fish(at: Vector3, reach: float) -> Node3D:
	var closest: Node3D
	for colony in living.values():
		for swimmer: Node3D in colony.fish:
			var distance := swimmer.position.distance_to(at)
			if swimmer.visible and distance < reach:
				closest = swimmer
				reach = distance
	return closest

func warning_near(at: Vector3) -> String:
	var kind := ""
	var closest := INF
	if is_instance_valid(passing_predator):
		var gap := passing_predator.position.distance_to(at)
		if gap < 38.0:
			kind = passing_predator.get_meta("kind", "goshawk")
			closest = gap
	if wanderer != null:
		var gap := wanderer.predator.position.distance_to(at)
		if gap < minf(closest, 17.0):
			closest = gap
			kind = wanderer.predator_kind
	for colony in living.values():
		if not is_instance_valid(colony.predator) or not colony.root.visible or colony.predator.get_meta("roosting", false):
			continue
		var ground: bool = colony.predator_kind in LAND_HUNTERS
		var gap: float = colony.predator.position.distance_to(at)
		if gap < minf(closest, 17.0 if ground else 34.0):
			kind = colony.predator_kind
			closest = gap
	return kind

func adopt_fledgling(chick: Node3D, origin: Vector3) -> void:
	chick.reparent(self, true)
	var heading := Vector3.FORWARD.rotated(Vector3.UP, fposmod(hour + origin.x * 0.3 + origin.z * 0.7, TAU))
	var destination := origin + heading * 39.0 + Vector3.UP * 9.0
	destination.y = maxf(destination.y, world.ground_at(destination) + 6.5)
	chick.set_meta("destination", destination)
	chick.set_meta("speed", 8.3)
	travelers.append(chick)

# Only existing visitors can raid. A warning gives either parent time to respond.
var raid_after := 0.0
var raid_time := 0.0
var mob_after := 0.0
var next_mob_scan := 0.0
var mobbers: Array[Node3D] = []
var mob_target: Node3D
var mob_time := 0.0
var next_contest := 0.0

func defend_nest() -> void:
	var home: Vector3 = game.family.home
	if game.player.position.distance_to(home) > 10.0:
		game.show_message("Fly within 10 m of the nest and call to repel the raider.")
		return
	game.chirp(1460.0, 0.26)
	repel_raid("Your alarm call drove the raider away.")

func repel_raid(message: String) -> void:
	game.family.craft.raid_warning = false
	raid_after = maxf(raid_after, hour + 40.0)
	if is_instance_valid(passing_predator):
		drive_off(passing_predator, game.family.home)
	game.show_message(message)

func drive_off(predator: Node3D, origin: Vector3) -> void:
	var away := (predator.position - origin).normalized()
	if away.length_squared() < 0.1:
		away = Vector3.RIGHT
	predator.set_meta("retreat", predator.position + away * 32.0 + Vector3.UP * 8.0)
	predator.set_meta("retreat_until", hour + 3.2)

func raid(predator: Node3D, delta: float) -> bool:
	var f = game.family
	var craft = f.craft
	if not f.home.is_finite() or (game.clutch.is_empty() and game.chicks.is_empty()) or f.chicks_ready:
		craft.raid_warning = false
		return false
	if not craft.raid_warning:
		if hour < raid_after or game.player.position.distance_to(f.home) > 58.0 or predator.position.distance_to(f.home) > 51.0 or passing_hunt.mode != HuntMode.PATROL:
			return false
		raid_after = hour + (95.0 if craft.lining.has("leaf") else 48.0)
		craft.raid_warning = true
		raid_time = 0.0
		game.show_message("Nest raid! Get within 10 m and call or tap Guard.")
	raid_time += delta
	ecology.move_bird(predator, f.home + Vector3.UP * 0.55, 9.0, delta)
	if predator.position.distance_to(f.home) > 1.6:
		return true
	if is_instance_valid(game.mate) and game.mate.position.distance_to(f.home) < 2.4 and craft.damage == 0:
		repel_raid("Your mate defended the nest.")
		return true
	if raid_time < (8.0 if craft.lining.has("stick") else 5.0):
		return true
	if not game.clutch.is_empty():
		game.clutch.pop_back().queue_free()
	else:
		var chick: Node3D = game.chicks.back()
		if chick.position.distance_to(f.home) > 2.0:
			repel_raid("The chick flew clear.")
			return true
		game.chicks.pop_back().queue_free()
	if game.clutch.is_empty() and game.chicks.is_empty():
		game.eggs_laid = false
		f.gathered = 2
		f.incubation = 0.0
	repel_raid("The raider took one of your brood. Reinforce the nest with sticks.")
	award_kill(predator)
	return true

func award_kill(predator: Node3D) -> void:
	if predator.has_node("Catch") or predator == game.player:
		return
	var meal: Node3D = game.draw_food(predator, Vector3(0,0.09,-0.96), "meat")
	meal.name = "Catch"
	predator.set_meta("meal_until", hour + 7.0)

func drop_catch(owner: Node3D) -> void:
	var meal := owner.get_node_or_null("Catch")
	if is_instance_valid(meal):
		owner.remove_child(meal)
		meal.queue_free()

func raid_or_steal() -> bool:
	if not game.carried_food.is_empty() or not (game.is_raptor() or game.species in ["jay","magpie","raven"]):
		return false
	for hunter in visible_hunters:
		if is_instance_valid(hunter) and hunter.visible and hunter.has_node("Catch") and hour < float(hunter.get_meta("meal_until",0.0)) and hunter.position.distance_to(game.player.position) < 2.7:
			drop_catch(hunter)
			game.carry_food("meat")
			game.show_message("Snatched the catch! Fly clear.")
			return true
	for colony in living.values():
		if not is_instance_valid(colony.brood) or not colony.brood.is_visible_in_tree() or colony.brood.position.distance_to(game.player.position) > 1.8:
			continue
		if colony.adult.visible and colony.adult.position.distance_to(colony.nest_at) < 4.0:
			game.take_predator_hit(12.0, colony.species)
			game.motion = Vector3.UP * 4.0
			game.show_message("The parent drove you off the nest.")
			return true
		colony.brood.queue_free()
		colony.brood = null
		colony.brood_departed = true
		game.carry_food("meat")
		game.show_message("Raided an unguarded nest.")
		return true
	return false

func is_mobbing(bird: Node3D) -> bool:
	return is_instance_valid(mob_target) and bird in mobbers

func encounters(delta: float) -> void:
	if hour >= next_contest:
		next_contest = hour + 0.32
		for holder in visible_hunters:
			if not is_instance_valid(holder) or not holder.has_node("Catch"):
				continue
			if hour >= float(holder.get_meta("meal_until", 0.0)):
				drop_catch(holder)
				continue
			for rival in visible_hunters:
				if rival == holder or not is_instance_valid(rival) or rival == game.player or rival.has_node("Catch") or rival.get_meta("roosting",false) or Diet.kind(rival) in LAND_HUNTERS:
					continue
				if float(rival.get_meta("retreat_until",0.0)) > hour:
					continue
				var gap := rival.position.distance_to(holder.position)
				if gap < 2.2:
					drop_catch(holder)
					award_kill(rival)
					drive_off(holder, rival.position)
					if game.player.position.distance_to(holder.position) < 25:
						game.show_message("A rival stole the catch!")
					break
				if gap < 17.0:
					rival.set_meta("contest", holder.position)
					rival.set_meta("contest_until", hour + 0.4)
					break
	if not is_instance_valid(mob_target) or not mob_target.is_visible_in_tree():
		mobbers.clear()
		mob_target = null
	if mob_target == null and hour >= mob_after and hour >= next_mob_scan and not world.night:
		next_mob_scan = hour + 0.45
		for hunter in visible_hunters:
			if not is_instance_valid(hunter) or hunter == game.player or not hunter.visible or hunter.get_meta("roosting",false) or float(hunter.get_meta("retreat_until",0.0)) > hour:
				continue
			mobbers.clear()
			for bird in huntable_birds:
				if not is_instance_valid(bird) or not bird.visible or bird == game.mate or bird == game.courtship or not bird.has_method("pose"):
					continue
				if bird.position.distance_to(hunter.position) < 15.0:
					mobbers.append(bird)
					if mobbers.size() >= 3:
						break
			if mobbers.size() >= 2:
				mob_target = hunter
				mob_time = 0.0
				break
	if not is_instance_valid(mob_target):
		return
	mob_time += delta
	var close := 0
	for i in range(mobbers.size()):
		var bird := mobbers[i]
		if not is_instance_valid(bird) or not bird.is_visible_in_tree() or bird.is_queued_for_deletion():
			continue
		var angle := hour * 4.1 + i * TAU / mobbers.size()
		var goal := mob_target.position + Vector3(cos(angle)*1.8, 1.4 + sin(angle)*0.7, sin(angle)*1.8)
		ecology.move_bird(bird, goal, 18.0, delta)
		if bird.position.distance_to(mob_target.position) < 4.0:
			close += 1
	if close >= 2 and mob_time > 1.1:
		drive_off(mob_target, mobbers_origin())
		if mob_target == passing_predator:
			game.family.craft.raid_warning = false
		if game.player.position.distance_to(mob_target.position) < 36:
			game.show_message("A flock drove the hunter away!")
	elif mob_time < 3.2:
		return
	mob_target = null
	mobbers.clear()
	mob_after = hour + 20.0

func mobbers_origin() -> Vector3:
	for bird in mobbers:
		if is_instance_valid(bird):
			return bird.position
	return game.player.position

func diverted(predator: Node3D, delta: float) -> bool:
	var fleeing := hour < float(predator.get_meta("retreat_until", 0.0))
	if not fleeing and hour >= float(predator.get_meta("contest_until", 0.0)):
		return false
	var goal: Vector3 = predator.get_meta("retreat" if fleeing else "contest")
	if Diet.kind(predator) in LAND_HUNTERS:
		move_ground_hunter(predator, goal, 8.0, delta)
	else:
		goal.y = maxf(goal.y, world.ground_at(goal) + 0.55)
		ecology.move_bird(predator, goal, 16.0, delta)
	return true

func song_wave(pitch: float, length: float) -> AudioStreamWAV:
	const RATE := 22050
	var samples := PackedByteArray()
	var count := roundi(RATE * length)
	samples.resize(count * 2)
	for i in range(count):
		var t := float(i) / RATE
		var progress := t / length
		var trill := pow(absf(sin(progress * TAU * 2.3)), 1.8)
		var signal_strength := sin(TAU * (pitch * t + 280.0 * sin(t * 3.0) * t)) * sin(progress * PI) * trill
		samples.encode_s16(i * 2, roundi(signal_strength * 5800.0))
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = RATE
	audio.data = samples
	return audio
