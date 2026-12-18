extends SceneTree
## Rug + scrub + dryer prototype (docs/arquitetura.md) on the real house:
## the rug cycle soap -> scrub (foam) -> rinse (dirt leaves with the foam, soaked) -> dry (done);
## the robot drives it (mop with Sabão, SQUARE scrub, Água, Secador), a soaked rug slows it and
## its wheels leave wet tracks; without suspension the rug edge blocks it; the scrub lifts a stain
## faster than the mop; the dryer dries a wet floor.
## Prints "RESULTADO: ok" or "FALHA <what>" lines.

var _fails := PackedStringArray()


func _initialize() -> void:
	var room: Node3D = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 6:
		await physics_frame
	var rugs := get_nodes_in_group(Rug.GROUP)
	_check(rugs.size() >= 2, "a casa tem tapete redondo e passadeira (%d)" % rugs.size())
	if rugs.is_empty():
		return _end()
	var rug: Rug = rugs[0]
	for r: Rug in rugs:
		if r.round_rug:
			rug = r
	rug.wash_passes = 1  # the single-cycle checks below (the passes have their own check at the end)
	var c := rug.global_position
	var s0 := rug.stats()
	_check(s0.dirt > 0.99 and s0.soap == 0.0 and s0.foam == 0.0 and s0.soak == 0.0, "tapete começa sujo e seco")

	# --- the cycle through the Rug API, brushing the whole rug ---
	var pts := _grid(rug)
	for p in pts:
		rug.add_soap(p, 0.17, 1.0)
	var s1 := rug.stats()
	_check(s1.soap > 0.8, "sabão no tapete (%.2f)" % s1.soap)
	_check(s1.dirt > 0.99, "só sabão não limpa")
	for p in pts:
		rug.scrub(p, 0.17, 1.0)
	var s2 := rug.stats()
	_check(s2.foam > 0.8 and s2.soap < 0.05, "esfregar vira espuma (espuma %.2f, sabão %.2f)" % [s2.foam, s2.soap])
	_check(s2.dirt > 0.99, "a espuma ainda segura a sujeira")
	for k in 2:
		for p in pts:
			rug.rinse(p, 0.17, 1.0)
	var s3 := rug.stats()
	_check(s3.foam < 0.02, "água tira a espuma (%.2f)" % s3.foam)
	_check(s3.dirt < 0.1, "a espuma leva a sujeira (%.2f)" % s3.dirt)
	_check(s3.soak > 0.8, "tapete encharcado (%.2f)" % s3.soak)
	_check(not rug.done, "encharcado ainda não terminou")

	# --- the robot on the soaked rug: slower; off it, wet wheel tracks ---
	var robot: Robot = room.robot
	robot.items[&"suspensao"] = true
	var free_speed := await _speed(robot, c + Vector3(-2.0, 0, 0.85))
	var wet_speed := await _speed(robot, c + Vector3(-0.5, 0, 0))
	_check(wet_speed < free_speed * 0.8, "tapete molhado atrasa (%.2f vs %.2f)" % [wet_speed, free_speed])
	# drive off the rug onto the floor
	robot.global_position = c + Vector3(0.3, 0, 0)
	robot.velocity = Vector3.ZERO
	robot.forced_input = Vector2(1, 0).rotated(robot.camera.global_rotation.y) if robot.camera else Vector2(1, 0)

	for i in 90:
		await physics_frame
	robot.forced_input = Vector2.ZERO
	_check(robot.wet_load < 1.0 and robot.wet_load >= 0.0, "rodas molhadas secam com a distância (%.2f)" % robot.wet_load)
	var patch := robot.patch_here
	var tracked := false
	if patch:
		var back := robot.global_position - Vector3(0.25, 0, 0)
		for o in [-0.12, -0.1, 0.1, 0.12]:
			for b in [0.0, 0.1, 0.2]:
				for fp: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
					if fp.contains(back + Vector3(-b, 0, o)) and fp.sample(back + Vector3(-b, 0, o)).z > 0.05:
						tracked = true
	_check(tracked, "sai do tapete molhado deixando rastro")

	# --- the robot dries it with the Secador ---
	robot.product = &"secador"
	robot.forced_mop = true
	robot.global_position = c + Vector3(-0.45, 0, 0)
	robot.velocity = Vector3.ZERO
	var soak0: float = rug.stats().soak
	for i in 90:
		await physics_frame
	_check(robot.drying and not robot.mopping, "secador liga (drying, sem gastar tanque)")
	_check(rug.stats().soak < soak0 - 0.02, "secador seca o tapete (%.2f -> %.2f)" % [soak0, rug.stats().soak])
	robot.forced_mop = false
	for p in pts:
		rug.dry(p, 0.17, 1.0)
	_check(rug.done, "tapete seco e limpo = pronto")
	# wheels loaded on it while wet, then the rug dried: driving off leaves no tracks (human)
	robot.wet_load = 1.0
	robot.global_position = c + Vector3(0.3, 0, 0)
	robot.velocity = Vector3.ZERO
	robot.forced_input = Vector2(1, 0).rotated(robot.camera.global_rotation.y) if robot.camera else Vector2(1, 0)
	for i in 90:
		await physics_frame
	robot.forced_input = Vector2.ZERO
	_check(robot.wet_load == 0.0, "sai do tapete já seco sem rastro (carga %.2f)" % robot.wet_load)
	# the waxer never waxes or polishes the floor under a rug (human: the wax "crossed" the rug)
	for fp: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if fp.waxable and fp.contains(c, 0.0):
			if not fp.done:
				fp.call("_complete")
			var out_p := c + Vector3(rug.size.x * 0.5 + 0.25, 0, 0)
			fp.wax(c, Robot.RADIUS, 1.0)
			fp.wax(out_p, Robot.RADIUS, 1.0)
			fp.polish(c, Robot.RADIUS)
			_check(fp.wax_at(c) < 0.05 and fp.polish_at(c) < 0.05, "cera não pega embaixo do tapete (%.2f)" % fp.wax_at(c))
			_check(not fp.contains(out_p, 0.0) or fp.wax_at(out_p) >= 0.5, "cera pega ao lado do tapete")
			print("cera sob tapete testada: %.2f dentro, %.2f fora" % [fp.wax_at(c), fp.wax_at(out_p)])
	# foam colour by passes left (human): 1 left = clean white, 2 = a little brown, 3 = strongly brown
	var tints: Array = []
	var wp0 := rug.wash_passes
	var pd0 := rug.passes_done
	for left in [1, 2, 3]:
		rug.wash_passes = 3
		rug.passes_done = 3 - left
		tints.append(rug.call("_foam_tint"))
	rug.wash_passes = wp0
	rug.passes_done = pd0
	_check(tints[0] == 0.0 and tints[1] > 0.5 and tints[2] > tints[1], "espuma: branca com 1 lavagem faltando, marrom clara com 2, marrom escura com 3 (%s)" % str(tints))
	# a dry rug is not faster than the floor (human: "no tapete me sinto mais rápido")
	var rug_speed := await _speed(robot, c + Vector3(-0.5, 0, 0))
	print("velocidade chão %.3f, tapete seco %.3f" % [free_speed, rug_speed])
	_check(rug_speed <= free_speed * 1.02, "tapete seco não é mais rápido que o chão (%.2f vs %.2f)" % [rug_speed, free_speed])
	# a finished rug can be wetted and dried again, for fun (no progress lost)
	for p in pts:
		rug.rinse(p, 0.17, 0.5)
	_check(rug.done and rug.stats().soak > 0.3, "tapete pronto molha de novo (%.2f) e continua pronto" % rug.stats().soak)
	for p in pts:
		rug.dry(p, 0.17, 1.0)
	_check(rug.stats().soak < 0.05, "e seca de novo (%.2f)" % rug.stats().soak)

	# --- robot-driven soap + scrub on the other rug (the runner) ---
	var run: Rug = rugs[0] if rugs[0] != rug else rugs[1]
	robot.product = &"desengordurante"
	robot.forced_mop = true
	robot.global_position = run.global_position
	robot.velocity = Vector3.ZERO
	var soap_tank: float = robot.tanks[&"desengordurante"]
	for i in 30:
		await physics_frame
	robot.forced_mop = false
	_check(run.stats().soap > 0.0, "o robô passa sabão no tapete (%.3f)" % run.stats().soap)
	var soap_before: float = robot.tanks[&"desengordurante"]
	robot.forced_scrub = true
	for i in 40:
		await physics_frame
	_check(robot.scrubbing and robot.brushes.amount() > 0.9, "quadrado abre as escovas (%.2f)" % robot.brushes.amount())
	_check(run.stats().foam > 0.0, "o robô faz espuma esfregando (%.3f)" % run.stats().foam)
	_check(robot.tanks[&"desengordurante"] < soap_before, "esfregar com sabão gasta sabão")
	_check(soap_tank > robot.tanks[&"desengordurante"], "sabão gasto no total")
	robot.forced_scrub = false

	# --- a full rinse pass with the robot (two lanes at walking speed) leaves no foam bits ---
	for p in _grid(run):
		run.add_soap(p, 0.17, 1.0)
	for p in _grid(run):
		run.scrub(p, 0.17, 1.0)
	_check(run.foam_texels_above(0.05) > 100, "corredor todo com espuma (%d)" % run.foam_texels_above(0.05))
	robot.items[&"suspensao"] = true
	robot.product = &"agua"
	robot.tanks[&"agua"] = robot.water_max
	robot.forced_mop = true
	var lane_z := run.size.y * 0.5 + 0.15
	var fizz := false
	for lane_x: float in [-run.size.x * 0.25, run.size.x * 0.25]:
		var z := -lane_z
		while z <= lane_z:
			robot.global_position = run.to_global(Vector3(lane_x, 0, z))
			robot.velocity = Vector3.ZERO
			await physics_frame
			fizz = fizz or robot.rinsing_foam
			z += 0.01  # 0.6 m/s
	robot.forced_mop = false
	_check(run.foam_texels_above(0.05) == 0, "uma passada de água tira toda a espuma (%d texels sobrando)" % run.foam_texels_above(0.05))
	_check(fizz, "enxágue dá retorno (bolhas)")

	# --- soapy scrub leaves suds on a plain floor; the Água mop rinses them all ---
	var sd_spot := _dusty_point()
	if not sd_spot.is_empty():
		var sp: FloorPatch = sd_spot[0]
		var sq: Vector3 = sd_spot[1]
		robot.set(&"_heading", -PI * 0.5)  # driving +X: the discs sweep beside the path
		robot.rotation.y = -PI * 0.5
		robot.product = &"desengordurante"
		robot.tanks[&"desengordurante"] = robot.water_max
		robot.forced_scrub = true
		for i in 40:
			robot.global_position = sq + Vector3(0.01 * i, 0, 0)
			robot.velocity = Vector3.ZERO
			await physics_frame
		robot.forced_scrub = false
		_check(sp.foam_total() > 1.0, "esfregar com sabão deixa espuma no chão (%.1f)" % sp.foam_total())
		robot.product = &"agua"
		robot.tanks[&"agua"] = robot.water_max
		robot.forced_mop = true
		for i in 60:
			robot.global_position = sq + Vector3(0.01 * i - 0.1, 0, 0)
			robot.velocity = Vector3.ZERO
			await physics_frame
		robot.forced_mop = false
		_check(sp.foam_total() < 0.01, "água tira a espuma do chão (%.2f)" % sp.foam_total())

	# --- SQUARE is each tool's SECOND action (human) ---
	robot.forced_scrub = true
	robot.product = &"cera"
	await physics_frame
	_check(robot.polishing and not robot.scrubbing, "cera + quadrado = polir")
	robot.product = &"thinner"
	await physics_frame
	_check(robot.scraping and not robot.scrubbing, "thinner + quadrado = raspar (stub)")
	robot.product = &"secador"
	await physics_frame
	_check(not (robot.scrubbing or robot.polishing or robot.suctioning or robot.blowing), "secador não tem segunda ação")
	robot.product = &"cortador"
	for i in 20:
		await physics_frame
	_check(robot.blowing and robot.blower_fx.puffing(), "cortador + quadrado = soprador (sopro radial)")
	robot.forced_scrub = false
	robot.product = &"agua"
	var dusty := _dusty_point()
	_check(not dusty.is_empty(), "achar poeira para aspirar")
	if not dusty.is_empty():
		var dp: FloorPatch = dusty[0]
		var dq: Vector3 = dusty[1]
		var off := Vector3(0.32, 0, 0)
		robot.global_position = dq + off
		robot.velocity = Vector3.ZERO
		var d0 := dp.sample(dq, 0.0).x
		for i in 20:
			robot.global_position = dq + off
			await physics_frame
		var d1 := dp.sample(dq, 0.0).x
		robot.forced_scrub = true
		var motes := false
		for i in 90:  # the ring is cleared by random blocks: give it time
			robot.global_position = dq + off
			await physics_frame
			motes = motes or robot.suction_fx.showing()
		robot.forced_scrub = false
		var d2 := dp.sample(dq, 0.0).x
		_check(robot.suction_fx.amount() > 0.5 or d2 < d1, "água + quadrado = aspirar")
		_check(d1 > d0 - 0.05, "o aspirador normal não alcança longe (%.2f -> %.2f)" % [d0, d1])
		_check(d2 < d1 - 0.2, "aspirar forte puxa a poeira de longe (%.2f -> %.2f)" % [d1, d2])
		_check(motes, "a poeirinha voa para dentro do robô")

	# --- without suspension the rug edge blocks the robot ---
	robot.items[&"suspensao"] = false
	robot.product = &"agua"
	robot.global_position = c + Vector3(-1.2, 0, 0)
	robot.velocity = Vector3.ZERO
	robot.forced_input = Vector2(1, 0).rotated(robot.camera.global_rotation.y) if robot.camera else Vector2(1, 0)
	for i in 120:
		await physics_frame
	robot.forced_input = Vector2.ZERO
	_check(not rug.contains(robot.global_position), "sem suspensão o robô bate no tapete (x=%.2f)" % (robot.global_position.x - c.x))
	robot.items[&"suspensao"] = true

	# --- with the hop upgrade it hops onto the rug by itself ---
	robot.global_position = c + Vector3(-1.2, 0, 0)
	robot.velocity = Vector3.ZERO
	robot.forced_input = Vector2(1, 0).rotated(robot.camera.global_rotation.y) if robot.camera else Vector2(1, 0)
	var hopped := false
	for i in 90:
		await physics_frame
		hopped = hopped or robot.is_hopping()
	robot.forced_input = Vector2.ZERO
	_check(hopped, "com o pulo o robô pula no tapete sozinho")
	_check(rug.contains(robot.global_position), "e sobe no tapete")

	# --- chained hops: a small speed bonus (+5-10%, capped), gone when the chain stops ---
	robot.global_position = c + Vector3(-2.5, 0, -1.5)
	robot.forced_input = Vector2(1, 0).rotated(robot.camera.global_rotation.y) if robot.camera else Vector2(1, 0)
	for i in 30:
		await physics_frame
	for n in 5:
		robot.hop()
		while robot.is_hopping():
			await physics_frame
		await physics_frame
	var boost := robot.hop_boost()
	_check(boost > 0.04 and boost <= 0.1, "pulinhos seguidos dão um bônus pequeno (%.2f)" % boost)
	robot.forced_input = Vector2.ZERO
	for i in 150:
		await physics_frame
	_check(robot.hop_boost() < 0.01, "e o bônus some quando para (%.3f)" % robot.hop_boost())
	for i in 30:
		await physics_frame
	_check(robot.hop(), "X pula a qualquer hora (por diversão)")

	# --- wax in two steps: circle applies (milky), square polishes (shine) ---
	var wood: FloorPatch
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.wants_wax():
			wood = p
	_check(wood != null, "a casa tem madeira pronta para cera")
	if wood:
		var wpts: Array[Vector3] = []
		var wx := -wood.size.x * 0.5
		while wx <= wood.size.x * 0.5:
			var wz := -wood.size.y * 0.5
			while wz <= wood.size.y * 0.5:
				wpts.append(wood.global_position + Vector3(wx, 0, wz))
				wz += 0.1
			wx += 0.1
		for q in wpts:
			wood.polish(q, 0.17)
		_check(wood.polish_fraction() == 0.0, "polir sem cera não faz nada")
		for q in wpts:
			wood.wax(q, 0.17, 1.0)
		_check(wood.wax_fraction() > 0.9 and not wood.waxed, "cera aplicada (leitosa) ainda não termina (%.2f)" % wood.wax_fraction())
		for q in wpts:
			wood.polish(q, 0.17)
		_check(wood.waxed, "polir termina a cera (%.2f)" % wood.polish_fraction())

	# --- soap lifts fresh paint too (the circle finishes almost everything) ---
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.fresh_paint:
			var hit := Vector3.INF
			for y in 30:
				for x in 30:
					var q := p.global_position + Vector3((x / 29.0 - 0.5) * p.size.x * 0.9, 0, (y / 29.0 - 0.5) * p.size.y * 0.9)
					if hit == Vector3.INF and p.paint_at(q) > 0.6:
						hit = q
			if hit != Vector3.INF:
				p.clean(hit, 0.1, 0.0, true, 0.05, 3000.0, 0.0, &"desengordurante")
				_check(p.paint_at(hit) < 0.1, "sabão tira tinta fresca")
			break

	# --- scrub vs mop on a floor stain; the dryer on a wet floor ---
	var fp := _stained_patch()
	if fp:
		var q: Vector3 = fp[1]
		var stain: FloorPatch = fp[0]
		var t := 2000.0
		var g0 := stain.sample(q, t).y
		stain.clean(q, 0.06, 0.0, true, 0.02, t)  # wet it (and one mop pass)
		var g1 := stain.sample(q, t).y
		stain.scrub(q, 0.06, 0.0, 0.02, t, &"desengordurante" if stain.stain_kind == &"oleo" else &"agua")
		var g2 := stain.sample(q, t).y
		_check(g1 - g2 > (g0 - g1) * 1.5, "esfregar tira mancha mais rápido (pano %.3f, esfrega %.3f)" % [g0 - g1, g1 - g2])
		var w0 := stain.sample(q, t + 1.0).z
		stain.dry(q, 0.1, 4.0, t + 1.0)
		var w1 := stain.sample(q, t + 1.0).z
		_check(w0 > 0.5 and w1 < w0 - 0.2, "secador seca o chão (%.2f -> %.2f)" % [w0, w1])
	else:
		_check(false, "achar uma mancha para esfregar")

	# --- Esfregar: much slower on a bare floor than over soap (human: soap first, then scrub) ---
	var bare := _dusty_point()
	if not bare.is_empty():
		var bp: FloorPatch = bare[0]
		var bq: Vector3 = bare[1] + Vector3(-0.4, 0, 0)
		robot.product = &"desengordurante"
		robot.tanks[&"desengordurante"] = robot.water_max
		robot.forced_scrub = true
		var v_bare := await _speed(robot, bq)
		var x := -0.6
		while x < 1.2:
			bp.add_foam(bq + Vector3(x, 0, 0.0), 0.3, 1.0, 0.3)
			x += 0.05
		var v_soap := await _speed(robot, bq)
		robot.forced_scrub = false
		_check(v_bare < v_soap * 0.6, "esfregar sem sabão é bem mais lento (%.2f vs %.2f)" % [v_bare, v_soap])
		_check(robot.scrub_strain < 0.5, "sobre sabão o motor não força (%.2f)" % robot.scrub_strain)
	# the polisher's carried wax: a partial cosmetic shine, never polish progress
	if wood:
		var pf := wood.polish_fraction()
		wood.smear_polish(wood.global_position, 0.2, 0.9)
		_check(wood.polish_fraction() == pf, "cera arrastada não conta progresso")
		# driving off a waxed strip while polishing leaves a smooth fading shine (100% -> 0 over ~1.25 m)
		await create_timer(FloorPatch.WAX_FILL_S + 0.3).timeout  # the completion fill above ends first
		wood.waxed = false  # a fresh unwaxed floor for this check
		wood.call(&"_build_wax")
		wood.set(&"_pol_cov", 0)
		wood.set(&"_wax_cov", 0)
		if wood.wants_wax():
			var z0 := wood.global_position.z - wood.size.y * 0.5 + 0.25
			var x0 := wood.global_position.x - wood.size.x * 0.5
			var wxx := x0
			while wxx < x0 + 0.6:
				var wq := Vector3(wxx, 0, z0)
				wood.wax(wq, 0.2, 1.0)
				wood.polish(wq, 0.2)
				wxx += 0.05
			robot.product = &"cera"
			robot.tanks[&"cera"] = robot.water_max
			robot.forced_scrub = true
			robot.set(&"_heading", -PI * 0.5)
			robot.rotation.y = -PI * 0.5
			for i in 170:
				robot.global_position = Vector3(x0 + 0.2 + 0.012 * i, robot.global_position.y, z0)
				robot.velocity = Vector3.ZERO
				await physics_frame
			robot.forced_scrub = false
			var ramp: Array[float] = []
			for d: float in [0.3, 0.45, 0.75, 1.05, 1.45]:  # the wax stamp reaches ~0.25 past the last centre
				ramp.append(wood.polish_at(Vector3(x0 + 0.6 + d, 0, z0)))
			# (human, final rule) polishing never drags shine off the wax: nothing past the edge smudge
			var smooth: bool = ramp.max() < 0.05
			for i in 4:
				pass
			print("wax ramp ", ramp)
			_check(smooth, "polir saindo da cera não arrasta brilho pra fora %s" % str(ramp))
			# wax a square, polish across its edge outward many times: no polish more than a few cm out
			var sq0 := Vector3(x0 + 0.3, 0, z0 + 0.9)
			for ix in 5:
				for iz in 5:
					wood.wax(sq0 + Vector3(ix * 0.08, 0, iz * 0.08), 0.12, 1.0)
			for rep in 6:
				for k in 20:
					wood.polish(sq0 + Vector3(0.16 + k * 0.04, 0, 0.16), 0.21)
			var wi2: Image = wood.get(&"_wax_img")
			var ox := wood.global_position.x - wood.size.x * 0.5
			var oz := wood.global_position.z - wood.size.y * 0.5
			var far_pol := 0
			var rr := int(0.06 * FloorPatch.WAX_PX)
			var bx0 := maxi(int((sq0.x - 0.3 - ox) * FloorPatch.WAX_PX), 0)
			var bx1 := mini(int((sq0.x + 1.3 - ox) * FloorPatch.WAX_PX), wi2.get_width())
			var by0 := maxi(int((sq0.z - 0.3 - oz) * FloorPatch.WAX_PX), 0)
			var by1 := mini(int((sq0.z + 0.7 - oz) * FloorPatch.WAX_PX), wi2.get_height())
			for yy in range(by0, by1):
				for xx in range(bx0, bx1):
					var tp := wi2.get_pixel(xx, yy)
					if tp.g < 0.05 or tp.r >= FloorPatch.WAX_ON:
						continue
					var near_wax := false
					for dy in range(-rr, rr + 1, 2):
						for dx in range(-rr, rr + 1, 2):
							var qx := clampi(xx + dx, 0, wi2.get_width() - 1)
							var qy := clampi(yy + dy, 0, wi2.get_height() - 1)
							if wi2.get_pixel(qx, qy).r >= FloorPatch.WAX_ON:
								near_wax = true
					if not near_wax:
						far_pol += 1
			_check(far_pol == 0, "polir pra fora do quadrado de cera não pinta brilho a mais de 6 cm (%d texels)" % far_pol)
			# what the eye sees = what the logic counts (human: the scanner said "not polished" over
			# polished-looking wood). The shader's 3 states use the same cut (0.5 on R and G, the
			# FloorPatch.texel_* rules); every texel the look calls polished/waxed must be counted.
			# A polisher crossing the wax edge (smudge) and the carried tail never reach WAX_ON.
			var bare_q := Vector3(x0 + 0.6 + 1.2, 0, z0 + 0.9)
			var wimg: Image = wood.get(&"_wax_img")
			var before_far := wimg.get_pixel(clampi(int((bare_q.x - (wood.global_position.x - wood.size.x * 0.5)) * FloorPatch.WAX_PX), 0, wimg.get_width() - 1), clampi(int((bare_q.z - (wood.global_position.z - wood.size.y * 0.5)) * FloorPatch.WAX_PX), 0, wimg.get_height() - 1))
			wood.polish(bare_q, 0.21)
			for i in 8:
				wood.polish(Vector3(x0 + 0.3, 0, z0 + 0.1 + i * 0.03), 0.21)  # across the strip's side edge
			wimg = wood.get(&"_wax_img")
			var after_far := wimg.get_pixel(clampi(int((bare_q.x - (wood.global_position.x - wood.size.x * 0.5)) * FloorPatch.WAX_PX), 0, wimg.get_width() - 1), clampi(int((bare_q.z - (wood.global_position.z - wood.size.y * 0.5)) * FloorPatch.WAX_PX), 0, wimg.get_height() - 1))
			_check(after_far == before_far, "polir longe da cera não faz nada")
			var skip: PackedByteArray = wood.get(&"_wax_skip")
			var n_pol := 0
			var n_wax := 0
			var bad_tail := 0
			for yy in wimg.get_height():
				for xx in wimg.get_width():
					if not skip.is_empty() and skip[yy * wimg.get_width() + xx] != 0:
						continue
					var t := wimg.get_pixel(xx, yy)
					var look_waxed := t.r >= 0.5  # shader: smoothstep(0.47, 0.53, r), centred on the same cut
					var look_pol := look_waxed and t.g >= 0.5
					n_wax += 1 if look_waxed else 0
					n_pol += 1 if look_pol else 0
					if look_pol != FloorPatch.texel_polished(t.r, t.g) or (look_waxed and not look_pol) != FloorPatch.texel_needs_polish(t.r, t.g):
						bad_tail += 1
			_check(n_pol == int(wood.get(&"_pol_cov")) and n_wax == int(wood.get(&"_wax_cov")) and bad_tail == 0, "o visual da cera bate com a lógica texel a texel (polido %d/%d, encerado %d/%d)" % [n_pol, wood.get(&"_pol_cov"), n_wax, wood.get(&"_wax_cov")])

	# --- scrubbing over soap already there costs no soap, and works with an empty tank ---
	var cl := _clean_point()
	_check(not cl.is_empty(), "há um chão limpo para o teste da espuma")
	if not cl.is_empty():
		var cp: FloorPatch = cl[0]
		var cq: Vector3 = cl[1]
		cp.add_foam(cq, 0.5, 1.0, 0.4)
		robot.product = &"desengordurante"
		robot.tanks[&"desengordurante"] = 0.0
		robot.water_changed.emit(robot.water, robot.water_max)
		robot.forced_scrub = true
		var striding := false
		for i in 30:
			robot.global_position = cq + Vector3(-0.15 + 0.01 * i, 0, 0)
			await physics_frame
			striding = striding or robot.scrub_strain < 0.5
		robot.forced_scrub = false
		_check(striding, "esfrega espuma que já está lá com o tanque vazio")
		# soap on a floor with nothing to clean pops away by itself
		var f0 := cp.foam_total()
		for i in 240:
			await physics_frame
		_check(cp.foam_total() < f0 * 0.5, "espuma em chão limpo some sozinha (%.1f -> %.1f)" % [f0, cp.foam_total()])
	# --- the dryer standing still: the dry area grows to ~2x the body ---
	robot.product = &"secador"
	robot.global_position = c + Vector3(-2.5, 0, 1.5)
	robot.velocity = Vector3.ZERO
	robot.forced_scrub = false
	robot.forced_mop = true
	for i in 300:
		robot.velocity = Vector3.ZERO
		await physics_frame
	robot.forced_mop = false
	var dr: float = robot.get(&"_dry_r")
	_check(dr > Robot.RADIUS * 1.8, "secador parado aumenta a área seca (%.2f m)" % dr)
	# --- the dryer's vent heat always cools off, however the drying stops (human: once stuck lit) ---
	var heat: DryerHeat = robot.dryer_heat
	for way: String in ["solta", "troca", "roda"]:
		robot.product = &"secador"
		robot.forced_mop = true
		for i in 60:
			await physics_frame
		var hot := heat.vent()
		match way:
			"solta": robot.forced_mop = false
			"troca": robot.product = &"agua"
			"roda": robot.wheel_open = true
		for i in 100:
			await physics_frame
		_check(hot > 0.5 and heat.vent() < 0.01, "saídas esfriam (%s): %.2f -> %.2f" % [way, hot, heat.vent()])
		robot.forced_mop = false
		robot.wheel_open = false
	# --- multi-pass washing: the runner needs 2 full passes; the first leaves it about half dirty ---
	var multi := false
	for r2: Rug in get_nodes_in_group(Rug.GROUP):
		if r2.round_rug or r2.wash_passes != 2:
			continue
		multi = true
		r2.reset_dirt()  # earlier checks drove the robot over it
		var rp := _grid(r2)
		await _wash_cycle(r2, rp)
		var ws: Dictionary = r2.wash_state()
		_check(ws.done == 1 and not r2.done, "1ª etapa de 2: ainda não terminou (%s)" % str(ws))
		_check(r2.stats().dirt > 0.35 and r2.stats().dirt < 0.65, "depois de 1 etapa ainda encardido (%.2f)" % r2.stats().dirt)
		await _wash_cycle(r2, rp)
		_check(r2.done, "2ª etapa: tapete limpo")
		# the Corredor is done with its runner: the crooked runner straightens (PropTidy room-complete hook)
		for i in 60:
			await physics_frame
		_check(absf(r2.rotation.y) < 0.01 and not r2.crooked and r2.position.distance_to(Vector3(0.75, 0, -1.6)) < 0.01, "corredor pronto: a passadeira se endireita (%.3f, %s)" % [r2.rotation.y, str(r2.position)])
	_check(multi, "a casa tem um tapete de 2 etapas")
	# --- the pass state machine, 3 passes, sloppy coverage (the robot misses bits of the edge) ---
	var r4 := Rug.new()
	r4.round_rug = true
	r4.size = Vector2(1.2, 1.2)
	r4.wash_passes = 3
	r4.position = Vector3(40, 0, 40)
	root.add_child(r4)
	await physics_frame
	_check(r4.stats().dirt > 0.99 and r4.clean_fraction() < 0.01, "tapete de 3 etapas começa sujo")
	var sloppy: Array[Vector3] = []
	var all4 := _grid(r4)
	for i in all4.size():
		if i % 9 != 4:
			sloppy.append(all4[i])
	var last_frac := 0.0
	for k in 3:
		await _wash_cycle(r4, sloppy, false)
		var w4: Dictionary = r4.wash_state()
		var want := 1.0 - float(k + 1) / 3.0
		if k < 2:
			_check(w4.done == k + 1 and not r4.done, "etapa %d de 3 avança logo depois do enxágue, molhado (%s)" % [k + 1, str(w4)])
			_check(absf(r4.stats().dirt - want) < 0.06, "etapa %d tira a sua parte (%.2f, quer %.2f)" % [k + 1, r4.stats().dirt, want])
			_check(r4.rinse_hint() == "", "a etapa já falou (sem 'secar')")
		else:
			_check(r4.rinse_hint() == "Espuma fora! Agora secar.", "última etapa enxaguada: agora secar")
		_check(r4.clean_fraction() > last_frac, "o % do cômodo sobe a cada etapa (%.2f)" % r4.clean_fraction())
		last_frac = r4.clean_fraction()
	for p in all4:
		r4.dry(p, 0.17, 1.0)
	await physics_frame
	_check(r4.done and r4.clean_fraction() == 1.0, "3 etapas + secar: tapete limpo")
	# a rinse that leaves grime in the pass: no "secar", it asks to scrub more
	var r5 := Rug.new()
	r5.size = Vector2(1.0, 1.0)
	r5.wash_passes = 2
	r5.position = Vector3(44, 0, 40)
	root.add_child(r5)
	await physics_frame
	var half: Array[Vector3] = []
	for p in _grid(r5):
		if r5.to_local(p).x < 0.0:
			half.append(p)
	await _wash_cycle(r5, half, false)
	_check(r5.passes_done == 0 and r5.rinse_hint() == "Ainda encardido… esfregar mais.", "meio tapete lavado: esfregar mais, não secar")
	# water on a rug already below the pass floor never puts grime back
	r5.fill_state(Color(0, 0, 0, 0))
	for p in _grid(r5):
		r5.rinse(p, 0.17, 1.0)
	_check(r5.stats().dirt < 0.01, "água num tapete limpo não suja (%.2f)" % r5.stats().dirt)
	# the HUD bar parts rise continuously inside a pass: half rinsed = rinse ~0.5, and soap coverage
	# does not drop when the soap turns into foam or is rinsed off
	var r6 := Rug.new()
	r6.size = Vector2(1.0, 1.0)
	r6.wash_passes = 2
	r6.position = Vector3(48, 0, 40)
	root.add_child(r6)
	await physics_frame
	var g6 := _grid(r6)
	for p in g6:
		r6.add_soap(p, 0.17, 1.0)
	var s_soap: float = r6.pass_progress().soap
	for p in g6:
		r6.scrub(p, 0.17, 1.0)
	var pp1: Dictionary = r6.pass_progress()
	var half6: Array[Vector3] = []
	for p in g6:
		if r6.to_local(p).x < 0.0:
			half6.append(p)
	for k in 2:
		for p in half6:
			r6.rinse(p, 0.17, 1.0)
	var pp2: Dictionary = r6.pass_progress()
	_check(pp1.soap >= s_soap and pp2.soap >= s_soap and pp1.scrub > 0.9, "sabão não cai ao esfregar/enxaguar (%.2f %.2f %.2f)" % [s_soap, pp1.soap, pp2.soap])
	_check(pp2.rinse > 0.35 and pp2.rinse < 0.75, "meio enxágue = barra de enxágue no meio (%.2f)" % pp2.rinse)
	# rounded corners: the box corner of a rectangular rug is off the rug (no dirt, no FX, no slab)
	for r3: Rug in get_nodes_in_group(Rug.GROUP):
		if not r3.round_rug:
			var corner := r3.to_global(Vector3(r3.size.x * 0.5 - 0.01, 0, r3.size.y * 0.5 - 0.01))
			var side := r3.to_global(Vector3(r3.size.x * 0.5 - 0.01, 0, 0))
			_check(not r3.contains(corner) and r3.contains(side), "cantos arredondados no tapete retangular")
	# --- soap over soap is nearly free (human): a 2nd Ensaboar pass over the same floor strip ---
	_check(is_equal_approx(Robot.soap_use_k(1.0), 1.0) and Robot.soap_use_k(0.0) <= 0.2 and Robot.soap_use_k(0.0) >= 0.1, "sabão: taxa cheia no novo, 10-20%% sobre sabão")
	var at := c + Vector3(-2.0, 0, 0.85)
	var d1 := await _soap_pass(robot, at, 50)  # longer: the 2nd run stays on soaped floor
	var d2 := await _soap_pass(robot, at, 25)
	_check(d1 > 0.0 and d2 < d1 * 0.3, "passar sabão de novo no mesmo lugar gasta bem menos (%.4f -> %.4f por frame)" % [d1, d2])
	await _collection_checks()
	_end()


