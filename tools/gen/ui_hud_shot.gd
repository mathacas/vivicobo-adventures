extends SceneTree
## HUD screenshots (planos/prints/ui_*.png): HUD with a scan card (owned + missing), and the empty
## scan card with the gamepad hint.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 --audio-driver Dummy -s res://tools/gen/ui_hud_shot.gd

func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	room.hud.show_scan({"title": "Mancha de óleo", "surface": "Asfalto", "point": room.robot.global_position + Vector3(0.6, 0, 0), "needs": [
		{"id": &"pano", "name": "Pano", "owned": true}, {"id": &"desengordurante", "name": "Desengordurante", "owned": false}, {"id": &"cortador", "name": "Cortador", "owned": false}]})
	for i in 30:
		await process_frame
	_shot("res://planos/prints/ui_scan.png")
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_DPAD_UP
	press.pressed = true
	Input.parse_input_event(press)
	room.hud.show_scan({"title": "Chão limpinho", "surface": "Taco", "point": room.robot.global_position, "needs": []})
	for i in 30:
		await process_frame
	_shot("res://planos/prints/ui_scan_empty.png")
	quit()


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("shot ", path)
