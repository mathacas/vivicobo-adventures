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
const S_EMPTY := preload(DIR + "sfx/robot/tank_empty.wav")  ## dry sputter + falling boop (synth)
const S_GRIT: Array[AudioStream] = [
	preload(DIR + "sfx/robot/vacuum_grit_01.wav"), preload(DIR + "sfx/robot/vacuum_grit_02.wav"),
	preload(DIR + "sfx/robot/vacuum_grit_03.wav"), preload(DIR + "sfx/robot/vacuum_grit_04.wav"),
	preload(DIR + "sfx/robot/vacuum_grit_05.wav"), preload(DIR + "sfx/robot/vacuum_grit_06.wav")]
const S_GRIT_LOW: Array[AudioStream] = [
	preload(DIR + "sfx/robot/vacuum_grit_low_01.wav"), preload(DIR + "sfx/robot/vacuum_grit_low_02.wav"),
	preload(DIR + "sfx/robot/vacuum_grit_low_03.wav"), preload(DIR + "sfx/robot/vacuum_grit_low_04.wav")]
const S_SQUEAK: Array[AudioStream] = [  ## 01, 03 forward stroke; 02, 04 the return
	preload(DIR + "sfx/robot/rag_squeak_01.wav"), preload(DIR + "sfx/robot/rag_squeak_02.wav"),
	preload(DIR + "sfx/robot/rag_squeak_03.wav"), preload(DIR + "sfx/robot/rag_squeak_04.wav")]
const S_BOING: Array[AudioStream] = [
	preload(DIR + "sfx/robot/hop_boing_01.wav"), preload(DIR + "sfx/robot/hop_boing_02.wav"),
	preload(DIR + "sfx/robot/hop_boing_03.wav")]
