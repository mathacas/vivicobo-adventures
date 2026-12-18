extends SceneTree
## Contact sheet (4 x 3) of body looks in the game: colour x finish x pattern (RobotModel.set_body).
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_robot_body.gd -- out=<abs png>

const LOOKS := [
	[&"roxo", &"plastico", &"lisa"], [&"rosa", &"fosco", &"bolinhas"], [&"azul", &"plastico", &"listras"],
	[&"amarelo", &"fosco", &"xadrez"], [&"verde", &"fosco", &"camuflado"], [&"branco", &"plastico", &"salpicado"],
	[&"marinho", &"plastico", &"galaxia"], [&"cinza", &"metal", &"lisa"], [&"laranja", &"metal", &"listras"],
	[&"menta", &"plastico", &"bolinhas"], [&"preto", &"fosco", &"salpicado"], [&"roxo", &"metal", &"galaxia"],
]
const CROP := Vector2i(420, 300)


func _initialize() -> void:
	var out := "res://planos/prints/robo_modelo/corpo_combos.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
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
	model.set_accessory(&"chapeu", null)
	model.set_accessory(&"antena", null)
	var cam := room.camera
	var spot := Vector3(-1.6, 0, -1.9)
	var cy: float = (cam as Node3D).global_rotation.y
	var sheet := Image.create(CROP.x * 4, CROP.y * 3, false, Image.FORMAT_RGBA8)
	for k in LOOKS.size():
		var l: Array = LOOKS[k]
		model.set_body(RobotModel.BODY_COLORS[l[0]][0], l[1], l[2])
		cam.distance = 1.3
		for i in 30:
			robot.global_position = spot
			robot.velocity = Vector3.ZERO
			robot.set("_heading", cy + PI + 0.9)
			robot.rotation.y = cy + PI + 0.9
			cam.set("_focus", spot)
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var c := img.get_size() / 2 - CROP / 2 + Vector2i(0, -20)
		sheet.blit_rect(img, Rect2i(c, CROP), Vector2i((k % 4) * CROP.x, (k / 4) * CROP.y))
	sheet.save_png(out)
	print("sheet ", out)
	quit()
