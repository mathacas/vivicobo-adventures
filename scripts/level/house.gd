class_name HouseLevel
extends TestRoom
## The first house (human: "um mapa diferente, ambientes maiores"): kitchen, hallway and bathroom at the
## back, living room and the paint corner at the front, decorated with the Tiny Treats kitchen and
## bathroom packs. Same diorama look as the test room: tall back walls (-Z, -X) with windows, low
## cut-away walls at the front and between rooms (a dollhouse the camera sees into).
## One FloorPatch per room (or half room), so "room done" is the patch completing.

const HOUSE_W := 10.0  # x -5..5
const HOUSE_D := 8.0   # z -4..4 indoors; the yard runs on to z = 8
const YARD_D := 4.0
const PART_H := 0.3    # low partition walls (cut-away: the camera sees over them)
const DOOR_W := 0.9

## Rooms: [floor id, name (pt-BR), rect (x0, z0, x1, z1), texture repeat (m), speed mult, porosity, extras]
const ROOMS := [
	["azulejo_xadrez", "Cozinha", Rect2(-5, -4, 5, 4), 2.0, 1.0, 0.1, {"oil": true}],
	# starts clean: the mirror wax is ready to try right away (human: "quero testar nesses dois")
	["herringbone_parquet", "Corredor", Rect2(0, -4, 1.5, 4), 1.2, 1.0, 0.55, {"clean": true}],
	["azulejo_branco", "Banheiro", Rect2(1.5, -4, 3.5, 4), 1.0, 1.0, 0.1, {"puddles": true}],
	["herringbone_parquet", "Sala", Rect2(-5, 0, 6.5, 4), 1.2, 1.0, 0.55, {"caked": true}],
	["WoodFloor064", "Cantinho da tinta", Rect2(1.5, 0, 3.5, 2), 1.5, 1.0, 0.5, {"paint": Color(0.92, 0.16, 0.14)}],
	# the other half starts clean: wood ready for the waxer indoors (human: "madeira prontinha para eu encerar")
	["WoodFloor064", "Cantinho da cera", Rect2(1.5, 2, 3.5, 2), 1.5, 1.0, 0.5, {"clean": true}],
	# outside (human: "área externa: concreto, grama e terra"), in front of the house
	["Grass004", "Jardim", Rect2(-5, 4, 3.5, 2.5), 1.2, 1.0, 0.6, {"grass": true}],
	# a wooden deck that starts clean (human: to test the waxer without cleaning first)
	["Planks037A", "Deck", Rect2(-5, 6.5, 3.5, 1.5), 2.0, 1.0, 0.6, {"clean": true}],
	# bare soil: nothing to clean there (human: "não ter sujeira na terra, é só terra")
	["Ground037", "Horta", Rect2(-1.5, 4, 2.5, 4), 1.5, 0.8, 0.8, {"soil": true, "clean": true}],
	["Concrete034", "Garagem", Rect2(1, 4, 4, 4), 2.0, 1.0, 0.85, {"dry_paint": Color(0.92, 0.16, 0.14)}],
]

## Puddles of standing water around the bath (world x, world z, radius m).
const HOUSE_PUDDLES := [Vector3(4.55, -2.55, 0.26), Vector3(3.25, -2.85, 0.2), Vector3(2.7, -1.5, 0.22)]

## Low partitions: [from, to, door centres along it]
const PARTITIONS := [
	[Vector2(-5, 0), Vector2(0, 0), [-0.9]],          # kitchen | living room
	[Vector2(1.5, 0), Vector2(5, 0), []],             # bathroom | paint corner
	[Vector2(0, -4), Vector2(0, 0), [-2.2]],          # kitchen | hallway
	[Vector2(1.5, -4), Vector2(1.5, 0), [-1.0]],      # hallway | bathroom
	[Vector2(-5, 4), Vector2(5, 4), [-0.3, 3.0]],     # front wall: living room and paint corner -> yard
	[Vector2(-5, 4), Vector2(-5, 8), []],             # yard edges (low)
	[Vector2(-5, 8), Vector2(5, 8), []],
	[Vector2(-1.5, 4), Vector2(-1.5, 8), [5.5, 7.0]],  # little fence around the vegetable bed
]

