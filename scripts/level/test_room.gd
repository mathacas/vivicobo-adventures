class_name TestRoom
extends Node3D
## The first prototype room: a gallery of every downloaded floor (5 x 3 patches of 2 x 2 m) built
## as a cozy diorama: two tall back walls with windows (golden sunbeams, light shafts), low
## cut-away front walls, the room sitting on a purple "studio stage" like the character renders.
## Everything is built in code so a new floor is one line in FLOORS.
## Art direction notes (pt-BR, for the human): planos/decisoes.md "Direção de arte".

const PATCH_M := 2.0
const COLS := 5
const BODY_FONT := "res://assets/skins/hd/fonts/rubik/Rubik-Variable.ttf"
## [material_id, display name (pt-BR), texture repeat (m), robot speed mult, porosity, grass]
const FLOORS := [
	["herringbone_parquet", "Taco espinha de peixe", 1.2, 1.0, 0.55, false],
	["WoodFloor051", "Taco", 1.5, 1.0, 0.55, false],
	["WoodFloor064", "Assoalho claro", 1.5, 1.0, 0.5, false],
	["Planks037A", "Tábuas", 2.0, 1.0, 0.6, false],
	["wood_floor_worn", "Madeira gasta", 1.5, 1.0, 0.65, false],
	["Tiles141", "Azulejo", 1.0, 1.0, 0.1, false],
	["dirty_tiles", "Azulejo velho", 1.0, 1.0, 0.2, false],
	["Concrete034", "Concreto", 2.0, 1.0, 0.85, false],
	["dirty_concrete", "Concreto sujo", 2.0, 1.0, 0.85, false],
	["PavingStones138", "Pedra", 1.5, 0.9, 0.7, false],
	["cimento_queimado", "Cimento queimado", 2.5, 1.0, 0.3, false],
	["Grass004", "Grama (corte!)", 1.2, 1.0, 0.6, true],
	["Ground037", "Terra", 1.5, 0.8, 0.8, false],
	["Carpet016", "Carpete", 1.0, 0.6, 0.95, false],
	["dirty_carpet", "Carpete velho", 1.0, 0.6, 0.95, false],
]
## Palette (from the Vivico / Vivicobô renders): vinyl-toy pastels on a purple stage.
const STAGE := Color(0.47, 0.36, 0.93)
const WALL := Color(0.97, 0.9, 0.82)
const TRIM := Color(0.98, 0.76, 0.62)
const TOYS := [Color(0.96, 0.62, 0.52), Color(0.98, 0.83, 0.52), Color(0.62, 0.84, 0.68), Color(0.66, 0.58, 0.95)]
## Floors with motor-oil stains (need degreaser: the Metroidvania gate demo).
## Soil: no dust layer (grass has none either).
const NO_DUST_FLOORS := ["Ground037"]
const OIL_FLOORS := ["dirty_concrete"]
## Wood: the waxer polishes them once clean (FloorPatch.waxable).
const WOOD_FLOORS := ["herringbone_parquet", "WoodFloor051", "WoodFloor064", "Planks037A", "wood_floor_worn"]
## Puddles of standing water around the bath (world x, world z, radius m): the vacuum drinks them.
const BATH_PUDDLES := [Vector3(-4.0, -0.45, 0.24), Vector3(-4.25, 0.75, 0.28), Vector3(-3.15, 0.55, 0.2)]
## Floors that reuse another texture set, re-coloured: [texture folder, tint, roughness mult, saturation].
## Burnt cement (cimento queimado, human): smooth grey, already glossy; wet makes it a mirror.
const RESTYLE := {
	"cimento_queimado": ["Concrete034", Color(0.74, 0.76, 0.78), 0.32, 0.12],
	# the bathroom tiles bleached white (human: "bem branquinho")
	"azulejo_branco": ["banheiro_azulejo", Color(1.2, 1.2, 1.22), 0.8, 0.0],  # clean generated set (tools/gen/gen_clean_tiles.gd)
	# the same tiles twice the size, black and white checkerboard (human: for a kitchen)
	# clean generated set (tools/gen/gen_clean_tiles.gd): Tiles141 has baked-in stains, wrong for a clean kitchen
	"azulejo_xadrez": ["cozinha_azulejo", Color(1.08, 1.08, 1.1), 0.8, 0.05],
}
## Restyled floors drawn as a checkerboard: tiles per texture repeat (Tiles141 has 6 x 6).
const CHECKER := {"azulejo_xadrez": 6.0}
## Light floors get dark labels.
const LIGHT_FLOORS := ["Tiles141", "dirty_tiles", "Concrete034", "WoodFloor064"]
const TITLE_FONT := "res://assets/skins/hd/fonts/kanit/Kanit-ExtraBoldItalic.ttf"
const ROOM_LABEL := preload("res://scripts/level/room_label.gd")
const WALL_H := 2.2
const WALL_T := 0.12

