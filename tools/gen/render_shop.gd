extends SceneTree
## Shop prints in planos/prints/: shop_oficina.png, shop_confirm.png, shop_gacha_pick.png, shop_gacha_open.png, shop_gacha_reveal.png.
func _initialize() -> void:
	await process_frame
	var E: Node = root.get_node("/root/Economy")
	var keep: String = E.path
	E.path = "user://__shop_shot.cfg"
	E.reset()
	E.earn("shot", &"seed", 520, &"test")
	var o: Oficina = load("res://scenes/ui/oficina.tscn").instantiate()
	root.add_child(o)
	o.set_tab(1)
	for i in 50:
		await process_frame
	_shot("shop_oficina")
	o.sel = 1
	o.press()
	for i in 20:
		await process_frame
	_shot("shop_confirm")
	o.queue_free()
	await process_frame
	var g: GachaReveal = load("res://scenes/ui/gacha_reveal.tscn").instantiate()
	root.add_child(g)
	for i in 40:
		await process_frame
	_shot("shop_gacha_pick")
	g.sel = 1
	g.open_selected()
	for i in 66:
		await process_frame
	_shot("shop_gacha_open")
	for i in 120:
		await process_frame
	_shot("shop_gacha_reveal")
	g.queue_free()
	await process_frame
	E.reset()
	E.path = keep
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://__shop_shot.cfg"))
	quit()


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png("res://planos/prints/%s.png" % n)
