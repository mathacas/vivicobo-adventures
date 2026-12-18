class_name Rug
extends Node3D
## A rug (round or a rectangle / hallway runner) lying on the floor, RUG_H thick. Its own mask
## (Image RGBA8: R dirt, G soap, B foam, A soak), drawn by rug.gdshader. Design: docs/arquitetura.md.
## Gate: a slab on physics layer LAYER blocks the robot until it has Robot.items.suspensao (the hop upgrade: it hops on by itself).
## Cleaning cycle (each call = one brush step, amounts per call; Robot scales them by delta):
##   add_soap (MOP with Sabão) -> scrub (SQUARE: soap becomes foam) -> rinse (MOP with Água: foam leaves
##   and takes the dirt, the rug gets soaked) -> dry (Secador). Clean, no soap or foam, dry = done.
## A soaked rug slows the robot and wets its wheels (Robot reads soak_at).

signal completed(rug: Rug)
## Same moment as completed, for contract tasks (task_id = the contract rug id).
signal washed(rug: Rug)

const GROUP := &"rug"
const LAYER := 6               ## physics layer of the slab (value 32)
const RUG_H := 0.022           ## m thick
const CORNER_R := 0.1          ## m: rounded corners of a rectangular rug (outline, mask, slab, rim, shader)
const TEXELS := 64             ## mask texels per m (1.6 cm)
const FOAM_GAIN := 2.2         ## foam made per unit of soap scrubbed (foam swells)
const FOAM_CARRY := 1.5        ## dirt taken per unit of foam rinsed away
const RINSE_FOAM := 4.5        ## foam rinsed per unit of rinse (one pass clears it: human)
const FOAM_SNAP := 0.12        ## rinsed foam below this pops to 0 (no leftover bits)
const SOAP_SNAP := 0.06        ## rinsed soap below this counts as gone
const RINSE_RIM := 0.92        ## the rinse disc is full strength up to this fraction of its radius
const RINSE_SOAP := 1.0        ## leftover soap rinsed per unit of rinse (no dirt with it)
const SOAK_GAIN := 1.4         ## soak per unit of rinse
const DONE_DIRT := 0.04        ## dirt left (fraction of the start) that counts as clean
const DONE_SOAK := 0.06        ## average soak below this counts as dry
const SHADER := preload("res://assets/shaders/rug.gdshader")

@export var size := Vector2(1.4, 1.4)
## Round rug: diameter = size.x.
@export var round_rug := false
@export var base_color := Color(0.78, 0.42, 0.38)
@export var accent_color := Color(0.96, 0.86, 0.7)
@export var border_color := Color(0.42, 0.2, 0.24)
@export var dirt_seed := 1
## How dirty it starts (0..1, average).
@export var start_dirt := 0.55
## Multi-pass washing (human): 1-3 full soap + scrub + rinse + dry cycles; each pass lifts its share of
## the grime (the rinse cannot go below the pass floor), only the last one leaves it clean. More passes =
## a dirtier start (3: the pattern is hidden). See docs/arquitetura.md "Rug wash passes".
@export_range(1, 3) var wash_passes := 1
## Starts a little crooked (a few degrees, a bit off); straightens with a "pum" when its room is done
## (PropTidy room-complete hook, group tidy_on_complete).
@export var crooked := false
const CROOK_DEG := 6.0
const CROOK_OFF := Vector3(0.04, 0, 0.03)
var _aligned := Transform3D()
const PASS_START_DIRT := [0.55, 0.78, 1.0]  ## start_dirt by passes (when start_dirt is left at default)
signal pass_completed(rug: Rug, passes_done: int, passes_total: int)
var passes_done := 0
var _d0 := PackedFloat32Array()  ## start dirt per texel (the pass floors are fractions of it)
var _cur_i := 0
var _pass_dirt0 := 0.0  ## dirt when the current pass started
const PASS_DONE := 0.88  ## share of a pass's grime lifted that completes it (a missed edge is forgiven)
var _pass_just_done := false
## per texel, the furthest wash step reached THIS pass (0 none, 1 soaped, 2 scrubbed into foam, 3 foam
## rinsed off): the HUD bar parts only ever rise inside a pass (counts kept as the brush goes)
var _reach := PackedByteArray()
var _n_reach := [0, 0, 0, 0]
@export var display_name := "Tapete"
## Baked yarn (assets/textures/rugs/<name>/): trama (chunky weave), trico (chunky knit), felpudo (shag).
## Empty = auto (trama on every rug: the human picked the runner's look); "nenhum" = the old procedural fibre.
@export var fabric: StringName = &""
## Outline (ContractCatalog.RUG_SHAPES): retangular, quadrado, redondo, oval, s, nuvem, estrela. &"" = from
## round_rug (the hand-made rugs). Mask, soak, slab, binding and shader all follow it (_edge_dist).
@export var shape: StringName = &""
## Pattern (ContractCatalog.RUG_KINDS): persa, indiano, ingles, patinho, banheiro, felpudo, pano, kilim;
## &"" = the classic stripes / rings. All procedural (rug.gdshader pattern).
@export var kind: StringName = &""
## Pile height: fino, alto, fofo (&"" = the classic RUG_H). Taller pile dries slower.
@export var pile: StringName = &""
@export var accent2_color := Color(0.25, 0.42, 0.55)
## The contract rug this is (Rug.make sets it from spec.id); washed carries it.
var task_id: StringName = &""

