extends Control

const IVORY := Color("f9ebbc")
const GOLD := Color("ffd367")
const OUTLINE := Color("a8c38a")
const GREEN := Color("1c3a27")
const PALE := Color("dbe4bf")
const BUTTONS := {
	"camera": Vector3(56, 235, 33), "pause": Vector3(1238, 43, 23),
	"call": Vector3(1223, 258, 34), "skill": Vector3(1223, 339, 34),
	"boost": Vector3(1031, 449, 48), "brake": Vector3(943, 528, 48),
	"dive": Vector3(1001, 622, 49), "flap": Vector3(1149, 552, 93),
}
const JOY := Vector2(154, 548)
const MAP := Vector2(1129, 106)
const SETTINGS_PATH := "user://controls.cfg"
const CONTROL_OPTIONS := ["Auto", "Show", "Hide"]
const RESUME_RECT := Rect2(491, 414, 298, 46)
const GUIDE_RECT := Rect2(491, 470, 298, 41)
const DIALOG_CLOSE := Rect2(869, 147, 46, 40)
const CONFIRM_RECT := Rect2(648, 502, 244, 49)
const CANCEL_RECT := Rect2(388, 502, 244, 49)
const WORLD_MAP_RECT := Rect2(252, 106, 776, 482)
const MAP_CLOSE := Rect2(995, 50, 46, 40)
const WEST := Rect2(252, 596, 365, 43)
const EAST := Rect2(663, 596, 365, 43)
const SPECIES_COLUMNS := 6
const WORLD_EXTENT := 1280.0
const BLOOM_INK := Color("ffa9e8")
const SPECIES_HINTS := {
	"sparrow": "Quick turns and light wingbeats",
	"kingfisher": "Dive underwater and find fish",
	"thrush": "Glide low and turn quickly",
	"woodpecker": "Grip nearby branches",
	"jay": "Quick banks between trees",
	"finch": "Light, rapid wingbeats",
	"swallow": "Fast flight on narrow wings",
	"raven": "Long glides on broad wings",
	"goshawk": "Chase birds through woodland",
	"owl": "Hunt in the dark",
	"falcon": "Dive into a fast pursuit",
	"eagle": "Soar above prey and strike",
	"swift": "Tight turns at high speed",
	"dove": "Gentle flight and steady climbs",
	"magpie": "A long tail for sharp turns",
	"oriole": "Short bursts between trees",
	"kestrel": "Watch for prey from above",
	"harrier": "Hunt low over open ground",
}

enum ControlMode { AUTO, SHOW, HIDE }

var game: Node3D
var joystick := Vector2.ZERO
var actions := {}
var pointers := {}
var control_mode := ControlMode.AUTO
var joystick_pointer := -2
var cached_boxes := {}
var font := ThemeDB.fallback_font
var art_scale := Vector2.ONE
var relief_cache := {}
var refresh_left := 0.0
var dialog := ""
var paused_before_dialog := false
var selected_species := 0
var selected_sex := "Female"
var offered_bloom := ""
var tutorial_hatch := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		control_mode = clampi(int(config.get_value("controls", "touch_overlay", ControlMode.AUTO)), ControlMode.AUTO, ControlMode.HIDE) as ControlMode

func shows_touch_controls() -> bool:
	return control_mode == ControlMode.SHOW or (control_mode == ControlMode.AUTO and OS.has_feature("mobile"))

func set_control_mode(value: ControlMode) -> void:
	control_mode = value
	clear_pointers()
	var config := ConfigFile.new()
	config.set_value("controls", "touch_overlay", control_mode)
	config.save(SETTINGS_PATH)

func clear_pointers() -> void:
	actions.clear()
	pointers.clear()
	joystick = Vector2.ZERO
	joystick_pointer = -2

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		clear_pointers()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(game):
		if game.started:
			back()
		else:
			get_tree().quit()

func _process(_delta: float) -> void:
	if is_instance_valid(game) and game.started:
		art_scale = get_viewport_rect().size / Vector2(1280, 720)
		refresh_left -= _delta
		if refresh_left <= 0.0 or not dialog.is_empty():
			refresh_left = 1.0 / 30.0
			queue_redraw()

func _input(event: InputEvent) -> void:
	if not is_instance_valid(game) or not game.started:
		return
	if game.travel.busy:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if handle_key(event.physical_keycode):
			get_viewport().set_input_as_handled()
			return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pointer(-1, event.position / art_scale, event.pressed)
	elif event is InputEventScreenTouch:
		pointer(event.index, event.position / art_scale, event.pressed and not event.canceled)
	elif event is InputEventMouseMotion and pointers.get(-1, "") == "joy":
		move_joystick(event.position / art_scale)
	elif event is InputEventScreenDrag:
		match pointers.get(event.index, ""):
			"joy": move_joystick(event.position / art_scale)
			"look": game.pan_camera(event.relative / art_scale)

