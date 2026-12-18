extends RefCounted

const Canopy = preload("res://canopy.gdshader")

var conifer := pine_mesh()
var broadleaf := crown_mesh()
var tuft := meadow_mesh()
var fern := fern_mesh()
var stone := rock_mesh()
var materials: Dictionary[Vector2i, ShaderMaterial] = {}
var wind := Vector2(0.45, 0.13)
var bark := ShaderMaterial.new()
var pine_sprays := spray_mesh(true)
var oak_sprays := spray_mesh(false)
var reach := 34.0 if OS.has_feature("mobile") or OS.has_feature("android") else 60.0

func _init() -> void:
	bark.shader = preload("res://forest_assets/bark.gdshader")
	bark.set_shader_parameter("bark", preload("res://forest_assets/bark.jpg"))
	for mesh in [pine_sprays, oak_sprays]:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://forest_assets/sprays.gdshader")
		mat.set_shader_parameter("reach", reach)
		if mesh == pine_sprays:
			mat.set_shader_parameter("foliage", preload("res://forest_assets/pine.png"))
			mat.set_shader_parameter("tint", Vector3(0.54, 0.78, 0.76))
		else:
			mat.set_shader_parameter("foliage", preload("res://forest_assets/oak.png"))
		mesh.surface_set_material(0, mat)

# Each spray starts inside the opaque crown and grows out along a bough.
func spray_mesh(pine: bool) -> ArrayMesh:
	var mesh := surface()
	for i in range(16):
		var heading := radial(i * 2.39996)
		var side := heading.cross(Vector3.UP)
		var root := heading * 0.08
		var tip := heading * (1.12 if pine else 0.65)
		if pine:
			root.y = 0.24
			tip.y = -0.33 + 0.18 * sin(i * 1.73)
		else:
			root.y = -0.13
			tip.y = 0.04 + 0.52 * sin(i * 1.73)
		var wing := side.rotated((tip - root).normalized(), sin(i * 2.1) * 0.82) * (0.52 if pine else 0.37)
		for uv in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			mesh.set_normal((heading + Vector3.UP).normalized())
			mesh.set_uv(uv)
			mesh.add_vertex(tip.lerp(root, uv.y) + wing * (uv.x * 2.0 - 1.0))
	return mesh.commit()

func add_sprays(parent: Node3D, transforms: Array, pine: bool) -> void:
	# Spatial buckets keep the starter forest from drawing every leaf at once.
	var groups := {}
	for pose: Transform3D in transforms:
		var key := Vector2i(floori(pose.origin.x / 52.0), floori(pose.origin.z / 52.0))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(pose)
	for group: Array in groups.values():
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = pine_sprays if pine else oak_sprays
		batch.instance_count = group.size()
		for i in range(group.size()):
			batch.set_instance_transform(i, group[i])
		var detail := MultiMeshInstance3D.new()
		detail.multimesh = batch
		detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		detail.visibility_range_end = reach + 42.0
		parent.add_child(detail)

func set_wind(breeze: Vector3) -> void:
	var velocity := Vector2(breeze.x, breeze.z)
	if wind.distance_squared_to(velocity) < 0.0064:
		return
	wind = velocity
	for mesh in [pine_sprays, oak_sprays]:
		mesh.surface_get_material(0).set_shader_parameter("wind", wind)
	for material in materials.values():
		material.set_shader_parameter("wind", wind)

func material_for(color: Color, strength: float) -> ShaderMaterial:
	var key := Vector2i((color.to_rgba32() >> 8), roundi(strength * 1000))
	if not materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = Canopy
		material.set_shader_parameter("leaf_tint", color)
		material.set_shader_parameter("wind_strength", strength)
		material.set_shader_parameter("detail_range", reach if strength >= 0.11 else 0.0)
		material.set_shader_parameter("wind", wind)
		materials[key] = material
	return materials[key]

# Shared opaque silhouettes keep mobile foliage free of alpha overdraw.
func surface() -> SurfaceTool:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	return mesh

func triangle(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, shade: float, normal: Vector3) -> void:
	mesh.set_color(Color(shade, shade, shade))
	mesh.set_normal(normal.normalized())
	mesh.add_vertex(a)
	mesh.add_vertex(b)
	mesh.add_vertex(c)

func radial(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))

