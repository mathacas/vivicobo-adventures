extends SceneTree
## The scanner pulse next to walls and props (planos/prints/scan_wall.png, scan_box.png; crops).
## Args: wall=x,z,yaw  box=x,z,yaw (yaw 0 = facing -Z). Defaults are near the back wall and a block.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 --audio-driver Dummy -s res://tools/gen/ui_scan_walls.gd -- wall=-0.5,-2.2,0

func _initialize() -> void:
	var spots := {"scan_wall": Vector3(3.2, -2.4, 0.0), "scan_box": Vector3(0.3, 1.3, 0.0), "scan_rug": Vector3(-2.9, 0.2, 1.5708)}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2 and spots.has("scan_" + kv[0]):
			var v := kv[1].split(",")
			spots["scan_" + kv[0]] = Vector3(float(v[0]), float(v[1]), float(v[2]))
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	# a plain test block 0.55 m ahead of the box spot (the room has too much furniture to rely on)
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.5, 0.5, 0.5)
	shape.shape = bs
	block.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	mesh.mesh = bm
	block.add_child(mesh)
	room.add_child(block)
	block.global_position = Vector3(0.3, 0.25, 0.55)
	for shot: String in spots:
		var s: Vector3 = spots[shot]
		await _shoot(room, Vector3(s.x, 0.0, s.y), s.z, shot)
	quit()


func _shoot(room: TestRoom, at: Vector3, yaw: float, shot: String) -> void:
	var robot := room.robot
	robot.global_position = at
	robot.velocity = Vector3.ZERO
	robot.set("_heading", yaw)
	robot.rotation.y = yaw
	robot.forced_input = Vector2.ZERO
	room.camera.set("_focus", robot.global_position)
	room.camera.distance = 2.6
	for i in 20:
		await process_frame
	robot.scanner.scan()
	Input.action_press(GameInput.SCAN)  # held: the cone stays open for the shot
	for i in 70:
		await process_frame
	var img := root.get_texture().get_image()
	var c := img.get_size() / 2
	img.get_region(Rect2i(c.x - 360, c.y - 270, 720, 440)).save_png("res://planos/prints/%s.png" % shot)
	Input.action_release(GameInput.SCAN)
	for i in 80:
		await process_frame
	print("shot ", shot)
