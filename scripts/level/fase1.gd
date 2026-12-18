class_name Fase1Level
extends HouseLevel
## Fase 1: the first real level, a small cozy house to play-test. Same builder as the test house
## (HouseLevel), only the data changes. Map (x right, z towards the camera / the front):
##
##   z=-4 +-----------+---+----------+-------------+   tall walls with windows at -Z and -X
##        |  Cozinha  | C | Banheiro |   Quarto    |
##   -0.5 +---- ------+ o +--- ------+---- --------+ -0.6
##        |           | r    Corredor (hub)        |
##        |   Sala    | r +---- -------------------+  0.6
##        |  (caked)  | e |  Garagem: oleo | tinta  |
##    z=4 +-----------+ D +--------          ------+
##        |     Jardim (grama alta)  |   Calcada   |
##    z=7 +--------------------------+-------------+
##
## Doors are 0.9 m (the robot is 0.34 m). The dock sits in the kitchen, by the hallway door.
## Furniture is 20% smaller than the test house's (prop_scale, human); the bathroom sink 40%.

## Furniture palette of this house (Furniture.PALETTES).
const PALETTE := &"pessego"

const F1_ROOMS := [
	["azulejo_xadrez", "Cozinha", Rect2(-5.5, -4, 4, 3.5), 2.0, 1.0, 0.1, {}],
	["herringbone_parquet", "Sala", Rect2(-5.5, -0.5, 4, 4.5), 1.2, 1.0, 0.55, {"caked": true}],
	["WoodFloor051", "Corredor", Rect2(-1.5, -4, 1.5, 8), 1.5, 1.0, 0.55, {}],
	["WoodFloor051", "", Rect2(0, -0.6, 5.5, 1.2), 1.5, 1.0, 0.55, {}],  # the hub branch, same room
	["azulejo_branco", "Banheiro", Rect2(0, -4, 2.5, 3.4), 1.0, 1.0, 0.1, {"puddles": true}],
	["WoodFloor064", "Quarto", Rect2(2.5, -4, 3, 3.4), 1.5, 1.0, 0.5, {}],
	["Concrete034", "Garagem", Rect2(0, 0.6, 2.75, 3.4), 2.0, 1.0, 0.85, {"oil": true, "tires": true}],
	["Concrete034", "", Rect2(2.75, 0.6, 2.75, 3.4), 2.0, 1.0, 0.85, {"dry_paint": Color(0.3, 0.55, 0.95), "tires": true}],
	# outside, in front of the house
	["Grass004", "Jardim", Rect2(-5.5, 4, 5.5, 3), 1.2, 1.0, 0.6, {"grass": true}],
	["PavingStones138", "Calçada", Rect2(0, 4, 5.5, 3), 1.5, 0.9, 0.7, {}],
]

const F1_PUDDLES := [Vector3(0.6, -2.7, 0.22), Vector3(1.15, -1.3, 0.24), Vector3(2.15, -2.0, 0.2)]

## [from, to, door centres along it]
const F1_PARTITIONS := [
	[Vector2(-5.5, -0.5), Vector2(-1.5, -0.5), [-2.6]],          # kitchen | living room
	[Vector2(-1.5, -4), Vector2(-1.5, -0.5), [-2.0]],            # kitchen | hallway
	[Vector2(-1.5, -0.5), Vector2(-1.5, 4), [0.5]],              # living room | hallway
	[Vector2(0, -4), Vector2(0, -0.6), []],                      # hallway | bathroom
	[Vector2(0, 0.6), Vector2(0, 4), []],                        # hallway | garage
	[Vector2(0, -0.6), Vector2(2.5, -0.6), [1.25]],              # hub | bathroom
	[Vector2(2.5, -0.6), Vector2(5.5, -0.6), [3.6]],             # hub | bedroom
	[Vector2(2.5, -4), Vector2(2.5, -0.6), []],                  # bathroom | bedroom
	[Vector2(0, 0.6), Vector2(5.5, 0.6), [0.9]],                 # hub | garage
	# front wall: front door (hallway) and the wide garage door onto the driveway
	[Vector2(-5.5, 4), Vector2(5.5, 4), [-0.75, 2.2, 3.1, 4.0]],
	[Vector2(-5.5, 4), Vector2(-5.5, 7), []],                    # yard edges (low)
	[Vector2(-5.5, 7), Vector2(5.5, 7), []],
]

