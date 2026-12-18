class_name RobotModel
extends Node3D
## The robot's visual body from Blender (assets/models/robot/robot.glb, source in
## assets/models/robot/blend/robot.blend). Robot builds it under its visual pivot when
## Robot.USE_MODEL is on (the old procedural lathe body stays in robot.gd behind that toggle).
##
## Parts are named mesh nodes; their materials are set here so the game shaders keep working:
## Screen (top_screen), Visor (visor_eyes), VisorGlass (glass_cover), GaugeTrack (rounded_band),
## GaugeWater (water_gauge). Speaker grilles (both sides) are holes in the shell maps; the empty
## `Speaker` (right side) anchors speech bubbles. Shell and Bumper keep the baked maps (albedo = soft AO
## in white, roughness, normal) and take the skin colour as albedo_color (the texture multiplies it).
##
## Rig: root > body > top. `pose()` squashes/stretches the body bone (volume kept) and gives the
## top bone a lagging spring (follow-through), driven by Robot._animate_body's spring.

const SCENE := preload("res://assets/models/robot/robot.glb")
const ROUNDED_BAND := preload("res://assets/shaders/rounded_band.gdshader")
const VISOR_EYES := preload("res://assets/shaders/visor_eyes.gdshader")
const WATER_GAUGE := preload("res://assets/shaders/water_gauge.gdshader")
const TOP_SCREEN := preload("res://assets/shaders/top_screen.gdshader")
const GLASS := preload("res://assets/materials/vidro.tres")

## Band sizes in metres (UV is length-proportional), measured in Blender when the bands were built.
const VISOR_SIZE := Vector2(0.17624, 0.0673)
const VISOR_GLASS_SIZE := Vector2(0.17624, 0.06901)
const VISOR_FRAME_SIZE := Vector2(0.18624, 0.07733)
const GAUGE_TRACK_SIZE := Vector2(0.26714, 0.02868)  # top layout v3: ring out at r 0.110..0.138 (vivi_top)
const GAUGE_WATER_SIZE := Vector2(0.2597, 0.02251)
const SCREEN_RADIUS := 0.0556  # top display 20% smaller (was 0.0695)
const VENTS := preload("res://assets/shaders/vents.gdshader")
const VENT_SIZE := Vector2(0.092, 0.02676)  ## rear vent band as modelled (Blender text `vivi_vents`)
const VENT_SPREAD := 2.9  ## the band is wrapped this many times wider round the wall (human: as wide as the gauge ring)
const VENT_RISE := 1.55  ## the band grows this much taller, upward from its bottom edge (human: rows further apart)

var vent_mat: ShaderMaterial
var _heat := 0.0
var _heat_want := 0.0

## Accessories (assets/models/accessories/<slot>_<id>.glb, Blender text `vivi_acc`): one per slot, worn on
## the rig's top bone (empties SlotAntenna at the back top edge, SlotHat on the lid centre).
const ACCESSORIES := {
	&"antena": [&"bola", &"bola1", &"bola2", &"bola3", &"bola4", &"bola5", &"bola6", &"bola7", &"bola8",
		&"bola9", &"bola10", &"bola11", &"bola12", &"bola13", &"bola14", &"bola15", &"pato", &"estrela",
		&"bandeira_brasil", &"bandeira_japao", &"bandeira_portugal", &"bandeira_italia", &"bandeira_franca",
		&"bandeira_alemanha", &"bandeira_argentina", &"bandeira_corrida", &"bandeira_vermelha", &"bandeira_azul",
		&"bandeira_amarela", &"bandeira_arco_iris"],  # bola1..15: the billiard set; bandeira_*: flags (RobotFlag)
	&"chapeu": [&"bone", &"bone_aba", &"cartola", &"festa", &"natal", &"pato", &"baloes"],
	# oculos (sol, redondo, natacao) and bigode (classico) taken out of the menus (human: they read badly);
	# their glbs, names and mounts stay for later
	&"frente": [&"gravata"],
	&"traseira": [&"aerofolio"],
	&"asas": [&"anjo", &"aviao"],  # morcego out of the menus (human did not like it; glb kept)
}
## Display names (pt-BR) per slot and id, for the customization screen (RobotModel.catalog()).
const ACCESSORY_NAMES := {
	&"antena": {&"bola": "Bolinha", &"bola1": "Bola 1", &"bola2": "Bola 2", &"bola3": "Bola 3", &"bola4": "Bola 4",
		&"bola5": "Bola 5", &"bola6": "Bola 6", &"bola7": "Bola 7", &"bola8": "Bola 8", &"bola9": "Bola 9",
		&"bola10": "Bola 10", &"bola11": "Bola 11", &"bola12": "Bola 12", &"bola13": "Bola 13", &"bola14": "Bola 14",
		&"bola15": "Bola 15", &"pato": "Patinho", &"estrela": "Estrela",
		&"bandeira_brasil": "Bandeira do Brasil", &"bandeira_japao": "Bandeira do Japão", &"bandeira_portugal": "Bandeira de Portugal",
		&"bandeira_italia": "Bandeira da Itália", &"bandeira_franca": "Bandeira da França", &"bandeira_alemanha": "Bandeira da Alemanha",
		&"bandeira_argentina": "Bandeira da Argentina", &"bandeira_corrida": "Bandeira quadriculada", &"bandeira_vermelha": "Bandeira vermelha",
		&"bandeira_azul": "Bandeira azul", &"bandeira_amarela": "Bandeira amarela", &"bandeira_arco_iris": "Bandeira arco-íris"},
	&"chapeu": {&"bone": "Boné", &"bone_aba": "Boné aba reta", &"cartola": "Cartola", &"festa": "Chapéu de festa", &"natal": "Gorro de Natal",
		&"pato": "Pato de borracha", &"baloes": "Balões"},
	&"oculos": {&"sol": "Óculos de sol", &"redondo": "Óculos redondos", &"natacao": "Óculos de natação"},
	&"bigode": {&"classico": "Bigodão"},
	&"frente": {&"gravata": "Gravata-borboleta"},
	&"traseira": {&"aerofolio": "Aerofólio"},
	&"asas": {&"anjo": "Asas de anjo", &"aviao": "Asas de avião", &"morcego": "Asas de morcego"},
}
const SLOT_NAMES := {&"antena": "Antena", &"chapeu": "Chapéu", &"oculos": "Óculos", &"bigode": "Bigode", &"frente": "Frente",
	&"traseira": "Traseira", &"asas": "Asas"}
## Every accessory is worn this big (human: 2x; the top layout v3 leaves room for it).
const ACCESSORY_SCALE := 2.0
## Slots that sit on the face / front are fitted to the visor and the bumper: worn at their modelled size.
const SLOT_SCALE := {&"oculos": 1.0, &"bigode": 1.0, &"frente": 1.3, &"traseira": 1.0, &"asas": 1.0}
## Where a slot can sit, in display order: mount id -> the rig empty (robot.glb). The antenna goes left,
## centre (back, past the gauge ring) or right (between the ring's ends and the grilles).
const MOUNTS := {&"antena": {&"left": "SlotAntenna_left", &"center": "SlotAntenna_center", &"right": "SlotAntenna_right"},
	&"chapeu": {&"center": "SlotHat"}, &"oculos": {&"center": "SlotFace"}, &"bigode": {&"center": "SlotFace"},
	&"frente": {&"center": "SlotFront"}, &"traseira": {&"center": "SlotBack"}, &"asas": {&"center": "SlotWings"}}
## Mounts robot.glb does not carry: made in code next to SlotHat (same bone), at this offset from it (m).
const CODE_SLOTS := {"SlotFace": Vector3(0, -0.0323, -0.162), "SlotFront": Vector3(0, -0.0803, -0.175),
	"SlotBack": Vector3(0, -0.0123, 0.125), "SlotWings": Vector3(0, -0.0453, 0.01)}  # vivi_acc2 BACK_O / WINGS_O
