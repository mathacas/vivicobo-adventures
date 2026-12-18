extends SceneTree
## Robot model look-dev: game-camera shots of the robot (purple, white, eyes close-up, scanner
## lit, hard brake), to compare the procedural body against the Blender model (RobotModel).
## Position and heading are held every frame (a plugged-in pad must not move the robot).
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_robot_model.gd -- dir=<abs folder> tag=<prefix>

var robot: Robot
var cam: Node


func _initialize() -> void:
	var dir := "res://planos/prints"
	var tag := "robo_modelo"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
		if a.begins_with("tag="):
			tag = a.substr(4)
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	robot = room.robot
	cam = room.camera
	robot.water = robot.water_max * 0.75
	var spot := Vector3(-1.6, 0, -1.9)
	var cy: float = (cam as Node3D).global_rotation.y
	# heading cy + PI turns the face (-Z) toward the camera
	await _hold(spot, cy + PI + 0.7, 1.2, 40)
	_shot(dir + "/%s_jogo.png" % tag)
	await _hold(spot, cy + PI + 0.45, 0.8, 20)
	_shot(dir + "/%s_perto.png" % tag)
	robot.set_skin(&"branco")
	await _hold(spot, cy + 0.6, 0.8, 20)
	_shot(dir + "/%s_branco.png" % tag)
	robot.set_skin(&"roxo")
	robot.scanner.scan()
	await _hold(spot, cy + PI, 0.8, 12)
	_shot(dir + "/%s_scan.png" % tag)
	await _hold(spot, cy + PI, 0.8, 60)
	# scrub: Sabão + SQUARE, the side discs swing out
	robot.product = &"desengordurante"
	robot.forced_scrub = true
	await _hold(spot, cy + PI + 0.5, 0.9, 40)
	_shot(dir + "/%s_esfregar.png" % tag)
	robot.forced_scrub = false
	await _hold(spot, cy + PI + 0.5, 0.9, 40)
	# polish: Cera + SQUARE, hop onto the pad (mid-pop and settled)
	robot.product = &"cera"
	robot.forced_scrub = true
	await _hold(spot, cy + PI + 0.5, 0.9, 13)
	_shot(dir + "/%s_polir_pulo.png" % tag)
	await _hold(spot, cy + PI + 0.5, 0.9, 50)
	_shot(dir + "/%s_polir.png" % tag)
	robot.forced_scrub = false
	robot.product = &"agua"
	await _hold(spot, cy + PI + 0.5, 0.9, 40)
	# hard brake: squash and lean
	robot.global_position = Vector3(-2.6, 0, 1.4)
	cam.distance = 1.0
	robot.forced_input = Vector2(1, 0)
	for i in 50:
		cam.set("_focus", robot.global_position)
		await physics_frame
	robot.forced_input = Vector2.ZERO
	for i in 4:
		await physics_frame
	_shot(dir + "/%s_freio.png" % tag)
	quit()


func _hold(pos: Vector3, heading: float, dist: float, frames: int) -> void:
	cam.distance = dist
	for i in frames:
		robot.global_position = pos
		robot.velocity = Vector3.ZERO
		robot.set("_heading", heading)
		robot.rotation.y = heading
		cam.set("_focus", pos)
		await process_frame


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("shot ", path)
