extends SceneTree

const Game = preload("res://forest_flight.tscn")
const Hud = preload("res://flight_hud.gd")

func _initialize() -> void:
	call_deferred("exercise_controls")

func exercise_controls() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	game.begin()
	await process_frame
	var hud: Control = game.game_hud
	if not check(hud.control_mode == Hud.ControlMode.AUTO and not hud.shows_touch_controls(), "Desktop Auto should hide the touch overlay"):
		return
	touch(0, Hud.JOY + Vector2(45, 0), true)
	if not check(hud.joystick.is_zero_approx(), "Desktop Auto should ignore the hidden joystick"):
		return
	hud.pause_game()
	touch(1, hud.setting_option(Hud.ControlMode.SHOW).get_center(), true)
	if not check(hud.shows_touch_controls() and paused, "Show should enable touch controls without closing settings"):
		return
	touch(1, Hud.RESUME_RECT.get_center(), true)
	if not check(not paused, "Tap Resume should unpause the game"):
		return
	touch(0, Hud.JOY + Vector2(50, -36), true)
	touch(1, Vector2(1149, 552), true)
	touch(2, Vector2(1031, 449), true)
	if not check(hud.joystick.x > 0.5 and hud.joystick.y < -0.35 and hud.actions.has("flap") and hud.actions.has("boost"), "Three simultaneous touches should steer, flap and boost"):
		return
	touch(1, Vector2(1149, 552), false)
	if not check(not hud.actions.has("flap") and hud.actions.has("boost") and not hud.joystick.is_zero_approx(), "Lifting one finger should leave the other controls held"):
		return
	touch(2, Vector2(1031, 449), true, true)
	if not check(not hud.actions.has("boost"), "A canceled touch should release its control"):
		return
	touch(0, Hud.JOY, false)
	touch(3, Vector2(700, 300), true)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = Vector2(740, 315)
	drag.relative = Vector2(40, 15)
	hud._input(drag)
	if not check(game.manual_camera and not is_zero_approx(game.orbit_yaw), "A drag in the open area should pan the camera"):
		return
	var prefs := ConfigFile.new()
	if not check(prefs.load(Hud.SETTINGS_PATH) == OK and prefs.get_value("controls", "touch_overlay") == Hud.ControlMode.SHOW, "The selected override should persist"):
		return
	hud.set_control_mode(Hud.ControlMode.AUTO)
	game.queue_free()
	await process_frame
	print("PASS: desktop Auto, touch joystick, multitouch, pause, and persisted controls.")
	quit()

func touch(index: int, at: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	event.canceled = canceled
	var game := root.get_node("ForestFlight")
	game.game_hud._input(event)

func check(ok: bool, message: String) -> bool:
	if not ok:
		printerr(message)
		quit(1)
	return ok
