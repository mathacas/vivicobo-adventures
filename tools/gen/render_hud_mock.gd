extends SceneTree
## Mock of the HUD layout idea: left task panel, OBJECTIVE top right, and the radio either under the objective (A)
## or bottom right (B). Checks the radio rect against the hint bar (keyboard and pad), the tool wheel ring and the
## objective, and saves small prints: planos/prints/hud_mock_radio_a.png / _b.png.
const SAFE := 32.0


func _initialize() -> void:
	for opt in ["a", "b"]:
		for dev in [HintBar.Device.KEYS, HintBar.Device.PS]:
			await _mock(opt, dev)
	quit()


func _mock(opt: String, dev: int) -> void:
	root.size = Vector2i(1920, 1080)
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(ui)
	var bg := ColorRect.new()
	bg.color = HudStyle.NIGHT.lerp(HudStyle.PURPLE, 0.25)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(bg)
	# tool wheel footprint (ring r=300 at the centre, only while L1 is held)
	var ring := Panel.new()
	ring.position = Vector2(960 - 300, 540 - 300)
	ring.size = Vector2(600, 600)
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(HudStyle.PAPER, 0.12)
	rs.set_corner_radius_all(300)
	ring.add_theme_stylebox_override(&"panel", rs)
	ui.add_child(ring)
	# left task panel (all the level's tasks)
	var left := DSMolds.card(380, 520)
	left.position = Vector2(SAFE, SAFE)
	var lc := HudStyle.stack(true, 6)
	left.add_child(lc)
	lc.add_child(HudStyle.title("Tarefas", 30, HudStyle.PURPLE))
	for r in ["Cozinha", "Sala", "Corredor", "Banheiro", "Quarto", "Garagem"]:
		lc.add_child(DSMolds.summary_row(r, randf()))
	ui.add_child(left)
	# objective, top right
	var obj := DSMolds.card(440, 110)
	obj.position = Vector2(1920 - SAFE - 440, SAFE)
	var oc := HudStyle.stack(true, 2)
	obj.add_child(oc)
	oc.add_child(HudStyle.body("OBJETIVO", 16, HudStyle.INK_SOFT, 700))
	oc.add_child(HudStyle.title("Limpe o último quarto", 30, HudStyle.PURPLE))
	ui.add_child(obj)
	# hint bar, as in the game
	var hints := HintBar.new()
	hints.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hints.offset_bottom = -SAFE
	hints.has_scan = true
	ui.add_child(hints)
	if dev == HintBar.Device.KEYS:
		hints.use_keys()
	else:
		hints.device = HintBar.Device.PS
		hints._rebuild()
	# the radio card
	var radio := NowPlaying.new()
	ui.add_child(radio)
	radio.show_track("Rádio Lofi", "Um título de música bem comprido", "Artista")
	for i in 40:
		await process_frame
	radio.pivot_offset = radio.size * 0.5
	radio.scale = Vector2.ONE
	var w := radio.size.x
	var h := radio.size.y
	if opt == "a":
		radio.set_anchors_preset(Control.PRESET_TOP_LEFT)
		radio.position = Vector2(1920 - SAFE - w, SAFE + obj.size.y + 14.0)
	else:
		radio.set_anchors_preset(Control.PRESET_TOP_LEFT)
		radio.position = Vector2(1920 - SAFE - w, 1080 - SAFE - h)
	for i in 4:
		await process_frame
	var rr := Rect2(radio.position, radio.size)
	var checks := {"barra de dicas": hints.get_global_rect(), "roda de ferramentas": ring.get_global_rect(), "objetivo": obj.get_global_rect()}
	var out := PackedStringArray()
	for k: String in checks:
		var r: Rect2 = checks[k]
		if k == "roda de ferramentas":  # the ring is a circle: test the corner nearest its centre
			var c := r.get_center()
			var nearest := Vector2(clampf(c.x, rr.position.x, rr.end.x), clampf(c.y, rr.position.y, rr.end.y))
			if nearest.distance_to(c) < 300.0:
				out.append(k)
		elif rr.intersects(r):
			out.append(k)
	print("MOCK ", opt, " ", "KEYS" if dev == HintBar.Device.KEYS else "PS", " rádio ", rr, " colide com: ", ", ".join(out) if not out.is_empty() else "nada")
	if dev == HintBar.Device.KEYS:
		var im := root.get_texture().get_image()
		im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://planos/prints/hud_mock_radio_%s.png" % opt)
	ui.queue_free()
	await process_frame
