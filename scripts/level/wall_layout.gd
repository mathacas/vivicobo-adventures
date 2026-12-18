class_name WallLayout
extends RefCounted
## Wall lines -> segments, pieces and skirting strips (docs/arquitetura.md "Wall occlusion"). Pure: no nodes,
## headless-testable. After the joint rule no two wall bodies share volume (touching is fine), caps are flush
## with their footprints (they tile like the bodies), and the skirting follows the union outline.
##
## Joint rule, for every line end E (lines processed from the highest priority down, so a line that stops or
## touches always meets its neighbour's FINAL footprint):
##   T   E inside a perpendicular line's span: the stem stops at that line's near face.
##   L   E at a perpendicular line's end: the higher priority runs on to the outer corner (the other line's
##       far face), the lower one stops at its near face. Priority: outer beats partition; n > w = e > s;
##       among partitions the X-aligned line.
##   In line  both end exactly at E (a lower-priority line meets a higher one's final end).
##   +   a perpendicular bar split at E (two pieces) is a T for the stems; the pieces meet in line.
##   Crossing lines with no end at the crossing are split first (the lower priority one).
##   Free ends (door jambs, stubs) stay; they get end skirting.

const EPS := 0.001
const BASEBOARD_H := 0.08
const BASEBOARD_T := 0.012
const WIN_W := 1.1  ## the classic window (WINDOW_SHAPES), kept for old callers
const SILL := 0.55
const WIN_TOP := 1.75

## Window families (a house picks one by its style: HouseLevel.window_style, chosen by house-gen).
## window_style = {"shape": one of WINDOW_SHAPES, "mullions": one of MULLIONS, "frame": a FRAMES key or a Color}.
## Missing keys take the classic window (the fixed levels).
## shape -> [width, sill height, top height] (m; the walls are 2.2 m tall)
const WINDOW_SHAPES := {
	&"classic": [1.1, 0.55, 1.75],
	&"square": [0.9, 0.8, 1.7],
	&"big": [1.5, 0.45, 1.85],
	&"tall": [0.6, 0.35, 1.9],
	&"wide": [1.6, 1.0, 1.6],
}
const MULLIONS := [&"none", &"cross", &"grid"]
const FRAMES := {
	&"white": Color(0.94, 0.93, 0.89),
	&"black": Color(0.13, 0.13, 0.14),
	&"oak": Color(0.66, 0.46, 0.28),
	&"walnut": Color(0.38, 0.25, 0.16),
	&"pine": Color(0.82, 0.65, 0.44),
}


## The window a style gives: {w, sill, top, mullions, frame (Color), wood (bool)}.
static func window(style: Dictionary) -> Dictionary:
	var shape: StringName = StringName(style.get("shape", &"classic"))
	var dims: Array = WINDOW_SHAPES.get(shape, WINDOW_SHAPES[&"classic"])
	var f: Variant = style.get("frame", &"white")
	var frame: Color = f if f is Color else FRAMES.get(StringName(f), FRAMES[&"white"])
	var mul: StringName = StringName(style.get("mullions", &"none" if shape != &"classic" else &"cross"))
	return {"w": dims[0], "sill": dims[1], "top": dims[2], "mullions": mul if MULLIONS.has(mul) else &"none",
		"frame": frame, "wood": f is not Color and StringName(f) in [&"oak", &"walnut", &"pine"]}


## One wall line. a, b: the line on the floor plan (axis-aligned). kind &"outer" (a side of the house
## rectangle, `side` n/s/w/e) or &"part". shift: the centreline's offset across the line (outer n/w/e stand
## outside the house line: WALL_T/2 outward; yard fences on the side lines likewise). doors / windows:
## centres along the line (world x or z). lintel: an outer door gets a lintel over the gap.
static func line(a: Vector2, b: Vector2, kind: StringName, side: StringName = &"", shift := Vector2.ZERO,
		doors: Array = [], windows: Array = [], lintel := false) -> Dictionary:
	return {"a": a, "b": b, "kind": kind, "side": side, "shift": shift, "doors": doors, "windows": windows,
		"lintel": lintel}


## -> {"segments": [{kind, side, rect (Rect2 on x/z), horiz, normal, half_t, base_h, bottom, windows}],
##     "strips": [Rect2 (x/z), height BASEBOARD_H]}
static func build(lines: Array, t: float, wall_h: float, part_h: float, door_w: float, door_top: float) -> Dictionary:
	var ls := _normalise(lines, t)
	ls = _split_crossings(ls)
	var order := range(ls.size())
	order.sort_custom(func(i: int, j: int) -> bool: return ls[i].prio > ls[j].prio)
	for i: int in order:
		var l: Dictionary = ls[i]
		l.s0 = _end(ls, i, l.a, 1.0)
		l.s1 = _end(ls, i, l.b, -1.0)
		l.done = true
	var segs: Array = []
	for l: Dictionary in ls:
		_segments(l, segs, t, wall_h, part_h, door_w, door_top)
	var rects: Array = []
	for s: Dictionary in segs:
		if s.bottom <= 0.0:
			rects.append(s.rect)
	return {"segments": segs, "strips": _skirting(rects)}


