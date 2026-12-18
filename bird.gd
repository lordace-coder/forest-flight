extends Node3D

var left: Node3D
var right: Node3D
var phase := 0.0
var feet: Array[Node3D] = []
var wing_rate := 1.0
var cruise_sweep := 0.12
var glide_fraction := 0.0
var wing_depth := 1.0
var primaries := 3
var glide_cycle := 0.0

# Instances share geometry, while each body part keeps its own material.
static var unit_sphere: SphereMesh

func build(kind: String) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	feet.clear()
	wing_rate = 1.0
	cruise_sweep = 0.12
	glide_fraction = 0.0
	wing_depth = 1.0
	primaries = 3
	phase = randf() * TAU
	glide_cycle = randf()
	var coat := Color("98704e")
	var wing := Color("563a34")
	var belly := Color("f4dfc3")
	var beak := Color("eeca75")
	var span := 1.2
	if kind == "swift":
		coat = Color("494457")
		wing = Color("2f2a3c")
		belly = Color("917c74")
		beak = Color("28222b")
		span = 1.52
		wing_depth = 0.52
		wing_rate = 1.49
		cruise_sweep = 0.55
		glide_fraction = 0.56
	elif kind == "dove":
		coat = Color("e8d4bd")
		wing = Color("baa79d")
		belly = Color("fff7df")
		beak = Color("ad7063")
		span = 1.27
		primaries = 5
		wing_depth = 1.26
		wing_rate = 1.2
		glide_fraction = 0.3
	elif kind == "magpie":
		coat = Color("272636")
		wing = Color("18606a")
		belly = Color("f0f8ff")
		beak = Color("232c35")
		span = 1.28
		primaries = 4
		glide_fraction = 0.22
	elif kind == "oriole":
		coat = Color("f7a012")
		wing = Color("342f36")
		belly = Color("ffce28")
		beak = Color("ea8875")
		span = 1.12
		wing_rate = 1.17
		glide_fraction = 0.22
	elif kind == "kestrel":
		coat = Color("c37342")
		wing = Color("403032")
		belly = Color("fce4ad")
		span = 1.33
		wing_rate = 1.28
		cruise_sweep = 0.18
		glide_fraction = 0.21
	elif kind == "harrier":
		coat = Color("8b9ba7")
		wing = Color("282737")
		belly = Color("e8edf1")
		span = 1.75
		primaries = 5
		wing_rate = 0.64
		glide_fraction = 0.59
	elif kind == "jay":
		coat = Color("4d92cd")
		wing = Color("20375d")
		belly = Color("ddeafa")
		beak = Color("282b3a")
		wing_rate = 1.13
		glide_fraction = 0.18
	elif kind == "finch":
		coat = Color("efc43e")
		wing = Color("3d3435")
		belly = Color("fff0a0")
		beak = Color("eb8358")
		span = 0.96
		wing_rate = 1.72
		wing_depth = 0.84
		glide_fraction = 0.16
	elif kind == "swallow":
		coat = Color("22486c")
		wing = Color("182942")
		belly = Color("f9d0a1")
		beak = Color("342127")
		span = 1.36
		wing_depth = 0.64
		wing_rate = 1.32
		cruise_sweep = 0.48
		glide_fraction = 0.44
	elif kind == "raven":
		coat = Color("272c44")
		wing = Color("141627")
		belly = Color("3c415d")
		beak = Color("191923")
		span = 1.56
		wing_depth = 1.24
		primaries = 5
		wing_rate = 0.80
		glide_fraction = 0.41
	elif kind == "falcon":
		coat = Color("62738b")
		wing = Color("233048")
		belly = Color("f9dfb4")
		span = 1.56
		wing_depth = 0.78
		wing_rate = 1.12
		cruise_sweep = 0.39
		glide_fraction = 0.50
	elif kind == "eagle":
		coat = Color("623a29")
		wing = Color("302124")
		belly = Color("855940")
		beak = Color("f7bb35")
		span = 2.02
		wing_depth = 1.55
		primaries = 6
		wing_rate = 0.53
		glide_fraction = 0.68
	elif kind == "goshawk":
		coat = Color("727b7d")
		wing = Color("364552")
		belly = Color("ede2ca")
		span = 1.61
		wing_depth = 1.25
		primaries = 4
		wing_rate = 0.88
		glide_fraction = 0.32
	elif kind == "hawk":
		coat = Color("884736")
		wing = Color("45252b")
		belly = Color("e4b882")
		span = 1.6
	elif kind == "kingfisher":
		coat = Color("08a8bb")
		wing = Color("214a8f")
		belly = Color("ffad62")
		beak = Color("323643")
	elif kind == "thrush":
		coat = Color("77704b")
		wing = Color("564a3e")
		belly = Color("e4ba71")
		beak = Color("ecc180")
	elif kind == "woodpecker":
		coat = Color("473d45")
		wing = Color("3d3442")
		belly = Color("e6d5bc")
		beak = Color("3d3940")
	elif kind == "owl":
		coat = Color("66514b")
		wing = Color("504043")
		belly = Color("e4d1a9")
		span = 1.42
		wing_depth = 1.44
		wing_rate = 0.71
		primaries = 5
		glide_fraction = 0.25
	var body := ellipsoid(self, Vector3(0, 0, 0.1), Vector3(0.61, 0.60, 1.08), coat)
	body.rotation.x = -0.16
	ellipsoid(self, Vector3(0, -0.16, -0.15), Vector3(0.51, 0.44, 0.69), belly)
	var head_color := Color("fcf1d9") if kind == "eagle" else coat
	if kind == "kestrel":
		head_color = Color("86949f")
	ellipsoid(self, Vector3(0, 0.23, -0.43), Vector3(0.55, 0.52, 0.53), head_color)
	if kind == "jay":
		var crest := ellipsoid(self, Vector3(0, 0.47, -0.32), Vector3(0.23, 0.45, 0.21), coat)
		crest.rotation.x = 0.71
	elif kind == "swallow":
		ellipsoid(self, Vector3(0, 0.07, -0.54), Vector3(0.43, 0.28, 0.25), Color("cf6f44"))
	elif kind == "finch":
		ellipsoid(self, Vector3(0, 0.40, -0.52), Vector3(0.43, 0.21, 0.34), wing)
	elif kind == "goshawk":
		for stripe in range(3):
			ellipsoid(self, Vector3(0, -0.335, -0.28 + stripe * 0.12), Vector3(0.32, 0.05, 0.041), wing)
	if kind == "woodpecker":
		ellipsoid(self, Vector3(0, 0.42, -0.43), Vector3(0.43, 0.19, 0.44), Color("c85345"))
	elif kind == "owl":
		ellipsoid(self, Vector3(0, 0.23, -0.59), Vector3(0.48, 0.43, 0.23), belly)
	for side in [-1.0, 1.0]:
		if kind == "owl":
			var tuft := ellipsoid(self, Vector3(side * 0.20, 0.43, -0.39), Vector3(0.13, 0.31, 0.19), wing)
			tuft.rotation.z = -side * 0.44
			ellipsoid(self, Vector3(side * 0.125, 0.28, -0.67), Vector3.ONE * 0.17, Color("fbc353"))
			ellipsoid(self, Vector3(side * 0.125, 0.28, -0.73), Vector3.ONE * 0.10, Color("302533"))
		elif kind in ["falcon", "jay", "kestrel", "oriole"]:
			ellipsoid(self, Vector3(side * 0.23, 0.24, -0.46), Vector3(0.11, 0.21, 0.41), wing)
		elif kind == "goshawk":
			var brow := ellipsoid(self, Vector3(side * 0.24, 0.36, -0.48), Vector3(0.11, 0.09, 0.42), belly)
			brow.rotation.x = -0.14
		var leg := Node3D.new()
		add_child(leg)
		leg.position = Vector3(side * 0.13, -0.23, 0.09)
		ellipsoid(leg, Vector3(0, -0.075, 0), Vector3(0.055, 0.22, 0.061), beak)
		ellipsoid(leg, Vector3(0, -0.166, -0.056), Vector3(0.15, 0.055, 0.23), beak)
		feet.append(leg)
		if kind != "owl":
			ellipsoid(self, Vector3(side * 0.224, 0.28, -0.52), Vector3.ONE * 0.15, Color("fff0cf"))
			ellipsoid(self, Vector3(side * 0.265, 0.29, -0.55), Vector3.ONE * 0.09, Color("17252e"))
		var joint := Node3D.new()
		add_child(joint)
		joint.position = Vector3(side * 0.23, 0.09, 0.05)
		var broad := ellipsoid(joint, Vector3(side * 0.33 * span, 0, 0.02), Vector3(0.88 * span, 0.14, 0.48 * wing_depth), coat)
		broad.rotation.y = -side * 0.3
		for i in range(primaries):
			var fan := float(i) / float(primaries - 1)
			var origin := Vector3(side * (0.45 + fan * 0.30) * span, -0.018, (0.19 - fan * 0.20) * wing_depth)
			var feather := ellipsoid(joint, origin, Vector3(0.57 * span, 0.085, 0.22 * wing_depth), wing)
			feather.rotation.y = -side * (0.25 + fan * 0.24)
		if kind in ["jay", "finch", "magpie"]:
			var bar := ellipsoid(joint, Vector3(side * 0.53, 0.05, 0.12), Vector3(0.12, 0.06, 0.42), Color("f5eee0"))
			bar.rotation.y = side * 0.38
		if side < 0:
			left = joint
		else:
			right = joint
		var tail := ellipsoid(self, Vector3(side * 0.09, -0.015, 0.65), Vector3(0.18, 0.1, 0.66), wing)
		tail.rotation.y = side * 0.25
		if kind == "swallow":
			tail.position.z = 0.77
			tail.scale = Vector3(0.115, 0.073, 1.1)
			tail.rotation.y = side * 0.47
		elif kind == "eagle":
			tail.material_override.albedo_color = head_color
			tail.scale.x = 0.27
		elif kind == "magpie":
			tail.scale.z = 1.31
			tail.position.z = 1.00
			tail.rotation.y = side * 0.08
		elif kind in ["goshawk", "raven", "harrier", "kestrel"]:
			tail.scale.z = 0.95
			tail.position.z = 0.77
	var point := CylinderMesh.new()
	point.top_radius = 0.0
	point.bottom_radius = 0.098
	point.height = 0.51 if kind in ["kingfisher", "woodpecker"] else 0.24
	if kind in ["eagle", "falcon", "goshawk", "owl", "raven", "kestrel", "harrier"]:
		point.bottom_radius = 0.125
		point.height = 0.36
		if kind != "raven":
			var hook := ellipsoid(self, Vector3(0, 0.145, -0.87), Vector3(0.105, 0.20, 0.097), beak)
			hook.rotation.x = 0.27
	point.radial_segments = 5
	point.rings = 1
	var tip := piece(self, point, Vector3(0, 0.19, -0.71 - point.height * 0.32), beak)
	tip.rotation.x = -PI / 2.0
	for group in [self, left, right]:
		batch_parts(group)

