extends SceneTree
## Close-up strip (4 headings) of one body look, to check a pattern over lid, shoulder and walls.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_robot_pattern.gd -- out=<abs png> color=amarelo finish=fosco pattern=xadrez dist=0.9

const CROP := Vector2i(420, 340)


func _initialize() -> void:
	var out := "res://planos/prints/robo_modelo/padrao.png"
	var col := &"amarelo"
	var fin := &"fosco"
	var pat := &"xadrez"
	var dist := 0.9
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("color="): col = StringName(a.substr(6))
		elif a.begins_with("finish="): fin = StringName(a.substr(7))
		elif a.begins_with("pattern="): pat = StringName(a.substr(8))
		elif a.begins_with("dist="): dist = float(a.substr(5))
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
	model.set_accessory(&"chapeu", null)
	model.set_accessory(&"antena", null)
	model.set_body(RobotModel.BODY_COLORS[col][0], fin, pat)
	var cam := room.camera
	var spot := Vector3(-1.6, 0, -1.9)
	var cy: float = (cam as Node3D).global_rotation.y
	var sheet := Image.create(CROP.x * 4, CROP.y, false, Image.FORMAT_RGBA8)
	for k in 4:
		cam.distance = dist
		for i in 30:
			robot.global_position = spot
			robot.velocity = Vector3.ZERO
			robot.set("_heading", cy + PI + 0.9 + k * PI * 0.5)
			robot.rotation.y = cy + PI + 0.9 + k * PI * 0.5
			cam.set("_focus", spot)
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var c := img.get_size() / 2 - CROP / 2 + Vector2i(0, -20)
		sheet.blit_rect(img, Rect2i(c, CROP), Vector2i(k * CROP.x, 0))
	sheet.save_png(out)
	print("sheet ", out)
	quit()