## The rug collector's rugs (Rug.make): every shape follows its outline (mask, slab), the API, pile,
## washed, thinner ruin, and the 4.5 m rug's cost.
func _collection_checks() -> void:
	var space := root.get_world_3d().direct_space_state
	var shapes := [&"retangular", &"quadrado", &"redondo", &"oval", &"s", &"nuvem", &"estrela", &"serpentina", &"zigzag", &"coracao", &"bolha", &"quebra_cabeca", &"zigue_zague"]
	var made: Array[Rug] = []
	for i in shapes.size():
		var spec := {"id": StringName("t%d" % i), "kind": &"kilim", "name": "kilim", "shape": shapes[i], "pile": &"fino", "size": 1.2}
		var fp := Rug.footprint(spec)
		var r := Rug.make(spec)
		r.position = Vector3(60 + i * 2.0, 0, 60)
		root.add_child(r)
		made.append(r)
		_check(r.size == fp and is_equal_approx(fp.x, 1.2), "footprint = tamanho do tapete %s (%s)" % [shapes[i], fp])
	await physics_frame
	await physics_frame
	var hit := func(p: Vector3) -> bool:
		var q := PhysicsShapeQueryParameters3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.02  # thicker than the slab: touches its top and bottom faces (a trimesh is hollow)
		q.shape = sp
		q.transform = Transform3D(Basis(), p + Vector3(0, 0.006, 0))
		q.collision_mask = 1 << (Rug.LAYER - 1)
		return not space.intersect_shape(q, 1).is_empty()
	for i in made.size():
		var r := made[i]
		var c := r.global_position
		var fill := float(r._n_inside) / float(r._res.x * r._res.y)
		_check(r.contains(c) and fill > 0.3 and fill < 1.0, "%s: área dentro do formato (%.2f)" % [shapes[i], fill])
		# footprint() is the bounding box (house-gen tiles the room as an even mosaic): the outline fits it
		# and nearly fills it on both axes
		var lo := Vector2.INF
		var hi := -Vector2.INF
		for q: Vector2 in r._outline(0.0):
			lo = lo.min(q)
			hi = hi.max(q)
		var ext := hi - lo
		_check(lo.x >= -r.size.x * 0.5 - 0.005 and hi.x <= r.size.x * 0.5 + 0.005 and lo.y >= -r.size.y * 0.5 - 0.005 and hi.y <= r.size.y * 0.5 + 0.005 \
			and ext.x > r.size.x * 0.85 and ext.y > r.size.y * 0.75, "%s: cabe na caixa do footprint (%s em %s)" % [shapes[i], ext, r.size])
		_check(hit.call(c), "%s: a borda física existe no meio" % shapes[i])
		if r._shape == 3:  # band rugs: square ends may reach a box corner; past the cut there is no rug
			var e0: Vector2 = r._s_pts[0] - (r._s_pts[1] - r._s_pts[0]).normalized() * 0.05
			_check(not hit.call(r.to_global(Vector3(e0.x, 0, e0.y))) and hit.call(r.to_global(Vector3(r._s_pts[1].x, 0, r._s_pts[1].y))), "%s: ponta reta cortada no lugar" % shapes[i])
		else:
			_check(not hit.call(c + Vector3(r.size.x * 0.5 - 0.01, 0, r.size.y * 0.5 - 0.01)), "%s: canto da caixa fora da borda física" % shapes[i])
	# concave shapes: the notch is off the rug (mask, slab, contains agree)
	var s_rug := made[4]
	var xe := s_rug.size.x * 0.5 - s_rug._s_hw
	var notch := s_rug.to_global(Vector3(xe * 0.5, 0, -(s_rug.size.y * 0.5 - s_rug._s_hw)))
	_check(not s_rug.contains(notch) and not hit.call(notch), "S: a curva de dentro fica fora do tapete")
	var star := made[6]
	var between := star.to_global(Vector3.FORWARD * star.size.x * 0.42)  # -z: the valley between two tips
	_check(not star.contains(between) and not hit.call(between), "estrela: entre as pontas fica fora do tapete")
	# API: task_id, washed, pile
	var got := []
	made[0].washed.connect(func(r: Rug) -> void: got.append(r.task_id))
	made[0].fill_state(Color(0, 0, 0, 0))
	made[0]._try_complete()
	_check(got == [&"t0"], "washed avisa com o task_id (%s)" % str(got))
	var fofo := Rug.make({"id": &"f", "kind": &"banheiro", "name": "de banheiro", "shape": &"redondo", "pile": &"fofo", "size": 0.8})
	fofo.position = Vector3(60, 0, 64)
	root.add_child(fofo)
	_check(fofo.thickness() > made[1].thickness() + 0.015, "fofo é mais alto que fino (%.3f vs %.3f)" % [fofo.thickness(), made[1].thickness()])
	fofo.fill_state(Color(-1, -1, -1, 1.0))
	made[1].fill_state(Color(-1, -1, -1, 1.0))
	for k in 3:
		fofo.dry(fofo.global_position, 0.2, 0.3)
		made[1].dry(made[1].global_position, 0.2, 0.3)
	_check(fofo.sample(fofo.global_position).a > made[1].sample(made[1].global_position).a + 0.05, "tapete fofo seca mais devagar")
	# thinner ruins a rug for good: rinsing and drying do not bring it back
	var rr := made[2]
	for k in 10:
		rr.ruin(rr.global_position, 0.17, 0.3)
	var rf := rr.ruined_fraction()
	for k in 3:
		rr.rinse(rr.global_position, 0.25, 1.0)
		rr.dry(rr.global_position, 0.25, 1.0)
	_check(rf > 0.05 and rr.ruined_fraction() == rf, "thinner estraga o tapete para sempre (%.3f -> %.3f)" % [rf, rr.ruined_fraction()])
	# thinner ruins carpet floors too; other floors are untouched
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if not p.is_carpet():
			p.ruin(p.global_position, 0.17, 1.0)
			_check(p.ruined_fraction() == 0.0, "thinner não estraga piso que não é carpete (%s)" % p.material_id)
			break
	var carpet := FloorPatch.new()
	carpet.material_id = "Carpet016"
	carpet.size = Vector2(1, 1)
	carpet.position = Vector3(70, 0, 70)
	root.add_child(carpet)
	await process_frame
	carpet.ruin(carpet.global_position, 0.17, 1.0)
	_check(carpet.ruined_fraction() > 0.05, "thinner estraga o carpete (%.3f)" % carpet.ruined_fraction())
	# the giant rug (4.5 m): built and brushed within budget
	var t0 := Time.get_ticks_usec()
	var g := Rug.make({"id": &"g", "kind": &"persa", "name": "persa", "shape": &"retangular", "pile": &"fino", "size": 4.5})
	g.position = Vector3(80, 0, 60)
	root.add_child(g)
	var t_build := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	for k in 60:
		g.rinse(g.global_position + Vector3(k * 0.02, 0, 0), 0.2, 0.05)
		g._process(0.016)
	var t_brush := (Time.get_ticks_usec() - t0) / 1000.0 / 60.0
	print("PERF tapete 4.5 m: monta %.0f ms, pincel+upload %.2f ms/frame, máscara %s" % [t_build, t_brush, g._res])
	_check(t_build < 400.0 and t_brush < 4.0, "tapete gigante cabe no orçamento (%.0f ms, %.2f ms/frame)" % [t_build, t_brush])
	# the 14 m serpente ("exotica"): size = its length along the curve, built and brushed within budget
	var sspec := {"id": &"serp", "kind": &"ondas", "name": "ondas", "shape": &"serpente", "pile": &"fino", "size": 14.0}
	var spts := Rug.serpente_path(sspec)
	var slen := 0.0
	for k in spts.size() - 1:
		slen += spts[k].distance_to(spts[k + 1])
	_check(absf(slen - 14.0) < 0.4, "serpente: comprimento ao longo da curva = size (%.2f m)" % slen)
	t0 = Time.get_ticks_usec()
	var sg := Rug.make(sspec)
	sg.position = Vector3(100, 0, 60)
	root.add_child(sg)
	var s_build := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	for k in 60:
		sg.rinse(sg.to_global(Vector3(spts[k % spts.size()].x, 0, spts[k % spts.size()].y)), 0.2, 0.05)
		sg._process(0.016)
	var s_brush := (Time.get_ticks_usec() - t0) / 1000.0 / 60.0
	print("PERF serpente 14 m: caixa %s, monta %.0f ms, pincel+upload %.2f ms/frame, máscara %s" % [sg.size, s_build, s_brush, sg._res])
	_check(s_build < 600.0 and s_brush < 4.0, "serpente de 14 m cabe no orçamento (%.0f ms, %.2f ms/frame)" % [s_build, s_brush])
	var on_mid := sg.to_global(Vector3(spts[32].x, 0, spts[32].y))
	_check(Rug.at(self, on_mid) == sg, "serpente: o meio da curva é tapete")
	var mid_n := (spts[33] - spts[31]).normalized().orthogonal()
	var off_mid := spts[32] + mid_n * (Rug.serpente_width(sspec) * 0.5 + 0.12)
	_check(sg._edge_dist(off_mid) < 0.0, "serpente: ao lado da curva não é tapete")
	# house-gen's route: spec.path (world xz control points) -> placed rug following it
	var route: Array = [Vector2(110, 50), Vector2(113, 50), Vector2(113, 53), Vector2(117, 53)]
	var rp := Rug.make({"id": &"rota", "kind": &"ondas", "shape": &"serpente", "size": 10.0, "width": 0.6, "path": route})
	root.add_child(rp)
	await process_frame
	var on_route := true
	for q: Vector2 in [route[1], route[2], (route[0] + route[1]) * 0.5, (route[2] + route[3]) * 0.5]:  # square ends: the end points are the cut
		on_route = on_route and Rug.at(self, Vector3(q.x, 0, q.y)) == rp
	var fp2 := Rug.footprint({"shape": &"serpente", "size": 10.0, "width": 0.6, "path": route})
	_check(on_route and fp2.x > 7.0 and fp2.y > 3.5, "serpente segue a rota da casa (caixa %s)" % fp2)
	# doll-size rugs (0.18-0.3 m): a sane mask, and they wash to done
	for dsz in [0.18, 0.3]:
		var doll := Rug.make({"id": &"boneca", "kind": &"banheiro", "shape": &"redondo", "size": dsz})
		doll.position = Vector3(120, 0, 60 + dsz * 10.0)
		root.add_child(doll)
		await process_frame
		var c3 := doll.global_position
		await _wash_cycle(doll, [c3] as Array[Vector3])
		_check(doll._res.x >= 8 and doll.done and Rug.at(self, c3) == doll, "tapete de boneca %.2f m: máscara %s, lava até o fim" % [dsz, doll._res])
		doll.queue_free()
	sg.queue_free()
	rp.queue_free()
	for r in made:
		r.queue_free()
	fofo.queue_free()
	g.queue_free()
	carpet.queue_free()