## Rug.footprint: width / depth per shape (spec.size = the long side, along local x).
const ASPECT := {&"retangular": 1.5, &"quadrado": 1.0, &"redondo": 1.0, &"oval": 1.6, &"s": 2.2, &"nuvem": 1.45, &"estrela": 1.0}
const SHAPE_ID := {&"retangular": 0, &"quadrado": 0, &"redondo": 1, &"oval": 2, &"s": 3, &"nuvem": 4, &"estrela": 5}
## [thickness m, dry speed, shader pile_k]
const PILE := {&"fino": [0.012, 1.0, 0.0], &"alto": [0.026, 0.8, 0.6], &"fofo": [0.036, 0.65, 1.0]}
const PATTERN_ID := {&"persa": 1, &"indiano": 2, &"ingles": 3, &"patinho": 4, &"banheiro": 5, &"felpudo": 6, &"pano": 7, &"kilim": 8}
## Palette and yarn per kind: [base, accent, border, accent2, fabric]
const KIND_LOOK := {
	&"persa": [Color(0.55, 0.1, 0.1), Color(0.93, 0.83, 0.62), Color(0.1, 0.13, 0.3), Color(0.2, 0.36, 0.45), &"trama"],
	&"indiano": [Color(0.9, 0.55, 0.12), Color(0.08, 0.45, 0.48), Color(0.06, 0.28, 0.32), Color(0.72, 0.14, 0.4), &"trama"],
	&"ingles": [Color(0.12, 0.3, 0.2), Color(0.55, 0.08, 0.1), Color(0.08, 0.12, 0.25), Color(0.9, 0.8, 0.35), &"trama"],
	&"patinho": [Color(0.55, 0.78, 0.95), Color(1.0, 0.85, 0.2), Color(0.95, 0.98, 1.0), Color(1.0, 0.5, 0.12), &"felpudo"],
	&"banheiro": [Color(0.62, 0.86, 0.8), Color(0.98, 0.97, 0.94), Color(0.42, 0.7, 0.66), Color(0.98, 0.7, 0.75), &"felpudo"],
	&"felpudo": [Color(0.92, 0.88, 0.8), Color(0.82, 0.76, 0.66), Color(0.75, 0.7, 0.62), Color(0.97, 0.95, 0.9), &"felpudo"],
	&"pano": [Color(0.3, 0.45, 0.7), Color(0.92, 0.6, 0.3), Color(0.85, 0.3, 0.35), Color(0.45, 0.7, 0.4), &"trama"],
	&"kilim": [Color(0.72, 0.3, 0.16), Color(0.94, 0.86, 0.7), Color(0.12, 0.1, 0.1), Color(0.3, 0.45, 0.5), &"trama"],
}
var _shape := 0
var _thick := RUG_H
var _dry_k := 1.0
var _pile_k := 0.0
var _s_pts := PackedVector2Array()  ## S centerline (local), _s_hw its half width
var _s_hw := 0.0
## Thinner ruins the rug (human): a permanent bleached patch, never cleaned. Per texel 0..1 (R8 texture).
var _ruin_img: Image
var _ruin_tex: ImageTexture
var _n_ruined := 0
var _ruin_dirty := false
const RUIN_ON := 0.5  ## a texel counts as ruined from here (ruined_fraction)

var done := false
var _rim_mat: StandardMaterial3D  # the piped binding around the edge (same yarn, lighter border colour)
var _img: Image
var _tex: ImageTexture
var _mat: ShaderMaterial
var _res := Vector2i.ZERO
var _inside := PackedByteArray()
var _n_inside := 1
var _dirty := false
## Running totals (sum over inside texels), kept in step with every brush.
var _dirt0 := 1.0
var _dirt := 0.0
var _soap := 0.0
var _foam := 0.0
var _soak := 0.0


## Width x depth (m) a contract rug takes: spec.size is the long side (local x), the shape sets the other.
static func footprint(spec: Dictionary) -> Vector2:
	var long := float(spec.get("size", 1.4))
	return Vector2(long, long / float(ASPECT.get(StringName(spec.get("shape", &"retangular")), 1.5)))


## A contract rug ({id, kind, name, shape, pile, size}: ContractCatalog._rug_set), not yet in the tree:
## the caller sets position / rotation.y and adds it (house-gen lays it out with footprint()).
static func make(spec: Dictionary) -> Rug:
	var r := Rug.new()
	r.shape = StringName(spec.get("shape", &"retangular"))
	r.kind = StringName(spec.get("kind", &""))
	r.pile = StringName(spec.get("pile", &"fino"))
	r.size = footprint(spec)
	r.round_rug = r.shape == &"redondo"
	r.task_id = StringName(spec.get("id", &""))
	if r.task_id != &"":
		r.name = String(r.task_id)
	r.display_name = ("Tapete " + str(spec.get("name", ""))).strip_edges()
	r.dirt_seed = absi(hash(String(r.task_id) + String(r.kind))) % 100000
	var look: Array = KIND_LOOK.get(r.kind, [])
	if not look.is_empty():
		# the same kind twice in a collection: a small hue / value shift per rug
		var rng := RandomNumberGenerator.new()
		rng.seed = r.dirt_seed
		var dh := rng.randf_range(-0.04, 0.04)
		var dv := rng.randf_range(0.9, 1.08)
		var shift := func(c: Color) -> Color: return Color.from_hsv(fposmod(c.h + dh, 1.0), c.s, clampf(c.v * dv, 0.0, 1.0))
		r.base_color = shift.call(look[0])
		r.accent_color = shift.call(look[1])
		r.border_color = shift.call(look[2])
		r.accent2_color = shift.call(look[3])
		r.fabric = look[4]
	return r


## Thickness (m) of this rug: its pile (the robot rides up by it).
func thickness() -> float:
	return _thick


