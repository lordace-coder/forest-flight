extends Node3D

var left: Node3D
var right: Node3D
var phase := 0.0
var feet: Array[Node3D] = []

func build(kind: String) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	feet.clear()
	var coat := Color("98704e")
	var wing := Color("563a34")
	var belly := Color("f4dfc3")
	var beak := Color("eeca75")
	var span := 1.2
	if kind == "hawk":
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
	var body := ellipsoid(self, Vector3(0, 0, 0.1), Vector3(0.61, 0.60, 1.08), coat)
	body.rotation.x = -0.16
	ellipsoid(self, Vector3(0, -0.16, -0.15), Vector3(0.51, 0.44, 0.69), belly)
	ellipsoid(self, Vector3(0, 0.23, -0.43), Vector3(0.55, 0.52, 0.53), coat)
	if kind == "woodpecker":
		ellipsoid(self, Vector3(0, 0.42, -0.43), Vector3(0.43, 0.19, 0.44), Color("c85345"))
	elif kind == "owl":
		ellipsoid(self, Vector3(0, 0.23, -0.59), Vector3(0.48, 0.43, 0.23), belly)
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		add_child(leg)
		leg.position = Vector3(side * 0.13, -0.23, 0.09)
		ellipsoid(leg, Vector3(0, -0.075, 0), Vector3(0.055, 0.22, 0.061), beak)
		ellipsoid(leg, Vector3(0, -0.166, -0.056), Vector3(0.15, 0.055, 0.23), beak)
		feet.append(leg)
		ellipsoid(self, Vector3(side * 0.224, 0.28, -0.52), Vector3.ONE * 0.15, Color("fff0cf"))
		ellipsoid(self, Vector3(side * 0.265, 0.29, -0.55), Vector3.ONE * 0.09, Color("17252e"))
		var joint := Node3D.new()
		add_child(joint)
		joint.position = Vector3(side * 0.23, 0.09, 0.05)
		var broad := ellipsoid(joint, Vector3(side * 0.33 * span, 0, 0.02), Vector3(0.88 * span, 0.14, 0.48), coat)
		broad.rotation.y = -side * 0.3
		for i in range(3):
			var feather := ellipsoid(joint, Vector3(side * (0.45 + i * 0.15) * span, -0.018, 0.19 - i * 0.1), Vector3(0.57 * span, 0.085, 0.22), wing)
			feather.rotation.y = -side * (0.25 + i * 0.12)
		if side < 0:
			left = joint
		else:
			right = joint
		var tail := ellipsoid(self, Vector3(side * 0.09, -0.015, 0.65), Vector3(0.18, 0.1, 0.66), wing)
		tail.rotation.y = side * 0.25
	var point := CylinderMesh.new()
	point.top_radius = 0.0
	point.bottom_radius = 0.098
	point.height = 0.51 if kind in ["kingfisher", "woodpecker"] else 0.24
	point.radial_segments = 5
	var tip := piece(self, point, Vector3(0, 0.19, -0.71 - point.height * 0.32), beak)
	tip.rotation.x = -PI / 2.0

func pose(delta: float, airborne: bool, effort: float) -> void:
	phase += delta * (12.0 + effort * 9.0)
	var flap := sin(phase) * (0.45 + effort * 0.36) if airborne else -0.83
	left.rotation.z = -flap
	right.rotation.z = flap
	left.rotation.y = 0.12 if airborne else 0.72
	right.rotation.y = -left.rotation.y

func flight_pose(airborne: bool, gliding: bool, diving: bool, beat: float, pace := 0.0, elapsed := 0.0) -> void:
	var flap := -0.84
	var sweep := 0.72
	if airborne:
		flap = 0.04 if gliding else -0.25
		sweep = 1.15 if diving else 0.13
		if beat > 0.0:
			flap = cos((1.0 - beat) * TAU) * 0.74
	left.rotation.z = -flap
	right.rotation.z = flap
	left.rotation.y = sweep
	right.rotation.y = -sweep
	for i in range(feet.size()):
		feet[i].rotation.x = -1.12 if airborne else sin(elapsed * 18.0 + PI * i) * minf(pace * 0.14, 0.64)

static func ellipsoid(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 5
	var node := piece(parent, mesh, at, color)
	node.scale = size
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
