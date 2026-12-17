extends SceneTree
## Real scan of the oil on the asphalt, shot after the pulse reached it, with both tail joins
## (planos/prints/scan_tail_round.png, scan_tail_straight.png; scan.png = the default).
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 --audio-driver Dummy -s res://tools/gen/ui_scan_live.gd

func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	var robot := room.robot
	robot.global_position = Vector3(-4.6, 0, 2.0)
	robot.forced_input = Vector2(1, 0)
	for i in 12:
		await physics_frame
	robot.forced_input = Vector2.ZERO
	room.camera.set("_focus", robot.global_position)
	room.camera.distance = 2.6
	for i in 10:
		await process_frame
	robot.scanner.scan()
	for i in 60:
		await process_frame
	var card: ScanCard = room.hud.find_child("ScanCard", true, false)
	for round_join: bool in [false, true]:
		card.tail_join_rounded = round_join
		for i in 3:
			await process_frame
		var shot := root.get_texture().get_image()
		shot.save_png("res://planos/prints/scan_tail_%s.png" % ("round" if round_join else "straight"))
		if round_join:
			shot.save_png("res://planos/prints/scan.png")
	print("shot scan")
	quit()
