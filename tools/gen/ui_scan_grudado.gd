extends SceneTree
## Scan card for sticky stuff (Thinner icon + the square "Raspar" hint): planos/prints/ui_scan_grudado.png
func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	for w in room.find_children("ToolWheel", "", true, false):
		w.queue_free()
	room.hud.show_scan({"title": "Chiclete e adesivo", "point": room.robot.global_position + Vector3(0, 0, -0.6), "radius": 0.3,
		"needs": [{"id": &"thinner", "name": "Thinner", "owned": true}], "scrub": "Raspar"})
	for i in 60:
		await process_frame
	root.get_texture().get_image().get_region(Rect2i(380, 120, 520, 420)).save_png("res://planos/prints/ui_scan_grudado.png")
	print("shot grudado")
	quit()