const MOUNT_NAMES := {&"left": "Esquerda", &"center": "Centro", &"right": "Direita"}
var accessory := {&"antena": null, &"chapeu": null, &"oculos": null, &"bigode": null, &"frente": null, &"traseira": null, &"asas": null}  ## current id per slot (null = none)
var mount := {&"antena": &"center", &"chapeu": &"center", &"oculos": &"center", &"bigode": &"center", &"frente": &"center", &"traseira": &"center", &"asas": &"center"}  ## current mount per slot
var _slots := {}  ## slot -> mount -> empty
var _worn := {}
var _xform := {}  ## slot -> {offset, yaw, scale}: the customizer's fine tune of the worn accessory
var _pop := {}    ## slot -> the pop-in tween (a fine tune during it retargets it)
## Antennas: each worn instance gets an AntennaSpring (scripts/robot/antenna_spring.gd): SpringBoneSimulator3D
## on its Seg1 > Seg2 > Seg3 > Tip chain, floppy, world-space (drive / circles / stops / hops move it).
var _multi := {}  ## slot -> [mounts] while worn on several at once (set_accessory_mounts)
## Hat on a hop (cartoon ballistics): the hat rides the lid until the lid drops away faster than the hat's
## own soft gravity HAT_G (the top of a hop), then it flies on its own, kicked up by HAT_LAUNCH x the lid's
## upward speed: it pops clearly off, hangs, and lands a beat after the robot with a squash that settles.
## It counter-tilts against the body's pitch (body leans forward -> hat leans back) on a lagging spring,
## more while it floats, and trails sideways travel.
const HAT_G := 4.0           ## m/s^2: the hat's floaty gravity (less than the hop's fall: it hangs)
const HAT_LAUNCH := 0.65     ## m/s: the pop's upward speed (the lid's recent peak speed, capped to this)
const HAT_MAX := 0.09        ## m, highest it can float above the lid
const HAT_COUNTER := 1.4     ## counter-tilt: x the body's pitch / roll change (on top of staying level)
const HAT_TILT_K := 300.0    ## tilt spring (lags and overshoots)
const HAT_TILT_C := 13.0
var _hat_pivot: Node3D
var _hat_h := 0.0
var _hat_y := 0.0   ## world height of the flying hat
var _hat_yv := 0.0
var _hat_vpeak := 0.0  ## the lid's recent peak upward speed (the stretch snap is one frame)
var _hat_tilt := Vector2.ZERO
var _hat_tilt_v := Vector2.ZERO
var _hat_rest_up := Vector3.UP  ## world up seen from the mount at rest (the mount may sit tilted)
var _hat_sq := 0.0
var _hat_sq_v := 0.0
var _hat_p := Vector3.ZERO
var _hat_v := Vector3.ZERO
var _hat_init := false
var _hat_level_ref: Node3D  ## null in game (the hat keeps WORLD level); the preview's holder in the customizer

var shell_mat: StandardMaterial3D
## The body look (assets/shaders/robot_body.gdshader on the Shell): three independent choices.
const ROBOT_BODY := preload("res://assets/shaders/robot_body.gdshader")
var body_mat: ShaderMaterial
var body := {"color": Color(0.55, 0.3, 0.93), "finish": &"plastico", "pattern": &"lisa", "color2": null}  ## color2: Cor 2 or null (follows Cor 1)
## Body-coloured accessory parts (the spoiler's wing): one material following set_body's colour and finish.
var _acc_body_mat := StandardMaterial3D.new()
var _acc_stripe_mat := StandardMaterial3D.new()  ## accessory accents in a lighter tint of the body colour
## Body colours, in display order: id -> [colour, pt-BR name].
const BODY_COLORS := {
	&"roxo": [Color(0.55, 0.3, 0.93), "Roxo"], &"lilas": [Color(0.78, 0.68, 1.0), "Lilás"],
	&"rosa": [Color(1.0, 0.45, 0.68), "Rosa"], &"vermelho": [Color(0.92, 0.22, 0.25), "Vermelho"],
	&"laranja": [Color(1.0, 0.55, 0.2), "Laranja"], &"amarelo": [Color(1.0, 0.82, 0.2), "Amarelo"],
	&"menta": [Color(0.4, 0.9, 0.7), "Menta"], &"verde": [Color(0.3, 0.68, 0.36), "Verde"],
	&"azul": [Color(0.25, 0.55, 1.0), "Azul"], &"marinho": [Color(0.16, 0.22, 0.5), "Azul-marinho"],
	&"branco": [Color(0.95, 0.93, 0.9), "Branco"], &"cinza": [Color(0.55, 0.56, 0.6), "Cinza"],
	&"preto": [Color(0.16, 0.16, 0.19), "Preto"],
}
## Finishes: id -> {name (pt-BR), shader params} or {name, shader: file in assets/shaders/robot_finishes/}.
const FINISHES := {
	&"fosco": {"name": "Fosco", "roughness": 0.72, "metallic": 0.0, "specular": 0.35, "clearcoat": 0.0, "clearcoat_roughness": 0.5, "brushed": 0.0, "rim": 0.2},
	&"plastico": {"name": "Plástico", "roughness": 0.3, "metallic": 0.0, "specular": 0.6, "clearcoat": 0.55, "clearcoat_roughness": 0.18, "brushed": 0.0, "rim": 0.12},
	&"metal": {"name": "Metal", "roughness": 0.36, "metallic": 0.75, "specular": 0.5, "clearcoat": 0.15, "clearcoat_roughness": 0.1, "brushed": 1.0, "rim": 0.0},
	# special finishes (thinner VFX session): their own shader over the same maps + body_color; the pattern
	# does not apply to them (they are the look)
	&"desenho": {"name": "Desenho", "shader": "desenho"}, &"brinquedo": {"name": "Brinquedo", "shader": "brinquedo"},
	&"vidro": {"name": "Vidro", "shader": "vidro"}, &"gelinho": {"name": "Gelinho", "shader": "gelinho"},
	&"gotinha": {"name": "Gotinha", "shader": "gotinha"}, &"geleia": {"name": "Geleia", "shader": "geleia"},
	&"espelho": {"name": "Espelho", "shader": "espelho"}, &"holo": {"name": "Holo", "shader": "holo"},
	&"holo2": {"name": "Holo prisma", "shader": "holo2"}, &"holo3": {"name": "Holo noturno", "shader": "holo3"},  # human: more holo kinds
	&"neon": {"name": "Neon", "shader": "neon"},
	&"liquido": {"name": "Líquido", "shader": "liquido"}, &"raios": {"name": "Raios", "shader": "raios"},  # human: glass with sloshing liquid / plasma globe
	&"espelhinhos": {"name": "Espelhinhos", "shader": "espelhinhos"},  # human: disco ball
}
## Patterns: id -> [shader mode, pt-BR name, special]. Each one is tinted from the body colour; special = the
## animated / world-space "super" looks (the customizer may group them).
const PATTERNS := {
	&"lisa": [0, "Lisa"], &"bolinhas": [1, "Bolinhas"], &"listras": [2, "Listras"], &"xadrez": [3, "Xadrez"],
	&"camuflado": [4, "Camuflado"], &"salpicado": [5, "Salpicado"],
	&"galaxia": [6, "Galáxia estrelada", true], &"galaxia_nebula": [7, "Galáxia nébula", true],
	&"listras_andam": [8, "Listras que andam", true], &"fogo": [9, "Fogo", true], &"arco_iris": [10, "Arco-íris", true],
	&"lava": [11, "Lava", true],
}
var dark_mat: StandardMaterial3D   ## bumper (baked AO, skin trim colour)
var screen_mat: ShaderMaterial
var visor_mat: ShaderMaterial
var water_mat: ShaderMaterial
var gauge_track: ShaderMaterial
var trim_mats: Array[ShaderMaterial] = []
var _plain_trim: StandardMaterial3D  # bezel, base
## Right speaker grille (empty `Speaker` on the rig's top bone, follows squash): anchor speech bubbles here.
var speaker_anchor: Node3D

var _skel: Skeleton3D
var _b_body := -1
var _b_top := -1
var _top_lean := Vector2.ZERO        # follow-through spring of the top bone
var _top_lean_v := Vector2.ZERO
var _top_sq := 0.0
var _top_sq_v := 0.0
const TOP_K := 90.0                  ## softer than the body spring: it lags and overshoots
const TOP_C := 7.0


