extends SceneTree
## Contact sheet (5 x 3) of the billiard antenna tips 1-15 on the robot in the game, seen from the
## game camera with the robot's back toward it (the number faces back and up).
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_robot_billiard.gd -- out=<abs png> [turn=<rad>]

const CROP := Vector2i(300, 240)


func _initialize() -> void:
	var out := "res://planos/prints/robo_modelo/bilhar_jogo.png"
	var turn := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("turn="):
			turn = float(a.substr(5))
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	for act: StringName in InputMap.get_actions():  # real keys / pads never touch a render
		InputMap.action_erase_events(act)
	var robot := room.robot
	room.hud.visible = false
	room.hud.process_mode = Node.PROCESS_MODE_DISABLED
	var model: RobotModel = robot.get("_model")
	var cam := room.camera
	var spot := Vector3(-1.6, 0, -1.9)
	var cy: float = (cam as Node3D).global_rotation.y
	var sheet := Image.create(CROP.x * 5, CROP.y * 3, false, Image.FORMAT_RGBA8)
	for n in range(1, 16):
		model.set_accessory(&"antena", StringName("bola%d" % n))
		cam.distance = 1.1
		for i in 40:
			robot.global_position = spot
			robot.velocity = Vector3.ZERO
			robot.wheel_open = false
			robot.set("_heading", cy + turn)
			robot.rotation.y = cy + turn
			cam.set("_focus", spot + Vector3(0, 0.12, 0))
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var c := img.get_size() / 2 - CROP / 2 + Vector2i(0, 40)
		var k := n - 1
		sheet.blit_rect(img, Rect2i(c, CROP), Vector2i((k % 5) * CROP.x, (k / 5) * CROP.y))
	sheet.save_png(out)
	print("sheet ", out)
	quit()
