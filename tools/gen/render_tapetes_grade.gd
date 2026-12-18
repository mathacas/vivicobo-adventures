extends SceneTree
## Wet/soap check grid (human): every rug x grime level x {dry, half soaped, half rinsed wet, half foamed}.
## One PNG per cell in dir (row_col.png); a PowerShell step composes the grid.
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_tapetes_grade.gd -- dir=<abs folder>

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
	var round_rug: Rug
	var runner: Rug
	for r: Rug in get_nodes_in_group(Rug.GROUP):
		if r.round_rug:
			round_rug = r
		else:
			runner = r
	var robot: Robot = room.robot
	var cam: IsoCamera = room.camera
	var mark := Node3D.new()
	room.add_child(mark)
	cam.target = mark
	cam.distance = 2.4
	# rows: [rug, dirt]
	var rows := [[round_rug, 0.0], [round_rug, 0.55], [round_rug, 0.78], [round_rug, 1.0], [runner, 0.78]]
	for ri in rows.size():
		var rug: Rug = rows[ri][0]
		mark.global_position = rug.global_position
		robot.global_position = rug.global_position + Vector3(8, 0, 8)
		robot.velocity = Vector3.ZERO
		for ci in 4:
			rug.fill_state(Color(rows[ri][1], 0, 0, 0))
			for p in _half(rug):
				if ci == 1:
					rug.add_soap(p, 0.12, 0.6)
				elif ci == 3:
					rug.add_soap(p, 0.12, 0.6)
				elif ci == 2:
					rug.rinse(p, 0.12, 1.0)
			if ci == 3:
				for p in _half(rug):
					rug.scrub(p, 0.12, 1.0)
			await _frames(40)
			root.get_texture().get_image().save_png("%s/g_%d_%d.png" % [dir, ri, ci])
	print("grid done")
	quit()


## Points over the left half of a rug (the right half stays dry: the edge shows).
func _half(rug: Rug) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var h := rug.size * 0.5
	var y := -h.y
	while y <= h.y:
		var x := -h.x
		while x <= 0.0:
			out.append(rug.to_global(Vector3(x, 0, y)))
			x += 0.06
		y += 0.06
	return out


func _frames(n: int) -> void:
	for i in n:
		await process_frame