## [path, position, yaw (deg), (extra scale)]. Sizes below are at the level's scale (0.4: TT_SCALE x prop_scale).
## Floor props flush against walls or with a robot-wide gap (>= 0.36 m).
const F1_PROPS := [
	# kitchen: fridge in the corner, one counter run along the back wall (1.1 m free to the hallway wall,
	# window over the sink); the dock stands on the hallway wall by the living-room corner
	["kitchen/fridge", Vector3(-5.1, 0, -3.8), 0.0],
	["kitchen/countertop_sink", Vector3(-4.28, 0, -3.7), 0.0],
	["kitchen/stove", Vector3(-3.48, 0, -3.7), 0.0],
	["kitchen/countertop_single", Vector3(-2.88, 0, -3.7), 0.0],
	["kitchen/extractor_hood", Vector3(-3.48, 1.0, -4.0), 0.0],
	["kitchen/dishrack_plates", Vector3(-4.08, 0.4, -3.8), 0.0],
	["kitchen/pan", Vector3(-3.56, 0.52, -3.68), 30.0],
	["kitchen/kettle", Vector3(-2.88, 0.4, -3.76), 20.0],
	["bathroom/plant", Vector3(-5.335, 0, -0.725), 20.0],
	# living room: L sofa on the left wall, low coffee table on a round rug, the TV rack facing the sofa
	# (blocks, built in _build_house_toys); dining corner at the front: table and two chairs
	["bathroom/plant", Vector3(-5.335, 0, -0.275), 0.0],
	["bathroom/plant", Vector3(-5.335, 0, 3.775), 30.0],
	["kitchen/mug_yellow", Vector3(-3.6, 0.205, 1.8), 0.0],
	["kitchen/table_A", Vector3(-2.75, 0, 3.1), 0.0],
	["kitchen/chair", Vector3(-3.2, 0, 3.1), 90.0],
	["kitchen/chair", Vector3(-2.3, 0, 3.1), -90.0],
	["kitchen/mug_red", Vector3(-2.85, 0.4, 3.05), 0.0],
	["kitchen/mug_blue", Vector3(-2.6, 0.4, 3.17), 0.0],
	# hallway
	["bathroom/plant", Vector3(-0.225, 0, -3.835), 0.0],
	["bathroom/towel_blue", Vector3(-0.75, 0, -1.6), 0.0],  # a towel dropped on the way to the bath
	# bathroom: bath in the back-right corner, toilet next to it (39 cm each side), a small sink on the hallway wall
	["bathroom/bath", Vector3(1.84, 0, -3.6), 90.0],
	["bathroom/toilet", Vector3(0.65, 0, -3.956), 0.0],
	["bathroom/wall_shelf", Vector3(0.65, 1.1, -4.0), 0.0],
	["bathroom/cabinet_bathroom", Vector3(0.255, 0, -1.75), 90.0, 0.75],
	["bathroom/ducky", Vector3(1.55, 0, -1.85), 35.0],
	["bathroom/bin", Vector3(1.9, 0, -1.2), 0.0],
	# bedroom: double bed in the back-right corner, plant in the other corner, slippers by the bed
	["bathroom/plant", Vector3(2.725, 0, -3.835), 0.0],
	["bathroom/candle", Vector3(4.22, 0.288, -3.82), 0.0],  # on the nightstand
	["bathroom/slippers", Vector3(4.05, 0, -2.2), -15.0],
	["bathroom/towel_pink", Vector3(3.2, 0, -1.4), 20.0],
	# garage: a bucket and paper rolls to push around
	["kitchen/pot", Vector3(1.6, 0, 2.6), 0.0],
	# three loose rolls, each its own body, pushed one at a time (human)
	["bathroom/toilet_roll", Vector3(3.52, 0, 3.0), 0.0],
	["bathroom/toilet_roll", Vector3(3.67, 0, 2.95), 30.0],
	["bathroom/toilet_roll", Vector3(3.6, 0, 3.14), 70.0],
	# garden: pots along the fence
	["bathroom/plant", Vector3(-5.335, 0, 6.775), 0.0],
	["bathroom/plant", Vector3(-3.2, 0, 6.775), 45.0],
]


