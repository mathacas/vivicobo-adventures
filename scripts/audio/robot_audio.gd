class_name RobotAudio
extends Node
## All of the robot's sounds (first batch, human: cozy and subtle, mixed low). It only READS the
## robot each physics frame (velocity, mopping, product, tanks, paint_load, wheel_open...) and listens
## to FloorPatch signals, so no gameplay script needs a hook. Attach after the robot exists:
##   RobotAudio.attach(level, robot)
## Sounds: assets/audio/ (sources and licences in assets/audio/LICENSES.md, rebuilt by
## tools/audio/build_robot_audio.gd). Plain (non-positional) players: one robot, fixed iso camera.

const DIR := "res://assets/audio/"
const S_MOTOR := preload(DIR + "sfx/robot/motor_loop.wav")
const S_WAXER := preload(DIR + "sfx/robot/waxer_hum_loop.wav")
const S_REFILL := preload(DIR + "sfx/robot/refill_loop.wav")
const S_SONAR := preload(DIR + "sfx/robot/sonar_ping.wav")
const S_MOWER := preload(DIR + "sfx/robot/mower_loop.wav")
const S_GRIT: Array[AudioStream] = [
	preload(DIR + "sfx/robot/vacuum_grit_01.wav"), preload(DIR + "sfx/robot/vacuum_grit_02.wav"),
	preload(DIR + "sfx/robot/vacuum_grit_03.wav"), preload(DIR + "sfx/robot/vacuum_grit_04.wav"),
	preload(DIR + "sfx/robot/vacuum_grit_05.wav"), preload(DIR + "sfx/robot/vacuum_grit_06.wav")]
const S_GRIT_LOW: Array[AudioStream] = [
	preload(DIR + "sfx/robot/vacuum_grit_low_01.wav"), preload(DIR + "sfx/robot/vacuum_grit_low_02.wav"),
	preload(DIR + "sfx/robot/vacuum_grit_low_03.wav"), preload(DIR + "sfx/robot/vacuum_grit_low_04.wav")]
const S_SNIP: Array[AudioStream] = [
	preload(DIR + "sfx/robot/grass_snip_01.wav"), preload(DIR + "sfx/robot/grass_snip_02.wav"),
	preload(DIR + "sfx/robot/grass_snip_03.wav"), preload(DIR + "sfx/robot/grass_snip_04.wav"),
	preload(DIR + "sfx/robot/grass_snip_05.wav")]
const S_SWISH: Array[AudioStream] = [
	preload(DIR + "sfx/robot/mop_swish_01.wav"), preload(DIR + "sfx/robot/mop_swish_02.wav"),
	preload(DIR + "sfx/robot/mop_swish_03.wav"), preload(DIR + "sfx/robot/mop_swish_04.wav")]
const S_BUBBLE: Array[AudioStream] = [
	preload(DIR + "sfx/robot/bubble_pop_01.wav"), preload(DIR + "sfx/robot/bubble_pop_02.wav"),
	preload(DIR + "sfx/robot/bubble_pop_03.wav"), preload(DIR + "sfx/robot/bubble_pop_04.wav")]
const S_PAINT: Array[AudioStream] = [
	preload(DIR + "sfx/robot/paint_stick_01.wav"), preload(DIR + "sfx/robot/paint_stick_02.wav"),
	preload(DIR + "sfx/robot/paint_stick_03.wav")]
const S_BUMP: Array[AudioStream] = [
	preload(DIR + "sfx/kenney/impactSoft_medium_000.ogg"), preload(DIR + "sfx/kenney/impactSoft_medium_001.ogg"),
	preload(DIR + "sfx/kenney/impactSoft_medium_002.ogg")]
const S_PROP: Array[AudioStream] = [
	preload(DIR + "sfx/kenney/impactGeneric_light_000.ogg"), preload(DIR + "sfx/kenney/impactGeneric_light_001.ogg"),
	preload(DIR + "sfx/kenney/impactGeneric_light_002.ogg")]
const S_FULL := preload(DIR + "sfx/kenney/glass_002.ogg")
const S_WHEEL_OPEN := preload(DIR + "ui/caseportman/Menu_Open.wav")
const S_WHEEL_CLOSE := preload(DIR + "ui/caseportman/Menu_Close.wav")
const S_WHEEL_HOVER := preload(DIR + "ui/caseportman/Highlight.wav")
const S_WHEEL_PICK := preload(DIR + "ui/caseportman/Confirm.wav")
const S_DONE := preload(DIR + "ui/caseportman/Success.wav")
const S_WAXED := preload(DIR + "ui/caseportman/Currency.wav")