func pointer(id: int, at: Vector2, pressed: bool) -> void:
	if not pressed:
		var released: String = pointers.get(id, "")
		if released == "joy":
			joystick = Vector2.ZERO
			joystick_pointer = -2
		pointers.erase(id)
		if actions.has(released) and not released in pointers.values():
			actions.erase(released)
		return
	if game.respawn_timer > 0:
		return
	if not dialog.is_empty():
		press_dialog(at)
		return
	if get_tree().paused:
		for i in range(CONTROL_OPTIONS.size()):
			if setting_option(i).has_point(at):
				set_control_mode(i as ControlMode)
				return
		if GUIDE_RECT.has_point(at):
			open_dialog("controls")
			return
		if (shows_touch_controls() and at.distance_to(Vector2(1238, 43)) < 31.0) or RESUME_RECT.has_point(at):
			pause_game()
		return
	if game.life != 0 and Rect2(20, 350, 200, 42).has_point(at):
		game.family.craft.act()
		return
	if game.life != 0 and Rect2(20, 263, 200, 46).has_point(at):
		game.activities.toggle_course()
		return
	if at.distance_to(MAP) <= 87.0:
		open_dialog("map")
		return
	if not shows_touch_controls():
		return
	if at.distance_to(JOY) <= 120.0:
		if joystick_pointer != -2:
			return
		joystick_pointer = id
		pointers[id] = "joy"
		move_joystick(at)
		return
	for key in BUTTONS:
		var layout: Vector3 = BUTTONS[key]
		if at.distance_to(Vector2(layout.x, layout.y)) > layout.z:
			continue
		match key:
			"camera": game.toggle_view()
			"pause": pause_game()
			"call":
				if game.life == 0:
					game.interact_from_hud()
				else:
					game.bird_call()
			"skill": game.use_species_skill()
			_:
				pointers[id] = key
				actions[key] = true
		return
	if not game.carried_food.is_empty():
		for i in range(3):
			if Rect2(478 + i * 112, 585, 105, 37).has_point(at):
				game.choose_food_action(i)
				return
	if Rect2(472, 636, 334, 57).has_point(at):
		game.interact_from_hud()
	elif id >= 0 and Rect2(412, 92, 560, 512).has_point(at):
		pointers[id] = "look"

func move_joystick(point: Vector2) -> void:
	joystick = ((point - JOY) / 76.0).limit_length()
	if joystick.length() < 0.12:
		joystick = Vector2.ZERO

func pause_game() -> void:
	get_tree().paused = not get_tree().paused
	clear_pointers()

func back() -> void:
	if game.travel.busy:
		return
	if dialog == "travel":
		game.travel.stay()
		return
	if dialog.is_empty():
		pause_game()
	else:
		close_dialog()

func handle_key(key: Key) -> bool:
	if dialog == "map" and key in [KEY_LEFT, KEY_RIGHT]:
		track_route(-1 if key == KEY_LEFT else 1)
		return true
	if dialog == "travel" and key in [KEY_ENTER, KEY_KP_ENTER]:
		game.travel.depart()
		return true
	if key == KEY_T and dialog.is_empty() and not get_tree().paused:
		game.activities.toggle_course()
		return true
	if key == KEY_ESCAPE:
		back()
		return true
	if key == KEY_M and dialog in ["", "map"]:
		if dialog == "map":
			close_dialog()
		elif game.respawn_timer <= 0.0:
			open_dialog("map")
		return true
	if key == KEY_F1 and dialog in ["", "controls"]:
		if dialog == "controls":
			close_dialog()
		elif game.respawn_timer <= 0.0:
			open_dialog("controls")
		return true
	if dialog == "generation":
		match key:
			KEY_LEFT: selected_species = posmod(selected_species - 1, game.unlocked_species.size())
			KEY_RIGHT: selected_species = posmod(selected_species + 1, game.unlocked_species.size())
			KEY_UP, KEY_DOWN:
				var count: int = game.unlocked_species.size()
				var column := selected_species % SPECIES_COLUMNS
				var rows := ceili(float(count - column) / SPECIES_COLUMNS)
				var row := floori(float(selected_species) / SPECIES_COLUMNS)
				selected_species = column + SPECIES_COLUMNS * posmod(row + (1 if key == KEY_DOWN else -1), rows)
			KEY_TAB: selected_sex = "Male" if selected_sex == "Female" else "Female"
			KEY_ENTER, KEY_KP_ENTER: confirm_generation()
		return true
	if dialog == "bloom" and key in [KEY_ENTER, KEY_KP_ENTER]:
		confirm_bloom()
		return true
	return not dialog.is_empty()

func open_dialog(kind: String) -> void:
	game.marker.hide()
	if dialog.is_empty():
		paused_before_dialog = get_tree().paused
	dialog = kind
	get_tree().paused = true
	clear_pointers()

func close_dialog() -> void:
	dialog = ""
	get_tree().paused = paused_before_dialog
	clear_pointers()

func open_generations() -> void:
	if game.unlocked_species.is_empty():
		return
	selected_species = maxi(0, game.unlocked_species.find(game.species))
	selected_sex = game.player_sex
	tutorial_hatch = false
	open_dialog("generation")

func open_first_hatch() -> void:
	open_generations()
	tutorial_hatch = true

func open_bloom(kind: String) -> void:
	offered_bloom = kind
	open_dialog("bloom")

func track_route(side: int) -> void:
	close_dialog()
	game.travel.select_route(side)

func press_dialog(at: Vector2) -> void:
	if dialog == "travel":
		if CONFIRM_RECT.has_point(at):
			game.travel.depart()
		elif CANCEL_RECT.has_point(at) or DIALOG_CLOSE.has_point(at):
			game.travel.stay()
		return
	if dialog == "map":
		if WEST.has_point(at) or EAST.has_point(at):
			track_route(-1 if WEST.has_point(at) else 1)
			return
		if MAP_CLOSE.has_point(at):
			close_dialog()
			return
		for marker: Dictionary in game.bloom_markers():
			if marker.unlocked or marker.kind == "kingfisher":
				continue
			var point := map_projection(marker.position)
			var label_at := bloom_label_position(marker.kind, point)
			if at.distance_to(point) < 17.0 or Rect2(label_at - Vector2(44, 17), Vector2(88, 24)).has_point(at):
				game.pinned_bloom = "" if game.pinned_bloom == marker.kind else marker.kind
				game.travel.route = 0
				return
		return
	var close := MAP_CLOSE if dialog == "generation" else DIALOG_CLOSE
	if close.has_point(at) or (dialog in ["generation", "bloom"] and CANCEL_RECT.has_point(at)):
		close_dialog()
		return
	if dialog == "generation":
		for i in range(game.unlocked_species.size()):
			if species_option(i).has_point(at):
				selected_species = i
		for i in range(2):
			if sex_option(i).has_point(at):
				selected_sex = ["Female", "Male"][i]
		if CONFIRM_RECT.has_point(at):
			confirm_generation()
	elif dialog == "bloom" and CONFIRM_RECT.has_point(at):
		confirm_bloom()

