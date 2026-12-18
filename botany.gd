extends RefCounted

# Curved ribbons with a central fold. Each plant is a single two-sided mesh.
var surface := SurfaceTool.new()

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func strip(root: Vector3, tip: Vector3, width: float, arch: float, color: Color, stem := false) -> void:
	var along := tip - root
	var side := along.cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var prev: Array[Vector3] = []
	var steps := 2 if stem else 5
	for i in range(steps + 1):
		var t := float(i) / steps
		var bend := sin(t * PI)
		var mid := root + along * t + Vector3.UP * arch * bend
		var span := width * (1.0 - t * 0.45 if stem else pow(maxf(bend, 0.0), 0.68))
		var row: Array[Vector3] = [mid - side * span, mid + side.cross(along.normalized()) * span * 0.32, mid + side * span]
		if i > 0:
			var tint := color.darkened((1.0 - t) * 0.24)
			for j in range(2):
				surface.set_color(tint if j == 0 else tint.darkened(0.08))
				for point in [prev[j], row[j], prev[j + 1], prev[j + 1], row[j], row[j + 1]]:
					surface.add_vertex(point)
		prev = row

func flower(root: Vector3, height: float, radius: float, tint: Color, seed_angle: float) -> void:
	var head := root + Vector3.UP * height
	var green := Color("668539")
	var lean := Vector3(cos(seed_angle), 0, sin(seed_angle)) * height * 0.08
	var joint := root.lerp(head, 0.48) + lean
	strip(root, joint, 0.021 * height, 0, green, true)
	strip(joint, head, 0.015 * height, 0, green, true)
	for i in range(7):
		var angle := seed_angle + i * 2.4
		var length := height * (0.44 - 0.035 * i)
		var base := root.lerp(joint, i / 7.0)
		strip(base, base + Vector3(cos(angle), 0.25, sin(angle)) * length, length * 0.19, length * 0.26, green)
	var count := 8 + int(absf(seed_angle) * 10.0) % 5
	for i in range(count):
		var angle := TAU * i / count
		var ray := Vector3(cos(angle), 0.28 + 0.2 * sin(i * 13.4), sin(angle))
		strip(head, head + ray * radius, radius * 0.26, -0.08 * radius, tint)
		strip(head, head + ray.rotated(Vector3.UP, 0.3) * radius * 0.72 + Vector3.UP * radius * 0.2, radius * 0.2, -0.06 * radius, tint.lightened(0.18))
	for i in range(14):
		var turn := i * 2.4
		strip(head, head + Vector3(cos(turn), 1.5, sin(turn)) * radius * 0.18, radius * 0.085, 0, Color("ffc349"))

func forage_plant(kind: String, rng: RandomNumberGenerator) -> void:
	for i in range(7):
		var angle := i * 2.4
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var base := out * 0.18 - Vector3.UP * 0.08
		if kind == "worm":
			strip(base, base + out * 0.34 + Vector3.UP * 0.14, 0.095, 0.04, Color("866038"))
			continue
		var height := rng.randf_range(0.36, 0.71)
		var top := base + out * 0.24 + Vector3.UP * height
		if kind == "seed":
			base += out * 0.24
			strip(base, top, 0.012, 0.0, Color("9e9752"), true)
			strip(top, top + out * 0.08 + Vector3.UP * 0.18, 0.034, 0.02, Color("d9ae59"))
			strip(base, base + out * 0.34 + Vector3.UP * 0.34, 0.026, 0.18, Color("969145"))
		else:
			strip(base, top, 0.024, 0.0, Color("725633"), true)
			for j in range(6):
				var leaf := base.lerp(top, 0.26 + j * 0.14)
				var ray := out.rotated(Vector3.UP, j * 2.4) * 0.25
				strip(leaf, leaf + ray, 0.074, 0.086, Color("527431").lightened(j * 0.023))

func rushes(origin: Vector3, rng: RandomNumberGenerator) -> void:
	for i in range(21):
		var angle := i * 2.4
		var direction := Vector3(cos(angle), 0, sin(angle))
		var base := origin + direction * rng.randf_range(0.02, 0.39)
		var tip := base + Vector3.UP * rng.randf_range(0.38, 1.21)
		if i % 7 == 0:
			tip += direction * 0.06
			strip(base, tip, 0.016, 0.0, Color("869049"), true)
			strip(tip, tip + Vector3.UP * 0.19, 0.043, 0.0, Color("734425"))
		else:
			strip(base, tip + direction * rng.randf_range(0.12, 0.52), 0.032, 0.17, Color("687d39").lightened(rng.randf_range(0, 0.17)))

func attach(parent: Node3D, distance: float) -> MeshInstance3D:
	surface.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.84
	node.material_override = material
	node.visibility_range_end = distance
	node.visibility_range_end_margin = 3.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