var robot: Robot
var camera: IsoCamera
var hud: CleanHud


func _ready() -> void:
	GameInput.ensure()
	var rows := ceili(FLOORS.size() / float(COLS))
	var w := COLS * PATCH_M
	var d := rows * PATCH_M
	_build_environment(w, d)
	for i in FLOORS.size():
		var f: Array = FLOORS[i]
		var patch := FloorPatch.new()
		patch.name = "Floor_" + f[0]
		patch.material_id = f[0]
		patch.display_name = f[1]
		patch.tile_m = f[2]
		patch.speed_mult = f[3]
		patch.porosity = f[4]
		patch.grass = f[5]
		patch.dusty = f[0] not in NO_DUST_FLOORS
		patch.tire_marks = f[0] in ["Concrete034", "dirty_concrete"]
		patch.fresh_paint = f[0] in ["WoodFloor051", "Concrete034", "cimento_queimado"]  # fresh paint (water lifts it; tracks if not)
		patch.caked_dust = f[0] in ["herringbone_parquet", "PavingStones138"]  # heavy dust: one wet pass
		patch.waxable = f[0] in WOOD_FLOORS
		if f[0] == "Tiles141":
			patch.puddle_spots = BATH_PUDDLES  # standing water around the bath (human)
		if f[0] in OIL_FLOORS:
			patch.stain_kind = &"oleo"
		patch.saturation = 1.12
		if RESTYLE.has(f[0]):
			var rs: Array = RESTYLE[f[0]]
			patch.tex_id = rs[0]
			patch.tint = rs[1]
			patch.rough_mult = rs[2]
			patch.saturation = rs[3]
		patch.normal_depth = 0.75
		patch.size = Vector2(PATCH_M, PATCH_M)
		patch.dirt_seed = i + 1
		patch.position = Vector3(-w * 0.5 + (i % COLS + 0.5) * PATCH_M, 0.0, -d * 0.5 + (i / COLS + 0.5) * PATCH_M)
		add_child(patch)
		_add_floor_label(f[1], patch, f[0] in LIGHT_FLOORS)
	_build_walls(w, d)
	_build_props()
	_build_tiny_treats()
	_clear_unreachable_dirt.call_deferred()

	_spawn_player(_water_station(Vector3(w * 0.5 - 0.5, 0.0, d * 0.5 - 0.6)))  # back to the right wall, opening toward the room


