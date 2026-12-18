class_name HubLevel
extends HouseLevel
## The hub ("Base", Levels.HUB): a small cozy garage / charging-station base where the game starts after the
## main menu. One room, the same house builder (HouseLevel), and interactable stations (HubStation) along
## the walls, each a prop flush to the wall with the robot parking in front of it:
##
##   z=-2 +--------------------------------------+   tall walls with windows at -Z and -X
##        | Espelho     Terminal    Oficina   pl |   wardrobe + mirror | console | workbench + pegboard
##        |                                      |
##        |                                 Base]|   charging dock on the right wall (refills, Customizar)
##        |                                      |
##        |Gacha                              pl |
##    z=2 +--------------------------------------+   low front wall
##       x=-3                                   x=3
##
## Stations (HubStation.used -> station_used, the ids are the API other systems hook into):
##   &"terminal": contracts / stage select (TerminalMenu: the levels list, picks one and loads it)
##   &"oficina":  the shop (workbench); stub for now, only the signal
##   &"espelho":  the mirror / wardrobe: opens the robot customizer (RobotCustomizer)
##   &"gacha":    the capsule machine; stub for now, only the signal
## The dock (water station / charger) is the usual one: parking on it refills every tank.

## A station was used (after the level's own handling: the terminal menu, the customizer).
signal station_used(id: StringName)

const HUB_ROOMS := [
	["Concrete034", "Base", Rect2(-3, -2, 6, 4), 2.0, 1.0, 0.85, {"clean": true}]  # garage concrete: no wax, a plain 100% room,
]
const HUB_PARTITIONS := [
	[Vector2(-3, 2), Vector2(3, 2), []],  # low front wall, closed (the cut-away side of the diorama)
]
## Plants flush in the right-hand corners (Tiny Treats plant, +-0.16 at this scale).
const HUB_PROPS := [
	["bathroom/plant", Vector3(2.84, 0, -1.84), 0.0],
	["bathroom/plant", Vector3(2.84, 0, 1.78), 40.0],
]

var terminal_menu: TerminalMenu


func _init() -> void:
	house_w = 6.0   # x -3..3
	house_d = 4.0   # z -2..2
	yard_d = 0.0
	rooms = HUB_ROOMS
	partitions = HUB_PARTITIONS
	props = HUB_PROPS
	puddles = []
	back_windows = [-1.55]   # between the wardrobe and the terminal
	left_windows = [0.4]
	prop_scale = 0.8
	toy_spots = []
	rugs = []
	stuck_spots = []
	# the dock's back flush on the right wall (tower back face 0.395 m behind the pad), mid-wall
	dock_pos = Vector3(3.0 - 0.395, 0.0, 0.0)


func _ready() -> void:
	super()
	var stations := [
		HubStation.make(&"espelho", "Customizar", Vector3(-2.6, 0, -1.22), 0.3),
		HubStation.make(&"terminal", "Contratos", Vector3(-0.6, 0, -1.25), 0.3),
		HubStation.make(&"oficina", "Oficina", Vector3(1.1, 0, -1.25), 0.32),
		HubStation.make(&"gacha", "Gacha", Vector3(-2.3, 0, 1.36), 0.32),
	]
	for s: HubStation in stations:
		s.robot = robot
		s.hud = hud
		s.used.connect(_on_station)
		add_child(s)
	terminal_menu = TerminalMenu.new()
	terminal_menu.name = "TerminalMenu"
	add_child(terminal_menu)  # after the PauseMenu: it gets Esc / Start first while open


func _on_station(id: StringName) -> void:
	match id:
		&"terminal":
			terminal_menu.open()
		&"espelho":
			var c := _customizer()
			if c:
				c.open()
		_:
			RobotSpeech.say("Em breve!")  # shop / gacha screens land later (station_used is their hook)
	station_used.emit(id)


func _customizer() -> RobotCustomizer:
	if hud == null:
		return null
	for n: Node in hud.get_children():
		if n is RobotCustomizer:
			return n
	return null


