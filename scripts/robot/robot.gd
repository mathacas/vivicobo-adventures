class_name Robot
extends CharacterBody3D
## Vivicobô: a little robot vacuum (a plain cylinder for now).
## Drives toward the stick direction (camera-relative), turning like a Roomba. The vacuum is
## always on; holding MOP wets and scrubs the floor while there is water in the tank.
## Same speed and grip on every floor (wet too); only running drifts a little (run_accel).

signal water_changed(water: float, water_max: float)

const RADIUS := 0.17
const HEIGHT := 0.09
## Visual body: true = Blender model (RobotModel, assets/models/robot/robot.glb); false = the
## older procedural lathe body built in _build_body. Collision is the same either way.
const USE_MODEL := true
var _model: RobotModel

@export var max_speed := 1.1
@export var turn_speed := 12.0          ## rad/s (the body turns toward the stick; it drives that way at once)
@export var run_mult := 1.45            ## speed while RUN is held (human: was too fast at 1.8); vacuums and mops
var forced_run := false  ## tests
var forced_slow := -1.0  ## tests: 0..1 slow gear; negative = read the PRECISAO input ("modo precisão")
var forced_aim := Vector2.ZERO  ## tests: a right-stick vector (screen space); zero = read the input
const AIM_RATE := 3.2   ## rad/s Q/E turn the aim on the keyboard
const AIM_DEAD := 0.45  ## right stick past this = aiming
var _key_aim := NAN     ## keyboard aim angle while Q/E are held
const SLOW_MULT := 0.45  ## top speed at full slow gear (L2 all the way)
const SLOW_GRIP := 1.8   ## slow gear: acceleration and heading turn this much tighter
const PRECISION_SAVE := 0.9  ## "modo precisão": every tank spends this much at full L2 (human: finish a clean on the last drops)
var _slow := 0.0  ## 0..1 eased slow gear
@export var accel := 16.0              ## walking: tight, no slide (human: "controlar o robô normal")
@export var run_accel := 4.0           ## running: a little drift in the turns ("uma derrapadinha")
@export var run_mop_grip := 0.45       ## running while mopping: the wet mop skids (human: "vou derrapar")
@export var vacuum_rate := 5.0          ## dust removed per second (one pass cleans: the path is crisp)
@export var mop_rate := 1.2
@export var water_max := 100.0
@export var water_per_second := 9.0
@export var refill_per_second := 45.0
## Tank water per m² of full-depth puddle drunk (a 25 cm puddle gives about a third of the tank).
@export var puddle_water := 250.0
@export var mow_rate := 30.0             ## grass height cut per second while mowing: the blade cuts at once, crisp to its rim
                                         ## (human: partly cut tufts were left along the pass; 3.0 shrank them slowly)
## Blade reach as a share of the body radius: the blade tips poke out past the body, so one pass cuts a
## swath a bit wider than the robot (no tall fringe). Upgrades raise it (mow_reach()).
@export var mow_radius_mult := 1.15     ## level 1 (base blade; human: this size is good)
@export var lamina_plus_radius := 1.15  ## (unused: the Cortador Plus no longer widens the blade; reach is alcance_cortador, MOW_REACH)
@export var lamina_plus_rate := 2.5     ## and a cleaner cut: one pass takes the grass down, no patchy leftovers

## One tank per product (human: each has its own amount); `water` is the tank of the current product.
var tanks := {&"agua": 100.0, &"desengordurante": 100.0, &"thinner": 100.0, &"cera": 100.0}
## Tank sizes (ml, cera in g). `tanks` stay 0..water_max (% full); a bigger tank spends its % slower.
## Economy.apply_to writes tank_cap from the Oficina upgrades; the robot never reads the save.
const TANK_BASE := {&"agua": 500.0, &"desengordurante": 500.0, &"cera": 250.0, &"thinner": 250.0}
var tank_cap := TANK_BASE.duplicate()
var water: float:
	get:
		return tanks.get(product, 0.0) if DirtKinds.has_tank(product) else water_max  # the mower never runs out
	set(v):
		if DirtKinds.has_tank(product):
			tanks[product] = v
var mopping := false
## SQUARE (GameInput.SCRUB) = the selected tool's SECOND action (DirtKinds.ACTIONS; human):
## Água -> suctioning, Sabão -> scrubbing, Cera -> polishing, Cortador -> blowing, Thinner -> scraping.
var square := false
## Sabão + SQUARE: side brushes out, scrubbing hard in front (RobotSideBrushes); required on rugs.
var scrubbing := false
## Cera + SQUARE: the robot hops onto a spinning polish pad (RobotPolishSkirt) that polishes the milky wax into a mirror (only where there is wax).
var polishing := false
## Água + SQUARE: strong vacuum in a wide circle, nearby dust flows in (SuctionFX).
var suctioning := false
## Cortador + SQUARE: radial air puffs around the robot (BlowerFX). Visual stub: leaves come later.
var blowing := false
## Thinner + SQUARE: the scraper (RobotScraper): lifts StuckSpots and thinner-softened dried paint.
var scraping := false
var scraper: RobotScraper
var suction_fx: SuctionFX
var tow := SuctionTow.new()  ## Aspirar also draws in and tows light props (SuctionTow)
var blower_fx: BlowerFX
const SUCTION_R := 0.42        ## m: the wide Aspirar circle (the body is RADIUS)
var _suck_phase := 0

const SUCTION_LIFT := 2.2       ## dust lifted per second in the Aspirar ring (full dust gone in ~0.5 s)
const SUCTION_SPEED := 0.8     ## drive speed x while sucking
const FLOOR_FOAM_RATE := 4.0  ## floor suds laid per second by the soapy scrub (FloorPatch.add_foam)
const FLOOR_RINSE_RATE := 7.0 ## floor suds rinsed per second by the Água mop (one pass)
const SOAP_FILM := 0.22        ## the thin suds Ensaboar leaves on a floor (enough for a fast scrub)
const SOAP_FILM_RATE := 3.0
## Holding MOP with the dryer (product &"secador"): warm air dries the floor / rug ahead.
var drying := false
var forced_scrub := false  ## tests
var brushes: RobotSideBrushes
var skirt: RobotPolishSkirt  ## Cera + SQUARE: the polish pad under the whole robot
var blades: MowerBlades  ## Cortador: the spinning blades under the body (tips out to mow_reach())
var dryer_fx: DryerFX
## The rug under the robot's centre (null off rugs).
var rug_here: Rug
## Water picked up by the wheels on a soaked rug (0..1): wet wheel tracks on the floor after it.
var wet_load := 0.0
const SCRUB_SPEED := 0.82      ## drive speed x while scrubbing over soap (and while polishing)
const SCRUB_SPEED_BARE := 0.35 ## drive speed x while scrubbing a bare (unsoaped) floor: it soaps and scrubs
## 0..1 how hard Esfregar labours (bare floor = 1): slows it, the motor strains (RobotAudio).
var scrub_strain := 0.0
## 0..1 wax the polish pad carries off a waxed area (Robot._carry_wax).
var wax_carry := 0.0
## True while the pad is smearing its carried wax onto bare wood (RobotAudio, pad tint).
var wax_dragging := false
## 0..1 soap the scrub brushes carry off soaped spots (Robot._carry_soap).
var soap_carry := 0.0
var _soap_last := Vector3.ZERO
const SOAP_CARRY_M := 0.35    ## m of bare floor the carried soap lasts
var _carry_last := Vector3.ZERO
const WAX_CARRY_M := 1.25     ## m of bare wood the carried wax lasts (human: fades over ~1-1.5 m)
const SCRUB_POWER := 1.0       ## stain scrub per second (x mop_rate) at each disc
const PLUS_SAVE := 0.6         ## Sabão Plus / Cera Plus: that product spends this share of the tank
const SABAO_PLUS_POWER := 3.0  ## Sabão Plus: mop and scrub power on stains (oil, soap-stubborn stains go in one pass)
## Second-axis levels (Economy "lv" ids, written on `levels`): x RADIUS or x the base reach, per level 0..2.
const VACUUM_REACH := [1.07, 1.11, 1.15]  ## alcance_agua: the always-on vacuum, a little past the body
const MOW_REACH := [1.15, 1.27, 1.4]      ## alcance_cortador: the blade ring (x RADIUS)
const BLOW_REACH := [1.0, 1.25, 1.5]      ## alcance_cortador: the Soprar wind (x BlowerFX.REACH)
const POLISH_REACH := [1.0, 1.1, 1.2]     ## politriz: the polish pad
const DRY_REACH := [1.0, 1.25, 1.5]       ## alcance_secador: the still-standing warm area (x DRY_GROW_MAX)
const DRYER_PLUS := 1.8        ## Secador Plus (secador_turbo): dries this much faster, the warm area spreads 2x faster
const THINNER_PLUS_POWER := 3.0  ## Thinner Plus: dried paint dissolves in one pass
const THINNER_PLUS_SCRAPE := 2.5 ## Thinner Plus: the better spatula scrapes gum / tape / paint this much faster
var levels := {}  ## Economy.apply_to: second-axis upgrade levels (alcance_agua, alcance_cortador, politriz, alcance_secador)
const SCRUB_SOAP_USE := 1.5    ## with Sabão: soap tank spent x the mop rate (more than plain applying)
const DRY_RATE := 40.0         ## s of floor drying per second (a soaked spot under the robot dries in ~0.3 s)
var _dry_phase := 0
var _dry_r := RADIUS * 1.05     ## current drying radius (grows while standing still)
const DRY_GROW_MAX := 2.0      ## x RADIUS: the biggest the still-standing dry area grows
const DRY_GROW_SPEED := 0.35   ## x RADIUS per second it grows
var dryer_heat: DryerHeat
const RUG_SOAP_RATE := 1.6     ## rug soap per second (MOP with Sabão)
const RUG_RUIN_RATE := 3.0     ## thinner bleach per second on a rug or carpet (half a second marks it for good)
const RUG_SCRUB_RATE := 1.4    ## rug soap turned to foam per second (SCRUB)
const RUG_RINSE_RATE := 1.1    ## rug rinse per second (MOP with Água)
const RUG_DRY_RATE := 3.0      ## rug soak dried per second under the robot (Secador)
const RUG_WET_SLOW := 0.6      ## speed x on a fully soaked rug
const RUG_TRACK_M := 2.5       ## m of wet wheel tracks after leaving a soaked rug
const RUG_LIFT_K := 320.0      ## climb spring (visual pivot up by Rug.RUG_H)
const RUG_LIFT_C := 16.0
var _rug_lift := 0.0
var _rug_lift_v := 0.0
var _track_last := Vector3.ZERO
var _foaming := false
## Água rinsing foam off a rug this step (bubbles pop, a fizz): the rinse feedback.
var rinsing_foam := false
var _rinse_hinted := {}  ## rug -> true once the robot said "rinse it" / "foam gone"
## Hop (ACTION, cross): a very low hop, the rug-climb upgrade (items.suspensao = "Módulo de pulo").
## With it the robot hops onto a rug by itself when it drives into the edge; X hops any time, for fun.
const HOP_H := 0.035          ## m, peak height (very low)
const HOP_ANTIC := 0.08       ## s crouch (anticipation squash)
const HOP_AIR := 0.24         ## s in the air (stretch up, round at the top)
const HOP_LAND_KICK := 1.4    ## squash spring kick on landing (then it settles)
var _hop_t := -1.0
const HOP_CHAIN_S := 0.35     ## s after landing in which another hop chains (speed bonus)
const HOP_BOOST_STEP := 0.04  ## speed bonus per chained hop
const HOP_BOOST_MAX := 0.09   ## cap of the chained-hop bonus (human: +5-10%)
var _hop_boost := 0.0
var _land_t := -10.0
var _hop_y := 0.0
var _hop_s := 0.0
var _hop_pitch := 0.0
## Holding MOP with the mower (product &"cortador"): the blade spins and cuts grass; nothing gets wet.
var mowing := false
var running := false
var trail: RobotTrail
var bubbles: SoapBubbles
var thinner_fx: ThinnerFX
var clippings: GrassClippings
var _covered := 0.0
## Impulse per (m/s * kg) when bumping a physics prop.
@export var push_strength := 0.2
var _pre_slide_speed := 0.0
var _screen_mat: ShaderMaterial
var _screen_icon := 0
var _screen_lit := 0.0
var _screen_t := 0.0
var _run := 0.0  ## 0..1 eased run amount (body lean in curves follows it)
var floor_here := Vector3.ZERO          ## dust, stain, wetness under the robot
var patch_here: FloorPatch
## Optional: set by the level; the camera whose yaw makes input camera-relative.
var camera: Camera3D
## Tests set this to drive the robot without the InputMap.
var forced_input := Vector2.ZERO
var forced_mop := false

