class_name FloorMirror
extends SubViewport
## Planar reflection of the robot on mirror-waxed floors (FloorPatch.wax_mirror > 0; human: "ver muito
## bem o reflexo do nosso robozinho no chão, quase um espelho"). SSR could not show it from the steep
## game camera. A second camera, mirrored under the floor (y = 0), renders only the robot (render
## layer MIRROR_LAYER) into this transparent viewport at half resolution; floor_clean.gdshader samples
## it in screen space (y flipped) where the floor is waxed.
##   FloorMirror.attach(level, camera, robot)

const MIRROR_LAYER := 20  # 1-based render layer: the robot (full reflection)
const PROPS_LAYER := 19  # furniture, toys, walls: reflection fading with height
const RES_SCALE := 0.5
## How fast the reflection fades with height (1 / m): only the bottom few cm of walls, boxes and
## furniture show (human: "refletir só um pouco da parede, alguns centímetros"); ~60% gone at 10 cm
const FADE_PER_M := 9.0

var main_camera: Camera3D
var layer := MIRROR_LAYER
var fade := false  ## height fog to black (props pass)
var _cam: Camera3D


static func attach(level: Node, main_cam: Camera3D, robot: Node3D) -> FloorMirror:
	var mirrors := level.get_tree().get_nodes_in_group(FloorPatch.GROUP).filter(func(p: FloorPatch) -> bool: return p.wax_mirror > 0.0)
	if mirrors.is_empty():
		return null  # no mirror floor in this level: no extra render
	# two passes: the robot whole (its black bumper must show, human), the props fading with height
	var m := FloorMirror.new()
	m.name = "FloorMirror"
	m.main_camera = main_cam
	level.add_child(m)
	var mp := FloorMirror.new()
	mp.name = "FloorMirrorProps"
	mp.main_camera = main_cam
	mp.layer = PROPS_LAYER
	mp.fade = true
	level.add_child(mp)
	for g: GeometryInstance3D in robot.find_children("*", "GeometryInstance3D", true, false):
		if not (g is SoapBubbles or g is GrassClippings or g.get_parent() is BlowerFX or g.get_parent() is SuctionFX):  # foam, clippings and wind stay out of the mirror
			g.set_layer_mask_value(MIRROR_LAYER, true)
	# everything that stands on the floor shows too (furniture, toys, walls; human: "reflexo da cadeira,
	# da mesa... um reflexo que vai dando um fade"): any mesh whose bottom is at floor level, not the
	# floors themselves
	for g: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		if _stands_on_floor(g) and not g.get_layer_mask_value(MIRROR_LAYER):
			g.set_layer_mask_value(PROPS_LAYER, true)
	for p: FloorPatch in mirrors:
		p.set_mirror(m.get_texture(), mp.get_texture())
	return m


static func _stands_on_floor(g: GeometryInstance3D) -> bool:
	if not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false
	var n: Node = g
	while n:
		if n is FloorPatch or n is GrassField or n is SoapBubbles or n is GrassClippings or n is GardenLeaves or n is PetMess:
			return false
		n = n.get_parent()
	var box := g.global_transform * g.get_aabb()
	return box.position.y < 0.08 and box.size.y > 0.02


func _ready() -> void:
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_3d = get_tree().root.world_3d  # same world: same robot, same lights
	_cam = Camera3D.new()
	_cam.cull_mask = 0
	_cam.set_cull_mask_value(layer, true)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.93, 0.86)
	env.ambient_light_energy = 0.6
	# linear here: the floor pass tonemaps it once more (AgX twice made reflected colours too vivid, human)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# height fog to black: the reflection is strong at the floor and fades away up the object
	env.fog_enabled = fade
	env.fog_light_color = Color.BLACK
	env.fog_density = 0.0
	env.fog_sky_affect = 0.0
	env.fog_height = 0.0
	env.fog_height_density = -FADE_PER_M
	_cam.environment = env
	add_child(_cam)
	_cam.current = true


func _process(_delta: float) -> void:
	if main_camera == null:
		return
	var vs := get_tree().root.get_visible_rect().size
	var want := Vector2i(maxi(int(vs.x * RES_SCALE), 2), maxi(int(vs.y * RES_SCALE), 2))
	if size != want:
		size = want
	# mirror the camera across the floor plane; negating the up axis keeps a proper rotation, which
	# only flips the image vertically (the floor shader samples it with y flipped)
	var t := main_camera.global_transform
	var o := t.origin
	var b := t.basis
	var fwd := -b.z
	var up := b.y
	_cam.global_transform = Transform3D(Basis.looking_at(Vector3(fwd.x, -fwd.y, fwd.z), -Vector3(up.x, -up.y, up.z)), Vector3(o.x, -o.y, o.z))
	_cam.fov = main_camera.fov
	_cam.near = main_camera.near
	_cam.far = main_camera.far
	_cam.projection = main_camera.projection
	_cam.size = main_camera.size
	_cam.keep_aspect = main_camera.keep_aspect