func confirm_generation() -> void:
	var choice: String = game.unlocked_species[selected_species]
	close_dialog()
	if tutorial_hatch:
		game.first_hatch_choice(choice, selected_sex)
	else:
		game.start_generation(choice, selected_sex)

func confirm_bloom() -> void:
	var choice := offered_bloom
	close_dialog()
	game.accept_bloom(choice)

func species_option(index: int) -> Rect2:
	var row := floori(float(index) / SPECIES_COLUMNS)
	var column := index % SPECIES_COLUMNS
	var row_count := mini(SPECIES_COLUMNS, game.unlocked_species.size() - row * SPECIES_COLUMNS)
	var origin := 640.0 - row_count * 65 + 4.0
	return Rect2(origin + column * 130, 230 + row * 64, 122, 55)

func sex_option(index: int) -> Rect2:
	return Rect2(492 + index * 156, 434, 140, 44)

func setting_option(index: int) -> Rect2:
	return Rect2(491 + index * 102, 350, 94, 38)

func _draw() -> void:
	if not is_instance_valid(game) or not game.started:
		return
	draw_set_transform(Vector2.ZERO, 0.0, art_scale)
	if game.travel.busy:
		draw_rect(Rect2(0,0,1280,720), Color("132d2b"))
		for i in range(7):
			var x := 640.0 + (i - 3) * 55.0
			wing(Vector2(x, 255 + abs(i - 3) * 19), 0.55, GOLD if i == 3 else PALE)
		words(game.travel.stage, Vector2(640, 393), 35, IVORY, true)
		words("M I G R A T I O N", Vector2(640, 437), 17, GOLD, true)
		return
	draw_status()
	draw_compass()
	draw_map()
	draw_danger_alert()
	if game.life != 0 and game.respawn_timer <= 0:
		var trial: Node3D = game.activities
		panel(Rect2(20, 263, 200, 46), 14)
		var label := "Time trial   ·   T" if not shows_touch_controls() else "Start time trial"
		if not trial.gates.is_empty():
			label = "Stop   ·   %.1fs left" % (60.0 - trial.clock)
		words(label, Vector2(120, 292), 16, IVORY, true)
		var note := "Sightings  %d" % trial.sightings.size()
		if trial.focus > 0.0:
			note = "Spotting  %d%%" % roundi(trial.focus / 1.1 * 100)
		panel(Rect2(20, 313, 200, 32), 12)
		words(note + "   ·   Wind %d" % roundi(game.weather.wind.length()), Vector2(120, 334), 13, PALE, true)
		panel(Rect2(20, 350, 200, 42), 14)
		words(("" if shows_touch_controls() else "N · ") + game.family.craft.label(), Vector2(120, 376), 13, GOLD, true)
	if game.is_raptor() and game.respawn_timer <= 0.0:
		draw_hunt_target()
	if shows_touch_controls():
		draw_joystick()
		for key in BUTTONS:
			var layout: Vector3 = BUTTONS[key]
			var center := Vector2(layout.x, layout.y)
			disc(center, layout.z, key == "flap", actions.has(key))
			draw_button_art(key, center)
	draw_prompt()
	if not dialog.is_empty():
		draw_dialog()
	elif get_tree().paused:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.07, 0.035, 0.58))
		panel(Rect2(468, 244, 344, 286), 20)
		words("The Milky Way panorama © ESO/S. Brunier  ·  CC BY 4.0  ·  Original and modified", Vector2(640, 572), 14, IVORY, true)
		words("Paused", Vector2(640, 299), 34, IVORY, true)
		words("On-screen controls", Vector2(640, 335), 17, IVORY, true)
		for i in range(CONTROL_OPTIONS.size()):
			var option := setting_option(i)
			panel(option, 9, Color("4b653e") if i == control_mode else Color("253e2b"), GOLD if i == control_mode else OUTLINE)
			words(CONTROL_OPTIONS[i], option.get_center() + Vector2(0, 6), 16, IVORY, true)
		panel(RESUME_RECT, 10)
		words("Resume", RESUME_RECT.get_center() + Vector2(0, 7), 22, GOLD, true)
		panel(GUIDE_RECT, 10)
		words("Controls", GUIDE_RECT.get_center() + Vector2(0, 6), 17, IVORY, true)
	elif game.respawn_timer > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.17, 0.07, 0.055, 0.62))
		panel(Rect2(450, 294, 380, 118), 20, Color("422d26f5"), Color("ca9277"))
		var cause := "You starved" if game.hunger <= 0.0 else "Taken by a %s" % game.last_threat
		words(cause, Vector2(640, 341), 30, IVORY, true)
		words("Returning to your nest…", Vector2(640, 381), 19, GOLD, true)

func draw_dialog() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("101b14cf"))
	var wide := dialog in ["generation", "map"]
	var box := Rect2(229, 35, 822, 650) if wide else Rect2(360, 131, 560, 451)
	var close := MAP_CLOSE if wide else DIALOG_CLOSE
	panel(box, 20, Color("203d2bf7"))
	panel(close, 9)
	words("×", close.get_center() + Vector2(0, 8), 26, IVORY, true)
	match dialog:
		"travel":
			var destination: int = game.travel.neighbor(game.travel.crossing)
			words("Cross into " + game.travel.NAMES[destination] + "?", Vector2(640,218), 27, IVORY, true)
			words(game.travel.DESCRIPTION[destination], Vector2(640,259), 18, GOLD, true)
			wing(Vector2(640,315), 0.86, PALE)
			words("Your mate travels with you. Nests stay here.", Vector2(640,391), 18, IVORY, true)
			words("Wildlife keeps living while you are away.", Vector2(640,423), 16, PALE, true)
			words("Return through the opposite border.", Vector2(640,451), 16, PALE, true)
			option_button(CANCEL_RECT, "Stay", false)
			option_button(CONFIRM_RECT, "Migrate", true)
		"generation": draw_generation_dialog()
		"bloom": draw_bloom_dialog()
		"controls": draw_control_guide()
		"map": draw_world_map()

