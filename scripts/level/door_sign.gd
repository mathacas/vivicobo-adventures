class_name DoorSign
extends Node3D
## Room names on the floor at every room transition (human): every place where you cross from one
## room into another, a doorway in a low wall or an open edge shared with the next room (the living
## room opening into the hallway is "one big door"). One flat label per side, lying just inside the
## room it names, parallel to the opening and centred on it, so a robot coming through drives over
## it. Each opening is a crossing zone (a rect ZONE_DEPTH deep each side): while the robot is in it,
## BOTH names pop in (the room you are in and the one across); leaving it, they hold HOLD s and fade.
## Only the zone the robot is in shows (the nearest one where two overlap at a corner).
## White Kanit with a soft dark outline, readable on screen (camera yaw 45).
##
## Built from the house data: the openings are the edges two differently named rooms share
## (HouseLevel.rooms rects) minus the low walls on them (HouseLevel.partitions, with their door gaps).
## Hand-tuning, per room in its extras: "signs": {"<neighbour room>": Vector2 world position of this
## room's sign for the opening from that neighbour, or false for no sign there}.

const ZONE_DEPTH := 0.55  # m each side of the opening: the crossing zone (trigger)
const ZONE_PAD := 0.12    # m past each end of the opening, along it
const HOLD := 1.5      # s after leaving the zone, then fade
const INSIDE := 0.22   # m from the opening into the room (human: close to the threshold)
const MIN_OPENING := 0.4  # narrower than the robot (0.34) + slack: not a passage
const EPS := 0.001

## Per side (index 0 = side +normal, 1 = side -normal): the Label3D shown there, or null.
var _labels: Array = [null, null]
var _on := false
var _tweens: Array = [null, null]
var _normal := Vector3.ZERO
var _along := Vector3.ZERO
var _half_w := 0.0


## Builds the floor signs of every room transition of `level` (a HouseLevel). Returns the room
## names that got a sign (the others keep their floor label).
static func build_all(level: Node3D, partitions: Array, rooms: Array, door_w: float) -> Dictionary:
	# rooms with their names resolved ("" = same room as the row above)
	var rs: Array = []
	var last := ""
	for r: Array in rooms:
		if r[1] != "":
			last = r[1]
		rs.append({"name": last, "rect": r[2], "extra": r[6]})
	# shared edges between differently named rooms, merged per (line, pair of rooms)
	# key: "axis|coord|low name|high name" -> intervals along the line
	var edges := {}
	for i in rs.size():
		for j in rs.size():
			var a: Dictionary = rs[i]
			var b: Dictionary = rs[j]
			if a.name == b.name:
				continue
			var ra: Rect2 = a.rect
			var rb: Rect2 = b.rect
			# b right after a along x (vertical line x = c) or along z (horizontal line z = c)
			if absf(ra.end.x - rb.position.x) < EPS:
				_add_edge(edges, "x", ra.end.x, a.name, b.name, maxf(ra.position.y, rb.position.y), minf(ra.end.y, rb.end.y))
			if absf(ra.end.y - rb.position.y) < EPS:
				_add_edge(edges, "z", ra.end.y, a.name, b.name, maxf(ra.position.x, rb.position.x), minf(ra.end.x, rb.end.x))
	var named := {}
	for key: String in edges:
		var k := key.split("|")
		var axis := k[0]
		var c := float(k[1])
		var low_name := k[2]   # room on the lower-coordinate side (-normal)
		var high_name := k[3]  # room on the higher side (+normal)
		var open := _subtract(_merge(edges[key]), _walls_on(partitions, axis, c, door_w))
		for iv: Vector2 in open:
			if iv.y - iv.x < MIN_OPENING:
				continue
			var mid := (iv.x + iv.y) * 0.5
			var centre := Vector2(c, mid) if axis == "x" else Vector2(mid, c)
			var ds := DoorSign.new()
			ds.name = "Door_%s_%d_%d" % [axis, int(centre.x * 10), int(centre.y * 10)]
			ds.position = Vector3(centre.x, 0, centre.y)
			ds._normal = Vector3(1, 0, 0) if axis == "x" else Vector3(0, 0, 1)
			ds._along = Vector3(0, 0, 1) if axis == "x" else Vector3(1, 0, 0)
			ds._half_w = (iv.y - iv.x) * 0.5
			level.add_child(ds)
			# side 0 (+normal, the high room) shows the low room's name, and the other way round
			for s in 2:
				var target: String = low_name if s == 0 else high_name
				var from: String = high_name if s == 0 else low_name
				var side := 1.0 if s == 0 else -1.0
				var spot: Vector3 = -ds._normal * side * INSIDE
				var info := _room_info(rs, target, centre - Vector2(ds._normal.x, ds._normal.z) * side * 0.1)
				var tune: Dictionary = (info.extra as Dictionary).get("signs", {})
				if tune.has(from):
					if tune[from] is bool and not tune[from]:
						continue
					var p: Vector2 = tune[from]
					spot = Vector3(p.x - centre.x, 0, p.y - centre.y)
				named[target] = true
				ds._labels[s] = ds._make_label(target, side, spot, (info.extra as Dictionary).get("grass", false))
	return named


