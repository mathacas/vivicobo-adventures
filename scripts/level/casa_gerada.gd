class_name CasaGeradaLevel
extends HouseLevel
## "Casa gerada": a house for the Serviços mode, built by HouseGen from a contract (planos/casas_procedurais.md).
## Same builder as the hand-made houses (HouseLevel): HouseGen writes the data, this copies it into the
## level's vars before building, then adds the Blender furniture, the code-built pieces (coffee table,
## pouf, the chest with its cushion ramp) and the dirt on top of the chest.
## Which house:
##   1. CasaGeradaLevel.pending_contract (the contract terminal sets it before changing scene), else
##   2. the command line `-- seed=<house> [cliente=<contract seed>] [eventos=bebe,pet,refazer:sala]`, else
##   3. the house_seed export, else 4. the contract of the day. The house seed is the plan, the client seed
##   the family living there (HouseGen.build).
## Wall and trim colours per style: _mat swaps the builder's WALL / TRIM for the style's.

const FURN_SCALE := 0.8  ## = HouseGen.FURN_S

## The contract to build next (a ContractCatalog dictionary); consumed on load.
static var pending_contract: Dictionary = {}

@export var house_seed := 0

var contract: Dictionary = {}
var data: Dictionary = {}


func _ready() -> void:
	_generate()
	super()
	_add_top_dirt()
	if not data.get("pet", {}).is_empty():
		PetMess.attach(self, data.pet)  # hair / tufts / paw prints from the contract (pelo, pegadas)


func _generate() -> void:
	if not pending_contract.is_empty():
		contract = pending_contract
		pending_contract = {}
	else:
		var s := house_seed
		var client := 0
		var events: Array = []
		for a in OS.get_cmdline_user_args():
			if a.begins_with("seed="):
				s = int(a.substr(5))
			elif a.begins_with("cliente="):
				client = int(a.substr(8))
			elif a.begins_with("eventos="):  # e.g. eventos=bebe,pet,refazer:sala
				for e: String in a.substr(8).split(",", false):
					var kv := e.split(":")
					events.append({"kind": kv[0], "room": kv[1] if kv.size() > 1 else "sala"})
		if s == 0:
			s = absi(Time.get_date_string_from_system().hash()) % 1000000 + 1  # the contract of the day
		# the house (plan) seed and the client (contract) seed: the same plan with another family
		contract = ContractCatalog.generate(client if client != 0 else s, {"size": "P"})
		contract.house_seed = s
		contract.events = events
	data = HouseGen.build(contract)
	if data.is_empty():
		return  # keeps the test house's data: never an empty level
	house_w = data.house_w
	house_d = data.house_d
	yard_d = data.yard_d
	rooms = data.rooms
	partitions = data.partitions
	props = data.props
	puddles = data.puddles
	back_windows = data.back_windows
	window_style = data.get("window_style", {})
	left_windows = data.left_windows
	toy_spots = data.toy_spots
	rugs = data.rugs
	stuck_spots = data.stuck_spots
	dock_pos = data.dock_pos
	prop_scale = HouseGen.PROP_SCALE


## The style's wall and trim colours (the builder asks for TestRoom.WALL / TRIM).
func _mat(c: Color, rough: float) -> StandardMaterial3D:
	return super(_style_color(c), rough)


func _style_color(c: Color) -> Color:
	if data.is_empty():
		return c
	if c.is_equal_approx(WALL):
		return data.wall
	if c.is_equal_approx(TRIM):
		return data.trim
	return c


## The dock pad (DockPad), turned by HouseGen._dock (its back to the nearest wall).
func _water_station(pos: Vector3) -> Node3D:
	var st := super(pos)
	st.rotation.y = deg_to_rad(data.get("dock_yaw", 0.0))
	DockPad.attach(st)  # the new base (a flat pad, no collision): HouseGen puts it out in the room, not on a wall
	return st


func _spawn_player(station: Node3D) -> void:
	super(station)
	if data.has("start"):
		robot.position = data.start