func _init() -> void:
	name = "Model"
	var scene := SCENE.instantiate()
	add_child(scene)
	var skels := scene.find_children("*", "Skeleton3D", true, false)
	_skel = skels[0] if skels.size() > 0 else null
	if _skel:
		_b_body = _skel.find_bone("body")
		_b_top = _skel.find_bone("top")

	var shell := _mesh(scene, "Shell")
	shell_mat = (_surface_mat(shell) as StandardMaterial3D).duplicate()
	shell_mat.roughness = 1.0            # the baked map carries it (0.3 satin, rougher seams)
	shell_mat.metallic = 0.0
	shell_mat.metallic_specular = 0.6
	shell_mat.clearcoat_enabled = true   # soft lacquer sheen over a satin toy plastic
	shell_mat.clearcoat = 0.55
	shell_mat.clearcoat_roughness = 0.18
	shell_mat.rim_enabled = true
	shell_mat.rim = 0.12
	shell_mat.rim_tint = 0.6
	shell.material_override = shell_mat
	# the body look (colour x finish x pattern, set_body) is one shader over the same baked maps; shell_mat
	# stays as the map holder (Robot / the customizer still write its albedo_color: set_skin mirrors it)
	body_mat = ShaderMaterial.new()
	body_mat.shader = ROBOT_BODY
	body_mat.set_shader_parameter(&"ao_map", shell_mat.albedo_texture)
	body_mat.set_shader_parameter(&"normal_map", shell_mat.normal_texture)
	body_mat.set_shader_parameter(&"rough_map", shell_mat.roughness_texture)
	shell.material_override = body_mat
	set_body(body.color, body.finish, body.pattern)

	var bumper := _mesh(scene, "Bumper")
	dark_mat = (_surface_mat(bumper) as StandardMaterial3D).duplicate()
	# soft matte black rubber (the rings that protect the furniture)
	dark_mat.roughness = 0.88
	dark_mat.metallic = 0.0
	dark_mat.metallic_specular = 0.25
	dark_mat.clearcoat_enabled = false
	bumper.material_override = dark_mat

	_plain_trim = StandardMaterial3D.new()
	_plain_trim.roughness = 0.38
	_plain_trim.clearcoat_enabled = true
	_plain_trim.clearcoat = 0.3
	_mesh(scene, "ScreenBezel").material_override = _plain_trim
	_mesh(scene, "Base").material_override = _plain_trim
	speaker_anchor = scene.find_child("Speaker", true, false) as Node3D


	screen_mat = ShaderMaterial.new()
	screen_mat.shader = TOP_SCREEN
	screen_mat.set_shader_parameter(&"radius_m", SCREEN_RADIUS)
	_mesh(scene, "Screen").material_override = screen_mat

	var frame_mat := _band(VISOR_FRAME_SIZE, 0.0155)
	frame_mat.set_shader_parameter(&"grain", 0.0)  # smooth bezel: the grain sparkled through the glass
	frame_mat.set_shader_parameter(&"roughness", 0.35)
	_mesh(scene, "VisorFrame").material_override = frame_mat

	visor_mat = ShaderMaterial.new()
	visor_mat.shader = VISOR_EYES
	visor_mat.set_shader_parameter(&"size_m", VISOR_SIZE)
	visor_mat.set_shader_parameter(&"radius_m", 0.010)
	_mesh(scene, "Visor").material_override = visor_mat

	var glass := GLASS.duplicate() as ShaderMaterial
	glass.set_shader_parameter(&"size_m", VISOR_GLASS_SIZE)
	glass.set_shader_parameter(&"radius_m", 0.010)
	glass.set_shader_parameter(&"glint", 0.0)  # no painted streak: real reflections only (SSR + probe)
	var vg := _mesh(scene, "VisorGlass")
	vg.visible = true
	vg.material_override = glass

	gauge_track = _band(GAUGE_TRACK_SIZE, 0.010)
	trim_mats.erase(gauge_track)  # dark shell colour, not the black trim (Robot.set_skin)
	_mesh(scene, "GaugeTrack").material_override = gauge_track
	water_mat = ShaderMaterial.new()
	water_mat.shader = WATER_GAUGE
	water_mat.set_shader_parameter(&"size_m", GAUGE_WATER_SIZE)
	water_mat.set_shader_parameter(&"radius_m", 0.008)
	_mesh(scene, "GaugeWater").material_override = water_mat

	var vents := scene.find_child("Vents", true, false) as MeshInstance3D
	if vents:
		vent_mat = ShaderMaterial.new()
		vent_mat.shader = VENTS
		_widen_vents(vents)
		vent_mat.set_shader_parameter(&"size_m", Vector2(VENT_SIZE.x * VENT_SPREAD, VENT_SIZE.y * VENT_RISE))
		vent_mat.set_shader_parameter(&"cols", int(round(2.0 * VENT_SPREAD)))  # half as many, wider slots (human)
		vent_mat.set_shader_parameter(&"gap_y", 0.0024)  # about twice the gap between rows
		vents.material_override = vent_mat
	_slots = {}
	for s: StringName in MOUNTS:
		_slots[s] = {}
		for m: StringName in MOUNTS[s]:
			var node: Node3D = scene.find_child(MOUNTS[s][m], true, false)
			if node == null and CODE_SLOTS.has(MOUNTS[s][m]):
				node = scene.find_child(MOUNTS[s][m], true, false)
				var hat := scene.find_child("SlotHat", true, false) as Node3D
				if node == null and hat:
					node = Node3D.new()
					node.name = MOUNTS[s][m]
					node.transform = hat.transform.translated_local(CODE_SLOTS[MOUNTS[s][m]])
					hat.get_parent().add_child(node)
			_slots[s][m] = node
	lights = RobotLights.new()  # visor glow, flashlight, LED skirt (dark places)
	add_child(lights)