## [path, position, yaw (deg)]; wall-mounted ones have their origin on the wall.
## Floor props sit flush in corners and against walls (human: no dead gap behind a plant the robot cannot reach).
## Pushable props (TT_DYNAMIC) stand in the open instead, so the robot can push them off the dirt from any side.
const HOUSE_PROPS := [
	# kitchen: counters along the back wall, the window over the sink
	["kitchen/fridge", Vector3(-4.0, 0, -3.73), 0.0],
	# one run from the fridge to the hallway wall, no gap at either end (a single counter closes it)
	["kitchen/countertop_straight_A", Vector3(-3.06, 0, -3.62), 0.0],
	["kitchen/countertop_sink", Vector3(-2.06, 0, -3.62), 0.0],
	["kitchen/stove", Vector3(-1.06, 0, -3.62), 0.0],
	["kitchen/countertop_single", Vector3(-0.31, 0, -3.62), 0.0],
	["kitchen/extractor_hood", Vector3(-1.06, 1.25, -4.0), 0.0],
	["kitchen/wall_cabinet_straight", Vector3(-3.06, 1.2, -4.0), 0.0],
	["kitchen/kettle", Vector3(-3.26, 0.5, -3.7), 20.0],
	["kitchen/toaster", Vector3(-2.86, 0.5, -3.75), -10.0],
	["kitchen/dishrack_plates", Vector3(-1.81, 0.5, -3.75), 0.0],
	["kitchen/pan", Vector3(-1.16, 0.65, -3.6), 30.0],
	["kitchen/table_B", Vector3(-2.6, 0, -1.7), 0.0],
	["kitchen/chair", Vector3(-3.25, 0, -1.7), 90.0],
	["kitchen/chair", Vector3(-1.95, 0, -1.7), -90.0],
	["kitchen/chair", Vector3(-2.6, 0, -2.35), 0.0],
	["kitchen/chair", Vector3(-2.6, 0, -1.05), 180.0],
	["kitchen/mug_red", Vector3(-2.75, 0.5, -1.6), 0.0],
	["kitchen/mug_blue", Vector3(-2.4, 0.5, -1.85), 0.0],
	# hallway
	["bathroom/plant", Vector3(1.22, 0, -3.78), 0.0],
	# three loose towels, one on top of the other: each slides off on its own (human: "não sei se elas são separadas")
	["bathroom/towel_blue", Vector3(0.75, 0, -3.1), 0.0],
	["bathroom/towel_pink", Vector3(0.75, 0.07, -3.1), 15.0],
	["bathroom/towel_yellow", Vector3(0.75, 0.14, -3.1), -10.0],
	# bathroom: toilet, sink cabinet and bath along the back wall
	# toilet, sink and bath flush side by side (human: no dead gap between the toilet and the sink);
	# 39 cm free between the toilet and the hallway wall (the robot fits)
	["bathroom/toilet", Vector3(2.2, 0, -3.93), 0.0],
	["bathroom/wall_shelf", Vector3(2.2, 1.35, -4.0), 0.0],
	["bathroom/cabinet_bathroom", Vector3(2.95, 0, -3.8), 0.0],
	["bathroom/mirror", Vector3(2.95, 1.35, -4.0), 0.0],
	["bathroom/bath", Vector3(4.19, 0, -3.48), 90.0],
	["bathroom/mat", Vector3(3.75, 0, -2.45), 0.0],
	["bathroom/ducky", Vector3(3.6, 0, -1.6), 35.0],
	["bathroom/slippers", Vector3(2.3, 0, -2.4), 10.0],
	["bathroom/bin", Vector3(2.3, 0, -1.0), 0.0],  # pushable: out in the open
	["bathroom/toilet_roll_stack", Vector3(4.3, 0, -0.7), 0.0],
	# living room: a dining table, plants in the corners
	["kitchen/table_A", Vector3(-2.6, 0, 2.0), 90.0],
	["kitchen/chair", Vector3(-3.1, 0, 2.0), 90.0],
	["kitchen/chair", Vector3(-2.1, 0, 2.0), -90.0],
	["bathroom/plant", Vector3(-4.78, 0, 0.28), 0.0],
	["bathroom/plant", Vector3(-4.78, 0, 3.72), 30.0],
]