static func _add_edge(edges: Dictionary, axis: String, c: float, low: String, high: String, t0: float, t1: float) -> void:
	if t1 - t0 < EPS:
		return
	var key := "%s|%.3f|%s|%s" % [axis, c, low, high]
	if not edges.has(key):
		edges[key] = []
	(edges[key] as Array).append(Vector2(t0, t1))


## The row of room `name` at point p (or its first row): extras for tuning and grass.
static func _room_info(rs: Array, name: String, p: Vector2) -> Dictionary:
	var first: Dictionary = {}
	for r: Dictionary in rs:
		if r.name != name:
			continue
		if first.is_empty():
			first = r
		if (r.rect as Rect2).has_point(p):
			return r
	return first


## Solid stretches of the low walls lying on the line (axis, c): each partition minus its door gaps.
static func _walls_on(partitions: Array, axis: String, c: float, door_w: float) -> Array:
	var out: Array = []
	for p: Array in partitions:
		var a: Vector2 = p[0]
		var b: Vector2 = p[1]
		var on := (absf(a.x - c) < EPS and absf(b.x - c) < EPS) if axis == "x" else (absf(a.y - c) < EPS and absf(b.y - c) < EPS)
		if not on:
			continue
		var t0 := minf(a.y, b.y) if axis == "x" else minf(a.x, b.x)
		var t1 := maxf(a.y, b.y) if axis == "x" else maxf(a.x, b.x)
		var gaps: Array = []
		for d: float in p[2]:
			gaps.append(Vector2(d - door_w * 0.5, d + door_w * 0.5))
		out.append_array(_subtract([Vector2(t0, t1)], _merge(gaps)))
	return out


static func _merge(ivs: Array) -> Array:
	var s := ivs.duplicate()
	s.sort_custom(func(u: Vector2, v: Vector2) -> bool: return u.x < v.x)
	var out: Array = []
	for iv: Vector2 in s:
		if not out.is_empty() and iv.x <= (out[-1] as Vector2).y + EPS:
			out[-1] = Vector2((out[-1] as Vector2).x, maxf((out[-1] as Vector2).y, iv.y))
		else:
			out.append(iv)
	return out


static func _subtract(ivs: Array, cuts: Array) -> Array:
	var out := ivs.duplicate()
	for cut: Vector2 in cuts:
		var next: Array = []
		for iv: Vector2 in out:
			if cut.y <= iv.x or cut.x >= iv.y:
				next.append(iv)
				continue
			if cut.x > iv.x:
				next.append(Vector2(iv.x, cut.x))
			if cut.y < iv.y:
				next.append(Vector2(cut.y, iv.y))
		out = next
	return out


