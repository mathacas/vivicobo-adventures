class_name RobotCustomizer
extends CanvasLayer
## The robot customization screen (design: docs/arquitetura.md "Robot customization screen").
## Opens at the base with CUSTOMIZE (T / triangle-Y): the game pauses (TimeFlow), the robot turns slowly on a
## turntable in the middle. Behaviour mirrors the Vivicos Tennis skin editor:
##   up/down = hover an option (live preview on the robot; leaving without applying goes back to what is worn)
##   accept (cross/A/Enter) = EQUIP the hovered option, marked "em uso", the screen STAYS open (saved)
##   L1/R1 (Q/E) = tabs: Skin, Antena, Chapéu; back (circle/B/Esc) = leave
##   right stick / L2 / R2 = rotate the robot with spring easing; the idle turntable only runs without input.
## Antena tab: its first row "Posição" (left/right/centre mount, left/right keys change it).
## Idea of the viewport + turntable + light rig: Vivicos Tennis character_select.gd (copied, not linked).
## Feel (Disney): the card slides in with overshoot, the preview pops in, every change anticipates
## (crouch), stretches, overshoots and settles; closing swells a hair before it shrinks away.

signal closed

const REASON := &"customizer"
const REPEAT_FIRST := 0.38
const REPEAT_EVERY := 0.12
const CARD_W := 640.0
const TAB_WIN := 5               ## tabs shown at once; the strip scrolls with the selection
const ROWS := 7                 ## options visible at once (a window around the hover)
const PITCH_MAX := deg_to_rad(60.0)
const YAW0 := PI + deg_to_rad(32.0)  ## default 3/4 front pose: the model faces +Z at 0, so PI turns the visor toward the camera
const XF_STEP := 0.003           ## m per nudge
const YAW_STEP := 4.0           ## degrees per step
const SCALE_STEP := 0.03
const GRID_COLS := 5
const HOLD_TRI := 0.7            ## s holding Triangle: reset the hovered accessory's fine tune
const HOLD_LOOK := 1.4           ## s holding L3 + R3 (X key): clear the whole look
const DEFAULT_BODY := {"color": Color(0.55, 0.3, 0.93), "finish": &"plastico", "pattern": &"lisa"}  ## = RobotModel.body at birth
const CARD_H := 590.0           ## fixed: the card never resizes per tab
const BODY: Array[StringName] = [&"cor", &"acabamento", &"estampa"]  ## the three body choices (RobotModel.set_body)
const ANT_VARIANTS: Array[StringName] = [&"center", &"left", &"right", &"duas"]  ## Square cycles these
const TITLES := {&"cor": "Cor", &"acabamento": "Acabamento", &"estampa": "Estampa", &"antena": "Antena", &"chapeu": "Chapéu"}
const NAMES := {
	&"roxo": "Roxo", &"branco": "Branco", &"rosa": "Rosa", &"azul": "Azul", &"menta": "Menta", &"amarelo": "Amarelo",
	&"laranja": "Laranja", &"vermelho": "Vermelho", &"preto": "Preto", &"lilas": "Lilás", &"granulado": "Granulado",
	&"bolinhas": "Bolinhas", &"listras": "Listras", &"galaxia": "Galáxia", &"metal": "Metal",
	&"bola": "Bolinha", &"pato": "Patinho", &"estrela": "Estrela",
	&"bone": "Boné", &"cartola": "Cartola", &"festa": "Chapéu de festa", &"natal": "Gorro de Natal",
}

