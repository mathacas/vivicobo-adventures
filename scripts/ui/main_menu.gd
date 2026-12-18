class_name MainMenu
extends Node3D
## Main menu, the boot scene: Novo jogo / Continuar / Opções / Sair over a cozy 3D background (the robot idling on a
## rug, a slow camera). DS molds only: DSMolds.card, menu_button, slider_row, param_row; the controls hint is the
## HUD HintBar. Feel (Disney): the card rises stretched and settles, the buttons arrive one after another with
## overshoot, the selected one swells, a press squashes, leaving fades to the night colour.
##
## Novo jogo: asks first when a save exists, deletes it and starts the hub. Continuar: only with a save
## (SAVE_PATH; mower-tool's Economy owns the file, here we only look whether it exists).
## Debug quick start: run the game with the user arg `--rapido` (`godot -- --rapido`) to skip the menu and open
## Fase 1; tests can instance this scene and read `panel` / `rows`.

signal started(scene: String, fresh: bool)

const QUICK_ARG := "--rapido"
const QUICK_SCENE := "res://scenes/levels/fase1.tscn"
const CARD_W := 520.0
const CARD_H := 640.0  ## the tallest page (slots: logo, note, 3 slot rows, Voltar)
const STEP := 0.05  ## volume step of one left / right press
const REPEAT_FIRST := 0.38
const REPEAT_EVERY := 0.12

enum Screen { MAIN, OPTIONS, SLOTS, CONFIRM }

var panel := Screen.MAIN
var rows: Array[Dictionary] = []  ## {box, kind (button|slider|toggle), action: Callable, ...}
var sel := 0
var new_mode := true  ## the slot screen: Começar (pick a slot to start fresh) or Continuar (pick one to load)
var pending_slot := 1  ## the slot waiting for the "apagar" hold
var eco: Node  ## the Economy autoload (by path)
var change_scene := true  ## false in tests: only the `started` signal fires
var card: PanelContainer

var _col: VBoxContainer
var _hints: PauseMenu.MenuHints
var _fade: ColorRect
var _busy := false
var _cam: Camera3D
var _robot: RobotModel
var _t := 0.0
var _repeat_t := 0.0
var _anim: Tween


func _enter_tree() -> void:
	eco = get_node("/root/Economy")


func _ready() -> void:
	CoinCounter.shared()
	GameInput.ensure()  # the menu is the first scene: it registers the actions the levels use
	Options.load_file()
	Options.apply()
	if OS.get_cmdline_user_args().has(QUICK_ARG):
		_start.call_deferred(false, true)
		return
	_build_stage()
	_build_ui()
	_show_panel(Screen.MAIN)
	_rise()


## Continuar: loads the last used slot at once (the current one if it has a save, else the one remembered in slots.cfg, else the first used).
func last_used_slot() -> int:
	var info: Array = eco.slots()
	if eco.slot >= 1 and eco.slot <= info.size() and info[eco.slot - 1].used:
		return eco.slot
	var cf := ConfigFile.new()
	if cf.load("user://slots.cfg") == OK:
		var n := int(cf.get_value("slots", "last", 0))
		if n >= 1 and n <= info.size() and info[n - 1].used:
			return n
	for s: Dictionary in info:
		if s.used:
			return int(s.n)
	return 0


func _continue() -> void:
	var n := last_used_slot()
	if n > 0:
		_enter_slot(n, false)


## Any save slot in use.
func has_save() -> bool:
	for s: Dictionary in eco.slots():
		if s.used:
			return true
	return false