func _build_house_toys() -> void:
	super()  # toy blocks at toy_spots
	if data.is_empty():
		return
	for f: Dictionary in data.furniture:
		var body := _furn(f.id, f.pos, f.yaw, Furniture.shapes(StringName(f.id)) if f.id in ["sofa_1", "sofa_2", "sofa_3", "sofa_l", "cama_solteiro", "cama_casal", "beliche"] else _box_shapes(f.id))
		var pal: StringName = f.pal if f.pal != &"" else data.palette
		var va: Dictionary = f.get("variant", {})
		var colors: Dictionary = Furniture.palette(pal).duplicate()
		if pal == data.palette:  # kid rooms keep their own colours
			colors.merge(va.get("color", {}), true)
		if va.get("finish", "") == "madeira_escura":
			for role: StringName in [&"madeira", &"pes"]:
				if colors.has(role):
					colors[role] = (colors[role] as Color).darkened(0.45)
		Furniture.apply_palette(body, colors)
		_apply_variant(body, va)
		if f.get("tv", false) and String(f.id).begins_with("rack_"):
			_add_tv(body, va)
		if f.get("lamp", false):
			_lamp(f.pos)
	var pal := Furniture.palette(data.palette)
	for b: Dictionary in data.boxes:
		var n0 := get_child_count()
		match b.id:  # "acesso" (the ramp's free foot) builds nothing
			"mesinha":
				_coffee_table(Vector2(b.pos.x, b.pos.z), b.yaw)
			"puff":
				_box_piece(b.pos, b.yaw, Vector3(0.36, 0.22, 0.36), pal.get(&"estofado", Color(0.9, 0.6, 0.5)), 0.85)
			"caminha":
				_box_piece(b.pos, b.yaw, Vector3(0.5, 0.1, 0.4), Color(0.62, 0.44, 0.36), 0.95)
			"bau":
				_box_piece(b.pos, b.yaw, Vector3(0.8, 0.14, 0.55), pal.get(&"madeira", Color(0.8, 0.6, 0.45)), 0.6)
			"berco":
				_box_piece(b.pos, b.yaw, Vector3(0.8, 0.45, 0.48), Color(0.96, 0.93, 0.86), 0.7)
			"escrivaninha":
				_box_piece(b.pos, b.yaw, Vector3(0.8, 0.38, 0.44), pal.get(&"madeira", Color(0.8, 0.6, 0.45)), 0.6)
			"banqueta":
				_box_piece(b.pos, b.yaw, Vector3(0.3, 0.45, 0.3), pal.get(&"madeira", Color(0.8, 0.6, 0.45)), 0.6)
			"mesa_lateral":
				_box_piece(b.pos, b.yaw, Vector3(0.36, 0.4, 0.36), pal.get(&"madeira", Color(0.8, 0.6, 0.45)), 0.6)
			"estante":
				_box_piece(b.pos, b.yaw, Vector3(0.8, 1.2, 0.3), pal.get(&"madeira", Color(0.8, 0.6, 0.45)), 0.6)
			"guarda_roupa":
				_box_piece(b.pos, b.yaw, Vector3(1.0, 1.6, 0.56), pal.get(&"madeira", Color(0.8, 0.6, 0.45)), 0.6)
			"rampa":
				_ramp(b.pos, b.yaw, pal.get(&"almofada", Color(0.95, 0.8, 0.6)))
		for k in range(n0, get_child_count()):
			get_child(k).set_meta(&"id", "box:" + String(b.id))  # (house_gen_check names the piece)
	# blockout pieces (no model yet) say what they are (human: an unknown yellow block in the bathroom)
	for b: Dictionary in data.boxes:
		if BLOCKOUT_NAMES.has(b.id):
			var name_pt: String = BLOCKOUT_NAMES[b.id]
			if b.id == "caminha":
				name_pt = "Caminha do gato" if data.get("pet", {}).get("pet", &"") == &"gato" else "Caminha do cachorro"
			_blockout_label(b.pos, BLOCKOUT_H[b.id], name_pt)
	for i in toy_spots.size():  # HouseLevel builds the toy blocks 0.25 + 0.12 i tall
		_blockout_label(toy_spots[i], 0.25 + 0.12 * i, "Brinquedo")
	for ap: Dictionary in data.get("appliances", []):
		_appliance(ap)
	for spec: Dictionary in data.get("contract_rugs", []):  # the rug collector's rugs (HouseGen._workshop: the mosaic)
		var rug := Rug.make(spec)
		rug.position = spec.pos
		rug.rotation.y = deg_to_rad(float(spec.yaw))
		add_child(rug)
	for p: Array in data.get("shop_props", []):  # the workshop's prop hooks (HouseGen._workshop): Blender models go here
		var mk := Marker3D.new()
		mk.name = p[0]
		mk.position = p[1]
		mk.rotation.y = deg_to_rad(float(p[2]))
		add_child(mk)
	_entry_door()
	_room_fill_lights()