func draw_generation_dialog() -> void:
	words("Choose your hatchling" if tutorial_hatch else "Next generation", Vector2(640, 124), 32, IVORY, true)
	words(SPECIES_HINTS.get(game.unlocked_species[selected_species], ""), Vector2(640, 175), 21, GOLD, true)
	for i in range(game.unlocked_species.size()):
		var kind: String = game.unlocked_species[i]
		var rect := species_option(i)
		var active := i == selected_species
		option_button(rect, kind.capitalize(), active)
	for i in range(2):
		var label: String = ["Female", "Male"][i]
		option_button(sex_option(i), label, selected_sex == label)
	option_button(CANCEL_RECT, "Stay in this life", false)
	option_button(CONFIRM_RECT, "Hatch", true)
	words("Tap a species or use the arrow keys. Press Tab to change sex.", Vector2(640, 623), 16, PALE, true)

func draw_bloom_dialog() -> void:
	words("%s bloom" % offered_bloom.capitalize(), Vector2(640, 201), 30, IVORY, true)
	star(Vector2(640, 287), 31)
	words(SPECIES_HINTS.get(offered_bloom, ""), Vector2(640, 372), 21, GOLD, true)
	words("Accept to unlock this species for a future hatchling.", Vector2(640, 411), 17, PALE, true)
	option_button(CANCEL_RECT, "Not now", false)
	option_button(CONFIRM_RECT, "Accept species", true)

func option_button(rect: Rect2, label: String, active: bool, vertical := 5) -> void:
	panel(rect, 9, Color("4b653e") if active else Color("253e2b"), GOLD if active else OUTLINE)
	words(label, rect.get_center() + Vector2(0, vertical), 17, IVORY, true)

func draw_control_guide() -> void:
	words("Controls", Vector2(640, 183), 29, IVORY, true)
	var keyboard := ["W / A / S / D    Steer / brake to perch", "Space    Flap or surface", "Shift / X    Boost / dive", "Q    Species ability", "E / F    Interact / call", "G / B / J    Swallow / drop / feed", "V / C    View / recenter", "M    World map", "P    Leave a dropping after eating"]
	var touch := ["Left stick / Brake    Steer / perch", "Flap button    Flap or surface", "Boost / Dive    Change speed", "Star button    Species ability", "Bottom prompt / bird    Interact / call", "Food buttons    Swallow / drop / feed", "Camera / drag view    Switch / pan", "Minimap    World map", "Pause    Settings and controls"]
	words("Keyboard", Vector2(392, 232), 18, GOLD)
	words("Touch", Vector2(650, 232), 18, GOLD)
	for i in range(keyboard.size()):
		words(keyboard[i], Vector2(392, 263 + i * 29), 13, IVORY)
		words(touch[i], Vector2(650, 263 + i * 29), 13, IVORY)
	words("N / Nest    Choose a branch, gather, build or guard.    E / Interact    Raid or steal.", Vector2(640, 551), 14, PALE, true)

func map_projection(at: Vector3) -> Vector2:
	return WORLD_MAP_RECT.get_center() + Vector2(at.x / WORLD_EXTENT * WORLD_MAP_RECT.size.x, at.z / WORLD_EXTENT * WORLD_MAP_RECT.size.y)

# Cache one relief map per region instead of drawing hundreds of random
# circles every frame. Both map views use actual sampled terrain heights.
func relief() -> Texture2D:
	var region: int = game.travel.index
	if relief_cache.has(region):
		return relief_cache[region]
	const RES := 192
	const WIDTH := WORLD_EXTENT + 160.0
	var image := Image.create(RES, RES, false, Image.FORMAT_RGB8)
	var low: Color = [Color("396443"), Color("315448"), Color("8b7639")][region]
	var high: Color = [Color("799453"), Color("aab6c0"), Color("cfac58")][region]
	for y in range(RES):
		var z := ((y + 0.5) / RES - 0.5) * WIDTH
		var prev := 0.0
		for x in range(RES):
			var wx := ((x + 0.5) / RES - 0.5) * WIDTH
			var h: float = game.world.terrain.height_at(wx, z)
			var col := low.lerp(high, smoothstep(0.0, 55.0 if region == 1 else 15.0, h))
			var light := clampf((h-prev)*0.044, -0.22, 0.22)
			prev = h
			col = col.lightened(light) if light > 0 else col.darkened(-light)
			image.set_pixel(x,y,col.darkened(0.17))
	var texture := ImageTexture.create_from_image(image)
	relief_cache[region] = texture
	return texture

