extends SceneTree
## Contact sheets of the floor variants (FloorVariants.INFO ids), clean state, 15 per picture.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_floor_variants.gd -- dir=<abs folder> [ids=a,b,c] [page=0]

const COLS := 5
const PATCH := 2.0


func _initialize() -> void:
	var dir := "res://planos/prints"
	var ids: Array = FloorVariants.INFO.keys()
	var page := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
		if a.begins_with("ids="):
			ids = Array(a.substr(4).split(",", false))
		if a.begins_with("page="):
			page = int(a.substr(5))
	var room: Node3D = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	ids = ids.slice(page * 15, page * 15 + 15)
	var origin := Vector3(0, 0, 40)
	for i in ids.size():
		var id: String = ids[i]
		var info: Array = FloorVariants.INFO[id]
		var patch := FloorPatch.new()
		patch.material_id = id
		patch.display_name = info[0]
		patch.tile_m = info[1]
		patch.porosity = info[2]
		patch.saturation = 1.12
		patch.dusty = false
		patch.stain_count = 0
		patch.normal_depth = 0.75
		patch.size = Vector2(PATCH, PATCH)
		FloorVariants.apply(patch, id)
		patch.position = origin + Vector3((i % COLS - 2) * PATCH, 0, (i / COLS - 1) * PATCH)
		room.add_child(patch)
	var cam: IsoCamera = room.camera
	cam.target = null
	cam.pitch_deg = -75.0
	cam.yaw_deg = 0.0
	room.robot.global_position = origin + Vector3(0, 0, 30)
	cam._focus = origin
	cam.distance = 17.0
	for i in 80:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/pisos_%d.png" % page)
	print("names: ", ids)
	quit()