## Wear accessory `id` in `slot` (&"antena" / &"chapeu"; ids in ACCESSORIES), or nothing with null, on the
## slot's current mount. It pops in with a little overshoot, ACCESSORY_SCALE big. Visual only: no collision.
func set_accessory(slot: StringName, id: Variant) -> void:
	if not ACCESSORIES.has(slot):
		return
	for h: Node in _worn.get(slot, []):
		h.queue_free()
	_worn.erase(slot)
	_pop.erase(slot)
	if slot == &"chapeu":
		_hat_pivot = null
	accessory[slot] = id
	if id == null:
		return
	var path := "res://assets/models/accessories/%s_%s.glb" % [slot, id]
	if not ResourceLoader.exists(path):
		push_warning("RobotModel: no accessory " + path)
		accessory[slot] = null
		return
	var holders: Array[Node3D] = []
	var tweens: Array[Tween] = []
	for where: StringName in worn_mounts(slot):
		var at := (_slots.get(slot, {}) as Dictionary).get(where) as Node3D
		if at == null:
			continue
		var inst := (load(path) as PackedScene).instantiate() as Node3D
		_apply_fabrics(inst)
		if slot == &"traseira" or slot == &"antena" or slot == &"chapeu" or slot == &"asas":
			_paint_body_parts(inst)
		var holder := Node3D.new()  # the pop scale + the customizer's fine tune
		holder.name = "Accessory_%s_%s" % [slot, where]
		holder.set_meta(&"mount", where)
		var pivot := Node3D.new()   # the antenna's squash boing / the hat's lift
		pivot.name = "Pivot"
		pivot.add_child(inst)
		holder.add_child(pivot)
		# motion helpers (each a child of the pivot after inst, so inst's nodes are ready first)
		if slot == &"antena":
			var spring := AntennaSpring.new()
			if String(id).begins_with("bandeira_"):  # a flag pole stands up (human): stiff, little air pull
				spring.stiffness = 1.2
				spring.air = 0.03
				spring.air_max = 0.1
			if spring.setup(inst):
				pivot.add_child(spring)
			if String(id).begins_with("bandeira_"):
				var flag := RobotFlag.new()
				if flag.setup(inst, StringName(String(id).trim_prefix("bandeira_"))):
					pivot.add_child(flag)
		elif slot == &"chapeu" and id == &"baloes":
			var strings := BalloonStrings.new()
			if strings.setup(inst):
				pivot.add_child(strings)
		elif slot == &"asas":
			var flap := WingFlap.new()
			if flap.setup(inst):
				pivot.add_child(flap)
		at.add_child(holder)
		holders.append(holder)
		if slot == &"chapeu":
			_hat_pivot = pivot
			_hat_h = 0.0
			_hat_yv = 0.0
			_hat_init = false
	if holders.is_empty():
		return
	_worn[slot] = holders
	_xform[slot] = {"offset": Vector2.ZERO, "yaw": 0.0, "scale": 1.0}
	_place(slot)
	for holder in holders:
		var target := holder.scale
		holder.scale = Vector3.ONE * 0.01
		var tw := holder.create_tween()
		tw.tween_property(holder, ^"scale", target, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tweens.append(tw)
	_pop[slot] = tweens


## The mounts a slot's accessory is worn on now: set_accessory_mounts' list, else [mount[slot]].
func worn_mounts(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for m: StringName in _multi.get(slot, [mount.get(slot, &"center")]):
		out.append(m)
	return out



## Customizer fine tune of the worn accessory in `slot`, on top of its mount: `offset` = metres on the robot's
## top (x right, y forward), `yaw_deg` about the robot's up, `scale` a multiplier of the slot's size,
## `stretch` an extra (width, height, depth) multiplier (a Vector2 is read as (w, h, w)), `lift` metres up.
## Applied on the pop holder, under the antenna spring / hat hop pivots, so those keep working. Paired items
## (asas: one glb with a left and a right part) work per side and MIRRORED: each side scales about its own
## root at the body wall, offset.x moves both outward, the yaw turns them opposite ways. set_accessory resets
## it (call this after it). Worn on two mounts (set_accessory_mounts), the right one gets it mirrored.
## Visual only.
func set_accessory_transform(slot: StringName, offset: Vector2, yaw_deg: float, scale_mult: float, stretch: Variant = Vector3.ONE, lift := 0.0) -> void:
	var st := Vector3.ONE
	if stretch is Vector2:
		st = Vector3(stretch.x, stretch.y, stretch.x)
	elif stretch is Vector3:
		st = stretch
	_xform[slot] = {"offset": offset, "yaw": yaw_deg, "scale": scale_mult, "stretch": st, "lift": lift}
	if not _worn.has(slot):
		return
	for tw: Tween in _pop.get(slot, []):
		if tw != null and tw.is_valid() and tw.is_running():
			tw.kill()
	_place(slot)


## {offset: Vector2, yaw: float (deg), scale: float, stretch: Vector3, lift: float} of a slot (defaults when
## nothing was set).
func accessory_transform(slot: StringName) -> Dictionary:
	var d := (_xform.get(slot, {"offset": Vector2.ZERO, "yaw": 0.0, "scale": 1.0}) as Dictionary).duplicate()
	if not d.has("stretch"):
		d["stretch"] = Vector3.ONE
	if not d.has("lift"):
		d["lift"] = 0.0
	return d


## Puts the slot's holders where its fine tune says, in each mount's own frame (the mounts can be tilted).
func _place(slot: StringName) -> void:
	var x := accessory_transform(slot)
	var st: Vector3 = x.stretch
	var s := float(x.scale)
	var lift := float(x.lift)
	var base: float = SLOT_SCALE.get(slot, ACCESSORY_SCALE)
	var mirrored := _multi.has(slot)
	for holder: Node3D in _worn.get(slot, []):
		var at := holder.get_parent() as Node3D
		if at == null:
			continue
		# the robot's frame seen from the mount (rest pose): Godot forward is -Z
		var rel := (global_transform.affine_inverse() * at.global_transform).basis.orthonormalized() if at.is_inside_tree() and is_inside_tree() else Basis()
		var inv := rel.inverse()
		var off: Vector2 = x.offset
		var yaw := float(x.yaw)
		if mirrored and holder.get_meta(&"mount", &"") == &"right":
			off.x = -off.x
			yaw = -yaw
		if slot == &"asas":
			# paired: the holder stays put, each side moves / turns / scales mirrored about its own root
			holder.position = Vector3.ZERO
			holder.basis = Basis()
			holder.scale = Vector3.ONE * base
			_pair_sides(holder, off / base, yaw, lift / base, st * s)
			continue
		holder.position = inv * Vector3(off.x, lift, -off.y)
		holder.basis = Basis(inv * Vector3.UP, deg_to_rad(yaw))
		holder.scale = st * base * s


## Paired items: the glb's parts are split by side (x < 0 / x > 0); each side's root is the point nearest the
## body's centre line (a hinge's origin, or a panel's inner edge). Per side, about that root: scale `sc`,
## turn by `yaw_deg` (the left side the other way), then move `off.x` OUTWARD, `off.y` forward, `lift` up (all
## in the holder's units). The flapping hinges keep their size through WingFlap (meta "side_scale").
func _pair_sides(holder: Node3D, off: Vector2, yaw_deg: float, lift: float, sc: Vector3) -> void:
	var pivot_node := holder.get_node_or_null(^"Pivot")
	if pivot_node == null or pivot_node.get_child_count() == 0:
		return
	var root := pivot_node.get_child(0) as Node3D
	if root and root.get_child_count() == 1 and root.get_child(0) is Node3D and not (root.get_child(0) is MeshInstance3D):
		root = root.get_child(0) as Node3D  # the glb's own root empty (acc_asas_*)
	var parts: Array[Node3D] = []
	for c in root.get_children():
		if c is Node3D:
			parts.append(c)
	var piv := {-1: Vector3.ZERO, 1: Vector3.ZERO}
	var best := {-1: INF, 1: INF}
	for c in parts:
		if not c.has_meta(&"rest_xf"):
			c.set_meta(&"rest_xf", c.transform)
		var rest: Transform3D = c.get_meta(&"rest_xf")
		var p := rest.origin
		var ctr := p
		if c is MeshInstance3D and (c as MeshInstance3D).mesh:
			var bb := (c as MeshInstance3D).get_aabb()
			ctr = rest * bb.get_center()
			var lc := bb.get_center()
			p = rest * Vector3(bb.position.x if ctr.x > 0.0 else bb.end.x, lc.y, lc.z)
		var side := 1 if ctr.x >= 0.0 else -1
		c.set_meta(&"side", side)
		if absf(p.x) < best[side]:
			best[side] = absf(p.x)
			piv[side] = p
	for c in parts:
		var rest: Transform3D = c.get_meta(&"rest_xf")
		var side := int(c.get_meta(&"side"))
		var pp: Vector3 = piv[side]
		var turn := Basis(Vector3.UP, deg_to_rad(yaw_deg) * float(side))
		var move := Vector3(off.x * float(side), lift, -off.y)
		c.transform = Transform3D(turn, pp + move) * Transform3D(Basis.from_scale(sc), Vector3.ZERO) * Transform3D(Basis(), -pp) * rest
		c.set_meta(&"side_basis", turn * Basis.from_scale(sc))


## Move a slot's accessory to another mount (MOUNTS[slot]: &"left" / &"center" / &"right" for the
## antenna); it is put on again there (one instance: this also ends set_accessory_mounts).
func set_accessory_mount(slot: StringName, where: StringName) -> void:
	if not MOUNTS.has(slot) or not (MOUNTS[slot] as Dictionary).has(where):
		return
	if mount[slot] == where and not _multi.has(slot):
		return
	_multi.erase(slot)
	mount[slot] = where
	_rewear(slot)


## Wear the slot's accessory on several mounts at once, one instance each (each antenna with its own spring):
## set_accessory_mounts(&"antena", [&"left", &"right"]) = the "Duas" option. One mount = set_accessory_mount.
## mount[slot] becomes the first one. Unknown mounts are skipped.
func set_accessory_mounts(slot: StringName, where: Array) -> void:
	if not MOUNTS.has(slot):
		return
	var list: Array[StringName] = []
	for w: Variant in where:
		var m := StringName(str(w))
		if (MOUNTS[slot] as Dictionary).has(m) and not list.has(m):
			list.append(m)
	if list.is_empty():
		return
	if list.size() == 1:
		set_accessory_mount(slot, list[0])
		return
	if _multi.get(slot, []) == list:
		return
	_multi[slot] = list
	mount[slot] = list[0]
	_rewear(slot)


func _rewear(slot: StringName) -> void:
	var keep: Dictionary = accessory_transform(slot)
	set_accessory(slot, accessory[slot])
	set_accessory_transform(slot, keep.offset, keep.yaw, keep.scale)


## The mounts a slot offers, in display order: [{id, name (pt-BR)}, ...].
static func mounts(slot: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: StringName in MOUNTS.get(slot, {}):
		out.append({"id": m, "name": MOUNT_NAMES.get(m, String(m))})
	return out


## The accessory list for menus, in display order: [{slot, id, name (pt-BR), scene (glb path), mounts}, ...],
## one slot or every slot. Add an accessory = its glb + one id in ACCESSORIES + its name in ACCESSORY_NAMES.
static func catalog(slot: StringName = &"") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: StringName in ACCESSORIES:
		if slot != &"" and s != slot:
			continue
		for id: StringName in ACCESSORIES[s]:
			out.append({"slot": s, "id": id, "name": ACCESSORY_NAMES[s].get(id, String(id)),
				"scene": "res://assets/models/accessories/%s_%s.glb" % [s, id], "mounts": (MOUNTS[s] as Dictionary).keys()})
	return out


## Fabric looks for the hats (Blender materials "Fab_<kind>_<colour>", text `vivi_acc` HAT_FABRIC): matte,
## low specular, a subtle procedural weave/nap normal (object-space triplanar), rim sheen on felt/velvet/fur,
## a little subsurface on fur. [roughness, specular, rim (sheen), normal kind, normal strength, subsurface]
const FABRIC := {
	"twill": [0.85, 0.2, 0.0, "twill", 0.25, 0.0], "thread": [0.8, 0.2, 0.0, "", 0.0, 0.0],
	"felt": [0.92, 0.15, 0.35, "nap", 0.25, 0.0], "satin": [0.45, 0.35, 0.1, "", 0.0, 0.0],
	"paper": [0.92, 0.2, 0.0, "nap", 0.12, 0.0], "glitter": [0.5, 0.45, 0.0, "glitter", 1.0, 0.0],
	"velvet": [0.8, 0.22, 0.12, "nap", 0.35, 0.0], "fur": [0.95, 0.1, 0.0, "fur", 0.7, 0.0],
	"rubber": [0.5, 0.35, 0.05, "", 0.0, 0.0],
}
static var _fabric_mats := {}
static var _fabric_normals := {}


static func _fabric_normal(kind: String) -> Texture2D:
	if _fabric_normals.has(kind):
		return _fabric_normals[kind]
	var tex: Texture2D
	if kind == "twill":  # diagonal ribs, 8 per tile
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGB8)
		for y in n:
			for x in n:
				var ph := TAU * 8.0 * float(x + y) / n
				var d := cos(ph) * 0.5  # slope of the rib across the diagonal
				var nv := Vector3(d, d, 1.0).normalized()
				img.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
		tex = ImageTexture.create_from_image(img)
	else:  # nap / fur / glitter: seamless noise, finer and sharper for glitter
		var nt := NoiseTexture2D.new()
		var fn := FastNoiseLite.new()
		fn.frequency = {"nap": 0.06, "fur": 0.035, "glitter": 0.25}.get(kind, 0.06)
		nt.noise = fn
		nt.seamless = true
		nt.as_normal_map = true
		nt.bump_strength = {"glitter": 16.0, "fur": 6.0}.get(kind, 3.0)
		nt.width = 128
		nt.height = 128
		tex = nt
	_fabric_normals[kind] = tex
	return tex


## Swap every "Fab_*" surface of an accessory for its fabric look (shared per kind and colour).
static func _apply_fabrics(root: Node) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null or not src.resource_name.begins_with("Fab_"):
				continue
			var kind := src.resource_name.get_slice("_", 1)
			if not FABRIC.has(kind):
				continue
			var key := src.resource_name
			if not _fabric_mats.has(key):
				var f: Array = FABRIC[kind]
				var mat := StandardMaterial3D.new()
				mat.resource_name = key
				mat.albedo_color = src.albedo_color
				if kind == "fur":  # off-white, never paper white: the fur reads lit and shaded
					mat.albedo_color = src.albedo_color.lerp(Color(0.86, 0.83, 0.78), 0.6)
				elif mat.albedo_color.get_luminance() < 0.12:  # "black" fabric = a soft charcoal, so the folds still read
					mat.albedo_color = Color(0.23, 0.22, 0.26)
				# the baked shading (AO in the folds, lighter tops) lives in the vertex colour
				mat.vertex_color_use_as_albedo = true
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				mat.metallic = 0.0
				mat.roughness = f[0]
				mat.metallic_specular = f[1]
				if f[2] > 0.0:
					mat.rim_enabled = true
					mat.rim = f[2]
					# a sheen in the fabric's own colour (tint 1), never a white halo; dark felt stays soft grey
					mat.rim_tint = 1.0 if src.albedo_color.get_luminance() > 0.15 else 0.45
				if f[3] != "":
					mat.normal_enabled = true
					mat.normal_texture = _fabric_normal(f[3])
					mat.normal_scale = f[4]
					mat.uv1_triplanar = true
					mat.uv1_scale = Vector3.ONE * 25.0  # a 4 cm tile: a ~5 mm weave on a hat
				if f[5] > 0.0:
					mat.subsurf_scatter_enabled = true
					mat.subsurf_scatter_strength = f[5]
				_fabric_mats[key] = mat
			m.set_surface_override_material(i, _fabric_mats[key])


## Debug cycle (Robot: H / R3 hats, N antennas): none -> each id -> none.
func next_accessory(slot: StringName) -> void:
	var opts: Array = [null] + (ACCESSORIES[slot] as Array)
	set_accessory(slot, opts[(opts.find(accessory[slot]) + 1) % opts.size()])


func _tick_hat(delta: float) -> void:
	if _hat_pivot == null or delta <= 0.0:
		_hat_init = false
		return
	var at := _hat_pivot.get_parent() as Node3D
	var p := at.global_position
	var inv := at.global_basis.orthonormalized().inverse()
	if not _hat_init:
		_hat_p = p
		_hat_v = Vector3.ZERO
		_hat_level_ref = _find_level_ref()
		_hat_rest_up = (inv * _level_up()).normalized()
		_hat_tilt = Vector2.ZERO
		_hat_tilt_v = Vector2.ZERO
		_hat_init = true
	var v := (p - _hat_p) / delta
	var a := ((v - _hat_v) / delta).limit_length(60.0)
	if (p - _hat_p).length() > 0.5:  # teleport: no fling
		v = Vector3.ZERO
		a = Vector3.ZERO
	_hat_p = p
	_hat_v = v
	var vl := inv * v.limit_length(4.0)
	# vertical, in WORLD height: riding, the hat is the lid. It leaves when the lid falls away faster than
	# HAT_G after a take-off (the lid's recent peak speed, capped to HAT_LAUNCH); then it
	# flies on its own floaty gravity until it meets the lid again.
	_hat_vpeak = maxf(v.y, _hat_vpeak * exp(-10.0 * delta))
	if _hat_h <= 0.0:
		_hat_y = p.y
		_hat_yv = v.y
		if a.y < -HAT_G and v.y > -0.05 and _hat_vpeak > 0.3:
			_hat_yv = minf(_hat_vpeak, HAT_LAUNCH)
			_hat_h = 1e-5
	else:
		_hat_yv -= HAT_G * delta
		_hat_y += _hat_yv * delta
		var rel_v := _hat_yv - v.y
		_hat_h = minf(_hat_y - p.y, HAT_MAX)
		if _hat_h <= 0.0:                     # landing: squash, a beat after the robot
			_hat_sq_v -= clampf(-rel_v, 0.0, 1.5) * 7.0
			_hat_h = 0.0
	_hat_sq_v += (-300.0 * _hat_sq - 9.0 * _hat_sq_v) * delta
	_hat_sq = clampf(_hat_sq + _hat_sq_v * delta, -0.3, 0.3)
	var lift := clampf(_hat_h / 0.03, 0.0, 1.0)
	# tilt: world up in the mount frame vs at rest = how far the body pitched / rolled. Stay level and lean
	# past it the other way (counter-tilt), more while floating, plus a trail against sideways travel.
	var up := (inv * _level_up()).normalized()
	var body := Vector2(atan2(up.z, up.y) - atan2(_hat_rest_up.z, _hat_rest_up.y),
		atan2(-up.x, up.y) - atan2(-_hat_rest_up.x, _hat_rest_up.y))
	var want := body * (1.0 + HAT_COUNTER * (0.4 + 0.6 * lift)) + Vector2(-vl.z, vl.x) * 0.1 * lift
	want = want.limit_length(0.6)
	_hat_tilt_v += (HAT_TILT_K * (want - _hat_tilt) - HAT_TILT_C * _hat_tilt_v) * delta
	_hat_tilt += _hat_tilt_v * delta
	var sq := 1.0 + _hat_sq
	_hat_pivot.position = Vector3(0.0, _hat_h / ACCESSORY_SCALE, 0.0)
	_hat_pivot.basis = Basis.from_euler(Vector3(_hat_tilt.x, 0.0, _hat_tilt.y)) * Basis.from_scale(Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq)))


