class_name StuckSpot
extends Node3D
## Something stuck to the floor that no liquid lifts (DirtKinds &"grudado"): chewing gum, a sticker,
## a strip of masking tape. Only Raspar (Thinner + SQUARE, RobotScraper) takes it off, no thinner needed
## (human); if the thinner happened to soften it (ThinnerFX.feed over it) it comes off a bit faster.
## Animation (Disney): each scrape stroke shakes it; as it gives way it shrinks and its edge lifts;
## when it lets go: a quick squash (anticipation), then it pops up spinning, stretched, and vanishes.
##   place_all(level, [[kind, Vector3, yaw], ...]) builds them; scrape(amount); soften().

signal scraped_off

const GROUP := &"grudado"
const SOFT_SECONDS := 8.0    ## how long the thinner keeps it soft
const DRY_MULT := 1.0        ## scrape speed without thinner (x RobotScraper.STUCK_RATE): gum, tape and
                             ## stickers come off with the scraper alone (human); only dried paint needs thinner
const SOFT_MULT := 1.5       ## a bit faster if the thinner happened to soften it
const POP_TIME := 0.45

@export var kind := &"chiclete"  ## &"chiclete", &"adesivo", &"fita"
var radius := 0.03               ## m: footprint (the blade must touch it)
var hp := 1.0
var _soft_until := -1.0
var _shake := 0.0
var _pop := -1.0
var _yaw := 0.0
var _vis: Node3D
var _mats: Array[BaseMaterial3D] = []


static func place_all(level: Node, spots: Array) -> void:
	for d: Array in spots:
		var s := StuckSpot.new()
		s.kind = d[0]
		s._yaw = d[2] if d.size() > 2 else 0.0
		level.add_child(s)
		s.global_position = d[1]


func _ready() -> void:
	add_to_group(GROUP)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # animated in _process
	_vis = Node3D.new()
	_vis.rotation.y = _yaw
	add_child(_vis)
	match kind:
		&"adesivo":
			radius = 0.08
			var q := QuadMesh.new()
			q.size = Vector2(0.17, 0.17)  # 2x: readable from the game camera (human)
			q.orientation = PlaneMesh.FACE_Y
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://assets/shaders/sticker.gdshader")
			var m := _mesh(q, null)
			m.material_override = mat
			m.position.y = 0.0015
		&"fita":
			radius = 0.1
			var bm := BoxMesh.new()
			bm.size = Vector3(0.24, 0.0015, 0.066)
			var mat := _mat(Color(0.93, 0.85, 0.64), 0.75)
			_mesh(bm, mat).position.y = 0.00075
		_:
			radius = 0.055
			var pink := _mat(Color(1.0, 0.5, 0.72), 0.28)
			var blob := SphereMesh.new()
			blob.radius = 0.045
			blob.height = 0.034
			blob.radial_segments = 16
			blob.rings = 8
			_mesh(blob, pink).position.y = 0.003
			var bump := SphereMesh.new()  # two lumps: a chewed, squished wad
			bump.radius = 0.02
			bump.height = 0.027
			_mesh(bump, pink).position = Vector3(0.027, 0.01, -0.01)
			_mesh(bump, pink).position = Vector3(-0.02, 0.009, 0.019)


func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mats.append(m)
	return m


func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	if mat:
		m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis.add_child(m)
	return m


func is_soft() -> bool:
	return FloorPatch.clock() < _soft_until


## Thinner over it: soft for a while (glossier, a little droopy).
func soften() -> void:
	_soft_until = FloorPatch.clock() + SOFT_SECONDS


## The scraper blade on it: `amount` of hp per call before the dry/soft multiplier.
func scrape(amount: float) -> void:
	if _pop >= 0.0:
		return
	hp -= amount * (SOFT_MULT if is_soft() else DRY_MULT)
	_shake = 1.0
	if hp <= 0.05:  # the last crumb lets go with the stroke
		_pop = 0.0
		remove_from_group(GROUP)
		scraped_off.emit()


func _process(delta: float) -> void:
	var soft := is_soft()
	for m in _mats:  # softened: wet gloss
		m.roughness = lerpf(m.roughness, 0.08 if soft else (0.28 if kind == &"chiclete" else 0.75), 1.0 - exp(-6.0 * delta))
	if _pop >= 0.0:
		_pop += delta
		var t := _pop / POP_TIME
		if t >= 1.0:
			queue_free()
			return
		if t < 0.2:
			var u := t / 0.2  # anticipation: squash down
			_vis.scale = Vector3(1.0 + u * 0.3, 1.0 - u * 0.5, 1.0 + u * 0.3)
			_vis.position = Vector3.ZERO
		else:
			var u := (t - 0.2) / 0.8  # pop up stretched, spinning, shrinking away
			var up := 1.0 - pow(1.0 - u, 2.0)
			_vis.position = Vector3(0, up * 0.13 - u * u * 0.06, 0)
			_vis.rotation = Vector3(u * 4.0, _yaw + u * 6.0, 0)
			var s := (1.0 - u) * (1.0 - u)
			_vis.scale = Vector3(s * 0.8, s * 1.6, s * 0.8)
		return
	# being scraped: shakes, shrinks with hp, the edge lifts as it gives way
	_shake = maxf(_shake - delta * 6.0, 0.0)
	var k := lerpf(0.55, 1.0, clampf(hp, 0.0, 1.0))
	var droop := 0.85 if soft and kind == &"chiclete" else 1.0
	var wob := sin(FloorPatch.clock() * 70.0) * 0.06 * _shake
	_vis.scale = Vector3(k * (1.0 + wob), k * droop, k * (1.0 - wob))
	_vis.rotation = Vector3((1.0 - hp) * 0.35 * (0.0 if kind == &"chiclete" else 1.0), _yaw + wob * 0.5, 0)
	_vis.position.y = (1.0 - hp) * 0.006 * (0.0 if kind == &"chiclete" else 1.0)
