extends SceneTree

func _initialize() -> void:
	var file := FileAccess.open(OS.get_environment("FOREST_FLIGHT_NOTICE_PATH"), FileAccess.WRITE)
	if file == null:
		push_error("Unable to create the release notices.")
		quit(1)
		return
	file.store_line("Forest Flight — Godot Engine and third-party notices")
	file.store_line("This build uses Godot %s." % Engine.get_version_info()["string"])
	file.store_line("\nGodot Engine")
	file.store_line(Engine.get_license_text())
	file.store_line("\nThird-party copyrights")
	for component in Engine.get_copyright_info():
		file.store_line("\n" + str(component["name"]))
		for part in component["parts"]:
			for line in part["copyright"]:
				file.store_line(str(line))
			file.store_line("License: " + str(part["license"]))
	file.store_line("\nThird-party license texts")
	var licenses := Engine.get_license_info()
	for license_name in licenses:
		file.store_line("\n" + license_name)
		file.store_line(licenses[license_name])
	for path in [
		"res://forest_assets/LICENSE.txt",
		"res://forest_assets/README.md",
		"res://addons/terrain_3d/LICENSE.txt",
		"res://addons/sky_3d/LICENSE.txt",
		"res://addons/sky_3d/shaders/LICENSE",
		"res://addons/sky_3d/assets/thirdparty/textures/moon/LICENSE.md",
		"res://addons/sky_3d/assets/thirdparty/textures/milkyway/LICENSE.md",
	]:
		file.store_line("\n" + path)
		file.store_line(FileAccess.get_file_as_string(path))
	file.close()
	quit()