static func at(tree: SceneTree, p: Vector3, margin := 0.0) -> Rug:
	for r: Rug in tree.get_nodes_in_group(GROUP):
		if r.contains(p, margin):
			return r
	return null


## Height of the walkable surface at p for floor-hugging FX (the floor-FX rule, docs/arquitetura.md):
## the floor under p (its FloorPatch, else 0) plus RUG_H where a rug lies. Pair it with the depth lift
## of assets/shaders/floor_fx.gdshaderinc, so a flat effect that spans a rug edge is never hidden by it.
static func surface_y_at(tree: SceneTree, p: Vector3) -> float:
	var y := 0.0
	for fp: FloorPatch in tree.get_nodes_in_group(FloorPatch.GROUP):
		if fp.contains(p, 0.0):
			y = fp.global_position.y
			break
	var r := at(tree, p)
	return r.global_position.y + r.thickness() if r else y


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if crooked:
		_aligned = transform
		rotation.y += deg_to_rad(CROOK_DEG)
		position += CROOK_OFF
		add_to_group(&"tidy_on_complete")
	_shape = SHAPE_ID.get(shape, 0) if shape != &"" else (1 if round_rug else 0)
	round_rug = _shape == 1
	if round_rug:
		size.y = size.x
	if PILE.has(pile):
		_thick = PILE[pile][0]
		_dry_k = PILE[pile][1]
		_pile_k = PILE[pile][2]
	if _shape == 3:
		_build_s()
	_res = Vector2i(maxi(int(size.x * TEXELS), 4), maxi(int(size.y * TEXELS), 4))
	_build_mask()
	_ruin_img = Image.create(_res.x, _res.y, false, Image.FORMAT_R8)
	_ruin_tex = ImageTexture.create_from_image(_ruin_img)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"foam_brown", _foam_tint())
	_mat.set_shader_parameter(&"mask_tex", _tex)
	_mat.set_shader_parameter(&"ruin_tex", _ruin_tex)
	_mat.set_shader_parameter(&"size_m", size)
	_mat.set_shader_parameter(&"round_rug", 1.0 if round_rug else 0.0)
	_mat.set_shader_parameter(&"shape_id", _shape)
	_mat.set_shader_parameter(&"pattern", PATTERN_ID.get(kind, 0))
	_mat.set_shader_parameter(&"pile_k", _pile_k)
	_mat.set_shader_parameter(&"corner_r", CORNER_R)
	_mat.set_shader_parameter(&"base_col", base_color)
	_mat.set_shader_parameter(&"accent_col", accent_color)
	_mat.set_shader_parameter(&"border_col", border_color)
	_mat.set_shader_parameter(&"accent2_col", accent2_color)
	# top: a subdivided plane (the foam rises off it in the vertex shader); capped so a 4.5 m rug stays cheap
	var top := PlaneMesh.new()
	top.size = size
	top.subdivide_width = mini(int(size.x * 56), 180)
	top.subdivide_depth = mini(int(size.y * 56), 180)
	var tm := MeshInstance3D.new()
	tm.name = "Top"
	tm.mesh = top
	tm.material_override = _mat
	tm.position.y = _thick
	tm.extra_cull_margin = 0.05
	add_child(tm)
	# the thick edge: a soft piped binding (a yarn-wrapped tube) around the outline
	_rim_mat = StandardMaterial3D.new()
	_rim_mat.albedo_color = border_color.lerp(accent_color, 0.45).lightened(0.05)
	_rim_mat.roughness = 0.95
	_rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var edge := MeshInstance3D.new()
	edge.name = "Edge"
	edge.mesh = _rim_mesh(_thick * 0.78, _thick * 0.45)
	edge.material_override = _rim_mat
	add_child(edge)
	set_fabric(fabric)
	# the slab the robot bumps into (without suspension)
	var body := StaticBody3D.new()
	body.name = "Slab"
	body.collision_layer = 1 << (LAYER - 1)
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	if _shape >= 2:
		cs.shape = _slab_shape()
	elif round_rug:
		var cyl := CylinderShape3D.new()
		cyl.radius = size.x * 0.5
		cyl.height = _thick
		cs.shape = cyl
	else:
		# the rounded outline extruded (convex): the cut-off corners are not part of the slab
		var pts := PackedVector3Array()
		var cr := minf(CORNER_R, minf(size.x, size.y) * 0.5)
		var h := size * 0.5 - Vector2(cr, cr)
		for q in 4:
			var sgn := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][q] as Vector2
			for i in 5:
				var a := PI * 0.5 * (q + i / 4.0)
				var v := h * sgn + Vector2(cos(a), sin(a)) * cr
				pts.append(Vector3(v.x, -_thick * 0.5, v.y))
				pts.append(Vector3(v.x, _thick * 0.5, v.y))
		var poly := ConvexPolygonShape3D.new()
		poly.points = pts
		cs.shape = poly
	cs.position.y = _thick * 0.5
	body.add_child(cs)
	add_child(body)


func _process(_delta: float) -> void:
	if _dirty:
		_tex.update(_img)
		_dirty = false
	if _ruin_dirty:
		_ruin_tex.update(_ruin_img)
		_ruin_dirty = false


