extends SceneTree
## Design System showcase print: planos/prints/design_system.png
func _initialize() -> void:
	var ds: Control = load("res://scenes/test/design_system.tscn").instantiate()
	root.add_child(ds)
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_png("res://planos/prints/design_system.png")
	quit()
