extends SceneTree
## Robot look-dev shots: the robot (water at 75%) in several spots of the test room (sunbeam,
## shade, next to toys, near the wall) plus a group shot of several robots, to judge the
## shell's reflections and the visor/gauge under different light.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_robots.gd -- dir=<abs folder>

const SPOTS := [
	["sol", Vector3(-1.6, 0, -1.9), 0.6],
	["sombra", Vector3(3.6, 0, 1.6), 2.2],
	["brinquedo", Vector3(0.75, 0, -1.05), -0.8],
	["parede", Vector3(2.6, 0, -2.55), 3.0],
]


func _initialize() -> void:
	var dir := "res://planos/prints"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	var robot := room.robot
	var cam := room.camera
	robot.water = robot.water_max * 0.75
	for s: Array in SPOTS:
		robot.global_position = s[1]
		robot.set("_heading", s[2])
		robot.velocity = Vector3.ZERO
		cam.set("_focus", robot.global_position)
		cam.distance = 1.5
		for i in 40:
			await process_frame
		_shot(dir + "/robo_%s.png" % s[0])
	# group: three more robots around the toy block, different headings and skins
	robot.global_position = Vector3(0.75, 0, -1.05)
	var extra := [[Vector3(0.3, 0, -0.95), 1.9, &"roxo"], [Vector3(-0.15, 0, -1.25), 0.3, &"branco"], [Vector3(0.1, 0, -0.55), 4.0, &"roxo"]]
	for e: Array in extra:
		var r := Robot.new()
		r.remove_from_group(&"robot")
		room.add_child(r)
		r.global_position = e[0]
		r.set("_heading", e[1])
		r.water = r.water_max * 0.4
		r.set_skin(e[2])
	cam.set("_focus", Vector3(0.3, 0, -1.0))
	cam.distance = 2.2
	for i in 40:
		await process_frame
	_shot(dir + "/robos_grupo.png")
	# visor lit green while scanning (close-up)
	robot.global_position = Vector3(-1.6, 0, -1.9)
	robot.set("_heading", cam.global_rotation.y + PI)  # visor toward the camera
	cam.set("_focus", robot.global_position)
	cam.distance = 0.75
	for i in 20:
		await process_frame
	_shot(dir + "/robo_olhos.png")
	(robot.get("_visor_mat") as ShaderMaterial).set_shader_parameter(&"eye_round", false)
	await process_frame
	_shot(dir + "/robo_olhos_ret.png")
	(robot.get("_visor_mat") as ShaderMaterial).set_shader_parameter(&"eye_round", true)
	robot.set("_blink_t", 0.06)
	await process_frame
	_shot(dir + "/robo_olhos_piscada.png")
	robot.scanner.scan()
	for i in 12:
		await process_frame
	_shot(dir + "/robo_olhos_scan.png")
	# body feel: brake hard after driving (nose dips, squash) and mid-turn (roll)
	robot.global_position = Vector3(-2.6, 0, 1.4)
	cam.distance = 1.6
	robot.forced_input = Vector2(1, 0)
	for i in 50:
		cam.set("_focus", robot.global_position)
		await physics_frame
	robot.forced_input = Vector2(0, -1)
	for i in 9:
		cam.set("_focus", robot.global_position)
		await physics_frame
	_shot(dir + "/robo_curva.png")
	robot.forced_input = Vector2.ZERO
	for i in 4:
		await physics_frame
	_shot(dir + "/robo_freio.png")
	# running: dust trail behind
	robot.forced_run = true
	robot.global_position = Vector3(1.0, 0, 1.2)
	robot.forced_input = Vector2(0, -1)
	for i in 45:
		cam.set("_focus", robot.global_position)
		await physics_frame
	_shot(dir + "/robo_correndo.png")
	robot.forced_run = false
	robot.forced_input = Vector2.ZERO
	# top screen icons (mop drop, scan waves), close from above
	robot.global_position = Vector3(1.0, 0, 0.6)
	robot.set("_heading", cam.global_rotation.y + PI)
	cam.set("_focus", robot.global_position)
	cam.distance = 0.9
	robot.forced_mop = true
	for i in 30:
		cam.set("_focus", robot.global_position)
		await physics_frame
	_shot(dir + "/robo_tela_agua.png")
	robot.forced_mop = false
	robot.scanner.scan()
	for i in 30:
		cam.set("_focus", robot.global_position)
		await process_frame
	_shot(dir + "/robo_tela_scan.png")
	quit()


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("shot ", path)