## The outline extruded into a thin slab (any shape: concave S, star, cloud), triangulated.
func _slab_shape() -> ConcavePolygonShape3D:
	var path := _outline(0.0)
	var tri := Geometry2D.triangulate_polygon(path)
	var h := _thick * 0.5
	var f := PackedVector3Array()
	for i in range(0, tri.size(), 3):
		var a := path[tri[i]]
		var b := path[tri[i + 1]]
		var c := path[tri[i + 2]]
		f.append_array([Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), Vector3(c.x, h, c.y)])
		f.append_array([Vector3(a.x, -h, a.y), Vector3(c.x, -h, c.y), Vector3(b.x, -h, b.y)])
	for i in path.size():
		var a := path[i]
		var b := path[(i + 1) % path.size()]
		f.append_array([Vector3(a.x, -h, a.y), Vector3(b.x, -h, b.y), Vector3(b.x, h, b.y)])
		f.append_array([Vector3(a.x, -h, a.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y)])
	var s := ConcavePolygonShape3D.new()
	s.backface_collision = true
	s.set_faces(f)
	return s


func _build_mask() -> void:
	_img = Image.create(_res.x, _res.y, false, Image.FORMAT_RGBA8)
	_d0.resize(_res.x * _res.y)
	_d0.fill(0.0)
	wash_passes = clampi(wash_passes, 1, 3)
	var sd: float = start_dirt if wash_passes == 1 or start_dirt != 0.55 else PASS_START_DIRT[wash_passes - 1]
	_inside.resize(_res.x * _res.y)
	var noise := FastNoiseLite.new()
	noise.seed = dirt_seed
	noise.frequency = 0.05
	noise.fractal_octaves = 3
	var n := 0
	_dirt = 0.0
	for y in _res.y:
		for x in _res.x:
			var lp := _px_local(x, y)
			var ins := _inside_local(lp)
			_inside[y * _res.x + x] = 1 if ins else 0
			var d := 0.0
			if ins:
				n += 1
				d = clampf(sd + noise.get_noise_2d(x, y) * 0.7, 0.35, 1.0)  # grimy everywhere (human)
				_dirt += d
			_img.set_pixel(x, y, Color(d, 0, 0, 0))
			_d0[y * _res.x + x] = d
	_n_inside = maxi(n, 1)
	_reset_reach()
	_dirt0 = maxf(_dirt, 0.001)
	_pass_dirt0 = _dirt
	if _mat:
		_mat.set_shader_parameter(&"foam_brown", _foam_tint())
	_soap = 0.0
	_foam = 0.0
	_soak = 0.0
	_tex = ImageTexture.create_from_image(_img)


func _px_local(x: int, y: int) -> Vector2:
	return Vector2((x + 0.5) / TEXELS - size.x * 0.5, (y + 0.5) / TEXELS - size.y * 0.5)


func _inside_local(lp: Vector2) -> bool:
	return _edge_dist(lp) >= 0.0


## Signed distance from a local point to the rug outline (> 0 inside): a circle, or a rectangle with
## CORNER_R rounded corners (the same outline as rug.gdshader edge_dist).
## Shapes 2-5 (oval, S, cloud, star): the same functions as rug.gdshader edge_dist.
func _edge_dist(lp: Vector2) -> float:
	match _shape:
		1:
			return size.x * 0.5 - lp.length()
		2:
			return _oval_dist(lp, size * 0.5)
		3:
			return _s_hw - _polyline_dist(lp, _s_pts)
		4:
			return _cloud_dist(lp, size)
		5:
			return _star_dist(lp, size)
	var cr := minf(CORNER_R, minf(size.x, size.y) * 0.5)
	var q := Vector2(absf(lp.x), absf(lp.y)) - (size * 0.5 - Vector2(cr, cr))
	return cr - (Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0))


## Ellipse, distance by first-order correction (even border width all round).
static func _oval_dist(p: Vector2, h: Vector2) -> float:
	var k := (p / h).length()
	var g := (p / (h * h)).length()
	if g < 1e-5:
		return minf(h.x, h.y)
	return (1.0 - k) * k / g


## S: a band of half width S_HW (of the depth) around one sine period along x, round ends.
const S_SEG := 32
const S_HW := 0.3
func _build_s() -> void:
	_s_hw = size.y * S_HW
	var a := size.y * 0.5 - _s_hw
	var xe := size.x * 0.5 - _s_hw
	_s_pts.clear()
	for i in S_SEG + 1:
		var t := -1.0 + 2.0 * i / S_SEG
		_s_pts.append(Vector2(t * xe, a * sin(PI * t)))


static func _polyline_dist(p: Vector2, pts: PackedVector2Array) -> float:
	var best := INF
	for i in pts.size() - 1:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var h := clampf((p - a).dot(ab) / ab.dot(ab), 0.0, 1.0)
		best = minf(best, (p - a - ab * h).length())
	return best


## Cloud: puffs (x, y, r) in a 1.45 x 1 box, smooth union, scaled uniformly to the rug.
const CLOUD := [Vector3(-0.42, 0.12, 0.28), Vector3(0.42, 0.12, 0.28), Vector3(-0.15, -0.08, 0.36), Vector3(0.2, -0.12, 0.32), Vector3(0.0, 0.15, 0.33)]
static func _cloud_dist(p: Vector2, sz: Vector2) -> float:
	var s := minf(sz.x / 1.45, sz.y)
	var u := p / s
	var d := 1e9
	for c: Vector3 in CLOUD:
		var di := (u - Vector2(c.x, c.y)).length() - c.z
		var h := maxf(0.1 - absf(d - di), 0.0) / 0.1
		d = minf(d, di) - h * h * 0.1 * 0.25
	return -d * s


## Five-point star (rounded tips), pointing to -z.
static func _star_dist(p: Vector2, sz: Vector2) -> float:
	var r := minf(sz.x, sz.y) * 0.5
	var rr := r * 0.12
	return -(_sd_star5(p, r - rr, 0.55) - rr)