## Robot (parked by the dock), camera, warm-up sparkles and HUD. Shared with HouseLevel.
func _spawn_player(station: Node3D) -> void:
	robot = Robot.new()
	robot.name = "Robot"
	robot.position = station.position + Vector3(-0.7, 0.0, -0.2)
	add_child(robot)
	camera = IsoCamera.new()
	camera.name = "Camera"
	camera.target = robot
	camera.sun = get_node_or_null(^"Sun") as DirectionalLight3D
	add_child(camera)
	camera.current = true
	robot.camera = camera
	# draw the sparkle shader once now: its first draw mid-game (a patch completing) was a hitch
	var warm := CleanSparkles.new()
	warm.count = 2
	warm.star_size = 0.001
	warm.area = Vector2(0.1, 0.1)
	warm.position = robot.position + Vector3(0, 0.05, 0)
	add_child(warm)
	hud = CleanHud.new()
	hud.robot = robot
	add_child(hud)
	var wheel := ToolWheel.new()
	wheel.name = "ToolWheel"
	wheel.robot = robot
	hud.add_child(wheel)
	hud.add_child(NowPlaying.new())  # radio now-playing card, bottom right
	add_child(PauseMenu.new())  # Esc / Start: pause, pick a level (scripts/ui/pause_menu.gd)
	FloorMirror.attach(self, camera, robot)  # robot reflection on mirror-waxed floors
	PropTidy.attach(self)  # pushed props hop back home when their floor is finished (human)
	CleanRewards.attach(self)  # cleaning pays Vivico Tokens (Economy; only in Levels.LIST levels)
	RobotAudio.attach(self, robot)  # robot sounds (scripts/audio/robot_audio.gd)
	Radio.attach(self)  # music stations (scripts/audio/radio.gd)
	RobotHaptics.attach(self, robot)  # gamepad rumble (scripts/robot/robot_haptics.gd)
	robot.scanner.scanned.connect(func(r: Dictionary) -> void:
		if hud.has_method(&"show_scan"):
			hud.call(&"show_scan", r))
	robot.scanner.lost.connect(func() -> void:
		if hud.has_method(&"hide_scan"):
			hud.call(&"hide_scan"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameInput.RESET):
		get_tree().reload_current_scene()


func _build_environment(w: float, d: float) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.42, 0.5, 0.95)
	sky_mat.sky_horizon_color = Color(1.0, 0.78, 0.62)
	sky_mat.ground_horizon_color = Color(0.75, 0.6, 0.95)
	sky_mat.ground_bottom_color = STAGE
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = STAGE
	env.sky = sky
	# lavender ambient: shadows read purple-ish (brand color), sunlight reads golden
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.72, 0.64, 1.0)
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 1.2
	env.sdfgi_cascades = 2
	env.sdfgi_min_cell_size = 0.1  # cascade 0 (~13 m) holds the whole room: no GI popping in as the camera nears a window
	env.ssr_enabled = true
	env.ssr_max_steps = 128
	env.ssr_fade_in = 0.05
	env.ssr_fade_out = 1.5
	env.ssr_depth_tolerance = 0.1
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.6
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0           # no blanket bloom: it washed the whole room out; glow only on bright lights
	env.glow_hdr_threshold = 1.05
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_length = 40.0  # shafts never cut off by the fog range (they "appeared" when the camera got close)
	env.volumetric_fog_albedo = Color(1.0, 0.92, 0.85)
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# golden late-afternoon sun, low, from behind the back-left wall (through the windows)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.78, 0.55)
	sun.light_energy = 2.6
	sun.light_volumetric_fog_energy = 5.0
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 0.8
	sun.directional_shadow_max_distance = 25.0
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.75, -0.42, 0.55), Vector3.UP)

	# the reflections of the wet floor should show the warm room, not the blue sky
	var probe := ReflectionProbe.new()
	probe.size = Vector3(w + 0.4, WALL_H + 0.4, d + 0.4)
	probe.position = Vector3(0.0, WALL_H * 0.5, 0.0)
	probe.box_projection = true
	probe.interior = true
	probe.enable_shadows = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	add_child(probe)

	# the purple studio stage the diorama sits on
	var stage_mat := StandardMaterial3D.new()
	stage_mat.albedo_color = STAGE
	stage_mat.roughness = 0.9
	var stage := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	stage.mesh = pm
	stage.material_override = stage_mat
	stage.position.y = -0.002
	add_child(stage)


func _build_walls(w: float, d: float) -> void:
	var wall := _mat(WALL, 0.85)
	var trim := _mat(TRIM, 0.6)
	# back wall (-Z) with two windows, left wall (-X) with one
	_wall_with_windows(Vector3(0, 0, -d * 0.5 - WALL_T * 0.5), w + 2 * WALL_T, Vector3.RIGHT, [-2.4, 2.0], wall, trim)
	_wall_with_windows(Vector3(-w * 0.5 - WALL_T * 0.5, 0, 0), d, Vector3.BACK, [0.2], wall, trim)
	# low cut-away front walls (+Z, +X) so the camera sees in
	var low := 0.22
	_block(Vector3(0, low * 0.5, d * 0.5 + WALL_T * 0.5), Vector3(w + 2 * WALL_T, low, WALL_T), wall)
	_block(Vector3(w * 0.5 + WALL_T * 0.5, low * 0.5, 0), Vector3(WALL_T, low, d), wall)
	_block(Vector3(0, low + 0.015, d * 0.5 + WALL_T * 0.5), Vector3(w + 2 * WALL_T, 0.03, WALL_T + 0.03), trim)
	_block(Vector3(w * 0.5 + WALL_T * 0.5, low + 0.015, 0), Vector3(WALL_T + 0.03, 0.03, d), trim)
	# floor collision (the patches are visual only)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w + 2.0, 0.2, d + 2.0)
	shape.shape = box
	shape.position.y = -0.1
	body.add_child(shape)
	add_child(body)