func _init() -> void:
	house_w = 11.0  # x -5.5..5.5
	house_d = 8.0   # z -4..4
	yard_d = 3.0    # z 4..7
	rooms = F1_ROOMS
	partitions = F1_PARTITIONS
	props = F1_PROPS
	puddles = F1_PUDDLES
	back_windows = [-4.28, 1.84, 3.3]  # over the sink, the bath, the bedroom
	left_windows = [-2.25, 1.9]       # kitchen, living room (over the sofa)
	prop_scale = 0.8  # furniture 20% smaller (human)
	toy_spots = []  # no loose toy blocks here (human: "caixas sem explicação")
	# dock in the kitchen, its back flush on the hallway wall (face x = -1.56), its side flush on the
	# living-room wall; 47 cm to the hallway door, open floor in front of it
	dock_pos = Vector3(-1.94, 0.0, -0.82)
	rugs = [
		# living room: round rug under the coffee table, 45 cm off the chaise and 55 off the TV rack
		[Vector3(-3.6, 0, 1.9), Vector2(0.9, 0.9), true, 0.0, Color(0.85, 0.66, 0.4), Color(0.98, 0.93, 0.8), Color(0.55, 0.32, 0.22)],
		# hallway runner past the dropped towel, centred (45 cm free each side)
		[Vector3(-0.75, 0, -0.2), Vector2(0.48, 2.0), false, 0.0, Color(0.5, 0.62, 0.46), Color(0.96, 0.9, 0.74), Color(0.26, 0.36, 0.28)],
		# bath rug, flush on the bath front and the bedroom wall (a real rug: the robot cleans it)
		[Vector3(2.09, 0, -2.975), Vector2(0.7, 0.45), false, 0.0, Color(0.62, 0.82, 0.86), Color(0.96, 0.98, 0.98), Color(0.36, 0.6, 0.68)],
	]


## The block and Blender furniture: bed, nightstand and lamp, L sofa, coffee table, TV rack. All of it
## FURN_SCALE (20% smaller, human), positions measured at that scale.
const FURN_SCALE := 0.8


