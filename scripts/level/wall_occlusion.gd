class_name WallOcclusion
extends Node
## House walls: build (from WallLayout) and per-segment cut (docs/arquitetura.md "Wall occlusion").
## Orientation first (the human's idea): the outer sides facing the camera's GOAL yaw are low, the far sides
## tall; partitions stay low. Fallback: a segment the camera->robot ray actually crosses, with the robot on its
## far side, drops to OCCLUDE_H. Every cut is a flat top with a solid cap; no mask, no see-through.
## Heights ease on a spring (anticipation kick, small overshoot on a drop, none on a rise); frame 1 snaps.

const CAP_H := 0.03
const OCCLUDE_H := 0.12
const MIN_CUT := 0.11
const R_IN := 0.20
const R_OUT := 0.30
const GATE := 0.02
const RELEASE_S := 0.35
const STIFF := 170.0
const DAMP_DROP := 18.0  ## zeta ~0.7: the overshoot stays under 10 % of a drop (the spec said 16)
const DAMP_RISE := 26.0
const ANTICIPATE_V := 0.4
const SHADER := preload("res://assets/shaders/wall_cut.gdshader")


class Seg extends RefCounted:
	var id := 0
	var kind := &"part"
	var side := &""
	var rect := Rect2()
	var horiz := true
	var normal := Vector2.ZERO
	var half_t := 0.06
	var base_h := 0.3
	var bottom := 0.0
	var aabb := AABB()
	var pieces: Array = []  ## {mesh, bottom, top, kind (&"body" / &"trim"), cap (body only)}
	var bodies: Array[StaticBody3D] = []
	var h := 0.0
	var v := 0.0
	var goal := 0.0
	var facing := false
	var occluding := false
	var release_t := 0.0


## Props hung on the walls (range hood, wall cabinet, shelf, mirror): an occluder like a segment (same ray
## test and hysteresis), but it fades instead of lowering. Floor-standing furniture keeps the robot's
## see-through hole (Robot._update_covered, group `xray`).
const WIN_GAP := 0.12  ## wall left between two window openings and to a segment end (the casing is 0.05)
const PROP_FADE := 0.85  ## transparency when the robot hides behind it (a ghost stays: the player still reads it)
const PROP_FADE_S := 0.22  ## seconds for a full fade, eased in and out
const HUNG_MIN_Y := 0.7  ## a prop whose meshes all start this high is hung (no floor contact)


class PropOcc extends RefCounted:
	var node: Node3D
	var meshes: Array[GeometryInstance3D] = []
	var aabb := AABB()
	var f := 0.0  ## linear 0..1; the look is smoothstep(f)
	var occluding := false
	var release_t := 0.0


var low_h := 0.34
var segments: Array[Seg] = []
var props: Array[PropOcc] = []
var _win: Dictionary = {}  ## WallLayout.window of the house
var _frame_mat: Material
var _glass_mat: Material
var _primed := false
var _wall_mat: ShaderMaterial
var _trim_mat: ShaderMaterial


## Builds the walls of `level` from wall lines (WallLayout.line) and adds the node. dims: wall_t, wall_h,
## part_h, door_w, door_top.
static func build(level: Node3D, lines: Array, wall_c: Color, trim_c: Color, dims: Dictionary) -> WallOcclusion:
	var wo := WallOcclusion.new()
	wo.name = "WallOcclusion"
	wo.process_priority = 100  # after the camera moved
	wo.process_mode = Node.PROCESS_MODE_ALWAYS  # frame 1 is right even when the level starts held (intro, menus)
	wo.low_h = float(dims.part_h) + 0.04  # never coplanar with a partition's cap
	wo._wall_mat = _material(wall_c, 0.85)
	wo._trim_mat = _material(trim_c, 0.6)
	wo._win = WallLayout.window(dims.get("window", {}))  # the house's window family
	if not (dims.get("window", {}) as Dictionary).has("frame"):
		wo._win.frame = trim_c  # no style: the house's own trim
	wo._frame_mat = _material(wo._win.frame, 0.7 if wo._win.wood else 0.4)
	var g := StandardMaterial3D.new()
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.albedo_color = Color(0.78, 0.88, 0.95, 0.16)
	g.roughness = 0.04
	g.metallic_specular = 0.8
	wo._glass_mat = g
	level.add_child(wo)
	var lay := WallLayout.build(lines, dims.wall_t, dims.wall_h, dims.part_h, dims.door_w, dims.door_top)
	for s: Dictionary in lay.segments:
		wo._add_segment(s)
	for r: Rect2 in lay.strips:
		var m := wo._mesh(Vector3(r.get_center().x, WallLayout.BASEBOARD_H * 0.5, r.get_center().y),
				Vector3(r.size.x, WallLayout.BASEBOARD_H, r.size.y), wo._trim_mat)
		m.set_meta(&"wall_segment", -1)
	return wo