## Items found so far (DirtKinds.ITEMS ids). The scanner shows "?" for the missing ones.
## suspensao = "Módulo de pulo": hops onto rugs (debug ON for the prototype; off = the rug edge blocks the robot).
var items := {&"aspirador": true, &"pano": true, &"agua": true, &"cortador": true, &"desengordurante": true, &"thinner": true, &"cera": true, &"secador": true, &"suspensao": true}
## What the mop carries (DirtKinds.PRODUCTS), picked on the L1 wheel (ToolWheel).
var product := &"agua"
var soap_kind := &"comum"  ## the soap in the Sabão tank: Economy.best_soap() (comum / plus = antiallergic)
## The L1 wheel is open: the left stick picks a product, the robot stands still.
var wheel_open := false
## While the wheel is open: the pointed product, shown on the top screen (&"" = none).
var preview_product := &""
var scanner: RobotScanner

var _heading := 0.0
const CARVE_FROM := 1.05                 ## x max_speed: above a walk, turns carve and keep momentum
const CARVE_RATE := Vector2(6.0, 10.0)   ## rad/s the travel direction turns, at walk speed .. at 2x
const CARVE_BLEED := 1.2                 ## share of speed lost per second on a sharp turn (0 under ~60°)


func _ready() -> void:
	add_to_group(&"robot")
	_build_body()
	water = water_max
	scanner = RobotScanner.new()
	scanner.name = "Scanner"
	add_child(scanner)
	trail = RobotTrail.new()
	trail.name = "Trail"
	add_child(trail)
	trail.set_tint((SKINS[skin] as Array)[0])
	bubbles = SoapBubbles.new()
	bubbles.name = "SoapBubbles"
	add_child(bubbles)
	thinner_fx = ThinnerFX.new()
	thinner_fx.name = "ThinnerFX"
	add_child(thinner_fx)
	clippings = GrassClippings.new()
	clippings.name = "GrassClippings"
	add_child(clippings)
	brushes = RobotSideBrushes.new()
	brushes.name = "SideBrushes"
	_body.add_child(brushes)  # leans and bounces with the body
	scraper = RobotScraper.new(); scraper.name = "Scraper"; _body.add_child(scraper)  # Raspar
	skirt = RobotPolishSkirt.new()
	add_child(skirt)  # on the floor: the body hops onto it
	blades = MowerBlades.new()
	add_child(blades)  # on the floor: only the tips poke out past the body
	dryer_fx = DryerFX.new()
	dryer_fx.name = "DryerFX"
	add_child(dryer_fx)
	dryer_heat = DryerHeat.new()
	dryer_heat.name = "DryerHeat"
	add_child(dryer_heat)
	suction_fx = SuctionFX.new()
	suction_fx.name = "SuctionFX"
	add_child(suction_fx)
	blower_fx = BlowerFX.new()
	blower_fx.name = "BlowerFX"
	add_child(blower_fx)


func _physics_process(delta: float) -> void:
	if global_position.y < FALL_Y:
		_respawn_at_dock()  # safety net: fell out of the level (human: fell forever into a blue void)
	var now := FloorPatch.clock()
	patch_here = _patch_at(global_position)
	floor_here = patch_here.sample(global_position, now) if patch_here else Vector3.ZERO
	rug_here = Rug.at(get_tree(), global_position)
	# the rug edge blocks the robot until it has the suspension upgrade
	set_collision_mask_value(Rug.LAYER, not items.get(&"suspensao", false))
	square = not wheel_open and (forced_scrub or (InputMap.has_action(GameInput.SCRUB) and Input.is_action_pressed(GameInput.SCRUB)))
	scrubbing = square and product == &"desengordurante"
	polishing = square and product == &"cera"
	suctioning = square and product == &"agua"
	blowing = square and product == &"cortador"
	scraping = square and product == &"thinner"

	var input := forced_input
	if input == Vector2.ZERO and not wheel_open and InputMap.has_action(GameInput.MOVE_LEFT):
		input = Input.get_vector(GameInput.MOVE_LEFT, GameInput.MOVE_RIGHT, GameInput.MOVE_FORWARD, GameInput.MOVE_BACK)
	var dir := Vector3(input.x, 0.0, input.y)
	if camera:
		dir = dir.rotated(Vector3.UP, camera.global_rotation.y)

	# holding the scanner plants the robot on the spot: the stick only aims the cone (human)
	var aiming := scanner != null and scanner.is_active() and InputMap.has_action(GameInput.SCAN) and Input.is_action_pressed(GameInput.SCAN)
	var want_run := forced_run or (InputMap.has_action(GameInput.RUN) and Input.is_action_pressed(GameInput.RUN))
	running = want_run and dir.length() > 0.05
	_run = move_toward(_run, 1.0 if running else 0.0, delta * 4.0)
	var speed := max_speed
	speed *= lerpf(1.0, run_mult, _run)
	# slow gear (L2, analog): eased so pressing or releasing never snaps the speed
	var want_slow := forced_slow if forced_slow >= 0.0 else (Input.get_action_strength(GameInput.PRECISAO) if InputMap.has_action(GameInput.PRECISAO) else 0.0)
	_slow = lerpf(_slow, want_slow, 1.0 - exp(-8.0 * delta))
	speed *= lerpf(1.0, SLOW_MULT, _slow)
	speed *= 1.0 + _hop_boost  # chained hops: a small traversal bonus
	if scrubbing:
		# Esfregar over soap (floor suds, rug soap or foam) runs nearly free; over a bare floor it has to
		# soap AND scrub, much slower (human: soap everything first, then scrub). Eased, and heard.
		var want_strain := 1.0 - _soap_ahead()
		scrub_strain = lerpf(scrub_strain, want_strain, 1.0 - exp(-6.0 * delta))
		speed *= lerpf(SCRUB_SPEED, SCRUB_SPEED_BARE, scrub_strain)
	elif polishing:
		speed *= SCRUB_SPEED
	else:
		scrub_strain = lerpf(scrub_strain, 0.0, 1.0 - exp(-6.0 * delta))
	if suctioning:
		speed *= SUCTION_SPEED * tow.speed_mult()  # towing a prop: a little slower
	speed *= scraper.speed_mult() if scraper else 1.0  # Raspar: crawls while the bar grips gum/tape
	if rug_here:
		speed *= lerpf(1.0, RUG_WET_SLOW, rug_here.soak_at(global_position))  # a soaked rug drags
	# Same speed on every floor (human). Free 360 drive: it moves where the stick points right away,
	# at full speed in any direction; the body (and its face) turns toward the travel direction, so a
	# stick pointing behind reads as a short back-up while it turns around.
	# right stick (GameInput.RIGHT_STICK_TURNS_ROBOT): the robot faces where it points, apart from the travel
	var aim := _aim_angle(aiming, delta)
	var target := Vector3.ZERO
	if dir.length() > 0.05:
		var want := atan2(-dir.x, -dir.z)
		# the face snaps to where the stick points (human: "look quickly where I point"); the right stick's aim
		# wins over it below. Exponential ease: fast start, soft landing.
		if aiming:
			want = atan2(-dir.x, -dir.z)  # aiming the scanner: the stick turns the robot in place
		elif not is_nan(aim):
			want = aim
		_heading = lerp_angle(_heading, want, 1.0 - exp(-turn_speed * 2.5 * lerpf(1.0, SLOW_GRIP, _slow) * delta))
		if not aiming:
			target = dir.normalized() * speed * minf(dir.length(), 1.0)
	elif not is_nan(aim) and not aiming:
		_heading = lerp_angle(_heading, aim, 1.0 - exp(-turn_speed * 2.5 * delta))  # standing: turns in place to it
	rotation.y = _heading

	# no sliding when walking (wet or dry); a small drift only while running
	var a := lerpf(accel, run_accel * (run_mop_grip if mopping else 1.0), _run)
	a *= lerpf(1.0, SLOW_GRIP, _slow)  # slow gear: tighter, more precise direction changes
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var cur := flat.length()
	if cur > max_speed * CARVE_FROM and target.length() > 0.05:
		# faster than a walk (running, hops): carve. The velocity turns toward the stick keeping its
		# speed, faster the faster it goes; only sharp turns (> ~60°) bleed a little speed (human: side
		# turns at speed killed the momentum). The wet mop still skids (run_mop_grip).
		var ang := flat.signed_angle_to(target, Vector3.UP)
		var rate := lerpf(CARVE_RATE.x, CARVE_RATE.y, clampf(cur / max_speed - 1.0, 0.0, 1.0))
		rate *= run_mop_grip if mopping else 1.0
		var step := clampf(ang, -rate * delta, rate * delta)
		var sharp := smoothstep(deg_to_rad(60.0), deg_to_rad(150.0), absf(ang))
		cur *= 1.0 - sharp * CARVE_BLEED * delta
		cur = move_toward(cur, target.length(), a * delta * (1.0 - sharp))  # no regain mid-hairpin
		flat = flat.normalized().rotated(Vector3.UP, step) * cur
	else:
		flat = flat.move_toward(target, a * delta)  # walking: the Roomba feel, as it was
	velocity = Vector3(flat.x, velocity.y - 9.8 * delta if not is_on_floor() else 0.0, flat.z)
	velocity = scraper.hold(self, velocity) if scraper else velocity  # Raspar: held over a stuck spot until it is off
	_pre_slide_speed = Vector2(velocity.x, velocity.z).length()
	move_and_slide()
	_push_bodies()
	_push_props()
	_note_touch(delta)
	if is_in_group(&"robot"):
		_update_covered(delta)  # physics query: in the physics step
	_animate_body(delta)  # in physics: acceleration is measured per physics step
	if trail:
		if _model and _model.body.has("color") and _model.body["color"] != trail.tint():  # the ribbon follows the customizer body colour (human: corpo roxo, rastro verde)
			trail.set_tint(_model.body["color"])
		trail.feed(global_position, running and Vector2(velocity.x, velocity.z).length() > max_speed * 0.8, delta, visual_lift())

	var want_mop := forced_mop or (InputMap.has_action(GameInput.MOP) and Input.is_action_pressed(GameInput.MOP))
	mowing = want_mop and not wheel_open and product == &"cortador"
	drying = want_mop and not wheel_open and product == &"secador"
	mopping = want_mop and not wheel_open and not mowing and not drying and water > 0.0  # also while running (human), which drifts more (run_mop_grip)
	# water is spent only while the mop moves over new floor: standing still costs nothing (human);
	# scaled by speed, so creeping spends little and full speed spends the full rate
	var move_k := clampf(Vector2(velocity.x, velocity.z).length() / max_speed, 0.0, 1.0)
	if mopping and move_k > 0.05:  # every product spends its own tank, the wax too (human: "pode botar a quantidade na cera")
		var use := 0.25 if product == &"cera" else 1.0  # a tank of wax lasts a long time (human)
		if product == &"desengordurante":  # soap over soap is nearly free (human): only what is still missing
			use = soap_use_k(_soap_missing())
		water = maxf(water - water_per_second * use * move_k * tank_use() * delta, 0.0)
		water_changed.emit(water, water_max)
	for st: Node3D in get_tree().get_nodes_in_group(&"water_station"):
		if Vector2(st.global_position.x - global_position.x, st.global_position.z - global_position.z).length() < 0.35 \
				and _tanks_low():
			for k: StringName in tanks:  # the base refills every tank
				tanks[k] = minf(tanks[k] + refill_per_second * delta, water_max)
			water_changed.emit(water, water_max)
	# grass clippings: sampled before this step's cut, so they fly only where grass is really cut
	clippings.feed(global_position, velocity, mowing, delta)
	_scrub_and_dry(delta, now, move_k)
	_auto_hop()
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if rug_here or _airborne():  # in the air the brushes do not touch: the hop is traversal, not cleaning
			continue  # on a rug: the floor under it is covered (its own cleaning is the rug cycle)
		var ek := _empty_fade()  # tank running dry: the wet path fades out at full width (human: not thinner), no round cap
		# the vacuum nozzle reaches a little past the body (vacuum_reach, "Bocal mais largo"); the mop stays the body
		if mopping:
			p.clean(global_position, RADIUS, 0.0, true, mop_rate * mop_power_k() * ek * delta, now, 0.0, product, ek)
		p.clean(global_position, vacuum_reach(), vacuum_rate * delta, false, 0.0, now, 0.0, product)
		if mopping and product == &"thinner" and p.is_carpet():
			p.ruin(global_position, RADIUS, RUG_RUIN_RATE * delta)  # thinner ruins carpet for good (human)
		if not mopping and move_k > 0.05:
			p.wipe_dry(global_position, RADIUS, now)  # the cloth finishes floor already drying (human-approved test)
		if mowing and p.grass:
			p.clean(global_position, mow_reach(), 0.0, false, 0.0, now, mow_power() * delta, product)  # the blade's own wider, crisp swath
		# pressed against a wall or a fixed box: the brush reaches a bit past the body into that side,
		# and into the corner when two walls touch (human: "encostei em duas paredes, limpa o cantinho")
		for e: Vector3 in _touch_reach():
			p.clean(global_position + e * RADIUS * 0.75, RADIUS * 0.62, vacuum_rate * delta, mopping, mop_rate * delta, now, 0.0, product)  # the blade pass below mows
			if mowing and p.grass:
				# the blade reaches farther than the brush: right up to the wall, so no tall strip is left
				# along it (human: "cortar um pouquinho mais longe pra cortar essas graminhas na parede")
				p.clean(global_position + e * RADIUS * 0.9, RADIUS * 0.8, 0.0, false, 0.0, now, mow_power() * delta, product)
		if p.absorbed > 0.0 and tanks[&"agua"] < water_max:
			# puddles (FloorPatch.puddle_spots): the vacuum drinks standing water into the water tank (human)
			tanks[&"agua"] = minf(tanks[&"agua"] + p.absorbed * puddle_water, water_max)
			water_changed.emit(water, water_max)
	_paint_trail()
	_wet_tail(delta)
	# detergent foam behind the pad (human: bolhas que vão estourando)
	bubbles.feed(global_position, (mopping and product == &"desengordurante") or _foaming or rinsing_foam,
		clampf(Vector2(velocity.x, velocity.z).length() / max_speed, 0.0, 1.0), delta)
	# thinner: fumes, and the paint blistering and bleeding where it dissolves
	thinner_fx.feed(global_position, mopping and product == &"thinner",
		clampf(Vector2(velocity.x, velocity.z).length() / max_speed, 0.0, 1.0), patch_here, delta)