func draw_world_map() -> void:
	words(game.travel.NAMES[game.travel.index], Vector2(640, 81), 27, IVORY, true)
	var texture := relief()
	var pad := texture.get_width() * 80.0 / (WORLD_EXTENT + 160.0)
	draw_texture_rect_region(texture, WORLD_MAP_RECT, Rect2(Vector2.ONE * pad, texture.get_size() - Vector2.ONE * pad * 2.0))
	for pond in game.world.PONDS:
		var center := map_projection(Vector3(pond.x,0,pond.y))
		draw_circle(center, pond.z * WORLD_MAP_RECT.size.y / WORLD_EXTENT, Color("74bcb4"))
	var refuge := map_projection(game.species_nest())
	draw_circle(refuge, 6.0, GOLD, false, 2.0)
	for i in range(1, 8):
		var x := WORLD_MAP_RECT.position.x + WORLD_MAP_RECT.size.x * i / 8.0
		var y := WORLD_MAP_RECT.position.y + WORLD_MAP_RECT.size.y * i / 8.0
		line(Vector2(x, WORLD_MAP_RECT.position.y), Vector2(x, WORLD_MAP_RECT.end.y), Color("6f935e"), 1.0)
		line(Vector2(WORLD_MAP_RECT.position.x, y), Vector2(WORLD_MAP_RECT.end.x, y), Color("6f935e"), 1.0)
	var last := Vector2.INF
	for i in range(81):
		var z := -WORLD_EXTENT * 0.5 + WORLD_EXTENT * i / 80.0
		var point := map_projection(Vector3(game.world.river_center(z), 0, z))
		if last.is_finite():
			line(last, point, Color("7ac3be"), 3.5)
		last = point
	for marker: Dictionary in game.bloom_markers():
		var point := map_projection(marker.position)
		draw_bloom_marker(point, marker.unlocked, 8.0)
		var label: String = marker.kind.capitalize()
		var label_at := bloom_label_position(marker.kind, point)
		var tracking: bool = game.pinned_bloom == marker.kind
		if tracking:
			draw_circle(point, 13, GOLD, false, 2.0, true)
		words(label, label_at, 16, GOLD if tracking else (PALE if marker.unlocked else IVORY), true)
	var player := map_projection(game.player.position)
	if game.family.home.is_finite():
		var home := map_projection(game.family.home)
		draw_circle(home, 8.0, GOLD, false, 3.0)
		words("Nest", home + Vector2(0,-12), 14, GOLD, true)
	if has_mate():
		var mate := map_projection(game.mate.position)
		draw_mate_marker(mate, player, 22.0)
		var distance: float = game.player.position.distance_to(game.mate.position)
		draw_heart(Vector2(275, 72))
		words("Mate  %d m" % roundi(distance), Vector2(294, 78), 17, IVORY)
	draw_circle(player, 5.5, IVORY, true, -1.0, true)
	draw_circle(player, 8.0, Color("342d1f"), false, 2.0, true)
	for side in [-1,1]:
		var rect := WEST if side == -1 else EAST
		var route: String = game.travel.NAMES[game.travel.neighbor(side)]
		var arrow := "←  West   ·   " if side < 0 else "East  →   ·   "
		option_button(rect, arrow + route, game.travel.route == side)
	var instruction := "Choose a route or a pink flower to track. Fly to the border to migrate."
	if not game.travel.unlocked():
		instruction = "Routes open after the riverside hatch. Tap a flower to track it."
	elif game.travel.route != 0:
		instruction = "Fly 3 m above ground at the border. Select the same route to cancel."
	if not game.pinned_bloom.is_empty():
		instruction = "Tracking %s in place of your mission. Tap it again to stop tracking." % game.pinned_bloom.capitalize()
	words(instruction, Vector2(640, 666), 16, GOLD, true)

func bloom_label_position(kind: String, point: Vector2) -> Vector2:
	if game.travel.index == 1:
		match kind:
			"goshawk": return point + Vector2(68, -12)
			"woodpecker": return point + Vector2(0, 25)
			"kingfisher": return point + Vector2(-65, 0)
			"jay": return point + Vector2(0, -16)
	elif game.travel.index == 2 and kind == "goshawk":
		return point + Vector2(-50, 23)
	match kind:
		"goshawk": return point + Vector2(58, 6)
		"kingfisher": return point + Vector2(-22, -18)
		"jay", "finch": return point + Vector2(0, 28)
		_: return point + Vector2(0, -16)

func draw_hunt_target() -> void:
	var prey: Node3D = game.hunt_target
	if not is_instance_valid(prey) or not prey.is_visible_in_tree() or game.camera.is_position_behind(prey.global_position):
		return
	var point: Vector2 = game.camera.unproject_position(prey.global_position) / art_scale
	if not Rect2(26, 70, 1228, 538).has_point(point):
		return
	var ready: bool = game.can_strike()
	var color := Color("ffd367") if ready else Color("e6ffee")
	var radius := 19.0 if ready else 14.0
	for i in range(4):
		var angle := i * PI * 0.5
		draw_arc(point, radius, angle - 0.45, angle + 0.45, 8, Color("182b26"), 5.0, true)
		draw_arc(point, radius, angle - 0.45, angle + 0.45, 8, color, 2.3, true)
	var distance: float = game.player.position.distance_to(prey.global_position)
	var prey_name := preload("res://diet.gd").kind(prey).capitalize()
	words(prey_name + (" · STRIKE" if ready else " · %d m" % ceili(distance)), point - Vector2(0, radius + 5), 15, color, true)

func draw_bloom_marker(at: Vector2, unlocked: bool, size: float) -> void:
	if unlocked:
		draw_circle(at, size, Color("25362f"), true, -1, true)
		draw_circle(at, size - 1.25, Color("ecd2e8"), false, 2.2, true)
	else:
		diamond(at, size + 1.5, Color("3e233d"))
		diamond(at, size, BLOOM_INK)

func draw_danger_alert() -> void:
	var pursuit = game.wildlife.player_pursuit
	if (game.predator_near.is_empty() and pursuit == null) or game.respawn_timer > 0.0:
		return
	var text := "%s nearby" % game.predator_near.capitalize()
	if pursuit != null:
		var name_text: String = game.wildlife.threat_name.capitalize()
		text = name_text + " stalking · Find cover"
		if pursuit.mode == game.wildlife.HuntMode.CHASE:
			text = name_text + (" · Flap up now!" if pursuit.ground_attack else " · Bank or dive now!")
	var box := Rect2(526, 74, 332, 37)
	panel(box, 13, Color("4c2a24f3"), Color("e9a48a"))
	words(text, box.get_center() + Vector2(0, 6), 19, Color("ffe4c9"), true)

