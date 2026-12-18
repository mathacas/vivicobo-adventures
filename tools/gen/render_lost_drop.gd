extends SceneTree
## LostDrop print (planos/prints/zona_entrega.png): the delivery zone beside the dock on Casa gerada, one
## ring dropped in, the robot "carrying" (rim pulse). Checks accept/items/has/release.
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_lost_drop.gd -- seed=9 dir=<abs folder>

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
	var z := LostDrop.attach_next_to(st, 2)
	for i in 5:
		await process_frame
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.018
	tm.outer_radius = 0.028
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.3)
	m.metallic = 1.0
	m.roughness = 0.25
	ring.material_override = m
	ring.set_meta(&"lost_id", &"anel_certo")
	lvl.add_child(ring)
	ring.global_position = z.global_position + Vector3(0, 0.2, 0.3)
	var ok := z.accept(ring)
	z.set_calling(true)
	robot.global_position = st.global_position + Vector3(0, 0, 0.6)
	cam.set("_focus", z.global_position)
	cam.distance = 2.4
	for i in 70:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/zona_entrega.png")
	var good := ok and z.has(&"anel_certo") and z.items().size() == 1 and z.contains_point(z.global_position)
	z.release(ring)
	good = good and z.items().is_empty()
	print("LOSTDROP RESULT: ", "ok" if good else "FALHA")
	quit()