## The level as data: a new level (Fase1Level, fase1.gd) sets these in _init() and reuses the builder.
## The house is centred on the origin (x -w/2..w/2, z -d/2..d/2, tall walls at -Z and -X); the yard
## runs on from z = d/2 for yard_d.
var house_w := HOUSE_W
var house_d := HOUSE_D
var yard_d := YARD_D
var rooms: Array = ROOMS
var partitions: Array = PARTITIONS
var props: Array = HOUSE_PROPS
var puddles: Array = HOUSE_PUDDLES
var back_windows: Array = [-1.95, 4.2]  # window centres along the -Z wall (x)
var left_windows: Array = [-2.0, 2.0]   # along the -X wall (z)
var toy_spots: Array = [Vector3(3.8, 0, 0.9), Vector3(2.2, 0, 3.3), Vector3(-0.6, 0, 1.2)]  # all clear of the walls
var dock_pos := Vector3(HOUSE_W * 0.5 - 0.5, 0.0, HOUSE_D * 0.5 - 0.31)  # flush in the corner, opening -X


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameInput.NEXT_LEVEL):
		var i := Levels.index_of(scene_file_path)  # dev shortcut L: next level (Levels.LIST)
		get_tree().change_scene_to_file.call_deferred(Levels.LIST[(i + 1) % Levels.LIST.size()].scene)
		return
	super(event)


func _ready() -> void:
	GameInput.ensure()
	_build_environment(house_w, house_d)
	_tune_light()
	for i in rooms.size():
		_room_patch(rooms[i], i)
	_build_house_walls()
	_build_door_signs()
	_build_house_toys()
	_build_tiny_treats(props)
	_clear_unreachable_dirt.call_deferred()
	_spawn_player(_water_station(dock_pos))  # dock flush in the corner
	# one fixed orthogonal shadow map over the whole house: same resolution at every zoom, so window
	# light and wall shadows never shift (human: "a faixa de luz se mexe quando dou zoom")
	camera.fit_shadows = false
	var sun := get_node_or_null(^"Sun") as DirectionalLight3D
	if sun:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = camera.max_distance + 16.0


func _room_patch(r: Array, i: int) -> void:
	var rect: Rect2 = r[2]
	var extra: Dictionary = r[6]
	var patch := FloorPatch.new()
	patch.name = "Floor_%d_%s" % [i, r[0]]
	patch.material_id = r[0]
	patch.display_name = r[1] if r[1] != "" else rooms[i - 1][1]
	patch.area = "Área externa" if rect.position.y >= house_d * 0.5 else "Casa"
	patch.tile_m = r[3]
	patch.speed_mult = r[4]
	patch.porosity = r[5]
	patch.saturation = 1.12
	if RESTYLE.has(r[0]):
		var rs: Array = RESTYLE[r[0]]
		patch.tex_id = rs[0]
		patch.tint = rs[1]
		patch.rough_mult = rs[2]
		patch.saturation = rs[3]
	patch.checker_n = CHECKER.get(r[0], 0.0)
	if r[0] == "azulejo_branco":
		patch.film_max = 0.75  # wet white tiles looked dirtier at 1.0, invisible at 0.45 (human)
	patch.normal_depth = 0.75
	patch.size = rect.size
	patch.stain_count = maxi(2, int(rect.get_area() / 2.5))
	patch.caked_dust = extra.get("caked", false)
	patch.grass = extra.get("grass", false)
	patch.dusty = not extra.get("soil", false)
	patch.tire_marks = extra.get("tires", false)
	patch.waxable = r[0] in WOOD_FLOORS
	patch.start_clean = extra.get("clean", false)
	if patch.waxable:
		# every waxed wood reflects (human: "no cantinho da cera não vejo o reflexo"); parquet the most
		patch.wax_mirror = 1.0 if r[0] == "herringbone_parquet" else 0.7
	if extra.get("oil", false):
		patch.stain_kind = &"oleo"
	if extra.has("dry_paint"):
		patch.stain_kind = &"tinta_seca"  # dried paint: only thinner lifts it
		patch.paint_color = extra.dry_paint
	if extra.get("puddles", false):
		patch.puddle_spots = puddles
	if extra.has("paint"):
		# the paint corner (human: "um cantinho cheio de tinta que a gente tem que limpar tudo")
		patch.fresh_paint = true
		patch.stain_count = 6
		patch.paint_stains = 6
		patch.paint_color = extra.paint
	patch.dirt_seed = i * 13 + 5
	patch.position = Vector3(rect.position.x + rect.size.x * 0.5, 0.0, rect.position.y + rect.size.y * 0.5)
	add_child(patch)
	if r[1] != "":
		_add_floor_label(r[1], patch, r[0] in LIGHT_FLOORS)


