extends SceneTree
## Hats in the customizer preview (its own studio light) and in the game room, side by side per hat:
## top row customizer, bottom row game. -- out=<abs png>
const HATS := [&"bone", &"cartola", &"festa", &"natal", &"pato"]
const CROP := Vector2i(300, 260)


func _initialize() -> void:
	var out := "res://planos/prints/acessorios/chapeus_jogo_custom.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	var sheet := Image.create(CROP.x * HATS.size(), CROP.y * 2, false, Image.FORMAT_RGBA8)
	await _game_row(sheet)
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	for w in room.find_children("ToolWheel", "", true, false):
		w.queue_free()
	var robot: Robot = room.robot
	robot.forced_input = Vector2.ZERO
	for st in get_nodes_in_group(&"water_station"):
		robot.global_position = (st as Node3D).global_position + Vector3(-0.3, 0, 0)
	robot.velocity = Vector3.ZERO
	for i in 20:
		await process_frame
	# customizer: grab its preview viewport directly
	var cz: RobotCustomizer = room.hud.find_children("*", "RobotCustomizer", true, false)[0]
	var ev := InputEventAction.new()
	ev.action = GameInput.CUSTOMIZE
	ev.pressed = true
	Input.parse_input_event(ev)
	for i in 30:
		await process_frame
	var vp: SubViewport = cz.get("_vp")
	var pm: RobotModel = cz.get("_model")
	pm.set_accessory(&"antena", null)
	for k in HATS.size():
		pm.set_accessory(&"chapeu", HATS[k])
		cz.set("_spin", 0.6)
		for i in 40:
			await process_frame
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var bg := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		bg.fill(Color(0.93, 0.9, 0.97))
		bg.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		var s := bg.get_size()
		var r := Rect2i(Vector2i(787 - 260, 493 - 230), Vector2i(520, 450))
		var c := bg.get_region(r)
		c.resize(CROP.x, CROP.y)
		sheet.blit_rect(c, Rect2i(Vector2i.ZERO, CROP), Vector2i(k * CROP.x, 0))
	print("custom done ", vp.size)
	sheet.save_png(out)
	print("sheet ", out)
	quit()


## Bottom row: the test room, game camera, robot turned a little to show the hat in 3/4.
func _game_row(sheet: Image) -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	var robot := room.robot
	robot.forced_input = Vector2.ZERO
	room.hud.visible = false
	var model: RobotModel = robot.get("_model")
	model.set_accessory(&"antena", null)
	var cam := room.camera
	var spot := Vector3(-1.6, 0, -1.9)
	var cy: float = (cam as Node3D).global_rotation.y
	for k in HATS.size():
		model.set_accessory(&"chapeu", HATS[k])
		cam.distance = 1.1
		for i in 40:
			robot.global_position = spot
			robot.velocity = Vector3.ZERO
			robot.set("_heading", cy + PI + 0.6)
			robot.rotation.y = cy + PI + 0.6
			cam.set("_focus", spot)
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var c := img.get_region(Rect2i(img.get_size() / 2 - Vector2i(260, 300), Vector2i(520, 450)))
		c.resize(CROP.x, CROP.y)
		sheet.blit_rect(c, Rect2i(Vector2i.ZERO, CROP), Vector2i(k * CROP.x, CROP.y))
	room.queue_free()
	await process_frame