const S_LAND: Array[AudioStream] = [
	preload(DIR + "sfx/robot/hop_land_01.wav"), preload(DIR + "sfx/robot/hop_land_02.wav"),
	preload(DIR + "sfx/robot/hop_land_03.wav")]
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
const DB_BLOWER := -15.0  ## Secador: soft warm whoosh (synthesised noise, muffled bus)
const DB_SCRUB := -20.0   ## side brushes: low soft brushing swishes
const BLOWER_SECONDS := 2.0
const DB_SNIP := -15.0
const DB_BOING := -14.0  ## hop take-off "pup"
const DB_LAND := -15.0   ## hop landing thud
const DB_SQUEAK := -17.0  ## rag "nhaque" while lifting a stain on a hard floor (human)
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
const DB_EMPTY := -14.0  ## tank empty with the button held (human: one cue for every liquid)
const EMPTY_RUMBLE := true  ## a light pad buzz with the empty cue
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
var _blower: AudioStreamPlayer
var _blower_db := SILENT
var _scrub_in := 0.0
var _dry_was := false  ## tank empty with its button held, last frame (cue on the rising edge)
var _lifting := false  ## a stain under the robot is coming off this frame
var _snip_in := 0.0
var _hop_was := -1.0  ## Robot._hop_t last frame (< 0 = on the ground)
var _squeak_in := 0.0
var _squeak_back := false
var _stain_seen := {}  ## FloorPatch -> its stain left (_k_left.y) last frame
var _mowed_seen := {}  ## FloorPatch -> its mowed_total last frame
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
	_blower = _loop(blower_stream())
	_blower.bus = _motor.bus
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
	var wax: bool = (robot.mopping and robot.product == &"cera") or robot.get(&"polishing") == true  # the polisher hums too
	var suck: bool = robot.get(&"suctioning") == true  # Aspirar: the motor strains higher and louder
	var strain: float = float(robot.get(&"scrub_strain")) if robot.get(&"scrubbing") == true else 0.0  # Esfregar on a bare floor: it labours
	var wet := robot.mopping and not wax
	var dry := _tank_dry()
	if dry and not _dry_was:
		_shot(S_EMPTY, DB_EMPTY, _rng.randf_range(0.97, 1.03))
		if EMPTY_RUMBLE:
			Input.start_joy_vibration(0, 0.25, 0.0, 0.12)
	_dry_was = dry

	# vacuum motor: always on; idles low, rises in pitch and level with speed
	_motor_db = _ease_db(_motor_db, (4.0 if suck else lerpf(-6.0, 0.0, minf(k, 1.0)) + 3.0 * strain) + DB_MOTOR + _zoom_db(), delta, 3.0)
	_motor.volume_db = _motor_db
	_motor.pitch_scale = lerpf(_motor.pitch_scale, (1.25 if suck else (0.85 + 0.08 * k) * (1.0 - 0.16 * strain)), 1.0 - exp(-(3.0 if suck else 5.0) * delta))

	# waxer hum while waxing (eases in/out, a little higher when moving)
	# dragging carried wax off the waxed area: the hum thins out (softer, a touch higher) as the pad runs dry
	var dry_pad: float = 1.0 - float(robot.get(&"wax_carry")) if robot.get(&"wax_dragging") == true else 0.0
	_waxer_db = _ease_db(_waxer_db, (DB_WAXER + lerpf(-4.0, 0.0, minf(k, 1.0)) - 6.0 * dry_pad) if wax else SILENT, delta, 5.0)
	_waxer.volume_db = _waxer_db
	_waxer.pitch_scale = lerpf(_waxer.pitch_scale, 0.95 + 0.12 * minf(k, 1.0) + 0.1 * dry_pad, 1.0 - exp(-4.0 * delta))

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
	_blow_and_scrub(delta, k)
	_hop_tick()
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
	# on a rug the brushes ride above the floor (Robot skips cleaning there): the dust under it is not sucked
	if dust < 0.04 or k < 0.06 or robot.mowing or robot.get(&"rug_here") != null:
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
## (pitch dips) and snips sprinkle on top. The snips follow the grass REALLY cut this frame
## (FloorPatch.mowed_total diffs): any cut at all ticks, sparse for a leftover tuft, dense and louder
## for tall grass at speed; nothing cut, no ticks (human).
func _mow(delta: float, k: float) -> void:
	var on: bool = robot.get(&"mowing") == true
	var cut := 0.0
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if p.grass:
			var m: float = p.mowed_total
			cut += maxf(m - float(_mowed_seen.get(p, m)), 0.0)
			_mowed_seen[p] = m
	var rate := cut / maxf(delta, 1e-4)        # m² x height per second
	var cutting := rate > 1e-6
	var amount := sqrt(clampf(rate / 0.25, 0.0, 1.0))  # 0 = a last tuft, 1 = tall grass at full speed
	_mower_db = _ease_db(_mower_db, (DB_MOWER + 1.5 * amount) if on else SILENT, delta, 5.0)
	_mower.volume_db = _mower_db
	var want_pitch := (0.95 + 0.1 * minf(k, 1.0)) * (1.0 - 0.07 * amount)
	_mower.pitch_scale = lerpf(_mower.pitch_scale, want_pitch, 1.0 - exp(-4.0 * delta))
	if not cutting:
		_snip_in = minf(_snip_in, 0.04)  # the first blade that touches grass ticks at once
		return
	_snip_in -= delta * lerpf(4.0, 16.0, amount)  # ticks per second
	if _snip_in <= 0.0:
		_snip_in = _rng.randf_range(0.7, 1.3)
		_shot(S_SNIP[_rng.randi() % S_SNIP.size()], DB_SNIP + lerpf(-8.0, 0.0, amount) + _rng.randf_range(-3.0, 0.0), _rng.randf_range(0.85, 1.2))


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


## Secador blower (eases in with a spin-up pitch, coasts down) and the side brushes' soft swishes.
func _blow_and_scrub(delta: float, k: float) -> void:
	var on: bool = robot.get(&"drying") == true or robot.get(&"blowing") == true  # dryer and Soprador share the air
	_blower_db = _ease_db(_blower_db, (DB_BLOWER + lerpf(-1.5, 0.0, minf(k, 1.0))) if on else SILENT, delta, 4.0 if on else 2.5)
	_blower.volume_db = _blower_db
	_blower.pitch_scale = lerpf(_blower.pitch_scale, 1.0 if on else 0.7, 1.0 - exp(-(3.0 if on else 1.2) * delta))
	_lifting = _stain_lifting()
	# brushes, the foam fizzing off, and (human) a still-wet stain coming off under the wheels after
	# MOP is let go: the scrub follows "wet floor being cleaned", the water swish only the held button
	var wet_lift := _lifting  # a stain only comes off a wet floor (dry vacuuming never lifts it)
	var brushing: bool = robot.get(&"scrubbing") == true and not _soap_dry()
	if brushing or robot.get(&"rinsing_foam") == true or wet_lift:
		_scrub_in -= delta * (0.7 + minf(k, 1.0))
		if _scrub_in <= 0.0:
			_scrub_in = _rng.randf_range(0.22, 0.4)
			_shot(S_SWISH[_rng.randi() % S_SWISH.size()], DB_SCRUB + _rng.randf_range(-3.0, 0.0), _rng.randf_range(0.6, 0.78))
	else:
		_scrub_in = minf(_scrub_in, 0.05)
	_rag_squeak(delta, k)


