extends Node3D

const Foraging = preload("res://foraging.gd")
const Raptor = preload("res://raptor.gd")
const Bird = preload("res://bird.gd")
const Woodland = preload("res://woodland.gd")
const Ecosystem = preload("res://ecology.gd")
const Wildlife = preload("res://woodland_wildlife.gd")
const Habitats = preload("res://habitats.gd")
const Terrain = preload("res://terrain_stream.gd")
const FlightShader = preload("res://flight_fx.gdshader")
const FlightHud = preload("res://flight_hud.gd")
const Family = preload("res://family.gd")
const CREAM := Color("f6ecd1")
const GOLD := Color("f5cf85")
const MINT := Color("a6dabe")
const INK := Color("172c2a")
const SPARROW := {
	"speed": 16.0, "thrust": 2.5, "lift": 3.3, "beat_delay": 0.21,
	"beat_cost": 0.025, "turn": 2.5, "glide_height": 3.8,
	"glide_speed": 3.0, "glide_sink": 1.24, "ceiling": 33.0,
}
const KINGFISHER := {
	"speed": 21.0, "thrust": 4.3, "lift": 5.2, "beat_delay": 0.32,
	"beat_cost": 0.045, "turn": 2.15, "glide_height": 5.7,
	"glide_speed": 4.65, "glide_sink": 0.95, "ceiling": 28.0,
}
const THRUSH := {"speed": 14.2, "thrust": 2.25, "lift": 3.45, "beat_delay": 0.25, "beat_cost": 0.021, "turn": 2.65, "glide_height": 3.2, "glide_speed": 2.8, "glide_sink": 1.02, "ceiling": 30.0}
const WOODPECKER := {"speed": 17.0, "thrust": 3.6, "lift": 4.6, "beat_delay": 0.31, "beat_cost": 0.034, "turn": 2.38, "glide_height": 5.1, "glide_speed": 3.8, "glide_sink": 1.43, "ceiling": 35.0}

enum Life { NESTLING, FLEDGLING, HAWK, FLOWER, EGG, KINGFISHER, GENERATION }
enum Forage { REST, CRUISE, LAND, PECK, TAKEOFF, HOME, LOST }

var life: Life = Life.NESTLING
var world: Node3D
var travel := preload("res://migration.gd").new()
var ecology: Node3D
var wildlife: Node3D
var family := Family.new()
var player: Node3D
var mother: Node3D
var hawk: Node3D
var camera: Camera3D
var motion := Vector3.ZERO
var facing := Vector3.FORWARD
var elapsed := 0.0
var started := false
var feed_count := 0
var feed_timer := 1.75
var forage_phase: Forage = Forage.REST
var forage_patch := 0
var forage_started := false
var worm_in_beak: Node3D
var nest_predator: Node3D
var watch_mother := false
var ring_index := 0
var danger := 0.0
var hawk_aim := Vector3.INF
var hawk_windup := 0.0
var stamina := 1.0
var hunger := 1.0
var hydration := 1.0
var wetness := 0.0
var drink_cooldown := 0.0
var water_notice := false
var paddle_notice := false
var carried_food := ""
var food_visual: Node3D
var food_drops: Array[Node3D] = []
var clutch: Array[Node3D] = []
var chicks: Array[Node3D] = []
var unlocked_species: Array[String] = ["sparrow"]
var generation := 1
var lineage_nest := Vector3.INF
var generation_meals := 0
var bloom_track := ""
var droppings: Array[Node3D] = []
var digest_clock := 0.0
var alert_clock := 0.0
var predator_near := ""
const STARVATION_WARNING := 8.0
const STARVATION_DAMAGE := 6.0
var hunger_notice := false
var empty_food_time := 0.0
var flight_specs: Dictionary = SPARROW
var beat_timer := 0.0
var beat_pose := 0.0
var gliding := false
var roosting := false
var grace := 0.0
var noticed := false
var has_fish := false
var fish_count := 0
var fish_target: Node3D
var diving_underwater := false
var attack_cooldown := 0.0
var strike_target: Node3D
var strike_time := 0.0
var boost_active := false
var water_danger := 0.0
var regional_danger := 0.0
var regional_predator := ""
var health := 100.0
var hit_grace := 0.0
var recovery_delay := 0.0
var respawn_timer := 0.0
var last_threat := ""
var skill_timer := 0.0
var skill_cooldown := 0.0
var call_cooldown := 0.0
var player_sex := "Female"
var species := "sparrow"
var pinned_bloom := ""
var hunt_target: Node3D
var activities := preload("res://activities.gd").new()
var weather := preload("res://weather.gd").new()
var hunting := Raptor.new()
var foraging := Foraging.new()

# Speed, lift, turning rate, wingbeat interval, glide sink and flight ceiling.
const TRAITS := {
	"finch": [15.0, 3.2, 3.4, 0.19, 1.32, 26.0],
	"jay": [18.5, 4.0, 2.8, 0.26, 1.1, 33.0],
	"swallow": [23.0, 3.1, 3.3, 0.21, 0.82, 35.0],
	"raven": [20.0, 4.7, 2.3, 0.32, 0.74, 44.0],
	"swift": [26.0, 3.7, 2.9, 0.23, 0.62, 48.0],
	"dove": [17.5, 4.1, 2.7, 0.24, 1.16, 31.0],
	"magpie": [18.0, 4.0, 3.0, 0.25, 1.05, 36.0],
	"oriole": [19.0, 3.6, 2.95, 0.22, 0.92, 32.0],
	"goshawk": [25.0, 4.6, 2.75, 0.31, 0.87, 45.0],
	"owl": [19.0, 4.5, 2.85, 0.30, 0.72, 38.0],
	"falcon": [31.0, 4.6, 2.05, 0.29, 0.87, 51.0],
	"eagle": [24.0, 5.7, 1.85, 0.38, 0.52, 57.0],
	"kestrel": [21.5, 3.9, 3.1, 0.24, 0.80, 39.0],
	"harrier": [23.5, 4.2, 2.65, 0.28, 0.68, 41.0],
}

func specs_for(kind: String) -> Dictionary:
	if not TRAITS.has(kind):
		return {"sparrow": SPARROW, "kingfisher": KINGFISHER, "thrush": THRUSH, "woodpecker": WOODPECKER}[kind]
	var traits: Array = TRAITS[kind]
	return {
		"speed": traits[0], "lift": traits[1], "turn": traits[2], "beat_delay": traits[3],
		"glide_sink": traits[4], "ceiling": traits[5], "thrust": traits[0] * traits[3] * 0.67,
		"glide_height": 2.6, "glide_speed": 3.4, "beat_cost": traits[3] * 0.12,
	}
var courtship: Node3D
var mate: Node3D
var mate_bond := 0
var eggs_laid := false
var sex_picker: OptionButton
var sound: AudioStreamPlayer
var mission: Label
var detail: Label
var badge: Label
var hint: Label
var feedback: Label
var marker: Label
var stamina_bar: ProgressBar
var flight_readout: Label
var screen_fx: ShaderMaterial
var hud: Control
var intro: Control
var message_timer := 0.0
var call_held := false
var camera_heading := Vector3.FORWARD
var orbit_yaw := 0.0
var orbit_height := 2.9
var manual_camera := false
var first_person := false
var reticle: Label
var game_hud: Control
var touch_interact := false

func _ready() -> void:
	travel.game = self
	RenderingServer.set_default_clear_color(Color("8fbca8"))
	world = Woodland.new()
	add_child(world)
	world.build()
	ecology = Ecosystem.new()
	add_child(ecology)
	ecology.game = self
	ecology.populate(world)
	wildlife = Wildlife.new()
	add_child(wildlife)
	wildlife.game = self
	wildlife.setup(world, ecology)
	hunting.game = self
	foraging.game = self
	family.setup(self)
	add_child(activities)
	activities.game = self
	add_child(weather)
	weather.setup(self)
	player = make_bird("sparrow", Woodland.HOME + Vector3.UP * 0.42, 0.51)
	mother = make_bird("sparrow", Woodland.HOME + Vector3(-5, 2, -4), 0.92)
	worm_in_beak = Node3D.new()
	mother.add_child(worm_in_beak)
	worm_in_beak.position = Vector3(0, 0.10, -0.89)
	Bird.ellipsoid(worm_in_beak, Vector3.ZERO, Vector3(0.39, 0.12, 0.12), Color("f0a199"))
	worm_in_beak.hide()
	nest_predator = make_bird("hawk", Vector3(-16, 13, -26), 0.92)
	hawk = make_bird("hawk", Vector3(-25, 20, -66), 1.65)
	camera = Camera3D.new()
	camera.fov = 67
	camera.far = 265
	add_child(camera)
	camera.current = true
	sound = AudioStreamPlayer.new()
	add_child(sound)
	build_hud()
	start_camera()
	update_mission()
	for ring in world.waymarks:
		ring.hide()

func make_bird(species: String, at: Vector3, size: float) -> Node3D:
	var bird := Bird.new()
	add_child(bird)
	bird.position = at
	bird.scale = Vector3.ONE * size
	bird.build(species)
	return bird