static func _normalise(lines: Array, t: float) -> Array:
	var out: Array = []
	for src: Dictionary in lines:
		var l := src.duplicate()
		var a: Vector2 = l.a
		var b: Vector2 = l.b
		l.horiz = absf(b.x - a.x) >= absf(b.y - a.y)
		if (l.horiz and a.x > b.x) or (not l.horiz and a.y > b.y):
			l.a = b
			l.b = a
		l.t = t
		var sh: Vector2 = l.shift
		l.c = (l.a.y + sh.y) if l.horiz else (l.a.x + sh.x)  # actual centreline (across coordinate)
		l.prio = _prio(l)
		l.s0 = _al(l, l.a)
		l.s1 = _al(l, l.b)
		l.done = false
		out.append(l)
	return out


static func _prio(l: Dictionary) -> int:
	if l.kind == &"outer":
		return {&"n": 13, &"w": 12, &"e": 12, &"s": 11}.get(l.side, 11)
	return 2 if l.horiz else 1


## Coordinate along / across a line's axis.
static func _al(l: Dictionary, p: Vector2) -> float:
	return p.x if l.horiz else p.y


static func _ac(l: Dictionary, p: Vector2) -> float:
	return p.y if l.horiz else p.x


static func _split_crossings(ls: Array) -> Array:
	var again := true
	while again:
		again = false
		for i in ls.size():
			for j in ls.size():
				var li: Dictionary = ls[i]
				var lj: Dictionary = ls[j]
				if i == j or li.horiz == lj.horiz or li.prio > lj.prio:
					continue
				# li (lower or equal priority) crossed by lj at a point inside both spans
				var x := _ac(lj, lj.a)  # lj's base line, across lj = along li
				var y := _ac(li, li.a)
				if x > _al(li, li.a) + EPS and x < _al(li, li.b) - EPS and y > _al(lj, lj.a) + EPS and y < _al(lj, lj.b) - EPS:
					var p := Vector2(x, y) if li.horiz else Vector2(y, x)
					var first := li.duplicate(true)
					var second := li.duplicate(true)
					first.b = p
					second.a = p
					first.s1 = x
					second.s0 = x
					for key: String in ["doors", "windows"]:
						first[key] = (li[key] as Array).filter(func(c: float) -> bool: return c < x)
						second[key] = (li[key] as Array).filter(func(c: float) -> bool: return c >= x)
					ls[i] = first
					ls.append(second)
					again = true
					break
			if again:
				break
	return ls


## The final along-coordinate of line i's end at base point e; body = +1 if the body runs toward +along.
static func _end(ls: Array, i: int, e: Vector2, body: float) -> float:
	var l: Dictionary = ls[i]
	var t: float = l.t
	var interior: Array = []
	var perp: Array = []
	var coll: Array = []
	for j in ls.size():
		if j == i:
			continue
		var m: Dictionary = ls[j]
		var lo := _al(m, m.a)
		var hi := _al(m, m.b)
		var u := _al(m, e)
		if absf(_ac(m, e) - _ac(m, m.a)) > EPS or u < lo - EPS or u > hi + EPS:
			continue  # e is not on m's base line
		if m.horiz == l.horiz:
			coll.append(m)
		elif u > lo + EPS and u < hi - EPS:
			interior.append(m)
		else:
			perp.append(m)
	var near := func(m: Dictionary) -> float: return float(m.c) + body * float(m.t) * 0.5  # the face toward this body
	var far := func(m: Dictionary) -> float: return float(m.c) - body * float(m.t) * 0.5
	if not interior.is_empty():
		return near.call(_best(interior))
	var same := false
	var best_c: Dictionary = {}
	for m: Dictionary in coll:
		same = same or m.prio == l.prio
		if m.prio > l.prio and (best_c.is_empty() or m.prio > best_c.prio):
			best_c = m
	if not best_c.is_empty():
		# in line with a higher-priority line: touch its final end
		var ends: Array = [best_c.s0, best_c.s1]
		return ends[0] if absf(ends[0] - _al(l, e)) < absf(ends[1] - _al(l, e)) else ends[1]
	if perp.size() >= 2:
		if same and l.prio > _best(perp).prio:
			return _al(l, e)  # a +: this axis runs, the pieces meet in line
		return near.call(_best(perp))
	if perp.size() == 1:
		var m: Dictionary = perp[0]
		if same:
			return _al(l, e)  # a split bar: the pieces meet in line, the stem stops
		return far.call(m) if l.prio > m.prio else near.call(m)
	return _al(l, e)


static func _best(ms: Array) -> Dictionary:
	var b: Dictionary = ms[0]
	for m: Dictionary in ms:
		if m.prio > b.prio:
			b = m
	return b


