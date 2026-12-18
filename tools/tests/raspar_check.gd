extends SceneTree
## Raspar (Thinner + SQUARE) from a fresh start of the real house, through the real input actions
## (Input.action_press, like a player): the robot drives at each stuck thing (gum, sticker, tape)
## WITHOUT any thinner first, the bar grips it and the robot stops on it (sticky anchor) until it is
## fully off, never rolling over it, then lurches on. Backing off and letting go of SQUARE free it.
## Dried paint: the scrape lifts it only where the thinner softened it.
## Prints "RESULTADO: ok" or "FALHA <what>" lines.

var _fails := PackedStringArray()


func _initialize() -> void:
	var room: Node3D = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await physics_frame
	var r: Robot = room.robot
	var spots := get_nodes_in_group(StuckSpot.GROUP)
	_check(spots.size() >= 3, "a casa tem coisas grudadas (%d)" % spots.size())
	_check(r.scraper != null, "o robô tem o raspador")
	if spots.is_empty() or r.scraper == null:
		return _end()
	r.product = &"thinner"  # picked on the wheel
	var kinds := {}
	for s: StuckSpot in spots.duplicate():
		if kinds.has(s.kind):
			continue
		kinds[s.kind] = true
		await _drive_at(r, s)
	_check(kinds.size() >= 3, "chiclete, adesivo e fita testados (%d tipos)" % kinds.size())
	var left := get_nodes_in_group(StuckSpot.GROUP)
	_check(not left.is_empty(), "sobrou um grudado pra testar soltar")
	if not left.is_empty():
		await _let_go(r, left[0])
	_paint_combo()
	_end()


## Puts the robot 0.55 m behind `s`, facing it (camera-forward, like the player pushing up).
func _aim(r: Robot, s: StuckSpot) -> void:
	var fwd := Vector3(0, 0, -1).rotated(Vector3.UP, r.camera.global_rotation.y if r.camera else 0.0)
	r.global_position = s.global_position - fwd * 0.55
	r._heading = atan2(-fwd.x, -fwd.z)
	r.rotation.y = r._heading
	r.velocity = Vector3.ZERO
	r.reset_physics_interpolation()
	for i in 5:
		await physics_frame


## How far `s` is in front of the robot (m, along its nose).
func _ahead(r: Robot, s: Node3D) -> float:
	return -(r.global_transform.affine_inverse() * s.global_position).z


func _speed(r: Robot) -> float:
	return Vector2(r.velocity.x, r.velocity.z).length()


func _alive(s: StuckSpot) -> bool:
	return is_instance_valid(s) and s.is_in_group(StuckSpot.GROUP)


## Drives at `s` holding forward + SQUARE, like a player: the bar grips it, the robot stops on it
## (sticky anchor) until it is fully off, never rolling over it, then the release lurch.
func _drive_at(r: Robot, s: StuckSpot) -> void:
	_check(not s.is_soft(), "%s: começa sem thinner" % s.kind)
	var kind := s.kind
	await _aim(r, s)
	Input.action_press(GameInput.MOVE_FORWARD)
	Input.action_press(GameInput.SCRUB)
	var gripped := 0
	var held := 0
	var stopped := 0
	var min_ahead := 99.0
	var t := 0
	while _alive(s) and t < 600:
		await physics_frame
		t += 1
		if not _alive(s):
			break
		min_ahead = minf(min_ahead, _ahead(r, s))
		gripped += 1 if r.scraper.grip > 0.6 else 0
		if r.scraper.anchored():
			held += 1
			stopped += 1 if _speed(r) < 0.03 else 0
	_check(r.scraping, "%s: SQUARE com Thinner = raspar" % kind)
	_check(not _alive(s), "%s: sai só raspando, sem thinner (%.1f s)" % [kind, t / 60.0])
	_check(gripped > 10, "%s: a barra agarra (%d passos)" % [kind, gripped])
	_check(held > 10, "%s: fica preso no lugar (%d passos)" % [kind, held])
	_check(stopped > 10, "%s: para em cima até sair (%d passos parado)" % [kind, stopped])
	_check(min_ahead > 0.1, "%s: não passa por cima antes de sair (%.2f m à frente)" % [kind, min_ahead])
	# the pop: a lurch forward, then it drives on
	var after := 0.0
	for i in 40:
		await physics_frame
		after = maxf(after, _speed(r))
	_check(after > r.max_speed * 0.5, "%s: solta com um tranco e volta a andar (%.2f m/s)" % [kind, after])
	Input.action_release(GameInput.MOVE_FORWARD)
	Input.action_release(GameInput.SCRUB)
	for i in 20:
		await physics_frame


