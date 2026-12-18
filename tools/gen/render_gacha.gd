extends SceneTree
## Gacha opening prints (3D box beats + a refund card) at the current --resolution: `-- tier=caixinha|premium|dourada`.
## Writes planos/prints/telas/gacha/<tier>_<beat>_<w>.png (shake, pop, fly, card) and refund_<w>.png.

func _initialize() -> void:
	var tier := "caixinha"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("tier="):
			tier = a.substr(5)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://planos/prints/telas/gacha"))
	await process_frame
	var E: Node = root.get_node("/root/Economy")
	var keep: String = E.path
	E.path = "user://__gacha.cfg"
	E.reset()
	E.earn("gacha", &"seed", 5000, &"test")
	var bx: Dictionary = BoxTable.BOXES[StringName(tier)]
	if bx.has("needs"):
		E.grant(bx.needs)
	var g: GachaReveal = load("res://scenes/ui/gacha_reveal.tscn").instantiate()
	root.add_child(g)
	await _frames(10)
	g.sel = BoxTable.ORDER.find(StringName(tier))
	g.open_selected()
	# beats by time: ~0.9 s shaking, 1.45 s the pop, 1.75 s items flying, 2.5 s the first card
	await _wait(0.95)
	_shot(tier, "shake")
	await _wait(0.5)
	_shot(tier, "pop")
	await _wait(0.3)
	_shot(tier, "fly")
	await _wait(1.0)
	_shot(tier, "card")
	g.queue_free()
	await _frames(2)
	# a refund card
	for it: Dictionary in BoxTable.items():
		E.grant(StringName(it.key))
	var g2: GachaReveal = load("res://scenes/ui/gacha_reveal.tscn").instantiate()
	g2.speed = 40.0
	root.add_child(g2)
	await _frames(6)
	g2.sel = 0
	g2.open_selected()
	await _frames(40)
	_shot("refund", "card")
	E.reset()
	E.path = keep
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://__gacha.cfg"))
	quit()


func _wait(sec: float) -> void:
	await _frames(int(sec * 60.0))


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(a: String, b: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("res://planos/prints/telas/gacha/%s_%s_%d.png" % [a, b, img.get_width()])
