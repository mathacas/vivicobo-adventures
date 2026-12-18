extends VBoxContainer
## Debug Kit window "Luzes do robô" (catalog id `robot_lights`, data/debug/windows.tres): live tuning of
## RobotLights (visor glow, flashlight, LED skirt) and of the scene's ambient, with the same DS blocks as
## the kit's own windows (UIFxBlock rows, UISlider). The lights are found by group each time the window
## shows, so it works in any level with a robot. Nothing is saved: the human tunes, then the values go
## into RobotLights' defaults.

const SLIDERS := {  # prop: [label, min, max, step, tip]
	&"visor_energy": ["Intensidade", 0.0, 3.0, 0.01, "Quanto o visor ilumina à frente (apaga quando a lanterna liga)"],
	&"visor_range": ["Alcance", 0.1, 3.0, 0.05, "Até onde o visor ilumina (m)"],
	&"visor_angle": ["Abertura", 10.0, 89.0, 1.0, "Meio ângulo do cone do visor (graus)"],
	&"flash_energy": ["Intensidade", 0.0, 16.0, 0.1, "Brilho da lanterna"],
	&"flash_range": ["Alcance", 0.5, 12.0, 0.1, "Até onde a lanterna ilumina (m)"],
	&"flash_angle": ["Abertura", 4.0, 60.0, 0.5, "Meio ângulo do cone da lanterna (graus)"],
	&"flash_softness": ["Foco", 0.0, 1.0, 0.01, "0 borda dura, 1 borda bem suave"],
	&"flash_pitch": ["Inclinação", -10.0, 45.0, 0.5, "Graus apontando para baixo"],
	&"flash_back": ["Recuo", -0.1, 0.4, 0.005, "Puxa a lanterna para trás: a luz começa mais perto do robô (m)"],
	&"flash_height": ["Altura", -0.05, 0.3, 0.005, "Sobe a lanterna acima do visor (m)"],
	&"led_energy": ["Intensidade", 0.0, 4.0, 0.01, "Brilho do anel de LED"],
	&"led_range": ["Raio", 0.1, 3.0, 0.05, "Raio do anel de LED (m)"],
}

const TRACK := 100  ## slider track, DS base px

var blocks: Array[UIFxBlock] = []
var sliders := {}  # prop -> UISlider
var pickers := {}  # prop -> UIColorPicker
var sats := {}  # prop -> UISlider (saturation)
var _hue := {}  # prop -> last hue with colour in it
var _flash_sw: UIToggleSwitch
var _led_sw: UIToggleSwitch
var _amb: UISlider
var bar: UISaveBar
var _syncing := false  # _sync writes the sliders: not an edit


func _init() -> void:
	name = "RobotLights"
	add_theme_constant_override(&"separation", UIPalette.SPACE_XXL)


func _ready() -> void:
	bar = UISaveBar.new()  # top: [Revert] [Save●] (hold), like the kit's own tool windows
	bar.has_default = false
	bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	bar.save_requested.connect(func() -> void:
		_save()
		_syncing = true
		bar.dirty = false
		_syncing = false
		bar.show_result(OK))
	bar.revert_requested.connect(func() -> void:
		var l := _lights()
		if l:
			l.load_tuning()
		_sync()
		bar.dirty = false)
	add_child(bar)
	var visor := _block("Visor")
	_color(visor, &"visor_color", "Luz e tela do visor no escuro")
	for p: StringName in [&"visor_energy", &"visor_range"]:  # the beam just ahead; the flashlight turns it off
		_slider(visor, p)
	var flash := _block("Lanterna")
	_flash_sw = UIToggleSwitch.new()
	_flash_sw.toggled.connect(func(on: bool) -> void:
		var l := _lights()
		if l:
			l.set_flashlight(on))
	flash.add_param("Ligada", _flash_sw, "Liga e desliga a lanterna (R3)")
	_color(flash, &"flash_color", "Cor da lanterna")
	for p: StringName in [&"flash_energy", &"flash_range", &"flash_angle", &"flash_softness", &"flash_pitch", &"flash_back", &"flash_height"]:
		_slider(flash, p)
	var led := _block("LED")
	_led_sw = UIToggleSwitch.new()
	_led_sw.toggled.connect(func(on: bool) -> void:
		var l := _lights()
		if l:
			l.set_led(on))
	led.add_param("Ligado", _led_sw, "Liga e desliga o anel de LED (L3)")
	_color(led, &"led_color", "Cor do anel de LED")
	for p: StringName in [&"led_energy", &"led_range"]:
		_slider(led, p)
	var amb := _block("Ambiente")
	_amb = UIFxBlock.make_slider(0.0, 1.0, 0.005, false)
	_amb.decimals = 3
	_amb.track_width = TRACK
	_wheel_scrolls(_amb)
	_amb.value_changed.connect(func(v: float) -> void:
		var changed := false
		for we: WorldEnvironment in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			if we.environment and absf(we.environment.ambient_light_energy - v) > 1e-6:
				we.environment.ambient_light_energy = v
				changed = true
		if changed:
			_mark())
	amb.add_param("Luz ambiente", _amb, "Quanto o cômodo escuro ainda deixa ver")
	UIFxBlock.align(blocks)
	visibility_changed.connect(_sync)
	_sync()


func _lights() -> RobotLights:
	return get_tree().get_first_node_in_group(RobotLights.GROUP) as RobotLights


