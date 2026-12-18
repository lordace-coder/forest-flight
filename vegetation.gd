extends RefCounted

const Canopy = preload("res://canopy.gdshader")

var conifer := pine_mesh()
var broadleaf := crown_mesh()
var tuft := meadow_mesh()
var fern := fern_mesh()
var stone := rock_mesh()
var materials: Dictionary[Vector2i, ShaderMaterial] = {}
var wind := Vector2(0.45, 0.13)

func set_wind(breeze: Vector3) -> void:
	var velocity := Vector2(breeze.x, breeze.z)
	if wind.distance_squared_to(velocity) < 0.0064:
		return
	wind = velocity
	for material in materials.values():
		material.set_shader_parameter("wind", wind)

func material_for(color: Color, strength: float) -> ShaderMaterial:
	var key := Vector2i((color.to_rgba32() >> 8), roundi(strength * 1000))
	if not materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = Canopy
		material.set_shader_parameter("leaf_tint", color)
		material.set_shader_parameter("wind_strength", strength)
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