## The entry (HouseGen._entry_out): a closed door flush on the outer wall's inner face with its frame and
## knob, a doormat before it (visual only: the robot rolls over it) and a warm ceiling light over it, so
## the start by the dock is never in the dark (human: the spawn corner was very dark).
const ENTRY_DOOR := Vector3(0.8, 1.95, 0.04)  # width, height, thickness
func _entry_door() -> void:
	var en: Dictionary = data.get("entry", {})
	if en.is_empty():
		return
	var at: Vector3 = en.pos
	var basis := Basis(Vector3.UP, deg_to_rad(float(en.yaw)))
	var into: Vector3 = basis * Vector3(0, 0, 1)
	var pal := Furniture.palette(data.palette)
	var wood: Color = pal.get(&"madeira", Color(0.72, 0.5, 0.34))
	if en.get("wall", false):
		var root := Node3D.new()
		root.name = "Entrada"
		root.position = at
		root.basis = basis
		add_child(root)
		var panel := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = ENTRY_DOOR
		panel.mesh = pm
		panel.material_override = _mat(wood.darkened(0.1), 0.55)
		panel.position = Vector3(0, ENTRY_DOOR.y * 0.5, ENTRY_DOOR.z * 0.5)
		root.add_child(panel)
		var trim: Color = data.get("trim", TestRoom.TRIM)
		for side: float in [-1.0, 1.0]:  # jambs and the head
			var j := MeshInstance3D.new()
			var jm := BoxMesh.new()
			jm.size = Vector3(0.06, ENTRY_DOOR.y + 0.06, 0.03)
			j.mesh = jm
			j.material_override = _mat(trim, 0.5)
			j.position = Vector3(side * (ENTRY_DOOR.x * 0.5 + 0.03), (ENTRY_DOOR.y + 0.06) * 0.5, ENTRY_DOOR.z + 0.015)
			root.add_child(j)
		var head := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(ENTRY_DOOR.x + 0.12, 0.06, 0.03)
		head.mesh = hm
		head.material_override = _mat(trim, 0.5)
		head.position = Vector3(0, ENTRY_DOOR.y + 0.03, ENTRY_DOOR.z + 0.015)
		root.add_child(head)
		var knob := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.035
		km.height = 0.07
		knob.mesh = km
		knob.material_override = _mat(Color(0.86, 0.72, 0.4), 0.3)
		knob.position = Vector3(ENTRY_DOOR.x * 0.5 - 0.1, 0.95, ENTRY_DOOR.z + 0.037)
		root.add_child(knob)
	# the doormat (capacho): coir brown, a darker border
	var mat := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.7, 0.008, 0.42)
	mat.mesh = mm
	mat.material_override = _mat(Color(0.55, 0.38, 0.22), 0.95)
	mat.basis = basis
	mat.position = at + into * (0.06 + 0.21 + 0.02) + Vector3(0, 0.004, 0)
	mat.name = "Capacho"
	add_child(mat)
	var lamp := OmniLight3D.new()
	lamp.add_to_group(&"practical_lights")
	lamp.light_color = Color(1.0, 0.86, 0.66)
	lamp.light_energy = 1.6
	lamp.omni_range = 3.2
	lamp.omni_attenuation = 1.1
	lamp.shadow_enabled = false
	lamp.position = at + into * 0.8 + Vector3(0, 1.9, 0)
	add_child(lamp)


## A soft ceiling fill in every room without a window of its own (human: every room some light).
func _room_fill_lights() -> void:
	var W: float = house_w
	var D: float = house_d
	for row: Array in rooms:
		var r: Rect2 = row[2]
		if r.position.y >= D * 0.5 - 0.01:
			continue  # the yard: open sky
		var lit := false
		if absf(r.position.y + D * 0.5) < 0.01:
			for x: float in back_windows:
				lit = lit or (x > r.position.x and x < r.end.x)
		if absf(r.position.x + W * 0.5) < 0.01:
			for z: float in left_windows:
				lit = lit or (z > r.position.y and z < r.end.y)
		if lit:
			continue
		var l := OmniLight3D.new()
		l.add_to_group(&"practical_lights")
		l.light_color = Color(1.0, 0.9, 0.76)
		l.light_energy = 0.9
		l.omni_range = maxf(r.size.x, r.size.y) * 0.9
		l.omni_attenuation = 1.0
		l.shadow_enabled = false
		l.position = Vector3(r.get_center().x, 2.0, r.get_center().y)
		add_child(l)

