extends RefCounted

const Bird = preload("res://bird.gd")
const COLORS := {"stick":"a87646", "mud":"704432", "leaf":"83b34b", "feather":"f9dfaf"}
var game: Node3D
var bundle := ""
var visual: Node3D
var lining := {}
var damage := 0
var storm_time := 0.0
var weathered := false
var last_source := Vector3.INF
var raid_warning := false

func reset() -> void:
	clear_bundle()
	lining.clear()
	damage = 0
	storm_time = 0.0
	weathered = false
	last_source = Vector3.INF
	raid_warning = false

func clear_bundle() -> void:
	if is_instance_valid(visual):
		visual.queue_free()
	visual = null
	bundle = ""

func source() -> String:
	var at: Vector3 = game.player.position
	if game.motion.length() > 3.5:
		return ""
	if game.world.branch_at(at, 0.95).is_finite():
		return "leaf"
	if game.world.water_at(at) or absf(at.y - game.world.ground_at(at)) > 0.75:
		return ""
	if game.world.shore_gap(at) < 3.5:
		return "mud"
	for trunk: Vector3 in game.world.trunks_near(at):
		if Vector2(at.x - trunk.x, at.z - trunk.z).length_squared() < 18.0:
			return "stick"
	for bird: Node3D in game.wildlife.huntable_birds:
		if is_instance_valid(bird) and bird.visible and bird.position.distance_to(at) < 9.0 and bird.has_meta("species"):
			return "feather"
	for nest in game.world.nests:
		if nest.position.distance_to(at) < 8.0:
			return "feather"
	return ""

func label() -> String:
	var family = game.family
	if not family.home.is_finite():
		return "Choose nest tree"
	if raid_warning and game.player.position.distance_to(family.home) <= 10.0:
		return "Guard nest!"
	if game.player.position.distance_to(family.home) < 1.9:
		if not bundle.is_empty():
			return "Repair nest" if damage > 0 and bundle in ["stick","mud"] else "Add " + bundle
		return "Nest · %d/3 · %d upgrades" % [mini(3, family.gathered), lining.size()]
	if bundle.is_empty() and not raid_warning:
		var item := source()
		if not item.is_empty():
			return "Gather " + item
	var back: Vector3 = family.home - game.player.position
	var turn: float = game.facing.cross(back.normalized()).y
	var way := "ahead" if game.facing.dot(back.normalized()) > 0.7 else ("left" if turn > 0 else "right")
	if raid_warning:
		return "Raid! %dm %s" % [roundi(back.length()), way]
	return "%s · %dm %s" % ["Nest" if bundle.is_empty() else bundle.capitalize(), roundi(back.length()), way]

func act() -> void:
	var f = game.family
	var at: Vector3 = game.player.position
	if raid_warning:
		game.wildlife.defend_nest()
		return
	if not f.home.is_finite():
		var branch: Vector3 = game.world.branch_at(at, 0.9)
		if not branch.is_finite() or game.motion.length() > 2.5:
			game.show_message("Land on a branch to choose your nest site.")
			return
		f.pick_site(branch)
		return
	if at.distance_to(f.home) >= 1.9:
		if not bundle.is_empty():
			game.show_message("Carry the %s back to the nest." % bundle)
			return
		var item := source()
		if item.is_empty() or last_source.distance_to(at) < 1.6:
			game.show_message("Try another spot. Sticks by trunks, leaves on branches, mud on banks, feathers near birds.")
			return
		last_source = at
		bundle = item
		visual = Bird.ellipsoid(game.player, Vector3(0,0.31,-0.79), Vector3(0.66,0.08,0.16), Color(COLORS[item]))
		game.show_message("Gathered a %s. Return to the nest." % item)
		return
	if bundle.is_empty():
		game.show_message("Repair with sticks or mud." if damage else "Gather sticks near trunks. Add mud, leaves and feathers for upgrades.")
		return
	if damage > 0 and bundle in ["stick","mud"]:
		damage = 0
		f.site_visual.get_node("Rim").show()
		game.show_message("Nest repaired.")
	elif bundle == "stick" and f.gathered < 3 and not game.eggs_laid:
		f.place_twig()
		f.finish_nest()
		if not game.eggs_laid:
			game.show_message("Wove a stick into the rim. %d/3" % f.gathered)
	elif not lining.has(bundle):
		var item := bundle
		lining[item] = true
		for i in range(7):
			var angle := i * TAU / 7.0 + lining.size() * 0.28
			var radius := 0.52 if item in ["stick","leaf"] else 0.33
			var piece := Bird.ellipsoid(f.site_visual, Vector3(cos(angle)*radius, -0.12 + lining.size()*0.027, sin(angle)*radius), Vector3(0.49,0.08,0.18), Color(COLORS[item]))
			piece.rotation.y = PI / 2 - angle
			piece.rotation.z = 0.32 if item in ["feather","leaf"] else 0.0
		game.show_message({"stick":"Reinforced rim slows raiders.", "mud":"Mud seals the nest against heavy rain.", "leaf":"Leaf cover makes raids less frequent.", "feather":"Soft lining speeds incubation."}[item])
	else:
		game.show_message("Already fitted. Left the spare at the nest.")
	clear_bundle()

func step(delta: float) -> void:
	var f = game.family
	if not is_instance_valid(f.site_visual):
		return
	if game.weather.rain < 0.2:
		weathered = false
		storm_time = 0.0
	if game.weather.rain > 0.59 and not weathered and damage == 0 and not lining.has("mud") and f.site_visual.has_node("Rim"):
		storm_time += delta
		if storm_time >= 8.0:
			weathered = true
			damage = 1
			f.site_visual.get_node("Rim").hide()
			game.show_message("Heavy rain damaged the nest. Bring a stick or mud to repair it.")