## Hat state for tests: {h: metres over the lid, tilt: Vector2 (rad, pivot x / z)}.
func hat_state() -> Dictionary:
	return {"h": _hat_h, "tilt": _hat_tilt}


## Rear exhaust vent heat 0..1 (the dryer calls it while the Secador blows): the slots ease up to it
## (heating a little faster than they cool) and glow yellow -> orange -> red.
func set_vent_heat(h: float) -> void:
	_heat_want = clampf(h, 0.0, 1.0)


## The hat hop reads world motion: on the physics tick (interpolated rendering keeps it smooth).
func _physics_process(delta: float) -> void:
	_tick_hat(delta)
	if body.finish == &"liquido":
		_tick_slosh(delta)


func _process(delta: float) -> void:
	if not vent_mat or _heat == _heat_want:
		return
	var rate := 2.2 if _heat_want > _heat else 0.9
	_heat = lerpf(_heat, _heat_want, 1.0 - exp(-rate * delta))
	if absf(_heat - _heat_want) < 0.002:
		_heat = _heat_want
	vent_mat.set_shader_parameter(&"heat", _heat)


## The body look: `color`, a finish id (FINISHES) and a pattern id (PATTERNS). Any combination; it changes
## at once (one shader, a few uniforms). Cor 2 (set_body_color2) is kept across calls.
func set_body(color: Color, finish: StringName, pattern: StringName) -> void:
	if not FINISHES.has(finish):
		finish = &"plastico"
	if not PATTERNS.has(pattern):
		pattern = &"lisa"
	body = {"color": color, "finish": finish, "pattern": pattern, "color2": body.get("color2")}
	shell_mat.albedo_color = color
	_sync_acc_body_mat()
	if body_mat == null:
		return
	body_mat.set_shader_parameter(&"body_color", color)
	_apply_color2()
	var f: Dictionary = FINISHES[finish]
	var sh: Shader = ROBOT_BODY
	if f.has("shader"):
		sh = _finish_shader(f.shader)
		if sh == null:
			sh = ROBOT_BODY
	if body_mat.shader != sh:
		body_mat.shader = sh  # the maps and body_color keep their values (same uniform names)
		var maps := {&"ao_map": shell_mat.albedo_texture, &"normal_map": shell_mat.normal_texture, &"rough_map": shell_mat.roughness_texture}
		for k: StringName in maps:
			body_mat.set_shader_parameter(k, maps[k])
		body_mat.set_shader_parameter(&"body_color", color)
	_show_liquid(finish == &"liquido")
	# special finishes read the pattern too, as a mask that changes how they behave (finish_common f_pattern)
	body_mat.set_shader_parameter(&"pattern", PATTERNS[pattern][0])
	if sh != ROBOT_BODY:
		return
	for k: String in ["roughness", "metallic", "specular", "clearcoat", "clearcoat_roughness", "brushed", "rim"]:
		body_mat.set_shader_parameter(StringName(k), f[k])
	body_mat.set_shader_parameter(&"pattern", PATTERNS[pattern][0])


