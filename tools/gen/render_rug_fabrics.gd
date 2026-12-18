extends SceneTree
## Prints of the house rugs CLEAN with their default fabric (Rug.fabric auto = trama) and the piped
## yarn binding around the edge: tapete_redondo.png, tapete_redondo_borda.png (close on the binding,
## robot for scale), tapete_corredor.png, tapete_corredor_borda.png.
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_rug_fabrics.gd -- dir=<abs folder>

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
	for act: StringName in InputMap.get_actions():  # real keys / pads never touch a render
		InputMap.action_erase_events(act)
	cam.target = null
	for r: Rug in get_nodes_in_group(Rug.GROUP):
		r.fill_state(Color(0, 0, 0, 0))  # clean and dry
	for r: Rug in get_nodes_in_group(Rug.GROUP):
		var c := r.global_position
		var tag := "redondo" if r.round_rug else "corredor"
		var edge := r.to_global(Vector3(r.size.x * 0.5, 0, 0.1 if r.round_rug else r.size.y * 0.25))
		_hold(edge + (edge - c).normalized() * 0.32, -PI * 0.5)
		cam.set("_focus", c)
		cam.distance = 2.4
		await _frames(50)
		_shot(dir + "/tapete_%s.png" % tag)
		cam.set("_focus", edge)
		cam.distance = 0.8
		await _frames(50)
		_shot(dir + "/tapete_%s_borda.png" % tag)
	quit()


func _hold(p: Vector3, heading: float) -> void:
	robot.global_position = p
	robot.velocity = Vector3.ZERO
	robot.set(&"_heading", heading)
	robot.rotation.y = heading


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("shot ", path)