func _build_house_walls() -> void:
	var wall := _mat(WALL, 0.85)
	var trim := _mat(TRIM, 0.6)
	# low walls see-through around the robot when it hides behind one (wall_xray.gdshader)
	var low_wall := _xray_mat(WALL, 0.85)
	var low_trim := _xray_mat(TRIM, 0.6)
	var w := house_w
	var d := house_d
	# tall back walls with windows: over the sink and the bath (-Z), kitchen and living room (-X)
	_wall_with_windows(Vector3(0, 0, -d * 0.5 - WALL_T * 0.5), w + 2 * WALL_T, Vector3.RIGHT, back_windows, wall, trim)
	_wall_with_windows(Vector3(-w * 0.5 - WALL_T * 0.5, 0, 0), d, Vector3.BACK, left_windows, wall, trim)
	# low cut-away outer wall on the right (+X), house and yard; the front ones are PARTITIONS
	var low := 0.22
	var zc := yard_d * 0.5
	_block(Vector3(w * 0.5 + WALL_T * 0.5, low * 0.5, zc), Vector3(WALL_T, low, d + yard_d), low_wall).add_to_group(&"low_wall")
	_block(Vector3(w * 0.5 + WALL_T * 0.5, low + 0.015, zc), Vector3(WALL_T + 0.03, 0.03, d + yard_d), low_trim).add_to_group(&"low_wall")
	# low partitions between rooms, with door gaps
	for p: Array in partitions:
		var a: Vector2 = p[0]
		var b: Vector2 = p[1]
		var along := (b - a).normalized()
		var length := a.distance_to(b)
		var cuts: Array = [0.0]
		for c: float in p[2]:
			var t := _along(a, along, c)
			cuts.append(t - DOOR_W * 0.5)
			cuts.append(t + DOOR_W * 0.5)
		cuts.append(length)
		for k in range(0, cuts.size(), 2):
			var t0: float = cuts[k]
			var t1: float = cuts[k + 1]
			if t1 - t0 < 0.05:
				continue
			var mid := a + along * (t0 + t1) * 0.5
			var size := Vector3(absf(along.x) * (t1 - t0) + absf(along.y) * WALL_T, PART_H, absf(along.y) * (t1 - t0) + absf(along.x) * WALL_T)
			_block(Vector3(mid.x, PART_H * 0.5, mid.y), size, low_wall).add_to_group(&"low_wall")
			_block(Vector3(mid.x, PART_H + 0.015, mid.y), size + Vector3(0.03, 0.03 - PART_H, 0.03), low_trim).add_to_group(&"low_wall")
	# invisible roof over the house (shadows only): the low sun came in over the wall tops as a
	# bright band across the living room (human); now the rooms are lit through the windows only,
	# the yard stays sunny
	var roof := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(w + 2.0 * WALL_T, 1.0, d + 2.0 * WALL_T)  # thick: a thin slab leaked light in the far shadow cascades
	roof.mesh = rb
	roof.position = Vector3(0, WALL_H + 0.5, 0)
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(roof)
	# floor collision (the patches are visual only)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w + 2.0, 0.2, d + yard_d + 2.0)
	shape.shape = box
	shape.position = Vector3(0, -0.1, yard_d * 0.5)
	body.add_child(shape)
	add_child(body)