func _physics_process(delta: float) -> void:
	if travel.busy:
		return
	elapsed += delta
	world.update_daylight(elapsed, delta, camera.position)
	weather.step(delta)
	world.update_water(weather.rain, weather.wind)
	ecology.simulate(delta, elapsed, player if species == "kingfisher" else null)
	world.terrain.update(player.position)
	if not started:
		camera.position = Vector3(4 + sin(elapsed * 0.45) * 1.4, 5.3, 18)
		camera.look_at(Woodland.HOME + Vector3.UP * 0.6)
		mother.position = Woodland.HOME + Vector3(sin(elapsed) * 3, 2.5, cos(elapsed) * 3)
		mother.pose(delta, true, 0.35)
		return
	if respawn_timer > 0.0:
		respawn_timer = maxf(0.0, respawn_timer - delta)
		if respawn_timer <= 0.0:
			return_to_nest()
		update_hud(delta)
		return
	hit_grace = maxf(0.0, hit_grace - delta)
	recovery_delay = maxf(0.0, recovery_delay - delta)
	if recovery_delay <= 0 and motion.length() < 2.0 and hunger > 0.40 and hydration > 0.40 and absf(player.position.y - perch_height()) < 0.18:
		health = minf(100.0, health + delta * 3.2)
	foraging.update(player.position, elapsed, delta)
	wildlife.step(delta, elapsed, player.position, life not in [Life.NESTLING, Life.HAWK] and hit_grace <= 0.0, motion)
	regional_danger = wildlife.threat
	regional_predator = wildlife.threat_name
	if is_instance_valid(wildlife.attacker):
		var hit_from: Vector3 = wildlife.attacker.position
		var escape: Vector3 = player.position - hit_from
		var kind: String = wildlife.attacker_kind
		var damage := 72.0 if kind in ["fox", "goshawk", "eagle", "viper"] else 55.0
		if take_predator_hit(damage, kind):
			motion += Vector3(escape.x, 0, escape.z).normalized() * 8.1 + Vector3.UP * 2.3
			if respawn_timer > 0.0:
				update_hud(delta)
				return
	grace = maxf(0.0, grace - delta)
	drink_cooldown = maxf(drink_cooldown - delta, 0.0)
	alert_clock = maxf(0.0, alert_clock - delta)
	attack_cooldown = maxf(attack_cooldown - delta, 0.0)
	skill_timer = maxf(skill_timer - delta, 0.0)
	skill_cooldown = maxf(skill_cooldown - delta, 0.0)
	call_cooldown = maxf(call_cooldown - delta, 0.0)
	var use := Input.is_physical_key_pressed(KEY_E)
	var pressed := (use and not call_held) or touch_interact
	touch_interact = false
	call_held = use
	if life == Life.NESTLING:
		feed(delta, pressed)
	else:
		fly(delta)
		var before := life
		advance_mission(delta, pressed)
		if is_raptor():
			hunting.track(delta)
		if pressed and life == before and game_hud.dialog.is_empty():
			ground_interact()
		update_hunger(delta)
		if respawn_timer > 0.0:
			update_hud(delta)
			return
		update_water_needs(delta)
		family.step(delta)
		update_blooms()
		update_digestion(delta)
		update_water_danger(delta)
	update_hawk(delta)
	update_predator_alert()
	update_camera(delta)
	if life != Life.NESTLING and respawn_timer <= 0:
		activities.step(delta)
		travel.step()
	update_hud(delta)

func begin() -> void:
	if started:
		return
	started = true
	player_sex = sex_picker.get_item_text(sex_picker.selected)
	intro.hide()
	hud.show()
	start_camera()
	show_message("Your mother is nearby. Call to her.")

func _unhandled_key_input(event: InputEvent) -> void:
	if respawn_timer > 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ENTER and not started:
			begin()
		elif event.physical_keycode == KEY_R and started:
			get_tree().reload_current_scene()
		elif event.physical_keycode == KEY_TAB and started and life == Life.NESTLING and forage_phase != Forage.LOST:
			watch_mother = not watch_mother
		elif event.physical_keycode == KEY_C:
			manual_camera = false
			orbit_height = 2.9
		elif event.physical_keycode == KEY_F and started:
			bird_call()
		elif event.physical_keycode == KEY_N and started and life != Life.NESTLING and not get_tree().paused:
			family.craft.act()
		elif event.physical_keycode == KEY_Q and started:
			use_species_skill()
		elif event.physical_keycode == KEY_V and started:
			toggle_view()
		elif event.physical_keycode == KEY_G and started:
			choose_food_action(0)
		elif event.physical_keycode == KEY_B and started:
			choose_food_action(1)
		elif event.physical_keycode == KEY_J and started:
			choose_food_action(2)
		elif event.physical_keycode == KEY_P and started and digest_clock > 0.0:
			digest_clock = 0.0
			leave_dropping(player.position)

func toggle_view() -> void:
	if respawn_timer > 0.0:
		return
	first_person = not first_person
	if first_person:
		watch_mother = false
	player.visible = not first_person
	reticle.visible = first_person
	if not first_person:
		start_camera()

func interact_from_hud() -> void:
	touch_interact = true

func habitat_name() -> String:
	var kind: Habitats.Kind = world.terrain.habitat_at(player.position)
	var region: String = travel.NAMES[travel.index]
	return region if kind == Habitats.Kind.STARTER else region + " · " + Habitats.name_for(kind)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and started and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		pan_camera(event.relative)

func pan_camera(relative: Vector2) -> void:
	if not manual_camera:
		orbit_yaw = atan2(-camera_heading.x, -camera_heading.z)
	manual_camera = true
	orbit_yaw -= relative.x * 0.007
	orbit_height = clampf(orbit_height + relative.y * 0.026, -0.7, 8.0)

func feed(delta: float, call: bool) -> void:
	if call:
		chirp(980, 0.13)
	player.pose(delta, false, 0.0)
	if forage_phase == Forage.LOST:
		var stick: Vector2 = game_hud.joystick
		var direction := Vector3(axis(KEY_D, KEY_A, KEY_RIGHT, KEY_LEFT), 0, -axis(KEY_W, KEY_S, KEY_UP, KEY_DOWN)).limit_length() if stick.is_zero_approx() else Vector3(stick.x, 0, stick.y)
		player.position = slide_off_trunks(player.position, player.position + direction * delta * 3.25)
		player.position.y = move_toward(player.position.y, perch_height(), delta * 3.3)
		turn_bird(player, direction, delta, 0.0)
		for i in range(Ecosystem.FORAGE.size()):
			if call and carried_food.is_empty() and ecology.worms[i].visible and player.position.distance_to(Ecosystem.FORAGE[i]) < 1.9:
				ecology.take_worm(i, elapsed)
				carry_food("worm")
				break
		return
	var worm: Vector3 = ecology.worms[forage_patch].position
	var branch := Woodland.HOME + Vector3(-0.95, 0.52, -0.16)
	feed_timer -= delta
	match forage_phase:
		Forage.REST:
			if not forage_started:
				ecology.move_bird(mother, branch, 5.5, delta)
			if call or feed_timer <= 0.0:
				forage_started = true
				forage_phase = Forage.CRUISE
				update_mission()
		Forage.CRUISE:
			go_for_food(worm + Vector3.UP * 3.8, 6.8, Forage.LAND, delta)
		Forage.LAND:
			if go_for_food(worm + Vector3.UP * 0.16, 2.9, Forage.PECK, delta):
				feed_timer = 1.55 + forage_patch * 0.45
				update_mission()
		Forage.PECK:
			mother.rotation.x = -0.29 - 0.42 * pow(sin(elapsed * 4.4), 2.0)
			mother.pose(delta, false, 0.0)
			if feed_timer <= 0:
				ecology.take_worm(forage_patch, elapsed)
				mother.rotation.x = 0.0
				worm_in_beak.show()
				forage_phase = Forage.TAKEOFF
				update_mission()
		Forage.TAKEOFF:
			go_for_food(worm + Vector3.UP * 4.4, 4.4, Forage.HOME, delta)
		Forage.HOME:
			if go_for_food(branch, 6.1, Forage.REST, delta):
				worm_in_beak.hide()
				feed_timer = 2.55
				forage_patch = (forage_patch + 1) % Ecosystem.FORAGE.size()
				feed_chick()
	update_nest_predator(delta)

func go_for_food(target: Vector3, speed: float, next: Forage, delta: float) -> bool:
	ecology.move_bird(mother, target, speed, delta)
	if mother.position.distance_to(target) > 0.14:
		return false
	forage_phase = next
	return true

func update_nest_predator(delta: float) -> void:
	var target := Vector3(-19.0 + sin(elapsed * 0.22) * 14, 9.4 + cos(elapsed * 0.41) * 2, -26 + cos(elapsed * 0.2) * 9)
	var close: bool = nest_predator.position.distance_to(mother.position) < 9.0
	if forage_patch == 2 and forage_phase in [Forage.PECK, Forage.TAKEOFF] and close:
		target = mother.position
		if nest_predator.position.distance_to(mother.position) < 0.78:
			mother.hide()
			forage_phase = Forage.LOST
			watch_mother = false
			show_message("A predator took Mother. Search the nearby clearings for worms.")
			update_mission()
	ecology.move_bird(nest_predator, target, 6.3, delta)

func feed_chick() -> void:
	feed_count += 1
	player.scale = Vector3.ONE * (0.51 + feed_count * 0.15)
	chirp(740 + feed_count * 130, 0.28)
	if feed_count < 3:
		show_message("Fed!  %d / 3" % feed_count)
		update_mission()
		return
	life = Life.FLEDGLING
	nest_predator.hide()
	watch_mother = false
	world.waymarks[0].show()
	show_message("Your wings are ready. Hold Space to lift off.")
	update_mission()