## The choices for menus, in display order: {"colors": [{id, name, color}], "finishes": [{id, name, special}],
## "patterns": [{id, name, special}]}. A special finish has its own shader and ignores the pattern.
static func body_options() -> Dictionary:
	var cols: Array[Dictionary] = []
	for id: StringName in BODY_COLORS:
		cols.append({"id": id, "name": BODY_COLORS[id][1], "color": BODY_COLORS[id][0]})
	var fins: Array[Dictionary] = []
	for id: StringName in FINISHES:
		fins.append({"id": id, "name": FINISHES[id].name, "special": FINISHES[id].has("shader")})  # special: no pattern on it
	var pats: Array[Dictionary] = []
	for id: StringName in PATTERNS:
		pats.append({"id": id, "name": PATTERNS[id][1], "special": PATTERNS[id].size() > 2 and PATTERNS[id][2]})
	return {"colors": cols, "finishes": fins, "patterns": pats}


## Legacy skins (Robot.SKINS [shell, trim, visor glow, optional pattern id]): mapped onto set_body. The old
## baked patterns become the shader ones (granulado = salpicado, metal = the metal finish); a white shell
## colour on a pattern keeps the current body colour.
const LEGACY_PATTERNS := {&"granulado": [&"plastico", &"salpicado"], &"bolinhas": [&"plastico", &"bolinhas"],
	&"listras": [&"plastico", &"listras"], &"galaxia": [&"plastico", &"galaxia"], &"metal": [&"metal", &"lisa"]}
func set_skin(s: Array) -> void:
	_plain_trim.albedo_color = (s[1] as Color).darkened(0.15)
	var id: StringName = s[3] if s.size() > 3 else &""
	var fp: Array = LEGACY_PATTERNS.get(id, [&"plastico", &"lisa"])
	var c: Color = s[0]
	if id != &"" and c == Color.WHITE:
		c = body.color if id != &"metal" else Color(0.8, 0.8, 0.84)
	set_body(c, fp[0], fp[1])


## Body spring from Robot._animate_body: `lean` (x pitch, y roll, rad), `sy` vertical scale.
## The body bone squashes/stretches (volume kept); the top bone follows with its own softer
## spring, so the lid lags behind and settles after the body (follow-through, overshoot).
func pose(lean: Vector2, sy: float, delta: float) -> void:
	if _skel == null or _b_body < 0 or delta <= 0.0:
		return
	var sxz := 1.0 / sqrt(maxf(sy, 0.5))
	_skel.set_bone_pose_scale(_b_body, Vector3(sxz, sy, sxz))
	if _b_top < 0:
		return
	_top_lean_v += (TOP_K * (lean * 0.6 - _top_lean) - TOP_C * _top_lean_v) * delta
	_top_lean += _top_lean_v * delta
	_top_sq_v += (TOP_K * ((1.0 - sy) - _top_sq) - TOP_C * _top_sq_v) * delta
	_top_sq += _top_sq_v * delta
	var rb := _skel.get_bone_global_rest(_b_top).basis.orthonormalized()
	var r := rb.inverse() * Basis.from_euler(Vector3(_top_lean.x, 0.0, _top_lean.y)) * rb
	_skel.set_bone_pose_rotation(_b_top, (_skel.get_bone_rest(_b_top).basis.orthonormalized() * r).get_rotation_quaternion())
	var ty := 1.0 - _top_sq * 0.6
	var txz := 1.0 / sqrt(maxf(ty, 0.5))
	_skel.set_bone_pose_scale(_b_top, Vector3(txz, ty, txz))


