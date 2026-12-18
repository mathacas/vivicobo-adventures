extends SceneTree
## DockPad prints (planos/prints/base_{parada,carregando,cheia}.png) on Casa gerada (pass seed=9).
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_dock_pad.gd -- seed=9 dir=<abs folder>

func _initialize() -> void:
	var dir := "res://planos/prints"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var lvl: Node3D = load("res://scenes/levels/casa_gerada.tscn").instantiate()
	root.add_child(lvl)
	for i in 20:
		await process_frame
	DockPad.replace_all(lvl)
	for act: StringName in InputMap.get_actions():
		InputMap.action_erase_events(act)
	var robot: Robot = lvl.robot
	var cam: IsoCamera = lvl.camera
	cam.target = null
	var st: Node3D = get_first_node_in_group(&"water_station")
	print("DOCK at ", st.global_position, " pad=", st.get_node_or_null("DockPad") != null)
	robot.global_position = st.global_position + Vector3(0.7, 0, 0.0)  # +X of the pad: the eyes must face it
	cam.set("_focus", st.global_position)
	cam.distance = 2.6
	for i in 60:
		await process_frame
	_shot(dir + "/base_parada.png")
	for k: StringName in robot.tanks:
		robot.tanks[k] = 30.0
	robot.global_position = st.global_position
	robot.velocity = Vector3.ZERO
	for i in 50:
		await process_frame
	_shot(dir + "/base_carregando.png")
	var full := false
	for i in 900:
		await process_frame
		var lo := 1.0
		for k: StringName in robot.tanks:
			lo = minf(lo, robot.tanks[k] / robot.water_max)
		if lo >= 0.995:
			full = true
			break
	for i in 12:
		await process_frame
	_shot(dir + "/base_cheia.png")
	print("DOCK full=", full)
	quit()


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("shot ", path)