## A wall along `axis` centered at `center` (floor level), with windows at the given offsets.
func _wall_with_windows(center: Vector3, length: float, axis: Vector3, windows: Array, wall: Material, trim: Material) -> void:
	var win_w := 1.1
	var sill := 0.55
	var top := 1.75
	var thick := Vector3(WALL_T, 0, WALL_T) * (Vector3.ONE - axis.abs())
	var cuts: Array = [-length * 0.5]
	for c: float in windows:
		cuts.append(c - win_w * 0.5)
		cuts.append(c + win_w * 0.5)
	cuts.append(length * 0.5)
	for i in range(0, cuts.size(), 2):  # solid pieces between windows
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		_block(center + axis * ((a + b) * 0.5) + Vector3(0, WALL_H * 0.5, 0), axis.abs() * (b - a) + thick + Vector3(0, WALL_H, 0), wall)
	for c: float in windows:
		var mid := center + axis * c
		_block(mid + Vector3(0, sill * 0.5, 0), axis.abs() * win_w + thick + Vector3(0, sill, 0), wall)
		_block(mid + Vector3(0, (top + WALL_H) * 0.5, 0), axis.abs() * win_w + thick + Vector3(0, WALL_H - top, 0), wall)
		# sill and frame in the trim color
		_block(mid + Vector3(0, sill, 0), axis.abs() * (win_w + 0.08) + thick * 1.6 + Vector3(0, 0.04, 0), trim)
		_block(mid + Vector3(0, top, 0), axis.abs() * (win_w + 0.08) + thick * 1.2 + Vector3(0, 0.04, 0), trim)
		_block(mid + Vector3(0, (sill + top) * 0.5, 0), axis.abs() * 0.04 + thick * 1.2 + Vector3(0, top - sill, 0), trim)
	# baseboard
	_block(center + Vector3(0, 0.04, 0) + (Vector3.ONE - axis.abs()) * Vector3(1, 0, 1) * 0.0, axis.abs() * length + thick * 1.25 + Vector3(0, 0.08, 0), trim)


func _build_props() -> void:
	var spots := [Vector3(-2.3, 0, 0.4), Vector3(2.3, 0, 2.3), Vector3(0.3, 0, -1.5), Vector3(4.3, 0, -1.3)]
	for i in spots.size():
		var s := Vector3(0.45, 0.3 + 0.15 * i, 0.3)
		# tall toy blocks: the see-through hole opens when the robot hides behind them (group xray)
		var tm := ShaderMaterial.new()
		tm.shader = preload("res://assets/shaders/prop_pbr_detail.gdshader")
		tm.set_shader_parameter(&"tint", TOYS[i])
		tm.set_shader_parameter(&"use_detail", false)
		tm.set_shader_parameter(&"roughness", 0.5)
		_block(spots[i] + Vector3(0, s.y * 0.5, 0), s, tm).add_to_group(&"xray")


