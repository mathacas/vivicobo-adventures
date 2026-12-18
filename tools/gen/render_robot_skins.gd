extends SceneTree
## Contact sheet of the robot skins in the game (3 x 2 crops): roxo + the patterned skins.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_robot_skins.gd -- out=<abs png>

const SKINS := [&"roxo", &"granulado", &"bolinhas", &"listras", &"galaxia", &"metal"]
const CROP := Vector2i(560, 440)


func _initialize() -> void:
	var out := "res://planos/prints/robo_modelo/skins_jogo.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	var robot := room.robot
	room.hud.visible = false  # also hides the tool wheel (a plugged-in pad must not open it)
	room.hud.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := room.camera
	var spot := Vector3(-1.6, 0, -1.9)
	var cy: float = (cam as Node3D).global_rotation.y
	var sheet := Image.create(CROP.x * 3, CROP.y * 2, false, Image.FORMAT_RGBA8)
	for k in SKINS.size():
		robot.set_skin(SKINS[k])
		cam.distance = 1.15
		for i in 30:
			robot.global_position = spot
			robot.velocity = Vector3.ZERO
			robot.wheel_open = false
			robot.set("_heading", cy + PI + 0.45)
			robot.rotation.y = cy + PI + 0.45
			cam.set("_focus", spot)
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var c := img.get_size() / 2 - CROP / 2 + Vector2i(0, 20)
		sheet.blit_rect(img, Rect2i(c, CROP), Vector2i((k % 3) * CROP.x, (k / 3) * CROP.y))
	sheet.save_png(out)
	print("sheet ", out)
	quit()