class Hints extends HintBar:
	func _radio_entries() -> Array:
		return []  # no radio pill here

	var colormode := 0:  ## 1 = the Cor tab rows, 2 = a colour grid is open
		set(v):
			if v != colormode:
				colormode = v
				_rebuild()

	var antenna := false:
		set(v):
			if v != antenna:
				antenna = v
				_rebuild()

	var can_edit := false:
		set(v):
			if v != can_edit:
				can_edit = v
				_rebuild()

	var edit := false:
		set(v):
			if v != edit:
				edit = v
				_rebuild()

	func _entries() -> Array:
		if colormode == 2:
			match device:
				Device.KEYS:
					return [[["keyboard_enter"], "Confirmar"], [["keyboard_escape"], "Voltar"], [["keyboard_arrows_horizontal", "keyboard_arrows_vertical"], "Mover"]]
				Device.PS:
					return [[["playstation_button_cross"], "Confirmar"], [["playstation_button_circle"], "Voltar"], [["playstation_dpad_horizontal", "playstation_dpad_vertical"], "Mover"]]
			return [[["xbox_button_a"], "Confirmar"], [["xbox_button_b"], "Voltar"], [["xbox_dpad_horizontal", "xbox_dpad_vertical"], "Mover"]]
		var e := _entries_base()
		if colormode == 1:
			e[0] = [e[0][0], "Escolher"]
		if antenna and not edit:
			var sq := "keyboard_r" if device == Device.KEYS else ("playstation_button_square" if device == Device.PS else "xbox_button_x")
			e.insert(2, [[sq], "Posição"])
		if can_edit and not edit:
			var tri := "keyboard_t" if device == Device.KEYS else ("playstation_button_triangle" if device == Device.PS else "xbox_button_y")
			e.insert(1, [[tri], "Ajustar"])
			e.append([[tri], "Segure: zerar"])
		if not edit:
			e.append([_look_glyphs(), "Segure: limpar\u00a0tudo"])
		return e

	func _look_glyphs() -> Array:
		match device:
			Device.KEYS:
				return ["keyboard_x"]
			Device.PS:
				return ["playstation_button_l3", "playstation_button_r3"]
		return ["xbox_stick_l_press", "xbox_stick_r_press"]

	func _entries_base() -> Array:
		if edit:
			match device:
				Device.KEYS:
					return [[["keyboard_arrows_vertical"], "Linha"], [["keyboard_arrows_horizontal"], "Valor"],
						[["keyboard_r"], "Zerar"], [["keyboard_q", "keyboard_e"], "Aba"], [["keyboard_escape"], "Voltar"]]
				Device.PS:
					return [[["playstation_dpad_vertical"], "Linha"], [["playstation_dpad_horizontal"], "Valor"],
						[["playstation_button_square"], "Zerar"], [["playstation_trigger_l1", "playstation_trigger_r1"], "Aba"], [["playstation_button_circle"], "Voltar"]]
				_:
					return [[["xbox_dpad_vertical"], "Linha"], [["xbox_dpad_horizontal"], "Valor"],
						[["xbox_button_x"], "Zerar"], [["xbox_lb", "xbox_rb"], "Aba"], [["xbox_button_b"], "Voltar"]]
		if device == Device.KEYS:
			return [[["keyboard_enter"], "Equipar"], [["keyboard_escape"], "Sair"], [["keyboard_q", "keyboard_e"], "Aba"],
				[["keyboard_arrows_vertical"], "Opção"]]
		if device == Device.PS:
			return [[["playstation_button_cross"], "Equipar"], [["playstation_button_circle"], "Sair"],
				[["playstation_trigger_l1", "playstation_trigger_r1"], "Aba"], [["playstation_stick_r_vertical"], "Girar"]]
		return [[["xbox_button_a"], "Equipar"], [["xbox_button_b"], "Sair"], [["xbox_lb", "xbox_rb"], "Aba"],
			[["xbox_stick_r_vertical"], "Girar"]]

var robot: Robot

var _open := false
var _closing := false
var _cats: Array[StringName] = BODY
var _cat := 0
var _sel := {}                  ## category -> index of the hovered option
var _veil: ColorRect
var _card: Control
var _wrap: Control
var _slide_x := 0.0:
	set(v):
		_slide_x = v
		if _wrap:
			_wrap.offset_left = -CARD_W - 90.0 + v
			_wrap.offset_right = -90.0 + v
var _tabs: HBoxContainer
var _gl: TextureRect
var _gr: TextureRect
var _glyph_dev := -1
var _list: VBoxContainer
var _title: Label
var _svc: SubViewportContainer
var _vp: SubViewport
var _turn: Node3D
var _pitch: Node3D
var _model: RobotModel
var _hints: Hints
var _anim: Tween
var _spin := 0.0
var _bx := 0.0                  ## bounce spring (squash of the preview robot)
var _bv := 0.0
var _mount: StringName = &"center"  ## hovered antenna mount (preview)
var _rot := Vector2.ZERO        ## manual yaw / pitch offset (spring)
var _rot_v := Vector2.ZERO
var _idle := 0.0                ## seconds since the last rotate input
var _edit := false               ## fine-tuning the hovered accessory (offset / yaw / scale)
var _settle := false            ## easing into the default pose until the player turns it
var _held := Vector2i.ZERO
var _gmode := -1                ## Cor tab: which colour slot's grid is open (0 = Cor 1, 1 = Cor 2), -1 = none
var _gcell := 0
var _crow := 0                  ## Cor tab: Cor 1 / Cor 2 row
var _c2sel := 0                 ## Cor 2 choice: 0 = "Igual à Cor 1", n = palette[n - 1]
var _erow := 0                  ## edit mode: the selected value row
var _tri_t := -1.0              ## Triangle held for this long (-1 = not held); a tap enters edit, a hold resets the item
var _tri_fired := false
var _look_t := 0.0              ## L3 + R3 held for this long
var _look_fired := false
var _hold_ui: DSMolds.HoldGauge
var _hold_p := 0.0
var _repeat_t := 0.0
var _last_pad := false


func _ready() -> void:
	CoinCounter.shared()
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100  # first on the input, before the product wheel on the same buttons
	visible = false
	GameInput.ensure()
	if robot != null:
		RobotLook.apply(robot)  # the saved look, as soon as the robot exists
	_build()


func _exit_tree() -> void:
	if _open:
		TimeFlow.release(REASON)


# ----------------------------------------------------------------------------------------------
# Data (read from the robot's own APIs, never copied)

func _options(cat: StringName) -> Array:
	if cat in BODY:
		var o: Array = RobotModel.body_options()[_body_key(cat)]
		return o.map(func(e: Dictionary) -> Variant: return e["id"])
	if cat == &"antena":
		return [null] + (RobotModel.ACCESSORIES[cat] as Array)
	return [null] + (RobotModel.ACCESSORIES[cat] as Array)


