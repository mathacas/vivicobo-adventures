extends SceneTree
## The living-room rug in three states, for the human: sujo (as it starts), limpo, molhado (clean + wet).
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_tapetes.gd -- dir=<abs folder>

func _initialize() -> void:
	var dir := "res://planos/prints/tapetes"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var room: Node3D = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	for act: StringName in InputMap.get_actions():
		InputMap.action_erase_events(act)
	var rug: Rug
	for r: Rug in get_nodes_in_group(Rug.GROUP):
		if r.round_rug:
			rug = r
	var robot: Robot = room.robot
	var cam: IsoCamera = room.camera
	robot.global_position = rug.global_position + Vector3(0.0, 0, 0.95)
	robot.velocity = Vector3.ZERO
	cam.set("_focus", rug.global_position)
	cam.distance = 2.6
	await _frames(60)
	_shot(dir + "/tapete_sujo.png")
	# grime steps down pass by pass (2-pass rug: start, after pass 1, nearly done): the blotches shrink
	for k: int in 3:
		rug.fill_state(Color([0.78, 0.39, 0.12][k], 0, 0, 0))
		await _frames(10)
		_shot(dir + "/tapete_etapa_%d.png" % k)
	rug.fill_state(Color(0, 0, 0, 0))
	await _frames(10)
	_shot(dir + "/tapete_limpo.png")
	rug.fill_state(Color(0, 0, 0, 1))
	await _frames(10)
	_shot(dir + "/tapete_molhado.png")
	quit()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("shot ", path)
