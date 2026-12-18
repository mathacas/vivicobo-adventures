class_name KitnetLevel
extends HouseLevel
## "Kitnet": a tiny one-room studio (5 x 4 m): a mini kitchen along the back wall, the bed by the front
## wall, a bathroom box in the back-right corner. Same builder as the other houses (HouseLevel).
##
##   z=-2 +---------------------------+---------+   tall walls with windows at -Z and -X
##        | fridge  sink  stove       | Banheiro|
##        |        Cozinha            |  door    (door on its left wall)
##   -0.7 + - - - - - - - - - - - - - +---------+ -0.2
##        |                                     |
##        |  bed            Kitnet         Base]|   dock on the right wall
##    z=2 +-------------------------------------+
##       x=-2.5                               x=2.5

const PALETTE := &"pessego"
const FURN_SCALE := 0.8

const K_ROOMS := [
	["azulejo_xadrez", "Cozinha", Rect2(-2.5, -2, 3.4, 1.3), 2.0, 1.0, 0.1, {}],
	["WoodFloor051", "Kitnet", Rect2(-2.5, -0.7, 3.4, 2.7), 1.5, 1.0, 0.55, {}],
	["WoodFloor051", "", Rect2(0.9, -0.2, 1.6, 2.2), 1.5, 1.0, 0.55, {}],  # the strip in front of the bathroom, same room
	["azulejo_branco", "Banheiro", Rect2(0.9, -2, 1.6, 1.8), 1.0, 1.0, 0.1, {"puddles": true}],
]
const K_PUDDLES := [Vector3(1.75, -0.75, 0.18)]
const K_PARTITIONS := [
	[Vector2(0.9, -2), Vector2(0.9, -0.2), [-1.0]],  # bathroom | kitchen, the door
	[Vector2(0.9, -0.2), Vector2(2.5, -0.2), []],    # bathroom | studio
	[Vector2(-2.5, 2), Vector2(2.5, 2), []],         # low front wall
]
## Sizes at 0.4 (TT_SCALE x prop_scale): fridge x +-0.4 z -0.2..0.45; sink / stove +-0.4 x +-0.3;
## toilet x +-0.2 z -0.03..0.48; cabinet_bathroom (x0.75) +-0.3 x -0.2..0.27; plant +-0.16.
const K_PROPS := [
	# kitchen run along the back wall from the left corner; 0.92 m free to the bathroom wall
	["kitchen/fridge", Vector3(-2.1, 0, -1.8), 0.0],
	["kitchen/countertop_sink", Vector3(-1.28, 0, -1.7), 0.0],
	["kitchen/stove", Vector3(-0.48, 0, -1.7), 0.0],
	["kitchen/extractor_hood", Vector3(-0.48, 1.0, -2.0), 0.0],
	["kitchen/kettle", Vector3(-0.48, 0.4, -1.76), 0.0],
	["kitchen/mug_yellow", Vector3(-1.0, 0.4, -1.62), 0.0],
	# bathroom: the sink flush on the door wall, the toilet flush in the far corner (54 cm between)
	["bathroom/cabinet_bathroom", Vector3(1.26, 0, -1.805), 0.0, 0.75],
	["bathroom/toilet", Vector3(2.28, 0, -1.956), 0.0],
	# shower stall (x +-0.23, back z -0.04..0.43; turned 180) flush in the front-right corner (faces x 2.5 and
	# z -0.26): x 2.04..2.5, z -0.73..-0.26; 75 cm to the toilet, 1.08 m to the door wall (human: every
	# house has a shower or a bath)
	["bathroom/shower", Vector3(2.27, 0, -0.30), 180.0],
	["bathroom/ducky", Vector3(1.6, 0, -0.75), 20.0],
	# studio: a plant in the front-right corner (36 cm off the dock), slippers by the bed
	["bathroom/plant", Vector3(2.34, 0, 1.78), 0.0],
	["bathroom/slippers", Vector3(-1.4, 0, 1.2), 80.0],
]


func _init() -> void:
	house_w = 5.0  # x -2.5..2.5
	house_d = 4.0  # z -2..2
	yard_d = 0.0
	rooms = K_ROOMS
	partitions = K_PARTITIONS
	props = K_PROPS
	puddles = K_PUDDLES
	back_windows = [-1.28]  # over the sink
	left_windows = [-0.2]
	prop_scale = 0.8
	toy_spots = []
	rugs = []
	stuck_spots = []
	dock_pos = Vector3(2.5 - 0.395, 0.0, 1.0)  # back flush on the right wall


## The bed: single, raised (the robot drives under it), flush on the left and the front wall, its head
## at the front wall.
func _build_house_toys() -> void:
	_furn("cama_solteiro", Vector3(-2.5 + 0.32, 0, 1.94 - 0.62), 180.0, Furniture.shapes(&"cama_solteiro"))
	for n: Node in get_children():
		if String(n.name).begins_with("Furniture_"):
			Furniture.apply_palette(n, Furniture.palette(PALETTE))


func _furn(id: String, pos: Vector3, yaw: float, shapes: Array) -> void:
	var scaled: Array = []
	for s: Array in shapes:
		scaled.append([(s[0] as Vector3) * FURN_SCALE, (s[1] as Vector3) * FURN_SCALE])
	var body := _furniture(id, pos, yaw, scaled)
	(body.get_child(0) as Node3D).scale = Vector3.ONE * FURN_SCALE