static func _sd_star5(p: Vector2, r: float, rf: float) -> float:
	var k1 := Vector2(0.809016994375, -0.587785252292)
	var k2 := Vector2(-k1.x, k1.y)
	p.x = absf(p.x)
	p -= 2.0 * maxf(k1.dot(p), 0.0) * k1
	p -= 2.0 * maxf(k2.dot(p), 0.0) * k2
	p.x = absf(p.x)
	p.y -= r
	var ba := rf * Vector2(-k1.y, k1.x) - Vector2(0, 1)
	var h := clampf(p.dot(ba) / ba.dot(ba), 0.0, r)
	return (p - ba * h).length() * signf(p.y * ba.x - p.x * ba.y)


## Closed outline (local xz) where the edge distance = inset: the binding path, the slab polygon.
func _outline(inset: float) -> PackedVector2Array:
	var path := PackedVector2Array()
	match _shape:
		0:
			var h := size * 0.5 - Vector2(inset, inset)
			var cr := maxf(minf(CORNER_R, minf(size.x, size.y) * 0.5) - inset, 0.005)
			var cs := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
			for q in 4:
				var c: Vector2 = (h - Vector2(cr, cr)) * (cs[q] as Vector2)
				for i in 9:
					var a := PI * 0.5 * (q + i / 8.0)
					path.append(c + Vector2(cos(a), sin(a)) * cr)
		1:
			var rr := size.x * 0.5 - inset
			for i in 128:
				path.append(Vector2.from_angle(TAU * i / 128.0) * rr)
		3:
			# offset the centerline both sides, round caps at the ends
			var off := _s_hw - inset
			var n := _s_pts.size()
			var nrm := PackedVector2Array()
			for i in n:
				var t := (_s_pts[mini(i + 1, n - 1)] - _s_pts[maxi(i - 1, 0)]).normalized()
				nrm.append(Vector2(-t.y, t.x))
			for i in n:
				path.append(_s_pts[i] + nrm[i] * off)
			for j in range(1, 10):
				path.append(_s_pts[n - 1] + nrm[n - 1].rotated(-PI * j / 10.0) * off)
			for i in range(n - 1, -1, -1):
				path.append(_s_pts[i] - nrm[i] * off)
			for j in range(1, 10):
				path.append(_s_pts[0] - nrm[0].rotated(-PI * j / 10.0) * off)
		_:
			# star-shaped about the centre: walk in from outside along rays, then bisect
			var r0 := size.length() * 0.5 + 0.02
			for i in 192:
				var dir := Vector2.from_angle(TAU * i / 192.0)
				var r := r0
				while r > 0.0 and _edge_dist(dir * r) < inset:
					r -= 0.01
				var lo := maxf(r, 0.0)
				var hi := r + 0.01
				for k in 10:
					var mid := (lo + hi) * 0.5
					if _edge_dist(dir * mid) >= inset:
						lo = mid
					else:
						hi = mid
				path.append(dir * lo)
	return path


## The point (world) is on the rug (grown by margin m).
func contains(p: Vector3, margin := 0.0) -> bool:
	var l := to_local(p)
	return _edge_dist(Vector2(l.x, l.z)) >= -margin


## Mask under a world point: r dirt, g soap, b foam, a soak (all 0 off the rug).
func sample(p: Vector3) -> Color:
	var l := to_local(p)
	var x := int((l.x + size.x * 0.5) * TEXELS)
	var y := int((l.z + size.y * 0.5) * TEXELS)
	if x < 0 or y < 0 or x >= _res.x or y >= _res.y or _inside[y * _res.x + x] == 0:
		return Color(0, 0, 0, 0)
	return _img.get_pixel(x, y)


func soak_at(p: Vector3) -> float:
	return sample(p).a


## 0..1 of the starting dirt gone (1 once done).
func clean_fraction() -> float:
	return 1.0 if done else clampf(1.0 - _dirt / _dirt0, 0.0, 0.99)


## Totals for tests and the HUD: {dirt (0..1 of start), soap, foam, soak (averages 0..1)}.
func stats() -> Dictionary:
	return {"dirt": _dirt / _dirt0, "soap": _soap / _n_inside, "foam": _foam / _n_inside, "soak": _soak / _n_inside}


## MOP with Sabão: soap soaks in (drawn as dots).
func add_soap(p: Vector3, radius: float, amount: float) -> void:
	_brush(p, radius, func(c: Color, k: float) -> Color:
		c.g = minf(c.g + amount * k, 1.0)
		return c)


## SQUARE: soap turns into foam (it swells). Returns how much foam was made.
func scrub(p: Vector3, radius: float, amount: float) -> float:
	var f0 := _foam
	_brush(p, radius, func(c: Color, k: float) -> Color:
		var s := minf(c.g, amount * k)
		c.g -= s
		c.b = minf(c.b + s * FOAM_GAIN, 1.0)
		return c)
	return maxf(_foam - f0, 0.0)


## MOP with Água: foam washes off (taking dirt with it) and the rug soaks. Full strength across the
## disc (a crisp rinse, no half-rinsed rim); small foam and soap bits snap to 0. Returns foam removed.
func rinse(p: Vector3, radius: float, amount: float) -> float:
	var f0 := _foam
	_brush(p, radius, func(c: Color, k: float) -> Color:
		var rf := minf(c.b, amount * k * RINSE_FOAM)
		c.b -= rf
		if k > 0.2 and c.b < FOAM_SNAP:
			rf += c.b
			c.b = 0.0
		c.r = maxf(c.r - rf * FOAM_CARRY, minf(c.r, _d0[_cur_i] * _floor_k()))  # a pass lifts only its share (never adds dirt)
		c.g = maxf(c.g - amount * k * RINSE_SOAP, 0.0)
		if k > 0.2 and c.g < SOAP_SNAP:
			c.g = 0.0
		c.a = minf(c.a + amount * k * SOAK_GAIN, 1.0)
		return c, RINSE_RIM, true)
	return maxf(f0 - _foam, 0.0)