## Mix (dB on the player; the files are already levelled quiet). Human: "mix lower than you think".
const DB_MOTOR := -19.5  # muffled hum (human: -13 too loud, then -40%, then -30% more)
const DB_MOTOR_ZOOM := 6.0  ## extra dB at the closest camera zoom (human: "no zoom máximo a gente escuta mais alto")
const DB_WAXER := -16.0
const DB_REFILL := -14.0  # synthesised gentle pour (human: the fizz was not cozy)
const DB_MOWER := -18.0  ## soft blade whir (muffled like the motor)
const DB_SNIP := -15.0
const DB_GRIT := -12.0  ## dust ticking up the tube (human: a bit louder, only on dirty floor)
const GRIT_LOW := true  ## experiment (human): ~1 in 3 grit clicks is a lower "toc" pebble; false = old dry ticks only
const DB_SWISH := -16.0  # water scrub, quieter (human: "pode ser um pouquinho mais baixo")
const DB_BUBBLE := -12.0
const DB_PAINT := -10.0
const PAINT_SOUND := false  # off: "não parece som de tinta" (human)
const DB_SONAR := -12.0
const DB_BUMP := -20.0
const DB_PROP := -22.0
const DB_UI := -20.0
const DB_JINGLE := -16.0
const SILENT := -60.0

var robot: Robot

var _motor: AudioStreamPlayer
var _waxer: AudioStreamPlayer
var _refill: AudioStreamPlayer
var _mower: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []  ## one-shots, round robin
var _pool_i := 0
var _rng := RandomNumberGenerator.new()

var _motor_db := SILENT
var _waxer_db := SILENT
var _refill_db := SILENT
var _mower_db := SILENT
var _snip_in := 0.0
var _grit_in := 0.0
var _grit_pool: Array[AudioStreamPlayer] = []  ## own players: frequent ticks never cut longer sounds
var _grit_i := 0
var _swish_in := 0.0
var _bubble_in := 0.0
var _paint_in := 0.0
var _last_paint := 0.0
var _last_tanks := 0.0
var _refilling := 0.0      ## > 0 while the base is filling the tanks (short hold)
var _last_sonar := 100.0
var _wheel_was := false
var _hover_was := &""
var _product_was := &""
var _touching := false
var _bump_cd := 0.0
var _jingle_cd := 0.0
var _prop_speed := {}       ## RigidBody3D -> last speed
var _prop_cd := {}          ## RigidBody3D -> cooldown


static func attach(level: Node, r: Robot) -> RobotAudio:
	var a := RobotAudio.new()
	a.name = "RobotAudio"
	a.robot = r
	level.add_child(a)  # after the robot: its physics step runs after the robot moved
	return a


func _ready() -> void:
	_rng.randomize()
	_motor = _loop(S_MOTOR)
	_motor.bus = _muffled_bus()
	_waxer = _loop(S_WAXER)
	_refill = _loop(S_REFILL)
	_mower = _loop(S_MOWER)
	_mower.bus = _motor.bus
	for i in 4:
		var gp := AudioStreamPlayer.new()
		add_child(gp)
		_grit_pool.append(gp)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for p: Node in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		_hook_patch(p)
	get_tree().node_added.connect(_on_node_added)
	if robot:
		_product_was = robot.product
		_last_tanks = _tank_sum()
		_last_sonar = float(robot.get(&"_sonar_age"))


