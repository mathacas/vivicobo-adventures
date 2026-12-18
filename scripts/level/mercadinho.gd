class_name MercadinhoLevel
extends HouseLevel
## Mercadinho: a small corner market (blockout, human 18/12: aisles and shelves, a bakery, a cold section,
## the checkouts). Same builder as the houses (HouseLevel); the fixtures are blocks built here, no models
## yet. Map (x right, z towards the camera / the front):
##
##   z=-4.5 +-------------------------------+---------------+   tall walls with windows at -Z and -X
##          | wall shelf                    |   Padaria     |
##          |  ||    ||    ||    ||         |  [vitrine]    |
##          |  ||    ||    ||    ||  [bin]  +------ -------+ -1.5
##          |  ||    ||    ||    ||         |    Frios   [F|
##          |  ||    ||    ||    ||         |   [ilha]   [F|
##          |       Corredores              |            [F|
##    z=2   +---------------------------------+--- ---- ---+
##          |   [cx]    [cx]    [cx]      Caixas      dock |
##  z=4.5   +-------------  ENTRADA  -----------------------+
##          |               Estacionamento                  |
##    z=7   +-----------------------------------------------+
##
## Aisles are >= 1 m (the robot is 0.34 m); every fixture is flush on a wall or a robot-wide gap away.
## Fridges, freezer, the bakery case and the exit sign glow and carry a small light in the group
## practical_lights: the dark variant (Mercadinho escuro, lanterna_test.gd) keeps exactly those on.

const M_ROOMS := [
	["azulejo_xadrez", "Corredores", Rect2(-6, -4.5, 8, 6.5), 2.0, 1.0, 0.1, {}],
	["Tiles141", "Padaria", Rect2(2, -4.5, 4, 3), 1.5, 1.0, 0.2, {}],
	["azulejo_branco", "Frios", Rect2(2, -1.5, 4, 3.5), 1.0, 1.0, 0.1, {"puddles": true}],
	["Concrete034", "Caixas", Rect2(-6, 2, 12, 2.5), 2.0, 1.0, 0.6, {}],
	["Asphalt031", "Estacionamento", Rect2(-6, 4.5, 12, 2.5), 2.0, 0.9, 0.7, {"tires": true}],
]

## Melted ice by the freezer island and the fridges (x, z, radius).
const M_PUDDLES := [Vector3(3.0, 0.2, 0.22), Vector3(4.6, 1.4, 0.2), Vector3(4.9, -0.9, 0.18)]

const M_PARTITIONS := [
	[Vector2(2, -4.5), Vector2(2, -1.5), [-2.4]],              # aisles | bakery
	[Vector2(2, -1.5), Vector2(2, 2), [-0.6, 1.2]],             # aisles | cold section
	[Vector2(2, -1.5), Vector2(6, -1.5), [4.0]],                # bakery | cold section
	[Vector2(2, 2), Vector2(6, 2), [2.9, 4.9]],                 # cold section | checkouts
	# front wall: a wide automatic door (two gaps side by side)
	[Vector2(-6, 4.5), Vector2(6, 4.5), [-0.55, 0.55]],
	[Vector2(-6, 4.5), Vector2(-6, 7), []],                     # parking edges (low)
	[Vector2(-6, 7), Vector2(6, 7), []],
]

const M_PROPS := [
	["bathroom/plant", Vector3(-5.835, 0, 4.335), 0.0],
	["bathroom/plant", Vector3(-5.835, 0, 2.2), 30.0],
	["kitchen/pot", Vector3(-4.2, 0, 1.4), 0.0],          # a bucket left in the aisle
	["bathroom/bin", Vector3(1.7, 0, 4.25), 0.0],         # by the door
]

## Pastel product colours (boxes, cans, bottles).
const GOODS := [Color(0.95, 0.45, 0.42), Color(0.98, 0.78, 0.36), Color(0.5, 0.78, 0.55), Color(0.45, 0.62, 0.92),
	Color(0.92, 0.6, 0.82), Color(0.98, 0.95, 0.88), Color(0.62, 0.5, 0.86), Color(0.98, 0.62, 0.3)]