## Secador: the rug dries.
func dry(p: Vector3, radius: float, amount: float, rim := 0.82) -> void:
	_brush(p, radius, func(c: Color, k: float) -> Color:
		c.a = maxf(c.a - amount * _dry_k * k, 0.0)  # tall pile dries slower (Rug.PILE)
		return c, rim, true)  # the whole footprint, a small soft rim (human)


## Thinner on a rug (human rule: thinner ruins carpet and rugs): a permanent bleached patch, even on a
## washed rug; nothing cleans it. amount per call (Robot scales it by delta).
func ruin(p: Vector3, radius: float, amount: float) -> void:
	if not contains(p, radius) or amount <= 0.0:
		return
	var l := to_local(p)
	var cx := (l.x + size.x * 0.5) * TEXELS
	var cy := (l.z + size.y * 0.5) * TEXELS
	var r := maxf(radius * TEXELS, 1.0)
	for y in range(maxi(int(cy - r), 0), mini(int(cy + r) + 1, _res.y)):
		for x in range(maxi(int(cx - r), 0), mini(int(cx + r) + 1, _res.x)):
			if _inside[y * _res.x + x] == 0:
				continue
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / r
			if d > 1.0:
				continue
			var v0 := _ruin_img.get_pixel(x, y).r
			var v1 := minf(v0 + amount * (1.0 - smoothstep(0.7, 1.0, d)), 1.0)
			if v1 <= v0:
				continue
			_ruin_img.set_pixel(x, y, Color(v1, 0, 0))
			if v0 < RUIN_ON and v1 >= RUIN_ON:
				_n_ruined += 1
			_ruin_dirty = true


## Share of the rug bleached by thinner (0..1), for the room ledger's penalty (permanent).
func ruined_fraction() -> float:
	return float(_n_ruined) / float(_n_inside)


## Apply fn(color, k) to every rug texel in a soft disc (k = 1 inside, soft rim); keeps the totals.
## allow_done: water and the dryer still act on a finished rug (human: wet it and dry it again for fun,
## no progress lost: it only gets dark and dries back).
func _brush(p: Vector3, radius: float, fn: Callable, rim := 0.75, allow_done := false) -> void:
	if (done and not allow_done) or not contains(p, radius):
		return
	var l := to_local(p)
	var cx := (l.x + size.x * 0.5) * TEXELS
	var cy := (l.z + size.y * 0.5) * TEXELS
	var r := maxf(radius * TEXELS, 1.0)
	for y in range(maxi(int(cy - r), 0), mini(int(cy + r) + 1, _res.y)):
		for x in range(maxi(int(cx - r), 0), mini(int(cx + r) + 1, _res.x)):
			if _inside[y * _res.x + x] == 0:
				continue
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / r
			if d > 1.0:
				continue
			var k := 1.0 - smoothstep(rim, 1.0, d)
			var c0 := _img.get_pixel(x, y)
			_cur_i = y * _res.x + x  # (rinse reads this texel's pass floor)
			var c1: Color = fn.call(c0, k)
			_img.set_pixel(x, y, c1)
			var q := _img.get_pixel(x, y)  # 8-bit: count what was really stored
			_dirt += q.r - c0.r
			_soap += q.g - c0.g
			_foam += q.b - c0.b
			_soak += q.a - c0.a
			_step(y * _res.x + x, q)
	_dirty = true
	_try_complete()


func _try_complete() -> void:
	if done:
		return
	if _soap / _n_inside > 0.01 or _foam / _n_inside > 0.01:
		return  # still washing (soap or foam on it)
	if passes_done + 1 < wash_passes:
		# a non-final pass completes right after its rinse (wet is fine): most of its share lifted
		if wash_state().in_pass < PASS_DONE:
			return
		# stragglers (a missed edge, the brush rim) drop to this pass's floor: what you see is the value
		var fl := _floor_k()
		for i in _d0.size():
			if _inside[i] == 1:
				var x := i % _res.x
				var y := i / _res.x
				var c := _img.get_pixel(x, y)
				if c.r > _d0[i] * fl:
					c.r = _d0[i] * fl
					_img.set_pixel(x, y, c)
		_recount()
		passes_done += 1
		_pass_dirt0 = _dirt
		_pass_just_done = true
		_reset_reach()
		_mat.set_shader_parameter(&"foam_brown", _foam_tint())
		RobotSpeech.say("Etapa completa! Mais uma lavagem.")
		pass_completed.emit(self, passes_done, wash_passes)
		return
	# the last pass: clean and dry
	if not _last_pass_clean() or _soak / _n_inside > DONE_SOAK:
		return
	passes_done = wash_passes
	done = true
	_img.fill(Color(0, 0, 0, 0))
	_dirt = 0.0
	_soap = 0.0
	_foam = 0.0
	_soak = 0.0
	_dirty = true
	var s := CleanSparkles.new()
	s.area = size
	s.floor_mat = _mat
	s.position.y = _thick
	add_child(s)
	completed.emit(self)
	washed.emit(self)


