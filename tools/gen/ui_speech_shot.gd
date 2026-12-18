extends SceneTree
## The robot's speech bubble (planos/prints/ui_speech*.png, crops): a message, then a long one,
## then the queue and the dedupe. bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 --audio-driver Dummy -s res://tools/gen/ui_speech_shot.gd

func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	var robot := room.robot
	for w in room.find_children("ToolWheel", "", true, false):
		w.queue_free()
	robot.forced_input = Vector2.ZERO
	room.camera.set("_focus", robot.global_position)
	var shots := [["Tanque vazio!", "ui_speech"], ["Módulo de pulo instalado!", "ui_speech_long"], ["Ferramenta não instalada!", "ui_speech_tool"]]
	for s: Array in shots:
		RobotSpeech.say(s[0])
		RobotSpeech.say(s[0])  # same text: ignored
		for i in 120:
			await process_frame
		var img := root.get_texture().get_image()
		var c := Vector2i(img.get_size() / 2)
		img.get_region(Rect2i(c.x - 300, c.y - 300, 700, 420)).save_png("res://planos/prints/%s.png" % s[1])
		for i in 130:
			await process_frame
	print("shot speech")
	quit()