# One draw per rigid group. Wing and foot joints still animate independently.
static func batch_parts(group: Node3D) -> void:
	var parts: Array[MeshInstance3D] = []
	for child in group.get_children():
		if child is MeshInstance3D and child.mesh == unit_sphere:
			parts.append(child)
	if parts.size() < 2:
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = unit_sphere
	batch.instance_count = parts.size()
	for i in range(parts.size()):
		var part := parts[i]
		batch.set_instance_transform(i, part.transform)
		batch.set_instance_color(i, part.material_override.albedo_color)
		part.free()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.94
	var shape := MultiMeshInstance3D.new()
	shape.multimesh = batch
	shape.material_override = material
	shape.visibility_range_end = 126.0
	group.add_child(shape)

func pose(delta: float, airborne: bool, effort: float) -> void:
	phase += delta * (12.0 + effort * 9.0) * wing_rate
	glide_cycle = fposmod(glide_cycle + delta * 0.37 * wing_rate, 1.0)
	var flap := sin(phase) * (0.45 + effort * 0.36) if airborne else -0.83
	if airborne and glide_cycle < glide_fraction and effort < 0.5:
		flap = lerpf(flap, 0.08, smoothstep(0.0, 0.06, minf(glide_cycle, glide_fraction - glide_cycle)))
	left.rotation.z = -flap
	right.rotation.z = flap
	left.rotation.y = cruise_sweep if airborne else 0.72
	right.rotation.y = -left.rotation.y