func _loop(s: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = SILENT
	add_child(p)
	p.play(randf() * 1.5)
	return p


func _on_node_added(n: Node) -> void:
	if n is FloorPatch:
		_hook_patch.call_deferred(n)


func _hook_patch(p: Node) -> void:
	if not is_instance_valid(p) or not p.has_signal(&"completed"):
		return
	if not p.is_connected(&"completed", _on_completed):
		p.connect(&"completed", _on_completed)
	if p.has_signal(&"waxed_done") and not p.is_connected(&"waxed_done", _on_waxed):
		p.connect(&"waxed_done", _on_waxed)


func _on_completed(_p: Node) -> void:
	if _jingle_cd <= 0.0:  # several patches finishing together: one jingle
		_jingle_cd = 0.6
		_shot(S_DONE, DB_JINGLE, 1.0)


func _on_waxed(_p: Node) -> void:
	if _jingle_cd <= 0.0:
		_jingle_cd = 0.6
		_shot(S_WAXED, DB_JINGLE, 1.0)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(robot):
		return
	_bump_cd -= delta
	_jingle_cd -= delta
	var speed := Vector2(robot.velocity.x, robot.velocity.z).length()
	var k := clampf(speed / maxf(robot.max_speed, 0.01), 0.0, 1.6)  # > 1 while running
	var wax := robot.mopping and robot.product == &"cera"
	var wet := robot.mopping and not wax

	# vacuum motor: always on; idles low, rises in pitch and level with speed
	_motor_db = _ease_db(_motor_db, lerpf(-6.0, 0.0, minf(k, 1.0)) + DB_MOTOR + _zoom_db(), delta, 3.0)
	_motor.volume_db = _motor_db
	_motor.pitch_scale = lerpf(_motor.pitch_scale, 0.85 + 0.08 * k, 1.0 - exp(-5.0 * delta))

	# waxer hum while waxing (eases in/out, a little higher when moving)
	_waxer_db = _ease_db(_waxer_db, (DB_WAXER + lerpf(-4.0, 0.0, minf(k, 1.0))) if wax else SILENT, delta, 5.0)
	_waxer.volume_db = _waxer_db
	_waxer.pitch_scale = lerpf(_waxer.pitch_scale, 0.95 + 0.12 * minf(k, 1.0), 1.0 - exp(-4.0 * delta))

	# mop swish: a soft water gesture every so often while it moves, faster when faster
	if wet and k > 0.08:
		_swish_in -= delta
		if _swish_in <= 0.0:
			_swish_in = lerpf(0.95, 0.5, minf(k, 1.0)) * _rng.randf_range(0.85, 1.15)
			_shot(S_SWISH[_rng.randi() % S_SWISH.size()], DB_SWISH + lerpf(-5.0, 0.0, minf(k, 1.0)), _rng.randf_range(0.92, 1.1))
	else:
		_swish_in = minf(_swish_in, 0.12)

	# detergent foam: sparse soft pops behind the pad (and a few after it stops)
	if wet and robot.product == &"desengordurante":
		_bubble_in -= delta * (0.6 + minf(k, 1.0))
		if _bubble_in <= 0.0:
			_bubble_in = _rng.randf_range(0.18, 0.7)
			_shot(S_BUBBLE[_rng.randi() % S_BUBBLE.size()], DB_BUBBLE + _rng.randf_range(-6.0, 0.0), _rng.randf_range(0.8, 1.35))

	_grit(delta, k)
	_mow(delta, k)
	_paint(delta, k)
	_refill_tick(delta)
	_sonar_tick()
	_wheel_tick()
	_bump_tick(speed)
	_props_tick(delta)


## Vacuum grit: little bits of dust ticking up the tube, sprinkled over the motor. Rate and level follow
## the dust under and just ahead of the robot (0..1) and the speed; a clean floor stays silent.
func _grit(delta: float, k: float) -> void:
	# floor_here is sampled under the centre, already sucked clean while driving: read the dust just
	# ahead of the front edge too (what is about to go up the tube)
	var dust: float = robot.floor_here.x
	var fwd := Vector3(robot.velocity.x, 0.0, robot.velocity.z)
	if robot.patch_here and fwd.length() > 0.05:
		var ahead := robot.global_position + fwd.normalized() * Robot.RADIUS * 1.05
		if robot.patch_here.contains(ahead):
			dust = maxf(dust, robot.patch_here.sample(ahead, FloorPatch.clock()).x)
	if dust < 0.04 or k < 0.06 or robot.mowing:
		_grit_in = minf(_grit_in, 0.05)
		return
	_grit_in -= delta * dust * (0.3 + minf(k, 1.2)) * 22.0
	if _grit_in > 0.0:
		return
	_grit_in = _rng.randf_range(0.6, 1.4)
	var p := _grit_pool[_grit_i]
	_grit_i = (_grit_i + 1) % _grit_pool.size()
	var low := GRIT_LOW and _rng.randf() < 0.33
	var set: Array[AudioStream] = S_GRIT_LOW if low else S_GRIT
	p.stream = set[_rng.randi() % set.size()]
	p.volume_db = DB_GRIT + lerpf(-9.0, 0.0, clampf(dust * 1.4, 0.0, 1.0)) + _rng.randf_range(-4.0, 0.0)
	p.pitch_scale = _rng.randf_range(0.8, 1.3)
	p.play()


## Mower (Cortador): a soft whir while the blade spins; on tall grass the blade bogs down a little
## (pitch dips) and crisp little snips sprinkle on top, denser on taller grass and at speed.
func _mow(delta: float, k: float) -> void:
	var on: bool = robot.get(&"mowing") == true
	var tall := 0.0
	if on and robot.patch_here and robot.patch_here.grass:
		var fwd := Vector3(robot.velocity.x, 0.0, robot.velocity.z)
		fwd = fwd.normalized() if fwd.length() > 0.05 else -robot.global_basis.z
		for o: float in [0.0, 0.6]:
			tall = maxf(tall, robot.patch_here.grass_height(robot.global_position + fwd * Robot.RADIUS * o))
	var cutting := tall > FloorPatch.GRASS_CUT + 0.01  # any tuft above the cut height snips, even short ones (human)
	_mower_db = _ease_db(_mower_db, (DB_MOWER + (1.5 if cutting else 0.0)) if on else SILENT, delta, 5.0)
	_mower.volume_db = _mower_db
	var want_pitch := (0.95 + 0.1 * minf(k, 1.0)) * (0.93 if cutting else 1.0)
	_mower.pitch_scale = lerpf(_mower.pitch_scale, want_pitch, 1.0 - exp(-4.0 * delta))
	if cutting:
		_snip_in -= delta * (0.4 + minf(k, 1.0)) * (0.5 + tall)
		if _snip_in <= 0.0:
			_snip_in = _rng.randf_range(0.05, 0.14)
			_shot(S_SNIP[_rng.randi() % S_SNIP.size()], DB_SNIP + lerpf(-6.0, 0.0, clampf(tall * 2.0, 0.0, 1.0)) + _rng.randf_range(-3.0, 0.0), _rng.randf_range(0.85, 1.2))


## Paint on the wheels: a tacky peel when it loads, then sticky ticks while it rolls the track out.
func _paint(delta: float, k: float) -> void:
	if not PAINT_SOUND:
		return
	var load_now: float = robot.paint_load
	if load_now > _last_paint + 0.004 and _paint_in <= 0.0:
		_paint_in = 0.14
		_shot(S_PAINT[_rng.randi() % S_PAINT.size()], DB_PAINT, _rng.randf_range(0.9, 1.15))
	elif load_now > 0.02 and k > 0.1:
		_paint_in -= delta * (0.5 + load_now) * minf(k, 1.0)
		if _paint_in <= 0.0:
			_paint_in = _rng.randf_range(0.28, 0.5)
			_shot(S_PAINT[_rng.randi() % S_PAINT.size()], DB_PAINT - 9.0 + load_now * 6.0, _rng.randf_range(0.95, 1.25))
	_paint_in -= delta
	_last_paint = load_now


## Refill at the water base: a fizzy fill while tanks rise next to a station, a soft ding when full.
func _refill_tick(delta: float) -> void:
	var sum := _tank_sum()
	var near := false
	for st: Node in get_tree().get_nodes_in_group(&"water_station"):
		var s3 := st as Node3D
		if s3 and Vector2(s3.global_position.x - robot.global_position.x, s3.global_position.z - robot.global_position.z).length() < 0.45:
			near = true
	if near and sum > _last_tanks + 0.001:
		_refilling = 0.25
	elif _refilling > 0.0:
		_refilling -= delta
		if _refilling <= 0.0 and near and _full():
			_shot(S_FULL, DB_UI - 2.0, 1.0)
	_last_tanks = sum
	_refill_db = _ease_db(_refill_db, DB_REFILL if _refilling > 0.0 else SILENT, delta, 7.0)
	_refill.volume_db = _refill_db
	_refill.pitch_scale = 0.9 + 0.25 * clampf(sum / (robot.water_max * robot.tanks.size()), 0.0, 1.0)


func _tank_sum() -> float:
	var s := 0.0
	for v: float in robot.tanks.values():
		s += v
	return s


func _full() -> bool:
	for v: float in robot.tanks.values():
		if v < robot.water_max - 0.01:
			return false
	return true


func _sonar_tick() -> void:
	var age: Variant = robot.get(&"_sonar_age")
	if age == null:
		return
	if float(age) < _last_sonar - 0.05:
		_shot(S_SONAR, DB_SONAR, 1.0)
	_last_sonar = float(age)


## L1 tool wheel: open / close, hovering a slice, picking a product (also keys 1-4).
func _wheel_tick() -> void:
	var open := robot.wheel_open
	if open != _wheel_was:
		_shot(S_WHEEL_OPEN if open else S_WHEEL_CLOSE, DB_UI, 1.0)
		_hover_was = robot.product
	elif open and robot.preview_product != &"" and robot.preview_product != _hover_was:
		_shot(S_WHEEL_HOVER, DB_UI - 2.0, _rng.randf_range(0.97, 1.05))
		_hover_was = robot.preview_product
	if robot.product != _product_was:
		_shot(S_WHEEL_PICK, DB_UI, 1.0)
		_product_was = robot.product
	_wheel_was = open


## Bumping into furniture or walls: a soft thud on a NEW contact, louder the faster it came in.
func _bump_tick(speed: float) -> void:
	var hit := false
	var into := 0.0
	for i in robot.get_slide_collision_count():
		var c := robot.get_slide_collision(i)
		if c.get_collider() is RigidBody3D:
			continue
		var n := c.get_normal()
		if absf(n.y) > 0.5:
			continue  # the floor
		hit = true
		var pre: Variant = robot.get(&"_pre_slide_speed")
		var v := float(pre) if pre != null else speed
		into = maxf(into, v * maxf(-Vector2(n.x, n.z).normalized().dot(_dir2()), 0.3))
	if hit and not _touching and _bump_cd <= 0.0 and into > 0.25:
		_bump_cd = 0.22
		var loud := clampf(into / (robot.max_speed * robot.run_mult), 0.0, 1.0)
		_shot(S_BUMP[_rng.randi() % S_BUMP.size()], DB_BUMP + lerpf(-8.0, 2.0, loud), _rng.randf_range(1.05, 1.25))
	_touching = hit


func _dir2() -> Vector2:
	var fwd := -robot.global_basis.z
	return Vector2(fwd.x, fwd.z).normalized()


## Pushable props: a light knock when one stops short (it hit a wall, furniture or another prop).
func _props_tick(delta: float) -> void:
	for n: Node in get_tree().get_nodes_in_group(&"physics_prop"):
		var rb := n as RigidBody3D
		if rb == null:
			continue
		var sp := rb.linear_velocity.length()
		var last: float = _prop_speed.get(rb, sp)
		var cd: float = _prop_cd.get(rb, 0.0) - delta
		if last - sp > 0.55 and cd <= 0.0 and not rb.freeze:
			cd = 0.25
			var loud := clampf((last - sp) / 2.0, 0.0, 1.0)
			_shot(S_PROP[_rng.randi() % S_PROP.size()], DB_PROP + lerpf(-6.0, 3.0, loud), _rng.randf_range(0.95, 1.3))
		_prop_cd[rb] = cd
		_prop_speed[rb] = sp
	if _prop_speed.size() > 64:  # forget freed props
		for rb: Variant in _prop_speed.keys():
			if not is_instance_valid(rb):
				_prop_speed.erase(rb)
				_prop_cd.erase(rb)


func _shot(s: AudioStream, db: float, pitch: float) -> void:
	var p := _pool[_pool_i]
	_pool_i = (_pool_i + 1) % _pool.size()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


## Smooth level changes in dB space (no clicks; fades feel like ease-in/out).
func _ease_db(cur: float, want: float, delta: float, rate: float) -> float:
	return lerpf(cur, want, 1.0 - exp(-rate * delta))


## A bus with a low-pass filter for the motor: heard through the robot's shell, muffled (human:
## "muito mais suave, mais abafado").
static func _muffled_bus() -> StringName:
	const NAME := &"RobotMuffled"
	if AudioServer.get_bus_index(NAME) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, NAME)
		AudioServer.set_bus_send(i, &"Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 600.0  # more muffled (human, twice)
		lp.resonance = 0.4
		AudioServer.add_bus_effect(i, lp)
	return NAME


## 0 dB at the default camera distance and farther, up to DB_MOTOR_ZOOM fully zoomed in.
func _zoom_db() -> float:
	var cam := get_viewport().get_camera_3d() as IsoCamera
	if cam == null:
		return 0.0
	var t := inverse_lerp(5.4, cam.min_distance, cam.distance)
	return DB_MOTOR_ZOOM * clampf(t, 0.0, 1.0)