func draw_status() -> void:
	panel(Rect2(19, 17, 402, 112), 15)
	wing(Vector2(50, 40), 0.25, GOLD)
	words(game.badge.text.replace("  /  ", "  ·  "), Vector2(72, 41), 14, GOLD)
	words(game.mission.text, Vector2(38, 82), 32, IVORY)
	var detail: String = game.detail.text
	if game.life == 1:
		detail = "Fly through the gold rings"
		panel(Rect2(258, 93, 62, 24), 12, Color("3e553bc9"))
		words("%d/3" % game.ring_index, Vector2(289, 111), 16, GOLD, true)
		for i in range(3):
			var dot := Vector2(339 + i * 25, 105)
			var done: bool = i < game.ring_index
			draw_circle(dot, 8, GOLD, done, -1.0 if done else 1.9, true)
	elif detail.length() > 48:
		detail = detail.substr(0, 45) + "…"
	words(detail, Vector2(39, 111), 17 if game.life == 1 else 14, IVORY)
	panel(Rect2(19, 136, 402, 44), 15)
	var energy: float = game.stamina * 100.0
	var food: float = game.hunger * 100.0
	var water: float = game.hydration * 100.0
	bolt(Vector2(44, 157), 0.72)
	words("Energy %d%%" % roundi(energy), Vector2(59, 156), 14, IVORY)
	bar(Vector2(59, 165), 97.0, energy)
	draw_circle(Vector2(183, 158), 7.0, GOLD, true, -1, true)
	line(Vector2(182, 151), Vector2(186, 148), GOLD, 2.0)
	var food_color := Color("ffab92") if food <= 32.0 else IVORY
	var food_label := "Food %d%%" % roundi(food)
	if game.empty_food_time >= game.STARVATION_WARNING:
		food_label = "Starving"
	elif game.empty_food_time > 0.0:
		food_label = "No food"
	words(food_label, Vector2(195, 156), 14, food_color)
	bar(Vector2(195, 165), 83.0, food, Color("fa9879") if food <= 32.0 else GOLD)
	line(Vector2(291, 147), Vector2(291, 171), Color("93b078"), 1.0)
	poly([Vector2(308, 165), Vector2(319, 151), Vector2(329, 165)], IVORY, 2.2)
	words("Alt %.1f m" % game.player.position.y, Vector2(336, 165), 14, IVORY)
	if water < 93.0 or game.wetness > 0.16 or game.water_danger > 0.16:
		panel(Rect2(107, 201, 180, 32), 12)
		var status := "Water %d%%" % roundi(water)
		if game.wetness > 0.16:
			status += "  ·  Wet %d%%" % roundi(game.wetness * 100.0)
		words(status, Vector2(197, 222), 13, Color("c4e7db"), true)
	if game.empty_food_time > 0.0 or game.health < 99.5 or game.regional_danger > 0.19 or game.danger > 0.19:
		var status := "Health %d%%" % roundi(game.health)
		if game.empty_food_time > 0.0 and game.empty_food_time < game.STARVATION_WARNING:
			status = "Health loss in %ds" % ceili(game.STARVATION_WARNING - game.empty_food_time)
		panel(Rect2(302, 201, 119, 32), 12, Color("452e27ed"), Color("c79072"))
		words(status, Vector2(362, 222), 13, Color("ffd2b3"), true)

func draw_compass() -> void:
	var at := Vector2(692, 38)
	line(Vector2(500, 38), Vector2(883, 38), Color("c1dbac8c"), 1.3)
	var heading := atan2(game.camera_heading.x, -game.camera_heading.z)
	var tick := deg_to_rad(15.0)
	for step in range(-24, 49):
		var position := at.x + (step * tick - heading) * 184.0
		if position < 511.0 or position > 873.0:
			continue
		var long_tick := posmod(step, 6) == 0
		line(Vector2(position, 33 if long_tick else 34), Vector2(position, 43 if long_tick else 41), PALE, 1.5)
		if long_tick:
			words(["N", "E", "S", "W"][posmod(floori(step / 6.0), 4)], Vector2(position, 29), 18, IVORY, true)
	var goal: Vector3 = game.objective()
	var to: Vector3 = goal - game.player.position
	var relative := wrapf(atan2(to.x, -to.z) - heading, -PI, PI)
	diamond(Vector2(clampf(at.x + relative * 184.0, 507.0, 880.0), 38), 7.4, GOLD)
	var region: String = game.habitat_name()
	if not region.is_empty():
		words(region, Vector2(692, 64), 14, PALE, true)

func draw_map() -> void:
	disc(MAP, 87, false, false)
	draw_circle(MAP, 83.7, Color("2f603f"), true, -1, true)
	var player: Vector3 = game.player.position
	var map_scale := 1.28
	var edge := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in range(36):
		var offset := Vector2.from_angle(TAU*i/36.0) * 83.7
		edge.append(MAP + offset)
		uv.append(Vector2(0.5,0.5) + (Vector2(player.x,player.z) + offset/map_scale) / (WORLD_EXTENT+160.0))
	draw_colored_polygon(edge, Color.WHITE, uv, relief())
	var previous := Vector2.INF
	for i in range(-38, 39):
		var z := player.z + i * 2.1
		var river_x: float = game.world.river_center(z)
		var point := MAP + Vector2(river_x - player.x, z - player.z) * map_scale
		if point.distance_to(MAP) < 78.0:
			if previous.is_finite():
				line(previous, point, Color("74bcb4"), 9.5)
			previous = point
		else:
			previous = Vector2.INF
	for pond in game.world.PONDS:
		var center := MAP + Vector2(pond.x - player.x, pond.y - player.z) * map_scale
		if center.distance_to(MAP) > 87.0 + pond.z * map_scale:
			continue
		for i in range(1, 7):
			var ring: float = pond.z * map_scale * i / 6.0
			for segment in range(30):
				var point: Vector2 = center + Vector2.from_angle(TAU * segment / 30.0) * ring
				if point.distance_to(MAP) < 77:
					draw_circle(point, maxf(2.3, ring * 0.115), Color("6fb6ae"), true, -1, true)
	var goal: Vector3 = game.objective()
	var dot := MAP + Vector2(goal.x - player.x, goal.z - player.z).limit_length(55.0) * map_scale
	diamond(dot, 7.0, GOLD)
	for marker: Dictionary in game.bloom_markers():
		var bloom: Vector3 = marker.position
		var offset := Vector2(bloom.x - player.x, bloom.z - player.z)
		if offset.length() <= 62.0:
			draw_bloom_marker(MAP + offset * map_scale, marker.unlocked, 5.7)
	var direction := Vector2(game.facing.x, game.facing.z).normalized()
	var tangent := direction.orthogonal()
	draw_colored_polygon(PackedVector2Array([MAP + direction * 14, MAP - direction * 10 + tangent * 10, MAP - direction * 5, MAP - direction * 10 - tangent * 10]), IVORY)
	draw_arc(MAP, 87, 0, TAU, 72, Color("e6edc8"), 2.0, true)

	if game.family.home.is_finite():
		var home: Vector3 = game.family.home - player
		var pin := MAP + Vector2(home.x,home.z).limit_length(70.0 / map_scale) * map_scale
		draw_circle(pin, 6.0, GOLD, false, 2.5)
	if has_mate():
		var offset: Vector3 = game.mate.position - player
		var point := MAP + (Vector2(offset.x, offset.z) * map_scale).limit_length(73.0)
		draw_mate_marker(point, MAP, 25.0)