func fly(delta: float) -> void:
	var input_direction := Vector2(
		axis(KEY_D, KEY_A, KEY_RIGHT, KEY_LEFT),
		axis(KEY_S, KEY_W, KEY_DOWN, KEY_UP)
	).limit_length()
	if not game_hud.joystick.is_zero_approx():
		input_direction = game_hud.joystick
	if game_hud.actions.has("brake"):
		input_direction.y = 1.0
	var flap_held: bool = Input.is_physical_key_pressed(KEY_SPACE) or game_hud.actions.has("flap")
	var diving: bool = Input.is_physical_key_pressed(KEY_X) or Input.is_physical_key_pressed(KEY_CTRL) or game_hud.actions.has("dive")
	var boost: bool = Input.is_physical_key_pressed(KEY_SHIFT) or game_hud.actions.has("boost")
	fly_step(delta, input_direction, flap_held, diving, boost)

func fly_step(delta: float, input_direction: Vector2, flap_held: bool, diving: bool, boost := false) -> void:
	if roosting:
		if not world.night or flap_held or diving or boost or not input_direction.is_zero_approx() or motion.length() > 0.8:
			roosting = false
		else:
			beat_timer = maxf(0.0, beat_timer - delta)
			beat_pose = 0.0
			stamina = minf(1.0, stamina + delta * 0.46)
			player.rotation.x = -0.21
			player.pose(delta, false, 0.0)
			return
	var floor_height := perch_height()
	var perched: bool = player.position.y <= floor_height + 0.035
	var horizontal := Vector3(motion.x, 0, motion.z)
	var steer := input_direction.x
	var brake := maxf(input_direction.y, 0.0)
	var throttle := maxf(-input_direction.y, 0.0)
	var in_channel := over_channel(player.position)
	diving_underwater = in_channel and player.position.y < -0.09
	boost_active = boost and not perched and not diving_underwater and brake < 0.1
	beat_timer = maxf(0.0, beat_timer - delta)
	beat_pose = maxf(0.0, beat_pose - delta)
	var skill_turn := 1.72 if species in ["sparrow", "thrush", "finch", "oriole", "goshawk", "harrier"] and skill_timer > 0 else 1.0
	facing = facing.rotated(Vector3.UP, -steer * delta * float(flight_specs.turn) * skill_turn * (0.84 if diving else 1.0)).normalized()
	if in_channel and species != "kingfisher" and player.position.y <= 0.25 and (wetness >= 0.32 or not flap_held):
		paddle_step(delta, horizontal, throttle, brake)
		return
	if species == "kingfisher" and in_channel and (diving_underwater or (diving and player.position.y < 0.22)):
		swim_step(delta, horizontal, flap_held, diving, throttle, brake)
		return
	var flapped: bool = flap_held and not diving and beat_timer <= 0.0 and stamina >= flight_specs.beat_cost
	if perched:
		gliding = false
		horizontal = horizontal.move_toward(facing * (throttle * 4.2 - brake * 2.05), delta * 17.0)
		motion.y = 0.0
		if not flap_held and not in_channel:
			stamina = minf(1.0, stamina + delta * (0.10 + hunger * 0.20 + hydration * 0.16))
	else:
		var redirected := facing * horizontal.length()
		horizontal = horizontal.lerp(redirected, 1.0 - exp(-delta * (5.6 if steer != 0 else 8.8)))
		gliding = not flap_held and not diving and can_glide(horizontal.length())
		if gliding:
			if boost_active:
				horizontal += facing * delta * 4.6
			else:
				horizontal = horizontal.move_toward(Vector3.ZERO, delta * 0.6)
			var sink := float(flight_specs.glide_sink) * (2.15 if boost_active else 1.0)
			motion.y = move_toward(motion.y, -sink, delta * 7.5)
		else:
			horizontal = horizontal.move_toward(Vector3.ZERO, delta * (0.45 if flap_held else 1.1))
			motion.y = maxf(-12.0, motion.y - delta * (18.0 if diving else 7.4))
			if diving:
				horizontal += facing * delta * 6.5
	if flapped:
		stamina -= float(flight_specs.beat_cost)
		beat_timer = float(flight_specs.beat_delay)
		beat_pose = beat_timer
		var wing_efficiency := 1.0 - wetness * (0.12 if species == "kingfisher" else 0.58)
		motion.y = minf(8.3, maxf(motion.y, -1.2) + float(flight_specs.lift) * wing_efficiency * (0.82 if boost_active else 1.0))
		if throttle > 0.05 or boost_active or not perched:
			horizontal += facing * float(flight_specs.thrust) * (1.75 if boost_active else (0.43 + throttle * 0.57))
	horizontal = horizontal.move_toward(Vector3.ZERO, brake * delta * 19.0)
	var limit := float(flight_specs.speed) * (1.55 if boost_active else (1.16 if diving else 1.0))
	if horizontal.length() > limit:
		horizontal = horizontal.move_toward(horizontal.limit_length(limit), delta * 37.0)
	motion.x = horizontal.x
	motion.z = horizontal.z
	if skill_timer > 0 and not perched and not flap_held and not diving:
		if species == "kestrel":
			motion = Vector3.ZERO
		elif species in ["eagle", "raven"]:
			motion.y = maxf(motion.y, 2.5)
	var previous := player.position
	var drift := weather.wind if not perched and not diving_underwater else Vector3.ZERO
	player.position = slide_off_trunks(previous, previous + (motion + drift) * delta)
	var landed := not flap_held and not boost_active and not perched and try_landing(previous, brake, diving)
	if landed:
		motion = Vector3.ZERO
	player.position.x = clampf(player.position.x, -Terrain.BOUNDS, Terrain.BOUNDS)
	player.position.z = clampf(player.position.z, -Terrain.BOUNDS, Terrain.BOUNDS)
	var ceiling: float = world.ground_at(player.position) - 0.22 + float(flight_specs.ceiling)
	var surface := perch_height()
	if player.position.y <= surface and motion.y < 0.0:
		motion.y = 0.0
		landed = true
	player.position.y = clampf(player.position.y, surface, ceiling)
	if player.position.y >= ceiling:
		motion.y = minf(motion.y, 0.0)
	var airborne := (not perched and not landed) or flapped
	gliding = gliding and airborne
	turn_bird(player, facing, delta, -steer * 0.43 if airborne else 0.0)
	player.rotation.x = lerpf(player.rotation.x, clampf(motion.y * 0.042, -0.55, 0.40), minf(1.0, delta * 5.0))
	player.flight_pose(airborne, gliding, diving, beat_pose / float(flight_specs.beat_delay), horizontal.length(), elapsed)
	if is_instance_valid(mother):
		mother.position += Vector3(-3, 2.1, -4) * delta
		mother.pose(delta, true, 0.6)
		if mother.position.y > 45:
			mother.queue_free()

func over_channel(at: Vector3) -> bool:
	return world.water_at(at)

func paddle_step(delta: float, horizontal: Vector3, throttle: float, brake: float) -> void:
	gliding = false
	boost_active = false
	var speed := horizontal.lerp(facing * (1.0 + throttle * 2.1 - brake * 1.1), 1.0 - exp(-delta * 4.5))
	motion = speed
	player.position = slide_off_trunks(player.position, player.position + (motion + world.current_at(player.position)) * delta)
	player.position.y = 0.18 if over_channel(player.position) else world.ground_at(player.position)
	turn_bird(player, facing, delta, 0.0)
	player.flight_pose(true, false, true, 0.0)

func swim_step(delta: float, horizontal: Vector3, rise: bool, dive: bool, throttle: float, brake: float) -> void:
	gliding = false
	var pace := 4.9 + throttle * 3.2 - brake * 4.3
	var target := facing * pace
	var speed := horizontal.lerp(target, 1.0 - exp(-delta * 5.9))
	motion = Vector3(speed.x, move_toward(motion.y, 4.5 if rise else (-4.8 if dive else 0.13), delta * 22.0), speed.z)
	var next: Vector3 = player.position + (motion + world.current_at(player.position)) * delta
	if not over_channel(next) and next.y < 0.34:
		next = world.bank_point(next, -0.20)
	next.y = maxf(next.y, -2.54)
	player.position = slide_off_trunks(player.position, next)
	turn_bird(player, facing, delta, 0.0)
	player.rotation.x = lerpf(player.rotation.x, clampf(motion.y * 0.09, -0.48, 0.45), delta * 6.0)
	player.flight_pose(true, false, true, 0.0)

func can_glide(speed: float) -> bool:
	return player.position.y - (world.ground_at(player.position) - 0.22) >= float(flight_specs.glide_height) and speed >= float(flight_specs.glide_speed)

func perch_sites(at: Vector3) -> PackedVector3Array:
	var sites: PackedVector3Array = world.branches_near(at)
	sites.append(world.home + Vector3.UP * 0.33)
	sites.append(world.river_nest + Vector3.UP * 0.33)
	if family.home.is_finite():
		sites.append(family.home)
	if lineage_nest.is_finite():
		sites.append(lineage_nest)
	return sites

func perch_height() -> float:
	var at := player.position
	var surface: float = (-2.54 if species == "kingfisher" else 0.18) if over_channel(at) else world.ground_at(at)
	for site in perch_sites(at):
		var horizontal := Vector2(site.x - at.x, site.z - at.z)
		if horizontal.length_squared() <= 0.72 and at.y >= site.y - 0.045 and at.y < site.y + 0.19:
			surface = maxf(surface, site.y)
	return surface