## Scrub (side brushes), dryer and the rug cycle, once per physics step. move_k = speed / max (0..1).
func _scrub_and_dry(delta: float, now: float, move_k: float) -> void:
	brushes.set_on(scrubbing)
	brushes.tick(self, delta)
	scraper.tick(self, scraping, now, delta)  # Raspar (RobotScraper)
	# the pad shows the wax it carries (a warm tint that fades as it runs out), if the model supports it
	if skirt.has_method(&"set_wax_tint"):
		skirt.call(&"set_wax_tint", wax_carry)
	if skirt.set_on(polishing) and _hop_t < 0.0:
		_hop_t = 0.0  # hop onto the polish pad / off it (Robot._tick_hop, no upgrade needed)
	skirt.tick(delta)
	blades.tick(mowing, mow_reach(), items.get(&"lamina_plus", false), delta)
	dryer_fx.feed(drying, delta)
	if drying and move_k < 0.05:
		_dry_r = move_toward(_dry_r, RADIUS * DRY_GROW_MAX * float(DRY_REACH[upgrade_lv(&"alcance_secador")]), RADIUS * DRY_GROW_SPEED * dryer_k() * delta)
	else:
		_dry_r = RADIUS * 1.05
	blower_fx.feed(blowing, delta)
	tow.tick(self, suctioning, delta)  # props ride along through a hop and onto a rug too
	if _airborne():
		suction_fx.feed(self, false, PackedVector3Array(), delta)
		_foaming = false
		rinsing_foam = false
		return
	_suck(delta, now)
	var fwd := -global_basis.z
	var tree := get_tree()
	var patches := tree.get_nodes_in_group(FloorPatch.GROUP)
	var sk := brushes.amount()
	# Sabão + square (human): over soap already there it only works that soap into foam (no tank, works
	# with an empty tank); new soap is laid (and paid) only on bare spots. The brushes also carry a little
	# soap off soaped spots and spread it into small gaps for free, fading out (soap_carry).
	# (probed just ahead, past its own fresh suds: only soap that was already there counts)
	var soap_under := _soap_at(global_position - global_basis.z * RADIUS * 1.6) if scrubbing and product == &"desengordurante" else 0.0
	var tank_soap: bool = scrubbing and product == &"desengordurante" and tanks.get(&"desengordurante", 0.0) > 0.0
	if scrubbing and product == &"desengordurante" and sk > 0.05:
		_carry_soap(soap_under)
	else:
		soap_carry = maxf(soap_carry - delta * 0.5, 0.0)
		_soap_last = global_position
	var lay := clampf(1.0 - soap_under, 0.0, 1.0) * (1.0 - soap_carry)  # what must come from the tank
	var soap: bool = scrubbing and product == &"desengordurante" and (tank_soap or soap_under > 0.15 or soap_carry > 0.05)
	var lay_k := (1.0 if tank_soap else 0.0) * maxf(lay, 0.0) + soap_carry  # how much new soap the brushes lay
	if tank_soap and sk > 0.05 and lay > 0.02:
		water = maxf(water - water_per_second * SCRUB_SOAP_USE * lay * maxf(move_k, 0.35) * sk * tank_use() * delta, 0.0)
		water_changed.emit(water, water_max)
	_foaming = false
	rinsing_foam = false
	if polishing and skirt.amount() > 0.05:
		for p: FloorPatch in patches:
			if p.wants_wax():
				# wax step 2: the spinning pad under the robot polishes the milky wax into a mirror
				# (only where there is wax)
				p.polish(global_position, polish_reach())
				for e: Vector3 in _touch_reach():  # pressed against a wall: as far as the waxer reached
					p.polish(global_position + e * RADIUS * 0.75, RADIUS * 0.62)
		_carry_wax(patches, polish_reach(), delta)
	else:
		wax_carry = maxf(wax_carry - delta * 0.5, 0.0)
		wax_dragging = false
	if scrubbing and sk > 0.05:
		var pts := brushes.disc_points()
		# the discs, and a harder scrub right in front of the body
		var front := global_position + fwd * RADIUS * 0.55
		for p: FloorPatch in patches:
			for q: Vector3 in pts:
				if Rug.at(tree, q) == null:
					p.scrub(q, RobotSideBrushes.DISC_R * 1.25, vacuum_rate * delta, mop_rate * SCRUB_POWER * mop_power_k() * sk * delta, now, product, soap)
			if rug_here == null:
				p.scrub(front, RADIUS * 0.6, vacuum_rate * delta, mop_rate * SCRUB_POWER * mop_power_k() * sk * delta, now, product, soap)
			if soap and rug_here == null:
				# soapy brushes leave a trail of suds on any floor (human: the scrub must show); Água rinses it
				for q: Vector3 in pts:
					if Rug.at(tree, q) == null:
						p.add_foam(q, RobotSideBrushes.DISC_R * 1.3, FLOOR_FOAM_RATE * sk * maxf(lay_k, soap_under) * delta)
				p.add_foam(front, RADIUS * 0.7, FLOOR_FOAM_RATE * sk * maxf(lay_k, soap_under) * delta)
				_foaming = true
		for rug: Rug in tree.get_nodes_in_group(Rug.GROUP):
			if not rug.contains(global_position, RADIUS + 0.1):
				continue
			var made := rug.scrub(global_position, RADIUS * 1.1, RUG_SCRUB_RATE * sk * delta)
			for q: Vector3 in pts:
				if soap:
					rug.add_soap(q, RobotSideBrushes.DISC_R * 1.4, RUG_SOAP_RATE * 0.6 * lay_k * delta)
				made += rug.scrub(q, RobotSideBrushes.DISC_R * 1.4, RUG_SCRUB_RATE * sk * delta)
			_foaming = _foaming or made > 0.002
			# "rinse next" only once the soap step is FINISHED (human): the whole rug soaped and worked into
			# foam this pass (not at the first suds). Once per rug and pass.
			var key := "%d_%d" % [rug.get_instance_id(), rug.passes_done]
			if made > 0.0 and not _rinse_hinted.has(key):
				var sp := rug.step_progress()
				if float(sp.soap) * float(sp.scrub) >= 0.9:
					_rinse_hinted[key] = true
					RobotSpeech.say("Espuma pronta! Agora enxágua com Água.")
	# the mop on a rug: Sabão soaks in as soap, Água rinses the foam (and soaks the rug)
	if mopping:
		for rug: Rug in tree.get_nodes_in_group(Rug.GROUP):
			if not rug.contains(global_position, RADIUS):
				continue
			if product == &"desengordurante":
				rug.add_soap(global_position, RADIUS, RUG_SOAP_RATE * maxf(move_k, 0.3) * delta)
			elif product == &"thinner":
				rug.ruin(global_position, RADIUS, RUG_RUIN_RATE * delta)  # thinner ruins rugs for good (human)
			elif product == &"agua":
				var had: bool = rug.stats().foam > 0.0
				var gone := rug.rinse(global_position, RADIUS * 1.15, RUG_RINSE_RATE * delta)
				rinsing_foam = rinsing_foam or gone > 0.0
				if had and rug.stats().foam < 0.0005:
					var hint := rug.rinse_hint()
					if hint != "":
						RobotSpeech.say(hint)
	# Ensaboar (Sabão with the circle) lays a thin soapy film on the floor: the scrub then runs fast on it
	if mopping and product == &"desengordurante" and rug_here == null:
		for p: FloorPatch in patches:
			p.add_foam(global_position, RADIUS, SOAP_FILM_RATE * delta, SOAP_FILM)
	# Água on the floor: the suds wash off
	if mopping and product == &"agua" and rug_here == null:
		for p: FloorPatch in patches:
			if p.rinse_foam(global_position, RADIUS * 1.6, FLOOR_RINSE_RATE * delta) > 0.0:  # the water spreads past the body: one pass covers the scrub width
				rinsing_foam = true
	# dryer: the whole footprint under the robot dries fully, a small soft rim (human: very clear that it
	# dries). The floor is done one texel of each 2x2 per frame (4x amount): the same at a quarter of the cost.
	# standing still it dries the footprint first, then the dry area slowly grows outward with a soft
	# gradient ring, up to DRY_GROW_MAX x the body (human); moving resets it to the footprint
	var dk := dryer_fx.amount()
	if drying and dk > 0.05:
		_dry_phase = (_dry_phase + 1) % 4
		var rim := lerpf(0.82, 0.5, inverse_lerp(RADIUS * 1.05, RADIUS * DRY_GROW_MAX * float(DRY_REACH[upgrade_lv(&"alcance_secador")]), _dry_r))
		for p: FloorPatch in patches:
			p.dry(global_position, _dry_r, DRY_RATE * 4.0 * dryer_k() * dk * delta, now, _dry_phase, rim)
		for rug: Rug in tree.get_nodes_in_group(Rug.GROUP):
			rug.dry(global_position, _dry_r, RUG_DRY_RATE * dryer_k() * dk * delta, rim)
	_wet_tracks()


