extends SceneTree
## Now-playing card renders (planos/prints/radio_*.png, cropped top-right): shown at start, faded out,
## a long title (marquee) popping back, then faded after its lap; plus the hint bar.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 --audio-driver Dummy -s res://tools/gen/now_playing_shot.gd

func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	await _wait(1.0)
	_crop("res://planos/prints/radio_start.png", true)
	await _wait(4.0)
	_crop("res://planos/prints/radio_faded.png", true)
	var np := room.hud.get_node("NowPlaying") as NowPlaying
	np.show_track("Rádio Cozy", "Um Título Muito Comprido Para Testar o Letreiro Rolando", "Artista De Nome Longo")
	await _wait(0.1)
	_crop("res://planos/prints/radio_pop_anticipation.png", true)
	await _wait(3.0)
	_crop("res://planos/prints/radio_long_scroll.png", true)
	await _wait(4.0)  # 7.1 s: a long title is still up (one full lap)
	_crop("res://planos/prints/radio_long_still_up.png", true)
	await _wait(9.0)
	_crop("res://planos/prints/radio_long_faded.png", true)
	var radio := room.get_node("Radio") as Radio
	radio.switch_station(-1)  # Cozy -> "Rádio desligado"
	await _wait(1.2)
	_crop("res://planos/prints/radio_off.png", true)
	print("radio now ", radio.now())
	_crop("res://planos/prints/radio_hints.png", false)
	quit()


func _wait(s: float) -> void:
	for i in int(s * 60.0):
		await process_frame


func _crop(path: String, top_right: bool) -> void:
	var img := root.get_texture().get_image()
	var w := img.get_width()
	var h := img.get_height()
	var r := Rect2i(w - 300, 0, 300, 90) if top_right else Rect2i(0, h - 80, w, 80)
	img.get_region(r).save_png(path)
	print("shot ", path)