# ---------------------------------------------------------------- background
func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = HudStyle.NIGHT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = HudStyle.LAVENDER
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.light_energy = 2.2
	sun.rotation_degrees = Vector3(-32.0, 140.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_mi.mesh = plane
	var fm := StandardMaterial3D.new()
	var dir := "res://assets/textures/floors/WoodFloor064/"
	fm.albedo_texture = load(dir + "albedo.jpg")
	fm.normal_enabled = true
	fm.normal_texture = load(dir + "normal.jpg")
	fm.roughness_texture = load(dir + "rough.jpg")
	fm.uv1_scale = Vector3(16, 16, 1)
	floor_mi.material_override = fm
	add_child(floor_mi)
	# the blue-and-white round rug with little circles: the very same Rug as the levels (house.gd rugs), clean, under the robot
	var rug := Rug.new()
	rug.size = Vector2(2.0, 2.0)
	rug.round_rug = true
	rug.base_color = Color(1.0, 1.0, 0.97)
	rug.accent_color = Color(0.2, 0.4, 0.75)
	rug.border_color = Color(0.16, 0.3, 0.6)
	add_child(rug)
	rug.fill_state(Color(0, 0, 0, 0))  # spotless: no dirt, no stains
	var pad := DockPad.new()  # the robot's own base (scripts/level/dock_pad.gd), on top of the rug
	pad.position.y = 0.03
	pad.scale = Vector3(1.8, 1.0, 1.8)
	add_child(pad)
	_robot = RobotModel.new()
	add_child(_robot)
	_cam = Camera3D.new()
	_cam.fov = 28.0
	_cam.h_offset = -0.42  # the robot sits right of the card
	add_child(_cam)
	_orbit()


## The slow camera: a gentle swing around the robot, and the robot's idle breathing (squash and stretch).
func _orbit() -> void:
	var a := deg_to_rad(18.0) * sin(_t * 0.22)
	var d := 2.5
	_cam.position = Vector3(sin(a) * d, 1.35 + 0.05 * sin(_t * 0.31), cos(a) * d)
	_cam.look_at(Vector3(0.0, 0.16, 0.0))
	if _robot:
		var br := sin(_t * 2.1)
		_robot.position.y = 0.05 + 0.012 * maxf(br, 0.0)
		_robot.scale = Vector3(1.0 - 0.012 * br, 1.0 + 0.02 * br, 1.0 - 0.012 * br)
		_robot.rotation.y = PI + deg_to_rad(-14.0) + deg_to_rad(5.0) * sin(_t * 0.4)  # the front (visor) faces the camera


# ---------------------------------------------------------------- ui
func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	card = DSMolds.card(CARD_W, CARD_H)  # ONE size for every page (main, slots, confirm, options): only the content swaps
	card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.offset_left = HudStyle.MENU_INSET
	card.offset_right = card.offset_left + CARD_W
	card.offset_top = -CARD_H * 0.5
	card.offset_bottom = CARD_H * 0.5
	root.add_child(card)
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	_col = HudStyle.stack(true, 4)
	card.add_child(_col)
	_hints = PauseMenu.MenuHints.new()
	_hints.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints.offset_bottom = -HudStyle.SAFE
	if not Input.get_connected_joypads().is_empty():
		_hints.use_pad(Input.get_connected_joypads()[0])
	root.add_child(_hints)
	_fade = ColorRect.new()
	_fade.color = HudStyle.NIGHT
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)
	layer.layer = 10


