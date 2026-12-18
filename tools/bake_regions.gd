# Recreate the two outer regions from a scratch checkout only.
# Verify baked_peaks and baked_plains before copying their .res files to peaks and plains.
# godot --headless --path . --script res://tools/bake_regions.gd
extends SceneTree

const Woodland = preload("res://woodland.gd")

func _initialize() -> void:
	call_deferred("bake")

func bake() -> void:
	var source := Woodland.new()
	for region in ["peaks", "plains"]:
		source.region_index = 1 if region == "peaks" else 2
		var target: String = "res://baked_" + region
		if DirAccess.dir_exists_absolute(target):
			printerr("Refusing to overwrite an existing region: ", target)
			quit(1)
			return
		var terrain := Terrain3D.new()
		terrain.free_editor_textures = false
		terrain.collision_mode = 0
		terrain.vertex_spacing = 3.0
		terrain.region_size = Terrain3D.SIZE_256
		root.add_child(terrain)
		var height := Image.create(1024, 1024, false, Image.FORMAT_RF)
		var fine := FastNoiseLite.new()
		fine.seed = 46877 if region == "peaks" else 75380
		fine.frequency = 0.014
		fine.fractal_octaves = 3
		var broad := FastNoiseLite.new()
		broad.seed = fine.seed + 942
		broad.frequency = 0.003
		broad.fractal_octaves = 3
		for j in range(1024):
			var z := (j - 512) * 3.0
			for i in range(1024):
				var x := (i - 512) * 3.0
				var at := Vector3(x, 0, z)
				var shore := source.shore_gap(at)
				var base := Vector2(-286,155) if region == "peaks" else Vector2(315,-225)
				var outside := smoothstep(8.0, 49.0, Vector2(x,z).distance_to(base))
				var water_mask := smoothstep(5.5, 100.0 if region == "peaks" else 34.0, shore)
				var coarse := broad.get_noise_2d(x, z)
				var detail := fine.get_noise_2d(x, z)
				var elevation: float
				if region == "peaks":
					# Long folded granite ridges, broken by lower traversable saddles.
					var wave := sin(x * 0.012 + sin(z * 0.019) * 0.5 + coarse * 1.25)
					var ridge := 1.0 - absf(wave)
					elevation = 14.0 + 15.0 * coarse + 4.0 * detail
					elevation += ridge * ridge * (53.0 + 21.0 * cos(z * 0.018) + coarse * 32.0)
				else:
					# Shallow grassland swells and occasional bluffs around the outer rim.
					elevation = 3.8 + 4.1 * coarse + 1.5 * sin(x * 0.033 + z * 0.017) + detail * 0.8
					elevation += smoothstep(0.26, 0.67, coarse) * 8.0
				var outer := smoothstep(650.0, 995.0, maxf(absf(x), absf(z)))
				elevation += outer * (82.0 if region == "peaks" else 24.0) * (0.84 + coarse * 0.44)
				height.set_pixel(i, j, Color(-0.15 + maxf(0.0, elevation) * outside * water_mask, 0, 0))
		var maps: Array[Image] = [height, null, null]
		terrain.data.import_images(maps, Vector3(-1536, 0, -1536))
		if terrain.data.get_region_count() != 16:
			quit(1)
			return
		DirAccess.make_dir_recursive_absolute(target)
		terrain.data.save_directory(target)
		print("CHECK: ", region, " regions ", terrain.data.get_region_count(), " gateway ", terrain.data.get_height(Vector3(610,0,0)))
		terrain.queue_free()
		await process_frame
	source.free()
	quit()