func try_landing(previous: Vector3, brake: float, diving: bool) -> bool:
	var at := player.position
	var braking := brake > 0.24
	var speed := Vector2(motion.x, motion.z).length()
	if motion.y > (0.35 if braking else 0.0) or speed > (12.0 if braking else 6.5) or (diving and not braking):
		return false
	var best := INF
	var landing := Vector3.INF
	var reach := 1.58 if braking else 0.78
	var position_xz := Vector2(at.x, at.z)
	var incoming := Vector2(at.x - previous.x, at.z - previous.z)
	for site in perch_sites(at):
		var gap := previous.y - site.y
		if gap < (-0.32 if braking else -0.025) or at.y - site.y > (1.18 if braking else 0.10):
			continue
		var offset := Vector2(site.x, site.z) - position_xz
		var distance := offset.length()
		if distance > reach or (not braking and incoming.dot(offset) < -0.065):
			continue
		var cost := distance + absf(at.y - site.y) * 0.50
		if cost < best:
			landing = site
			best = cost
	if not landing.is_finite():
		return false
	var incoming_motion := motion
	var snapped := slide_off_trunks(at, landing)
	if snapped.distance_to(landing) > 0.07:
		motion = incoming_motion
		return false
	player.position = snapped
	return true

func axis(positive: Key, negative: Key, other_positive: Key, other_negative: Key) -> float:
	return float(Input.is_physical_key_pressed(positive) or Input.is_physical_key_pressed(other_positive)) - float(Input.is_physical_key_pressed(negative) or Input.is_physical_key_pressed(other_negative))

func slide_off_trunks(from: Vector3, to: Vector3) -> Vector3:
	var trunks: PackedVector3Array = world.trunks_near(from)
	var at := from
	var travel := to - from
	var radius := 0.81 * lerpf(0.81, 1.08, clampf(player.scale.x, 0.0, 1.0))
	# Sweep the bird's body and keep the remaining motion along the trunk.
	for _slide in range(3):
		var planar := Vector2(travel.x, travel.z)
		var length_squared := planar.length_squared()
		var first := 1.0
		var contact := Vector2.ZERO
		var depth := 0.0
		for trunk in trunks:
			if minf(at.y, at.y + travel.y) > trunk.y + 0.24:
				continue
			var offset := Vector2(at.x - trunk.x, at.z - trunk.z)
			var penetration := offset.length_squared() - radius * radius
			var time := 0.0
			if penetration >= 0.0:
				var toward := offset.dot(planar)
				var discriminant := toward * toward - length_squared * penetration
				if toward >= 0.0 or discriminant < 0.0 or length_squared < 0.000001:
					continue
				time = (-toward - sqrt(discriminant)) / length_squared
			if time >= first or at.y + travel.y * time > trunk.y + 0.24:
				continue
			first = time
			contact = (offset + planar * time).normalized()
			if contact.is_zero_approx():
				contact = -planar.normalized() if length_squared > 0.000001 else Vector2.RIGHT
			depth = maxf(0.0, radius - offset.length()) if penetration < 0.0 else 0.0
		if contact.is_zero_approx():
			return at + travel
		var normal := Vector3(contact.x, 0.0, contact.y)
		at += travel * first + normal * (depth + 0.008)
		travel *= 1.0 - first
		travel -= normal * minf(0.0, travel.dot(normal))
		motion -= normal * minf(0.0, motion.dot(normal))
	return at

func advance_mission(delta: float, use: bool) -> void:
	match life:
		Life.FLEDGLING:
			if player.position.distance_to(Woodland.RINGS[ring_index]) <= 2.15:
				world.waymarks[ring_index].hide()
				ring_index += 1
				chirp(560 + ring_index * 150, 0.29)
				if ring_index >= Woodland.RINGS.size():
					life = Life.HAWK
					show_message("A hawk sees you! Get low and head for the ferns.")
				else:
					world.waymarks[ring_index].show()
					show_message("Flight ring  %d / 3" % ring_index)
				update_mission()
		Life.HAWK:
			var low_cover := player.position.distance_to(Woodland.COVER) < 6.8 and player.position.y < 4.2
			if low_cover and noticed:
				life = Life.FLOWER
				world.flower.show()
				danger = 0.0
				chirp(510, 0.35)
				show_message("You lost the hawk. Follow the river to the flower.")
				update_mission()
		Life.FLOWER:
			if use and player.position.distance_to(Woodland.BLOOM) < 3.8:
				game_hud.open_bloom("kingfisher")
		Life.EGG:
			if use and player.position.distance_to(Woodland.NEW_NEST) < 3.0:
				game_hud.open_first_hatch()
		Life.KINGFISHER, Life.GENERATION:
			if species != "kingfisher":
				return
			fish_target = ecology.find_fish(player.position, facing, 14.0 if skill_timer > 0 else 7.0)
			var regional_fish: Node3D = wildlife.find_fish(player.position, facing, 14.0 if skill_timer > 0 else 7.0)
			if is_instance_valid(regional_fish) and (not is_instance_valid(fish_target) or regional_fish.position.distance_to(player.position) < fish_target.position.distance_to(player.position)):
				fish_target = regional_fish
			var local_fish := foraging.find_fish(player.position, facing, 14.0 if skill_timer > 0 else 7.0)
			if is_instance_valid(local_fish) and (not is_instance_valid(fish_target) or local_fish.position.distance_to(player.position) < fish_target.position.distance_to(player.position)):
				fish_target = local_fish
			if strike_time > 0:
				resolve_strike(delta)
			if use and (over_channel(player.position) or is_instance_valid(fish_target)):
				strike_fish()

func strike_fish() -> void:
	if attack_cooldown > 0 or player.position.y > 1.25:
		return
	if not carried_food.is_empty():
		show_message("Your beak is full.")
		return
	attack_cooldown = 0.6
	if not is_instance_valid(fish_target) or fish_target.position.distance_to(player.position) > 2.55:
		motion += facing * 3.6
		show_message("Missed. Line up with a fish and get closer.")
		return
	strike_target = fish_target
	strike_time = 0.23

func resolve_strike(delta: float) -> void:
	strike_time = maxf(strike_time - delta, 0.0)
	if not is_instance_valid(strike_target) or not strike_target.visible:
		strike_time = 0.0
		return
	var offset := strike_target.position + Vector3.UP * 0.20 - player.position
	if offset.length() > 0.58:
		player.position += offset.limit_length(17.0 * delta)
		player.rotation.x = lerpf(player.rotation.x, -0.55, delta * 12.0)
		if strike_time == 0.0:
			show_message("The fish slipped away. Chase it and try again.")
		return
	strike_time = 0.0
	ecology.catch_fish(strike_target, elapsed)
	strike_target = null
	fish_target = null
	carry_food("fish")

func update_water_danger(delta: float) -> void:
	ecology.simulate_water_hunt(delta, elapsed, player.position)
	if elapsed < wildlife.player_safe_until or hit_grace > 0.0:
		water_danger = 0.0
		return
	water_danger = ecology.water_threat
	if not ecology.water_strike:
		return
	var cause := "river pike"
	if not take_predator_hit(60.0, cause):
		return
	var bank: Vector3 = world.bank_point(player.position, 3.5)
	bank.y = world.ground_at(bank) + 0.3
	player.position = bank
	motion = Vector3.ZERO
	water_danger = 0.0
	stamina = maxf(0.20, stamina - 0.28)
	if respawn_timer <= 0.0:
		show_message("A %s struck. You escaped to the bank. Health %d%%" % [cause, roundi(health)])

func take_predator_hit(amount: float, source: String) -> bool:
	if hit_grace > 0.0 or respawn_timer > 0.0:
		return false
	roosting = false
	health = maxf(0.0, health - amount)
	wildlife.pressure_break(15.0)
	hit_grace = 2.8
	recovery_delay = 16.0
	stamina = maxf(0.14, stamina - 0.21)
	last_threat = source
	if health <= 0.0:
		begin_respawn("The %s killed you. Returning to your nest…" % source)
	else:
		show_message("A %s struck. Health %d%%" % [source, roundi(health)])
	return true

func begin_respawn(message: String) -> void:
	activities.clear_course()
	hunting.clear()
	strike_target = null
	strike_time = 0.0
	roosting = false
	if not carried_food.is_empty():
		choose_food_action(1)
	respawn_timer = 2.3
	family.craft.clear_bundle()
	player.hide()
	show_message(message)

func return_to_nest() -> void:
	roosting = false
	empty_food_time = 0.0
	hunger_notice = false
	var home := species_nest()
	world.terrain.refresh(home)
	world.terrain.warm_up()
	wildlife.pressure_break(12.0)
	player.position = home + Vector3.UP * 0.35
	player.visible = not first_person
	facing = Vector3.FORWARD
	motion = Vector3.ZERO
	health = 100.0
	hunger = maxf(hunger, 0.55)
	hydration = maxf(hydration, 0.55)
	stamina = 1.0
	wetness = 0.0
	grace = 5.0
	hit_grace = 5.0
	danger = 0.0
	water_danger = 0.0
	regional_danger = 0.0
	start_camera()
	show_message("Back at your nest in " + travel.NAMES[travel.index] + ".")

