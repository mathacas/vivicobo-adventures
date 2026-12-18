extends SceneTree
## Wall occlusion (docs/arquitetura.md "Wall occlusion") on Fase 1, Kitnet, Mercadinho and Casa gerada
## (house_gen_check's seeds 1, 8, 9), by number:
##   1 frame 1: every segment already at its goal (outer sides facing the camera low, far sides tall,
##     partitions low), no ease-in;
##   2 the robot hugging a far outer wall, and a partition from the camera side: that segment stays uncut;
##   3 the robot just behind a partition (far side): that segment drops to OCCLUDE_H, no other segment cuts;
##   4 a camera step: the new facing sides end low, the old ones tall; eased (overshoot <= 10 % of the drop,
##     no jump > 0.25 m / frame);
##   5 hysteresis: the robot shaking 3 cm across the ray's edge flips `occluding` at most once;
##   6 the yard (levels with one): robot in the yard, view from behind the house: the front segment cuts;
##   7 joints: no two wall meshes of different segments overlap (bodies, caps, skirting).
##   8 hung props (range hood, shelf...): the robot in front of one, seen from behind its wall: it fades;
##     seen from the front, or the robot away: solid again;
##   9 tall floor props (fridge): the robot behind one opens its see-through hole (Robot._covered).
## Prints "RESULTADO: ok" or "FALHA <what>" lines.

const LEVELS := [["res://scenes/levels/fase1.tscn", 0], ["res://scenes/levels/kitnet.tscn", 0],
	["res://scenes/levels/mercadinho.tscn", 0], ["res://scenes/levels/casa_gerada.tscn", 1],
	["res://scenes/levels/casa_gerada.tscn", 8], ["res://scenes/levels/casa_gerada.tscn", 9], ["res://scenes/levels/casa.tscn", 0]]

var _fails := PackedStringArray()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
		print("FALHA " + what)