func has_mate() -> bool:
	return is_instance_valid(game.mate) and not game.mate.is_queued_for_deletion() and game.mate.is_visible_in_tree()

func draw_mate_marker(at: Vector2, origin: Vector2, minimum: float) -> void:
	var offset := at - origin
	if offset.length() < minimum:
		var direction := offset.normalized() if not offset.is_zero_approx() else Vector2.RIGHT
		var display := origin + direction * minimum
		line(at, display, Color("ff918f"), 1.5)
		at = display
	draw_heart(at)

func draw_heart(at: Vector2) -> void:
	var tint := Color("ff918f")
	draw_circle(at, 10.0, Color("492739"), true, -1, true)
	for side in [-1, 1]:
		draw_circle(at + Vector2(side * 3.2, -2.1), 3.8, tint, true, -1, true)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-6.5, 0), at + Vector2(6.5, 0), at + Vector2(0, 6.7)]), tint)

func draw_joystick() -> void:
	disc(JOY, 115, false, not joystick.is_zero_approx())
	draw_circle(JOY, 58.0, Color("5882557a"), true, -1, true)
	draw_circle(JOY, 58.0, Color("a8c38a5e"), false, 1.7, true)
	for axis in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		var tip: Vector2 = JOY + axis * 94.0
		var edge: Vector2 = axis.orthogonal()
		poly([tip - axis * 7.0 + edge * 7.0, tip, tip - axis * 7.0 - edge * 7.0], IVORY, 4.0)
	var knob := JOY + joystick * 56.0
	for i in range(12, 0, -1):
		draw_circle(knob + Vector2(-1, -5) * (1.0 - i / 12.0), 36.2 * i / 12.0, Color("a9a85e").lerp(IVORY, 1.0 - i / 13.0), true, -1.0, true)
	draw_circle(knob, 36.2, Color("f8ecba"), false, 1.8, true)

func draw_button_art(key: String, at: Vector2) -> void:
	match key:
		"flap":
			wing(at + Vector2(0, -19), 0.95, IVORY)
			words("FLAP", at + Vector2(0, 50), 26, GOLD, true)
		"boost", "dive":
			var direction := -1.0 if key == "boost" else 1.0
			for j in range(2):
				var top := at + Vector2(0, -24 + j * 12.0)
				poly([top + Vector2(-13, -direction * 11.0), top, top + Vector2(13, -direction * 11.0)], IVORY, 4.0)
			words(key.to_upper(), at + Vector2(0, 21), 16, IVORY, true)
		"brake":
			var up := at + Vector2(0, -12)
			draw_arc(up, 22, PI * 1.17, PI * 1.83, 24, IVORY, 3.0, true)
			for w in [-19, -8, 8, 19]:
				line(up + Vector2(w, -12 if absi(w) == 19 else -20), up + Vector2(0, 13), IVORY, 1.4)
			words("BRAKE", at + Vector2(0, 25), 16, IVORY, true)
		"pause":
			line(at + Vector2(-5, -7), at + Vector2(-5, 7), IVORY, 4.5)
			line(at + Vector2(5, -7), at + Vector2(5, 7), IVORY, 4.5)
		"camera":
			panel(Rect2(at - Vector2(14, 11), Vector2(28, 21)), 5, IVORY, IVORY)
			draw_circle(at, 7.7, GREEN, true, -1, true)
			draw_circle(at, 3.7, GOLD, true, -1, true)
			draw_arc(at + Vector2(0, 2), 21, 0.15, PI - 0.15, 23, GOLD, 2.0, true)
		"skill":
			star(at + Vector2(2, -7), 13)
			star(at + Vector2(-13, 5), 5)
			words("ABILITY", at + Vector2(0, 22), 10, IVORY, true)
		"call":
			draw_circle(at + Vector2(-4, 3), 9.5, IVORY, true, -1, true)
			draw_circle(at + Vector2(1, -5), 5.4, IVORY, true, -1, true)
			draw_circle(at + Vector2(2, -6), 1.3, GREEN, true, -1, true)
			diamond(at + Vector2(7, -3), 3.2, GOLD)
			for radius in [14.0, 18.0, 22.0]:
				draw_arc(at + Vector2(2, -4), radius, -0.75, 0.75, 16, IVORY, 1.35, true)

