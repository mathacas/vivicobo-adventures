extends SceneTree
## Cleaning rules on the real test room: vacuum removes dust, the mop spends water, wets the
## floor and scrubs stains, the wet floor dries, the water station refills, the robot drives.
## Prints "RESULTADO: ok" or "FALHA <what>" lines.

var _fails := PackedStringArray()


func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	await process_frame
	await physics_frame
	var patch: FloorPatch = room.get_node("Floor_WoodFloor051")
	var p := patch.global_position
	var t := 1000.0

	var s0 := patch.sample(p, t)
	var f0 := patch.clean_fraction()
	for i in 30:
		patch.clean(p, 0.17, 0.05, false, 0.0, t)
	var s1 := patch.sample(p, t)
	_check(s1.x < s0.x * 0.2, "aspirar tira poeira (%.2f -> %.2f)" % [s0.x, s1.x])
	_check(patch.clean_fraction() > f0, "% limpo sobe")
	_check(s1.z == 0.0, "aspirar nao molha")

	# stain: find the dirtiest stain texel and mop it
	var q := _find_stain(patch)
	_check(q != Vector3.INF, "o chao tem mancha")
	if q != Vector3.INF:
		var g0 := patch.sample(q, t).y
		for i in 10:
			patch.clean(q, 0.17, 0.0, false, 0.0, t)
		_check(patch.sample(q, t).y == g0, "aspirar nao tira mancha")
		for i in 20:
			patch.clean(q, 0.17, 0.0, true, 0.05, t)
		var sq := patch.sample(q, t)
		_check(sq.y < g0 * 0.3, "pano tira mancha (%.2f -> %.2f)" % [g0, sq.y])
		_check(sq.z > 0.9, "pano molha")
		_check(patch.sample(q, t + 7.0).z < sq.z, "molhado seca")
		_check(patch.sample(q, t + 30.0).z == 0.0, "seca de vez")
		# wipe_dry: the passing cloth finishes old wet floor, never fresh wet; dirt untouched
		var tw := t + 50.0
		for i in 3:
			patch.clean(q, 0.17, 0.0, true, 0.05, tw)
		var dirt_w := patch.sample(q, tw)
		patch.wipe_dry(q, 0.17, tw + 1.0)
		_check(patch.sample(q, tw + 1.0).z > 0.85, "pano seco nao seca molhado novo")
		var t_old := tw + FloorPatch.DRY_SECONDS * 0.6
		patch.wipe_dry(q, 0.17, t_old)
		var so := patch.sample(q, t_old)
		_check(so.z == 0.0, "pano seco seca molhado velho (%.2f)" % so.z)
		_check(so.x == dirt_w.x and so.y == dirt_w.y, "pano seco nao mexe na sujeira")
		var ts := t_old + 40.0
		for i in 3:
			patch.clean(q, 0.17, 0.0, true, 0.05, ts, 0.0, &"desengordurante")
		var t_old2 := ts + FloorPatch.DRY_SECONDS * 0.6
		patch.wipe_dry(q, 0.17, t_old2)
		_check(patch.sample(q, t_old2).z > 0.2, "pano seco nao seca sabao")

	var robot := room.robot
	robot.forced_mop = true
	var w0 := robot.water
	robot.forced_input = Vector2(1, 0)
	var x0 := robot.global_position
	for i in 60:
		await physics_frame
	_check(robot.water < w0, "pano gasta agua (%.1f -> %.1f)" % [w0, robot.water])
	_check(robot.global_position.distance_to(x0) > 0.3, "robo anda")
	robot.forced_mop = false
	robot.forced_input = Vector2.ZERO
	var st: Node3D = room.get_node("WaterStation")
	robot.global_position = st.global_position
	robot.velocity = Vector3.ZERO
	var w1 := robot.water
	for i in 30:
		await physics_frame
	_check(robot.water > w1, "estacao enche a agua")

	for f in _fails:
		print("FALHA %s" % f)
	print("RESULTADO: %s" % ("ok" if _fails.is_empty() else "%d falhas" % _fails.size()))
	quit(0 if _fails.is_empty() else 1)


func _find_stain(patch: FloorPatch) -> Vector3:
	var best := Vector3.INF
	var top := 0.5
	for y in 40:
		for x in 40:
			var q := patch.global_position + Vector3((x / 39.0 - 0.5) * 1.6, 0, (y / 39.0 - 0.5) * 1.6)
			var g := patch.sample(q, 0.0).y
			if g > top:
				top = g
				best = q
	return best


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