func update_water_needs(delta: float) -> void:
	var at: Vector3 = player.position
	var in_water := over_channel(at) and at.y <= 0.27
	if in_water:
		wetness = minf(1.0, wetness + delta * (0.07 if species == "kingfisher" else 0.62))
	else:
		wetness = maxf(0.0, wetness - delta * (0.24 if absf(at.y - perch_height()) < 0.1 else 0.11))
	if in_water and wetness > 0.38 and species != "kingfisher" and not paddle_notice:
		paddle_notice = true
		show_message("Wings soaked. Steer to shore and rest until they dry.")
	elif wetness < 0.12:
		paddle_notice = false
	hydration = maxf(0.0, hydration - delta * (0.0015 + motion.length() * 0.00011))
	if hydration < 0.28 and not water_notice:
		water_notice = true
		show_message("Thirsty. Land at a riverbank or pond edge and press E to drink.")
	elif hydration > 0.45:
		water_notice = false

func update_hunger(delta: float) -> void:
	var rate := 0.0022 + motion.length() * 0.00012 + (0.0028 if beat_pose > 0.0 else 0.0)
	hunger = maxf(0.0, hunger - rate * delta)
	if hunger > 0.32:
		hunger_notice = false
	elif not hunger_notice and hunger > 0.0:
		hunger_notice = true
		if is_raptor():
			show_message("Low food. Strike a bird or hare and swallow your catch.")
		else:
			show_message("Low food. Catch and swallow a fish soon." if species == "kingfisher" else "Low food. Find and swallow seeds or worms soon.")
	if hunger > 0.0:
		empty_food_time = 0.0
		return
	stamina = move_toward(stamina, 0.0, delta * 0.029)
	if empty_food_time == 0.0:
		roosting = false
		show_message("Out of food. Swallow a meal before your health starts dropping.")
		chirp(306.0, 0.24)
	var before := empty_food_time
	empty_food_time += delta
	var damage_time := minf(delta, maxf(0.0, empty_food_time - STARVATION_WARNING))
	if damage_time <= 0.0:
		return
	if before < STARVATION_WARNING:
		show_message("Starving. Eat now to stop losing health.")
	health = maxf(0.0, health - STARVATION_DAMAGE * damage_time)
	if health <= 0.0:
		begin_respawn("You starved. Returning to your nest…")

func lose_bird(bird: Node3D) -> void:
	if not is_instance_valid(bird) or bird.is_queued_for_deletion():
		return
	if bird == courtship:
		courtship = null
	if bird == mate:
		family.lose_mate()
		mate = null
		mate_bond = 0
		show_message("Your mate was taken. Call again to find another partner.")
	ecology.lose_bird(bird)

func is_raptor() -> bool:
	return species in Raptor.KINDS

func hunt_range() -> float:
	return float(Raptor.RANGE.get(species, 0.0)) + (2.0 if skill_timer > 0 else 0.0)

func can_strike() -> bool:
	return is_raptor() and hunting.ready()

func ability_name() -> String:
	return {
		"goshawk": "Ambush", "owl": "Silent flight", "eagle": "Thermal lift",
		"falcon": "Power dive", "kestrel": "Hover", "harrier": "Low sweep",
		"kingfisher": "Fish focus", "woodpecker": "Bark grip", "raven": "Thermal lift",
		"swift": "Tailwind", "swallow": "Tailwind", "dove": "Burst climb",
		"jay": "Burst climb", "magpie": "Tailwind",
	}.get(species, "Quick bank")

func use_species_skill() -> void:
	if life == Life.NESTLING or skill_cooldown > 0.0:
		return
	skill_cooldown = 5.0
	if species in ["sparrow", "thrush", "finch", "oriole"]:
		skill_timer = 0.85
		motion.x *= 0.72
		motion.z *= 0.72
		show_message("Quick bank. Turn sharply to evade a predator.")
	elif species == "woodpecker":
		var perch: Vector3 = world.branch_at(player.position, 3.0)
		if perch.is_finite():
			player.position = slide_off_trunks(player.position, perch + Vector3.UP * 0.05)
			motion = Vector3.ZERO
			show_message("Bark grip. Rest here to recover your energy.")
		else:
			show_message("Fly close to a branch to grip it.")
	elif species == "kingfisher":
		skill_timer = 4.0
		show_message("Fish focus. Look along the river for a target marker.")
	else:
		skill_timer = 2.5
		match species:
			"owl":
				skill_timer = 4.0
			"kestrel":
				motion = Vector3.ZERO
			"falcon":
				motion = facing * 34.0 + Vector3.DOWN * 9.0
			"eagle", "raven", "dove", "jay":
				motion.y = 9.2
				beat_timer = 0.0
			_:
				motion += facing * (11.0 if is_raptor() else 8.0)
		show_message(ability_name() + (" active. Close in and strike with E." if is_raptor() else " active."))

func bird_call() -> void:
	if call_cooldown > 0.0:
		return
	call_cooldown = 1.1
	chirp(870.0 if player_sex == "Female" else 625.0, 0.19)
	if family.craft.raid_warning:
		wildlife.defend_nest()
		return
	if life == Life.NESTLING or (life == Life.KINGFISHER and not has_fish) or (life == Life.GENERATION and generation_meals < 2):
		return
	if is_instance_valid(mate):
		if player_sex == "Female":
			family.request_meal()
		else:
			show_message("Your mate answers." if mate.position.distance_to(player.position) < 14.0 else "Your mate is farther away.")
		return
	courtship = ecology.courtship_candidate(species, player_sex, player.position, 25.0)
	if is_instance_valid(courtship):
		show_message("A %s %s answered. Land nearby and press E to court." % [courtship.get_meta("sex").to_lower(), species])
	else:
		var reply: String = wildlife.answer_call(player.position)
		show_message("A %s answered from the woods." % reply if not reply.is_empty() else "No bird answered nearby.")

func ground_interact() -> void:
	if roosting:
		roosting = false
		show_message("Awake.")
		return
	if life == Life.FLOWER and player.position.distance_to(Woodland.BLOOM) < 3.8:
		return
	if life != Life.NESTLING:
		for kind in world.evolution_blooms:
			var plant: Node3D = world.evolution_blooms[kind]
			if not unlocked_species.has(kind) and plant.position.distance_to(player.position) < 3.8:
				game_hud.open_bloom(kind)
				return
	if family.chicks_ready and family.home.is_finite() and player.position.distance_to(family.home) < 2.5:
		game_hud.open_generations()
		return
	if life != Life.NESTLING and wildlife.raid_or_steal():
		return
	if can_strike():
		hunting.strike()
		return
	var shore: float = world.shore_gap(player.position)
	var courting_nearby := is_instance_valid(courtship) and courtship.position.distance_to(player.position) < 3.1
	if not courting_nearby and hydration < 0.97 and drink_cooldown <= 0.0 and player.position.y < 0.8 and player.position.y > -0.23 and shore > -1.15 and shore < 2.35 and motion.length() < 4.8:
		hydration = minf(1.0, hydration + 0.63)
		drink_cooldown = 2.0
		chirp(465.0, 0.21)
		show_message("Drank fresh water." if absf(world.current_at(player.position).z) > 0.1 else "Drank at the water’s edge.")
		return
	if carried_food.is_empty():
		for item in food_drops:
			if item.position.distance_to(player.position) < 1.15:
				var kind: String = item.get_meta("kind")
				if (kind == "fish" and species != "kingfisher") or (is_raptor() != (kind == "meat")):
					continue
				food_drops.erase(item)
				item.queue_free()
				carry_food(kind)
				return
		if player.position.y <= perch_height() + 0.70 and species != "kingfisher" and not is_raptor():
			var kind: String = foraging.forage(player.position, elapsed)
			if kind.is_empty():
				kind = wildlife.forage_at(player.position)
			if kind.is_empty():
				kind = ecology.forage_at(player.position, elapsed)
			if not kind.is_empty():
				carry_food(kind)
				return
	if courting_nearby and not is_instance_valid(mate):
		if hunger < 0.40:
			show_message("Find a meal before courtship.")
			return
		mate = courtship
		courtship = null
		mate_bond = 1
		mate.set_meta("bonded", true)
		chirp(1050, 0.34)
		if player_sex == "Female":
			family.request_meal()
		else:
			show_message("Bond 1. Carry food to your mate and use Feed to share it.")
		return
	if (not is_instance_valid(mate) or mate_bond < 2 or family.home.is_finite()) and try_roost():
		return
	if not is_instance_valid(mate):
		return
	if mate_bond < 2:
		if player.position.distance_to(mate.position) <= 4.6:
			show_message("Call for a meal with F." if player_sex == "Female" else "Carry food back and use J to feed your mate.")
		return
	if eggs_laid:
		if player_sex == "Female" and family.home.is_finite() and player.position.distance_to(family.home) < 2.3 and not clutch.is_empty():
			show_message("Settle here to incubate your eggs.")
		return
	var perch: Vector3 = world.branch_at(player.position, 0.85)
	var nest := species_nest()
	if not perch.is_finite() and player.position.distance_to(nest) > 2.1:
		show_message("Settle on a branch or return to your nest before laying eggs.")
		return
	var site := perch if perch.is_finite() else nest
	family.pick_site(site)

func try_roost() -> bool:
	if not world.night or motion.length() > 0.9 or regional_danger > 0.3 or danger > 0.18:
		return false
	var at := player.position
	for site in perch_sites(at):
		if at.distance_squared_to(site) < 0.77 and absf(at.y - site.y) < 0.15:
			roosting = true
			motion = Vector3.ZERO
			show_message("Roosting. Press E or move to wake up.")
			return true
	return false

