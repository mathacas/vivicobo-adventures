extends SceneTree
## Crops of the hint bar with each glyph set (planos/prints/ui_hints_{ps,xbox,keys}.png).
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1920x1080 --audio-driver Dummy -s res://tools/gen/ui_hints_shot.gd

func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	var bar: HintBar = room.hud.hint_bar
	room.hud.set_process_input(false)  # A connected pad must not switch the glyphs back.
	bar.has_scan = true
	for set_name: String in ["ps", "xbox", "keys"]:
		bar.call("_set_device", {"ps": HintBar.Device.PS, "xbox": HintBar.Device.XBOX, "keys": HintBar.Device.KEYS}[set_name], false)
		for i in 6:
			await process_frame
		var shot := root.get_texture().get_image()
		var k := float(shot.get_width()) / root.get_visible_rect().size.x
		var r := bar.get_global_rect().grow(10)
		shot.get_region(Rect2i(Vector2i(r.position * k), Vector2i(r.size * k))).save_png("res://planos/prints/ui_hints_%s.png" % set_name)
	print("shot hints")
	quit()