func _title_block() -> void:
	var logo := HudStyle.stack(true, -16)  # "ADVENTURES" tucked right under the wordmark
	var t := HudStyle.title("Vivicobô", 84, HudStyle.PURPLE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.clip_text = true
	logo.add_child(t)
	var s := HudStyle.title("ADVENTURES", 30, HudStyle.PURPLE_DEEP)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_child(s)
	_col.add_child(logo)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	_col.add_child(gap)


func _note(text: String) -> void:
	var l := HudStyle.body(text, 21, HudStyle.INK_SOFT, 600)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(CARD_W - 80.0, 0.0)
	_col.add_child(l)


## Rebuild the card's rows for a panel.
func _show_panel(p: Screen, keep_sel := false) -> void:
	panel = p
	if not keep_sel:
		sel = 0
	rows.clear()
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	_title_block()
	match p:
		Screen.MAIN:
			if has_save():  # with a save: Continuar on top and focused; with none the button does not exist
				_add_button("Continuar", _continue)
			_add_button("Começar", _pick_slots.bind(true))
			_add_button("Opções", _show_panel.bind(Screen.OPTIONS))
			_add_button("Sair", _quit)
		Screen.OPTIONS:
			_add_slider("Volume geral", &"master")
			_add_slider("Música", &"music")
			_add_toggle("Tela cheia", &"fullscreen")
			_add_button("Voltar", _back)
		Screen.SLOTS:
			_note("Escolha um espaço para começar." if new_mode else "Escolha o jogo para continuar.")
			for s: Dictionary in eco.slots():
				rows.append({"kind": "slot", "text": "Jogo %d" % s.n, "entry": s, "action": _slot_chosen.bind(int(s.n)), "disabled": not new_mode and not s.used})
			_add_button("Voltar", _back)
		Screen.CONFIRM:
			_note("O Jogo %d já tem progresso. Começar de novo apaga tudo dele." % pending_slot)
			rows.append({"kind": "hold", "text": "Apagar e começar", "action": _enter_slot.bind(pending_slot, true)})
			_add_button("Cancelar", _back)
	_paint()


func _add_button(text: String, action: Callable, disabled := false, note := "") -> void:
	rows.append({"kind": "button", "text": text, "action": action, "disabled": disabled, "note": note})


func _add_slider(text: String, prop: StringName) -> void:
	rows.append({"kind": "slider", "text": text, "prop": prop})


func _add_toggle(text: String, prop: StringName) -> void:
	rows.append({"kind": "toggle", "text": text, "prop": prop})


## Draw every row from its mold (selected one pops); called after any change.
func _paint(pop := true) -> void:
	for r in rows:  # drop the old boxes
		if r.has("box") and is_instance_valid(r.box):
			(r.box as Node).queue_free()
	for i in rows.size():
		var r: Dictionary = rows[i]
		var on := i == sel
		var box: PanelContainer
		match r.kind:
			"slider":
				box = DSMolds.slider_row(r.text, Options.value(r.prop), on)
			"toggle":
				box = DSMolds.param_row(r.text, "Ligada" if Options.value(r.prop) else "Desligada", on)
			"slot":
				box = DSMolds.slot_row(r.entry, on)
				if r.get("disabled", false):
					box.modulate.a = 0.45
			"hold":
				var hb := DSMolds.HoldButton.new(r.text, on)
				hb.confirmed.connect(r.action)
				r["hold"] = hb
				box = hb
			_:
				box = DSMolds.menu_button(r.text, on, r.get("disabled", false), r.get("note", ""))
		box.mouse_filter = Control.MOUSE_FILTER_STOP
		box.gui_input.connect(_row_input.bind(i))
		box.mouse_entered.connect(_hover.bind(i))
		box.resized.connect(func() -> void: box.pivot_offset = box.size * 0.5)
		_col.add_child(box)
		r["box"] = box
		if on and pop:
			box.scale = Vector2(0.95, 0.95)
			box.create_tween().tween_property(box, ^"scale", Vector2(1.03, 1.03), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		elif on:
			box.scale = Vector2(1.03, 1.03)


## Opening: the card rises stretched, overshoots squashed and settles; the buttons arrive one after another.
func _rise() -> void:
	if _anim:
		_anim.kill()
	card.modulate.a = 0.0
	card.scale = Vector2(0.8, 0.8)
	_hints.modulate.a = 0.0
	_anim = create_tween()
	_anim.tween_property(card, ^"modulate:a", 1.0, 0.2)
	_anim.parallel().tween_property(card, ^"scale", Vector2(0.97, 1.05), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim.tween_property(card, ^"scale", Vector2(1.03, 0.98), 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_anim.tween_property(card, ^"scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim.parallel().tween_property(_hints, ^"modulate:a", 1.0, 0.4).set_delay(0.3)
	for i in rows.size():
		var b: Control = rows[i].box
		var to := b.scale
		b.modulate.a = 0.0
		b.scale = Vector2(0.7, 0.7)
		var t := b.create_tween()
		t.tween_interval(0.18 + 0.07 * i)
		t.tween_property(b, ^"modulate:a", 1.0 if not rows[i].get("disabled", false) else 0.45, 0.12)
		t.parallel().tween_property(b, ^"scale", to, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- actions
func _pick_slots(new_game: bool) -> void:
	new_mode = new_game
	_show_panel(Screen.SLOTS)


## A slot was chosen: an empty one starts at once, a used one asks (hold) before it is erased; Continuar loads it.
func _slot_chosen(n: int) -> void:
	var used: bool = eco.slots()[n - 1].used
	if new_mode:
		if used:
			pending_slot = n
			_show_panel(Screen.CONFIRM)
		else:
			_enter_slot(n, true)
	elif used:
		_enter_slot(n, false)


func _enter_slot(n: int, fresh: bool) -> void:
	if _busy:
		return
	if fresh:
		eco.new_slot(n)
	else:
		eco.load_slot(n)
	_start(fresh, false)


func _quit() -> void:
	if change_scene:
		get_tree().quit()


func _back() -> void:
	if panel != Screen.MAIN:
		UiSfx.play(&"back")
	if panel == Screen.OPTIONS:
		Options.save_file()
	if panel == Screen.CONFIRM:
		_show_panel(Screen.SLOTS)
	elif panel != Screen.MAIN:
		_show_panel(Screen.MAIN)


## Start a game: `fresh` deletes the save first (a new game). `quick` = the debug start (Fase 1, no fade).
func _start(fresh: bool, quick: bool) -> void:
	if _busy:
		return
	_busy = true
	var scene := QUICK_SCENE if quick else Levels.HUB_MENU
	started.emit(scene, fresh)
	if not change_scene:
		return
	if quick or _fade == null:
		get_tree().change_scene_to_file.call_deferred(scene)
		return
	var t := create_tween()
	t.tween_property(card, ^"scale", Vector2(1.04, 1.04), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)  # anticipation
	t.tween_property(card, ^"scale", Vector2(0.7, 0.7), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(card, ^"modulate:a", 0.0, 0.14)
	t.tween_property(_fade, ^"modulate:a", 1.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void: get_tree().change_scene_to_file(scene))


# ---------------------------------------------------------------- input
func move(d: int) -> void:
	UiSfx.play(&"nav")
	sel = wrapi(sel + d, 0, rows.size())
	if rows[sel].get("disabled", false) and rows.size() > 1:  # skip the disabled Continuar
		sel = wrapi(sel + d, 0, rows.size())
	_paint()


## Left / right on a slider or toggle.
func adjust(d: int) -> void:
	var r: Dictionary = rows[sel]
	if r.kind == "slider":
		Options.assign(r.prop, clampf(snappedf(Options.value(r.prop) + d * STEP, STEP), 0.0, 1.0))
		Options.apply(false)
		_paint(false)
	elif r.kind == "toggle":
		Options.assign(r.prop, not Options.value(r.prop))
		Options.apply()
		_paint(false)


func press() -> void:
	if _busy or rows.is_empty():
		return
	var r: Dictionary = rows[sel]
	if r.get("disabled", false):
		UiSfx.play(&"locked")
		return
	if r.kind == "toggle":
		adjust(1)
		return
	if r.kind != "button" and r.kind != "slot":
		return
	UiSfx.play(&"confirm")
	var box: Control = r.box
	var t := box.create_tween()
	t.tween_property(box, ^"scale", Vector2(1.1, 0.92), 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(box, ^"scale", Vector2(1.03, 1.03), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	(r.action as Callable).call()


func _hover(i: int) -> void:
	if i != sel and not _busy:
		sel = i
		_paint()


func _row_input(event: InputEvent, i: int) -> void:
	if _busy or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	sel = i
	var r: Dictionary = rows[i]
	if r.kind == "slider":
		var bar: Control = (r.box as Control).get_meta(&"bar")
		var f := clampf((get_viewport().get_mouse_position().x - bar.get_global_rect().position.x) / bar.size.x, 0.0, 1.0)
		Options.assign(r.prop, snappedf(f, STEP))
		Options.apply(false)
		_paint(false)
	else:
		press()


func _process(delta: float) -> void:
	_t += delta
	if _cam:
		_orbit()
	if _busy or rows.is_empty():
		return
	var dir := int(Input.is_action_pressed(GameInput.MENU_DOWN)) - int(Input.is_action_pressed(GameInput.MENU_UP))
	if Input.is_action_just_pressed(GameInput.MENU_UP) or Input.is_action_just_pressed(GameInput.MENU_DOWN):
		if dir != 0:
			move(dir)
		_repeat_t = REPEAT_FIRST
	elif dir != 0:
		_repeat_t -= delta
		if _repeat_t <= 0.0:
			move(dir)
			_repeat_t = REPEAT_EVERY
	var lr := int(Input.is_action_pressed(GameInput.MENU_RIGHT)) - int(Input.is_action_pressed(GameInput.MENU_LEFT))
	if Input.is_action_just_pressed(GameInput.MENU_LEFT) or Input.is_action_just_pressed(GameInput.MENU_RIGHT):
		if lr != 0:
			adjust(lr)
	if Input.is_action_just_pressed(GameInput.MENU_ACCEPT):
		press()
	elif Input.is_action_just_pressed(GameInput.MENU_BACK) or Input.is_action_just_pressed(GameInput.PAUSE):
		_back()


func _input(event: InputEvent) -> void:
	if _hints == null:
		return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		_hints.use_pad(event.device)
	elif event is InputEventKey or event is InputEventMouseButton:
		_hints.use_keys()