func carry_food(kind: String) -> void:
	carried_food = kind
	food_visual = draw_food(player, Vector3(0, 0.10, -1.01), kind)
	show_message("%s in your beak. Swallow, drop it, or feed another bird." % kind.capitalize())
	chirp(730.0, 0.15)

func draw_food(parent: Node3D, at: Vector3, kind: String) -> Node3D:
	var food := Node3D.new()
	parent.add_child(food)
	food.position = at
	match kind:
		"meat":
			Bird.ellipsoid(food, Vector3.ZERO, Vector3(0.41, 0.27, 0.39), Color("aa5043"))
			Bird.ellipsoid(food, Vector3(0.19, 0, 0), Vector3(0.23, 0.12, 0.14), Color("efd4ad"))
		"berry":
			Bird.ellipsoid(food, Vector3.ZERO, Vector3.ONE * 0.24, Color("e05958"))
			Bird.ellipsoid(food, Vector3(0.07, 0.13, 0), Vector3(0.24, 0.05, 0.10), Color("9fc445"))
		"fish":
			Bird.ellipsoid(food, Vector3.ZERO, Vector3(0.67, 0.24, 0.29), Color("b7dbc0"))
			Bird.ellipsoid(food, Vector3(0.39, 0, 0), Vector3(0.22, 0.29, 0.1), Color("73ab93"))
		"worm":
			for i in range(5):
				Bird.ellipsoid(food, Vector3(i * 0.098 - 0.19, sin(i * 1.1) * 0.08, 0), Vector3(0.16, 0.12, 0.12), Color("e1a17e"))
		_:
			Bird.ellipsoid(food, Vector3.ZERO, Vector3(0.16, 0.125, 0.28), Color("e6ce8a"))
	return food

func clear_food() -> void:
	carried_food = ""
	if is_instance_valid(food_visual):
		food_visual.queue_free()
	food_visual = null

func choose_food_action(action: int) -> void:
	if carried_food.is_empty():
		return
	match action:
		0:
			var food := carried_food
			clear_food()
			hunger = minf(1.0, hunger + (0.55 if food in ["fish", "meat"] else 0.33))
			empty_food_time = 0.0
			stamina = minf(1.0, stamina + 0.18)
			digest_clock = 13.0 + fposmod(elapsed, 9.0)
			if life == Life.NESTLING:
				feed_chick()
			elif food == "fish" and life == Life.KINGFISHER:
				fish_count += 1
				if fish_count <= 2:
					player.scale = Vector3.ONE * (0.77 + fish_count * 0.18)
				has_fish = fish_count >= 2
				show_message("Kingfisher grown. You can keep hunting or explore." if fish_count == 2 else "Fish swallowed.")
				update_mission()
			elif life == Life.GENERATION and generation_meals < 2:
				generation_meals += 1
				player.scale = Vector3.ONE * (0.61 + generation_meals * 0.20)
				show_message("You’re grown. Explore, call for a mate, or track another blossom." if generation_meals == 2 else "One more meal to grow.")
				update_mission()
			else:
				show_message("Swallowed the %s." % food)
		1:
			var at: Vector3 = player.position + facing * 0.51
			at.y = -0.03 if over_channel(at) else perch_height()
			var item := draw_food(world, at, carried_food)
			item.set_meta("kind", carried_food)
			food_drops.append(item)
			clear_food()
			show_message("Food dropped. You can pick it up again.")
		2:
			feed_carried_food()

func feed_carried_food() -> void:
	var chick: Node3D = family.hungry_chick()
	if is_instance_valid(chick) and (chick.position.distance_to(player.position) <= 3.15 or (family.home.is_finite() and player.position.distance_to(family.home) <= 2.2)):
		clear_food()
		show_message("You fed a chick.")
		family.feed_chick(chick)
		return
	if player_sex == "Female" and is_instance_valid(mate) and mate_bond == 1:
		family.request_meal()
		return
	if is_instance_valid(mate) and mate_bond == 1 and mate.position.distance_to(player.position) <= 4.6:
		clear_food()
		mate_bond = 2
		show_message("Bond 2. Land at a nest or perch branch and press E to nest together.")
	else:
		show_message("Get closer to a chick to feed it." if mate_bond >= 2 else "Get closer to your mate to share food.")

func species_nest() -> Vector3:
	if family.home.is_finite():
		return family.home
	if lineage_nest.is_finite():
		return lineage_nest
	return world.home if species == "sparrow" else world.river_nest

func hatch_kingfisher() -> void:
	clear_food()
	life = Life.KINGFISHER
	species = "kingfisher"
	if not unlocked_species.has("kingfisher"):
		unlocked_species.append("kingfisher")
	family.reset()
	if is_instance_valid(mate):
		mate.remove_meta("bonded")
	mate = null
	courtship = null
	mate_bond = 0
	eggs_laid = false
	hunger = maxf(0.62, hunger)
	flight_specs = KINGFISHER
	stamina = 1.0
	beat_timer = 0.0
	beat_pose = 0.0
	gliding = false
	player.build("kingfisher")
	player.scale = Vector3.ONE * 0.77
	player.position = Woodland.NEW_NEST + Vector3.UP * 0.45
	motion = Vector3.ZERO
	world.nests[1].get_child(world.nests[1].get_child_count() - 1).hide()
	chirp(1040, 0.52)
	show_message("Kingfisher chick. Hunt two fish to grow.")
	update_mission()

func first_hatch_choice(kind: String, sex: String) -> void:
	if life != Life.EGG or not unlocked_species.has(kind) or player.position.distance_to(Woodland.NEW_NEST) >= 3.2:
		return
	if sex in ["Male", "Female"]:
		player_sex = sex
	if kind == "kingfisher":
		hatch_kingfisher()
		generation = 2
		return
	family.home = Woodland.NEW_NEST
	family.chicks_ready = true
	start_generation(kind, sex)
	world.nests[1].get_child(world.nests[1].get_child_count() - 1).hide()

func start_generation(kind: String, sex: String = "") -> void:
	if not unlocked_species.has(kind) or not family.chicks_ready or not family.home.is_finite():
		return
	lineage_nest = family.home
	generation += 1
	generation_meals = 0
	clear_food()
	if is_instance_valid(mate):
		mate.remove_meta("bonded")
		mate.set_meta("perch", mate.position)
	mate = null
	courtship = null
	mate_bond = 0
	for index in range(chicks.size()):
		if index == 0:
			chicks[index].queue_free()
		else:
			wildlife.adopt_fledgling(chicks[index], lineage_nest)
	chicks.clear()
	eggs_laid = false
	family.reset()
	species = kind
	if sex in ["Female", "Male"]:
		player_sex = sex
	life = Life.GENERATION
	flight_specs = specs_for(species)
	hunting.clear()
	skill_timer = 0.0
	skill_cooldown = 0.0
	has_fish = true
	fish_target = null
	strike_target = null
	strike_time = 0.0
	beat_timer = 0.0
	beat_pose = 0.0
	gliding = false
	player.build(species)
	player.scale = Vector3.ONE * 0.61
	return_to_nest()
	ecology.seed_prospects_near(species, lineage_nest)
	show_message("Generation %d: %s fledgling. Find two meals to grow." % [generation, species.capitalize()])
	update_mission()

func update_blooms() -> void:
	if life == Life.NESTLING:
		return
	var nearest := INF
	bloom_track = ""
	for kind in world.evolution_blooms:
		var plant: Node3D = world.evolution_blooms[kind]
		if unlocked_species.has(kind):
			plant.hide()
			continue
		var distance := plant.position.distance_to(player.position)
		plant.visible = distance < 360.0
		if distance < nearest and (life >= Life.KINGFISHER or distance < 6.0):
			nearest = distance
			bloom_track = kind
	if world.evolution_blooms.has(pinned_bloom):
		bloom_track = pinned_bloom

func accept_bloom(kind: String) -> void:
	if unlocked_species.has(kind):
		return
	if kind == "kingfisher" and life == Life.FLOWER and player.position.distance_to(Woodland.BLOOM) < 4.0:
		unlocked_species.append(kind)
		life = Life.EGG
		world.flower.hide()
		chirp(1120, 0.42)
		show_message("Kingfisher unlocked. Find the egg across the river.")
		update_mission()
	elif world.evolution_blooms.has(kind):
		var plant: Node3D = world.evolution_blooms[kind]
		if plant.position.distance_to(player.position) < 4.0:
			unlocked_species.append(kind)
			plant.hide()
			if pinned_bloom == kind:
				pinned_bloom = ""
			bloom_track = ""
			chirp(1050, 0.38)
			show_message("%s unlocked for future hatchlings." % kind.capitalize())

func bloom_markers() -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		{"kind": "kingfisher", "position": world.river_bloom, "unlocked": unlocked_species.has("kingfisher")}
	]
	for kind in world.evolution_blooms:
		result.append({
			"kind": kind,
			"position": world.evolution_blooms[kind].position,
			"unlocked": unlocked_species.has(kind),
		})
	return result

func update_digestion(delta: float) -> void:
	if digest_clock > 0.0:
		digest_clock = maxf(0.0, digest_clock - delta)
		if digest_clock == 0.0:
			leave_dropping(player.position)
	for i in range(droppings.size() - 1, -1, -1):
		var drop := droppings[i]
		if elapsed >= float(drop.get_meta("expires")):
			droppings.remove_at(i)
			drop.queue_free()
		else:
			var level: float = -0.08 if world.water_at(drop.position) else world.ground_at(drop.position) - 0.32
			drop.position.y = move_toward(drop.position.y, level, delta * 13.0)

