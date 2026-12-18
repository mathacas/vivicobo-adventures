extends SceneTree
## Prints of the scrub / rug / dryer prototype on the house (planos/prints):
## esfregar_discos (side brushes out), tapete_espuma (soap dots + foam), tapete_encharcado (soaked,
## wet wheel tracks off it), tapete_secador (dryer blowing), tapete_seco (dry and done), roda_sabao / roda_cera (wheel callouts).
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_rug.gd -- dir=<abs folder>

var robot: Robot
var cam: IsoCamera


func _initialize() -> void:
	var dir := "res://planos/prints"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var room: Node3D = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	robot = room.robot
	cam = room.camera
	for act: StringName in InputMap.get_actions():  # real keys / pads never touch a render (Input.action_press still works)
		InputMap.action_erase_events(act)
	var rug: Rug
	for r: Rug in get_nodes_in_group(Rug.GROUP):
		if r.round_rug:
			rug = r
	var c := rug.global_position

	# 1) scrub: discs out, next to a wall (the front partition) on the living room floor
	_place(Vector3(-1.2, 0, 3.75), PI)  # facing +Z (the wall)
	robot.product = &"desengordurante"  # Sabão + square = Esfregar (the side brushes)
	robot.forced_scrub = true
	await _frames(50)
	cam.distance = 1.3
	await _frames(40)
	_shot(dir + "/esfregar_discos.png")
	_place(Vector3(-1.2, 0, 3.3), -PI * 0.5)  # facing +X: both discs visible from the camera
	await _frames(60)
	_shot(dir + "/esfregar_discos_lado.png")
	robot.forced_scrub = false

	# 2) rug foam: soap the whole rug (dots), scrub the near half into foam; robot scrubbing on it
	var pts := _grid(rug)
	for p in pts:
		rug.add_soap(p, 0.12, 0.7)
	for p in pts:
		if rug.to_local(p).x > -0.15:
			rug.scrub(p, 0.12, 0.6)
	robot.product = &"desengordurante"
	_place(c + Vector3(0.15, 0, 0.1), -PI * 0.5)
	robot.forced_scrub = true
	cam.distance = 2.0
	await _frames(70)
	_shot(dir + "/tapete_espuma.png")
	robot.forced_scrub = false

	# 3) scrub the rest, rinse it all: soaked and darker; drive off leaving wet wheel tracks
	for p in pts:
		rug.scrub(p, 0.12, 1.0)
	for k in 2:
		for p in pts:
			rug.rinse(p, 0.12, 1.0)
	robot.product = &"agua"
	_place(c + Vector3(0.2, 0, 0), -PI * 0.5)
	await _frames(5)
	robot.forced_input = _world_input(Vector2(1, 0))
	await _frames(80)
	robot.forced_input = Vector2.ZERO
	await _frames(20)
	var follow := cam.target
	cam.target = null  # frame the soaked rug and the wet tracks leaving it
	cam.set("_focus", (c + robot.global_position) * 0.5)
	cam.distance = 2.8
	await _frames(10)
	_shot(dir + "/tapete_encharcado.png")
	cam.target = follow
	cam.distance = 2.0

	# 4) the dryer: blowing over half of it
	robot.product = &"secador"
	_place(c + Vector3(-0.15, 0, 0.35), PI * 0.75)
	robot.forced_mop = true
	for p in pts:
		if rug.to_local(p).z > 0.2:
			rug.dry(p, 0.12, 1.0)
	await _frames(45)
	_shot(dir + "/tapete_secador.png")
	robot.forced_mop = false
	for p in pts:
		rug.dry(p, 0.12, 1.0)
	_place(c + Vector3(1.0, 0, 0.6), -PI * 0.25)
	await _frames(25)
	_shot(dir + "/tapete_seco.png")
	print("rug done=", rug.done, " stats=", rug.stats())

	# 4b) the scan card over a dirty rug shows the square (Esfregar)
	var run: Rug
	for r: Rug in get_nodes_in_group(Rug.GROUP):
		if not r.round_rug:
			run = r
	_place(run.global_position + Vector3(0, 0, 1.0), 0.0)
	var res := DirtKinds.result(&"tapete", "Corredor", robot.items)
	res["point"] = run.global_position + Vector3(0, 0, 0.4)
	res["radius"] = 0.1
	room.hud.show_scan(res)
	await _frames(40)
	_shot(dir + "/scan_tapete.png")
	room.hud.hide_scan()

	# 4b2) the next step after the scrub: foam on the rug -> "Enxaguar (Água)"
	var res2 := DirtKinds.result(&"espuma", "Corredor", robot.items)
	res2["point"] = run.global_position + Vector3(0, 0, 0.4)
	res2["radius"] = 0.1
	room.hud.show_scan(res2)
	await _frames(40)
	_shot(dir + "/scan_enxaguar.png")
	room.hud.hide_scan()

	# 4c) the hop (X): mid-air, stretched
	_place(c + Vector3(-1.2, 0, 0.6), -PI * 0.5)
	cam.distance = 1.6
	await _frames(30)
	robot.hop()
	await _frames(int((Robot.HOP_ANTIC + Robot.HOP_AIR * 0.3) * 60.0))
	_shot(dir + "/pulinho.png")
	await _frames(30)

	# 4d) wax in two steps on the Cantinho da cera: all waxed (milky), the left half polished (mirror)
	var wood: FloorPatch
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.wants_wax() and p.display_name == "Cantinho da cera":
			wood = p
	if wood:
		var wx := -wood.size.x * 0.5
		var wax_end := minf(wood.size.x * 0.5 - 1.5, 0.1)  # a bare strip on the right: the carried wax smear
		while wx <= wax_end:
			var wz := -wood.size.y * 0.5
			while wz <= wood.size.y * 0.5:
				var q := wood.global_position + Vector3(wx, 0, wz)
				wood.wax(q, 0.12, 1.0)
				if wx < 0.0:
					wood.polish(q, 0.12)
				wz += 0.08
			wx += 0.08
		robot.product = &"cera"
		_place(wood.global_position + Vector3(0.05, 0, 0.3), PI * 0.5)
		robot.forced_scrub = true
		cam.distance = 2.2
		await _frames(60)
		_shot(dir + "/cera_polir.png")
		# 4d2) carried wax: polish from the waxed part out onto the bare strip, a fading partial shine
		_place(wood.global_position + Vector3(wax_end - 0.35, 0, 0.0), -PI * 0.5)
		await _frames(20)
		for i in 150:
			robot.global_position.x += 0.012
			await physics_frame
		robot.forced_scrub = false
		print("wax carry after the drag: ", robot.wax_carry, " size ", wood.size)
		_place(wood.global_position + Vector3(wax_end + 0.7, 0, 0.75), 0.0)
		cam.set("_focus", wood.global_position + Vector3(wax_end + 0.6, 0, 0.0))
		cam.distance = 3.0
		await _frames(20)
		_shot(dir + "/cera_arrastada.png")
		robot.forced_scrub = false

	# 4e) Aspirar (Água + square): the dust around flows into the robot
	var dusty := _dusty_point()
	if not dusty.is_empty():
		robot.product = &"agua"
		_place(dusty[1] + Vector3(0.22, 0, 0), PI * 0.5)
		cam.distance = 2.0
		await _frames(30)
		robot.forced_scrub = true
		await _frames(30)
		_shot(dir + "/aspirar.png")
		await _frames(40)
		robot.forced_scrub = false
	# 4f) Soprador (Cortador + square): a radial puff
	robot.product = &"cortador"
	await _frames(20)
	robot.forced_scrub = true
	await _frames(17)
	_shot(dir + "/soprador.png")
	robot.forced_scrub = false
	robot.product = &"agua"
	# 4g) soapy scrub on plain floors: a suds trail (wood, then tile)
	var spots := []
	if wood:
		spots.append([wood.global_position + Vector3(-0.4, 0, -0.3), "espuma_chao_madeira"])
	if not dusty.is_empty():
		spots.append([dusty[1] + Vector3(0.1, 0, 0.0), "espuma_chao_piso"])
	for sp: Array in spots:
		robot.product = &"desengordurante"
		robot.tanks[&"desengordurante"] = robot.water_max
		_place(sp[0], PI * 0.5)
		cam.distance = 2.2
		robot.forced_scrub = true
		robot.forced_input = _world_input(Vector2(0, 1))
		await _frames(50)
		robot.forced_input = Vector2.ZERO
		await _frames(25)
		_shot(dir + "/%s.png" % sp[1])
		robot.forced_scrub = false
	# 4h) the sonar ring runs over the rug too
	robot.product = &"agua"
	_place(c + Vector3(-0.95, 0, 0.0), -PI * 0.5)
	cam.distance = 3.0
	await _frames(20)
	robot.call(&"_try_sonar")
	await _frames(22)
	_shot(dir + "/sonar_tapete.png")
	await _frames(60)
	# 5) the product wheel: the pointed slice's callout (square left, circle right), two selections
	var wheels := get_root().find_children("*", "ToolWheel", true, false)
	for pick: Array in [[&"desengordurante", "roda_sabao", &"ps"], [&"cera", "roda_cera", &"xbox"], [&"secador", "roda_secador", &"keys"]]:
		for wh: Node in wheels:
			wh.set(&"force_pad_family", pick[2])
		robot.product = pick[0]
		await _frames(3)
		Input.action_press(GameInput.TOOL_WHEEL)
		await _frames(30)
		_shot(dir + "/%s.png" % pick[1])
		Input.action_release(GameInput.TOOL_WHEEL)
		await _frames(20)
	quit()


func _place(p: Vector3, heading: float) -> void:
	robot.global_position = p
	robot.velocity = Vector3.ZERO
	robot.set(&"_heading", heading)
	robot.rotation.y = heading
	cam.set("_focus", p)


## World direction (x, z) -> camera-relative stick input.
func _world_input(w: Vector2) -> Vector2:
	return w.rotated(cam.global_rotation.y)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _grid(rug: Rug) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var h := rug.size * 0.5 + Vector2(0.06, 0.06)
	var x := -h.x
	while x <= h.x:
		var z := -h.y
		while z <= h.y:
			out.append(rug.to_global(Vector3(x, 0, z)))
			z += 0.06
		x += 0.06
	return out


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("shot ", path)


## [patch, point] of thick dust on a plain floor away from rugs.
func _dusty_point() -> Array:
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.grass or p.done:
			continue
		for y in 24:
			for x in 24:
				var q := p.global_position + Vector3((x / 23.0 - 0.5) * p.size.x * 0.6, 0, (y / 23.0 - 0.5) * p.size.y * 0.6)
				if p.sample(q, 0.0).x > 0.7 and Rug.at(self, q, 0.6) == null:
					return [p, q]
	return []