func _band(size: Vector2, radius: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ROUNDED_BAND
	m.set_shader_parameter(&"size_m", size)
	m.set_shader_parameter(&"radius_m", radius)
	m.set_shader_parameter(&"emission", 0.0)
	m.set_shader_parameter(&"roughness", 0.42)
	m.set_shader_parameter(&"clearcoat", 0.25)
	trim_mats.append(m)
	return m


static func _mesh(root: Node, part: String) -> MeshInstance3D:
	var n := root.find_child(part, true, false) as MeshInstance3D
	assert(n != null, "robot.glb: no mesh node '%s'" % part)
	return n


static func _surface_mat(m: MeshInstance3D) -> Material:
	return m.get_active_material(0)


## The spoiler's wing ("SpoilerWing*") and every antenna's foot ("AntennaBase*") wear the body colour: _acc_body_mat, kept in step by set_body.
func _paint_body_parts(inst: Node) -> void:
	_sync_acc_body_mat()
	for m: MeshInstance3D in inst.find_children("SpoilerWing*", "MeshInstance3D", true, false) + inst.find_children("AntennaBase*", "MeshInstance3D", true, false) + inst.find_children("BalloonClip*", "MeshInstance3D", true, false) + inst.find_children("JetWing*", "MeshInstance3D", true, false):
		m.material_override = _acc_body_mat
		if String(m.name).begins_with("JetWing"):
			# thicker panels (human): grown about their own mid-height so they stay at the wall
			var mid := m.get_aabb().get_center().y
			m.transform = m.transform * Transform3D(Basis.from_scale(Vector3(1.0, 1.8, 1.0)), Vector3(0.0, -mid * 0.8, 0.0))
	for s: MeshInstance3D in inst.find_children("JetStripe*", "MeshInstance3D", true, false):  # the stripes ride the thicker panel
		var smid := s.get_aabb().get_center().y
		s.transform = s.transform * Transform3D(Basis.from_scale(Vector3(1.0, 1.8, 1.0)), Vector3(0.0, -smid * 0.8, 0.0))
		s.material_override = _acc_stripe_mat  # the lilac stripe follows the chosen colour (a lighter tint of it, human)
	for l: MeshInstance3D in inst.find_children("JetLight*", "MeshInstance3D", true, false):  # no red / green nav lights (human)
		l.visible = false


func _sync_acc_body_mat() -> void:
	var f: Dictionary = FINISHES.get(body.finish, FINISHES[&"plastico"])
	_acc_body_mat.albedo_color = body.color
	_acc_body_mat.roughness = f.get("roughness", 0.3)
	_acc_body_mat.metallic = f.get("metallic", 0.0)
	_acc_body_mat.metallic_specular = f.get("specular", 0.6)
	_acc_body_mat.clearcoat_enabled = f.get("clearcoat", 0.0) > 0.0
	_acc_body_mat.clearcoat = f.get("clearcoat", 0.0)
	_acc_body_mat.clearcoat_roughness = f.get("clearcoat_roughness", 0.2)
	_acc_stripe_mat.albedo_color = body.color2 if body.get("color2") is Color else body.color.lerp(Color.WHITE, 0.45)
	_acc_stripe_mat.roughness = _acc_body_mat.roughness
	_acc_stripe_mat.metallic = _acc_body_mat.metallic


## In game (under a CharacterBody3D) the hat holds world level; in a preview (the customizer spins and
## pitches the whole model) it holds the model's parent frame instead, so turning the robot there never
## reads as body pitch and the hat stays put on the lid.
func _find_level_ref() -> Node3D:
	var n := get_parent()
	while n != null:
		if n is CharacterBody3D:
			return null
		n = n.get_parent()
	return get_parent() as Node3D


func _level_up() -> Vector3:
	if _hat_level_ref != null and is_instance_valid(_hat_level_ref):
		return _hat_level_ref.global_basis.y.normalized()
	return Vector3.UP


## Wraps the rear vent band VENT_SPREAD times wider round the body wall: each vertex keeps its radius and
## height and its angle about the robot's up axis is spread from the band's centre (normals turn with it),
## so the wider band still hugs the curved wall. Skin weights are kept (it follows the squash).
func _widen_vents(vents: MeshInstance3D) -> void:
	var src := vents.mesh as ArrayMesh
	if src == null or src.get_meta(&"widened", false):
		return
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var t: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		var mid := 0.0
		for p in v:
			mid += atan2(p.x, p.z)
		mid /= maxf(1.0, float(v.size()))
		var y0 := INF
		for p in v:
			y0 = minf(y0, p.y)
		for i in v.size():
			var p := v[i]
			var r := Vector2(p.x, p.z).length()
			var a := atan2(p.x, p.z)
			var na := mid + (a - mid) * VENT_SPREAD
			v[i] = Vector3(sin(na) * r, y0 + (p.y - y0) * VENT_RISE, cos(na) * r)
			var rot := Basis(Vector3.UP, na - a)
			if i < n.size():
				n[i] = rot * n[i]
			if t.size() >= (i + 1) * 4:
				var tv := rot * Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2])
				t[i * 4] = tv.x; t[i * 4 + 1] = tv.y; t[i * 4 + 2] = tv.z
		arr[Mesh.ARRAY_VERTEX] = v
		if n.size() > 0:
			arr[Mesh.ARRAY_NORMAL] = n
		if t.size() > 0:
			arr[Mesh.ARRAY_TANGENT] = t
		out.add_surface_from_arrays(src.surface_get_primitive_type(s), arr, [], {}, src.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)  # uncompressed, keep the 8-weight skin flag
		out.surface_set_material(s, src.surface_get_material(s))
	out.set_meta(&"widened", true)
	vents.mesh = out


## "Líquido" finish: a real liquid mesh inside the clear glass shell (liquid_surface.gdshader). Its sloshing
## modes spring from the robot's acceleration in its own frame (underdamped: it sloshes back and forth after a
## start, a stop or a turn, then settles): the tilt (first mode), a saddle (second mode, kicked by turning),
## a ring wave from the centre (kicked by bumps and hard stops) and ripples while moving.
const LIQUID_SHADER := preload("res://assets/shaders/robot_finishes/liquid_surface.gdshader")
var _liquid: MeshInstance3D
var _liquid_mat: ShaderMaterial
var _sl_prev_pos := Vector3.INF
var _sl_prev_vel := Vector3.ZERO
var _sl_prev_yaw := 0.0
var _sl_stir := 0.0

func _show_liquid(on: bool) -> void:
	if on and _liquid == null:
		_make_liquid()
	if _liquid:
		_liquid.visible = on
		_liquid_mat.set_shader_parameter(&"liquid_color", body.color)


## The liquid mesh: a polar-grid disc (the surface, vertex colour r = 1) and a skirt down to the shell's floor
## (uv.y 0 at the floor, 1 at the surface edge), in the model's frame under the shell (follows the body).
func _make_liquid() -> void:
	var shell := find_child("Shell", true, false) as MeshInstance3D
	if shell == null:
		return
	const RINGS := 14
	const SEGS := 56
	const R := 0.152
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_pt := func(i: int, k: int) -> Vector3:
		var r := R * float(i) / RINGS
		var a := TAU * float(k) / SEGS
		return Vector3(cos(a) * r, 0.074, sin(a) * r)
	for i in RINGS:
		for k in SEGS:
			var p00: Vector3 = ring_pt.call(i, k)
			var p01: Vector3 = ring_pt.call(i, k + 1)
			var p10: Vector3 = ring_pt.call(i + 1, k)
			var p11: Vector3 = ring_pt.call(i + 1, k + 1)
			for p: Vector3 in [p00, p10, p11, p00, p11, p01]:
				st.set_color(Color(1, 0, 0))
				st.set_uv(Vector2(0, 1))
				st.set_normal(Vector3.UP)
				st.add_vertex(p)
	for k in SEGS:
		var a0 := TAU * float(k) / SEGS
		var a1 := TAU * float(k + 1) / SEGS
		var t0 := Vector3(cos(a0) * R, 0.074, sin(a0) * R)
		var t1 := Vector3(cos(a1) * R, 0.074, sin(a1) * R)
		var quad := [[t0, 1.0], [t1, 1.0], [t1, 0.0], [t0, 1.0], [t1, 0.0], [t0, 0.0]]
		for q: Array in quad:
			var p: Vector3 = q[0]
			st.set_color(Color(0, 0, 0))
			st.set_uv(Vector2(0, q[1]))
			st.set_normal(Vector3(p.x, 0, p.z).normalized())
			st.add_vertex(p)
	_liquid = MeshInstance3D.new()
	_liquid.name = "Liquid"
	_liquid.mesh = st.commit()
	_liquid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_liquid.custom_aabb = AABB(Vector3(-0.16, 0.04, -0.16), Vector3(0.32, 0.08, 0.32))  # waves move it
	_liquid_mat = ShaderMaterial.new()
	_liquid_mat.shader = LIQUID_SHADER
	_liquid.material_override = _liquid_mat
	shell.get_parent().add_child(_liquid)
	_liquid.transform = shell.transform


## The liquid is a real (small) simulation now (human: "it moves stiff, on one axis only; real little waves"):
## linear shallow water on a 24 x 24 staggered grid over the disc, in the body frame. The tank's own
## acceleration (and its yaw acceleration, the fluid lagging behind a turn) pushes the water against the
## round wall, so every sloshing mode, ripple and reflection comes out of the equations. ~600 cells, one
## step per physics tick (~0.3 ms). Heights go to the shader in a 24 x 24 float texture.
const LIQ_N := 24
const LIQ_DEPTH := 0.026     ## rest depth, m (level - floor): sets the wave speed sqrt(g h) ~ 0.5 m/s
const LIQ_PUSH := 0.25       ## how much of the real tank acceleration reaches the toy liquid
const LIQ_DAMP := 1.1        ## 1/s: a few sloshes, then still
const LIQ_MAX := 0.011       ## m: the surface never leaves the tank
var _lq_h := PackedFloat32Array()   ## heights (cells)
var _lq_u := PackedFloat32Array()   ## x velocity on the x faces ((N+1) x N)
var _lq_v := PackedFloat32Array()   ## z velocity on the z faces (N x (N+1))
var _lq_in := PackedByteArray()     ## 1 = cell inside the disc
var _lq_img: Image
var _lq_tex: ImageTexture
var _lq_prev_yaw_rate := 0.0
var lights: RobotLights