func leave_dropping(at: Vector3) -> void:
	if droppings.size() >= 24:
		droppings.pop_front().queue_free()
	var drop := Bird.ellipsoid(world, at - Vector3.UP * 0.2, Vector3(0.12, 0.062, 0.12), Color("a4a28a"))
	drop.set_meta("expires", elapsed + 17.0)
	droppings.append(drop)

func update_predator_alert() -> void:
	var close: String = wildlife.warning_near(player.position)
	if danger > 0.18:
		close = "hawk"
	elif water_danger > 0.19:
		close = "river pike"
	predator_near = close
	if not close.is_empty() and alert_clock <= 0.0:
		alert_clock = 5.5
		chirp(290.0, 0.17)

func update_hawk(delta: float) -> void:
	if life > Life.HAWK:
		hawk.hide()
		return
	var patrol := Vector3(sin(elapsed * 0.62) * 23, 15 + sin(elapsed * 0.86) * 3, -61 + cos(elapsed * 0.57) * 17)
	var target := patrol
	if life == Life.HAWK:
		noticed = true
		var exposed := player.position.z < -43.0 and player.position.distance_to(Woodland.COVER) > 6.5
		if exposed and grace <= 0 and elapsed >= wildlife.player_safe_until:
			if not hawk_aim.is_finite():
				hawk_aim = player.position + motion.limit_length(14.0) * 0.7
				hawk_windup = 0.60
			hawk_windup -= delta
			target = hawk_aim if hawk_windup <= 0 else hawk.position
			danger = clampf(1.0 - hawk.position.distance_to(player.position) / 23.0, 0.16, 1.0)
			if hawk_windup <= 0 and hawk.position.distance_to(player.position) < 1.05:
				player.position = Vector3(0, 5.9, -40.5)
				hawk.position = patrol + Vector3.UP * 8.0
				motion = Vector3.ZERO
				grace = 3.2
				take_predator_hit(52.0, "hawk")
				stamina = maxf(stamina, 0.74)
				chirp(245, 0.22)
				if respawn_timer <= 0.0:
					show_message("The hawk caught you. Health %d%%. Dive toward the ferns." % roundi(health))
			elif hawk.position.distance_to(hawk_aim) < 0.55 or hawk_windup < -2.1:
				grace = 8.0
				hawk_aim = Vector3.INF
		else:
			hawk_aim = Vector3.INF
			danger = move_toward(danger, 0.0, delta * 1.5)
	var direction := target - hawk.position
	var hawk_speed := 7.5
	if danger > 0:
		hawk_speed = 11.0 if player.position.y < 2.2 else 22.5
	hawk.position = hawk.position.move_toward(target, delta * hawk_speed)
	turn_bird(hawk, direction, delta, sin(elapsed) * 0.24)
	hawk.pose(delta, true, 0.42 if danger > 0 else 0.14)

func turn_bird(bird: Node3D, direction: Vector3, delta: float, bank: float) -> void:
	if Vector2(direction.x, direction.z).length_squared() > 0.035:
		bird.rotation.y = lerp_angle(bird.rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-delta * 7.0))
	bird.rotation.z = lerpf(bird.rotation.z, bank, minf(1.0, delta * 6.0))

func start_camera() -> void:
	camera_heading = facing
	camera.position = player.position - camera_heading * 6.4 + Vector3.UP * 2.8
	camera.look_at(player.position + camera_heading * 2.2 + Vector3.UP * 0.65)

func update_camera(delta: float) -> void:
	var subject: Vector3 = mother.position if watch_mother and is_instance_valid(mother) else player.position
	var velocity_heading := Vector3(motion.x, 0, motion.z)
	var aim := facing if velocity_heading.length() < 1.4 else velocity_heading.normalized()
	if watch_mother and is_instance_valid(mother):
		aim = -mother.global_transform.basis.z.normalized()
		aim.y = 0.0
	if manual_camera:
		aim = Vector3.FORWARD.rotated(Vector3.UP, orbit_yaw)
	var current_angle := atan2(-camera_heading.x, -camera_heading.z)
	var target_angle := atan2(-aim.x, -aim.z)
	camera_heading = Vector3.FORWARD.rotated(Vector3.UP, lerp_angle(current_angle, target_angle, 1.0 - exp(-delta * 6.2)))
	var underwater := diving_underwater and species == "kingfisher"
	if first_person:
		var eyes := subject + facing * 0.38 + Vector3.UP * (0.08 if underwater else 0.30)
		var pitch := clampf((orbit_height - 2.9) * -0.20, -0.85, 0.85) if manual_camera else clampf(motion.y * 0.045, -0.55, 0.55)
		camera.position = eyes
		camera.look_at(eyes + camera_heading + Vector3.UP * pitch)
		camera.fov = lerpf(camera.fov, 90.0 if boost_active else 82.0, minf(1.0, delta * 6.0))
		return
	var offset_y := -0.06 if underwater else orbit_height
	var offset_z := 3.3 if underwater else (7.1 if boost_active else 6.6)
	var desired := subject - camera_heading * offset_z + Vector3.UP * offset_y
	for trunk in world.trunks_near(desired):
		if desired.y < trunk.y and Vector2(desired.x - trunk.x, desired.z - trunk.z).length_squared() < 1.2:
			desired += camera_heading * 1.45
			break
	if underwater:
		desired.y = clampf(desired.y, -2.72, -0.12)
	camera.position = camera.position.lerp(desired, 1.0 - exp(-delta * 7.3))
	var look_height := 0.08 if underwater else 0.42
	camera.look_at(subject + camera_heading * 2.1 + Vector3.UP * look_height)
	camera.fov = lerpf(camera.fov, 75.0 if boost_active else 67.0, minf(1.0, delta * 4.0))

func update_mission() -> void:
	match life:
		Life.NESTLING:
			badge.text = "SPARROW  /  NESTLING"
			mission.text = "Find food" if forage_phase == Forage.LOST else "Mother is foraging"
			var status := "Heading to the clearing."
			match forage_phase:
				Forage.REST:
					status = "Call with E, or wait for her next trip."
				Forage.PECK:
					status = "Searching the ground for worms."
				Forage.TAKEOFF, Forage.HOME:
					status = "Returning with a worm."
				Forage.LOST:
					status = "Walk to a clearing and press E beside a worm."
			detail.text = "%s   %d / 3 meals" % [status, feed_count]
		Life.FLEDGLING:
			badge.text = "SPARROW  /  FLEDGLING"
			mission.text = "Learn to fly"
			detail.text = "Fly through the gold rings  %d / 3" % ring_index
		Life.HAWK:
			badge.text = "SPARROW  /  FIRST FLIGHT"
			mission.text = "Lose the hawk"
			detail.text = "Dive low with X and hide in the fern patch."
		Life.FLOWER:
			mission.text = "Find the riverbloom"
			detail.text = "Follow the pink beacon. Inspect the bloom."
		Life.EGG:
			mission.text = "A new nest"
			detail.text = "Interact at the egg to choose your next species."
		Life.KINGFISHER:
			badge.text = "KINGFISHER  /  RIVER DIVER" if has_fish else "KINGFISHER  /  CHICK"
			mission.text = "Explore the valley" if has_fish else "Feed yourself"
			detail.text = "Hunt fish or fly beyond the river." if has_fish else "Dive with X. Aim at a fish and strike with E.  %d / 2" % fish_count
		Life.GENERATION:
			badge.text = "%s  /  GEN %d" % [species.to_upper(), generation]
			mission.text = "Explore and raise a family" if generation_meals >= 2 else "Grow your fledgling"
			detail.text = "Find blossoms, forage, or call for a mate." if generation_meals >= 2 else "Swallow two meals.  %d / 2" % generation_meals
			if is_raptor():
				mission.text = "Hunt the valley" if generation_meals >= 2 else "Catch two meals"
				detail.text = "E to strike nearby prey. G to eat your catch."
	stamina_bar.visible = life != Life.NESTLING
	flight_readout.visible = life != Life.NESTLING
	marker.visible = life != Life.NESTLING and not has_fish

func objective() -> Vector3:
	if not activities.gates.is_empty():
		return activities.gates[0].position
	if travel.route != 0:
		return travel.waypoint()
	if life != Life.NESTLING and world.evolution_blooms.has(pinned_bloom):
		return world.evolution_blooms[pinned_bloom].position
	match life:
		Life.NESTLING:
			if forage_phase == Forage.LOST:
				for worm in ecology.worms:
					if worm.visible:
						return worm.position
			return Woodland.HOME
		Life.FLEDGLING:
			return Woodland.RINGS[ring_index]
		Life.HAWK:
			return Woodland.COVER
		Life.FLOWER:
			return Woodland.BLOOM
		Life.EGG:
			return Woodland.NEW_NEST + Vector3.UP * 0.45
	if is_instance_valid(fish_target):
		return fish_target.position
	if not bloom_track.is_empty() and (life == Life.GENERATION or has_fish):
		return world.evolution_blooms[bloom_track].position
	if family.home.is_finite() and family.chicks_ready:
		return family.home
	return Vector3(world.river_center(player.position.z - 4), 0.2, player.position.z - 4)

