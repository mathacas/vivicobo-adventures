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
## Feel of speed (human idea): past speed_fx_from x Robot.max_speed (running, chained hops, wet
## slides) the FOV widens a little on a spring (overshoot, settles back when slowing) and anime
## speed lines (SpeedLines) fade in. Full at speed_fx_full x max_speed. Off = no kick, no lines.
@export var speed_fx := true
@export var fov_kick_deg := 3.0
@export var speed_lines := false  ## off: the human found them distracting (2026-12-17); the FOV kick stays
@export var speed_fx_from := 1.12
@export var speed_fx_full := 1.5

var target: Node3D
var _focus := Vector3.ZERO
var _fov_kick := 0.0   ## spring: degrees added to persp_fov
var _fov_kick_v := 0.0
var _lines: SpeedLines
## 90° camera steps (human): Q/E or a right-stick flick. The view always lands on a diagonal
## (45° + k·90°); the turn eases out with a slight overshoot and settles. No free rotation.
const TURN_TIME := 0.35
const TURN_OVERSHOOT := 1.1   ## back-out strength (1.70 is the classic; lower = a gentler overshoot)
const FLICK_ON := 0.65        ## right stick past this (and mostly sideways) = one step
const FLICK_REARM := 0.3      ## it has to come back under this before the next step
var _yaw_goal := NAN          ## where the current turn lands (deg); NAN until the first frame
var _yaw_from := 0.0
var _turn_t := 1.0            ## 0..1 progress of the current turn (1 = settled)
var _flick_armed := true
var _last_frame := 0          ## a gap in processed frames = the tree was paused (customizer, menu)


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
	# RIGHT_STICK_TURNS_ROBOT: the stick zooms only with L2 held; the + / - keys always do (stick at rest)
	var zoom_ok := not wheel and (GameInput.right_stick_is_camera() or absf(Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)) < 0.2)
	if zoom_ok and Input.is_action_pressed(GameInput.ZOOM_IN):
		distance = maxf(distance - 3.0 * delta, min_distance)
	if zoom_ok and Input.is_action_pressed(GameInput.ZOOM_OUT):
		distance = minf(distance + 3.0 * delta, max_distance)
	if target:
		# the INTERPOLATED position (physics interpolation is on): following the raw physics position
		# stepped against the smoothly drawn robot and the view shook in some directions (human)
		_focus = _focus.lerp(target.get_global_transform_interpolated().origin, 1.0 - exp(-follow_speed * delta))
	_turn(delta)
	_speed_feel(delta)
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


## Speed feel: FOV kick (spring, overshoot) + speed lines, from how far past speed_fx_from the robot goes.
func _speed_feel(delta: float) -> void:
	var k := 0.0
	var robot := target as Robot
	var flat := Vector3.ZERO
	if speed_fx and robot and robot.max_speed > 0.0:
		flat = Vector3(robot.velocity.x, 0.0, robot.velocity.z)
		k = clampf(inverse_lerp(speed_fx_from, speed_fx_full, flat.length() / robot.max_speed), 0.0, 1.0)
		# while RUN is held the run FOV stays (human: it dropped after a curve or a slowdown); the eased run
		# amount brings it in and out softly
		k = maxf(k, robot._run)
	_fov_kick_v += (90.0 * (fov_kick_deg * k * k - _fov_kick) - 11.0 * _fov_kick_v) * delta
	_fov_kick += _fov_kick_v * delta
	fov = persp_fov + _fov_kick
	if not speed_lines or robot == null:
		if _lines:
			_lines.feed(0.0, Vector2(0.5, 0.5), Vector2.ZERO, delta)
		return
	if _lines == null:
		_lines = SpeedLines.new()
		_lines.name = "SpeedLines"
		add_child(_lines)
	var vp := get_viewport().get_visible_rect().size
	var p := robot.get_global_transform_interpolated().origin
	var c := unproject_position(p) / vp
	var h := (unproject_position(p + flat.normalized() * 0.5) / vp - c) if flat.length() > 0.01 else Vector2.ZERO
	_lines.feed(k, c, h, delta)


## One 90° step to the left (-1) or right (+1). Steps pressed mid-turn chain from where the turn
## was heading, so a double flick lands two steps on, still on a diagonal.
func turn_step(dir: int) -> void:
	if is_nan(_yaw_goal):
		_yaw_goal = _diagonal(yaw_deg)
	_yaw_from = yaw_deg
	_yaw_goal = _diagonal(_yaw_goal) + 90.0 * dir
	_turn_t = 0.0


## Where the view lands (deg): the current turn's goal, or the diagonal the camera sits on. WallOcclusion
## lowers the walls facing this yaw as soon as a turn starts.
func goal_yaw() -> float:
	return _diagonal(yaw_deg) if is_nan(_yaw_goal) else _yaw_goal


## The diagonal (45° + k·90°) nearest to `deg`.
static func _diagonal(deg: float) -> float:
	return 45.0 + roundf((deg - 45.0) / 90.0) * 90.0


func _turn(delta: float) -> void:
	if is_nan(_yaw_goal):
		_yaw_goal = _diagonal(yaw_deg)
		yaw_deg = _yaw_goal  # always on a diagonal, even if a level set an odd yaw
	# no steps while the tool wheel aims with the right stick, nor while anything holds the game
	# (pause menu, customizer: it turns the robot with the right stick); the stick must be let go first
	var blocked := (target is Robot and (target as Robot).wheel_open) or TimeFlow.is_held() \
			or not GameInput.right_stick_is_camera()  # experiment: the stick turns the robot unless L2 is held
	var frame := Engine.get_process_frames()
	if frame - _last_frame > 1:
		blocked = true  # coming back from a pause: a stick still held there must not turn the view
	_last_frame = frame
	if InputMap.has_action(GameInput.CAM_LEFT):
		var x := Input.get_action_raw_strength(GameInput.CAM_RIGHT) - Input.get_action_raw_strength(GameInput.CAM_LEFT)
		var y := Input.get_action_raw_strength(GameInput.ZOOM_OUT) - Input.get_action_raw_strength(GameInput.ZOOM_IN)
		if blocked:
			_flick_armed = false
		elif _flick_armed and absf(x) > FLICK_ON and absf(x) > absf(y):
			_flick_armed = false
			turn_step(1 if x > 0.0 else -1)
		elif absf(x) < FLICK_REARM:
			_flick_armed = true
	if _turn_t < 1.0:
		_turn_t = minf(_turn_t + delta / TURN_TIME, 1.0)
		var u := _turn_t - 1.0
		var e := 1.0 + (TURN_OVERSHOOT + 1.0) * u * u * u + TURN_OVERSHOOT * u * u  # back-out: overshoot, settle
		yaw_deg = lerpf(_yaw_from, _yaw_goal, e)
		if _turn_t >= 1.0:  # landed: keep the numbers small
			_yaw_goal = fposmod(_yaw_goal, 360.0)
			yaw_deg = _yaw_goal
