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
## Doors are 0.9 m (the robot is 0.34 m). The dock sits in the hallway, next to the front door.

## Bed made of blocks (until a real bed asset exists): soft pastel colours.
const BED_BASE := Color(0.93, 0.8, 0.66)
const BED_MATTRESS := Color(0.98, 0.96, 0.92)
const BED_BLANKET := Color(0.74, 0.68, 0.96)
const BED_PILLOW := Color(0.99, 0.8, 0.84)
const SOFA := Color(0.62, 0.8, 0.78)
const SOFA_CUSHION := Color(0.98, 0.86, 0.62)
const CARDBOARD := Color(0.82, 0.64, 0.45)

const F1_ROOMS := [
	["azulejo_xadrez", "Cozinha", Rect2(-5.5, -4, 4, 3.5), 2.0, 1.0, 0.1, {}],
	["herringbone_parquet", "Sala", Rect2(-5.5, -0.5, 4, 4.5), 1.2, 1.0, 0.55, {"caked": true}],
	["WoodFloor051", "Corredor", Rect2(-1.5, -4, 1.5, 8), 1.5, 1.0, 0.55, {}],
	["WoodFloor051", "", Rect2(0, -0.6, 5.5, 1.2), 1.5, 1.0, 0.55, {}],  # the hub branch, same room
	["azulejo_branco", "Banheiro", Rect2(0, -4, 2.5, 3.4), 1.0, 1.0, 0.1, {"puddles": true}],
	["WoodFloor064", "Quarto", Rect2(2.5, -4, 3, 3.4), 1.5, 1.0, 0.5, {}],
	["dirty_concrete", "Garagem", Rect2(0, 0.6, 2.75, 3.4), 2.0, 1.0, 0.85, {"oil": true, "tires": true}],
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
	[Vector2(-1.5, -0.5), Vector2(-1.5, 4), [1.2]],              # living room | hallway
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

## [path, position, yaw (deg)]. Floor props flush against walls or with a robot-wide gap (>= 0.36 m).
const F1_PROPS := [
	# kitchen: fridge in the corner, one counter run to the hallway wall, window over the sink
	["kitchen/fridge", Vector3(-4.5, 0, -3.73), 0.0],
	["kitchen/countertop_sink", Vector3(-3.48, 0, -3.62), 0.0],
	["kitchen/stove", Vector3(-2.48, 0, -3.62), 0.0],
	["kitchen/countertop_single", Vector3(-1.73, 0, -3.62), 0.0],
	["kitchen/extractor_hood", Vector3(-2.48, 1.25, -4.0), 0.0],
	["kitchen/dishrack_plates", Vector3(-3.23, 0.5, -3.75), 0.0],
	["kitchen/pan", Vector3(-2.58, 0.65, -3.6), 30.0],
	["kitchen/kettle", Vector3(-1.73, 0.5, -3.7), 20.0],
	["kitchen/table_C", Vector3(-3.6, 0, -1.9), 0.0],
	["kitchen/chair", Vector3(-4.05, 0, -1.9), 90.0],
	["kitchen/chair", Vector3(-3.15, 0, -1.9), -90.0],
	["kitchen/mug_red", Vector3(-3.65, 0.5, -1.85), 0.0],
	["kitchen/mug_blue", Vector3(-3.45, 0.5, -2.0), 0.0],  # the other one stays on the table (dynamic)
	# living room: plants in the corners, a coffee table in front of the sofa (sofa = blocks)
	["bathroom/plant", Vector3(-5.29, 0, -0.23), 0.0],
	["bathroom/plant", Vector3(-5.29, 0, 3.73), 30.0],
	["bathroom/plant", Vector3(-1.77, 0, 3.73), 60.0],
	["kitchen/table_A", Vector3(-3.75, 0, 1.75), 90.0],
	["kitchen/mug_yellow", Vector3(-3.75, 0.5, 1.6), 0.0],
	# hallway
	["bathroom/plant", Vector3(-0.27, 0, -3.79), 0.0],
	["bathroom/towel_blue", Vector3(-0.75, 0, -1.6), 0.0],  # a towel dropped on the way to the bath
	# bathroom: bath in the back-right corner, toilet next to it, sink cabinet on the hallway wall
	["bathroom/bath", Vector3(1.69, 0, -3.48), 90.0],
	["bathroom/toilet", Vector3(0.69, 0, -3.93), 0.0],
	["bathroom/wall_shelf", Vector3(0.69, 1.35, -4.0), 0.0],
	["bathroom/cabinet_bathroom", Vector3(0.26, 0, -1.75), 90.0],
	["bathroom/mat", Vector3(1.69, 0, -2.6), 0.0],
	["bathroom/ducky", Vector3(1.55, 0, -1.85), 35.0],
	["bathroom/bin", Vector3(1.9, 0, -1.2), 0.0],
	# bedroom: block bed in the back-right corner, plant in the other corner, slippers by the bed
	["bathroom/plant", Vector3(2.77, 0, -3.79), 0.0],
	["bathroom/candle", Vector3(4.2, 0.36, -3.78), 0.0],
	["bathroom/slippers", Vector3(4.05, 0, -2.2), -15.0],
	["bathroom/towel_pink", Vector3(3.2, 0, -1.4), 20.0],
	# garage: a bucket and paper rolls to push around; boxes are blocks
	["kitchen/pot", Vector3(1.6, 0, 2.6), 0.0],
	["bathroom/toilet_roll_stack", Vector3(3.6, 0, 3.0), 0.0],
	# garden: pots along the fence
	["bathroom/plant", Vector3(-5.29, 0, 6.79), 0.0],
	["bathroom/plant", Vector3(-3.2, 0, 6.79), 45.0],
]


func _init() -> void:
	house_w = 11.0  # x -5.5..5.5
	house_d = 8.0   # z -4..4
	yard_d = 3.0    # z 4..7
	rooms = F1_ROOMS
	partitions = F1_PARTITIONS
	props = F1_PROPS
	puddles = F1_PUDDLES
	back_windows = [-3.48, 1.25, 3.3]  # over the sink, the bath, the bedroom
	left_windows = [-2.25, 1.75]       # kitchen, living room (over the sofa)
	toy_spots = [Vector3(-2.6, 0, 2.9), Vector3(3.2, 0, -2.3), Vector3(4.6, 0, 2.2)]
	# dock in the hallway, its back flush on the garage wall (x = 0), next to the front door
	dock_pos = Vector3(-0.44, 0.0, 2.8)


## Toy blocks (base builder) plus the block furniture: bed, nightstand, sofa, garage boxes.
func _build_house_toys() -> void:
	super()
	var x1 := 5.5  # inner face of the right low wall
	var z0 := -4.0  # inner face of the back wall
	# bed: flush in the back-right corner, head at the back wall
	var bx := Vector2(x1 - 1.05, x1)
	var bz := Vector2(z0, z0 + 1.55)
	_soft_box(bx, bz, 0.0, 0.16, BED_BASE, 0.7)
	_soft_box(bx + Vector2(0.04, -0.04), bz + Vector2(0.03, -0.03), 0.16, 0.25, BED_MATTRESS, 0.9)
	_soft_box(bx + Vector2(0.02, -0.02), Vector2(bz.x + 0.5, bz.y - 0.01), 0.25, 0.28, BED_BLANKET, 0.95)
	_soft_box(Vector2(bx.x + 0.2, bx.y - 0.2), Vector2(bz.x + 0.08, bz.x + 0.36), 0.25, 0.33, BED_PILLOW, 0.95)
	# headboard against the wall
	_soft_box(bx, Vector2(z0, z0 + 0.06), 0.0, 0.42, BED_BASE, 0.7)
	# nightstand flush to the back wall and the bed
	_soft_box(Vector2(bx.x - 0.4, bx.x), Vector2(z0, z0 + 0.38), 0.0, 0.36, BED_BASE.lightened(0.15), 0.6)
	# sofa flush on the left wall (x = -5.5), under the window, facing the coffee table
	var sx := Vector2(-5.5, -4.85)
	var sz := Vector2(0.95, 2.55)
	_soft_box(sx, sz, 0.0, 0.18, SOFA, 0.9)
	_soft_box(Vector2(sx.x, sx.x + 0.18), sz, 0.0, 0.42, SOFA, 0.9)  # backrest
	_soft_box(sx, Vector2(sz.x, sz.x + 0.14), 0.0, 0.3, SOFA, 0.9)    # armrests
	_soft_box(sx, Vector2(sz.y - 0.14, sz.y), 0.0, 0.3, SOFA, 0.9)
	_soft_box(Vector2(sx.x + 0.18, sx.y), Vector2(sz.x + 0.14, sz.y - 0.14), 0.18, 0.24, SOFA_CUSHION, 0.95)
	# garage: a stack of boxes flush in the back-right corner
	_soft_box(Vector2(x1 - 0.6, x1), Vector2(0.66, 1.26), 0.0, 0.42, CARDBOARD, 0.85)
	_soft_box(Vector2(x1 - 0.5, x1 - 0.08), Vector2(0.72, 1.14), 0.42, 0.72, CARDBOARD.darkened(0.08), 0.85)
	_soft_box(Vector2(x1 - 1.05, x1 - 0.6), Vector2(0.66, 1.06), 0.0, 0.3, CARDBOARD.lightened(0.06), 0.85)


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