## Aspirar (Água + SQUARE): a strong vacuum in a wide ring around the body (the body itself is the normal
## vacuum). Budgeted (FloorPatch.suck: a strided texel phase per frame, human: it froze); the dust wisps are
## born where real dust was just lifted, so the dust is seen flowing in. Not on a rug.
func _suck(delta: float, _now: float) -> void:
	var on := suctioning and rug_here == null  # the floor under a rug is covered: no dust lifted there
	var lifted := PackedVector3Array()
	var k := suction_fx.amount()
	if on and k > 0.05:
		_suck_phase = (_suck_phase + 1) % (FloorPatch.SUCK_STRIDE * FloorPatch.SUCK_STRIDE)
		for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
			lifted.append_array(p.suck(global_position, RADIUS * 0.85, SUCTION_R, SUCTION_LIFT * k * delta * FloorPatch.SUCK_STRIDE * FloorPatch.SUCK_STRIDE, _suck_phase))
	suction_fx.feed(self, suctioning, lifted, delta)  # the swirl shows on a rug too (it still pulls props, leaves)



## Off a soaked rug the wheels are wet: two thin tracks that fade out over RUG_TRACK_M.
func _wet_tracks() -> void:
	if rug_here:
		# the wheels carry what is under THEM now (a short ~0.25 s memory): leaving over a dried part leaves
		# no tracks (human), only rolling off over still-soaked fibres does; the dryer dries the wheels too
		var side := global_basis.x * RADIUS * 0.62
		var s := maxf(rug_here.soak_at(global_position + side), rug_here.soak_at(global_position - side))
		wet_load = maxf(s if s > 0.25 else 0.0, wet_load - 4.0 * get_physics_process_delta_time())
		if drying or rug_here.done or rug_here.dry_fraction_left() < Rug.DONE_SOAK:
			wet_load = 0.0  # the rug counts as dry: no water on the wheels, whatever damp spot is left (human)
		_track_last = global_position
		return
	if wet_load <= 0.0:
		_track_last = global_position
		return
	var moved := global_position.distance_to(_track_last)
	if moved < 0.01:  # dense dots: a smooth track, not a bead chain
		return
	_track_last = global_position
	wet_load = maxf(wet_load - moved / RUG_TRACK_M, 0.0)
	var side := global_basis.x * RADIUS * 0.62
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		for o: Vector3 in [side, -side]:
			p.wet_trace(global_position + o, 0.03, minf(wet_load * 1.3, 1.0))  # it checks its own bounds


func _tanks_low() -> bool:
	for k: StringName in tanks:
		if tanks[k] < water_max:
			return true
	return false


func _patch_at(p: Vector3) -> FloorPatch:
	for patch: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if patch.contains(p):
			return patch
	return null


## Color skins (art direction: purple + black is the default, white is an unlockable look).
## [shell, bumper/trim, visor glow]
const SKINS := {
	&"roxo": [Color(0.55, 0.3, 0.93), Color(0.15, 0.145, 0.17), Color(0.4, 1.0, 0.25)],
	&"branco": [Color(0.95, 0.93, 0.9), Color(0.17, 0.17, 0.19), Color(0.4, 1.0, 0.25)],
	# more colours (human: "bota mais cores, troca nas setinhas")
	&"rosa": [Color(1.0, 0.45, 0.68), Color(0.17, 0.13, 0.16), Color(1.0, 0.85, 0.3)],
	&"azul": [Color(0.25, 0.55, 1.0), Color(0.12, 0.14, 0.2), Color(0.4, 1.0, 0.95)],
	&"menta": [Color(0.4, 0.9, 0.7), Color(0.12, 0.17, 0.15), Color(1.0, 0.55, 0.75)],
	&"amarelo": [Color(1.0, 0.82, 0.2), Color(0.18, 0.16, 0.12), Color(0.35, 0.8, 1.0)],
	&"laranja": [Color(1.0, 0.55, 0.2), Color(0.17, 0.14, 0.12), Color(0.4, 1.0, 0.25)],
	&"vermelho": [Color(0.92, 0.22, 0.25), Color(0.15, 0.12, 0.13), Color(1.0, 0.9, 0.35)],
	&"preto": [Color(0.16, 0.16, 0.19), Color(0.06, 0.06, 0.07), Color(1.0, 0.3, 0.45)],
	&"lilas": [Color(0.78, 0.68, 1.0), Color(0.17, 0.15, 0.2), Color(0.4, 1.0, 0.25)],
	# patterned skins (baked from Blender procedurals, assets/models/robot/skins/<id>/): the 4th
	# entry names the maps, RobotModel swaps them in; shell colour white = the texture as painted
	&"granulado": [Color.WHITE, Color(0.17, 0.15, 0.2), Color(0.4, 1.0, 0.25), &"granulado"],
	&"bolinhas": [Color.WHITE, Color(0.12, 0.17, 0.15), Color(1.0, 0.55, 0.75), &"bolinhas"],
	&"listras": [Color.WHITE, Color(0.17, 0.13, 0.16), Color(1.0, 0.85, 0.3), &"listras"],
	&"galaxia": [Color.WHITE, Color(0.08, 0.07, 0.12), Color(0.6, 0.9, 1.0), &"galaxia"],
	&"metal": [Color.WHITE, Color(0.15, 0.145, 0.17), Color(0.4, 1.0, 0.25), &"metal"],
}
var skin := &"roxo"
var _shell_mat: StandardMaterial3D
var _dark_mat: StandardMaterial3D
var _visor_mat: ShaderMaterial
var _trim_mats: Array[ShaderMaterial] = []  # rounded dark bands (visor frame, gauge track)
const ROUNDED_BAND := preload("res://assets/shaders/rounded_band.gdshader")
const PLASTIC_GLOSSY := preload("res://assets/materials/plastico_brilhante.tres")
const PLASTIC_SOFT := preload("res://assets/materials/plastico_macio.tres")
const GLASS := preload("res://assets/materials/vidro.tres")
const VISOR_EYES := preload("res://assets/shaders/visor_eyes.gdshader")
var _water_mat: ShaderMaterial
var _band_size := Vector2.ZERO  # size in meters of the last band built (for rounded corners)
var _gauge_track: ShaderMaterial
const WATER_GAUGE := preload("res://assets/shaders/water_gauge.gdshader")


func set_skin(id: StringName) -> void:
	if not SKINS.has(id):
		return
	skin = id
	var s: Array = SKINS[id]
	if _model:
		_model.set_skin(s)
	_shell_mat.albedo_color = s[0]
	if trail:
		trail.set_tint(s[0])
	_dark_mat.albedo_color = s[1]
	_visor_mat.set_shader_parameter(&"color", s[2])
	for m in _trim_mats:
		m.set_shader_parameter(&"color", s[1])
	if _gauge_track:
		_gauge_track.set_shader_parameter(&"color", (s[0] as Color).darkened(0.5))


func next_skin(step := 1) -> void:
	var keys := SKINS.keys()
	set_skin(keys[posmod(keys.find(skin) + step, keys.size())])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameInput.SKIN_PREV):
		next_skin(-1)
	if _model and event.is_action_pressed(GameInput.HAT_NEXT):
		_model.next_accessory(&"chapeu")
	if _model and _model.lights and event.is_action_pressed(GameInput.FLASHLIGHT):
		_model.lights.toggle_flashlight()  # free for now (battery, tiers, LED skirt: economy later)
	if _model and event.is_action_pressed(GameInput.ANTENNA_NEXT):
		_model.next_accessory(&"antena")
	if event.is_action_pressed(GameInput.ACTION):
		hop()  # nothing to interact with yet: just a happy little hop
	if event.is_action_pressed(GameInput.SONAR):
		_try_sonar()