## Box items (accessories, finishes, patterns) are locked until a box gave them (Economy ownership keys, BoxTable.key_for).
func is_unlocked(cat: StringName, id: Variant) -> bool:
	var k := BoxTable.key_for(cat, id)
	return k == "" or get_node("/root/Economy").owns(StringName(k))


func _name_of(id: Variant) -> String:
	if id == null:
		return "Nenhum"
	for group in RobotModel.body_options().values():
		for e in group:
			if e["id"] == id:
				return e["name"]
	for e in RobotModel.catalog():
		if e["id"] == id:
			return e["name"]
	var s := str(id)
	if NAMES.has(id):
		return NAMES[id]
	if s.begins_with("bola") and s.substr(4).is_valid_int():
		return "Bola " + s.substr(4)
	return s.capitalize()


## What the real robot wears in this category.
func _current(cat: StringName) -> Variant:
	if cat in BODY:
		var bm := robot.model()
		if bm == null:
			return null
		if cat == &"cor":
			for e in RobotModel.body_options()["colors"]:
				if (e["color"] as Color).is_equal_approx(bm.body["color"]):
					return e["id"]
			return null
		return bm.body["finish" if cat == &"acabamento" else "pattern"]
	var m := robot.model()
	return m.accessory.get(cat) if m else null


func _picked(cat: StringName) -> Variant:
	var opts := _options(cat)
	return opts[clampi(_sel.get(cat, 0), 0, opts.size() - 1)]


func _worn_index(cat: StringName) -> int:
	var i := _options(cat).find(_current(cat))
	return maxi(i, 0)


## The antenna variant the real robot wears: centro, esquerda, direita or duas (left + right).
func _worn_mount() -> StringName:
	var m := robot.model()
	return StringName(str(m.get_meta(&"antena_variant", m.mount.get(&"antena", &"center")))) if m else &"center"


func _variant_name(v: StringName) -> String:
	return "Duas" if v == &"duas" else _mount_name(v)


# ----------------------------------------------------------------------------------------------
# Build

func _build() -> void:
	_veil = ColorRect.new()
	_veil.color = Color(HudStyle.NIGHT, 0.0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_veil)
	# the preview: its own world, a turntable, three lights
	_svc = SubViewportContainer.new()
	_svc.stretch = true
	_svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_svc)
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_svc.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky_mat := ProceduralSkyMaterial.new()  # a soft lavender studio sky: ambient + reflections like the game room
	sky_mat.sky_top_color = Color("#8f7bd6")
	sky_mat.sky_horizon_color = Color("#f3dcc8")
	sky_mat.ground_bottom_color = Color("#4b3a86")
	sky_mat.ground_horizon_color = Color("#a58fc9")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX  # like the game (no overexposed whites)
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 0.25
	env.ssao_intensity = 2.0
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 28, 0)
	key.light_color = Color("#ffe9c4")  # warm key (the low golden sun)
	key.light_energy = 1.1
	key.shadow_blur = 1.5
	key.shadow_enabled = true
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 205, 0)
	rim.light_color = Color("#bfe3ff")
	rim.light_energy = 0.7
	_vp.add_child(rim)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -60, 0)
	fill.light_color = Color("#e6d9ff")
	fill.light_energy = 0.3
	_vp.add_child(fill)
	_pitch = Node3D.new()  # pitch pivots about the robot, outside the yaw: the stick looks at the top / bottom
	_pitch.position.y = 0.07
	_vp.add_child(_pitch)
	_turn = Node3D.new()
	_turn.position.y = -0.07
	_pitch.add_child(_turn)
	var cam := Camera3D.new()
	cam.fov = 28.0
	cam.h_offset = 0.14  # the robot sits a little left of the screen centre, clear of the side card
	cam.position = Vector3(0.0, 0.1 + 1.75 * sin(deg_to_rad(28.0)), 1.75 * cos(deg_to_rad(28.0)))  # pitched down ~28°: the top / hat reads
	_vp.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0.0, 0.1, 0.0))
	# title
	_title = HudStyle.title("Personalizar", 64, HudStyle.PAPER)
	_title.position = Vector2(80, 60)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	# the side card
	_wrap = Control.new()
	_wrap.anchor_left = 1.0
	_wrap.anchor_right = 1.0
	_wrap.anchor_top = 0.0
	_wrap.anchor_bottom = 1.0
	_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wrap)
	_slide_x = 0.0
	_card = HudStyle.panel(HudStyle.paper(34, 30, 26))
	_card.anchor_left = 0.0
	_card.anchor_right = 1.0
	_card.anchor_top = 0.5
	_card.anchor_bottom = 0.5
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card.custom_minimum_size = Vector2(CARD_W, CARD_H)
	_wrap.add_child(_card)
	var col := HudStyle.stack(true, 16)
	_card.add_child(col)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override(&"separation", 6)
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tabs_clip := Control.new()  # clips: the strip never widens the card
	tabs_clip.clip_contents = true
	tabs_clip.custom_minimum_size = Vector2(0, 38)
	tabs_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_clip.add_child(_tabs)
	var bar := HBoxContainer.new()  # L1 / R1 glyphs flank the tab strip
	bar.add_theme_constant_override(&"separation", 8)
	_gl = _glyph()
	_gr = _glyph()
	bar.add_child(_chip(_gl))
	bar.add_child(tabs_clip)
	bar.add_child(_chip(_gr))
	col.add_child(bar)
	_list = HudStyle.stack(true, 6)
	_list.custom_minimum_size.y = ROWS * (DSMolds.ROW_H + 6.0) + 28.0  # fixed even when a tab has fewer options
	col.add_child(_list)
	# the controls
	_hints = Hints.new()
	_hints.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints.offset_bottom = -HudStyle.SAFE
	add_child(_hints)
	_hold_ui = DSMolds.hold_gauge()
	_hold_ui.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hold_ui.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hold_ui.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hold_ui.offset_bottom = -HudStyle.SAFE - 96.0
	add_child(_hold_ui)