## The stations' props (built in code, the diorama palette), all flush to the walls with >= 0.65 m
## between them: no dead gaps, nothing to drive under.
func _build_house_toys() -> void:
	var wood := Color(0.86, 0.68, 0.5)
	var wood_dark := Color(0.62, 0.44, 0.32)
	var cream := Color(0.97, 0.93, 0.86)
	var peach := Color(1.0, 0.7, 0.58)
	var lilac := Color(0.72, 0.66, 0.9)
	var pink := Color(0.98, 0.56, 0.66)
	# --- wardrobe with a full mirror on its door (back-left corner, x -3..-2.2, z -2..-1.6)
	_piece(Vector2(-3, -2.2), Vector2(-2, -1.6), 0.0, 1.0, wood)
	_piece(Vector2(-3.02, -2.18), Vector2(-2, -1.58), 1.0, 1.04, wood_dark)  # top cap
	_piece(Vector2(-2.9, -2.3), Vector2(-1.6, -1.585), 0.07, 0.87, peach, false)  # mirror frame
	var mirror := MeshInstance3D.new()
	var mq := QuadMesh.new()
	mq.size = Vector2(0.52, 0.72)
	mirror.mesh = mq
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.9, 0.94, 1.0)
	mm.metallic = 1.0
	mm.roughness = 0.04
	mirror.material_override = mm
	mirror.position = Vector3(-2.6, 0.47, -1.578)
	add_child(mirror)
	# --- terminal: a console cabinet with a glowing screen (back wall, x -0.9..-0.3)
	_piece(Vector2(-0.9, -0.3), Vector2(-2, -1.62), 0.0, 0.5, lilac)
	_piece(Vector2(-0.92, -0.28), Vector2(-2, -1.6), 0.5, 0.53, cream)  # desk top
	_piece(Vector2(-0.86, -0.34), Vector2(-1.96, -1.84), 0.53, 0.92, lilac)  # monitor
	var screen := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.44, 0.3)
	screen.mesh = sq
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.1, 0.22, 0.24)
	sm.emission_enabled = true
	sm.emission = Color(0.36, 0.95, 0.78)
	sm.emission_energy_multiplier = 0.9
	screen.material_override = sm
	screen.position = Vector3(-0.6, 0.735, -1.835)
	add_child(screen)
	var st := Label3D.new()
	st.text = "CONTRATOS"
	st.font = load(TITLE_FONT)
	st.font_size = 40
	st.pixel_size = 0.0016
	st.outline_size = 0
	st.modulate = Color(0.85, 1.0, 0.95)
	st.shaded = false
	st.position = Vector3(-0.6, 0.76, -1.832)
	add_child(st)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.5, 1.0, 0.85)
	glow.light_energy = 0.5
	glow.omni_range = 0.9
	glow.position = Vector3(-0.6, 0.7, -1.6)
	glow.add_to_group(&"practical_lights")
	add_child(glow)
	# --- workbench (Oficina): bench, pegboard with tools, a red toolbox (back wall, x 0.4..1.8)
	_piece(Vector2(0.4, 1.8), Vector2(-2, -1.6), 0.0, 0.42, wood_dark)
	_piece(Vector2(0.38, 1.82), Vector2(-2, -1.58), 0.42, 0.47, wood)  # thick top
	_piece(Vector2(0.5, 1.7), Vector2(-2, -1.985), 0.6, 1.15, Color(0.93, 0.82, 0.66), false)  # pegboard
	for t: Array in [  # tools on the pegboard: [x, y0, y1, width, colour]
		[0.65, 0.75, 1.05, 0.04, Color(0.95, 0.45, 0.4)], [0.8, 0.8, 1.08, 0.03, Color(0.4, 0.6, 0.95)],
		[1.0, 0.72, 1.02, 0.08, Color(0.98, 0.8, 0.35)], [1.25, 0.78, 1.06, 0.04, Color(0.5, 0.8, 0.6)],
		[1.48, 0.74, 1.04, 0.06, Color(0.75, 0.62, 0.95)],
	]:
		_piece(Vector2(t[0] - t[3] * 0.5, t[0] + t[3] * 0.5), Vector2(-1.985, -1.96), t[1], t[2], t[4], false)
	_piece(Vector2(1.3, 1.62), Vector2(-1.92, -1.72), 0.47, 0.62, Color(0.92, 0.32, 0.3))  # toolbox
	_piece(Vector2(1.38, 1.54), Vector2(-1.84, -1.8), 0.62, 0.66, Color(0.25, 0.22, 0.28))  # its handle
	var sign := Label3D.new()
	sign.text = "OFICINA"
	sign.font = load(TITLE_FONT)
	sign.font_size = 44
	sign.pixel_size = 0.0018
	sign.outline_size = 0
	sign.modulate = Color(0.38, 0.26, 0.22)
	sign.position = Vector3(1.1, 1.24, -1.99)
	add_child(sign)
	# --- gacha machine (front-left corner): base, glass globe full of capsules, a big knob facing the room
	_piece(Vector2(-3, -2.58), Vector2(1.52, 1.94), 0.0, 0.46, pink)
	_piece(Vector2(-3.01, -2.57), Vector2(1.51, 1.95), 0.46, 0.5, cream)
	var globe := MeshInstance3D.new()
	var gs := SphereMesh.new()
	gs.radius = 0.19
	gs.height = 0.38
	globe.mesh = gs
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.85, 0.95, 1.0, 0.25)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	gm.metallic_specular = 1.0
	globe.material_override = gm
	globe.position = Vector3(-2.79, 0.68, 1.73)
	add_child(globe)
	var caps := [Color(1, 0.5, 0.55), Color(0.5, 0.75, 1), Color(1, 0.85, 0.4), Color(0.6, 0.9, 0.65), Color(0.8, 0.6, 1)]
	for i in 11:
		var c := MeshInstance3D.new()
		var cs := SphereMesh.new()
		cs.radius = 0.05
		cs.height = 0.1
		c.mesh = cs
		var cm := StandardMaterial3D.new()
		cm.albedo_color = caps[i % caps.size()]
		cm.roughness = 0.3
		c.material_override = cm
		var a := i * 2.4
		var r := 0.03 + 0.09 * float(i % 3) / 2.0
		c.position = globe.position + Vector3(cos(a) * r, -0.1 + 0.07 * (i / 4), sin(a) * r)
		add_child(c)
	_piece(Vector2(-2.86, -2.72), Vector2(1.66, 1.8), 0.86, 0.9, cream)  # globe cap
	var knob := MeshInstance3D.new()
	var kc := CylinderMesh.new()
	kc.top_radius = 0.07
	kc.bottom_radius = 0.07
	kc.height = 0.04
	knob.mesh = kc
	var km := StandardMaterial3D.new()
	km.albedo_color = Color(1.0, 0.86, 0.4)
	km.roughness = 0.35
	knob.material_override = km
	knob.rotation = Vector3(0, 0, PI * 0.5)
	knob.position = Vector3(-2.56, 0.28, 1.73)
	add_child(knob)
	_piece(Vector2(-2.565, -2.545), Vector2(1.71, 1.75), 0.27, 0.29, Color(0.3, 0.25, 0.3), false)  # knob grip
	_piece(Vector2(-2.585, -2.57), Vector2(1.66, 1.8), 0.06, 0.16, Color(0.3, 0.25, 0.3), false)  # prize door


## A soft solid prop box (collision when `solid`), the diorama's matte plastic.
func _piece(x: Vector2, z: Vector2, y0: float, y1: float, c: Color, solid := true) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/prop_pbr_detail.gdshader")
	m.set_shader_parameter(&"tint", c)
	m.set_shader_parameter(&"use_detail", false)
	m.set_shader_parameter(&"roughness", 0.6)
	m.set_shader_parameter(&"specular", 0.0)
	var size := Vector3(x.y - x.x, y1 - y0, z.y - z.x)
	var pos := Vector3((x.x + x.y) * 0.5, (y0 + y1) * 0.5, (z.x + z.y) * 0.5)
	if solid:
		_block(pos, size, m).add_to_group(&"xray")
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	add_child(mi)