func _initialize() -> void:
	for e: Array in LEVELS:
		await _level(e[0], e[1])
	print("RESULTADO: %s" % ("ok" if _fails.is_empty() else "%d falhas" % _fails.size()))
	quit(0 if _fails.is_empty() else 1)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _level(path: String, house_seed: int) -> void:
	var lvl: Node3D = load(path).instantiate()
	if house_seed != 0:
		lvl.set(&"house_seed", house_seed)
	var tag := path.get_file().get_basename() + ("/%d" % house_seed if house_seed != 0 else "")
	root.add_child(lvl)
	await _frames(2)  # process_frame fires before the nodes' _process: 2 = the first frame they drew
	var wo := lvl.get_node_or_null(^"WallOcclusion") as WallOcclusion
	var robot := lvl.get(&"robot") as Robot
	var cam := lvl.get(&"camera") as IsoCamera
	if wo == null or robot == null or cam == null:
		_check(false, "%s: sem WallOcclusion / robô / câmera" % tag)
		lvl.queue_free()
		await process_frame
		return
	# 1 frame 1
	var bad := 0
	for s in wo.segments:
		var want := s.base_h
		if s.facing:
			want = wo.low_h
		if s.occluding:
			want = minf(want, WallOcclusion.OCCLUDE_H)
		if absf(s.h - want) > 0.001 or absf(s.h - s.goal) > 0.001:
			bad += 1
	_check(bad == 0, "%s: quadro 1, %d paredes fora da altura" % [tag, bad])
	robot.set_physics_process(false)  # moved by hand; the camera keeps following it
	var back := Vector2(sin(deg_to_rad(cam.goal_yaw())), cos(deg_to_rad(cam.goal_yaw())))
	# 2 hugging a far outer wall from inside, and a partition from the camera side
	var far := _pick(wo, func(s: WallOcclusion.Seg) -> bool: return s.kind == &"outer" and not s.facing and s.bottom == 0.0)
	if far:
		_place(robot, far, -far.normal, far.half_t + Robot.RADIUS + 0.01, 0.5)
		await _frames(90)
		_check(not far.occluding and absf(far.h - far.base_h) < 0.002, "%s: robô colado na parede do fundo cortou ela (h %.2f)" % [tag, far.h])
	var parts := wo.segments.filter(func(s: WallOcclusion.Seg) -> bool: return s.kind == &"part" and s.bottom == 0.0 and maxf(s.rect.size.x, s.rect.size.y) > 0.7)
	parts.sort_custom(func(a: WallOcclusion.Seg, b: WallOcclusion.Seg) -> bool: return maxf(a.rect.size.x, a.rect.size.y) > maxf(b.rect.size.x, b.rect.size.y))
	if not parts.is_empty():
		var p: WallOcclusion.Seg = parts[0]
		_place(robot, p, p.normal * signf(p.normal.dot(back)), p.half_t + Robot.RADIUS + 0.01, 0.5)  # the camera side
		await _frames(90)
		_check(not p.occluding and absf(p.h - p.base_h) < 0.002, "%s: robô do lado da câmera cortou a divisória (h %.2f)" % [tag, p.h])
	# 3 just behind a partition: only that one drops (a spot where the sight line crosses no other wall)
	var done3 := false
	for p: WallOcclusion.Seg in parts.slice(0, 6):
		var away := -p.normal * signf(p.normal.dot(back))
		for spot: Vector2 in [Vector2(0.5, 0.2), Vector2(0.3, 0.2), Vector2(0.7, 0.2), Vector2(0.2, 0.35), Vector2(0.8, 0.35), Vector2(0.5, 0.35)]:
			_place(robot, p, away, p.half_t + spot.y, spot.x)
			await _frames(40)
			var others := 0
			for s in wo.segments:
				if s != p and s.occluding:
					others += 1
			if p.occluding and p.h <= WallOcclusion.OCCLUDE_H + 0.01 and others == 0:
				done3 = true
				await _hysteresis(wo, robot, cam, p, away, tag)  # 5
				break
		if done3:
			break
	_check(parts.is_empty() or done3, "%s: robô atrás de uma divisória não cortou só ela" % tag)
	# 4 a camera step
	robot.global_position = Vector3(0, 0, 0)
	await _frames(40)
	var y0 := cam.goal_yaw()
	var old_facing := wo.segments.filter(func(s: WallOcclusion.Seg) -> bool: return s.facing and s.bottom == 0.0)
	cam.turn_step(1)
	var newcomer: WallOcclusion.Seg = null
	var trace: Array = []
	var hid := false
	for i in 90:
		await process_frame
		if newcomer == null:
			for s in wo.segments:
				if s.facing and s.bottom == 0.0 and not old_facing.has(s) and not s.occluding:
					newcomer = s
		if newcomer:
			hid = hid or newcomer.occluding  # the robot hid behind it: not a plain turn
			trace.append(newcomer.h)
	var wrong := 0
	for s in wo.segments:
		if s.bottom > 0.0 or s.occluding:
			continue
		if absf(s.h - (wo.low_h if s.facing else s.base_h)) > 0.01:
			wrong += 1
	_check(absf(cam.goal_yaw() - y0) > 45.0 and wrong == 0, "%s: depois de girar, %d paredes fora da altura" % [tag, wrong])
	if trace.size() > 2 and not hid:
		var lowest: float = trace.min()
		var jump := 0.0
		for i in range(1, trace.size()):
			jump = maxf(jump, absf(trace[i] - trace[i - 1]))
		var drop := newcomer.base_h - wo.low_h
		_check(wo.low_h - lowest <= 0.1 * drop + 0.001, "%s: a parede passou %.2f m do ponto ao baixar" % [tag, wo.low_h - lowest])
		_check(jump <= 0.25, "%s: salto de %.2f m num quadro" % [tag, jump])
	# 6 the yard: view from behind the house, robot in the yard behind a front segment
	if float(lvl.get(&"yard_d")) > 0.0:
		cam.yaw_deg = 225.0
		cam._yaw_goal = 225.0
		wo.snap()
		var front := _pick(wo, func(s: WallOcclusion.Seg) -> bool: return s.side == &"s" and s.bottom == 0.0 and s.rect.size.x > 0.6)
		if front:
			var c := front.rect.get_center()
			robot.global_position = Vector3(c.x, 0, c.y + front.half_t + 0.3)
			await _frames(40)
			_check(front.occluding and front.h <= WallOcclusion.OCCLUDE_H + 0.01, "%s: robô no quintal atrás da casa, parede da frente não cortou" % tag)
	await _props(lvl, wo, robot, cam, tag)  # 8, 9
	# 7 joints
	var meshes: Array = []
	for m: Node in get_nodes_in_group(&"wall"):
		if m is MeshInstance3D and (m as MeshInstance3D).is_visible_in_tree() and lvl.is_ancestor_of(m):
			meshes.append([(m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb(), int(m.get_meta(&"wall_segment", -1))])
	var overlaps := 0
	for i in meshes.size():
		for j in range(i + 1, meshes.size()):
			if meshes[i][1] >= 0 and meshes[i][1] == meshes[j][1]:
				continue
			var x: AABB = (meshes[i][0] as AABB).intersection(meshes[j][0])
			if x.size.x > 0.002 and x.size.y > 0.002 and x.size.z > 0.002:
				overlaps += 1
	_check(overlaps == 0, "%s: %d sobreposições de paredes" % [tag, overlaps])
	print("%s: %d trechos, %d malhas" % [tag, wo.segments.size(), meshes.size()])
	lvl.queue_free()
	await _frames(2)


func _pick(wo: WallOcclusion, f: Callable) -> WallOcclusion.Seg:
	var best: WallOcclusion.Seg = null
	for s in wo.segments:
		if f.call(s) and (best == null or maxf(s.rect.size.x, s.rect.size.y) > maxf(best.rect.size.x, best.rect.size.y)):
			best = s
	return best


## The robot at `frac` along segment s, `dist` off its centreline toward `dir`.
func _place(robot: Robot, s: WallOcclusion.Seg, dir: Vector2, dist: float, frac: float) -> void:
	var c := s.rect.position + s.rect.size * Vector2(frac, 0.5) if s.horiz else s.rect.position + s.rect.size * Vector2(0.5, frac)
	c += dir * dist
	robot.global_position = Vector3(c.x, 0, c.y)


func _hysteresis(wo: WallOcclusion, robot: Robot, cam: IsoCamera, s: WallOcclusion.Seg, away: Vector2, tag: String) -> void:
	var axis := Vector2(1, 0) if s.horiz else Vector2(0, 1)
	var c := s.rect.get_center() + away * (s.half_t + 0.2)
	var half := maxf(s.rect.size.x, s.rect.size.y) * 0.5
	# the edge: the first lateral offset where the ray (R_IN) no longer touches the box
	var edge := -1.0
	var u := half
	while u < half + 1.5:
		var p := c + axis * u
		if not wo._occludes(s, Vector3(p.x, 0, p.y), cam, false):
			edge = u
			break
		u += 0.01
	if edge < 0.0:
		return
	var flips := 0
	var was := s.occluding
	for i in 120:
		var p := c + axis * (edge + (0.015 if (i / 6) % 2 == 0 else -0.015))
		robot.global_position = Vector3(p.x, 0, p.y)
		await process_frame
		if s.occluding != was:
			flips += 1
			was = s.occluding
	_check(flips <= 1, "%s: histerese, %d trocas em 2 s" % [tag, flips])


func _props(lvl: Node3D, wo: WallOcclusion, robot: Robot, cam: IsoCamera, tag: String) -> void:
	# 8 hung props: on the back wall (-Z), so the view from behind it is yaw 225
	for p: WallOcclusion.PropOcc in wo.props:
		if p.aabb.size.y < 0.4 or p.aabb.position.z > (wo.segments[0].rect.end.y + 0.05):
			continue  # only the tall ones on the back wall (the shelf is thin; the pan is not hung)
		var name := String(p.node.name)
		await _behind(p.aabb.get_center(), robot, cam, wo, 225.0)
		await _frames(30)
		var t := (p.meshes[0] as GeometryInstance3D).transparency
		_check(p.occluding and t > 0.8 * WallOcclusion.PROP_FADE, "%s: %s não sumiu com o robô atrás dele (t %.2f)" % [tag, name, t])
		await _view(cam, wo, 45.0)
		await _frames(40)
		t = (p.meshes[0] as GeometryInstance3D).transparency
		_check(not p.occluding and t < 0.01, "%s: %s sumiu visto de frente (t %.2f)" % [tag, name, t])
		await _behind(p.aabb.get_center(), robot, cam, wo, 225.0)
		await _frames(30)
		robot.global_position = Vector3(0, 0, 1.0)
		var trace: Array = []
		for i in 50:
			await process_frame
			trace.append((p.meshes[0] as GeometryInstance3D).transparency)
		var jump := 0.0
		for i in range(1, trace.size()):
			jump = maxf(jump, absf(trace[i] - trace[i - 1]))
		_check(trace[-1] < 0.01, "%s: %s não voltou com o robô longe" % [tag, name])
		_check(jump < 0.25 * WallOcclusion.PROP_FADE, "%s: %s voltou de um salto (%.2f)" % [tag, name, jump])
	# 9 tall floor props: the fridge, from whichever diagonal sees it from behind
	var tt := lvl.get_node_or_null(^"TinyTreats")
	if tt == null:
		return
	for n: Node in tt.get_children():
		if not String(n.name).begins_with("fridge"):
			continue
		var a := AABB()
		var first := true
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			a = (m.global_transform * m.get_aabb()) if first else a.merge(m.global_transform * m.get_aabb())
			first = false
		var best := 0.0
		for yaw: float in [45.0, 135.0, 225.0, 315.0]:
			var c := a.get_center()
			c.y = a.position.y + a.size.y * 0.6
			await _behind(c, robot, cam, wo, yaw)
			var spot := Vector2(robot.global_position.x, robot.global_position.z)
			if Rect2(a.position.x, a.position.z, a.size.x, a.size.z).grow(Robot.RADIUS).has_point(spot):
				continue
			robot._covered = 0.0
			for i in 30:
				await physics_frame
				robot._update_covered(1.0 / 60.0)
			best = maxf(best, robot._covered)
		_check(best > 0.9, "%s: robô atrás da geladeira, sem o buraco (covered %.2f)" % [tag, best])


func _view(cam: IsoCamera, wo: WallOcclusion, yaw: float) -> void:
	cam.yaw_deg = yaw
	cam._yaw_goal = yaw
	wo.snap()
	await _frames(3)


## The robot on the floor where the camera's sight line through `point` lands (the camera follows it: its
## offset from the robot is measured once it settled at this yaw).
func _behind(point: Vector3, robot: Robot, cam: IsoCamera, wo: WallOcclusion, yaw: float) -> void:
	robot.global_position = Vector3(point.x, 0, point.z)
	await _view(cam, wo, yaw)
	await _frames(60)
	var off := cam.global_position - robot.global_position
	var at := point - off * ((point.y - Robot.HEIGHT * 0.5) / off.y)
	robot.global_position = Vector3(at.x, 0, at.z)
	await _frames(60)  # the camera follows
