extends SceneTree
## The flashlight battery and its Oficina upgrades (RobotLights): drains while lit, goes out empty with
## a signal, will not light flat, refills at the base; the starting lamp is weaker, shorter and sags now
## and then; "Lanterna melhor" lifts it and stops the sag; "Bateria maior" lasts longer.

var _fails: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	await _frames(20)  # the room docks the robot at the base on a deferred call
	var robot: Robot = room.robot
	var L: RobotLights = robot.model().lights if robot and robot.model() else null
	_check(L != null, "o robô tem lanterna")
	if L == null:
		return _end()
	var station := get_first_node_in_group(&"water_station") as Node3D
	robot.global_position = station.global_position + Vector3(-1.0, 0, 0) if station else Vector3.ZERO  # on the floor, away from the base
	_check(is_equal_approx(L.battery_max, RobotLights.BATTERY_S) and is_equal_approx(L.battery, L.battery_max), "bateria começa cheia (%.0f s)" % L.battery_max)
	var seen := []
	var empties := [0]
	L.battery_changed.connect(func(v: float, m: float) -> void: seen.append([v, m]))
	L.battery_empty.connect(func() -> void: empties[0] += 1)
	# weak lamp vs Lanterna melhor (beam)
	L.set_flashlight(true)
	await _frames(30)
	var weak_range: float = L._flash.spot_range
	var lo := INF
	var hi := 0.0
	for i in 600:
		await process_frame
		lo = minf(lo, L._flash.light_energy)
		hi = maxf(hi, L._flash.light_energy)
	_check(lo < hi * 0.8, "a lanterna fraca dá umas engasgadas (%.2f .. %.2f)" % [lo, hi])
	_check(L.battery < L.battery_max - 5.0, "acesa, a bateria gasta (%.1f s)" % L.battery)
	_check(not seen.is_empty() and is_equal_approx(seen.back()[1], RobotLights.BATTERY_S), "battery_changed avisa o HUD (%d vezes)" % seen.size())
	robot.items[&"lanterna_plus"] = true
	await _frames(40)
	lo = INF
	hi = 0.0
	for i in 300:
		await process_frame
		lo = minf(lo, L._flash.light_energy)
		hi = maxf(hi, L._flash.light_energy)
	_check(L._flash.spot_range > weak_range * 1.4 and hi - lo < 0.01 * hi + 0.001, "Lanterna melhor: alcance maior e sem piscar (%.1f -> %.1f m)" % [weak_range, L._flash.spot_range])
	# empty
	L.battery = 0.3
	await _frames(40)
	_check(not L.flashlight_on() and L.battery == 0.0 and empties[0] == 1 and seen.back()[0] == 0.0, "vazia: apaga, avisa uma vez e manda 0 ao HUD")
	L.set_flashlight(true)
	await _frames(2)
	_check(not L.flashlight_on(), "sem bateria não acende")
	# recharge at the base
	if station:
		robot.global_position = station.global_position
		await _frames(30)
		_check(L.battery > 0.0, "recarrega na base (%.1f s)" % L.battery)
		await _frames(int(RobotLights.RECHARGE_S * 60.0) + 30)
		_check(is_equal_approx(L.battery, L.battery_max), "cheia em ~%.0f s na base" % RobotLights.RECHARGE_S)
	robot.items[&"bateria_plus"] = true
	await _frames(2)
	_check(is_equal_approx(L.battery_max, RobotLights.BATTERY_PLUS_S), "Bateria maior: %.0f s" % L.battery_max)
	# Oficina
	var E: Node = root.get_node(^"/root/Economy")
	_check(E.SHOP.has(&"lanterna_plus") and E.SHOP.has(&"bateria_plus"), "a Oficina vende Lanterna melhor e Bateria maior")
	_end()


func _end() -> void:
	print("RESULTADO: %s" % ("ok" if _fails.is_empty() else "%d falha(s)" % _fails.size()))
	for f in _fails:
		print("FALHA ", f)
	quit(0 if _fails.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