func _xray_mat(c: Color, rough: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/wall_xray.gdshader")
	m.set_shader_parameter(&"albedo", c)
	m.set_shader_parameter(&"roughness", rough)
	return m


## Distance along a partition from `a` to the world coordinate `c` (x for walls along X, z for walls along Z).
func _along(a: Vector2, along: Vector2, c: float) -> float:
	return (c - a.x) if absf(along.x) > 0.5 else (c - a.y)


## Toy blocks in the paint corner (the kids' corner: what spilt the paint) and one in the living room.
func _build_house_toys() -> void:
	var spots := toy_spots
	for i in spots.size():
		var s := Vector3(0.4, 0.25 + 0.12 * i, 0.3)
		var tm := ShaderMaterial.new()
		tm.shader = preload("res://assets/shaders/prop_pbr_detail.gdshader")
		tm.set_shader_parameter(&"tint", TOYS[i])
		tm.set_shader_parameter(&"use_detail", false)
		tm.set_shader_parameter(&"roughness", 0.5)
		_block(spots[i] + Vector3(0, s.y * 0.5, 0), s, tm).add_to_group(&"xray")


## Light fixes for a house this size (human: a band of sun crossed the living room, ignoring the
## windows, and the light changed with the zoom): the sun's shadows reach the whole house from any
## zoom (they stopped at 25 m from the camera, so far rooms were lit straight through the roof), and
## SDFGI's first cascade holds the whole house, so the bounce light no longer pops as the camera
## moves. Plus warm ceiling lights in every room (cozy evening, the rooms are not lit by windows only).
func _tune_light() -> void:
	var sun := get_node_or_null(^"Sun") as DirectionalLight3D
	if sun:
		sun.shadow_normal_bias = 1.5
		# softer sun highlight: on wet wax (two near-mirror layers) it blew out into a white disc
		sun.light_specular = 0.12  # waxed floors outdoors flashed the sun (human: "é mais a luz do sol")
		# a higher sun than the test room: window light falls near the windows instead of a long
		# stripe across the whole living room and over the low partitions (human)
		sun.look_at_from_position(Vector3.ZERO, Vector3(0.75, -0.95, 0.55), Vector3.UP)
	for n in get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			# GI cells must stay thinner than the walls (WALL_T 0.12): 0.25 m cells let the outside light
			# leak through every wall base as a lighter lilac strip along the baseboards (human). 0.1 like
			# the test room; cascade 0 (~13 m) still holds the whole house
			env.sdfgi_min_cell_size = 0.1
			# full-height cascades: zoomed out, the camera sits low out in the yard and a 75% cascade
			# no longer held the house, so the rooms lost their GI occlusion and lit up with outside
			# light (human: walls "lit by something" when zooming out, "zoom in fica de noite")
			env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_100_PERCENT
			# the camera sits above the (shadow-only) roof: global fog between it and the house took
			# full sun, a bright haze that grew with zoom out and drew the wall shadows as a moving band
			# (human: "faixa de luz... se mexe com o zoom", "zoom in fica de noite"). Fog only indoors.
			env.volumetric_fog_density = 0.0
			# no sky light on the furniture: the sky (lavender below, peach at the horizon) lit every
			# grazing edge and the undersides like a coloured Fresnel, a "light from below" (human). Flat
			# ambient colour + the room reflection probe only.
			env.ambient_light_sky_contribution = 0.0
			# with the sky gone the ambient is this colour alone: lavender turned the shiny wax blue (human:
			# "a cera ficou azulada de novo"); a warm neutral keeps the wood its own colour
			env.ambient_light_color = Color(1.0, 0.93, 0.86)
			env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
			# soft contact shadows in corners and under furniture (human: ambient occlusion). Godot AO is
			# grey, so SSIL carries the colour: the bounce tints those corners warm and saturated, not black.
			env.ssao_radius = 0.3  # tight: dark right in the crease, no wide grimy fade or vignette (human)
			env.ssao_intensity = 2.45  # -30% (human)
			env.ssao_light_affect = 0.7  # also on direct light, or it only touched the (dim) ambient
			env.ssao_detail = 1.5
			env.ssao_power = 2.0
			env.ssao_sharpness = 1.0
			env.ssil_radius = 2.0
			env.ssil_intensity = 1.6
			env.ssil_sharpness = 0.9
	var fog := FogVolume.new()
	fog.name = "IndoorFog"
	fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog.size = Vector3(house_w, WALL_H, house_d)  # indoors only (z -4..4), under the roof
	fog.position = Vector3(0, WALL_H * 0.5, 0)
	var fm := FogMaterial.new()
	fm.density = 0.004
	fm.albedo = Color(1.0, 0.92, 0.85)
	fm.edge_fade = 0.05
	fog.material = fm
	add_child(fog)
	for r: Array in rooms:
		var rect: Rect2 = r[2]
		if r[1] == "" or rect.position.y >= house_d * 0.5:
			continue  # one lamp per named indoor room
		var lamp := OmniLight3D.new()
		lamp.name = "Lamp_" + String(r[1]).replace(" ", "_")
		lamp.light_color = Color(1.0, 0.82, 0.62)
		lamp.light_energy = 0.9
		lamp.omni_range = maxf(rect.size.x, rect.size.y) * 0.9 + 1.0
		lamp.omni_attenuation = 1.2
		lamp.light_volumetric_fog_energy = 0.0
		lamp.shadow_enabled = false
		var c := rect.get_center()
		lamp.position = Vector3(c.x, WALL_H - 0.15, c.y)
		add_child(lamp)


## Room names lie on the floor at the doorways (DoorSign); a room with no doorway of its own (an open corner
## of a bigger room) keeps the floor label.
var _floor_labels: Array = []


func _add_floor_label(text: String, patch: FloorPatch, dark: bool) -> void:
	_floor_labels.append([text, patch, dark])


func _build_door_signs() -> void:
	var named := DoorSign.build_all(self, partitions, rooms, DOOR_W)
	for e: Array in _floor_labels:
		if not named.has(e[0]):
			super._add_floor_label(e[0], e[1], e[2])
