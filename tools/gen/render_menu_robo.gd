extends SceneTree
## Main menu print (robot on the dock pad facing the camera, tucked logo) at the current resolution.
func _initialize() -> void:
	await process_frame
	var m: MainMenu = load("res://scenes/main_menu.tscn").instantiate()
	m.change_scene = false
	root.add_child(m)
	for i in 100:
		await process_frame
	var w := root.get_texture().get_image().get_width()
	root.get_texture().get_image().save_png("res://planos/prints/telas/menu_robo_%d.png" % w)
	quit()