## Test / render helper: set the whole rug to one state (r dirt, g soap, b foam, a soak).
func fill_state(c: Color) -> void:
	for y in _res.y:
		for x in _res.x:
			if _inside[y * _res.x + x] == 1:
				var o := _img.get_pixel(x, y)
				_img.set_pixel(x, y, Color(o.r if c.r < 0.0 else c.r, o.g if c.g < 0.0 else c.g, o.b if c.b < 0.0 else c.b, o.a if c.a < 0.0 else c.a))
	_recount()
	_dirty = true


func _recount() -> void:
	_dirt = 0.0
	_soap = 0.0
	_foam = 0.0
	_soak = 0.0
	for y in _res.y:
		for x in _res.x:
			if _inside[y * _res.x + x] == 1:
				var c := _img.get_pixel(x, y)
				_dirt += c.r
				_soap += c.g
				_foam += c.b
				_soak += c.a


## Texels with foam above `t` (tests: a full rinse pass must leave none).
func foam_texels_above(t: float) -> int:
	var n := 0
	for y in _res.y:
		for x in _res.x:
			if _inside[y * _res.x + x] == 1 and _img.get_pixel(x, y).b > t:
				n += 1
	return n


## Fabric tile (metres) per baked yarn: one repeat of the texture on the rug.
const FABRIC_TILE := {&"trama": 0.28, &"trico": 0.30, &"felpudo": 0.35}
const RIM_TILE := 0.07  ## m of binding per texture repeat (the weave reads as whipped stitches)


func set_fabric(f: StringName) -> void:
	fabric = f
	if not _mat:
		return
	var k := f if f != &"" else &"trama"
	if not FABRIC_TILE.has(k):
		_mat.set_shader_parameter(&"fabric_on", 0.0)
		if _rim_mat:
			_rim_mat.albedo_texture = null
			_rim_mat.normal_enabled = false
			_rim_mat.roughness_texture = null
		return
	var d := "res://assets/textures/rugs/%s/" % k
	var alb: Texture2D = load(d + "albedo.png")
	var nrm: Texture2D = load(d + "normal.png")
	var rgh: Texture2D = load(d + "rough.png")
	_mat.set_shader_parameter(&"fabric_on", 1.0)
	_mat.set_shader_parameter(&"fabric_tile", FABRIC_TILE[k])
	_mat.set_shader_parameter(&"fab_albedo", alb)
	_mat.set_shader_parameter(&"fab_normal", nrm)
	_mat.set_shader_parameter(&"fab_rough", rgh)
	_mat.set_shader_parameter(&"fab_ao", load(d + "ao.png"))
	if _rim_mat:
		_rim_mat.albedo_texture = alb
		_rim_mat.normal_enabled = true
		_rim_mat.normal_texture = nrm
		_rim_mat.normal_scale = 0.8
		_rim_mat.roughness_texture = rgh
		_rim_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


## The binding around the rug: a slightly flattened tube of radius r swept along the outline (circle,
## or a rectangle with rounded corners), its centre `inset` inside the edge so it caps the top's rim.
## UV.x runs along the outline (RIM_TILE m per repeat) and leans with the angle around the tube, so
## the weave wraps it like stitching; UV.y goes around.
func _rim_mesh(r: float, inset: float) -> ArrayMesh:
	const M := 12  # around the tube
	var path := _outline(inset)
	var n := path.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for i in n + 1:
		var p := path[i % n]
		if i > 0:
			along += p.distance_to(path[i - 1])
		var t := (path[(i + 1) % n] - path[(i - 1 + n) % n]).normalized()
		var o := Vector2(t.y, -t.x)
		if _edge_dist(p + o * 0.004) > _edge_dist(p - o * 0.004):
			o = -o  # outward = toward the edge (any shape, concave too)
		for j in M + 1:
			var th := TAU * j / M
			var ct := cos(th)
			var s := sin(th)
			st.set_normal(Vector3(o.x * ct, s / 0.85, o.y * ct).normalized())
			st.set_uv(Vector2(along / RIM_TILE + float(j) / M * 0.5, float(j) / M))
			st.add_vertex(Vector3(p.x + o.x * ct * r, _thick * 0.5 + s * r * 0.85, p.y + o.y * ct * r))
	for i in n:
		for j in M:
			var a := i * (M + 1) + j
			var b := a + M + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(b + 1)
	st.generate_tangents()
	return st.commit()


## The grime fraction (of each texel's start) the current pass cannot rinse below (0 on the last pass).
func _floor_k() -> float:
	return 1.0 - float(passes_done + 1) / float(wash_passes)


## Wash passes for the HUD (ticks between passes on the rug bar) and hints:
## {total, done, in_pass 0..1 (grime lifted of this pass's share)}.
func wash_state() -> Dictionary:
	var share := _pass_dirt0 - _floor_k() * _dirt0
	var in_pass := 1.0 if done else clampf((_pass_dirt0 - _dirt) / maxf(share, 0.001), 0.0, 1.0)
	return {"total": wash_passes, "done": passes_done, "in_pass": in_pass}