func draw_prompt() -> void:
	var touch := shows_touch_controls()
	var line_text := "Hold FLAP to lift off" if touch else "Hold SPACE to lift off"
	if not game.carried_food.is_empty():
		line_text = "Carrying %s" % game.carried_food if touch else "%s · G Swallow · B Drop · J Feed" % game.carried_food.capitalize()
		if touch:
			for i in range(3):
				panel(Rect2(478 + i * 112, 585, 105, 37), 12)
				words(["Swallow", "Drop", "Feed"][i], Vector2(531 + i * 112, 610), 15, IVORY, true)
	elif game.water_danger > 0.19:
		line_text = "Predator near · Reach the bank"
	elif game.danger > 0.20:
		line_text = "Hawk close · Get low"
	elif game.regional_danger > 0.23:
		var predator: String = game.regional_predator.capitalize()
		line_text = "%s close · Take flight" % predator if game.regional_predator in ["fox", "marten"] else "%s close · Break for cover" % predator
	elif game.message_timer > 0.0 and not game.feedback.text.is_empty() and game.life != 1:
		line_text = game.feedback.text
	elif game.life == 0:
		line_text = "Tap to call Mother" if touch else "E Call · Tab Watch Mother"
	elif game.life == 1 and game.player.position.y > 3.3:
		line_text = "Hold FLAP to rise · Release to glide" if touch else "Hold SPACE to rise · Release to glide"
	elif game.is_raptor():
		if game.can_strike():
			line_text = "Tap here to strike" if touch else "E Strike prey"
		else:
			var ability: String = game.ability_name()
			line_text = "Close in on prey · Star for %s" % ability if touch else "Close in on prey · E Strike · Q %s" % ability
	elif game.life == 5:
		line_text = "Dive · Tap here to strike" if touch else "Dive · E Strike fish · Q Focus"
	elif game.life > 1:
		line_text = "Tap here to interact" if touch else "E Interact · F Call · V View"
	var width := clampf(font.get_string_size(line_text).x * 1.22 + 105.0, 334.0, 560.0)
	panel(Rect2(640.0 - width * 0.5, 638, width, 52), 25)
	wing(Vector2(673.0 - width * 0.5, 663), 0.28, IVORY)
	words(line_text, Vector2(653, 671), 20 if line_text.length() < 40 else 16, IVORY, true)

func panel(rect: Rect2, radius: int, fill := Color("203d2be9"), edge := OUTLINE) -> void:
	var id := "%s_%s_%s" % [radius, fill, edge]
	if not cached_boxes.has(id):
		var shape := StyleBoxFlat.new()
		shape.bg_color = fill
		shape.border_color = edge
		shape.set_border_width_all(2)
		shape.set_corner_radius_all(radius)
		shape.shadow_size = 4
		shape.shadow_offset = Vector2(0, 2)
		shape.shadow_color = Color("182b2269")
		cached_boxes[id] = shape
	draw_style_box(cached_boxes[id], rect)

func disc(at: Vector2, radius: float, hero: bool, active: bool) -> void:
	draw_circle(at + Vector2(2, 3), radius + 4, Color("162a225f"), true, -1, true)
	# Layered circles give the controls a soft center without a rectangular texture edge.
	for i in range(9, 0, -1):
		var blend := 1.0 - i / 10.0
		var fill := Color("203d29ed").lerp(Color("4a774dcf"), blend * (1.2 if active else 0.79))
		draw_circle(at - Vector2(0, blend * radius * 0.11), radius * i / 9.0, fill, true, -1, true)
	if hero:
		draw_circle(at, radius + 4, Color("e9c25a54"), false, 5, true)
	draw_circle(at, radius, GOLD if hero else OUTLINE, false, 3.4 if hero else 2.1, true)
	draw_arc(at, radius - 3.2, PI * 1.12, PI * 1.76, 24, Color("e8f1c9a6"), 1.25, true)

func words(value: String, at: Vector2, font_size: int, color: Color, center := false) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := at - Vector2(width * 0.5 if center else 0.0, 0.0)
	draw_string(font, origin + Vector2(0, 2), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("13251bd0"))
	draw_string(font, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func bar(at: Vector2, width: float, value: float, fill := GOLD) -> void:
	line(at, at + Vector2(width, 0), Color("53664a"), 5.8)
	line(at, at + Vector2(width * value / 100.0, 0), fill, 5.3)
	line(at - Vector2(0, 1.1), at + Vector2(width * value / 100.0, -1.1), IVORY, 1.1)

func wing(at: Vector2, size_factor: float, tint: Color) -> void:
	var points := [Vector2(-58, 35), Vector2(-48, 18), Vector2(-34, -9), Vector2(-14, -23), Vector2(26, -31), Vector2(53, -46), Vector2(52, -31), Vector2(40, -18), Vector2(12, -8), Vector2(43, -17), Vector2(37, -3), Vector2(26, 3), Vector2(4, 8), Vector2(26, 4), Vector2(14, 17), Vector2(-6, 19), Vector2(1, 25), Vector2(-10, 31), Vector2(-30, 25), Vector2(-44, 34)]
	var shape := PackedVector2Array()
	for point in points:
		shape.append(at + point * size_factor)
	draw_colored_polygon(shape, tint)
	line(at + Vector2(-37, 20) * size_factor, at + Vector2(18, -19) * size_factor, Color("d7ab5a"), maxf(1.0, 2.4 * size_factor))

func diamond(at: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0), at + Vector2(0, radius), at + Vector2(-radius, 0)]), color)

func star(at: Vector2, radius: float) -> void:
	var shape := PackedVector2Array()
	for i in range(8):
		shape.append(at + Vector2.from_angle(i * PI / 4.0) * (radius if i % 2 == 0 else radius * 0.31))
	draw_colored_polygon(shape, GOLD)

func bolt(at: Vector2, factor: float) -> void:
	var shape := PackedVector2Array()
	for p in [Vector2(1, -15), Vector2(10, -15), Vector2(2, -3), Vector2(9, -3), Vector2(-5, 15), Vector2(-2, 1), Vector2(-10, 1)]:
		shape.append(at + p * factor)
	draw_colored_polygon(shape, GOLD)

func line(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	draw_line(from, to, color, width, true)

func poly(points: Array, color: Color, width: float) -> void:
	draw_polyline(PackedVector2Array(points), color, width, true)