static func _material(c: Color, rough: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"albedo", c)
	m.set_shader_parameter(&"roughness", rough)
	return m


## Re-prime on the next frame (tests, respawns): heights snap to their goals.
func snap() -> void:
	_primed = false


func _mesh(pos: Vector3, size: Vector3, mat: Material, parent: Node = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	m.add_to_group(&"wall")
	(parent if parent else self).add_child(m)
	return m


func _add_segment(d: Dictionary) -> void:
	var s := Seg.new()
	s.id = segments.size()
	s.kind = d.kind
	s.side = d.side
	s.rect = d.rect
	s.horiz = d.horiz
	s.normal = d.normal
	s.half_t = d.half_t
	s.base_h = d.base_h
	s.bottom = d.bottom
	s.aabb = AABB(Vector3(s.rect.position.x, s.bottom, s.rect.position.y), Vector3(s.rect.size.x, s.base_h - s.bottom, s.rect.size.y))
	segments.append(s)
	var a: float = d.from
	var b: float = d.to
	var c := s.rect.get_center()
	var at := func(u: float) -> Vector2: return Vector2(u, c.y) if s.horiz else Vector2(c.x, u)
	var t := s.half_t * 2.0
	# body pieces: solid runs between windows, the boxes under the sills and over the windows
	var win: Dictionary = _win
	var ww: float = win.w
	# a window must fit: WIN_GAP of wall between openings and to the segment ends (casing room); house-gen
	# spaces them by WallLayout.window(style).w, this only guards
	var fits: Array = []
	var last := a
	for w: float in d.windows:
		if w - ww * 0.5 - last >= WIN_GAP and b - (w + ww * 0.5) >= WIN_GAP:
			fits.append(w)
			last = w + ww * 0.5
		else:
			push_warning("WallOcclusion: a %.2f m window at %.2f does not fit; left out" % [ww, w])
	d.windows = fits
	var edges: Array = [a]
	for w: float in d.windows:
		edges.append(w - ww * 0.5)
		edges.append(w + ww * 0.5)
	edges.append(b)
	for k in range(0, edges.size(), 2):
		if edges[k + 1] - edges[k] > 0.005:
			_body(s, at.call((edges[k] + edges[k + 1]) * 0.5), edges[k + 1] - edges[k], t, s.bottom, s.base_h)
	for w: float in d.windows:
		var p: Vector2 = at.call(w)
		_body(s, p, ww, t, 0.0, win.sill)
		_body(s, p, ww, t, win.top, s.base_h)
		_window(s, p, t, win)


## A window in the opening at p (WallLayout.window): a lining round the opening, a casing proud of both faces,
## a stool sill, the glass inset in the middle and its mullions, in the frame colour. Every piece is a trim of
## the segment: shown whole or not at all as the wall lowers.
func _window(s: Seg, p: Vector2, t: float, win: Dictionary) -> void:
	var ww: float = win.w
	var y0: float = win.sill
	var y1: float = win.top
	var mat: Material = _frame_mat
	const LINE := 0.035  # lining board (the opening's sides, head and bottom)
	const CASE := 0.05  # casing width round the opening, on each face
	const PROUD := 0.012  # how far casing and lining stand off the wall faces
	var deep := t + PROUD * 2.0
	var side := func(u: float) -> Vector2: return p + (Vector2(u, 0) if s.horiz else Vector2(0, u))
	# lining: the opening's two sides, its head and its bottom, through the wall
	for sgn: float in [-1.0, 1.0]:
		_trim(s, side.call(sgn * (ww * 0.5 - LINE * 0.5)), LINE, deep, y0, y1, mat)
	_trim(s, p, ww - LINE * 2.0, deep, y1 - LINE, y1, mat)
	_trim(s, p, ww - LINE * 2.0, deep, y0, y0 + LINE, mat)
	# casing round the opening (sides and head); the stool sill closes it at the bottom
	for sgn: float in [-1.0, 1.0]:
		_trim(s, side.call(sgn * (ww * 0.5 + CASE * 0.5)), CASE, deep, y0, y1 + CASE, mat)
	_trim(s, p, ww, deep, y1, y1 + CASE, mat)
	_trim(s, p, ww + CASE * 2.0 + 0.04, t + 0.07, y0 - 0.035, y0, mat)  # stool: wider and deeper, a ledge
	# glass, inset in the middle of the wall
	var glass := _mesh(Vector3(p.x, (y0 + y1) * 0.5, p.y), _size(s, ww - LINE * 2.0, 0.008, y1 - y0 - LINE * 2.0), _glass_mat)
	glass.set_meta(&"wall_segment", s.id)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the sun comes through
	s.pieces.append({"mesh": glass, "bottom": y0, "top": y1, "kind": &"trim"})
	# mullions (glazing bars): the inner light split in columns and rows
	var gw := ww - LINE * 2.0
	var gh := y1 - y0 - LINE * 2.0
	var cols := 1
	var rows := 1
	match win.mullions:
		&"cross":
			cols = 2
			rows = 2
		&"grid":
			cols = maxi(2, roundi(gw / 0.32))
			rows = maxi(2, roundi(gh / 0.32))
	const BAR := 0.028
	for i in range(1, cols):
		_trim(s, side.call(-gw * 0.5 + gw * i / cols), BAR, 0.03, y0 + LINE, y1 - LINE, mat)
	for j in range(1, rows):
		var yy := y0 + LINE + gh * j / rows
		_trim(s, p, gw, 0.03, yy - BAR * 0.5, yy + BAR * 0.5, mat)


func _size(s: Seg, along: float, across: float, h: float) -> Vector3:
	return Vector3(along, h, across) if s.horiz else Vector3(across, h, along)


func _body(s: Seg, p: Vector2, along: float, across: float, y0: float, y1: float) -> void:
	var size := _size(s, along, across, y1 - y0)
	var body := StaticBody3D.new()
	body.position = Vector3(p.x, (y0 + y1) * 0.5, p.y)
	body.add_to_group(&"wall")
	body.set_meta(&"wall_segment", s.id)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	add_child(body)
	var m := _mesh(Vector3.ZERO, size, _wall_mat, body)
	m.set_meta(&"wall_segment", s.id)
	# a lowered wall is a real half-wall: it casts its shadow at the cut (wall_cut.gdshader discards in the
	# shadow pass too) and its cap casts on top (the old full-height shadow twins darkened the low wall and
	# the floor in front of it: human, 18/12)
	# the cap: the piece's footprint, flush (it tiles like the bodies); without it the cut top is open and shows
	# the inside of the wall, so it stays, in the wall's own colour
	var cap := _mesh(Vector3(p.x, y1 - CAP_H * 0.5, p.y), _size(s, along, across, CAP_H), _wall_mat)  # wall colour: a closed flat top, no trim tab (human, 18/12)
	cap.set_meta(&"wall_segment", s.id)
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	cap.visible = false
	s.bodies.append(body)
	s.pieces.append({"mesh": m, "bottom": y0, "top": y1, "kind": &"body", "cap": cap})


func _trim(s: Seg, p: Vector2, along: float, across: float, y0: float, y1: float, mat: Material = null) -> void:
	var m := _mesh(Vector3(p.x, (y0 + y1) * 0.5, p.y), _size(s, along, across, y1 - y0), mat if mat else _trim_mat)
	m.set_meta(&"wall_segment", s.id)
	s.pieces.append({"mesh": m, "bottom": y0, "top": y1, "kind": &"trim"})


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:  # not current yet on the level's first frame: the level's own camera
		cam = get_parent().get(&"camera") as Camera3D
	if cam == null:
		return
	var robot := get_tree().get_first_node_in_group(&"robot") as Node3D
	var yaw := (cam as IsoCamera).goal_yaw() if cam is IsoCamera else rad_to_deg(cam.global_rotation.y)
	var back := Vector2(sin(deg_to_rad(yaw)), cos(deg_to_rad(yaw)))  # flat camera-back for the goal yaw
	var dt := minf(delta, 1.0 / 30.0)
	for s in segments:
		s.facing = s.kind == &"outer" and s.normal.dot(back) > 0.0
		var hit := robot != null and _occludes(s, robot.global_position, cam, s.occluding)
		if hit:
			s.occluding = true
			s.release_t = RELEASE_S
		elif s.occluding:
			s.release_t -= dt
			if s.release_t <= 0.0:
				s.occluding = false
		var g := s.base_h
		if s.facing:
			g = low_h
		if s.occluding:
			g = minf(g, OCCLUDE_H)
		if not _primed:
			s.h = g
			s.v = 0.0
		else:
			if g < s.goal - 0.05 and s.v <= 0.0:
				s.v += ANTICIPATE_V  # a little rise before the drop
			var damp := DAMP_RISE if g > s.h else DAMP_DROP
			for _k in 2:
				var hh := dt * 0.5
				s.v += (STIFF * (g - s.h) - damp * s.v) * hh
				s.h += s.v * hh
			if s.h >= s.base_h or s.h <= MIN_CUT:  # at a stop: no speed left into it
				s.v = 0.0
			s.h = clampf(s.h, MIN_CUT, s.base_h)
		s.goal = g
		_apply(s)
	for p in props:
		_update_prop(p, robot, cam, dt)
	_primed = true


## Registers every prop under `holder` hung on a wall (all its meshes start HUNG_MIN_Y up) as a fading
## occluder. Call once the props sit where they stay.
func add_hung_props(holder: Node) -> void:
	for c: Node in holder.get_children():
		var n := c as Node3D
		if n == null or n is RigidBody3D:
			continue
		var p := PropOcc.new()
		p.node = n
		var first := true
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			if m.mesh == null:
				continue
			var a: AABB = m.global_transform * m.get_aabb()
			p.aabb = a if first else p.aabb.merge(a)
			first = false
			p.meshes.append(m)
		if not first and p.aabb.position.y >= HUNG_MIN_Y:
			props.append(p)


func _update_prop(p: PropOcc, robot: Node3D, cam: Camera3D, dt: float) -> void:
	if robot and _ray_hits_box(p.aabb, robot.global_position, cam, R_OUT if p.occluding else R_IN):
		p.occluding = true
		p.release_t = RELEASE_S
	elif p.occluding:
		p.release_t -= dt
		if p.release_t <= 0.0:
			p.occluding = false
	var g := 1.0 if p.occluding else 0.0
	var was := p.f
	p.f = g if not _primed else move_toward(p.f, g, dt / PROP_FADE_S)
	if p.f != was or not _primed:
		var e := p.f * p.f * (3.0 - 2.0 * p.f)
		for m in p.meshes:
			m.transparency = e * PROP_FADE


## The camera->robot sight lines (floor and top of the robot) cross `box` grown by r on x/z.
static func _ray_hits_box(box: AABB, p: Vector3, cam: Camera3D, r: float) -> bool:
	var to_cam := (cam.global_position - p) if cam.projection == Camera3D.PROJECTION_PERSPECTIVE else cam.global_basis.z * 100.0
	var b := AABB(box.position - Vector3(r, 0, r), box.size + Vector3(2.0 * r, 0, 2.0 * r))
	for y: float in [0.03, Robot.HEIGHT]:
		if _segment_hits(Vector3(p.x, y, p.z), to_cam, b):
			return true
	return false


func _apply(s: Seg) -> void:
	for pc: Dictionary in s.pieces:
		var m: MeshInstance3D = pc.mesh
		if pc.kind == &"trim":
			m.visible = s.h >= pc.top
			continue
		m.set_instance_shader_parameter(&"cut_h", s.h - CAP_H)  # the body ends under the cap
		var cap: MeshInstance3D = pc.cap
		cap.visible = pc.bottom < s.h and s.h <= pc.top + 0.001
		if cap.visible:
			cap.position.y = s.h - CAP_H * 0.5


## Does segment s stand between the camera and the robot (on its far side)? The ray tests the box at its
## uncut goal height (tall, or low_h for a side facing the camera), never the current cut, so cutting cannot
## feed back into the decision. (The spec said the full built box: then a facing side, already low, dropped
## to OCCLUDE_H whenever the robot was anywhere in the room behind it.)
func _occludes(s: Seg, p: Vector3, cam: Camera3D, was: bool) -> bool:
	var to_cam := (cam.global_position - p) if cam.projection == Camera3D.PROJECTION_PERSPECTIVE else cam.global_basis.z * 100.0
	var n := s.normal * signf(s.normal.dot(Vector2(to_cam.x, to_cam.z)))  # the normal toward the camera
	var d := (Vector2(p.x, p.z) - s.rect.get_center()).dot(n)
	if d > -(s.half_t + (0.0 if was else GATE)):
		return false  # the robot is not on the far side: never cut
	var r := R_OUT if was else R_IN
	var top := minf(s.aabb.end.y, low_h) if s.facing else s.aabb.end.y
	if top <= s.aabb.position.y:
		return false
	var box := AABB(s.aabb.position - Vector3(r, 0, r), Vector3(s.aabb.size.x + 2.0 * r, top - s.aabb.position.y, s.aabb.size.z + 2.0 * r))
	for y: float in [0.03, Robot.HEIGHT]:
		if _segment_hits(Vector3(p.x, y, p.z), to_cam, box):
			return true
	return false


static func _segment_hits(from: Vector3, dir: Vector3, box: AABB) -> bool:
	var t0 := 0.0
	var t1 := 1.0
	for k in 3:
		var o := from[k]
		var dk := dir[k]
		var lo := box.position[k]
		var hi := box.end[k]
		if absf(dk) < 1e-9:
			if o < lo or o > hi:
				return false
			continue
		var a := (lo - o) / dk
		var b := (hi - o) / dk
		if a > b:
			var tmp := a
			a = b
			b = tmp
		t0 = maxf(t0, a)
		t1 = minf(t1, b)
		if t0 > t1:
			return false
	return true


## Tests: the segment a world point (x/z) lies in, or null.
func segment_at(p: Vector2) -> Seg:
	for s in segments:
		if s.rect.grow(0.001).has_point(p) and s.bottom <= 0.0:
			return s
	return null