func _setup_preview() -> void:
	if _model != null:
		_model.queue_free()
		_model = null
	_cats = BODY.duplicate()
	if robot.model() != null:
		for slot: StringName in RobotModel.ACCESSORIES:
			_cats.append(slot)
	_model = RobotModel.new()
	_turn.add_child(_model)
	_turn.rotation = Vector3(0.0, YAW0, 0.0)
	_pitch.rotation = Vector3.ZERO
	_rot = Vector2(-0.9, 0.2)  # eases from a turned-away pose into the default one
	_settle = true
	_rot_v = Vector2.ZERO
	_spin = 0.0
	_mount = _worn_mount()
	RobotLook.set_antenna(_model, _mount)
	_c2sel = _c2_worn()
	_gmode = -1
	_crow = 0
	_sel.clear()
	for c in _cats:
		_sel[c] = _worn_index(c)
		_apply_preview(c, false)
	_cat = 0


func _apply_preview(cat: StringName, bounce := true) -> void:
	var id: Variant = _picked(cat)
	if cat in BODY:
		_model.set_body.callv(_body_of_sel())
		_model.set_body_color2(_c2_value(_c2sel))
	else:
		_model.set_accessory(cat, id)
		if id != null:
			RobotLook.apply_xf(_model, cat, id)
	if bounce:
		_bv = -3.2  # anticipation: pushed down, then it springs up, overshoots and settles


# ----------------------------------------------------------------------------------------------
# Open / close

func can_open() -> bool:
	return robot != null and not _open and not TimeFlow.is_held() and robot.at_base() \
		and not robot.wheel_open and not robot.is_hopping()