## A line's final span split by its doors into segments (+ lintels over outer doors).
static func _segments(l: Dictionary, segs: Array, t: float, wall_h: float, part_h: float, door_w: float, door_top: float) -> void:
	var outer: bool = l.kind == &"outer"
	var normal := Vector2.ZERO
	if outer:
		normal = {&"n": Vector2(0, -1), &"s": Vector2(0, 1), &"w": Vector2(-1, 0), &"e": Vector2(1, 0)}[l.side]
	else:
		normal = Vector2(0, 1) if l.horiz else Vector2(1, 0)
	var cuts: Array = [l.s0]
	var doors: Array = (l.doors as Array).duplicate()
	doors.sort()
	for c: float in doors:
		cuts.append(c - door_w * 0.5)
		cuts.append(c + door_w * 0.5)
	cuts.append(l.s1)
	var mk := func(a: float, b: float, bottom: float) -> Dictionary:
		var r := Rect2(a, float(l.c) - t * 0.5, b - a, t) if l.horiz else Rect2(float(l.c) - t * 0.5, a, t, b - a)
		var wins: Array = []
		if bottom <= 0.0:
			for c: float in l.windows:
				if c > a and c < b:
					wins.append(c)
		return {"kind": l.kind, "side": l.side, "rect": r, "horiz": l.horiz, "normal": normal, "half_t": t * 0.5,
			"base_h": wall_h if outer else part_h, "bottom": bottom, "windows": wins, "from": a, "to": b}
	for k in range(0, cuts.size(), 2):
		if cuts[k + 1] - cuts[k] > 0.02:
			segs.append(mk.call(cuts[k], cuts[k + 1], 0.0))
	if outer and l.lintel:
		for c: float in doors:
			segs.append(mk.call(c - door_w * 0.5, c + door_w * 0.5, door_top))


## Skirting along the outline of the union of the wall footprints: every exposed face gets one strip.
## Strips along X run BASEBOARD_T past a convex corner; strips along Z stop BASEBOARD_T short of a concave
## one (where an X strip runs in): they touch, never overlap.
static func _skirting(rects: Array) -> Array:
	var strips: Array = []
	var bt := BASEBOARD_T
	for dir: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
		var along_x := dir.x == 0.0
		var planes := {}  # snapped face coordinate -> intervals
		for r: Rect2 in rects:
			var f := _face(r, dir)
			var key := snappedf(f, 0.0001)
			if not planes.has(key):
				planes[key] = []
			(planes[key] as Array).append(Vector2(r.position.x, r.end.x) if along_x else Vector2(r.position.y, r.end.y))
		for key: float in planes:
			var ivs := _merge(planes[key])
			for r: Rect2 in rects:  # a neighbour touching across the face covers it
				if absf(_face(r, -dir) - key) < 0.0001:
					ivs = _subtract(ivs, Vector2(r.position.x, r.end.x) if along_x else Vector2(r.position.y, r.end.y))
			var out_sign := dir.x + dir.y
			for iv: Vector2 in ivs:
				var e0 := 0.0
				var e1 := 0.0
				for end in 2:
					var u := iv.x if end == 0 else iv.y
					var step := -1.0 if end == 0 else 1.0
					var probe := Vector2(u + step * 0.002, key + out_sign * 0.002) if along_x else Vector2(key + out_sign * 0.002, u + step * 0.002)
					var concave := false
					for r: Rect2 in rects:
						if r.has_point(probe):
							concave = true
							break
					var ext := (0.0 if concave else bt) if along_x else (-bt if concave else 0.0)
					if end == 0:
						e0 = ext
					else:
						e1 = ext
				var u0 := iv.x - e0
				var u1 := iv.y + e1
				if u1 - u0 < 0.002:
					continue
				var f0: float = key if out_sign > 0.0 else key - bt
				strips.append(Rect2(u0, f0, u1 - u0, bt) if along_x else Rect2(f0, u0, bt, u1 - u0))
	return strips


static func _face(r: Rect2, dir: Vector2) -> float:
	if dir.y > 0.0:
		return r.end.y
	if dir.y < 0.0:
		return r.position.y
	return r.end.x if dir.x > 0.0 else r.position.x


static func _merge(ivs: Array) -> Array:
	ivs.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var out: Array = []
	for iv: Vector2 in ivs:
		if not out.is_empty() and iv.x <= (out[-1] as Vector2).y + 0.0001:
			out[-1] = Vector2((out[-1] as Vector2).x, maxf((out[-1] as Vector2).y, iv.y))
		else:
			out.append(iv)
	return out


static func _subtract(ivs: Array, cut: Vector2) -> Array:
	var out: Array = []
	for iv: Vector2 in ivs:
		if cut.y <= iv.x + 0.0001 or cut.x >= iv.y - 0.0001:
			out.append(iv)
			continue
		if cut.x > iv.x + 0.0001:
			out.append(Vector2(iv.x, cut.x))
		if cut.y < iv.y - 0.0001:
			out.append(Vector2(cut.y, iv.y))
	return out
