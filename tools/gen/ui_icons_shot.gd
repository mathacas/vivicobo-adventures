extends SceneTree
## The five item icons in the scan bubble, owned and missing (planos/prints/ui_icons*.png).
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 --audio-driver Dummy -s res://tools/gen/ui_icons_shot.gd

func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	for owned: bool in [true, false]:
		var needs: Array = []
		for id: StringName in DirtKinds.ITEMS:
			needs.append({"id": id, "name": DirtKinds.ITEMS[id], "owned": owned})
		room.hud.show_scan({"title": "Ícones", "point": room.robot.global_position, "needs": needs})
		for i in 40:
			await process_frame
		root.get_texture().get_image().save_png("res://planos/prints/ui_icons%s.png" % ("" if owned else "_missing"))
	print("shot icons")
	quit()
