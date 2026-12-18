extends SceneTree
## Scanner cone through the real F input while driving; prints the count of green cone pixels per sample.
func _green(img: Image) -> int:
	var n := 0
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			var c := img.get_pixel(x, y)
			if c.g > 0.75 and c.g > c.r * 1.15 and c.b < c.g * 0.7:
				n += 1
	return n

func _initialize() -> void:
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	print("DRIVER ", RenderingServer.get_current_rendering_driver_name(), " ", RenderingServer.get_video_adapter_name())
	var robot: Robot = room.robot
	for mode in ["still", "driving"]:
		robot.forced_input = Vector2(0, -1) if mode == "driving" else Vector2.ZERO
		var ev := InputEventAction.new()
		ev.action = GameInput.SCAN
		ev.pressed = true
		Input.parse_input_event(ev)
		for i in 90:
			await process_frame
			if i % 15 == 0:
				var img := root.get_texture().get_image()
				print("GREEN ", mode, " f", i, " ", _green(img), " pulse_visible ", robot.scanner._pulse.visible, " t ", robot.scanner._t)
				if i == 45:
					img.save_png("res://planos/prints/scan_input_%s.png" % mode)
		ev = InputEventAction.new()
		ev.action = GameInput.SCAN
		ev.pressed = false
		Input.parse_input_event(ev)
		for i in 80:
			await process_frame
	quit()