const BREAD := [Color(0.85, 0.6, 0.32), Color(0.72, 0.46, 0.22), Color(0.93, 0.76, 0.5)]
const METAL := Color(0.78, 0.8, 0.84)
const SHELF_RED := Color(0.86, 0.36, 0.34)
const COLD := Color(0.72, 0.9, 1.0)

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	house_w = 12.0  # x -6..6
	house_d = 9.0   # z -4.5..4.5
	yard_d = 2.5    # parking z 4.5..7
	rooms = M_ROOMS
	partitions = M_PARTITIONS
	props = M_PROPS
	puddles = M_PUDDLES
	back_windows = [-4.0, -1.0]
	left_windows = [-2.5, 0.5, 3.2]
	prop_scale = 0.8
	toy_spots = []
	dock_pos = Vector3(5.5, 0.0, 4.19)  # right-front corner by the checkouts, opening -X
	rugs = [
		# entrance mat: flush on the front wall, between the door and the checkouts (60 cm off them)
		[Vector3(0.0, 0, 4.16), Vector2(1.6, 0.56), false, 0.0, Color(0.36, 0.38, 0.42), Color(0.62, 0.66, 0.7), Color(0.22, 0.24, 0.28)],
	]
	stuck_spots = [
		[&"chiclete", Vector3(-2.1, 0, 3.4)], [&"chiclete", Vector3(-0.3, 0, 2.6)],
		[&"adesivo", Vector3(1.5, 0, 3.3), 0.3],        # a price sticker
		[&"chiclete", Vector3(-3.0, 0, 5.8)], [&"fita", Vector3(2.6, 0, 6.2), 0.5],
	]


func _build_house_toys() -> void:
	super()
	_rng.seed = 4242
	# aisles: four double-sided gondolas, 1.04 m between them, 0.9 m to the back wall shelf
	for x: float in [-4.55, -3.15, -1.75, -0.35]:
		_gondola(Vector3(x, 0, -1.45), 3.7)
	_wall_shelf(Vector2(-6.0, 2.0), -4.5, 0.3, 0.7, GOODS, METAL)
	# promo bin at the aisle end
	_unit("PromoBin", Vector3(0.9, 0, -1.0), Vector3(0.6, 0.26, 0.6), SHELF_RED, true)
	_goods_on(Vector3(0.9, 0.26, -1.0), Vector2(0.52, 0.52), 0.06, GOODS, 18)
	# bakery: bread shelf on the back wall, the glass case in front of it
	_wall_shelf(Vector2(2.3, 5.7), -4.5, 0.3, 0.6, BREAD, Color(0.82, 0.62, 0.42))
	_case(Vector3(4.2, 0, -3.2), Vector3(2.0, 0.42, 0.4), Color(1.0, 0.82, 0.55), BREAD)
	# cold section: three upright fridges on the right wall (glass faces -X), a chest freezer island
	for z: float in [-0.8, 0.25, 1.3]:
		_fridge(Vector3(5.775, 0, z))
	_case(Vector3(3.6, 0, 0.25), Vector3(0.5, 0.32, 1.6), COLD, GOODS)
	# checkouts: three counters with a belt and a till, 1.4 m lanes
	for x: float in [-3.0, -1.2, 0.6]:
		_checkout(Vector3(x, 0, 2.8))
	_exit_sign(Vector3(0, 0, 4.5))
	_ceiling_lights()
	# tyres piled in the parking corner, flush on both edges
	for at: Vector3 in [Vector3(5.69, 0, 6.69), Vector3(5.69, 0, 6.12)]:
		var ts := TireStack.new()
		ts.count = 3 if at.z > 6.5 else 2
		ts.position = at
		add_child(ts)