func pine_mesh() -> Mesh:
	var mesh := surface()
	for i in range(14):
		var angle := i * TAU / 14.0
		var direction := radial(angle)
		var side := radial(angle + PI * 0.5)
		var length := 0.70 + 0.14 * sin(i * 18.2) + 0.18 * (i % 2)
		var apex := Vector3(0.012, 0.51, 0.01)
		var tip := direction * length - Vector3.UP * (0.32 + 0.115 * cos(i * 5.1))
		var left := radial(angle - PI / 14) * 0.55 - Vector3.UP * 0.22
		var right := radial(angle + PI / 14) * 0.55 - Vector3.UP * 0.22
		var ridge := direction * length * 0.61 - Vector3.UP * 0.019
		var normal := direction + Vector3.UP * 0.74
		triangle(mesh, apex, left, ridge, 0.90, normal - side * 0.38)
		triangle(mesh, apex, ridge, right, 1.0, normal + side * 0.31)
		triangle(mesh, left, tip, ridge, 0.79, normal - side * 0.37)
		triangle(mesh, right, ridge, tip, 0.94, normal + side * 0.54)
		triangle(mesh, Vector3.DOWN * 0.28, right, left, 0.52, direction - Vector3.UP)
	return mesh.commit()

func crown_mesh() -> Mesh:
	var mesh := surface()
	var rng := RandomNumberGenerator.new()
	rng.seed = 139
	for i in range(7):
		var angle := i * 2.399
		var center := radial(angle) * rng.randf_range(0.18, 0.34)
		center.y = rng.randf_range(-0.15, 0.13)
		if i == 0:
			center = Vector3.UP * 0.12
		var size := rng.randf_range(0.25, 0.36)
		var rim := PackedVector3Array()
		var edge := PackedVector3Array()
		for wedge in range(6):
			var direction := radial(angle + wedge * TAU / 6.0)
			rim.append(center + (direction + Vector3.UP * rng.randf_range(-0.32, 0.08)) * size)
			edge.append(center + (direction * rng.randf_range(0.54, 0.79) + Vector3.UP * rng.randf_range(0.45, 0.86)) * size)
		for wedge in range(6):
			var next := (wedge + 1) % 6
			var side := (rim[wedge] - center).normalized()
			var shade := rng.randf_range(0.78, 1.0)
			triangle(mesh, center + Vector3.UP * size, edge[wedge], edge[next], shade, side * 0.36 + Vector3.UP)
			triangle(mesh, edge[wedge], rim[wedge], rim[next], shade * 0.88, side + Vector3.UP * 0.58)
			triangle(mesh, edge[next], edge[wedge], rim[next], shade * 0.88, side + Vector3.UP * 0.58)
			triangle(mesh, center - Vector3.UP * size * 0.82, rim[next], rim[wedge], shade * 0.74, side - Vector3.UP * 0.33)
	return mesh.commit()

func meadow_mesh() -> Mesh:
	var mesh := surface()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2804
	for i in range(38):
		var direction := radial(i * 2.399)
		var start := direction * rng.randf_range(0.0, 0.76) - Vector3.UP * 0.12
		var width := direction.cross(Vector3.UP) * rng.randf_range(0.016, 0.036)
		var tip := start + direction * 0.18 + Vector3.UP * rng.randf_range(0.18, 0.5)
		triangle(mesh, start - width, start + width, tip, rng.randf_range(0.6, 1.0), direction * 0.4 + Vector3.UP)
	return mesh.commit()

func fern_mesh() -> Mesh:
	var mesh := surface()
	for i in range(8):
		var direction := radial(i * 2.399)
		var side := direction.cross(Vector3.UP)
		var tip := direction * (0.59 + i * 0.032) + Vector3.UP * (0.22 + 0.21 * sin(i * 5.0))
		var mid := tip * 0.48 + Vector3.UP * 0.32
		triangle(mesh, Vector3.DOWN * 0.08, mid - side * 0.06, mid + side * 0.06, 0.77, Vector3.UP - direction)
		triangle(mesh, mid - side * 0.06, mid + side * 0.06, tip, 0.86, Vector3.UP + direction)
		for j in range(3):
			var start := mid.lerp(tip, j * 0.22)
			for sign_x in [-1, 1]:
				var leaflet: Vector3 = start + side * sign_x * (0.2 - 0.04 * j) + direction * 0.13
				triangle(mesh, start, start.lerp(tip, 0.52), leaflet, 0.76 + j * 0.09, Vector3.UP + direction * 0.55)
	return mesh.commit()

func rock_mesh() -> Mesh:
	var mesh := surface()
	for i in range(7):
		var a := radial(i * TAU / 7.0)
		var b := radial((i + 1) * TAU / 7.0)
		var start := a - Vector3.UP * 0.43
		var end := b - Vector3.UP * 0.43
		var high := a * 0.61 + Vector3.UP * (0.55 + a.x * 0.19)
		var low := b * 0.61 + Vector3.UP * (0.55 + b.x * 0.19)
		triangle(mesh, start, high, end, 0.76, a + b + Vector3.UP * 0.8)
		triangle(mesh, high, low, end, 0.86, a + b + Vector3.UP * 0.8)
		triangle(mesh, high, Vector3.UP * 0.56, low, 0.97, Vector3.UP - Vector3.RIGHT * 0.31)
	return mesh.commit()