func _build_house_toys() -> void:
	super()
	var x1 := 5.5  # inner face of the right low wall
	var z0 := -4.0  # inner face of the back wall
	# modular furniture (Furniture.shapes), recoloured with the house palette at the end
	# double bed: flush in the back-right corner, head at the back wall (1.04 x 1.24). Raised: the robot
	# drives under it from the free side and the foot, where the dust collects
	_furn("cama_casal", Vector3(x1 - 0.52, 0, z0 + 0.62), 0.0, Furniture.shapes(&"cama_casal"))
	# nightstand flush to the back wall and the bed, a lit lamp on it (next to the candle)
	_furn("criado", Vector3(x1 - 1.2, 0, z0 + 0.152), 0.0, [[Vector3(0.4, 0.36, 0.38), Vector3(0, 0.18, 0)]])
	var lamp := (load(FURNITURE + "abajur.glb") as PackedScene).instantiate() as Node3D
	lamp.position = Vector3(x1 - 1.088, 0.288, z0 + 0.16)
	lamp.scale = Vector3.ONE * FURN_SCALE
	add_child(lamp)
	# a real warm bulb: small pool of light with soft shadows. Not a child of the scaled lamp (range and
	# shadow would scale); the shade does not cast, so the bulb lights past it. Group practical_lights:
	# in-world lamps a dark-level test may keep on.
	for m: GeometryInstance3D in lamp.find_children("*", "GeometryInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb := OmniLight3D.new()
	bulb.name = "LampBulb"
	bulb.add_to_group(&"practical_lights")
	bulb.light_color = Color(1.0, 0.72, 0.42)
	bulb.light_energy = 1.6
	bulb.light_indirect_energy = 0.6
	bulb.omni_range = 1.3
	bulb.omni_attenuation = 1.2
	bulb.light_size = 0.05  # soft (PCSS) shadow edges
	bulb.shadow_enabled = true
	bulb.shadow_blur = 1.5
	bulb.shadow_bias = 0.03
	bulb.position = lamp.position + Vector3(0, 0.17, 0)
	add_child(bulb)
	# L sofa, backrest flush on the left wall (x = -5.5) under the window, the chaise toward the room at the
	# kitchen end (to x -4.5, z 1.02..1.65)
	_furn("sofa_l", Vector3(-5.24, 0, 1.9), 0.0, Furniture.shapes(&"sofa_l"))
	# low coffee table on legs (the robot drives under it), on the round rug, centred on the sofa
	_coffee_table(Vector2(-3.6, 1.9), Vector2(0.44, 0.7), 0.2)
	# TV rack facing the sofa, centred on it, 2.4 m from the seat; 74 cm free behind it to the hallway wall
	_furn("rack", Vector3(-2.45, 0, 1.9), 0.0, [
		[Vector3(0.38, 0.42, 1.0), Vector3(0, 0.21, 0)], [Vector3(0.09, 0.45, 0.76), Vector3(0.05, 0.72, 0)]])
	# garage: a stack of tyres flush in the back-right corner (right wall x 5.5, hub wall face z 0.66)
	var tyres := TireStack.new()
	tyres.count = 2
	tyres.position = Vector3(5.5 - 0.25, 0, 0.66 + 0.25)
	add_child(tyres)
	# the house's own colours: warm peach upholstery, light wood
	for n: Node in get_children():
		if String(n.name).begins_with("Furniture_"):
			Furniture.apply_palette(n, Furniture.palette(PALETTE))


## _furniture at FURN_SCALE: the model and its collision boxes shrink together.
func _furn(id: String, pos: Vector3, yaw: float, shapes: Array) -> void:
	var scaled: Array = []
	for s: Array in shapes:
		scaled.append([(s[0] as Vector3) * FURN_SCALE, (s[1] as Vector3) * FURN_SCALE])
	var body := _furniture(id, pos, yaw, scaled)
	(body.get_child(0) as Node3D).scale = Vector3.ONE * FURN_SCALE


## A low wooden coffee table: top slab and four legs, the robot fits under the top.
func _coffee_table(c: Vector2, size: Vector2, h: float) -> void:
	var wood := Color(0.86, 0.68, 0.5)
	var top := 0.035
	_soft_box(Vector2(c.x - size.x * 0.5, c.x + size.x * 0.5), Vector2(c.y - size.y * 0.5, c.y + size.y * 0.5), h - top, h, wood, 0.55)
	var leg := 0.04
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var lx := c.x + sx * (size.x * 0.5 - leg)
			var lz := c.y + sz * (size.y * 0.5 - leg)
			_soft_box(Vector2(lx - leg * 0.5, lx + leg * 0.5), Vector2(lz - leg * 0.5, lz + leg * 0.5), 0.0, h - top, wood.darkened(0.12), 0.6)


## Where the rubber duck lands in the bath (on the tub's inner floor) when the bathroom is clean.
const DUCK_BATH := Vector3(1.72, 0.3, -3.62)


func _ready() -> void:
	super()
	for p: FloorPatch in get_tree().get_nodes_in_group(&"floor_patch"):
		if is_ancestor_of(p) and p.display_name == "Banheiro":
			p.completed.connect(func(_p: FloorPatch) -> void: _duck_to_bath(), CONNECT_ONE_SHOT)


## Bathroom done: the duck hops into the bath (human) and stays there. Disney: a crouch (anticipation),
## a stretched arc with a little spin, squash on landing, settle.
func _duck_to_bath() -> void:
	var duck := get_node_or_null(^"TinyTreats/ducky") as RigidBody3D
	if duck == null:
		return
	var look := duck.get_child(0) as Node3D  # the model (scaled); the body never scales
	var s0 := look.scale
	await get_tree().create_timer(0.6).timeout  # let the "room clean" moment land first
	if not is_instance_valid(duck):
		return
	duck.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	duck.freeze = true
	duck.remove_from_group(&"physics_prop")  # the robot no longer carries it
	duck.collision_layer = 0
	duck.collision_mask = 0
	var from := duck.global_position
	var to := DUCK_BATH
	var face := atan2(-(to.x - from.x), -(to.z - from.z))  # the model looks down -Z
	var t := create_tween()
	# anticipation: crouch and turn toward the bath
	t.tween_property(look, ^"scale", s0 * Vector3(1.25, 0.7, 1.25), 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(duck, ^"rotation:y", face, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(duck, ^"rotation:x", 0.0, 0.22)
	t.parallel().tween_property(duck, ^"rotation:z", 0.0, 0.22)
	# take-off: stretch, then the arc (a parabola well over the tub's rim)
	t.tween_property(look, ^"scale", s0 * Vector3(0.8, 1.3, 0.8), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var peak := maxf(from.y, to.y) + 0.55
	t.parallel().tween_method(func(k: float) -> void:
		var p := from.lerp(to, k)
		p.y = lerpf(from.y, to.y, k) + (peak - lerpf(from.y, to.y, 0.5)) * 4.0 * k * (1.0 - k)
		duck.global_position = p, 0.0, 1.0, 0.62).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(duck, ^"rotation:y", face + TAU, 0.62).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(0.1)
	t.parallel().tween_property(look, ^"scale", s0, 0.3).set_delay(0.12).set_trans(Tween.TRANS_SINE)
	# landing: squash, overshoot back up, settle
	t.tween_property(look, ^"scale", s0 * Vector3(1.35, 0.6, 1.35), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(look, ^"scale", s0, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	t.tween_property(duck, ^"rotation:y", face + TAU + 0.5, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A solid block between x.x..x.y, z.x..z.y, y0..y1 (world), matte toy plastic; hides behind it open the x-ray hole.
func _soft_box(x: Vector2, z: Vector2, y0: float, y1: float, c: Color, rough: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/prop_pbr_detail.gdshader")
	m.set_shader_parameter(&"tint", c)
	m.set_shader_parameter(&"use_detail", false)
	m.set_shader_parameter(&"roughness", rough)
	m.set_shader_parameter(&"specular", 0.0)
	var size := Vector3(x.y - x.x, y1 - y0, z.y - z.x)
	_block(Vector3((x.x + x.y) * 0.5, (y0 + y1) * 0.5, (z.x + z.y) * 0.5), size, m).add_to_group(&"xray")
