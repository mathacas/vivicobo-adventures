extends SceneTree
## HUD corners + Oficina tabs prints: planos/prints/telas/hud_cantos_<w>.png, oficina_melhorias_<w>.png (the resolution comes from --resolution).
func _initialize() -> void:
	var w := 0
	var room: Node = load("res://scenes/levels/fase1.tscn").instantiate()
	root.add_child(room)
	current_scene = room
	for i in 120:
		await process_frame
	var np: NowPlaying = room.find_children("*", "NowPlaying", true, false)[0]
	np.show_track("Rádio Cozy", "Sunday Vacuum", "Vivico")
	for i in 90:
		await process_frame
	w = root.get_texture().get_image().get_width()
	root.get_texture().get_image().save_png("res://planos/prints/telas/hud_cantos_%d.png" % w)
	room.queue_free()
	await process_frame
	var o: Oficina = load("res://scenes/ui/oficina.tscn").instantiate()
	root.add_child(o)
	o.set_tab(2)
	for i in 60:
		await process_frame
	root.get_texture().get_image().save_png("res://planos/prints/telas/oficina_melhorias_%d.png" % w)
	quit()