func _end() -> void:
	for f in _fails:
		print("FALHA %s" % f)
	print("RESULTADO: %s" % ("ok" if _fails.is_empty() else "%d falhas" % _fails.size()))
	quit(0 if _fails.is_empty() else 1)


func _grid(rug: Rug) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var h := rug.size * 0.5 + Vector2(0.1, 0.1)
	var x := -h.x
	while x <= h.x:
		var z := -h.y
		while z <= h.y:
			out.append(rug.to_global(Vector3(x, 0, z)))
			z += 0.08
		x += 0.08
	return out


## Average speed driving +X for a moment from `at`.
func _speed(robot: Robot, at: Vector3) -> float:
	robot.global_position = at
	robot.velocity = Vector3.ZERO
	robot.forced_input = Vector2(1, 0).rotated(robot.camera.global_rotation.y) if robot.camera else Vector2(1, 0)
	for i in 45:  # the strain eases in (~0.5 s): measure the settled speed
		await physics_frame
	var p0 := robot.global_position
	for i in 12:
		await physics_frame
	robot.forced_input = Vector2.ZERO
	return robot.global_position.distance_to(p0) / (12.0 / 60.0)


## [patch, point] of a strong stain on a non-grass patch.
func _stained_patch() -> Array:
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.grass or p.done or p.stain_kind == &"tinta_seca":
			continue
		for y in 30:
			for x in 30:
				var q := p.global_position + Vector3((x / 29.0 - 0.5) * p.size.x * 0.9, 0, (y / 29.0 - 0.5) * p.size.y * 0.9)
				if p.sample(q, 0.0).y > 0.85:
					return [p, q]
	return []


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


