class_name RobotHaptics
extends Node
## Gamepad rumble. Reads the robot's state only, like RobotAudio. Two layers per tool (human):
## - holding the button: a light idle buzz (the pad / blade spinning);
## - doing real work (waxing floor that is not waxed yet, cutting grass of any height): a firmer
##   buzz plus little irregular "bites", so you feel it working.
## Godot rumble is a one-shot with a duration, so it is re-armed every short tick and simply runs
## out when the button is released.

const TICK := 0.08          # s between re-arms (each lasts a little longer, so no gaps)
const IDLE_WEAK := 0.08     # held, nothing to do: the pad / blade just spinning
const IDLE_STRONG := 0.0
const WAX_WEAK := 0.5       # heading into bare wood: much stronger (human: "bem mais forte")
const WAX_STRONG := 0.28
const MOW_WEAK := 0.45      # cutting grass: much stronger, rough, with bites (human: "mesma coisa na lâmina")
const MOW_STRONG := 0.26
const BITE := 0.3          # extra strong-motor kick on a bite
const CUT_EPS := 0.01       # any grass above the cut height counts as cutting (even short tufts)
const GRIT_WEAK := 1.0      # vacuuming dust: dry, crackly clicks (human: "mais seca, craqueladinha")
const GRIT_PULSE := 0.04    # each click is very short, so it reads as a crackle, not a buzz
const PAINT_STRONG := 0.18   # paint on the wheels: a sticky, unpleasant low judder (human: "vibração ruinzinha")
const PAINT_WEAK := 0.05
const PAINT_PICKUP := 0.45  # extra kick the moment the wheels pick paint up
const SCRUB_WEAK := 0.22    # side brushes scrubbing (SQUARE): bristly
const SCRUB_STRONG := 0.04
const DRY_WEAK := 0.1       # Secador blowing: a soft hum

var robot: Robot
var _t := 0.0
var _clock := 0.0
var _bite_in := 0.0
var _rng := RandomNumberGenerator.new()
var _last_paint := 0.0
var _stick := 0.0  ## sticky judder phase
var _grit_in := 0.0  ## s to the next dust click
var _light_product := &""  ## product the pad light shows (re-sent when a pad connects)
var _light_pads := 0


static func attach(parent: Node, r: Robot) -> RobotHaptics:
	var h := RobotHaptics.new()
	h.name = "RobotHaptics"
	h.robot = r
	parent.add_child(h)
	return h


func _ready() -> void:
	_rng.randomize()


func _process(delta: float) -> void:
	if robot == null or not is_instance_valid(robot):
		return
	_update_light()
	_clock += delta
	_bite_in -= delta
	_t -= delta
	_grit_in -= delta
	var waxing := robot.mopping and robot.product == &"cera"
	var mowing := robot.mowing
	# dust crackle runs per frame (short clicks need finer timing than the tick); only when no
	# other rumble is going, so it never chops a tool buzz
	if not (waxing or mowing) and _last_paint <= 0.02:
		_grit_crackle()
	if _t > 0.0:
		return
	_t = TICK
	var paint := _paint_rumble()
	if not (waxing or mowing):
		if robot.scrubbing or robot.polishing or robot.drying or robot.blowing or robot.suctioning:
			# side brushes: a light bristly buzz with a little jitter; dryer: a smooth soft hum
			var b := SCRUB_WEAK * (0.75 + 0.25 * _rng.randf()) if (robot.scrubbing or robot.polishing) else DRY_WEAK
			_send(maxf(b, paint.x), maxf(SCRUB_STRONG if robot.scrubbing else 0.0, paint.y))
			return
		if paint != Vector2.ZERO:
			_send(paint.x, paint.y)
		return
	var speed := Vector2(robot.velocity.x, robot.velocity.z).length()
	var k := 0.6 + 0.4 * clampf(speed / maxf(robot.max_speed, 0.01), 0.0, 1.0)
	var p := robot.patch_here
	var weak := IDLE_WEAK
	var strong := IDLE_STRONG
	if waxing:
		var bare := p != null and p.wants_wax() and _ahead_min(p, &"wax") < 0.5
		if bare:
			weak = WAX_WEAK * (0.85 + 0.15 * sin(_clock * TAU * 1.6))
			strong = WAX_STRONG
			if _bite_in <= 0.0:  # gentle grabs as the pad meets bare wood
				_bite_in = _rng.randf_range(0.25, 0.45)
				strong += BITE * 0.8
	else:
		var cutting := p != null and p.grass and _ahead_max(p) > FloorPatch.GRASS_CUT + CUT_EPS
		if cutting:
			weak = MOW_WEAK * (0.8 + 0.2 * _rng.randf())
			strong = MOW_STRONG
			if _bite_in <= 0.0:  # the blade biting into tufts
				_bite_in = _rng.randf_range(0.07, 0.18)
				strong += BITE
	_send(maxf(weak * k, paint.x), maxf(strong * k, paint.y))


