extends SceneTree
## Wet trail readability on pale/sealed vs porous floors (human: on white tiles the wet trail barely
## shows). Mops two strokes (a fresh one and a half-dry one) on the casa bathroom (azulejo_branco)
## and the hallway parquet (herringbone_parquet), robot parked out of frame.
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_wet_signal.gd -- dir=<abs folder> tag=<suffix>

func _initialize() -> void:
	var dir := "res://planos/prints"
	var tag := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
		elif a.begins_with("tag="):
			tag = "_" + a.substr(4)
	var room: Node3D = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	for act: StringName in InputMap.get_actions():
		InputMap.action_erase_events(act)
	var robot: Robot = room.robot
	var cam: IsoCamera = room.camera
	robot.global_position = Vector3(-4.0, 0, 3.0)
	robot.velocity = Vector3.ZERO
	var mark := Node3D.new()
	room.add_child(mark)
	cam.target = mark
	cam.distance = 2.2
	for id: String in ["azulejo_branco", "herringbone_parquet"]:
		var patch: FloorPatch
		for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
			if p.material_id == id and (patch == null or p.size.x * p.size.y > patch.size.x * patch.size.y):
				patch = p
		# the spot farthest from any rug (strokes 1.8 x 1.1 m must lie on bare floor)
		var c := patch.global_position
		var best := -1.0
		var gx := -patch.size.x * 0.5 + 1.0
		while gx <= patch.size.x * 0.5 - 1.0:
			var gz := -patch.size.y * 0.5 + 0.7
			while gz <= patch.size.y * 0.5 - 0.7:
				var q := patch.global_position + Vector3(gx, 0, gz)
				var dmin := 99.0
				for rg: Rug in get_nodes_in_group(Rug.GROUP):
					for k in 9:
						var e := q + Vector3((k % 3 - 1) * 0.9, 0, (k / 3 - 1) * 0.5)
						if rg.contains(e, 0.15):
							dmin = 0.0
					dmin = minf(dmin, (rg.global_position - q).length() - rg.size.length() * 0.5)
				if dmin > best:
					best = dmin
					c = q
				gz += 0.25
			gx += 0.25
		mark.global_position = c
		for i in 40:
			await process_frame
		var now := FloorPatch.clock()
		# vacuum a clean field first so dust does not hide the comparison
		var z := -0.9
		while z <= 0.9:
			var x := -1.2
			while x <= 1.2:
				patch.clean(c + Vector3(x, 0, z), 0.2, 1.0, false, 0.0, now)
				x += 0.1
			z += 0.1
		# fresh stroke (an S curve) and a half-dried straight stroke
		for i in 60:
			var t := i / 59.0
			patch.clean(c + Vector3(lerpf(-0.9, 0.9, t), 0, -0.35 + sin(t * 6.0) * 0.12), 0.16, 1.0, true, 1.0, now)
			patch.clean(c + Vector3(lerpf(-0.9, 0.9, t), 0, 0.4), 0.16, 1.0, true, 1.0, now - FloorPatch.DRY_SECONDS * 0.55)
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s/molhado_%s%s.png" % [dir, id, tag])
		print("shot ", id, " c=", c, " size=", patch.size, " s=", patch.sample(c + Vector3(0, 0, 0.4)), " cam=", cam.global_position)
	quit()