## [patch, point] of thick dust on a plain floor (no grass, no rug, not done).
func _dusty_point() -> Array:
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.grass or p.done:
			continue
		for y in 30:
			for x in 30:
				var q := p.global_position + Vector3((x / 29.0 - 0.5) * p.size.x * 0.7, 0, (y / 29.0 - 0.5) * p.size.y * 0.7)
				if p.sample(q, 0.0).x > 0.6 and Rug.at(self, q, 0.5) == null:
					return [p, q]
	return []


## A floor point with nothing to clean in a 0.5 m disc (no dust, no stain, no rug).
func _clean_point() -> Array:
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.grass:
			continue
		for y in 12:
			for x in 12:
				var q := p.global_position + Vector3((x / 11.0 - 0.5) * p.size.x * 0.5, 0, (y / 11.0 - 0.5) * p.size.y * 0.5)
				if Rug.at(self, q, 0.7) != null:
					continue
				var ok := true
				for k in 16:
					var e := q + Vector3(cos(k * 0.39), 0, sin(k * 0.39)) * (0.1 + 0.4 * (k % 4) / 3.0)
					var s := p.sample(e, 0.0)
					if not p.contains(e, 0.0) or s.x > 0.03 or s.y > 0.03:
						ok = false
						break
				if ok:
					return [p, q]
	return []


