extends SceneTree
## Dust check on every floor: each patch gets a clean (vacuumed) band through its middle, so dusty vs
## clean reads side by side. One close shot per floor (dust_<id>.png).
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_dust.gd -- dir=<abs folder>

func _initialize() -> void:
	var dir := "res://planos/prints"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	var cam := room.camera
	room.robot.global_position = Vector3(0, -5, 0)  # out of the way
	cam.target = null
	var i := 0
	for p: FloorPatch in get_nodes_in_group(&"floor_patch"):
		var c := p.global_position
		for k in 40:
			var x := -0.9 + k * 0.045
			p.clean(c + Vector3(x, 0, 0), 0.17, 1.0, false, 0.0, FloorPatch.clock())
		cam.set("_focus", c + Vector3(0.5, 0, 0.5))
		cam.distance = 2.2
		for f in 8:
			await process_frame
		root.get_texture().get_image().save_png(dir + "/dust_%02d.png" % i)
		i += 1
	quit()