## PlayStation pads: the light bar shows the selected product's colour (native Input API; pads
## without a light just ignore it).
func _update_light() -> void:
	var pads := Input.get_connected_joypads()
	if robot.product == _light_product and pads.size() == _light_pads:
		return
	_light_product = robot.product
	_light_pads = pads.size()
	var c: Color = DirtKinds.PRODUCTS[robot.product][1] if DirtKinds.PRODUCTS.has(robot.product) else Color.WHITE
	for pad in pads:
		if Input.has_joy_light(pad):
			Input.set_joy_light(pad, c)


func _send(weak: float, strong: float) -> void:
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), TICK * 1.6)


## Vacuuming over dust: dry crackle, i.e. very short clicks on the fast (weak) motor at random
## gaps, closer together on dirtier floor, like grit rattling up the tube (human).
func _grit_crackle() -> void:
	if _grit_in > 0.0:
		return
	var dust: float = robot.floor_here.x
	var speed := Vector2(robot.velocity.x, robot.velocity.z).length()
	if dust < 0.03 or speed < 0.05:
		_grit_in = 0.05
		return
	var d := clampf(dust * 1.5, 0.0, 1.0)
	_grit_in = _rng.randf_range(lerpf(0.16, 0.04, d), lerpf(0.4, 0.12, d))
	if _rng.randf() < 0.2:  # now and then a little burst of two clicks
		_grit_in = GRIT_PULSE * 1.6
	var w := GRIT_WEAK * _rng.randf_range(0.75, 1.0)
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, w, w * 0.4, GRIT_PULSE)  # stronger (human)


## Wet paint on the wheels while driving: an uneven, sticky low judder (stop-start, like tacky
## tyres peeling off the floor), plus a bump when paint is picked up. (weak, strong) or ZERO.
func _paint_rumble() -> Vector2:
	var load_now: float = robot.paint_load
	var picked := load_now > _last_paint + 0.004
	_last_paint = load_now
	var speed := Vector2(robot.velocity.x, robot.velocity.z).length()
	if load_now <= 0.02 or speed < 0.1:
		return Vector2(0.0, PAINT_PICKUP) if picked else Vector2.ZERO
	_stick += TICK * (3.0 + 4.0 * _rng.randf())
	var judder := 0.45 + 0.55 * absf(sin(_stick * PI))  # irregular peel rhythm
	var k := clampf(load_now * 2.0, 0.35, 1.0) * clampf(speed / maxf(robot.max_speed, 0.01), 0.3, 1.0)
	var strong := PAINT_STRONG * k * judder + (PAINT_PICKUP if picked else 0.0)
	return Vector2(PAINT_WEAK * k, strong)


func _probe_points() -> Array[Vector3]:
	var fwd := Vector3(robot.velocity.x, 0.0, robot.velocity.z)
	fwd = fwd.normalized() if fwd.length() > 0.05 else -robot.global_basis.z
	var c := robot.global_position
	return [c, c + fwd * Robot.RADIUS * 0.6, c + fwd * Robot.RADIUS * 1.3]


## Tallest grass under / just ahead of the robot.
func _ahead_max(p: FloorPatch) -> float:
	var m := 0.0
	for q in _probe_points():
		m = maxf(m, p.grass_height(q))
	return m


## Least waxed cover under / just ahead of the robot.
func _ahead_min(p: FloorPatch, _what: StringName) -> float:
	var m := 1.0
	for q in _probe_points():
		m = minf(m, p.wax_at(q))
	return m