## One full wash through the Rug API: soap, scrub, rinse twice, dry.
func _wash_cycle(r: Rug, pts: Array[Vector3], dry := true) -> void:
	for p in pts:
		r.add_soap(p, 0.17, 1.0)
	for p in pts:
		r.scrub(p, 0.17, 1.0)
	for k in 2:
		for p in pts:
			r.rinse(p, 0.17, 1.0)
	for p in (pts if dry else [] as Array[Vector3]):
		r.dry(p, 0.17, 1.0)
	await physics_frame


## Tank spent by one Ensaboar (Sabão + MOP) run along a floor strip from `at` (the same path each call).
func _soap_pass(robot: Robot, at: Vector3, frames: int) -> float:
	robot.product = &"desengordurante"
	robot.tanks[&"desengordurante"] = robot.water_max
	robot.global_position = at
	robot.rotation = Vector3.ZERO
	robot.velocity = Vector3.ZERO
	robot.forced_mop = true
	robot.forced_input = Vector2(1, 0).rotated(robot.camera.global_rotation.y) if robot.camera else Vector2(1, 0)
	for i in 20:  # up to speed (the start is the same for both runs)
		await physics_frame
	var t0: float = robot.tanks[&"desengordurante"]
	for i in frames:
		await physics_frame
	robot.forced_input = Vector2.ZERO
	robot.forced_mop = false
	return (t0 - robot.tanks[&"desengordurante"]) / frames  # per frame