func _build_body() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = RADIUS
	cyl.height = HEIGHT
	shape.shape = cyl
	shape.position.y = HEIGHT * 0.5 + 0.005
	add_child(shape)
	if USE_MODEL:
		_model = RobotModel.new()
		_body.add_child(_model)
		_shell_mat = _model.shell_mat
		_dark_mat = _model.dark_mat
		_screen_mat = _model.screen_mat
		_visor_mat = _model.visor_mat
		_water_mat = _model.water_mat
		_gauge_track = _model.gauge_track
		_trim_mats = _model.trim_mats
		set_skin(skin)
		return

	# Materials (reusable presets in assets/materials, duplicated so skins can recolour them):
	# glossy, slightly metallic plastic shell; soft grainy dark plastic; glass covers on the visor
	# and the water gauge.
	_shell_mat = (PLASTIC_GLOSSY.duplicate() as StandardMaterial3D)
	_dark_mat = (PLASTIC_SOFT.duplicate() as StandardMaterial3D)

	var top := HEIGHT * 0.97
	var wall := RADIUS * 0.97
	var fillet := 0.014
	# bumper ring: slightly rounded top and bottom edges
	var by0 := 0.012
	var by1 := HEIGHT * 0.56
	var bf := 0.008
	var bumper: Array[Vector2] = [Vector2(RADIUS * 0.85, by0)]
	bumper.append_array(_arc(Vector2(RADIUS - bf, by0 + bf), bf, -PI * 0.5, 0.0))
	bumper.append_array(_arc(Vector2(RADIUS - bf, by1 - bf), bf, 0.0, PI * 0.5))
	bumper.append(Vector2(RADIUS * 0.85, by1))
	_add_mesh(_lathe(bumper), _dark_mat)
	# shell: side up to a soft rounded top edge, then the lid
	var shell: Array[Vector2] = [Vector2(wall, HEIGHT * 0.45)]
	shell.append_array(_arc(Vector2(wall - fillet, top - fillet), fillet, 0.0, PI * 0.5))
	shell.append(Vector2(0.0, top))
	_add_mesh(_lathe(shell), _shell_mat)
	# top disc: a black LED screen that lights an icon for the current action (top_screen.gdshader)
	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = preload("res://assets/shaders/top_screen.gdshader")
	_screen_mat.set_shader_parameter(&"radius_m", RADIUS * 0.45)
	_add_cyl(RADIUS * 0.45, 0.006, top, _screen_mat)
	# "eyes" visor: ~1/6 of the circle at the front, hugging the rounded top edge (a little down
	# the side, a little onto the lid); rounded corners, soft yellow-green glow
	var vspan := TAU / 5.0 * 0.85
	var frame := _bent_band(wall, HEIGHT * 0.69, top, fillet, RADIUS * 0.81, vspan + 0.1, PI, 0.0008)
	var frame_mat := _rounded_mat(_band_size, 0.007, 0.0)
	frame_mat.set_shader_parameter(&"grain", 0.0)  # smooth bezel: the grain sparkled through the glass
	frame_mat.set_shader_parameter(&"roughness", 0.35)
	_add_mesh(frame, frame_mat)
	var visor := _bent_band(wall, HEIGHT * 0.73, top, fillet, RADIUS * 0.835, vspan, PI, 0.0016)
	# LED screen with cartoon eyes; lights up green (HDR, blooms) while the scanner is on
	_visor_mat = ShaderMaterial.new()
	_visor_mat.shader = VISOR_EYES
	_visor_mat.set_shader_parameter(&"size_m", _band_size)
	_visor_mat.set_shader_parameter(&"radius_m", 0.005)
	_add_mesh(visor, _visor_mat)
	_add_mesh(_bent_band(wall, HEIGHT * 0.73, top, fillet, RADIUS * 0.835, vspan, PI, 0.0028), _glass(_band_size, 0.005, 0.28))
	# water gauge: on the lid, along the back curve, 1/3 of the circle; drains to the center
	var span := TAU / 3.0
	_gauge_track = _rounded_mat(_band_size, 0.006, 0.0)  # small corner radius (not a full pill)
	_trim_mats.erase(_gauge_track)  # dark purple (from the shell), not the black trim
	_add_mesh(_lid_arc(RADIUS * 0.66, RADIUS * 0.86, top + 0.0008, span + 0.06, 0.0), _gauge_track)
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER_GAUGE
	_add_mesh(_lid_arc(RADIUS * 0.69, RADIUS * 0.83, top + 0.0016, span, 0.0), _water_mat)
	_water_mat.set_shader_parameter(&"size_m", _band_size)
	_water_mat.set_shader_parameter(&"radius_m", 0.004)
	# no glass cover on the gauge: its glint sat in one corner and read as a smudge (human)
	set_skin(skin)


## A glass cover material clipped to a rounded band of `size` (m); glint at `glint_pos` (UV.x).
func _glass(size: Vector2, radius: float, glint_pos: float) -> ShaderMaterial:
	var m := GLASS.duplicate() as ShaderMaterial
	m.set_shader_parameter(&"size_m", size)
	m.set_shader_parameter(&"radius_m", radius)
	m.set_shader_parameter(&"glint_pos", glint_pos)
	return m


## A dark (or glowing, with emission > 0) rounded band material; tracked so skins recolour it.
func _rounded_mat(size: Vector2, radius: float, emission: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ROUNDED_BAND
	m.set_shader_parameter(&"size_m", size)
	m.set_shader_parameter(&"radius_m", radius)
	m.set_shader_parameter(&"emission", emission)
	if emission <= 0.0:
		m.set_shader_parameter(&"roughness", 0.42)
		m.set_shader_parameter(&"clearcoat", 0.25)
		_trim_mats.append(m)
	return m


## A flat arc band on the lid (radius r0..r1 at height y), `span` rad centered on `center`.
## UV.x along the arc, UV.y across; sets _band_size to its size in meters.
func _lid_arc(r0: float, r1: float, y: float, span: float, center: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 32
	for i in steps:
		var u0 := float(i) / steps
		var u1 := float(i + 1) / steps
		var d0 := Vector3(sin(center - span * 0.5 + span * u0), 0.0, cos(center - span * 0.5 + span * u0))
		var d1 := Vector3(sin(center - span * 0.5 + span * u1), 0.0, cos(center - span * 0.5 + span * u1))
		var up := Vector3.UP * y
		_quad(st, d0 * r0 + up, d1 * r0 + up, d1 * r1 + up, d0 * r1 + up, Vector3.UP, Vector3.UP, Vector2(u0, 0.0), Vector2(u1, 1.0))
	_band_size = Vector2((r0 + r1) * 0.5 * span, r1 - r0)
	return st.commit()


func _process(delta: float) -> void:
	_tick_sonar(delta)
	# props cut a see-through hole around the robot (prop_pbr_detail.gdshader)
	if is_in_group(&"robot"):
		RenderingServer.global_shader_parameter_set(&"robot_pos", global_position + Vector3(0, 0.05, 0))
	if _water_mat:
		_water_mat.set_shader_parameter(&"fill", water / water_max)
		_water_mat.set_shader_parameter(&"water", DirtKinds.PRODUCTS[product][1])  # the gauge shows the current product
	_animate_eyes(delta)
	_animate_screen(delta)


# --- Visor eyes ---------------------------------------------------------------------------------
# Idle: a double blink every few seconds; standing still for a while the eyes glance to one side,
# then the other, then back. Moving: eyes look a little toward where the robot is turning.
# While the scanner pulse runs the screen lights up green.
var _idle_t := 0.0
var _blink_in := 2.5
var _blink_t := -1.0
var _look := 0.0
var _look_target := 0.0
var _glance_in := 1.8
var _glance_step := 0
var _glow := 0.0


## Fixed things the robot is pressed against: flat directions into them, kept a moment (contacts
## flicker frame to frame).
var _touch: Array[Vector3] = []
var _touch_t := 0.0


func _note_touch(delta: float) -> void:
	var now_t: Array[Vector3] = []
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_collider() is RigidBody3D:
			continue  # pushables move away: nothing to reach past
		var n := c.get_normal()
		if absf(n.y) > 0.5:
			continue  # the floor
		var d := Vector3(-n.x, 0.0, -n.z).normalized()
		if now_t.all(func(o: Vector3) -> bool: return o.dot(d) < 0.95):
			now_t.append(d)
	if not now_t.is_empty():
		_touch = now_t
		_touch_t = 0.2
	else:
		_touch_t -= delta
		if _touch_t <= 0.0:
			_touch.clear()


## Extra brush directions: each touched side, plus the corner between two of them.
func _touch_reach() -> Array[Vector3]:
	var out: Array[Vector3] = _touch.duplicate()
	if _touch.size() >= 2:
		var k := (_touch[0] + _touch[1])
		if k.length() > 0.5:
			out.append(k.normalized() * 1.25)
	return out


## Bump small physics props (ducky, slippers...): a push along the hit, stronger when running.
## Light props (layer 3, group physics_prop) do not block the robot: whatever its body overlaps is
## carried along at the robot's speed plus a nudge out of the body, so it glides ahead smoothly
## (human: "as toalhas, o patinho, os chinelos estão muito pesados de empurrar").
func _push_props() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = RADIUS + 0.015
	cyl.height = HEIGHT
	q.shape = cyl
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, HEIGHT * 0.5, 0))
	q.collision_mask = 4
	var v := Vector3(velocity.x, 0.0, velocity.z)
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var rb := hit.collider as RigidBody3D
		if rb == null or rb.freeze or tow.is_towed(rb):
			continue
		var dir := rb.global_position - global_position
		dir.y = 0.0
		if dir.length() < 0.001:
			dir = -global_basis.z
		dir = dir.normalized()
		var want := maxf(v.dot(dir), 0.0) * 1.1 + 0.25  # a little faster than the robot: it moves ahead
		var along := rb.linear_velocity.dot(dir)
		if along < want:
			rb.linear_velocity += dir * (want - along)
		rb.sleeping = false

func _push_bodies() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var rb := c.get_collider() as RigidBody3D
		if rb == null:
			# running into furniture: it wobbles (PropWobble on the prop root)
			if running and _pre_slide_speed > max_speed:
				var w := _find_wobble(c.get_collider() as Node)
				if w:
					w.bump(-c.get_normal(), _pre_slide_speed)
			continue
		var n := -c.get_normal()
		n.y = 0.0
		# the speed BEFORE the hit: head-on, move_and_slide stops the robot and the push vanished
		# (human: "empurrando reto ela não anda, pelos cantos anda")
		var sp := maxf(_pre_slide_speed, 0.4)
		# carry it along at the robot's speed (a nudge ahead), instead of impulses that the contact ate
		# (human: "empurro e elas quase não se mexem"); a light spin keeps it lively
		var dir := n.normalized()
		var along := rb.linear_velocity.dot(dir)
		var want := sp * 1.15
		if along < want:
			rb.linear_velocity += dir * (want - along)
		rb.apply_torque_impulse(Vector3.UP.cross(dir) * 0.002 * rb.mass)


func _find_wobble(n: Node) -> PropWobble:
	while n:
		var w := n.get_node_or_null(^"Wobble") as PropWobble
		if w:
			return w
		n = n.get_parent()
	return null


