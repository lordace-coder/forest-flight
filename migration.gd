extends RefCounted

const Woodland = preload("res://woodland.gd")
const Family = preload("res://family.gd")
const NAMES := ["Sparrow Valley", "Eagle Peaks", "Golden Plains"]
const DESCRIPTION := ["Sheltered groves and winding rivers", "High ridges and steep climbs", "Open grassland and scattered trees"]
const BORDER := 920.0
const APPROACH := 840.0

var game: Node3D
var index := 0
var route := 0
var crossing := 0
var busy := false
var stage := ""
var warned := false
var dismissed := false
var history := {}

func neighbor(side: int) -> int:
	return posmod(index + side, NAMES.size())

func unlocked() -> bool:
	return game.life >= game.Life.KINGFISHER

func select_route(side: int) -> void:
	if not unlocked():
		game.show_message("Hatch at the riverside egg to open migration routes.")
		return
	route = 0 if route == side else side
	dismissed = false
	if route != 0:
		game.pinned_bloom = ""
		game.show_message("Fly %s to %s. Cross the border above the trees." % ["east" if side > 0 else "west", NAMES[neighbor(side)]])
	else:
		game.show_message("Migration marker cleared.")

func waypoint() -> Vector3:
	var point := Vector3(BORDER * route, 0, game.player.position.z)
	point.y = game.world.ground_at(point) + 13.0
	return point

func step() -> void:
	if not unlocked() or busy or game.respawn_timer > 0 or not game.activities.gates.is_empty() or not game.game_hud.dialog.is_empty():
		return
	var at: Vector3 = game.player.position
	if absf(at.x) < APPROACH:
		warned = false
		dismissed = false
		return
	var side := signi(roundi(at.x))
	if dismissed or game.motion.x * side < 0.5:
		return
	if not warned:
		game.show_message("%s ahead. Fly at least 3 m above ground to migrate." % NAMES[neighbor(side)])
		warned = true
	if absf(at.x) >= BORDER and at.y > game.world.ground_at(at) + 3.0:
		crossing = side
		game.game_hud.open_dialog("travel")

func stay() -> void:
	dismissed = true
	route = 0
	crossing = 0
	game.game_hud.close_dialog()
	game.show_message("Staying here. Turn inland or select a route on the map.")

func depart() -> void:
	if busy or crossing == 0 or not unlocked():
		return
	busy = true
	stage = "Leaving " + NAMES[index]
	game.game_hud.clear_pointers()
	game.game_hud.dialog = "crossing"
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	var side := crossing
	var destination := neighbor(side)
	var entry := Vector3(-side * 805.0, 0, clampf(game.player.position.z, -870, 870))
	var altitude := clampf(game.player.position.y - game.world.ground_at(game.player.position), 12.0, 24.0)
	store_region()
	stage = "Crossing into " + NAMES[destination]
	# Release the old Terrain3D and Sky3D before registering their replacements.
	game.world.free()
	index = destination
	var world := Woodland.new()
	world.region_index = index
	game.world = world
	game.add_child(world)
	world.build(entry)
	for ring in world.waymarks:
		ring.hide()
	world.flower.hide()
	world.nests[1].get_child(world.nests[1].get_child_count() - 1).hide()
	world.update_daylight(game.elapsed, 1.0, entry)
	entry.y = world.ground_at(entry) + altitude
	for trunk: Vector3 in world.trunks_near(entry):
		if Vector2(trunk.x - entry.x, trunk.z - entry.z).length() < 3.8:
			entry.y = maxf(entry.y, trunk.y + 3.5)
	game.player.position = entry
	game.facing = Vector3.RIGHT * side
	game.motion = game.facing * 12.0
	game.manual_camera = false
	game.start_camera()
	restore_region()
	stage = "Arriving in " + NAMES[index]
	await game.get_tree().process_frame
	game.game_hud.close_dialog()
	route = 0
	crossing = 0
	warned = false
	dismissed = false
	busy = false
	game.show_message("%s  ·  %s" % [NAMES[index], DESCRIPTION[index]])

func store_region() -> void:
	game.hunting.clear()
	game.fish_target = null
	game.strike_target = null
	game.strike_time = 0
	game.courtship = null
	game.activities.observed = null
	game.activities.focus = 0.0
	game.roosting = false
	game.diving_underwater = false
	game.touch_interact = false
	game.pinned_bloom = ""
	game.bloom_track = ""
	game.wildlife.leave_region()
	game.ecology.leave_region()
	var f = game.family
	f.lose_mate()
	f.craft.raid_warning = false
	f.craft.clear_bundle()
	var refuge := Node3D.new()
	game.add_child(refuge)
	refuge.hide()
	refuge.process_mode = Node.PROCESS_MODE_DISABLED
	if is_instance_valid(f.site_visual):
		f.site_visual.reparent(refuge)
	for child: Node3D in game.clutch + game.chicks:
		if child.has_meta("prey"):
			child.remove_meta("prey")
		child.reparent(refuge)
	history[index] = {
		"time":game.elapsed, "generation":game.generation, "family":f, "refuge":refuge,
		"nest":game.lineage_nest, "laid":game.eggs_laid, "eggs":game.clutch.duplicate(),
		"chicks":game.chicks.duplicate(), "food":game.foraging.leave_region()
	}
	game.clutch.clear()
	game.chicks.clear()
	game.eggs_laid = false
	game.lineage_nest = Vector3.INF
	game.family = Family.new()
	game.family.setup(game)
	for item: Node3D in game.food_drops + game.droppings:
		if is_instance_valid(item):
			item.queue_free()
	game.food_drops.clear()
	game.droppings.clear()

func restore_region() -> void:
	var away := 0.0
	if history.has(index):
		var saved: Dictionary = history[index]
		away = maxf(0, game.elapsed - saved.time)
		game.foraging.depleted = saved.food
		if saved.generation == game.generation:
			game.family = saved.family
			game.lineage_nest = saved.nest
			game.clutch.assign(saved.eggs)
			game.chicks.assign(saved.chicks)
			game.eggs_laid = saved.laid
			for child in saved.refuge.get_children():
				child.reparent(game.world)
			for chick in game.chicks:
				chick.set_meta("age", float(chick.get_meta("age",0.0)) + away)
			if not game.clutch.is_empty():
				game.family.incubation += away * 0.18
				game.family.update_incubation(0.0)
		saved.refuge.queue_free()
		history.erase(index)
	game.ecology.water = game.world
	game.wildlife.world = game.world
	if is_instance_valid(game.mate):
		game.mate.position = game.player.position + Vector3(0, 0.7, 3.0)
		game.mate.set_meta("perch", game.mate.position)
	game.ecology.enter_region(index, away)
	game.wildlife.enter_region(index, away)
	game.foraging.update(game.player.position, game.elapsed, 0.02)
	game.hit_grace = maxf(game.hit_grace, 6.0)
	game.wildlife.pressure_break(12.0)
	game.regional_danger = 0.0
	game.water_danger = 0.0
	game.predator_near = ""
	game.update_blooms()
	game.update_mission()