func update_hud(delta: float) -> void:
	message_timer = maxf(0.0, message_timer - delta)
	feedback.visible = message_timer > 0
	stamina_bar.value = stamina * 100.0
	screen_fx.set_shader_parameter("threat", maxf(maxf(danger, water_danger), regional_danger))
	screen_fx.set_shader_parameter("wingbeat", beat_pose / float(flight_specs.beat_delay))
	screen_fx.set_shader_parameter("speed", clampf((motion.length() - 6.0) / 23.0, 0.0, 1.0))
	screen_fx.set_shader_parameter("underwater", 1.0 if camera.position.y < -0.05 and over_channel(camera.position) else 0.0)
	if flight_readout.visible:
		var flight_state := "FAST FLIGHT" if boost_active else ("GLIDING" if gliding else "FLIGHT")
		if diving_underwater:
			flight_state = "UNDERWATER"
		elif wetness > 0.4 and species == "sparrow":
			flight_state = "WET WINGS"
		elif skill_timer > 0:
			flight_state = ability_name().to_upper()
		if stamina < float(flight_specs.beat_cost):
			flight_state = "LAND TO REST"
		flight_readout.text = "%s  %.1f m/s   ·   Energy %d%%   ·   Food %d%%   ·   Water %d%%   ·   Alt %.1f m" % [flight_state, motion.length(), roundi(stamina * 100.0), roundi(hunger * 100.0), roundi(hydration * 100.0), player.position.y]
	if danger > 0.12:
		hint.text = "HAWK CLOSE   ·   X Dive   ·   Fly low toward the fern marker"
		hint.modulate = Color("ffa17d")
	elif water_danger > 0.19:
		hint.text = "MOVEMENT UNDERWATER   ·   Head for the bank or take flight"
		hint.modulate = Color("ffa17d")
	else:
		hint.text = "E Call     TAB Watch Mother     V First person" if life == Life.NESTLING else "A/D Turn   W Forward   S Brake   SPACE Flap   SHIFT Fast   X Dive   Q Skill   F Call   V View"
		if forage_phase == Forage.LOST and life == Life.NESTLING:
			hint.text = "WASD Walk   ·   E Eat a nearby worm"
		if life == Life.KINGFISHER and (diving_underwater or is_instance_valid(fish_target)):
			hint.text = "A/D Steer   X Dive   SPACE Surface   E Strike fish   Q Focus   V View"
		hint.modulate = Color.WHITE
	marker.visible = not activities.gates.is_empty() or (life != Life.NESTLING and not has_fish) or (life == Life.NESTLING and forage_phase == Forage.LOST) or (species == "kingfisher" and is_instance_valid(fish_target)) or is_instance_valid(courtship) or (has_fish and not bloom_track.is_empty()) or family.chicks_ready
	marker.visible = marker.visible or travel.route != 0
	if not marker.visible:
		return
	var point: Vector3 = courtship.position + Vector3.UP * 0.35 if is_instance_valid(courtship) else objective()
	if not activities.gates.is_empty() or travel.route != 0:
		point = objective()
	var screen := get_viewport().get_visible_rect().size
	var projected := camera.unproject_position(point)
	if camera.is_position_behind(point):
		projected = Vector2(screen.x - projected.x, screen.y * 0.84)
	var in_reach := species == "kingfisher" and is_instance_valid(fish_target) and player.position.distance_to(point) < 2.55 and player.position.y <= 1.25
	var is_bloom := not pinned_bloom.is_empty() or life == Life.FLOWER or (has_fish and not bloom_track.is_empty() and not is_instance_valid(fish_target) and not is_instance_valid(courtship))
	var distance := roundi(player.position.distance_to(point))
	marker.text = "E  STRIKE" if in_reach else ("INSPECT BLOOM" if is_bloom and distance < 4 else ("◆  BLOOM  %d m" % distance if is_bloom else "◆  %d m" % distance))
	if travel.route != 0:
		marker.text = "%s  ·  %d m" % [travel.NAMES[travel.neighbor(travel.route)], distance]
	if not activities.gates.is_empty():
		marker.text = "GATE %d / 7   ·   %d m" % [8 - activities.gates.size(), distance]
	marker.modulate = Color("c1ffe5") if in_reach else (Color("ffafd9") if is_bloom else Color.WHITE)
	marker.position = Vector2(clampf(projected.x - marker.size.x / 2.0, 35.0, screen.x - marker.size.x - 35.0), clampf(projected.y - 35, 135.0, screen.y - 100.0))

func show_message(text: String) -> void:
	feedback.text = text
	message_timer = 4.3

func build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var effect := ColorRect.new()
	canvas.add_child(effect)
	effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_fx = ShaderMaterial.new()
	screen_fx.shader = FlightShader
	effect.material = screen_fx
	var overlay := Control.new()
	canvas.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud = overlay
	hud.hide()
	game_hud = FlightHud.new()
	game_hud.game = self
	overlay.add_child(game_hud)
	game_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	overlay.add_child(panel)
	panel.position = Vector2(26, 23)
	panel.custom_minimum_size = Vector2(410, 0)
	panel.add_theme_stylebox_override("panel", box(Color(0.065, 0.143, 0.133, 0.94), Color("496b59"), 13, 19, 12))
	panel.hide()
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	panel.add_child(stack)
	badge = label(stack, "", 13, GOLD)
	mission = label(stack, "", 30, CREAM)
	detail = label(stack, "", 16, MINT)
	flight_readout = label(stack, "", 12, GOLD)
	stamina_bar = ProgressBar.new()
	stamina_bar.custom_minimum_size = Vector2(0, 5)
	stamina_bar.show_percentage = false
	stamina_bar.add_theme_stylebox_override("background", box(Color("31483c"), Color.TRANSPARENT, 3, 0, 0))
	stamina_bar.add_theme_stylebox_override("fill", box(MINT, Color.TRANSPARENT, 3, 0, 0))
	stack.add_child(stamina_bar)
	var controls := PanelContainer.new()
	overlay.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	controls.offset_left = -410
	controls.offset_right = 410
	controls.offset_top = -63
	controls.offset_bottom = -21
	controls.add_theme_stylebox_override("panel", box(Color(0.065, 0.143, 0.133, 0.93), Color("496b59"), 18, 13, 7))
	controls.hide()
	hint = label(controls, "", 15, CREAM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback = label(overlay, "", 23, CREAM)
	feedback.modulate.a = 0.0
	feedback.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	feedback.offset_left = -430
	feedback.offset_right = 430
	feedback.offset_top = -110
	feedback.offset_bottom = -73
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.hide()
	marker = label(overlay, "◆  0 m", 19, GOLD)
	reticle = label(overlay, "+", 25, CREAM)
	reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	reticle.offset_left = -13
	reticle.offset_right = 13
	reticle.offset_top = -16
	reticle.offset_bottom = 16
	reticle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reticle.hide()
	intro = ColorRect.new()
	canvas.add_child(intro)
	intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro.color = Color(0.03, 0.09, 0.10, 0.45)
	var center := CenterContainer.new()
	intro.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", box(Color(0.059, 0.12, 0.106, 0.96), Color("729173"), 20, 42, 31))
	center.add_child(card)
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation", 14)
	card.add_child(title)
	label(title, "FIRST LIFE", 14, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label(title, "Forest Flight", 63, CREAM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label(title, "From a sparrow’s nest to the river.", 22, MINT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sex_picker = OptionButton.new()
	sex_picker.add_item("Female")
	sex_picker.add_item("Male")
	sex_picker.selected = 0
	sex_picker.custom_minimum_size.y = 40
	title.add_child(sex_picker)
	var play := Button.new()
	play.text = "Hatch"
	play.custom_minimum_size.y = 55
	play.add_theme_font_size_override("font_size", 23)
	play.add_theme_color_override("font_color", INK)
	play.add_theme_color_override("font_hover_color", INK)
	play.add_theme_color_override("font_pressed_color", INK)
	play.add_theme_color_override("font_focus_color", INK)
	play.add_theme_stylebox_override("normal", box(GOLD, Color.TRANSPARENT, 9, 18, 8))
	play.add_theme_stylebox_override("hover", box(CREAM, Color.TRANSPARENT, 9, 18, 8))
	play.add_theme_stylebox_override("pressed", box(MINT, Color.TRANSPARENT, 9, 18, 8))
	title.add_child(play)
	play.pressed.connect(begin)
	play.grab_focus()

func box(fill: Color, border: Color, radius: int, gutter_x: int, gutter_y: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0 else 0)
	style.set_corner_radius_all(radius)
	style.content_margin_left = gutter_x
	style.content_margin_right = gutter_x
	style.content_margin_top = gutter_y
	style.content_margin_bottom = gutter_y
	return style

func label(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.add_theme_color_override("font_shadow_color", Color(0.05, 0.09, 0.08, 0.85))
	node.add_theme_constant_override("shadow_offset_x", 1)
	node.add_theme_constant_override("shadow_offset_y", 2)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

func chirp(frequency: float, length: float) -> void:
	const RATE := 22050
	var samples := PackedByteArray()
	var count := roundi(RATE * length)
	samples.resize(count * 2)
	for i in range(count):
		var t := float(i) / RATE
		var progress := t / length
		var envelope := sin(PI * progress) * (1.0 - progress * 0.6)
		var frame := sin(TAU * (frequency * t + 280.0 * t * t)) * envelope
		samples.encode_s16(i * 2, roundi(frame * 6100.0))
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = RATE
	tone.data = samples
	sound.stream = tone
	sound.play()
