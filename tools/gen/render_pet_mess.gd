extends SceneTree
## PetMess check + prints (planos/prints/pet_*.png): a cat's hair, tufts and muddy prints on the
## clean "Cantinho da cera" of the house. Checks by number (prints CHECK lines, exit 1 on failure):
## the plain vacuum eats strands and leaves prints; the wet mop wipes prints; the bow wave pushes a
## tuft; Aspirar eats it.
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_pet_mess.gd -- dir=<abs folder> [noshots=1]

var robot: Robot
var cam: IsoCamera
var fails := 0
var shots := true


func _initialize() -> void:
	var dir := "res://planos/prints"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
		if a == "noshots=1":
			shots = false
	var room: Node3D = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	robot = room.robot
	cam = room.camera
	cam.target = null  # framed by hand (_focus)
	for act: StringName in InputMap.get_actions():
		InputMap.action_erase_events(act)
	robot.global_position = Vector3(-3, 0, 2)  # out of the way while it scatters
	await physics_frame
	var mess := PetMess.attach_room(room, "Cantinho da cera", &"gato", 8)  # seed 8: orange coat
	for i in 10:
		await physics_frame
	var k0 := mess.kinds_left()
	print("PET total=%d %s" % [mess.total(), k0])
	print("PET colour0 ", mess._t_mm.multimesh.get_instance_color(0), " ", mess._s_mm.multimesh.get_instance_color(0), " coat ", mess.coat)
	_check("scattered", k0[&"pelo"] > 40 and k0[&"bolinha"] >= 2 and k0[&"patinha"] >= 10)
	cam.set("_focus", Vector3(3.25, 0, 3.0))
	cam.distance = 3.2
	await _frames(30)
	_shot(dir + "/pet_visao.png")
	cam.distance = 1.2
	cam.set("_focus", mess._p_pos[4])
	await _frames(30)
	_shot(dir + "/pet_perto.png")

	# 1) dry vacuum along the walk: strands go, prints stay
	var walk: PackedVector3Array = mess._spec["paths"][0]
	robot.product = &"agua"
	await _drive(walk, false)
	var k1 := mess.kinds_left()
	print("PET after vacuum %s" % k1)
	_check("vacuum eats strands", k1[&"pelo"] < k0[&"pelo"])
	_check("vacuum leaves prints", k1[&"patinha"] == k0[&"patinha"])

	# 2) wet mop along the same walk: prints go
	robot.forced_mop = true
	await _drive(walk, true)
	await _drive(walk, true)
	robot.forced_mop = false
	await _frames(30)
	var k2 := mess.kinds_left()
	print("PET after mop %s" % k2)
	_check("mop wipes prints", k2[&"patinha"] <= k0[&"patinha"] / 4)

	# 3) a tuft: driving at it pushes it; Aspirar eats it
	var ti := -1
	for i in mess._t_pos.size():
		if mess._t_t[i] < 0.0:
			ti = i
			break
	if ti >= 0:
		var tp := mess._t_pos[ti]
		var from := Vector3(tp.x - 0.45, 0, tp.z)
		_place(from, -PI * 0.5)  # facing +X, at the tuft
		await _frames(10)
		robot.forced_input = _world_input(Vector2(1, 0))
		await _frames(30)
		robot.forced_input = Vector2.ZERO
		var moved := Vector2(mess._t_pos[ti].x - tp.x, mess._t_pos[ti].z - tp.z).length()
		print("PET tuft pushed %.3f m, alive=%s" % [moved, mess._t_t[ti] < 0.0])
		_check("bow wave pushes tuft", moved > 0.05 or mess._t_t[ti] >= 0.0)
		await _frames(30)
		tp = mess._t_pos[ti]
		_place(Vector3(tp.x - 0.4, 0, tp.z), -PI * 0.5)
		robot.forced_scrub = true  # Água + SQUARE = Aspirar
		await _frames(90)
		robot.forced_scrub = false
		print("PET tuft after aspirar alive=%s" % [mess._t_t[ti] < 0.0])
		_check("aspirar eats tuft", mess._t_t[ti] >= 0.0)
	cam.distance = 3.2
	cam.set("_focus", Vector3(3.25, 0, 3.0))
	_place(Vector3(2.2, 0, 3.6), 0.0)
	await _frames(40)
	_shot(dir + "/pet_depois.png")
	print("PET fraction %.2f" % mess.fraction())
	print("PET RESULT: %s" % ("ok" if fails == 0 else "%d falha(s)" % fails))
	quit(1 if fails else 0)


func _check(what: String, ok: bool) -> void:
	print("CHECK %s %s" % ["ok   " if ok else "FALHA", what])
	if not ok:
		fails += 1


## Drive through the points (steering by forced input), a print-sized tolerance at each.
func _drive(pts: PackedVector3Array, _wet: bool) -> void:
	_place(pts[0], 0.0)
	await _frames(5)
	for p in pts:
		var guard := 0
		while Vector2(p.x - robot.global_position.x, p.z - robot.global_position.z).length() > 0.08 and guard < 240:
			var d := Vector2(p.x - robot.global_position.x, p.z - robot.global_position.z).normalized()
			robot.forced_input = _world_input(d) * 0.6
			cam.set("_focus", robot.global_position)
			await physics_frame
			guard += 1
	robot.forced_input = Vector2.ZERO
	await _frames(10)


func _place(p: Vector3, heading: float) -> void:
	robot.global_position = p
	robot.velocity = Vector3.ZERO
	robot.set(&"_heading", heading)
	robot.rotation.y = heading
	cam.set("_focus", p)


## World direction (x, z) -> camera-relative stick input.
func _world_input(w: Vector2) -> Vector2:
	var yaw := cam.global_rotation.y
	return w.rotated(yaw)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(path: String) -> void:
	if not shots:
		return
	root.get_texture().get_image().save_png(path)
	print("shot ", path)
