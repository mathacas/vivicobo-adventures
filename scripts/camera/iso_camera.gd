class_name IsoCamera
extends Camera3D
## Fixed-angle "isometric" follow camera. Perspective with a low FOV (wet-floor
## reflections read better). The orthographic toggle was removed (human: lighting could not be tuned for it).

@export var target_path := NodePath()
@export var yaw_deg := 45.0
@export var pitch_deg := -42.0
@export var distance := 5.4  # farther: the robot reads bigger next to chibi props
@export var min_distance := 1.6
@export var max_distance := 11.0
@export var persp_fov := 28.0
@export var follow_speed := 6.0
## Miniature (tilt-shift) feel: blur before and after the focus distance. 0 = off.
@export var dof_amount := 0.0  # off: the far blur's edge still drew a horizontal seam that shifted textures (human)

var target: Node3D
var _focus := Vector3.ZERO


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved every frame in _process
	if target == null and not target_path.is_empty():
		target = get_node_or_null(target_path)
	fov = persp_fov
	if dof_amount > 0.0:
		var attr := CameraAttributesPractical.new()
		attr.dof_blur_far_enabled = true
		attr.dof_blur_near_enabled = false  # near blur drew a horizontal seam that smeared textures (human); far blur only
		attr.dof_blur_amount = dof_amount
		attributes = attr
	if target:
		_focus = target.global_position
	_place()


## The level's sun: its shadow cascades are fitted to the view every frame so a cascade boundary
## never crosses the screen (it showed as a horizontal line that shifted the shadows when zooming).
var sun: DirectionalLight3D
## How far past the focus the sun shadows reach (m). A big level (the house) needs it to cover every
## room from any zoom, or far rooms lose the roof shadow and light up (human: zoom = day/night).
var shadow_reach := 10.0
## false: the level keeps its own fixed sun shadows (the camera never touches them, so nothing shifts
## when zooming; human: "a faixa de luz se mexe com o zoom").
var fit_shadows := true


func _process(delta: float) -> void:
	# no zoom while the tool wheel is open: the right stick aims the wheel then (human)
	var wheel := target is Robot and (target as Robot).wheel_open
	if not wheel and Input.is_action_pressed(GameInput.ZOOM_IN):
		distance = maxf(distance - 3.0 * delta, min_distance)
	if not wheel and Input.is_action_pressed(GameInput.ZOOM_OUT):
		distance = minf(distance + 3.0 * delta, max_distance)
	if target:
		# the INTERPOLATED position (physics interpolation is on): following the raw physics position
		# stepped against the smoothly drawn robot and the view shook in some directions (human)
		_focus = _focus.lerp(target.get_global_transform_interpolated().origin, 1.0 - exp(-follow_speed * delta))
	_place()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance * 0.9, min_distance)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance * 1.1, max_distance)


func _place() -> void:
	var b := Basis.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0))
	var back := 0.0  # (was the ortho pull-back; ortho removed)
	global_transform = Transform3D(b, _focus + b.z * (distance + back))
	if sun and fit_shadows:
		# 2 splits: the near one ends just before the visible band (focus +- ~10 m along the view), so
		# everything on screen sits in the far split, at one resolution; blended edges as a safety net
		var d := distance + back
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_blend_splits = true
		sun.directional_shadow_max_distance = d + shadow_reach
		sun.directional_shadow_split_1 = clampf((d - 10.0) / (d + shadow_reach), 0.02, 0.9)
	var attr := attributes as CameraAttributesPractical
	if attr:
		attr.dof_blur_far_distance = back + distance + 1.2
		attr.dof_blur_far_transition = distance * 0.8
		attr.dof_blur_near_distance = back + maxf(distance - 1.4, 0.1)
		attr.dof_blur_near_transition = 1.0
