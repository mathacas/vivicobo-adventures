extends SceneTree
## Main menu prints: planos/prints/menu_main.png (1280x720) and menu_options.png.
func _initialize() -> void:
	var m: MainMenu = load("res://scenes/main_menu.tscn").instantiate()
	m.change_scene = false
	root.add_child(m)
	for i in 90:
		await process_frame
	root.get_texture().get_image().save_png("res://planos/prints/menu_main.png")
	m._show_panel(MainMenu.Screen.OPTIONS)
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png("res://planos/prints/menu_options.png")
	quit()