## A fixture: one collision box (group xray: hiding behind it opens the see-through hole) and its look.
func _unit(id: String, base: Vector3, size: Vector3, c: Color, solid := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Fixture_" + id
	body.position = base
	body.add_to_group(&"xray")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	if solid:
		_part(body, Vector3(0, size.y * 0.5, 0), size, c)
	add_child(body)
	return body


func _part(parent: Node3D, centre: Vector3, size: Vector3, c: Color, rough := 0.6, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.position = centre
	if glow > 0.0:
		var e := StandardMaterial3D.new()
		e.albedo_color = c
		e.emission_enabled = true
		e.emission = c
		e.emission_energy_multiplier = glow
		e.roughness = 0.2
		m.material_override = e
	else:
		var s := ShaderMaterial.new()
		s.shader = preload("res://assets/shaders/prop_pbr_detail.gdshader")
		s.set_shader_parameter(&"tint", c)
		s.set_shader_parameter(&"use_detail", false)
		s.set_shader_parameter(&"roughness", rough)
		s.set_shader_parameter(&"specular", 0.2)
		m.material_override = s
	parent.add_child(m)
	return m


## Double-sided gondola along z: plinth, back panel, three shelves each side full of goods.
func _gondola(c: Vector3, length: float) -> void:
	var w := 0.36
	var h := 0.66
	var body := _unit("Gondola", c, Vector3(w, h, length), METAL, false)
	_part(body, Vector3(0, 0.03, 0), Vector3(w, 0.06, length), Color(0.45, 0.47, 0.52))
	_part(body, Vector3(0, h * 0.5, 0), Vector3(0.04, h, length), METAL)
	_part(body, Vector3(0, h + 0.03, 0), Vector3(0.06, 0.06, length), SHELF_RED)  # top rail
	for sx: float in [-1.0, 1.0]:
		for y: float in [0.06, 0.27, 0.47]:
			_part(body, Vector3(sx * w * 0.27, y, 0), Vector3(w * 0.46, 0.015, length), METAL, 0.4)
			_goods_row(body, Vector3(sx * w * 0.27, y + 0.008, 0), Vector2(w * 0.4, length - 0.04), GOODS)
	for sz: float in [-1.0, 1.0]:  # end caps
		_part(body, Vector3(0, h * 0.5, sz * (length * 0.5 - 0.01)), Vector3(w, h, 0.02), SHELF_RED)


## A shelf against a wall that runs along x at `wall_z` (back wall), from x.x to x.y.
func _wall_shelf(x: Vector2, wall_z: float, depth: float, h: float, goods: Array, frame: Color) -> void:
	var len := x.y - x.x
	var body := _unit("WallShelf", Vector3((x.x + x.y) * 0.5, 0, wall_z + depth * 0.5), Vector3(len, h, depth), frame, false)
	_part(body, Vector3(0, 0.03, 0), Vector3(len, 0.06, depth), frame.darkened(0.3))
	_part(body, Vector3(0, h * 0.5, -depth * 0.5 + 0.02), Vector3(len, h, 0.04), frame)
	for y: float in [0.06, 0.24, 0.42, 0.6]:
		if y > h - 0.05:
			continue
		_part(body, Vector3(0, y, 0), Vector3(len, 0.015, depth), frame.lightened(0.1), 0.4)
		_goods_row(body, Vector3(0, y + 0.008, 0.02), Vector2(len - 0.04, depth * 0.7), goods, true)


## A glowing glass case (bakery vitrine, freezer island): body, lit glass top, goods inside, a light.
func _case(c: Vector3, size: Vector3, glow: Color, goods: Array) -> void:
	var body := _unit("Case", c, size, Color(0.92, 0.92, 0.95), false)
	_part(body, Vector3(0, size.y * 0.35, 0), Vector3(size.x, size.y * 0.7, size.z), Color(0.92, 0.92, 0.95))
	_goods_on(Vector3(0, size.y * 0.7, 0), Vector2(size.x - 0.08, size.z - 0.08), 0.05, goods, int(size.x * size.z * 60.0), body)
	var glass := _part(body, Vector3(0, size.y * 0.85, 0), Vector3(size.x, size.y * 0.3, size.z), glow, 0.1, 0.0)
	var gm := StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(glow.r, glow.g, glow.b, 0.22)
	gm.emission_enabled = true
	gm.emission = glow
	gm.emission_energy_multiplier = 0.35
	gm.roughness = 0.05
	glass.material_override = gm
	_practical(body, Vector3(0, size.y + 0.12, 0), glow, 0.7, 1.1)


## Upright fridge flush on the right wall: glass door facing -X, lit inside, shelves of goods.
func _fridge(c: Vector3) -> void:
	var size := Vector3(0.45, 0.95, 1.0)
	var body := _unit("Fridge", c, size, Color(0.9, 0.92, 0.95), false)
	_part(body, Vector3(0.02, size.y * 0.5, 0), Vector3(size.x - 0.04, size.y, size.z), Color(0.9, 0.92, 0.95))
	_part(body, Vector3(-size.x * 0.5 + 0.03, size.y * 0.5, 0), Vector3(0.02, size.y - 0.1, size.z - 0.08), COLD, 0.1, 1.2)  # lit interior
	for y: float in [0.1, 0.32, 0.54, 0.76]:
		_goods_row(body, Vector3(-size.x * 0.5 + 0.07, y, 0), Vector2(0.08, size.z - 0.12), GOODS)
	_part(body, Vector3(0.0, size.y + 0.05, 0), Vector3(size.x, 0.1, size.z), Color(0.3, 0.55, 0.85))  # header band
	_practical(body, Vector3(-size.x * 0.5 - 0.15, size.y * 0.6, 0), COLD, 0.9, 1.4)


func _checkout(c: Vector3) -> void:
	var size := Vector3(0.4, 0.36, 1.0)
	var body := _unit("Checkout", c, size, Color(0.86, 0.86, 0.9), false)
	_part(body, Vector3(0, size.y * 0.5, 0), size, Color(0.86, 0.86, 0.9))
	_part(body, Vector3(0, size.y + 0.006, 0.12), Vector3(size.x - 0.06, 0.012, size.z * 0.7), Color(0.16, 0.16, 0.18), 0.8)  # belt
	_part(body, Vector3(0, size.y + 0.06, -size.z * 0.5 + 0.1), Vector3(0.18, 0.12, 0.14), Color(0.3, 0.32, 0.36))   # till
	_part(body, Vector3(0, size.y + 0.13, -size.z * 0.5 + 0.08), Vector3(0.14, 0.08, 0.02), Color(0.4, 0.9, 0.6), 0.2, 0.8)  # screen
	_goods_on(Vector3(0, size.y + 0.012, 0.2), Vector2(0.24, 0.4), 0.04, GOODS, 5, body)


## The green exit sign over the front door: glows, and lights the doorway a little.
func _exit_sign(at: Vector3) -> void:
	var root := Node3D.new()
	root.name = "ExitSign"
	root.position = at
	add_child(root)
	for sx: float in [-1.0, 1.0]:
		_part(root, Vector3(sx * 0.95, 0.3, 0), Vector3(0.04, 0.6, 0.04), METAL)
	_part(root, Vector3(0, 0.62, 0), Vector3(1.94, 0.04, 0.04), METAL)
	_part(root, Vector3(0, 0.74, 0), Vector3(0.5, 0.2, 0.05), Color(0.25, 1.0, 0.45), 0.2, 2.5)
	var lbl := Label3D.new()
	lbl.text = "SAÍDA"
	lbl.font_size = 64
	lbl.pixel_size = 0.0016
	lbl.modulate = Color(0.95, 1.0, 0.95)
	lbl.outline_size = 0
	lbl.position = Vector3(0, 0.74, -0.028)
	lbl.rotation.y = PI  # read from inside the shop
	root.add_child(lbl)
	_practical(root, Vector3(0, 0.6, -0.25), Color(0.3, 1.0, 0.5), 0.6, 1.2)


## A small light that belongs to the fixture: the dark variant keeps it on (group practical_lights).
func _practical(parent: Node3D, at: Vector3, c: Color, energy: float, range_m: float) -> void:
	var l := OmniLight3D.new()
	l.add_to_group(&"practical_lights")
	l.light_color = c
	l.light_energy = energy
	l.light_indirect_energy = 0.5
	l.omni_range = range_m
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	l.position = at
	parent.add_child(l)


## Daytime fluorescent tubes over the aisles (not practical: the dark variant turns them off).
func _ceiling_lights() -> void:
	for x: float in [-3.8, -0.8, 4.0]:
		for z: float in [-2.5, 0.5, 3.2]:
			var l := OmniLight3D.new()
			l.name = "CeilingLight"
			l.light_color = Color(1.0, 0.97, 0.9)
			l.light_energy = 0.55
			l.omni_range = 3.2
			l.omni_attenuation = 1.0
			l.position = Vector3(x, 1.6, z)
			add_child(l)


## One shelf's goods: a MultiMesh of small boxes side by side along the longer axis (no collision).
func _goods_row(parent: Node3D, at: Vector3, area: Vector2, colors: Array, along_x := false) -> void:
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var run := area.x if along_x else area.y
	var t := -run * 0.5
	while t < run * 0.5 - 0.03:
		var w := _rng.randf_range(0.035, 0.07)
		var h := _rng.randf_range(0.05, 0.13)
		var d := (area.y if along_x else area.x) * _rng.randf_range(0.7, 0.95)
		var size := Vector3(w, h, d) if along_x else Vector3(d, h, w)
		var off := Vector3(t + w * 0.5, h * 0.5, 0) if along_x else Vector3(0, h * 0.5, t + w * 0.5)
		xf.append(Transform3D(Basis.from_scale(size), at + off))
		cols.append(colors[_rng.randi() % colors.size()])
		t += w + 0.006
	_multi(parent, xf, cols)


## Goods heaped on a flat area (bins, cases): `n` boxes at random.
func _goods_on(at: Vector3, area: Vector2, h: float, colors: Array, n: int, parent: Node3D = null) -> void:
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	for i in n:
		var s := Vector3(_rng.randf_range(0.04, 0.08), h * _rng.randf_range(0.7, 1.4), _rng.randf_range(0.04, 0.08))
		var p := at + Vector3(_rng.randf_range(-0.5, 0.5) * (area.x - s.x), s.y * 0.5, _rng.randf_range(-0.5, 0.5) * (area.y - s.z))
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(s), p))
		cols.append(colors[_rng.randi() % colors.size()])
	_multi(parent if parent else self, xf, cols)


func _multi(parent: Node3D, xf: Array[Transform3D], cols: Array[Color]) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.55
	mi.material_override = m
	parent.add_child(mi)