func _make_label(text: String, _side: float, spot: Vector3, grass: bool) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = load(TestRoom.TITLE_FONT)
	l.font_size = 64
	l.outline_size = 12
	l.outline_modulate = Color(0.12, 0.08, 0.2, 0.45)
	l.pixel_size = 0.0021
	l.modulate = Color(1, 1, 1, 0)
	l.shaded = false
	l.double_sided = false
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# lying flat, its baseline along the doorway like a doormat; the text's up is whichever normal
	# points away from the camera (yaw 45: away = -X-Z), so it never reads upside down
	var up := _normal if _normal.dot(Vector3(-1, 0, -1)) > 0.0 else -_normal
	l.basis = Basis(up.cross(Vector3.UP), up, Vector3.UP)
	# on the lawn the grass is trimmed under the name (a doormat), so it can stay depth tested:
	# above the grass, under the robot (human)
	# on the floor of the room it names, just past the opening (or where the room data puts it)
	l.position = spot + Vector3(0, 0.004, 0)
	l.visible = false
	add_child(l)
	if grass:
		_trim_grass_under.call_deferred(l)
	return l


func _ready() -> void:
	add_to_group(&"door_sign")


## The one zone the robot is in this frame (the nearest opening if zones overlap at a corner).
static var _active: DoorSign
static var _picked_frame := -1


static func _pick(tree: SceneTree) -> void:
	_picked_frame = Engine.get_process_frames()
	_active = null
	var robot := tree.get_first_node_in_group(&"robot") as Node3D
	if robot == null:
		return
	var best := INF
	for n: Node in tree.get_nodes_in_group(&"door_sign"):
		var ds := n as DoorSign
		var rel := robot.global_position - ds.global_position
		var off := absf(rel.dot(ds._along))
		var across := absf(rel.dot(ds._normal))
		if off <= ds._half_w + ZONE_PAD and across <= ZONE_DEPTH and across < best:
			best = across
			_active = ds


func _process(_dt: float) -> void:
	if _picked_frame != Engine.get_process_frames():
		_pick(get_tree())
	var active := _active == self
	if active and not _on:
		_on = true
		for s in 2:
			_show(s)
		# a pair still holding from the last crossing goes now: one pair on screen
		for n: Node in get_tree().get_nodes_in_group(&"door_sign"):
			var other := n as DoorSign
			if other != self and not other._on:
				for s in 2:
					var l: Label3D = other._labels[s]
					if l and l.visible:
						other._hide(s, 0.0, 0.18)
	elif not active and _on:
		_on = false
		# into another crossing: this pair goes at once; out of every zone: hold, then fade
		var delay := HOLD if _active == null else 0.0
		for s in 2:
			_hide(s, delay, 0.5 if _active == null else 0.18)


## Anticipation (a small dip) then an overshoot pop to full size, alpha easing out.
func _show(s: int) -> void:
	var l: Label3D = _labels[s]
	if l == null:
		return
	if _tweens[s]:
		(_tweens[s] as Tween).kill()
	l.visible = true
	l.scale = Vector3.ONE * 0.9
	var t := create_tween()
	_tweens[s] = t
	t.tween_property(l, ^"scale", Vector3.ONE * 0.82, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(l, ^"scale", Vector3.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, ^"modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _hide(s: int, delay: float, fade := 0.5) -> void:
	var l: Label3D = _labels[s]
	if l == null:
		return
	if _tweens[s]:
		(_tweens[s] as Tween).kill()
	var t := create_tween()
	_tweens[s] = t
	if delay > 0.0:
		t.tween_interval(delay)
	t.tween_property(l, ^"modulate:a", 0.0, fade).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, ^"scale", Vector3.ONE * 0.92, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void: l.visible = false)


## No grass under a lawn name: its world XZ footprint (plus a margin) is cleared on the patch below.
func _trim_grass_under(l: Label3D) -> void:
	var sz := l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size) * l.pixel_size
	var half := Vector2(sz.x * 0.5 + 0.2, sz.y * 0.5 + 0.16)  # blades lean in: wide margin
	var p := l.global_position
	var bx := l.global_basis.x.normalized() * half.x
	var by := l.global_basis.y.normalized() * half.y
	var r := Rect2(Vector2(p.x, p.z), Vector2.ZERO)
	for c in [bx + by, bx - by, -bx + by, -bx - by]:
		r = r.expand(Vector2(p.x + c.x, p.z + c.z))
	for patch: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if patch.grass and patch.contains(p, 0.5):
			patch.clear_grass_rect(r)