## Room done (PropTidy hook): the crooked rug straightens with a "pum" (Disney): a small anticipation
## twist the wrong way, a snap to aligned with an overshoot, a settle, and a little dust puff.
func on_room_complete() -> void:
	if not crooked:
		return
	var yaw0 := rotation.y
	var yaw1 := _aligned.basis.get_euler().y
	var tw := create_tween()
	# anticipation: a touch further crooked
	tw.tween_property(self, ^"rotation:y", yaw0 + (yaw0 - yaw1) * 0.25, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# the snap, overshooting, then it settles
	tw.tween_property(self, ^"rotation:y", yaw1, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, ^"position", _aligned.origin, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_dust_puff)
	crooked = false


func _dust_puff() -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.emitting = false
	puff.amount = 18
	puff.lifetime = 0.6
	puff.explosiveness = 0.95
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	puff.emission_box_extents = Vector3(size.x * 0.5, 0.005, size.y * 0.5)
	puff.direction = Vector3.UP
	puff.spread = 70.0
	puff.initial_velocity_min = 0.15
	puff.initial_velocity_max = 0.35
	puff.gravity = Vector3(0, -0.2, 0)
	puff.damping_min = 0.8
	puff.damping_max = 1.2
	puff.scale_amount_min = 0.5
	puff.scale_amount_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.3))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.0))
	puff.scale_amount_curve = sc
	var m := SphereMesh.new()
	m.radius = 0.02
	m.height = 0.04
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.8, 0.72, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	puff.mesh = m
	puff.position.y = _thick + 0.01
	add_child(puff)
	puff.emitting = true
	get_tree().create_timer(1.2).timeout.connect(puff.queue_free)


## What the robot says when the foam is rinsed off this rug (the step logic follows the grime left):
## "" if a pass just completed (the rug already spoke), dry it on the last pass when clean, else scrub more.
func rinse_hint() -> String:
	if _pass_just_done:
		_pass_just_done = false
		return ""
	if done:
		return ""
	if passes_done + 1 >= wash_passes and _last_pass_clean():
		return "Espuma fora! Agora secar."
	return "Ainda encardido… esfregar mais."


## The last pass has lifted its grime (the same forgiveness as a pass: a missed edge is fine).
func _last_pass_clean() -> bool:
	return _dirt / _dirt0 <= DONE_DIRT or wash_state().in_pass >= PASS_DONE


## Tests / debug: back to the start (grimy, dry, no pass done).
func reset_dirt() -> void:
	done = false
	passes_done = 0
	_reset_reach()
	_pass_just_done = false
	_build_mask()
	_mat.set_shader_parameter(&"foam_brown", _foam_tint())
	_dirty = true


## The current washing step, for the HUD (read-only): encardido (needs soap), ensaboado (soap in it:
## scrub), enxaguar (foam: rinse with Água), molhado (rinsed between passes: next wash), secar (the
## last pass is clean, only wet), limpo (done).
func stage() -> StringName:
	if done:
		return &"limpo"
	if _foam / _n_inside > 0.01:
		return &"enxaguar"
	if _soap / _n_inside > 0.01:
		return &"ensaboado"
	var wet := _soak / _n_inside > DONE_SOAK
	if wet and passes_done + 1 >= wash_passes and _last_pass_clean():
		return &"secar"
	return &"molhado" if wet else &"encardido"


## The current pass's step progress, for the HUD bar (read-only, cheap: the coverage is recounted only
## after the mask changed): {soap 0..1 share of the rug soaped (soap or foam in it), scrub 0..1 share of
## the soaped area worked into foam, lifted 0..1 grime lifted of this pass's share (= wash_state
## in_pass: the rinse carries it off), rinse 0..1 foam rinsed of the most foam this pass, passes_done,
## passes_total}.
func step_progress() -> Dictionary:
	if done:
		return {"soap": 1.0, "scrub": 1.0, "lifted": 1.0, "rinse": 1.0, "passes_done": wash_passes, "passes_total": wash_passes}
	var soaped: int = _n_reach[1] + _n_reach[2] + _n_reach[3]
	var scrubbed: int = _n_reach[2] + _n_reach[3]
	return {"soap": float(soaped) / _n_inside, "scrub": float(scrubbed) / maxf(soaped, 1.0),
		"rinse": float(_n_reach[3]) / maxf(scrubbed, 1.0), "lifted": wash_state().in_pass,
		"passes_done": passes_done, "passes_total": wash_passes}


## Advance texel i's step for this pass from its stored colour (never goes back inside a pass).
func _step(i: int, q: Color) -> void:
	var s := _reach[i]
	var n := s
	if n == 0 and (q.g > 0.05 or q.b > 0.05):
		n = 1
	if n == 1 and q.b > 0.05:
		n = 2
	if n == 2 and q.b < 0.02:
		n = 3
	if n != s:
		_reach[i] = n
		_n_reach[s] -= 1
		_n_reach[n] += 1


func _reset_reach() -> void:
	_reach.resize(_res.x * _res.y)
	_reach.fill(0)
	_n_reach = [_n_inside, 0, 0, 0]


## The HUD bar's per-pass fill (ui-hud-scan): {soap share of the rug soaped, scrub share of the soaped
## area worked into foam, rinse foam rinsed of the most foam this pass}, all 0..1 (see step_progress).
func pass_progress() -> Dictionary:
	var s := step_progress()
	return {"soap": s.soap, "scrub": s.scrub, "rinse": s.rinse}


## Foam colour by how dirty the rug still is (human), i.e. the wash passes left: 1 left (nearly clean, the
## last pass or a 1-pass rug) foams clean bright white, 2 left a light yellowish brown, 3 left deep grimy brown.
const FOAM_TINT_BY_LEFT := [0.0, 1.0, 2.0]  ## rug.gdshader foam_brown: white, light yellowish brown, deep grimy brown


func _foam_tint() -> float:
	var left := clampi(wash_passes - passes_done, 1, 3)
	return FOAM_TINT_BY_LEFT[left - 1]


## Mean soak still in the rug (0..1 over the inside texels), for the HUD drying bar: it falls to ~0 as the
## rug dries (the rug counts as dry below DONE_SOAK). Read-only, cheap (a running sum).
func dry_fraction_left() -> float:
	return maxf(_soak / _n_inside, 0.0)
