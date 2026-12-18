extends SceneTree
## Scanner + sonar on stuck spots (gum, sticker, tape) in the house: prints the scan result, saves
## planos/prints/ui_scan_stuck.png (card) and ui_sonar_stuck.png (sonar marks).
func _initialize() -> void:
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	for w in room.find_children("ToolWheel", "", true, false):
		w.queue_free()
	var robot: Robot = room.robot
	robot.forced_input = Vector2.ZERO
	robot.global_position = Vector3(2.6, 0.0, 5.8)  # facing the sticker (z 6.7) and the gum
	robot.velocity = Vector3.ZERO
	robot.set("_heading", PI)  # -Z forward -> toward smaller z; flip to face +Z
	room.camera.set("_focus", robot.global_position)
	for i in 30:
		await process_frame
	var r := robot.scanner.scan()
	print("SCAN kind ", r.get("kind"), " title ", r.get("title"), " needs ", r.get("needs"), " scrub ", r.get("scrub"))
	for i in 90:
		await process_frame
	root.get_texture().get_image().save_png("res://planos/prints/ui_scan_stuck.png")
	robot.scanner._cool = 0.0
	robot._sonar_age = 100.0
	robot._try_sonar()
	for i in 60:
		await process_frame
	root.get_texture().get_image().save_png("res://planos/prints/ui_sonar_stuck.png")
	print("shot stuck")
	quit()