## Pull the live values into the controls (the window may open after the robot changed them).
func _sync() -> void:
	if not is_inside_tree():
		return
	_syncing = true
	var l := _lights()
	if l:
		for p: StringName in sliders:
			(sliders[p] as UISlider).value = float(l.get(p))  # same value written back: harmless
		for c: StringName in pickers:
			(pickers[c] as UIColorPicker).color = l.get(c)
			var col: Color = l.get(c)
			if col.s > 0.02:
				_hue[c] = col.h
			if sats.has(c):
				(sats[c] as UISlider).value = col.s
		_flash_sw.set_pressed_no_signal(l.flashlight_on())
		_led_sw.set_pressed_no_signal(l.led_on())
	for we: WorldEnvironment in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		if we.environment:
			_amb.value = we.environment.ambient_light_energy
			break
	_syncing = false


func _block(title: String) -> UIFxBlock:
	var blk := UIFxBlock.new()
	blk.title = title
	blk.has_switch = false
	blk.has_eye = false
	blk.has_mask = false
	blk.params_per_row = 1
	if UISkin.flat and not blocks.is_empty():
		var line := UIDivider.new()
		line.horizontal = true
		line.inset = 0
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(line)
	add_child(blk)
	blocks.append(blk)
	return blk


func _slider(blk: UIFxBlock, prop: StringName) -> void:
	var spec: Array = SLIDERS[prop]
	var s := UIFxBlock.make_slider(spec[1], spec[2], spec[3], false)
	s.decimals = 0 if spec[3] >= 1.0 else 2
	s.track_width = TRACK  # long tracks: easy to drag (human: "o slider não pode ser pequeno")
	_wheel_scrolls(s)
	s.value_changed.connect(func(v: float) -> void:
		var l := _lights()
		if l:
			if absf(float(l.get(prop)) - v) > 1e-6:  # a real edit, not the sync writing the same value
				l.set(prop, v)
				_mark())
	blk.add_param(spec[0], s, spec[4])
	sliders[prop] = s


## Save (hold) writes RobotLights.TUNING: the AI reads what the human tuned there, and the
## values become the defaults next run (no typing them over).
func _save() -> void:
	var l := _lights()
	if l:
		l.save_tuning(_amb.value if _amb else -1.0)


func _mark() -> void:
	if not _syncing and bar:
		bar.dirty = true


const PICK_ZOOM := 2.0  ## the DS picker is drawn for pixel art: twice its size here (human: "minúsculo")


func _color(blk: UIFxBlock, prop: StringName, tip: String) -> void:
	# Inline picker inside this (kit-scaled) panel, zoomed: the compact one opens a separate popup window
	# that the kit frame does not scale, so it came out tiny (human). The "Cor" switch shows / hides it.
	var p := UIColorPicker.new()
	p.compact = false
	p.color_changed.connect(func(c: Color) -> void:
		var l := _lights()
		if l and (l.get(prop) as Color).to_html(false) != c.to_html(false):  # only a real pick (the #hex re-parse is not)
			if c.s > 0.02:
				_hue[prop] = c.h
			if sats.has(prop):
				(sats[prop] as UISlider).value = c.s
			l.set(prop, c)
			_mark())
	var holder := Control.new()  # takes the zoomed size in the column; the picker is scaled inside it
	holder.visible = false
	holder.add_child(p)
	p.scale = Vector2(PICK_ZOOM, PICK_ZOOM)
	p.ready.connect(func() -> void:  # the #hex field: narrow and at the panel's text size, not zoomed (human: "imensa")
		var hex := p.get("_hex") as LineEdit
		if hex:
			hex.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			hex.custom_minimum_size.x = 34.0
			hex.add_theme_font_size_override(&"font_size", maxi(int(hex.get_theme_font_size(&"font_size") / PICK_ZOOM), 5)))
	p.minimum_size_changed.connect(func() -> void:
		holder.custom_minimum_size = p.get_combined_minimum_size() * PICK_ZOOM)
	holder.custom_minimum_size = p.get_combined_minimum_size() * PICK_ZOOM
	var row := HBoxContainer.new()
	var label := Label.new()  # the kit theme's body style, like the UIFxBlock labels
	label.text = "Cor"
	label.theme_type_variation = &"UIBody"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.tooltip_text = tip
	row.add_child(label)
	var sw := UIToggleSwitch.new()
	sw.tooltip_text = tip + " (abre a paleta)"
	sw.toggled.connect(func(on: bool) -> void: holder.visible = on)
	row.add_child(sw)
	blk.add_row(row)
	blk.add_row(holder)
	# saturation of that colour: an easier knob than hunting the palette (human). The hue is kept apart so
	# going to grey and back does not lose it.
	var sat := UIFxBlock.make_slider(0.0, 1.0, 0.01, false)
	sat.decimals = 2
	sat.track_width = TRACK
	_wheel_scrolls(sat)
	sat.value_changed.connect(func(v: float) -> void:
		var l := _lights()
		if l == null:
			return
		var c: Color = l.get(prop)
		if absf(c.s - v) < 0.005:
			return
		var h: float = _hue.get(prop, c.h)
		var nc := Color.from_hsv(h, v, c.v)
		l.set(prop, nc)
		p.color = nc
		_mark())
	blk.add_param("Saturação", sat, "Saturação da cor (0 = branco)")
	sats[prop] = sat
	pickers[prop] = p


## The mouse wheel over a slider scrolls the panel instead of changing the value (human: scrolling the
## list kept nudging values by accident). The gui_input signal comes before the slider's own handler.
func _wheel_scrolls(s: Control) -> void:
	s.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if e.pressed:
				var sc := _scroll()
				if sc:
					sc.scroll_vertical += int(sc.get_v_scroll_bar().page * 0.15) * (1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			s.accept_event())


func _scroll() -> ScrollContainer:
	var n := get_parent()
	while n and not n is ScrollContainer:
		n = n.get_parent()
	return n as ScrollContainer