## A soft blower loop made in code (no file): pinkish noise through a gentle low-pass, a slow airy
## swell and a faint motor hum; the ends crossfade so the loop has no seam.
static func blower_stream() -> AudioStreamWAV:
	const RATE := 22050
	var n := int(BLOWER_SECONDS * RATE)
	var fade := int(0.25 * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp := 0.0
	var lp2 := 0.0
	for i in n + fade:
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.18
		lp2 += (lp - lp2) * 0.35
		var swell := 0.85 + 0.15 * sin(t * TAU * 0.5) + 0.05 * sin(t * TAU * 3.0)
		raw[i] = lp2 * 2.2 * swell + sin(t * TAU * 150.0) * 0.04 + sin(t * TAU * 300.0) * 0.015
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := raw[i]
		if i < fade:
			var a := float(i) / fade  # crossfade with the tail past the loop end
			v = raw[i] * a + raw[n + i] * (1.0 - a)
		data.encode_s16(i * 2, int(clampf(v * 0.5, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = n
	return s


## Rag squeak, "nhaque, nhaque" (human): back-and-forth cloth strokes layered over the water scrub,
## only while a stain is REALLY coming off (the patch's stain left drops this frame) on a smooth
## hard floor (no rug, low porosity, not grass). Strokes alternate forward / return; faster at speed.
func _rag_squeak(delta: float, k: float) -> void:
	var p := robot.patch_here
	var lifting := _lifting
	var hard := p != null and not p.grass and p.porosity < 0.6 and robot.get(&"rug_here") == null
	if not (lifting and hard):
		_squeak_in = minf(_squeak_in, 0.08)
		return
	_squeak_in -= delta * lerpf(1.0, 1.6, minf(k, 1.0))
	if _squeak_in > 0.0:
		return
	_squeak_in = _rng.randf_range(0.3, 0.4)
	var i := (2 if _rng.randf() < 0.5 else 0) + (1 if _squeak_back else 0)
	_shot(S_SQUEAK[i], DB_SQUEAK + _rng.randf_range(-3.0, 0.0), _rng.randf_range(0.93, 1.08))
	_squeak_back = not _squeak_back


## Hop: a springy "pup" when the wheels leave the floor (end of the crouch), a soft thud on landing.
## Each hop pitches a little at random; chained hops (Robot._hop_boost) climb a bit higher.
func _hop_tick() -> void:
	var h: Variant = robot.get(&"_hop_t")
	if h == null:
		return
	var t := float(h)
	var boost: float = float(robot.get(&"_hop_boost")) if robot.get(&"_hop_boost") != null else 0.0
	var chain := 1.0 + boost * 2.2  # +0.09 max boost -> ~+20 % pitch
	if t >= Robot.HOP_ANTIC and _hop_was < Robot.HOP_ANTIC:
		_shot(S_BOING[_rng.randi() % S_BOING.size()], DB_BOING + _rng.randf_range(-2.0, 0.0), _rng.randf_range(0.94, 1.06) * chain)
	elif t < 0.0 and _hop_was >= 0.0:
		_shot(S_LAND[_rng.randi() % S_LAND.size()], DB_LAND + _rng.randf_range(-2.0, 0.0), _rng.randf_range(0.92, 1.08) * (1.0 + boost))
	_hop_was = t


## The stain under the robot is coming off this frame (the patch's stain left drops), whatever does it.
func _stain_lifting() -> bool:
	var p := robot.patch_here
	if p == null:
		return false
	var left: Variant = p.get(&"_k_left")
	if not left is Vector3:
		return false
	var s: float = (left as Vector3).y
	var lifting := s < float(_stain_seen.get(p, s)) - 1e-4
	_stain_seen[p] = s
	return lifting


## A liquid ran out with its button still held: MOP with an empty tank (Robot._empty_t), or Sabão
## SQUARE with the soap tank empty and no soap left under the brushes to work into foam.
func _tank_dry() -> bool:
	return float(robot.get(&"_empty_t")) > 0.0 or _soap_dry()


func _soap_dry() -> bool:
	if robot.get(&"scrubbing") != true or robot.product != &"desengordurante":
		return false
	if float(robot.tanks.get(&"desengordurante", 0.0)) > 0.0 or robot.get(&"rug_here") != null:
		return false
	var b: Variant = robot.get(&"brushes")
	var out: bool = b != null and float(b.call(&"amount")) > 0.3  # brushes down: no false cue while they unfold
	return out and robot.get(&"_foaming") != true and float(robot.get(&"soap_carry")) <= 0.05