const BLOCKOUT_NAMES := {"mesinha": "Mesinha", "puff": "Pufe", "caminha": "Caminha", "bau": "Baú", "rampa": "Almofada caída", "berco": "Berço", "escrivaninha": "Escrivaninha",
	"banqueta": "Banqueta", "mesa_lateral": "Mesa lateral", "estante": "Estante", "guarda_roupa": "Guarda-roupa"}
const BLOCKOUT_H := {"mesinha": 0.2, "puff": 0.22, "caminha": 0.1, "bau": 0.14, "rampa": 0.14, "berco": 0.45, "escrivaninha": 0.38,
	"banqueta": 0.45, "mesa_lateral": 0.4, "estante": 1.2, "guarda_roupa": 1.6}


## A small floating pt-BR name over a blockout piece; group "blockout_label" (hide them all at once
## when the pieces get models).
func _blockout_label(at: Vector3, top: float, text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 40
	l.pixel_size = 0.0016  # smaller (human)
	l.outline_size = 10
	l.modulate = Color(1, 1, 1)
	l.outline_modulate = Color(0.16, 0.1, 0.24)
	l.position = at + Vector3(0, top + 0.14, 0)
	l.add_to_group(&"blockout_label")
	add_child(l)


## A piece's finish and shape (HouseGen.VARIANTS): leather = the upholstery with a soft sheen; the TV
## small / medium / large scales the rack's TV parts (TV*) from its stand. Others: data only for now.
const TV_SCALE := {"tv_pequena": 0.75, "tv_media": 1.0, "tv_grande": 1.3}



## The TV on a rack (blender-robo's tv_<model>.glb, origin at its bottom centre, screen to -X like the
## rack's front): on the rack's TVMount, scaled by tv_size about it, its body tinted (Furn_tv; the screen
## never), and pulled forward if its back would pass the rack's back (the deep CRT).
const TV_COLOR := {"verde": Color(0.6, 0.84, 0.8), "carvao": Color(0.22, 0.22, 0.25)}
const TV_MOUNT := {"rack_portas_puxador": Vector3(0.03, 0.42, 0), "rack_portas_correr": Vector3(0.03, 0.42, 0),
	"rack_baixo": Vector3(0.03, 0.27, 0), "rack_estreito": Vector3(0.03, 0.5, 0)}


func _add_tv(body: StaticBody3D, va: Dictionary) -> void:
	var model := body.get_child(0) as Node3D  # the rack (scaled FURN_SCALE)
	var rack_id := String(body.name).trim_prefix("Furniture_")
	var mount := model.find_child("TVMount", true, false) as Node3D
	var at: Vector3 = mount.position if mount else TV_MOUNT.get(rack_id, Vector3(0.03, 0.42, 0))
	var path := FURNITURE + "tv_%s.glb" % va.get("tv_model", "monitor")
	if not ResourceLoader.exists(path):
		return
	var tv := (load(path) as PackedScene).instantiate() as Node3D
	tv.name = "TV"
	var s: float = TV_SCALE.get(va.get("tv_size", ""), 1.0)
	tv.scale = Vector3.ONE * s
	model.add_child(tv)
	var rack_back := -INF
	var tv_back := -INF
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = m.transform * m.get_aabb()
		if m.get_parent() == model or not tv.is_ancestor_of(m):
			rack_back = maxf(rack_back, a.end.x)
		else:
			var ta: AABB = (tv.transform * m.transform) * m.get_aabb()
			tv_back = maxf(tv_back, ta.end.x)
	tv.position = at
	if tv_back + at.x > rack_back - 0.005:
		tv.position.x -= tv_back + at.x - rack_back + 0.005
	var c: Color = TV_COLOR.get(va.get("tv_color", "verde"), TV_COLOR["verde"])
	for m: MeshInstance3D in tv.find_children("*", "MeshInstance3D", true, false):
		for si in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(si) as BaseMaterial3D
			if src == null:
				continue
			var n := src.resource_name.get_slice(".", 0)
			if n == "Furn_screen":
				continue
			var mat := _tint_mat(c if n == "Furn_tv" else src.albedo_color, src.roughness)
			m.set_surface_override_material(si, mat)

func _apply_variant(body: Node3D, va: Dictionary) -> void:
	var leather: bool = va.get("finish", "") == "couro"
	var tv: float = TV_SCALE.get(va.get("tv_size", ""), 1.0)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.mesh.get_surface_count() == 0:
			continue
		var src := m.mesh.surface_get_material(0)
		var mat_name := src.resource_name.get_slice(".", 0) if src else ""
		if leather and Furniture.ROLES.get(mat_name, &"") in [&"estofado", &"almofada"] and m.material_override is ShaderMaterial:
			var sm := m.material_override as ShaderMaterial
			sm.set_shader_parameter(&"roughness", 0.32)
			sm.set_shader_parameter(&"clearcoat", 0.35)
			sm.set_shader_parameter(&"specular", 0.25)
		if tv != 1.0 and String(m.name).begins_with("TV"):
			var base := Vector3(m.position.x, 0.42, m.position.z)  # the TV stand's top, in the model
			m.position = base + (m.position - base) * tv
			m.scale *= tv


## Collision boxes of the plain pieces (nightstand, rack, moving boxes) in piece units, from their footprint.
func _box_shapes(id: String) -> Array:
	var p: Dictionary = HouseGen.PIECES["furn:" + id]
	var r: Array = p.r
	var s := 1.0 / FURN_SCALE
	var size := Vector3(r[2] - r[0], p.h, r[3] - r[1]) * s
	return [[size, Vector3((r[0] + r[2]) * 0.5 * s, size.y * 0.5, (r[1] + r[3]) * 0.5 * s)]]


func _furn(id: String, pos: Vector3, yaw: float, shapes: Array) -> StaticBody3D:
	var scaled: Array = []
	for s: Array in shapes:
		scaled.append([(s[0] as Vector3) * FURN_SCALE, (s[1] as Vector3) * FURN_SCALE])
	var body := _furniture(id, pos, yaw, scaled)
	(body.get_child(0) as Node3D).scale = Vector3.ONE * FURN_SCALE
	return body


## A lamp on a nightstand, with its warm bulb (like Fase 1's).
func _lamp(at: Vector3) -> void:
	var lamp := (load(FURNITURE + "abajur.glb") as PackedScene).instantiate() as Node3D
	lamp.position = at + Vector3(0, 0.288, 0)
	lamp.scale = Vector3.ONE * FURN_SCALE
	add_child(lamp)
	for m: GeometryInstance3D in lamp.find_children("*", "GeometryInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb := OmniLight3D.new()
	bulb.add_to_group(&"practical_lights")
	bulb.light_color = Color(1.0, 0.72, 0.42)
	bulb.light_energy = 1.2
	bulb.omni_range = 1.2
	bulb.omni_attenuation = 1.2
	bulb.shadow_enabled = false
	bulb.position = lamp.position + Vector3(0, 0.17, 0)
	add_child(bulb)


func _tint_mat(c: Color, rough: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/prop_pbr_detail.gdshader")
	m.set_shader_parameter(&"tint", c)
	m.set_shader_parameter(&"use_detail", false)
	m.set_shader_parameter(&"roughness", rough)
	m.set_shader_parameter(&"specular", 0.0)
	return m


## A solid soft block (pouf, chest), turned by yaw, standing on the floor. Group xray.
func _box_piece(pos: Vector3, yaw: float, size: Vector3, c: Color, rough: float) -> StaticBody3D:
	var b := _block(pos + Vector3(0, size.y * 0.5, 0), size, _tint_mat(c, rough))
	b.rotation.y = deg_to_rad(yaw)
	b.add_to_group(&"xray")
	return b


## A low coffee table on four legs (the robot drives under its top), long side along the sofa.
func _coffee_table(c: Vector2, yaw: float) -> void:
	var root := Node3D.new()
	root.name = "Mesinha"
	root.position = Vector3(c.x, 0, c.y)
	root.rotation.y = deg_to_rad(yaw)
	add_child(root)
	var wood := Color(0.86, 0.68, 0.5)
	var h := 0.2
	var size := Vector2(0.7, 0.44)
	var top := _block(Vector3(0, h - 0.0175, 0), Vector3(size.x, 0.035, size.y), _tint_mat(wood, 0.55))
	top.reparent(root, false)
	top.add_to_group(&"xray")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var leg := _block(Vector3(sx * (size.x * 0.5 - 0.04), (h - 0.035) * 0.5, sz * (size.y * 0.5 - 0.04)), Vector3(0.04, h - 0.035, 0.04), _tint_mat(wood.darkened(0.12), 0.6))
			leg.reparent(root, false)


## The cushion fallen against the chest: a wedge the robot climbs (13 degrees), high end on the chest.
func _ramp(pos: Vector3, yaw: float, c: Color) -> void:
	var h: float = HouseGen.PIECES["box:bau"].h
	var body := StaticBody3D.new()
	body.name = "Rampa"
	body.position = pos
	body.rotation.y = deg_to_rad(yaw)
	var pm := PrismMesh.new()
	pm.left_to_right = 0.0  # the apex (high end) at local -X, toward the chest
	pm.size = Vector3(0.6, h, 0.45)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position.y = h * 0.5
	mi.material_override = _tint_mat(c, 0.9)
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var pts := PackedVector3Array()
	# the toe runs on under the floor (to y = -SINK): the slope meets the floor as a smooth line, no edge
	# for the robot's rim to catch (a sharp toe gave a sideways contact normal: it could not climb)
	const SINK := 0.04
	var run := SINK * 0.6 / h
	for z: float in [-0.225, 0.225]:
		pts.append_array([Vector3(-0.3, -SINK, z), Vector3(0.3 + run, -SINK, z), Vector3(-0.3, h, z)])
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


## The dirt on top of the chest (crumbs): its own little floor patch, added after the unreachable-dirt pass
## (that pass maps the floor only, and would clear it: from the floor the chest top is "blocked").
func _add_top_dirt() -> void:
	var top: Dictionary = data.get("top", {})
	if top.is_empty():
		return
	for i in 4:
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	var r: Rect2 = top.rect
	var patch := FloorPatch.new()
	patch.name = "Floor_top_bau"
	patch.material_id = "WoodFloor051"
	patch.display_name = "Em cima do baú"
	patch.area = "Casa"
	patch.tile_m = 1.0
	patch.porosity = 0.5
	patch.size = r.size - Vector2(0.04, 0.04)
	patch.stain_count = 1
	patch.dirt_seed = 77
	patch.position = Vector3(r.get_center().x, float(top.y) + 0.003, r.get_center().y)
	add_child(patch)


## The compact kitchen pieces (HouseGen "eletro:", blender-robo 18/12): furniture/<id>.glb in Tiny Treats
## units (the kitchen prop scale), origin on the floor, back -Z, blocking like a Tiny Treats prop. The body
## (Furn_eletro) takes the variant's colour, the top (Furn_eletro_tampo) a lighter one; metal, grate and
## screen keep their own.
const ELETRO_COLOR := {"creme": Color(0.96, 0.9, 0.76), "menta": Color(0.66, 0.86, 0.78), "coral": Color(0.94, 0.56, 0.5), "inox": Color(0.78, 0.8, 0.82)}
func _appliance(ap: Dictionary) -> void:
	var path := FURNITURE + String(ap.id) + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("CasaGerada: missing " + path)
		return
	var n := (load(path) as PackedScene).instantiate() as Node3D
	n.name = "Eletro_" + String(ap.id)
	n.position = ap.pos
	n.rotation_degrees.y = float(ap.yaw)
	n.scale = Vector3.ONE * TT_SCALE * HouseGen.PROP_SCALE  # 0.4, like the Tiny Treats kitchen
	n.set_meta(&"id", "eletro:" + String(ap.id))
	add_child(n)
	var c: Color = ELETRO_COLOR.get(String(ap.get("variant", {}).get("finish", "creme")), ELETRO_COLOR["creme"])
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for si in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(si) as BaseMaterial3D
			if src == null:
				continue
			match src.resource_name.get_slice(".", 0):
				"Furn_eletro":
					m.set_surface_override_material(si, _tint_mat(c, 0.45))
				"Furn_eletro_tampo":
					m.set_surface_override_material(si, _tint_mat(c.lightened(0.35), 0.4))
		m.create_trimesh_collision()
		for sb: Node in m.get_children():
			if sb is StaticBody3D:
				sb.add_to_group(&"xray")