## Is something right above the robot (under a table or chair)? Rays straight up from the centre
## and 4 points on the rim; the x-ray in prop_pbr_detail.gdshader eases in and out with it.
func _update_covered(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var hit := false
	# only the CENTRE: brushing the stove edge with the rim opened it for nothing (human: "liga quando
	# o centro do personagem está embaixo de alguma coisa")
	var from := global_position + Vector3(0, HEIGHT + 0.02, 0)
	var uq := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 3.0, 0))
	uq.exclude = [get_rid()]
	var up_res := space.intersect_ray(uq)
	if up_res and not (up_res.collider is RigidBody3D):
		hit = true
	# hidden behind something tall (toy block, furniture) seen from the camera; small pushable props
	# (bin, ducky) are rigid and walls are not in the group, so they never open it
	if not hit and camera:
		var top := global_position + Vector3(0, HEIGHT * 0.6, 0)
		var q := PhysicsRayQueryParameters3D.create(top, top + (camera.global_position - top).normalized() * 4.0)
		q.exclude = [get_rid()]
		var res := space.intersect_ray(q)
		if res and (res.collider as Node).is_in_group(&"xray") and res.position.y > HEIGHT + 0.1:
			hit = true
	# walls: WallOcclusion lowers the one segment between the camera and the robot (no mask here)
	_covered = move_toward(_covered, 1.0 if hit else 0.0, delta * 5.0)
	var e := _covered * _covered * (3.0 - 2.0 * _covered)
	RenderingServer.global_shader_parameter_set(&"robot_covered", e)


## Top screen icon per product (top_screen.gdshader): drop, bubbles, hollow drop, shine star, mower blade.
const PRODUCT_ICONS := {&"agua": 1, &"desengordurante": 4, &"thinner": 5, &"cera": 6, &"cortador": 7, &"secador": 8}  # the dryer: a hair dryer (top_screen icon 8)
var _empty_t := 0.0  ## how long the mop has been pressed with an empty tank
var _blade_w := 0.0  ## mower blade spin speed on the top screen (rad/s), eases up and coasts down
var _blade_a := 0.0
const SCREEN_DIM := 0.13  ## idle glow of the equipped tool's icon (always faintly on)
var _screen_active := false
var _flash_t := 10.0

func _animate_screen(delta: float) -> void:
	if _screen_mat == null:
		return
	var want := 0
	var shown := preview_product if preview_product != &"" else product
	# pressing the mop with an empty tank: the product icon blinks red (human: "pisca o ícone do
	# recurso em vermelho em cima do personagem")
	var want_mop := forced_mop or (InputMap.has_action(GameInput.MOP) and Input.is_action_pressed(GameInput.MOP))
	var empty := want_mop and not wheel_open and water <= 0.0
	_empty_t = _empty_t + delta if empty else 0.0
	if scanner and scanner.is_active():
		want = 2
	elif mopping or mowing or drying or preview_product != &"":
		want = PRODUCT_ICONS.get(shown, 1)
		_screen_mat.set_shader_parameter(&"drop_color", DirtKinds.PRODUCTS[shown][1])
	elif empty:
		want = PRODUCT_ICONS.get(product, 1)
		var on := fmod(_empty_t, 0.36) < 0.2  # blink
		_screen_mat.set_shader_parameter(&"drop_color", Color(1.0, 0.18, 0.15) if on else Color(0.35, 0.05, 0.05))
	var active := want != 0
	if not active:
		# idle: the equipped tool's icon stays on, very faint, in its colour (human)
		want = PRODUCT_ICONS.get(product, 1)
		_screen_mat.set_shader_parameter(&"drop_color", DirtKinds.PRODUCTS[product][1])
	if want != _screen_icon:
		_screen_icon = want
		_screen_t = 0.0  # a swap pops: shrinks first (anticipation), then overshoots and settles
	if active and not _screen_active:
		_flash_t = 0.0  # turning on: a short bright pulse
	_screen_active = active
	_screen_t += delta
	_flash_t += delta
	# ease in fast, ease out slower (Disney: ease in/out); idle rests at SCREEN_DIM
	_screen_lit = move_toward(_screen_lit, 1.0 if active else SCREEN_DIM, delta * (8.0 if active else 2.5))
	var s := _screen_lit * _screen_lit * (3.0 - 2.0 * _screen_lit)
	if active:
		s += 0.6 * exp(-9.0 * _flash_t) * (1.0 - exp(-60.0 * _flash_t))  # overshoot pulse, then settle
	var pop := 1.0 - exp(-10.0 * _screen_t) * cos(16.0 * _screen_t) * 0.45
	if _empty_t > 0.0:
		pop *= 1.0 + 0.12 * absf(sin(_empty_t * 17.0))  # a little "nope" throb
	_screen_mat.set_shader_parameter(&"icon", _screen_icon)
	_screen_mat.set_shader_parameter(&"lit", s)
	_screen_mat.set_shader_parameter(&"pop", pop)
	# the mower blade spins up (ease in) while mowing and coasts down (follow-through) after;
	# a slow idle turn while just previewed on the wheel
	var w_want := (14.0 + 6.0 * clampf(Vector2(velocity.x, velocity.z).length() / max_speed, 0.0, 1.0)) if mowing else (1.2 if _screen_icon == 7 else 0.0)
	_blade_w = lerpf(_blade_w, w_want, 1.0 - exp(-(3.0 if w_want > _blade_w else 1.2) * delta))
	_blade_a = fposmod(_blade_a + _blade_w * delta, TAU)
	_screen_mat.set_shader_parameter(&"spin", _blade_a)


func _animate_eyes(delta: float) -> void:
	if _visor_mat == null:
		return
	var moving := Vector2(velocity.x, velocity.z).length() > 0.08
	_idle_t = 0.0 if moving else _idle_t + delta
	# blink: two quick shuts (0..0.14 s, 0.24..0.38 s), sometimes just one
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_t = 0.0
		_blink_in = randf_range(2.5, 5.0)
	var b := 0.0
	if _blink_t >= 0.0:
		_blink_t += delta
		b = maxf(_shut(_blink_t, 0.0), _shut(_blink_t, 0.24))
		if _blink_t > 0.4:
			_blink_t = -1.0
	# look: glance left, right, centre while idle
	if moving:
		_glance_step = 0
		_glance_in = 1.8
		var local := global_basis.inverse() * velocity
		_look_target = clampf(local.x * 2.5, -0.6, 0.6)
	elif _idle_t > 1.0:
		_glance_in -= delta
		if _glance_in <= 0.0:
			_glance_step = (_glance_step + 1) % 4
			_look_target = [0.0, -1.0, 1.0, 0.0][_glance_step]
			_glance_in = 0.9 if _glance_step in [1, 2] else randf_range(2.0, 3.5)
	else:
		_look_target = 0.0
	_update_look(delta)
	var lit := scanner != null and scanner.is_active()
	_glow = move_toward(_glow, 1.0 if lit else 0.0, delta * (8.0 if lit else 2.5))
	_visor_mat.set_shader_parameter(&"look", _look)
	_visor_mat.set_shader_parameter(&"blink", b)
	_visor_mat.set_shader_parameter(&"glow", _glow)


## 0..1..0 over 0.14 s starting at `start`.
func _shut(t: float, start: float) -> float:
	var x := (t - start) / 0.14
	return 0.0 if x < 0.0 or x > 1.0 else sin(x * PI)


func _add_mesh(mesh: Mesh, mat: Material) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	_body.add_child(m)


## Points (r, y) on a quarter circle, from angle a0 to a1 (0 = outward, PI/2 = up).
func _arc(c: Vector2, rad: float, a0: float, a1: float, steps := 6) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in steps + 1:
		var a := lerpf(a0, a1, float(i) / steps)
		out.append(c + Vector2(cos(a), sin(a)) * rad)
	return out


## Revolve a (r, y) profile (ordered so that "outside" is to its right) around Y. Smooth normals.
func _lathe(profile: Array[Vector2], segments := 64) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normals: Array[Vector2] = []
	for i in profile.size():
		var t := profile[mini(i + 1, profile.size() - 1)] - profile[maxi(i - 1, 0)]
		normals.append(Vector2(t.y, -t.x).normalized())
	for s in segments:
		var a0 := TAU * s / segments
		var a1 := TAU * (s + 1) / segments
		for i in profile.size() - 1:
			var p := [profile[i], profile[i + 1]]
			var n := [normals[i], normals[i + 1]]
			var v := func(k: int, a: float) -> Array:
				var d := Vector3(sin(a), 0.0, cos(a))
				return [d * p[k].x + Vector3.UP * p[k].y, (d * n[k].x + Vector3.UP * n[k].y).normalized()]
			var q := [v.call(0, a0), v.call(0, a1), v.call(1, a1), v.call(1, a0)]
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_normal(q[idx][1])
				st.add_vertex(q[idx][0])
	return st.commit()


## A band on the cylinder wall (radius wall + off, from y0 up) spanning `span` rad centered on
## angle `center` (0 = back +Z, PI = front -Z). With fillet >= 0 it climbs to the rounded top
## edge (fillet radius, lid at `top`), wraps over it and goes inward on the lid down to r_in;
## with fillet < 0 it is a plain strip from y0 to `top`. UV.x runs 0..1 along the arc.
func _bent_band(wall: float, y0: float, top: float, fillet: float, r_in: float, span: float, center: float, off: float) -> ArrayMesh:
	# the band's own (r, y) profile, bottom to top/inside
	var prof: Array[Vector2] = [Vector2(wall + off, y0)]
	if fillet >= 0.0:
		prof.append_array(_arc(Vector2(wall - fillet, top - fillet), fillet + off, 0.0, PI * 0.5))
		prof.append(Vector2(r_in, top + off))
	else:
		prof.append(Vector2(wall + off, top))
	var cum: Array[float] = [0.0]
	for k in range(1, prof.size()):
		cum.append(cum[k - 1] + prof[k].distance_to(prof[k - 1]))
	_band_size = Vector2(wall * span, cum[cum.size() - 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 24
	for i in steps:
		var u0 := float(i) / steps
		var u1 := float(i + 1) / steps
		var a0 := center - span * 0.5 + span * u0
		var a1 := center - span * 0.5 + span * u1
		var d0 := Vector3(sin(a0), 0.0, cos(a0))
		var d1 := Vector3(sin(a1), 0.0, cos(a1))
		for k in prof.size() - 1:
			var pa: Vector2 = prof[k]
			var pb: Vector2 = prof[k + 1]
			var t := pb - pa
			var nn := Vector2(t.y, -t.x).normalized()
			var va := cum[k] / _band_size.y
			var vb := cum[k + 1] / _band_size.y
			_quad(st, d0 * pa.x + Vector3.UP * pa.y, d1 * pa.x + Vector3.UP * pa.y, d1 * pb.x + Vector3.UP * pb.y, d0 * pb.x + Vector3.UP * pb.y,
				(d0 * nn.x + Vector3.UP * nn.y).normalized(), (d1 * nn.x + Vector3.UP * nn.y).normalized(), Vector2(u0, va), Vector2(u1, vb))
	return st.commit()


func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n0: Vector3, n1: Vector3, uv0: Vector2, uv1: Vector2) -> void:
	var pts := [p0, p1, p2, p3]
	var ns := [n0, n1, n1, n0]
	var uvs := [uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)]
	for idx in [0, 1, 2, 0, 2, 3]:
		st.set_normal(ns[idx])
		st.set_uv(uvs[idx])
		st.add_vertex(pts[idx])


