extends SceneTree
## Robot speech timing: the bubble stays 2.5-6 s by text length, a plain message queues behind a
## fresh one, an urgent one ("Tanque vazio!") cuts in. Prints "RESULTADO: ok" or "FALHA <what>".
var _fails := PackedStringArray()

func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	var sp: RobotSpeech = room.hud.get_node("RobotSpeech")
	RobotSpeech.say("Pulo instalado!")
	for i in 20:
		await process_frame
	RobotSpeech.say("Sem ferramenta!")
	_check(sp._queue.size() == 1 and sp._current == "Pulo instalado!", "mensagem comum entra na fila")
	RobotSpeech.say("Tanque vazio!")
	for i in 2:
		await process_frame
	_check(sp._current == "Tanque vazio!" and sp._queue.is_empty(), "urgente fura a fila")
	var frames := 0
	while sp.visible and frames < 600:
		frames += 1
		await process_frame
	var secs := frames / 60.0
	print("tempo na tela (Tanque vazio!): ", secs)
	_check(secs >= 2.3 and secs <= 7.0, "fica o tempo de ler (%.1f s)" % secs)
	if _fails.is_empty():
		print("RESULTADO: ok")
	else:
		for f in _fails:
			print("FALHA ", f)
	quit()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