func open() -> void:
	if _open:
		return
	_open = true
	_closing = false
	TimeFlow.hold(REASON)
	_hide_hud(true)
	_setup_preview()
	_hints.use_keys()
	var pads := Input.get_connected_joypads()
	if not pads.is_empty() and _last_pad:
		_hints.use_pad(pads[0])
	_rebuild()
	_glyph_dev = -1
	_update_glyphs()
	visible = true
	if _anim:
		_anim.kill()
	_anim = create_tween().set_parallel(true)
	_anim.tween_property(_veil, "color:a", 0.78, 0.28)
	_slide_x = 140.0
	_anim.tween_property(self, "_slide_x", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_svc.modulate.a = 0.0
	_svc.scale = Vector2.ONE * 0.9
	_svc.pivot_offset = _svc.size * 0.5
	_anim.tween_property(_svc, "modulate:a", 1.0, 0.2)
	_anim.tween_property(_svc, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_title.modulate.a = 0.0
	_anim.tween_property(_title, "modulate:a", 1.0, 0.3)
	_bv = -2.4


func close() -> void:
	if not _open or _closing:
		return
	_closing = true
	if _anim:
		_anim.kill()
	_anim = create_tween()
	# anticipation: a small swell, then everything shrinks away
	_anim.tween_property(self, "_slide_x", -18.0, 0.07).set_ease(Tween.EASE_OUT)
	_anim.tween_property(self, "_slide_x", 200.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_anim.parallel().tween_property(_veil, "color:a", 0.0, 0.25)
	_anim.parallel().tween_property(_svc, "modulate:a", 0.0, 0.2)
	_anim.parallel().tween_property(_title, "modulate:a", 0.0, 0.2)
	_anim.tween_callback(_finish)


func _finish() -> void:
	_hide_hud(false)
	_open = false
	_closing = false
	visible = false
	TimeFlow.release(REASON)
	closed.emit()


## Accept: the real robot wears the hovered option (the screen stays open) and the look is saved.
func equip() -> void:
	var c := _cats[_cat]
	var id: Variant = _picked(c)
	if not is_unlocked(c, id):
		UiSfx.play(&"locked")
		return
	var m := robot.model()
	if not (c in BODY) and id != null and m != null and m.accessory.get(c) == id:
		id = null  # accept on what is already worn takes it off; the cursor stays, only the check moves to "Nenhum"
	if c in BODY:
		if m != null:
			m.set_body.callv(_body_of_sel())
	elif m != null:
		m.set_accessory(c, id)
		if id != null:
			RobotLook.apply_xf(m, c, id)
	RobotLook.save(robot)
	_bv = -3.6
	_rebuild()


## Leaving a tab: its hover preview goes back to what is worn.
func _revert(cat: StringName) -> void:
	_sel[cat] = _worn_index(cat)
	_c2sel = _c2_worn()
	_gmode = -1
	_apply_preview(cat, false)


## The HUD (its cards and hint pills) hides while this screen is up: two pill bars on top of each other
## read as a bug.
func _hide_hud(hide: bool) -> void:
	var hud := get_parent()
	if hud != null and "visible" in hud:
		hud.set("visible", not hide)


# ----------------------------------------------------------------------------------------------
# Input

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_last_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_last_pad = false
	if not _open:
		if event.is_action_pressed(GameInput.CUSTOMIZE) and can_open():
			open()
			get_viewport().set_input_as_handled()  # at the base this is not a scan
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:  # drag to turn (keyboard)
		_rot += event.relative * 0.012
	# open: nothing reaches the game or the pause menu
	if not _closing:
		if (event.is_action_pressed(GameInput.MENU_ACCEPT) or event.is_action_pressed(GameInput.ACTION)) and not _edit:
			_accept()
		elif _gmode >= 0 and (event.is_action_pressed(GameInput.MENU_BACK) or event.is_action_pressed(GameInput.PAUSE)):
			_grid_close()
		elif _edit:
			if event.is_action_pressed(GameInput.MENU_BACK) or event.is_action_pressed(GameInput.PAUSE) \
					or event.is_action_pressed(GameInput.CUSTOMIZE):
				_exit_edit()
			elif event.is_action_pressed(GameInput.CUSTOM_RESET):
				_xf_set({})
			elif event.is_action_pressed(GameInput.TAB_PREV):
				_exit_edit()
				_tab(-1)
			elif event.is_action_pressed(GameInput.TAB_NEXT):
				_exit_edit()
				_tab(1)
		elif event.is_action_pressed(GameInput.CUSTOM_RESET):
			if _cats[_cat] == &"antena":
				_cycle_antenna()
		elif event.is_action_pressed(GameInput.CUSTOMIZE):
			if _can_edit():
				_tri_t = 0.0  # tap = edit (on release), hold = reset the item
				_tri_fired = false
		elif event.is_action_released(GameInput.CUSTOMIZE):
			if _tri_t >= 0.0 and not _tri_fired and _can_edit():
				_enter_edit()
			_tri_t = -1.0
		elif event.is_action_pressed(GameInput.TAB_PREV):
			_tab(-1)
		elif event.is_action_pressed(GameInput.TAB_NEXT):
			_tab(1)
		elif event.is_action_pressed(GameInput.MENU_BACK) or event.is_action_pressed(GameInput.PAUSE):
			close()
	get_viewport().set_input_as_handled()


## Navigation is polled (press + hold to repeat), like the pause menu: a drifting stick never scrolls.
func _poll(delta: float) -> void:
	var d := Vector2i(int(Input.is_action_pressed(GameInput.MENU_RIGHT)) - int(Input.is_action_pressed(GameInput.MENU_LEFT)),
		int(Input.is_action_pressed(GameInput.MENU_DOWN)) - int(Input.is_action_pressed(GameInput.MENU_UP)))
	if d.x != 0:
		d.y = 0  # one axis at a time
	if d == Vector2i.ZERO:
		_held = d
		return
	if d != _held:
		_held = d
		_repeat_t = (0.28 if d.x != 0 else REPEAT_FIRST) if _edit else REPEAT_FIRST
		_step(d)
	else:
		_repeat_t -= delta
		if _repeat_t <= 0.0:
			_repeat_t = (0.045 if d.x != 0 else REPEAT_EVERY) if _edit else REPEAT_EVERY
			_step(d)


func _step(d: Vector2i) -> void:
	if _edit:
		_edit_step(d)
		return
	if _gmode >= 0:
		_grid_step(d)
		return
	var c := _cats[_cat]
	if c == &"cor":
		if d.x != 0:
			_tab(d.x)
		else:
			_crow = clampi(_crow + d.y, 0, 1)
			_rebuild()
		return
	if d.x != 0:
		_tab(d.x)
	elif d.y != 0:
		_sel[c] = posmod(_sel.get(c, 0) + d.y, _options(c).size())
		_apply_preview(c)
		_rebuild()


## The two hold gestures, with a fill indicator above the hint bar.
func _holds(delta: float) -> void:
	var p := 0.0
	var text := ""
	if _tri_t >= 0.0 and not _tri_fired and not _edit:
		_tri_t += delta
		if _tri_t >= HOLD_TRI:
			_tri_fired = true
			_xf_set({})
			RobotLook.save(robot)
			_bv = -3.0
		elif _tri_t > 0.2:
			p = _tri_t / HOLD_TRI
			text = "Zerando posição, giro e escala…"
	var down := Input.is_action_pressed(GameInput.LOOK_RESET)
	for pad in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_STICK) and Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_STICK):
			down = true
	if down and not _look_fired and not _edit:
		_look_t += delta
		if _look_t >= HOLD_LOOK:
			_look_fired = true
			reset_look()
		elif _look_t > 0.2:
			p = _look_t / HOLD_LOOK
			text = "Limpando o visual…"
	elif not down:
		_look_t = 0.0
		_look_fired = false
	_hold_p = lerpf(_hold_p, p, 1.0 - exp(-18.0 * delta)) if p > 0.0 else 0.0
	_hold_ui.show_progress(text, _hold_p)


## Back to the default look: no accessories, default colour / finish / pattern, no fine tunes. Saved.
func reset_look() -> void:
	var m := robot.model()
	if m == null:
		return
	for slot: StringName in RobotModel.ACCESSORIES:
		m.set_accessory(slot, null)
	m.set_accessory_mount(&"antena", &"center")
	m.set_meta(&"antena_variant", &"center")
	RobotLook.xf.clear()
	m.set_body(DEFAULT_BODY["color"], DEFAULT_BODY["finish"], DEFAULT_BODY["pattern"])
	m.set_body_color2(null)
	RobotLook.save(robot)
	var r := _rot
	var settle := _settle
	var cat := _cat
	_setup_preview()
	_rot = r
	_settle = settle
	_cat = cat
	_bv = -4.0
	_rebuild()


func _tab(dir: int) -> void:
	_revert(_cats[_cat])
	_gmode = -1
	_cat = posmod(_cat + dir, _cats.size())
	_bv = -1.4
	_rebuild(true)


# ----------------------------------------------------------------------------------------------
# Frame

func _process(delta: float) -> void:
	if not _open:
		return
	if not _closing:
		_poll(delta)
	_update_glyphs()
	_holds(delta)
	# rotate: right stick (yaw + a bit of pitch) and the triggers; a spring toward a velocity target,
	# so it builds up and eases out; the idle turntable only runs without input
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() < 0.25:
		stick = Vector2.ZERO
	var trig := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	if absf(trig) < 0.1:
		trig = 0.0
	var k := 1.0 - exp(-9.0 * delta)
	if stick != Vector2.ZERO or trig != 0.0:
		_idle = 0.0
		_settle = false
		_rot_v = _rot_v.lerp(Vector2((stick.x + trig) * 3.4, stick.y * 2.2), k)
	else:
		_idle += delta
		_rot_v = _rot_v.lerp(Vector2.ZERO, 1.0 - exp(-5.0 * delta))
		if _settle:
			_rot = _rot.lerp(Vector2.ZERO, 1.0 - exp(-4.0 * delta))
	_rot += _rot_v * delta
	_rot.y = clampf(_rot.y, -PITCH_MAX, PITCH_MAX)
	_pitch.rotation.x = _rot.y
	_turn.rotation.y = YAW0 + _spin + _rot.x
	# the squash spring of the preview robot
	_bv += (-190.0 * _bx - 9.0 * _bv) * delta
	_bx += _bv * delta * 0.1
	if _model != null:
		_model.pose(Vector2.ZERO, 1.0 + clampf(_bx, -0.3, 0.3), delta)


# ----------------------------------------------------------------------------------------------
# The side card

func _rebuild(pop_tabs := false) -> void:
	_hints.edit = _edit
	_hints.can_edit = not _edit and _can_edit()
	_hints.antenna = not _edit and _cats[_cat] == &"antena"
	_hints.colormode = 0 if _edit or _cats[_cat] != &"cor" else (2 if _gmode >= 0 else 1)
	for c in _tabs.get_children():
		c.queue_free()
	var t0 := clampi(_cat - TAB_WIN / 2, 0, maxi(_cats.size() - TAB_WIN, 0))
	for i in range(t0, mini(t0 + TAB_WIN, _cats.size())):
		var on := i == _cat
		var pill := DSMolds.tab_pill(TITLES.get(_cats[i], RobotModel.SLOT_NAMES.get(_cats[i], str(_cats[i]).capitalize())), on)
		_tabs.add_child(pill)
		if on and pop_tabs:
			pill.pivot_offset = pill.size * 0.5
			pill.scale = Vector2.ONE * 0.8
			pill.create_tween().tween_property(pill, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for c in _list.get_children():
		c.queue_free()
	var cat := _cats[_cat]
	if _edit:
		_build_edit_panel(cat)
		return
	if cat == &"cor":
		_build_color_panel()
		return
	var opts := _options(cat)
	var sel: int = _sel.get(cat, 0)
	var first := clampi(sel - ROWS / 2, 0, maxi(opts.size() - ROWS, 0))
	var worn: Variant = _current(cat)
	for i in range(first, mini(first + ROWS, opts.size())):
		_list.add_child(_row(cat, opts[i], i == sel, opts[i] == worn))
	_list.add_child(_scroll_hint(first, first + ROWS < opts.size(), opts.size()))


func _row(cat: StringName, id: Variant, selected: bool, worn: bool) -> Control:
	return DSMolds.list_row(_name_of(id), {"selected": selected, "worn": worn,
		"swatch": _color_of(id) if cat == &"cor" else null, "badge": _is_special(cat, id),
		"suffix": _variant_name(_worn_mount()) if (cat == &"antena" and id != null) else "",
		"locked": not is_unlocked(cat, id)})


# ----------------------------------------------------------------------------------------------
# Cor tab: two rows (Cor 1, Cor 2) with a swatch; accept opens a grid of colour squares

func _palette() -> Array:
	return RobotModel.body_options()["colors"]


func _c2_value(i: int) -> Variant:
	return null if i <= 0 else (_palette()[i - 1]["color"] as Color)


## The palette index (+1) of the Cor 2 the real robot wears, 0 = follows Cor 1.
func _c2_worn() -> int:
	var m := robot.model()
	var c2: Variant = m.body.get("color2") if m else null
	if not (c2 is Color):
		return 0
	var p := _palette()
	for i in p.size():
		if (p[i]["color"] as Color).is_equal_approx(c2):
			return i + 1
	return 0


func _worn_cor1() -> Color:
	var m := robot.model()
	return m.body["color"] if m else Color.WHITE


func _build_color_panel() -> void:
	if _gmode >= 0:
		_build_color_grid()
		return
	var m := robot.model()
	var c2: Variant = m.body.get("color2") if m else null
	var w2 := _c2_worn()
	_list.add_child(DSMolds.value_row("Cor 1", _name_of(_current(&"cor")), _worn_cor1(), _crow == 0))
	_list.add_child(DSMolds.value_row("Cor 2", _name_of(_palette()[w2 - 1]["id"]) if w2 > 0 else "Igual à Cor 1",
		c2 if c2 is Color else _worn_cor1(), _crow == 1))


func _build_color_grid() -> void:
	var p := _palette()
	var n := p.size() + (1 if _gmode == 1 else 0)
	var worn_i: int = _c2_worn() if _gmode == 1 else _worn_index(&"cor")
	_list.add_child(HudStyle.title("Cor %d" % (_gmode + 1), 26, HudStyle.INK))
	var cols: Array = []
	for e in p:
		cols.append(e["color"])
	_list.add_child(DSMolds.swatch_grid(cols, _gcell, worn_i, GRID_COLS, _worn_cor1() if _gmode == 1 else null))
	var nm: String
	if _gmode == 1 and _gcell == 0:
		nm = "Igual à Cor 1"
	else:
		nm = _name_of(p[_gcell - (1 if _gmode == 1 else 0)]["id"])
	var l := HudStyle.body(nm, 22, HudStyle.INK_SOFT, 700)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_list.add_child(l)


## Accept: on the Cor tab it opens the grid of the selected row; everywhere else it equips.
func _accept() -> void:
	if _cats[_cat] != &"cor":
		equip()
	elif _gmode < 0:
		_gmode = _crow
		_gcell = _worn_index(&"cor") if _gmode == 0 else _c2_worn()
		_bv = -2.0
		_rebuild()
	else:
		_grid_equip()


func _grid_step(d: Vector2i) -> void:
	var n := _palette().size() + (1 if _gmode == 1 else 0)
	var i := clampi(_gcell + d.x + d.y * GRID_COLS, 0, n - 1)
	if d.y != 0 and i == _gcell:
		i = clampi(_gcell + d.y * GRID_COLS, 0, n - 1)  # stay inside the last row
	_gcell = i
	if _gmode == 0:
		_sel[&"cor"] = _gcell
		_apply_preview(&"cor", false)
	else:
		_c2sel = _gcell
		_model.set_body_color2(_c2_value(_c2sel))
	_bv = -1.4
	_rebuild()


func _grid_equip() -> void:
	var m := robot.model()
	if m != null:
		if _gmode == 0:
			m.set_body.callv(_body_of_sel())
		else:
			m.set_body_color2(_c2_value(_c2sel))
	RobotLook.save(robot)
	_bv = -3.6
	_rebuild()


func _grid_close() -> void:
	var g := _gmode
	_revert(&"cor")  # a hover that was not confirmed goes back to what is worn
	_crow = g
	_bv = -1.4
	_rebuild()


func _scroll_hint(first: int, more_below: bool, total: int) -> Control:
	var l := HudStyle.body("%s%d opções%s" % ["▲ " if first > 0 else "", total, " ▼" if more_below else ""], 18, HudStyle.INK_SOFT, 600)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _body_key(cat: StringName) -> String:
	return {&"cor": "colors", &"acabamento": "finishes", &"estampa": "patterns"}[cat]


func _color_of(id: Variant) -> Color:
	for e in RobotModel.body_options()["colors"]:
		if e["id"] == id:
			return e["color"]
	return Color.WHITE


## [color, finish, pattern] from the three hovered picks (the tabs not being browsed hold what is worn).
func _body_of_sel() -> Array:
	return [_color_of(_picked(&"cor")), _picked(&"acabamento"), _picked(&"estampa")]


func _mount_name(id: StringName) -> String:
	for m in RobotModel.mounts(&"antena"):
		if m["id"] == id:
			return m["name"]
	return str(id)


func _glyph() -> TextureRect:
	var g := TextureRect.new()
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	g.custom_minimum_size = Vector2(30, 30)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


## L1 / R1 (Q / E on the keyboard), in the hint bar's glyph set for the device in use.
func _update_glyphs() -> void:
	if _hints.device == _glyph_dev:
		return
	_glyph_dev = _hints.device
	var names: Array = [["keyboard_q", "keyboard_e"], ["xbox_lb", "xbox_rb"], ["playstation_trigger_l1", "playstation_trigger_r1"]][_glyph_dev]
	_gl.texture = load(HintBar.ICON_PATH % names[0])
	_gr.texture = load(HintBar.ICON_PATH % names[1])


## The prompt glyphs are drawn for the dark hint pill: they sit on a small dark chip here.
func _chip(g: TextureRect) -> Control:
	var p := HudStyle.panel(HudStyle.box(Color(HudStyle.NIGHT, 0.85), 999, 7, 5))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(g)
	return p


# ----------------------------------------------------------------------------------------------
# Fine-tune mode (offset on the robot's top, yaw, scale), per accessory id, saved and applied in game

func _can_edit() -> bool:
	var c := _cats[_cat]
	return not (c in BODY) and _picked(c) != null


func _enter_edit() -> void:
	var c := _cats[_cat]
	if _worn_index(c) != _sel.get(c, 0):  # adjusting something not worn: wear it first
		equip()
	_edit = true
	_erow = 0
	_held = Vector2i.ZERO
	_bv = -2.0
	_rebuild()


func _exit_edit() -> void:
	_edit = false
	_held = Vector2i.ZERO
	RobotLook.save(robot)
	_bv = -1.6
	_rebuild()


func _xf_now() -> Dictionary:
	return RobotLook.get_xf(_picked(_cats[_cat]))


## Applies a transform to the hovered accessory on the preview (and on the real robot when it wears it).
func _xf_set(t: Dictionary) -> void:
	var c := _cats[_cat]
	var id: StringName = _picked(c)
	var d: Dictionary = RobotLook.DEFAULT_XF.duplicate()
	d.merge(t, true)
	t = d
	var v := Vector2(t["x"], t["y"])
	if v.length() > RobotLook.OFFSET_MAX:  # stays on the robot's top
		v = v.normalized() * RobotLook.OFFSET_MAX
	t["x"] = v.x
	t["y"] = v.y
	t["scale"] = clampf(t["scale"], RobotLook.SCALE_MIN, RobotLook.SCALE_MAX)
	t["yaw"] = wrapf(t["yaw"], -180.0, 180.0)
	t["sw"] = clampf(t["sw"], RobotLook.STRETCH_MIN, RobotLook.STRETCH_MAX)
	t["sh"] = clampf(t["sh"], RobotLook.STRETCH_MIN, RobotLook.STRETCH_MAX)
	t["sd"] = clampf(t["sd"], RobotLook.STRETCH_MIN, RobotLook.STRETCH_MAX)
	t["z"] = clampf(t["z"], RobotLook.LIFT_MIN, RobotLook.LIFT_MAX)
	RobotLook.set_xf(id, t)
	RobotLook.apply_xf(_model, c, id)
	if robot.model() != null and _current(c) == id:
		RobotLook.apply_xf(robot.model(), c, id)
	_bv = -0.9
	_rebuild()


const EDIT_ROWS := ["Posição X", "Posição Y", "Posição Z", "Giro", "Escala", "Largura", "Altura", "Profundidade"]


## Up / down pick the value row, left / right lower / raise it.
func _edit_step(d: Vector2i) -> void:
	if d.y != 0:
		_erow = clampi(_erow + d.y, 0, EDIT_ROWS.size() - 1)
		_rebuild()
		return
	var t := _xf_now().duplicate()
	match _erow:
		0: t["x"] += d.x * XF_STEP
		1: t["y"] += d.x * XF_STEP
		2: t["z"] += d.x * XF_STEP
		3: t["yaw"] += d.x * YAW_STEP
		4: t["scale"] += d.x * SCALE_STEP
		5: t["sw"] += d.x * SCALE_STEP
		6: t["sh"] += d.x * SCALE_STEP
		7: t["sd"] += d.x * SCALE_STEP
	_xf_set(t)


func _build_edit_panel(cat: StringName) -> void:
	var t := _xf_now()
	_list.add_child(HudStyle.title("Ajustar · " + _name_of(_picked(cat)), 26, HudStyle.INK))
	var vals := ["%+.1f cm" % (t["x"] * 100.0), "%+.1f cm" % (t["y"] * 100.0), "%+.1f cm" % (t["z"] * 100.0),
		"%+d°" % roundi(t["yaw"]), "%.2f×" % t["scale"], "%.2f×" % t["sw"], "%.2f×" % t["sh"], "%.2f×" % t["sd"]]
	for i in EDIT_ROWS.size():
		_list.add_child(DSMolds.param_row(EDIT_ROWS[i], vals[i], i == _erow))


## Square on the Antena tab: the worn antenna cycles Centro -> Esquerda -> Direita -> Duas, instantly, on the
## real robot and the preview (saved), with a little bounce.
func _cycle_antenna() -> void:
	var m := robot.model()
	if m == null or m.accessory.get(&"antena") == null:
		_bv = -1.0
		return
	_mount = ANT_VARIANTS[posmod(ANT_VARIANTS.find(_worn_mount()) + 1, ANT_VARIANTS.size())]
	RobotLook.set_antenna(m, _mount)
	RobotLook.set_antenna(_model, _mount)
	RobotLook.save(robot)
	_bv = -3.0
	_rebuild()


## The hovered finish uses its own shader (Vidro, Neon...) and ignores the pattern: the Estampa tab dims.
func _finish_special() -> bool:
	var fid: Variant = _picked(&"acabamento")
	for e in RobotModel.body_options()["finishes"]:
		if e["id"] == fid:
			return bool(e.get("special", false))
	return false


func _is_special(cat: StringName, id: Variant) -> bool:
	if cat != &"acabamento" and cat != &"estampa":
		return false
	for e in RobotModel.body_options()["finishes" if cat == &"acabamento" else "patterns"]:
		if e["id"] == id:
			return bool(e.get("special", false))
	return false