func _add_cyl(r: float, h: float, y: float, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 64
	m.mesh = c
	m.material_override = mat
	m.position.y = y
	_body.add_child(m)


# --- Animation feel (Disney principles: anticipation, ease in/out, overshoot, follow-through) ---
# Eye glance: a tiny move the other way first (anticipation), a fast eased move past the target
# (overshoot) and a soft settle. Big glances sometimes come with a blink, like a head turn.
var _look_from := 0.0
var _look_to := 0.0
var _look_u := 1.0


func _update_look(delta: float) -> void:
	if absf(_look_target - _look_to) > 0.2:
		_look_from = _look
		_look_to = _look_target
		_look_u = 0.0
		if absf(_look_to - _look_from) > 0.9 and randf() < 0.4 and _blink_t < 0.0:
			_blink_t = 0.24  # one quick blink (the second half of the double blink)
	if _look_u < 1.0:
		_look_u = minf(_look_u + delta / 0.34, 1.0)
		_look = _look_from + _glance_curve(_look_u, _look_to - _look_from)
	else:
		_look = lerpf(_look, _look_target, 1.0 - exp(-delta * 10.0))  # small steering drift


## Offset from the start of a glance of size `d` at time u (0..1): anticipation, overshoot, settle.
## Anticipation and overshoot are capped near one LED pixel so they read but don't wobble.
static func _glance_curve(u: float, d: float) -> float:
	var s := signf(d)
	var ant := -s * minf(absf(d) * 0.35, 0.34)
	var over := d + s * minf(absf(d) * 0.33, 0.34)
	if u < 0.25:
		return ant * smoothstep(0.0, 1.0, u / 0.25)
	if u < 0.6:
		var v := (u - 0.25) / 0.35
		return lerpf(ant, over, 1.0 - pow(1.0 - v, 3.0))  # ease out (fast start)
	return lerpf(over, d, smoothstep(0.0, 1.0, (u - 0.6) / 0.4))


# Body: a hard robot, but the visual pivot leans and squashes on damped springs so it feels alive:
# leans back when it speeds up and dips its nose when it brakes, rolls out of turns, squashes a
# little when it accelerates and bounces back (follow-through). Collision never moves.
const LEAN_MAX := 0.07        ## rad (~4 degrees)
const SPRING_K := 140.0
const SPRING_C := 11.0        ## < 2*sqrt(K): under-damped, one soft overshoot
var _body: Node3D
var _prev_vel := Vector3.ZERO
var _prev_heading := 0.0
var _lean := Vector2.ZERO     ## x pitch, y roll
var _lean_v := Vector2.ZERO
var _squash := 0.0
var _squash_v := 0.0
var _drive_t := 0.0


func _animate_body(delta: float) -> void:
	if _body == null or delta <= 0.0:
		return
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var acc := global_basis.inverse() * ((flat - _prev_vel) / delta)
	var turn := angle_difference(_prev_heading, _heading) / delta
	_prev_vel = flat
	_prev_heading = _heading
	var speed := flat.length()
	var target := Vector2(
		clampf(-acc.z * 0.018, -LEAN_MAX, LEAN_MAX) + (scraper.lean() if scraper else 0.0),  # forward is -Z: speeding up = nose up; + Raspar lean
		0.0)  # no side roll in turns (human: "não quero que incline pros lados quando faz curva")
	_lean_v += (SPRING_K * (target - _lean) - SPRING_C * _lean_v) * delta
	_lean += _lean_v * delta
	var sq_target := clampf(acc.length() * 0.004, 0.0, 0.05)
	_squash_v += (SPRING_K * (sq_target - _squash) - SPRING_C * _squash_v) * delta
	_squash += _squash_v * delta
	# a light bounce while driving (tiny bumps under the wheels)
	_drive_t += delta * speed * 9.0
	var bob := sin(_drive_t * TAU) * 0.006 * clampf(speed / max_speed, 0.0, 1.0)
	_tick_hop(delta)
	var sy := 1.0 - _squash + bob + _hop_s
	var sxz := 1.0 / sqrt(maxf(sy, 0.5))  # keep the volume
	# Sabão + SQUARE: the brush discs pop out and the nose rides up onto them (human: like the polish pad);
	# brushes.tilt() is already a spring (overshoot + settle), nose up
	var bt := brushes.tilt() if brushes else 0.0
	if _model:  # squash and stretch through the rig's bones (RobotModel.pose)
		_body.basis = Basis.from_euler(Vector3(_lean.x + _hop_pitch + bt, 0.0, _lean.y))
		_model.pose(_lean, sy, delta)
	else:
		_body.basis = Basis.from_euler(Vector3(_lean.x + _hop_pitch + bt, 0.0, _lean.y)).scaled(Vector3(sxz, sy, sxz))
	# lift so the low edge never sinks into the floor
	_body.position.y = RADIUS * (absf(sin(_lean.x + bt)) + absf(sin(_lean.y)))  # the back edge stays down: the front rises onto the pads
	# on a rug the body rides up by its thickness (collision stays on the floor): an under-damped
	# spring, so climbing on bumps a little past and settles, with a squash kick (follow-through)
	var lift_to := rug_here.thickness() if rug_here else 0.0
	var lv0 := _rug_lift_v
	_rug_lift_v += (RUG_LIFT_K * (lift_to - _rug_lift) - RUG_LIFT_C * _rug_lift_v) * delta
	_rug_lift += _rug_lift_v * delta
	if signf(lv0) != signf(_rug_lift_v) and absf(lv0) > 0.15:
		_squash_v += 0.6  # lands: a little squash
	_body.position.y += _rug_lift + _hop_y + (skirt.lift() if skirt else 0.0) + (blades.lift() if blades else 0.0)


## Fresh paint (FloorPatch.fresh_paint): driving over it without mopping (or with the tank empty)
## loads the wheels; the robot then leaves a robot-wide paint track that fades out over paint_trail_m metres.
## Mopping with water keeps the wheels clean (the mop lifts the paint instead).
@export var paint_trail_m := 3.0
## Load gained per second with the whole front edge on thick paint (human: the longer you sit in the
## paint, the longer the track; a quick pass only smudges a little). ~1.4 s fills the wheels.
@export var paint_pickup := 1.6
## Only thick paint (a real spill) loads the wheels: the track it leaves is thinner than this, so
## rolling over your own track again does not reload everything (human).
const PAINT_THICK := 0.4
var paint_load := 0.0
## How much of the robot's front edge was in paint (0..1): the track is that wide (human: a pool that
## covers the whole robot paints a robot-wide track; a small dot a thin line).
var paint_width := 0.0
## Colour of the paint on the wheels: blends toward each paint it rolls through (red + yellow = orange).
var paint_rgb := Color(0.92, 0.16, 0.14)
var _paint_last := Vector3.ZERO


func _paint_trail() -> void:
	if mopping:
		paint_load = 0.0
		_paint_last = global_position
		return
	# the wheels pick up any visible paint (even a small dot) the front edge rolls onto; sampled just
	# past the track it lays itself (radius <= 0.9 R), so its own fresh track never reloads it
	var fwd := Vector3(velocity.x, 0.0, velocity.z)
	fwd = fwd.normalized() if fwd.length() > 0.05 else -global_basis.z
	var hits := 0
	var probes := [-1.2, -0.9, -0.45, 0.0, 0.45, 0.9, 1.2]
	for a: float in probes:
		var o := fwd.rotated(Vector3.UP, a) * RADIUS * 0.97
		var hit := false
		for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
			if p.contains(global_position + o):
				# load grows with how much paint the wheels touch (human: a tiny dot made a full-size
				# track): a dot gives a short faint track, a pool the full paint_trail_m
				var pa := p.paint_at(global_position + o)
				if pa > PAINT_THICK:
					var gain := (pa - PAINT_THICK) / (1.0 - PAINT_THICK) * paint_pickup * get_physics_process_delta_time() / 5.0
					# the newest paint wins (human: no mixing): the wheels take the colour they roll through
					paint_rgb = paint_rgb.lerp(p.paint_color_at(global_position + o), 0.35)
					paint_load = minf(paint_load + gain, 1.0)
					hit = true
		if hit:
			hits += 1
	if hits > 0:
		paint_width = maxf(paint_width, float(hits) / probes.size())
	var moved := global_position.distance_to(_paint_last)
	if paint_load <= 0.0 or moved < 0.03:
		if paint_load <= 0.0:
			_paint_last = global_position
			paint_width = 0.0
		return
	_paint_last = global_position
	paint_load = maxf(paint_load - moved / paint_trail_m, 0.0)
	# as wide as the part of the robot that was in paint (human), thinning a little as it runs out
	var w := RADIUS * lerpf(0.25, 0.95, paint_width) * lerpf(0.75, 1.0, minf(paint_load * 3.0, 1.0))
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if p.contains(global_position):
			p.add_paint(global_position, w, 0.12 + 0.26 * paint_load, paint_rgb)  # always thinner than PAINT_THICK


## Sonar (SONAR, d-pad up): a ring spreads from the robot over the floor; all dirt it passes glows
## yellow for a few seconds (floor_clean.gdshader, globals sonar_pos / sonar_age).
@export var sonar_cooldown := 1.5
var _sonar_age := 100.0


func _try_sonar() -> void:
	if _sonar_age > sonar_cooldown and is_in_group(&"robot"):
		_sonar_age = 0.0
		RenderingServer.global_shader_parameter_set(&"sonar_pos", global_position)


func _tick_sonar(delta: float) -> void:
	if _sonar_age < 100.0:
		_sonar_age += delta
		RenderingServer.global_shader_parameter_set(&"sonar_age", _sonar_age)


## 1 normally; over the last 15% of a liquid tank it eases down to 0, so the wet path keeps its width and fades
## out over its last stretch instead of ending in a round disc (human), like the paint and wax trails.
func _empty_fade() -> float:
	if not mopping or not DirtKinds.is_liquid(product):
		return 1.0
	var k := clampf(water / (0.15 * water_max), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## Safety net: below this the robot fell out of the level and is put back at the base.
const FALL_Y := -2.0


func _respawn_at_dock() -> void:
	var to := Vector3(0.0, 0.2, 0.0)
	var best := INF
	for st: Node3D in get_tree().get_nodes_in_group(&"water_station"):
		var d := st.global_position.distance_squared_to(global_position)
		if d < best:
			best = d
			to = st.global_position + Vector3.UP * 0.2
	push_warning("Robot fell below y %.1f at %s: respawned at %s" % [FALL_Y, global_position, to])
	global_position = to
	velocity = Vector3.ZERO

## Letting go of the mop doesn't end the wet path in a hard round cap (human): the pad drags a bit
## of water on for wet_tail_time, narrower and drier as it goes (ease-out).
@export var wet_tail_time := 0.45
var _tail := 0.0


func _wet_tail(delta: float) -> void:
	if mopping and DirtKinds.is_liquid(product):
		_tail = 1.0
		return
	if water <= 0.0:
		_tail = 0.0  # ran dry: the path already faded out (_empty_fade), no extra blob
		return
	if _tail <= 0.0:
		return
	_tail = maxf(_tail - delta / wet_tail_time, 0.0)
	var k := _tail * _tail
	if patch_here:
		var back := global_basis.z * RADIUS * 0.3  # the pad sits a little behind the centre
		patch_here.wet_trace(global_position + back, RADIUS * lerpf(0.35, 0.95, k), k * 0.8)


## A very low hop (needs the upgrade). Returns false when it cannot hop now.
func hop() -> bool:
	if not items.get(&"suspensao", false) or _hop_t >= 0.0 or wheel_open:
		return false
	var moving := Vector2(velocity.x, velocity.z).length() > 0.15
	if moving and FloorPatch.clock() - _land_t < HOP_CHAIN_S:
		_hop_boost = minf(_hop_boost + HOP_BOOST_STEP, HOP_BOOST_MAX)
	_hop_t = 0.0
	return true


## How high the visual body is above the ground now (hop + rug + polish pad + mower blades), for effects that ride with it.
func visual_lift() -> float:
	return _rug_lift + _hop_y + (skirt.lift() if skirt else 0.0) + (blades.lift() if blades else 0.0)


## Standing at the dock (the same reach the refill uses): the customization screen opens here.
func at_base() -> bool:
	for st: Node3D in get_tree().get_nodes_in_group(&"water_station"):
		if Vector2(st.global_position.x - global_position.x, st.global_position.z - global_position.z).length() < 0.35:
			return true
	return false


## The Blender model (null with the old procedural body): accessories live on it.
func model() -> RobotModel:
	return _model


func is_hopping() -> bool:
	return _hop_t >= 0.0


## Driving into a rug edge with the upgrade: hop on by itself (nobody has to learn to press X).
func _auto_hop() -> void:
	if rug_here or _hop_t >= 0.0 or not items.get(&"suspensao", false):
		return
	var v := Vector3(velocity.x, 0.0, velocity.z)
	if v.length() < 0.15:
		return
	if Rug.at(get_tree(), global_position + v.normalized() * (RADIUS + 0.05)):
		hop()


## Hop curve (Disney): crouch (squash), launch stretched, round at the top, a little nose-up then
## nose-down tumble like a tiny roll, land with a squash kick that the body spring settles.
func _tick_hop(delta: float) -> void:
	# the chained-hop bonus eases away once the chain is broken
	if _hop_t < 0.0 and FloorPatch.clock() - _land_t > HOP_CHAIN_S:
		_hop_boost = lerpf(_hop_boost, 0.0, 1.0 - exp(-2.5 * delta))
	_hop_y = 0.0
	_hop_s = 0.0
	_hop_pitch = 0.0
	if _hop_t < 0.0:
		return
	_hop_t += delta
	if _hop_t < HOP_ANTIC:
		var u := _hop_t / HOP_ANTIC
		_hop_s = -0.16 * sin(u * PI * 0.5)
	elif _hop_t < HOP_ANTIC + HOP_AIR:
		var u := (_hop_t - HOP_ANTIC) / HOP_AIR
		_hop_y = HOP_H * 4.0 * u * (1.0 - u)
		_hop_s = 0.14 * pow(1.0 - sin(u * PI), 2.0) * (1.0 if u < 0.5 else 0.5)  # stretched at take-off
		_hop_pitch = 0.16 * sin(u * TAU)
	else:
		_hop_t = -1.0
		_squash_v += HOP_LAND_KICK  # land: squash, the spring overshoots and settles
		_land_t = FloorPatch.clock()


## 0..1 how soaped the floor just ahead of the brushes is: floor suds, or the rug's soap and foam.
func _soap_ahead() -> float:
	return maxf(_soap_at(global_position - global_basis.z * RADIUS * 1.6), soap_carry)  # just past its own fresh suds


## 0..1 how soaped the floor or rug is at q: floor suds, or the rug's soap and foam.
func _soap_at(q: Vector3) -> float:
	var rug := Rug.at(get_tree(), q)
	if rug:
		var m := rug.sample(q)
		return clampf((m.g + m.b) / 0.25, 0.0, 1.0)
	var patch := _patch_at(q)
	return clampf(patch.foam_at(q) / 0.15, 0.0, 1.0) if patch else 0.0


## The scrub brushes carry a little soap (human, like the wax drag): it loads over soaped spots and runs
## out over SOAP_CARRY_M of bare floor, spreading into small gaps for free (Robot._scrub_and_dry).
func _carry_soap(soap_under: float) -> void:
	var moved := global_position.distance_to(_soap_last)
	_soap_last = global_position
	if moved > 0.3:
		moved = 0.0
	if soap_under > 0.4:
		soap_carry = minf(soap_carry + moved / 0.1, 1.0)
	else:
		soap_carry = maxf(soap_carry - moved / SOAP_CARRY_M, 0.0)


## Polishing off the wax onto bare wood drags a little wax along (human): wax_carry fills over polished
## wax and runs out over WAX_CARRY_M of bare wood, leaving a fading partial shine (cosmetic, never progress).
func _carry_wax(patches: Array, _radius: float, _delta: float) -> void:
	var moved := global_position.distance_to(_carry_last)
	_carry_last = global_position
	if moved > 0.3:
		moved = 0.0  # teleport / first frame
	wax_dragging = false
	for p: FloorPatch in patches:
		if not p.wants_wax() or not p.contains(global_position, 0.0):
			continue
		if p.wax_at(global_position) >= 0.5:
			wax_carry = minf(wax_carry + moved / 0.08, 1.0)  # loads up quickly on the wax
		elif wax_carry > 0.0:
			# (human, final rule: polishing never drags wax or shine off the wax; only the pad sound runs dry)
			wax_dragging = true
			wax_carry = maxf(wax_carry - moved / WAX_CARRY_M, 0.0)


## Truly off the floor (the crouch still touches it): nothing is cleaned up there.
func _airborne() -> bool:
	return _hop_t >= HOP_ANTIC and _hop_t < HOP_ANTIC + HOP_AIR


## Chained-hop speed bonus now (0..HOP_BOOST_MAX, tests/HUD).
func hop_boost() -> float:
	return _hop_boost


const SOAP_OVER_SOAP := 0.15  ## Sabão tank rate over an already soaped spot (x the normal rate; human: 10-20%)


## Sabão tank rate for a stamp that still misses `missing` (0..1) of its soap: full on bare spots,
## SOAP_OVER_SOAP over soap that is already there.
static func soap_use_k(missing: float) -> float:
	return lerpf(SOAP_OVER_SOAP, 1.0, clampf(missing, 0.0, 1.0))


## 0..1 how much soap the mop stamp is about to lay is still missing: sampled just past the stamp, the
## way the robot moves (its own fresh soap behind it does not count), across its width; floor or rug.
func _soap_missing() -> float:
	var v := Vector3(velocity.x, 0.0, velocity.z)
	var fwd := v.normalized() if v.length() > 0.05 else -global_basis.z
	var side := fwd.cross(Vector3.UP)
	var ahead := global_position + fwd * RADIUS * 1.2
	var s := 0.0
	for k: float in [-0.6, 0.0, 0.6]:
		s += smoothstep(0.05, 0.25, _soap_at(ahead + side * RADIUS * k))  # a one-pass film is patchy (0.3..1): soaped
	return 1.0 - s / 3.0


## Tank spend multiplier of the "modo precisão" (L2): 1 off, PRECISION_SAVE at full trigger, eased
## with the slow gear. A separate factor on every tank spend, so the per-product rules stay theirs.
func precision_save() -> float:
	return lerpf(1.0, PRECISION_SAVE, _slow)


## Every tank spend: the precision saving and the tank size (a 750 ml tank lasts 1.5x a 500 ml one).
func tank_use() -> float:
	return precision_save() * float(TANK_BASE.get(product, 1.0)) / maxf(float(tank_cap.get(product, TANK_BASE.get(product, 1.0))), 1.0) * plus_save()


## Sabão Plus / Cera Plus: their product spends less (PLUS_SAVE).
func plus_save() -> float:
	if (product == &"desengordurante" and items.get(&"sabao_plus", false)) or (product == &"cera" and items.get(&"cera_plus", false)):
		return PLUS_SAVE
	return 1.0


## Sabão Plus: soap lifts stains harder (one pass for oil and the stains soap needed twice for).
func mop_power_k() -> float:
	if product == &"thinner" and items.get(&"thinner_plus", false):
		return THINNER_PLUS_POWER
	return SABAO_PLUS_POWER if product == &"desengordurante" and items.get(&"sabao_plus", false) else 1.0


## The polish pad radius (m): the pad as it grows in, wider with each "Politriz maior" level.
func polish_reach() -> float:
	return RobotPolishSkirt.RADIUS * skirt.amount() * float(POLISH_REACH[upgrade_lv(&"politriz")])


## Mower blade radius (m): a little past the body; "lâmina plus" (items.lamina_plus) widens it.
func mow_reach() -> float:
	return RADIUS * (mow_radius_mult if upgrade_lv(&"alcance_cortador") == 0 else float(MOW_REACH[upgrade_lv(&"alcance_cortador")]))


## A second-axis upgrade level (0 = not bought), clamped to the table.
func upgrade_lv(id: StringName) -> int:
	return clampi(int(levels.get(id, 0)), 0, 2)


## The always-on vacuum radius (m): a little past the body, wider with "Bocal mais largo".
func vacuum_reach() -> float:
	return RADIUS * float(VACUUM_REACH[upgrade_lv(&"alcance_agua")])


## The Soprar wind reach (m), farther with alcance_cortador.
func blow_reach() -> float:
	return BlowerFX.REACH * float(BLOW_REACH[upgrade_lv(&"alcance_cortador")])


## Thinner Plus: the spatula scrapes faster (RobotScraper).
func scrape_k() -> float:
	return THINNER_PLUS_SCRAPE if items.get(&"thinner_plus", false) else 1.0


## Secador Plus: faster drying and spreading.
func dryer_k() -> float:
	return DRYER_PLUS if items.get(&"secador_turbo", false) else 1.0


## Grass height cut per second (mow_rate, harder with "lâmina plus").
func mow_power() -> float:
	return mow_rate * (lamina_plus_rate if items.get(&"lamina_plus", false) else 1.0)


## Right stick aim (GameInput.RIGHT_STICK_TURNS_ROBOT, human): the robot faces where the right stick points
## (screen-relative, like the left stick), apart from where it drives: spinning the stick spins it in place.
## Keyboard: Q/E turn the aim from the current heading. NAN = not aiming (the body faces the travel again).
func _aim_angle(aiming: bool, delta: float) -> float:
	if aiming or wheel_open or not GameInput.RIGHT_STICK_TURNS_ROBOT or GameInput.right_stick_is_camera():
		_key_aim = NAN
		return NAN
	var v := forced_aim
	if v == Vector2.ZERO:
		v = Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if v.length() > AIM_DEAD:
		_key_aim = NAN
		var d := Vector3(v.x, 0.0, v.y)
		if camera:
			d = d.rotated(Vector3.UP, camera.global_rotation.y)
		return atan2(-d.x, -d.z)
	var k := (1.0 if Input.is_physical_key_pressed(KEY_Q) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_E) else 0.0)
	if k == 0.0:
		_key_aim = NAN
		return NAN
	if is_nan(_key_aim):
		_key_aim = _heading
	_key_aim = wrapf(_key_aim + k * AIM_RATE * delta, -PI, PI)
	return _key_aim
