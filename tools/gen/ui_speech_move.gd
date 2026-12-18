extends SceneTree
## Speech bubble while the robot drives: prints the bubble's screen delta per frame (should be smooth).
func _initialize() -> void:
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	var robot: Robot = room.robot
	var sp: RobotSpeech = room.hud.get_node("RobotSpeech")
	robot.forced_input = Vector2(0, -1)
	RobotSpeech.say("Tanque vazio!")
	var prev := Vector2.ZERO
	var line := ""
	var maxd := 0.0
	var prevd := 0.0
	var maxj := 0.0
	for i in 90:
		await process_frame
		var d := sp.position - prev
		prev = sp.position
		if i > 25:
			maxd = maxf(maxd, d.length())
			maxj = maxf(maxj, absf(d.length() - prevd))
			prevd = d.length()
		if i % 6 == 0:
			line += "%.0f " % d.length()
		if i == 60:
			root.get_texture().get_image().get_region(Rect2i(340, 80, 600, 400)).save_png("res://planos/prints/ui_speech_white.png")
	print("MOVE delta/frame: ", line)
	print("MOVE max delta ", maxd, " max change of delta ", maxj)
	quit()
