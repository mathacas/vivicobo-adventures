extends SceneTree
## Contact sheet of the robot accessories in the game (3 x 2 crops): each hat with an antenna on a mount
## (left / centre / right), and the
## last cell caught right after a hard stop (the antenna's follow-through wobble). Prints the antenna tilt.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_robot_accessories.gd -- out=<abs png>

const LOOKS := [
	[&"bone", &"bola", &"left"], [&"cartola", &"bola8", &"center"], [&"festa", &"pato", &"right"],
	[&"natal", &"estrela", &"duas"], [&"pato", &"bola12", &"right"], [null, &"bola", &"center"],
]
const CROP := Vector2i(560, 440)


func _initialize() -> void:
	var out := "res://planos/prints/robo_modelo/acessorios_jogo.png"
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
	var cam := room.camera
	var spot := Vector3(-1.6, 0, -1.9)
	var cy: float = (cam as Node3D).global_rotation.y
	var sheet := Image.create(CROP.x * 3, CROP.y * 2, false, Image.FORMAT_RGBA8)
	for k in LOOKS.size():
		model.set_accessory(&"chapeu", LOOKS[k][0])
		model.set_accessory(&"antena", LOOKS[k][1])
		if LOOKS[k][2] == &"duas":
			model.set_accessory_mounts(&"antena", [&"left", &"right"])
		else:
			model.set_accessory_mount(&"antena", LOOKS[k][2])
		cam.distance = 1.2
		var last := k == LOOKS.size() - 1
		if last:  # drive across, then a hard stop in front of the camera
			robot.global_position = spot + Vector3(-0.9, 0, 0).rotated(Vector3.UP, cy)
			robot.velocity = Vector3.ZERO
			for i in 50:
				robot.forced_input = Vector2(1, 0)
				robot.forced_run = true
				cam.set("_focus", robot.global_position)
				await process_frame
			robot.forced_input = Vector2.ZERO
			robot.forced_run = false
			for i in 7:
				cam.set("_focus", robot.global_position)
				await process_frame
			var sp := model.find_child("AntennaSpring", true, false) as AntennaSpring
			print("antenna bend after the stop: ", rad_to_deg(sp.tip_bend()) if sp else -1.0)
		else:
			for i in 40:
				robot.global_position = spot
				robot.velocity = Vector3.ZERO
				robot.wheel_open = false
				robot.set("_heading", cy + PI + 1.5)
				robot.rotation.y = cy + PI + 1.5
				cam.set("_focus", spot)
				await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var c := img.get_size() / 2 - CROP / 2 + Vector2i(0, -45)
		sheet.blit_rect(img, Rect2i(c, CROP), Vector2i((k % 3) * CROP.x, (k / 3) * CROP.y))
	sheet.save_png(out)
	print("sheet ", out)
	quit()