func flight_pose(airborne: bool, gliding: bool, diving: bool, beat: float, pace := 0.0, elapsed := 0.0) -> void:
	var flap := -0.84
	var sweep := 0.72
	if airborne:
		flap = 0.04 + 0.055 * sin(elapsed * wing_rate * 2.7) if gliding else -0.25
		sweep = 1.15 if diving else cruise_sweep
		if beat > 0.0:
			flap = cos((1.0 - beat) * TAU) * 0.74
	left.rotation.z = -flap
	right.rotation.z = flap
	left.rotation.y = sweep
	right.rotation.y = -sweep
	for i in range(feet.size()):
		feet[i].rotation.x = -1.12 if airborne else sin(elapsed * 18.0 + PI * i) * minf(pace * 0.14, 0.64)

static func ellipsoid(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if unit_sphere == null:
		unit_sphere = SphereMesh.new()
		unit_sphere.radial_segments = 12
		unit_sphere.rings = 5
	var node := piece(parent, unit_sphere, at, color)
	node.scale = size
	# Tiny details disappear first. Keep the body and moving wings visible longer.
	var span := maxf(size.x, maxf(size.y, size.z))
	node.visibility_range_end = clampf(span * 112.0, 24.0, 146.0)
	node.visibility_range_end_margin = 3.0
	if span < 0.32:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

static func piece(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.94
	node.mesh = mesh
	node.material_override = material
	parent.add_child(node)
	node.position = at
	return node
