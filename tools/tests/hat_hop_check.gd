extends SceneTree
## Hat on a hop (RobotModel._tick_hat): it pops clearly off the lid (> 2 cm), counter-tilts against the
## body's pitch, lands after the robot and settles to its exact rest. Prints HAT: ok / FAIL.
## bash tools/gpc/qa/godot.sh --headless --fixed-fps 60 -s res://tools/tests/hat_hop_check.gd
func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	for act: StringName in InputMap.get_actions():
		InputMap.action_erase_events(act)
	var robot := room.robot
	var model: RobotModel = robot.get("_model")
	model.set_accessory(&"chapeu", &"cartola")
	robot.items[&"suspensao"] = true
	for i in 40:
		await process_frame
	robot.hop()
	var top := 0.0
	var land_robot := -1
	var land_hat := -1
	var tilt_x := 0.0
	var corr := 0.0
	var max_tilt := 0.0
	var pitch_at := 0.0
	for i in 90:
		await process_frame
		var hs: Dictionary = model.hat_state()
		top = maxf(top, hs.h)
		var pitch: float = robot.get("_hop_pitch")
		corr += pitch * (hs.tilt as Vector2).x
		max_tilt = maxf(max_tilt, absf((hs.tilt as Vector2).x))
		if absf(pitch) > absf(pitch_at):
			pitch_at = pitch
			tilt_x = (hs.tilt as Vector2).x
		if land_robot < 0 and i > 3 and float(robot.get("_hop_t")) < 0.0:
			land_robot = i
		if land_hat < 0 and i > 3 and hs.h <= 0.0 and top > 0.0:
			land_hat = i
	for i in 120:
		await process_frame
	var end: Dictionary = model.hat_state()
	# counter: in the mount frame the hat turns against the body's Euler pitch (level = -pitch) and further
	# (past level: it leans the other way in the world)
	var counter := corr < 0.0 and max_tilt > absf(pitch_at)
	var ok: bool = top > 0.02 and counter and land_hat > land_robot and end.h == 0.0 and (end.tilt as Vector2).length() < 0.01
	print("HAT: %s lift %.1f cm, body pitch %.2f -> hat tilt max %.2f, robot lands f%d, hat f%d, rest tilt %.3f" % [
		"ok" if ok else "FAIL", top * 100.0, pitch_at, max_tilt, land_robot, land_hat, (end.tilt as Vector2).length()])
	quit()