func _liq_init() -> void:
	var n := LIQ_N
	_lq_h.resize(n * n)
	_lq_h.fill(0.0)
	_lq_u.resize((n + 1) * n)
	_lq_u.fill(0.0)
	_lq_v.resize(n * (n + 1))
	_lq_v.fill(0.0)
	_lq_in.resize(n * n)
	for j in n:
		for i in n:
			var p := (Vector2(i, j) + Vector2(0.5, 0.5)) / n * 2.0 - Vector2.ONE
			_lq_in[j * n + i] = 1 if p.length() < 0.97 else 0
	_lq_img = Image.create(n, n, false, Image.FORMAT_RF)
	_lq_tex = ImageTexture.create_from_image(_lq_img)
	if _liquid_mat:
		_liquid_mat.set_shader_parameter(&"height_tex", _lq_tex)


func _tick_slosh(delta: float) -> void:
	if _liquid_mat == null or delta <= 0.0:
		return
	if _lq_tex == null:
		_liq_init()
	var pos := global_position
	var yaw := global_rotation.y
	if _sl_prev_pos == Vector3.INF:
		_sl_prev_pos = pos
		_sl_prev_yaw = yaw
	var vel := global_basis.orthonormalized().inverse() * ((pos - _sl_prev_pos) / delta)
	var acc := ((vel - _sl_prev_vel) / delta).limit_length(25.0)
	var yaw_rate := wrapf(yaw - _sl_prev_yaw, -PI, PI) / delta
	var yaw_acc := clampf((yaw_rate - _lq_prev_yaw_rate) / delta, -200.0, 200.0)
	_lq_prev_yaw_rate = yaw_rate
	_sl_prev_pos = pos
	_sl_prev_vel = vel
	_sl_prev_yaw = yaw
	var n := LIQ_N
	var R := 0.152
	var dx := 2.0 * R / n
	var g := 9.8
	var steps := 1 if delta < 0.02 else 2  # CFL: c dt / dx ~ 0.66 at 60 Hz (stable under 0.707)
	var dt := delta / steps
	var fx := -acc.x * LIQ_PUSH
	var fz := -acc.z * LIQ_PUSH
	var damp := exp(-LIQ_DAMP * dt)
	for s in steps:
		# velocities: pressure gradient + the tank's push; a face touching the wall stays shut
		for j in n:
			for i in range(1, n):
				var k := j * (n + 1) + i
				if _lq_in[j * n + i] == 0 or _lq_in[j * n + i - 1] == 0:
					_lq_u[k] = 0.0
					continue
				var z := (j + 0.5) * dx - R
				var f := fx + yaw_acc * z * LIQ_PUSH  # -(dω/dt × r).x with ω about +y: +α z
				_lq_u[k] = (_lq_u[k] + dt * (-g * (_lq_h[j * n + i] - _lq_h[j * n + i - 1]) / dx + f)) * damp
		for j in range(1, n):
			for i in n:
				var k := j * n + i
				if _lq_in[k] == 0 or _lq_in[k - n] == 0:
					_lq_v[k] = 0.0
					continue
				var x := (i + 0.5) * dx - R
				var f := fz - yaw_acc * x * LIQ_PUSH
				_lq_v[k] = (_lq_v[k] + dt * (-g * (_lq_h[k] - _lq_h[k - n]) / dx + f)) * damp
		# heights: what flows in rises
		for j in n:
			for i in n:
				var c := j * n + i
				if _lq_in[c] == 0:
					continue
				var div := (_lq_u[j * (n + 1) + i + 1] - _lq_u[j * (n + 1) + i] + _lq_v[c + n] - _lq_v[c]) / dx
				_lq_h[c] = clampf(_lq_h[c] - LIQ_DEPTH * div * dt, -LIQ_MAX, LIQ_MAX)
	# outside cells copy their inner neighbour (the bilinear read at the rim must not dip to 0)
	var out := _lq_h.duplicate()
	for j in n:
		for i in n:
			var c := j * n + i
			if _lq_in[c] == 1:
				continue
			var p := Vector2(i + 0.5 - n * 0.5, j + 0.5 - n * 0.5)
			var q := p - p.normalized() * 1.5
			var ii := clampi(int(floor(q.x + n * 0.5)), 0, n - 1)
			var jj := clampi(int(floor(q.y + n * 0.5)), 0, n - 1)
			out[c] = _lq_h[jj * n + ii]
	_lq_img.set_data(n, n, false, Image.FORMAT_RF, out.to_byte_array())
	_lq_tex.update(_lq_img)
	_sl_stir = lerpf(_sl_stir, clampf(Vector2(vel.x, vel.z).length() * 0.5, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	_liquid_mat.set_shader_parameter(&"stir", _sl_stir)


## Switching the body finish swapped in a shader the GPU had never drawn: a hitch while its pipelines
## compiled (human). The first model in the tree pre-warms every finish once: copies of the shell, one per
## finish shader, ride along hidden inside the body for a few frames (drawn, so their pipelines build), then
## go. Static: once per run.
static var _warmed_viewports := {}  ## viewport instance id -> true: each viewport (the game, the customizer preview: other settings, other pipelines) warms once

func _enter_tree() -> void:
	if Engine.is_editor_hint() or _warmed_viewports.has(get_viewport().get_instance_id()):
		return
	_warmed_viewports[get_viewport().get_instance_id()] = true
	_warm_finishes.call_deferred()


func _warm_finishes() -> void:
	var shell := find_child("Shell", true, false) as MeshInstance3D
	if shell == null or not is_inside_tree():
		return
	if _liquid == null:  # the Líquido liquid mesh + its shader compile now, not on the first switch
		_make_liquid()
		if _liquid:
			_liquid.visible = true  # drawn during the warm-up (inside the body), set back below
	var tmp: Array[MeshInstance3D] = []
	for id: StringName in FINISHES:
		var f: Dictionary = FINISHES[id]
		if not f.has("shader"):
			continue
		var sh := _finish_shader(f.shader)
		if sh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = shell.mesh
		mi.skeleton = NodePath()  # unskinned: a tiny static copy (the skinning runs in a compute pre-pass anyway)
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mi.material_override = mat
		mi.cast_shadow = shell.cast_shadow  # the shadow (depth) pipeline too: it is a compile of its own
		shell.get_parent().add_child(mi)
		mi.transform = shell.transform.scaled_local(Vector3.ONE * 0.05)
		tmp.append(mi)
	for i in 4:
		await get_tree().process_frame
	for mi in tmp:
		mi.queue_free()
	if _liquid:
		_liquid.visible = body.finish == &"liquido"


## Cor 2 (human): the second colour of the patterns (stripes, dots, checker... on every finish that uses a
## stamp) and of the accessories' accents (the jet wing stripes). null = follow Cor 1 (an automatic
## contrasting tone, as before). Kept when set_body changes colour / finish / pattern.
func set_body_color2(color2: Variant) -> void:
	body["color2"] = color2 if color2 is Color else null
	_apply_color2()
	_sync_acc_body_mat()


func _apply_color2() -> void:
	if body_mat == null:
		return
	var c2: Variant = body.get("color2")
	body_mat.set_shader_parameter(&"custom_accent", 1.0 if c2 is Color else 0.0)
	if c2 is Color:
		body_mat.set_shader_parameter(&"accent_color", c2)


## The finish shaders stay loaded for the whole run: the warm-up's copies were their only holders, so once
## those were freed the Shader left the resource cache and the first real switch loaded, parsed and
## compiled it all over again (human: "it hitches on Líquido, Raios, Espelhinhos until it loads").
static var _finish_shaders := {}

static func _finish_shader(id: String) -> Shader:
	if not _finish_shaders.has(id):
		_finish_shaders[id] = load("res://assets/shaders/robot_finishes/%s.gdshader" % id) as Shader
	return _finish_shaders[id]
