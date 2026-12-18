extends SceneTree
## Contact sheet (3 x 2) of the newer accessories in the game: spoiler + wings, balloons, flags (Brasil,
## corrida, Japão), and the last cells while driving (flag streaming, balloons trailing, wings flapping).
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_robot_extras.gd -- out=<abs png>

const LOOKS := [  # [chapeu, antena, mount, traseira, asas, drive]
	[null, null, &"center", &"aerofolio", &"aviao", false], [&"baloes", null, &"center", null, &"morcego", false],
	[null, &"bandeira_brasil", &"center", null, null, false], [null, &"bandeira_corrida", &"duas", &"aerofolio", null, false],
	[&"baloes", &"bandeira_japao", &"left", null, &"anjo", true], [null, &"bandeira_brasil", &"center", &"aerofolio", &"anjo", true],
]
const CROP := Vector2i(560, 440)


func _initialize() -> void:
	var out := "res://planos/prints/acessorios/extras.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	for act: StringName in InputMap.get_actions():
		InputMap.action_erase_events(act)
	var robot := room.robot
	room.hud.visible = false
	room.hud.process_mode = Node.PROCESS_MODE_DISABLED
	var model: RobotModel = robot.get("_model")
	var cam := room.camera
	var spot := Vector3(-1.6, 0, -1.9)
	var cy: float = (cam as Node3D).global_rotation.y
	var sheet := Image.create(CROP.x * 3, CROP.y * 2, false, Image.FORMAT_RGBA8)
	for k in LOOKS.size():
		var l: Array = LOOKS[k]
		if l[2] == &"duas":
			model.set_accessory_mounts(&"antena", [&"left", &"right"])
		else:
			model.set_accessory_mount(&"antena", l[2])
		model.set_accessory(&"chapeu", l[0])
		model.set_accessory(&"antena", l[1])
		model.set_accessory(&"traseira", l[3])
		model.set_accessory(&"asas", l[4])
		cam.distance = 1.5
		if l[5]:
			robot.global_position = spot + Vector3(-1.2, 0, 0).rotated(Vector3.UP, cy)
			robot.velocity = Vector3.ZERO
			for i in 70:
				robot.forced_input = Vector2(1, 0)
				robot.forced_run = true
				cam.set("_focus", robot.global_position)
				await process_frame
			robot.forced_input = Vector2.ZERO
			robot.forced_run = false
		else:
			for i in 50:
				robot.global_position = spot
				robot.velocity = Vector3.ZERO
				robot.set("_heading", cy + PI + 2.2)
				robot.rotation.y = cy + PI + 2.2
				cam.set("_focus", spot)
				await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var c := img.get_size() / 2 - CROP / 2 + Vector2i(0, -60)
		sheet.blit_rect(img, Rect2i(c, CROP), Vector2i((k % 3) * CROP.x, (k / 3) * CROP.y))
	sheet.save_png(out)
	print("sheet ", out)
	quit()
