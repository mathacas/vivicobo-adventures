extends SceneTree
## The scanner cone at the game camera's own zoom and pitch, on several floors (planos/prints/scan_cam_*.png).
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 --audio-driver Dummy -s res://tools/gen/ui_scan_game_cam.gd

func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 30:
		await process_frame
	var robot := room.robot
	var cam: IsoCamera = room.camera
	print("CAM distance ", cam.distance, " fov ", cam.fov, " proj ", cam.projection, " size ", cam.size, " pos ", cam.global_position)
	var o := robot.global_position
	var spots := {"a": o, "b": o + Vector3(2.0, 0, 0.5), "c": o + Vector3(-1.5, 0, 2.0)}
	for key: String in spots:
		robot.global_position = spots[key]
		print("AT ", key, " ", robot.global_position)
		robot.velocity = Vector3.ZERO
		robot.set("_heading", PI * 0.5)
		cam.set("_focus", robot.global_position)
		for i in 40:
			await process_frame
		robot.scanner.scan()
		Input.action_press(GameInput.SCAN)
		for i in 70:
			await process_frame
		var img := root.get_texture().get_image()
		var c := Vector2i(img.get_size() / 2)
		img.get_region(Rect2i(c.x - 300, c.y - 220, 600, 400)).save_png("res://planos/prints/scan_cam_vk_%s.png" % key)
		Input.action_release(GameInput.SCAN)
		for i in 60:
			await process_frame
	print("shot cam")
	quit()