## Drives forward + SQUARE at `s` until the bar holds it.
func _get_held(r: Robot, s: StuckSpot) -> void:
	await _aim(r, s)
	Input.action_press(GameInput.MOVE_FORWARD)
	Input.action_press(GameInput.SCRUB)
	var t := 0
	while not r.scraper.anchored() and t < 300:
		await physics_frame
		t += 1
	for i in 8:
		await physics_frame


## Only pushing on through is blocked: backing off works, and letting go of SQUARE frees it.
func _let_go(r: Robot, s: StuckSpot) -> void:
	await _get_held(r, s)
	_check(r.scraper.anchored(), "preso no grudado pra testar soltar")
	# back off (SQUARE still held)
	var d0 := r.global_position.distance_to(s.global_position)
	Input.action_release(GameInput.MOVE_FORWARD)
	Input.action_press(GameInput.MOVE_BACK)
	var far := 0.0
	for i in 60:
		await physics_frame
		far = maxf(far, r.global_position.distance_to(s.global_position))
	Input.action_release(GameInput.MOVE_BACK)
	Input.action_release(GameInput.SCRUB)
	_check(far > d0 + 0.1, "dá ré e sai do grudado (%.2f -> %.2f m)" % [d0, far])
	for i in 20:
		await physics_frame
	# back on it, then let go of SQUARE: it rolls on over it
	await _get_held(r, s)
	_check(r.scraper.anchored(), "preso de novo")
	Input.action_release(GameInput.SCRUB)
	var passed := 99.0
	for i in 60:
		await physics_frame
		if is_instance_valid(s):
			passed = minf(passed, _ahead(r, s))
	_check(passed < 0.0, "soltar o quadrado solta o robô (%.2f m à frente)" % passed)
	Input.action_release(GameInput.MOVE_FORWARD)
	for i in 20:
		await physics_frame


## Dried paint: the scrape (mop off, product thinner) lifts it only where the thinner left it wet.
func _paint_combo() -> void:
	var patch: FloorPatch
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.stain_kind == &"tinta_seca":
			patch = p
	_check(patch != null, "tem tinta seca na casa")
	if patch == null:
		return
	var a := Vector3.INF
	for xi in 60:
		for zi in 60:
			var q := patch.global_position + Vector3((xi / 59.0 - 0.5) * patch.size.x, 0, (zi / 59.0 - 0.5) * patch.size.y)
			if patch.sample(q).y > 0.9 and patch.sample(q + Vector3(0.3, 0, 0)).y > 0.9:
				a = q
	_check(a != Vector3.INF, "achou tinta seca grossa")
	if a == Vector3.INF:
		return
	var b := a + Vector3(0.3, 0, 0)
	var now := FloorPatch.clock()
	patch.clean(a, 0.06, 0.0, true, 0.01, now, 0.0, &"thinner")  # a light thinner touch on a only
	for i in 30:
		patch.clean(a, RobotScraper.PAINT_R, 0.0, false, RobotScraper.PAINT_RATE / 60.0, now, 0.0, &"thinner")
		patch.clean(b, RobotScraper.PAINT_R, 0.0, false, RobotScraper.PAINT_RATE / 60.0, now, 0.0, &"thinner")
	_check(patch.sample(a).y < 0.1, "tinta amolecida sai raspando (%.2f)" % patch.sample(a).y)
	_check(patch.sample(b).y > 0.9, "tinta seca sem thinner não sai (%.2f)" % patch.sample(b).y)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _end() -> void:
	for f in _fails:
		print("FALHA %s" % f)
	print("RESULTADO: %s" % ("ok" if _fails.is_empty() else "%d falhas" % _fails.size()))
	quit(0 if _fails.is_empty() else 1)