func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _block(pos: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = mat
	body.add_child(mesh)
	add_child(body)
	return body


## Blender furniture (assets/models/furniture/<id>.glb, robot.blend text `vivi_furn`): soft, rounded toy
## pieces. Every surface gets prop_pbr_detail with the glb's colour (so it cuts the see-through hole
## around the robot like the other props); glowing parts (lamp shade, bulb, dock lights) keep their
## own emissive material. shapes: [[size, centre], ...] boxes in the piece's space. Group xray.
const FURNITURE := "res://assets/models/furniture/"


func _furniture(id: String, pos: Vector3, yaw_deg: float, shapes: Array, parent: Node = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Furniture_" + id
	body.position = pos
	body.rotation.y = deg_to_rad(yaw_deg)
	var model := (load(FURNITURE + id + ".glb") as PackedScene).instantiate() as Node3D
	body.add_child(model)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var src := m.get_active_material(0) as BaseMaterial3D
		if src == null or src.emission_enabled:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://assets/shaders/prop_pbr_detail.gdshader")
		mat.set_shader_parameter(&"tint", src.albedo_color)
		mat.set_shader_parameter(&"use_detail", false)
		mat.set_shader_parameter(&"roughness", src.roughness)
		mat.set_shader_parameter(&"clearcoat", src.clearcoat if src.clearcoat_enabled else 0.0)
		mat.set_shader_parameter(&"specular", 0.0 if src.metallic < 0.5 else 0.5)
		m.material_override = mat
	for s: Array in shapes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = s[0]
		cs.shape = bs
		cs.position = s[1]
		body.add_child(cs)
	(parent if parent else self).add_child(body)
	body.add_to_group(&"xray")
	Furniture.fit.call_deferred(body, StringName(id))  # no dead gaps: raised (sofa, bed) or on a plinth (after the level scales it)
	return body


func _water_station(pos: Vector3) -> Node3D:
	# A charging dock like a real robot vacuum's, made a little garage (human): the robot parks on the
	# pad (pos = refill point) with its nose under the roof. Dock space +X = back (against the wall),
	# opening toward -X: up-left on screen (human: "rotaciona para cima").
	var st := Node3D.new()
	st.name = "WaterStation"
	st.position = pos
	st.add_to_group(&"water_station")
	add_child(st)
	# the Blender dock (base.glb): tall rounded tower, cheeks, a roof over the nose, and a round pad
	# with a glowing ring that shows where to stop (centred on pos, the refill point)
	st.add_child((load(FURNITURE + "base.glb") as PackedScene).instantiate())
	var body := StaticBody3D.new()
	st.add_child(body)
	# solid parts [size, centre] (dock space: +X = back); the pad and the roof do not block
	for p: Array in [
		[Vector3(0.13, 0.36, 0.5), Vector3(0.33, 0.18, 0)],      # back tower (tank)
		[Vector3(0.2, 0.32, 0.045), Vector3(0.27, 0.16, 0.235)],  # side cheeks
		[Vector3(0.2, 0.32, 0.045), Vector3(0.27, 0.16, -0.235)],
	]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = p[0]
		cs.shape = bs
		cs.position = p[1]
		body.add_child(cs)
	# name on the roof, in the game's title font (Kanit, like the HUD)
	var l := Label3D.new()
	l.text = "Base"
	l.font = load(TITLE_FONT)
	l.font_size = 48
	l.outline_size = 0
	l.pixel_size = 0.0016
	l.modulate = Color(0.2, 0.2, 0.23)  # charcoal (human)
	l.shaded = false
	l.double_sided = false
	l.position = Vector3(0.27, 0.362, 0)
	l.rotation = Vector3(-PI * 0.5, PI * 0.5, 0)  # reads upright from the camera
	st.add_child(l)
	DockPad.attach(st)  # the round pad replaces the garage (human, 18/12): no solids, the node and its group stay
	return st


## Floor name painted on the floor at the patch corner that is top-left on screen, running along
## that edge (not facing the camera), white or dark with some transparency.
func _add_floor_label(text: String, patch: FloorPatch, dark: bool) -> void:
	var l: Label3D = ROOM_LABEL.new()
	l.patch = patch
	l.text = text
	l.font = load(TITLE_FONT)
	l.font_size = 64
	# always white (human: dark text vanished on wood), with a soft dark outline for the pale floors
	l.outline_size = 10
	l.outline_modulate = Color(0.12, 0.08, 0.2, 0.35)
	l.pixel_size = 0.0018
	l.modulate = Color(1, 1, 1, 0.32)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.double_sided = false
	l.shaded = false
	# text runs along -Z (up-right on screen), letter tops toward the -X edge: parallel to that wall
	l.basis = Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var inset := 0.07
	l.position = patch.position + Vector3(-patch.size.x * 0.5 + inset, 0.004, patch.size.y * 0.5 - inset)
	add_child(l)
	if patch.grass:  # trimmed lawn under the name: depth tested, above the grass, under the robot
		var sz := l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size) * l.pixel_size
		var p := l.position
		patch.clear_grass_rect.call_deferred(Rect2(p.x - 0.05, p.z - sz.x - 0.08, sz.y + 0.1, sz.x + 0.16))


func _add_label(text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = load(BODY_FONT)
	l.font_size = 48
	l.outline_size = 10
	l.modulate = Color(1, 1, 1)
	l.outline_modulate = Color(0.25, 0.15, 0.4, 0.85)
	l.pixel_size = 0.0025
	l.position = pos
	l.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	l.rotate_y(deg_to_rad(45.0))
	add_child(l)


# --- Tiny Treats test props (CC0, assets/models/tiny_treats) ----------------------------------
# A little kitchen on the back-left (Taco + Taco espinha) and a bathroom corner on the tiles, to
# judge the low-poly props next to the PBR floors. KayKit scale: 1 unit ~ 0.5 m here (chibi).
const TT := "res://assets/models/tiny_treats/"
const TT_SCALE := 0.5  # chibi props: smaller than real life so the robot reads bigger (human)
## Per-level multiplier on TT_SCALE (Fase 1: furniture 20% smaller, human). A prop row may carry a 4th
## element, its own extra multiplier (the Fase 1 bathroom sink).
var prop_scale := 1.0
## [path, position, yaw (deg)]
const TT_PROPS := [
	["kitchen/countertop_straight_A", Vector3(-3.6, 0, -2.62), 0.0],
	["kitchen/countertop_sink", Vector3(-2.6, 0, -2.62), 0.0],
	["kitchen/stove", Vector3(-1.6, 0, -2.62), 0.0],
	["kitchen/kettle", Vector3(-3.8, 0.5, -2.65), 20.0],
	["kitchen/toaster", Vector3(-3.4, 0.5, -2.7), -10.0],
	["kitchen/dishrack_plates", Vector3(-2.35, 0.5, -2.7), 0.0],
	["kitchen/table_A", Vector3(-2.4, 0, -1.55), 0.0],
	["kitchen/chair", Vector3(-2.95, 0, -1.55), 90.0],
	["kitchen/chair", Vector3(-1.85, 0, -1.55), -90.0],
	["kitchen/mug_red", Vector3(-2.5, 0.5, -1.5), 0.0],
	["bathroom/bath", Vector3(-4.45, 0, 0.1), 0.0],
	["bathroom/mat", Vector3(-3.75, 0, 0.2), 90.0],
	["bathroom/ducky", Vector3(-3.55, 0, -0.45), 35.0],
	["bathroom/slippers", Vector3(-3.7, 0, 0.8), 10.0],
	["bathroom/plant", Vector3(-4.7, 0, -0.85), 0.0],
	["bathroom/bin", Vector3(-3.4, 0, -0.8), 0.0],
]


## Prop looks: name -> [detail floor id or "", roughness, clearcoat]
const TT_LOOKS := {
	"kitchen/table_A": ["WoodFloor051", 0.0, 0.0],
	"kitchen/chair": ["WoodFloor051", 0.0, 0.0],
	"bathroom/mat": ["Carpet016", 0.0, 0.0],
	"bathroom/bath": ["", 0.12, 1.0],
	"bathroom/ducky": ["", 0.2, 1.0],
	"kitchen/countertop_straight_A": ["", 0.25, 0.6],
	"kitchen/countertop_sink": ["", 0.25, 0.6],
	"kitchen/stove": ["", 0.25, 0.6],
	"kitchen/countertop_straight_B": ["", 0.25, 0.6],
	"kitchen/fridge": ["", 0.2, 0.8],
	"kitchen/table_B": ["WoodFloor051", 0.0, 0.0],
	"kitchen/table_C": ["WoodFloor051", 0.0, 0.0],
	"bathroom/toilet": ["", 0.12, 1.0],
	"bathroom/cabinet_bathroom": ["", 0.25, 0.6],
	"bathroom/mirror": ["", 0.05, 1.0],
}
## false = the props' own flat materials (to compare)
var tt_pbr := true
var _tt_nodes: Array = []


## Small props with physics (the robot pushes them): name -> mass (kg).
const TT_SPLIT_X := ["bathroom/slippers"]

const TT_DYNAMIC := {
	"bathroom/ducky": 0.06,
	"bathroom/slippers": 0.08,
	"bathroom/bin": 0.6,
	"kitchen/mug_red": 0.25,
	"kitchen/mug_blue": 0.25,
	"kitchen/pot": 0.5,
	"bathroom/towel_stacked": 0.12,
	"bathroom/towel_blue": 0.06,
	"bathroom/towel_pink": 0.06,
	"bathroom/towel_yellow": 0.06,
	"bathroom/toilet_roll_stack": 0.1,
	"bathroom/toilet_roll": 0.04,
}


func _build_tiny_treats(props: Array = TT_PROPS) -> void:
	var holder := Node3D.new()
	holder.name = "TinyTreats"
	add_child(holder)
	for e: Array in props:
		var path: String = TT + e[0] + ".gltf"
		if not ResourceLoader.exists(path):
			push_warning("Tiny Treats missing: " + path)
			continue
		var n: Node3D = (load(path) as PackedScene).instantiate()
		if TT_SPLIT_X.has(e[0]):
			# one model of a pair (slippers): each half its own body, pushed one at a time (human)
			for side: float in [-1.0, 1.0]:
				var h: Node3D = n if side < 0.0 else (load(path) as PackedScene).instantiate()
				_tt_half(h, side)
				_tt_dynamic(holder, h, e)
				var hb := h.get_parent() as RigidBody3D
				hb.name = "%s_%d" % [hb.name, int(side)]
				hb.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
				hb.center_of_mass = h.transform * h.get_meta(&"half_center")
				_tt_nodes.append([h, e[0]])
				_tt_look(h, e[0])
			continue
		if TT_DYNAMIC.has(e[0]):
			_tt_dynamic(holder, n, e)
			_tt_nodes.append([n, e[0]])
			_tt_look(n, e[0])
			continue
		n.position = e[1]
		n.rotation_degrees.y = e[2]
		n.scale = Vector3.ONE * _tt_scale(e)
		holder.add_child(n)
		_tt_nodes.append([n, e[0]])
		_tt_look(n, e[0])
		# floor-standing props block the robot (concave: it can drive under tables and chairs)
		if (e[1] as Vector3).y < 0.01:
			for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				m.create_trimesh_collision()
				for sb: Node in m.get_children():
					if sb is StaticBody3D:
						sb.add_to_group(&"xray")  # hiding behind furniture opens the see-through hole
			var w := PropWobble.new()
			w.name = "Wobble"
			n.add_child(w)


func _tt_scale(e: Array) -> float:
	return TT_SCALE * prop_scale * (float(e[3]) if e.size() > 3 else 1.0)


func _tt_look(n: Node3D, id: String) -> void:
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		# every prop uses prop_pbr_detail (it also cuts the see-through hole around the robot); without
		# a look (or with tt_pbr off) it is just the prop's own colours, matte
		var look: Array = TT_LOOKS[id] if tt_pbr and TT_LOOKS.has(id) else ["", 0.6, 0.0]
		m.material_override = null
		var src := m.get_active_material(0) as BaseMaterial3D
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://assets/shaders/prop_pbr_detail.gdshader")
		if src and src.albedo_texture:
			mat.set_shader_parameter(&"atlas", src.albedo_texture)
		var fid: String = look[0]
		mat.set_shader_parameter(&"use_detail", fid != "")
		if fid != "":
			var base := "res://assets/textures/floors/%s/" % fid
			mat.set_shader_parameter(&"detail_albedo", load(base + "albedo.jpg"))
			mat.set_shader_parameter(&"detail_normal", load(base + "normal.jpg"))
			mat.set_shader_parameter(&"detail_rough", load(base + "rough.jpg"))
		mat.set_shader_parameter(&"roughness", look[1] if look[1] > 0.0 else 0.6)
		mat.set_shader_parameter(&"clearcoat", look[2])
		# NO specular: F0 = 0 also zeroes the grazing (Fresnel) reflection of the room probe, the bluish rim
		# on towels and plant pots (human: "tira o fresnel completamente")
		mat.set_shader_parameter(&"specular", 0.0)
		m.material_override = mat


## Switch between the PBR looks and the props' own flat materials (render script / tuning).
func set_tt_pbr(on: bool) -> void:
	tt_pbr = on
	for e: Array in _tt_nodes:
		_tt_look(e[0], e[1])


## Keep only the triangles on one side of x = 0 (the pair's halves are apart there); stores the half's
## centre (mesh space) in meta "half_center".
func _tt_half(n: Node3D, side: float) -> void:
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var src := m.mesh
		var out := ArrayMesh.new()
		var c := Vector3.ZERO
		var cn := 0
		for s in src.get_surface_count():
			var a := src.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for k in range(0, idx.size(), 3):
				var cx := (v[idx[k]].x + v[idx[k + 1]].x + v[idx[k + 2]].x) / 3.0
				if cx * side > 0.0:
					keep.append_array([idx[k], idx[k + 1], idx[k + 2]])
					c += v[idx[k]]
					cn += 1
			a[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out.surface_set_material(s, src.surface_get_material(s))
		m.mesh = out
		n.set_meta(&"half_center", m.transform * (c / maxf(cn, 1)))


## A prop as a RigidBody3D (convex hulls of its meshes): the robot bumps it around, it tips over.
func _tt_dynamic(holder: Node3D, n: Node3D, e: Array) -> void:
	var body := RigidBody3D.new()
	body.name = (e[0] as String).get_file()
	body.mass = TT_DYNAMIC[e[0]]
	body.linear_damp = 1.0  # light and slidey: easy to push off the dirt (human)
	body.angular_damp = 2.0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.35  # slides off the dirt easily (human)
	pm.bounce = 0.25
	body.physics_material_override = pm
	body.position = e[1] + Vector3(0, 0.002, 0)
	body.rotation_degrees.y = e[2]
	body.add_to_group(&"physics_prop")
	# own layer (3): the robot does not collide with it (no stop-and-go); Robot._push_props carries it
	body.collision_layer = 4
	body.collision_mask = 1 | 4
	holder.add_child(body, true)  # readable unique names (three toilet_roll bodies)
	n.scale = Vector3.ONE * _tt_scale(e)
	body.add_child(n)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var cs := CollisionShape3D.new()
		cs.shape = m.mesh.create_convex_shape(true, true)
		body.add_child(cs)
		cs.transform = body.global_transform.affine_inverse() * m.global_transform


## No dirt where the robot can't go: a navmesh-like map. Robot-sized cylinders are tested on a 4 cm grid
## (physics; pushable props ignored), the free cells are flood-filled from the robot's start (an
## enclosed pocket counts as unreachable too), then grown by a bit less than the brush radius (so
## any dirt left is surely reachable). Every patch drops the dirt outside it.
func _clear_unreachable_dirt() -> void:
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	# the level may be gone by now (level switch / reload right after loading): nothing to map
	if not is_inside_tree() or not is_instance_valid(robot):
		return
	const STEP := 0.04
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	# only this level's patches (during a switch the next level may already be in the tree)
	var patches := get_tree().get_nodes_in_group(&"floor_patch").filter(func(p: Node) -> bool: return is_ancestor_of(p))
	for p: FloorPatch in patches:
		var c := Vector2(p.global_position.x, p.global_position.z)
		lo = lo.min(c - p.size * 0.5)
		hi = hi.max(c + p.size * 0.5)
	var nx := ceili((hi.x - lo.x) / STEP)
	var nz := ceili((hi.y - lo.y) / STEP)
	var space := get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = Robot.RADIUS + 0.005
	shape.height = 0.08
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.exclude = [robot.get_rid()]
	var free := PackedByteArray()
	free.resize(nx * nz)
	for j in nz:
		for i in nx:
			q.transform = Transform3D(Basis(), Vector3(lo.x + (i + 0.5) * STEP, 0.055, lo.y + (j + 0.5) * STEP))
			var ok := 1
			for h in space.intersect_shape(q, 8):
				if not (h.collider is RigidBody3D):
					ok = 0
					break
			free[j * nx + i] = ok
	# flood fill from the robot (BFS), then grow 3 cells (12 cm < the 17 cm brush)
	var dist := PackedInt32Array()
	dist.resize(nx * nz)
	dist.fill(-1)
	var start := Vector2i(int((robot.global_position.x - lo.x) / STEP), int((robot.global_position.z - lo.y) / STEP))
	var queue: Array[int] = []
	var s := clampi(start.y, 0, nz - 1) * nx + clampi(start.x, 0, nx - 1)
	dist[s] = 0
	queue.append(s)
	var head := 0
	while head < queue.size():
		var k := queue[head]
		head += 1
		var ki := k % nx
		var kj := k / nx
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var a := ki + d.x
			var b := kj + d.y
			if a < 0 or b < 0 or a >= nx or b >= nz:
				continue
			var n := b * nx + a
			if dist[n] != -1:
				continue
			if dist[k] == 0 and free[n] == 1:
				dist[n] = 0  # still inside the drivable area
			elif dist[k] < 3:
				dist[n] = dist[k] + 1  # brush reach past the edge of the drivable area
			else:
				continue
			queue.append(n)
	# smooth, organic edge (human: no square steps): bilinear blend of the cell distances (unreached
	# = 4), reachable below 3, with a little noise so the line wobbles like a real dirt edge
	var wob := FastNoiseLite.new()
	wob.frequency = 18.0
	var cell := func(i: int, j: int) -> float:
		if i < 0 or j < 0 or i >= nx or j >= nz:
			return 4.0
		var v := dist[j * nx + i]
		return 4.0 if v == -1 else float(v)
	# no dirt under the dock (human: the last bits hid under it): its footprint is off the map
	var no_dirt: Array[Rect2] = []
	for st: Node3D in get_tree().get_nodes_in_group(&"water_station"):
		no_dirt.append(Rect2(st.global_position.x - DockPad.PAD_R, st.global_position.z - DockPad.PAD_R, DockPad.PAD_R * 2.0, DockPad.PAD_R * 2.0))
	var reach := func(w: Vector2) -> bool:
		for r: Rect2 in no_dirt:
			if r.has_point(w):
				return false
		var fx := (w.x - lo.x) / STEP - 0.5
		var fz := (w.y - lo.y) / STEP - 0.5
		var i := floori(fx)
		var j := floori(fz)
		var u := fx - i
		var v := fz - j
		var d: float = lerpf(lerpf(cell.call(i, j), cell.call(i + 1, j), u), lerpf(cell.call(i, j + 1), cell.call(i + 1, j + 1), u), v)
		return d + wob.get_noise_2d(w.x, w.y) * 0.35 < 3.0
	for p: FloorPatch in patches:
		p.clear_unreachable_with(reach, no_dirt)
