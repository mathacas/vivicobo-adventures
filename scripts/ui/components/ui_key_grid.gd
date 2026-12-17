@tool
class_name UIKeyGrid
extends VBoxContainer
## Base of the on-screen keyboards (planos/ui-navegacao.md, 4): a grid of keys built from a
## UIKeyLayout (data), with an optional display on top. Keys = skin buttons KEY x KEY (Tiny5 8),
## with hover, pressed, focus (the menu's UIFocusCursor) and disabled.
##   Mouse: click the keys.  Physical keyboard: types straight in (digits, letters, Backspace,
##   Enter = confirm, Esc = cancel) while a key has the focus or `capture_keys` is on.
##   Gamepad: the d-pad moves between keys (neighbors set by row and column, so keys of
##   different widths don't confuse it), A presses, X erases, Y space, Start confirms, B cancels.
## `target` (a LineEdit / UITextField): types straight into it; without one, the grid shows its
## own display. `secret` shows • (password, PIN). Subclasses: UIKeypad, UIKeyboard.

signal key_typed(text: String)
signal backspaced
signal submitted(text: String)
signal canceled

## Side of a 1-column key (base px).
const KEY := 14
## Between keys.
const GAP := UIPalette.SPACE_M
## Shown instead of each character when `secret`.
const SECRET_CHAR := "•"

## The keys (pages of rows). Setting it rebuilds the grid.
@export var layout: UIKeyLayout:
	set(value):
		layout = value
		_page = layout.names()[0] if layout and not layout.names().is_empty() else ""
		_rebuild()
## The typed text (also the target's, with a target).
@export var text := "":
	set(value):
		text = value
		_sync_display()
## Most characters (0 = no limit).
@export var max_length := 0
## Shows • instead of the characters (PIN, password).
@export var secret := false:
	set(value):
		secret = value
		_sync_display()
## Types into this field instead of the grid's own display.
@export var target: LineEdit:
	set(value):
		target = value
		if target:
			text = target.text
		_sync_display()
## Physical keys type even when no key has the focus (a keyboard that is the whole screen).
@export var capture_keys := false

var display: UITextField
var _rows_box: VBoxContainer
var _keys: Array[Button] = []
var _page := ""


func _init() -> void:
	add_theme_constant_override(&"separation", UIPalette.SPACE_L)
	display = UITextField.new()
	display.editable = true
	display.focus_mode = Control.FOCUS_NONE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.set_meta(&"nav_skip", true)  # Shows the text; the keys are the stops.
	add_child(display, false, Node.INTERNAL_MODE_FRONT)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override(&"separation", GAP)
	add_child(_rows_box, false, Node.INTERNAL_MODE_FRONT)


func _ready() -> void:
	_rebuild()


## The keys on screen (current page).
func keys() -> Array[Button]:
	return _keys


## The key that types / does `what` ("a", "{bs}", "{ok}"...), null = none on this page.
func key_for(what: String) -> Button:
	for k in _keys:
		var spec: Dictionary = k.get_meta(&"key")
		if (spec.kind == "char" and spec.text == what) or ("{%s}" % spec.kind) == what:
			return k
	return null


## Page shown now.
func page() -> String:
	return _page


func set_page(name: String) -> void:
	if layout and name in layout.names() and name != _page:
		var had_focus := _has_key_focus()
		_page = name
		_rebuild()
		if had_focus and not _keys.is_empty():
			_first_key().grab_focus.call_deferred()


## Next / previous page (L1 / R1 on a UIKeyboard).
func turn_page(dir: int) -> void:
	if layout == null:
		return
	var n := layout.names()
	if n.size() > 1:
		set_page(n[posmod(n.find(_page) + dir, n.size())])


## Types `s` (respects max_length). `transform` off = as it is (a physical key: its own Shift).
func type_text(s: String, transform := true) -> void:
	if s.is_empty():
		return
	if max_length > 0 and text.length() + s.length() > max_length:
		return
	text += _transform(s) if transform else s
	key_typed.emit(s)
	_push_target()


func backspace() -> void:
	if text.is_empty():
		return
	text = text.left(text.length() - 1)
	backspaced.emit()
	_push_target()


func submit() -> void:
	submitted.emit(text)


func cancel() -> void:
	canceled.emit()


## What a typed character becomes (UIKeyboard: Shift makes it a capital).
func _transform(s: String) -> String:
	return s


## The label of a key (UIKeyboard: capitals while Shift is on).
func _key_label(spec: Dictionary) -> String:
	match spec.kind:
		"bs", "ok", "space", "shift":
			return ""  # Icon keys (_key_icon).
		"page":
			# Accented capitals don't fit a 14 px key (the accent touches the top): the accents page
			# key shows "Ç" (a capital with its mark below: centered like the other keys).
			return "Ç" if spec.page == "ÁÃ" else spec.page
	return spec.text


## The icon of a special key (UIIcon index, -1 = text): erase, confirm, space, Shift.
func _key_icon(spec: Dictionary) -> int:
	return {"bs": UIIcon.Icon.BACKSPACE, "ok": UIIcon.Icon.CHECK, "space": UIIcon.Icon.SPACE,
			"shift": UIIcon.Icon.SHIFT}.get(spec.kind, -1)


## Puts the icon on a key: 7x7 (the CHECK exists only as the 5x5 mini).
func _set_key_icon(b: Button, spec: Dictionary) -> void:
	var i := _key_icon(spec)
	if i < 0:
		b.icon = null
		return
	var ic := AtlasTexture.new()
	ic.atlas = load(UIIcon.SHEET)
	ic.region = UIIcon.region(i, false, UIIcon.has_mini()) if i == UIIcon.Icon.CHECK else UIIcon.region(i, UIIcon.has_small())
	b.icon = ic
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER


## A key was pressed (click, A, or its physical key).
func _press(spec: Dictionary) -> void:
	match spec.kind:
		"char":
			type_text(spec.text)
		"bs":
			backspace()
		"ok":
			submit()
		"space":
			type_text(" ")
		"page":
			set_page(spec.page)
		"shift":
			_on_shift()


## UIKeyboard overrides it.
func _on_shift() -> void:
	pass


func _push_target() -> void:
	if target and target.text != text:
		target.text = text
		target.caret_column = text.length()


func _sync_display() -> void:
	if display == null:
		return
	display.visible = target == null
	display.secret = secret
	display.secret_character = SECRET_CHAR
	if display.text != text:
		display.text = text


func _rebuild() -> void:
	if _rows_box == null:
		return
	var had_focus := _has_key_focus()
	for c in _rows_box.get_children():
		_rows_box.remove_child(c)
		c.queue_free()  # A page key may be the one pressing right now.
	_keys.clear()
	if layout == null:
		return
	var rows := layout.rows(_page)
	var grid: Array = []  # per row: [[button, col_start, cols], ...]
	var widest := 0
	for row: Array in rows:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override(&"separation", GAP)
		_rows_box.add_child(hb)
		var col := 0
		var line := []
		for spec: Dictionary in row:
			var w: int = spec.cols * KEY + (spec.cols - 1) * GAP
			if spec.kind == "gap":
				var s := Control.new()
				s.custom_minimum_size = Vector2(w, KEY)
				hb.add_child(s)
			else:
				var b := _make_key(spec, w)
				hb.add_child(b)
				_keys.append(b)
				line.append([b, col, spec.cols])
			col += spec.cols
		widest = maxi(widest, col)
		grid.append(line)
	# Same size on every page: reserve the tallest and widest page (switching never jumps).
	var most_rows := rows.size()
	for p in layout.names():
		var page_rows := layout.rows(p)
		most_rows = maxi(most_rows, page_rows.size())
		for row: Array in page_rows:
			var cols := 0
			for spec: Dictionary in row:
				cols += int(spec.cols)
			widest = maxi(widest, cols)
	_rows_box.custom_minimum_size.y = most_rows * KEY + maxi(most_rows - 1, 0) * GAP
	display.custom_minimum_size.x = widest * KEY + (widest - 1) * GAP
	_link(grid)
	if not Engine.is_editor_hint():
		UIFocusCursor.refresh_top()  # The new keys take focus at once (page switched).
	if had_focus and not _keys.is_empty():
		_first_key().grab_focus.call_deferred()


func _make_key(spec: Dictionary, w: int) -> Button:
	var b := UITextButton.new()
	b.text = _key_label(spec)
	b.set_meta(&"key", spec)
	b.set_meta(&"nav_name", b.text)
	b.custom_minimum_size = Vector2(w, KEY)
	b.clip_text = true  # Never wider than its columns (the grid lines up).
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_set_key_icon(b, spec)
	if _key_icon(spec) >= 0:
		b.set_meta(&"nav_name", {"bs": "Erase", "ok": "OK", "space": "Space", "shift": "Shift"}[spec.kind])
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# Player text (pt-BR).
	b.tooltip_text = {"bs": "Apagar (Backspace, X no controle)", "ok": "Confirmar (Enter, Start no controle)",
			"space": "Espaço (Y no controle)", "shift": "Shift: um toque = próxima maiúscula, dois = trava"}.get(spec.kind, "")
	if spec.kind == "page":
		b.tooltip_text = "Página %s (L1 / R1 no controle)" % spec.page
	b.pressed.connect(func() -> void: _press(spec))
	return b


## Focus neighbors by row and column: up / down go to the key over the same column (the nearest
## one in a shorter row), left / right to the next key of the row.
func _link(grid: Array) -> void:
	for r in grid.size():
		var line: Array = grid[r]
		for i in line.size():
			var b: Button = line[i][0]
			var mid: float = line[i][1] + line[i][2] / 2.0
			if i > 0:
				b.focus_neighbor_left = b.get_path_to(line[i - 1][0])
			if i < line.size() - 1:
				b.focus_neighbor_right = b.get_path_to(line[i + 1][0])
			for pair: Array in [[r - 1, &"focus_neighbor_top"], [r + 1, &"focus_neighbor_bottom"]]:
				if pair[0] < 0 or pair[0] >= grid.size() or (grid[pair[0]] as Array).is_empty():
					continue
				var best: Button = null
				var best_d := INF
				for k: Array in grid[pair[0]]:
					var d := absf(k[1] + k[2] / 2.0 - mid)
					if d < best_d:
						best_d = d
						best = k[0]
				b.set(pair[1], b.get_path_to(best))


func _first_key() -> Button:
	return _keys[0]


func _has_key_focus() -> bool:
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return f is Button and f in _keys


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree() or not (capture_keys or _has_key_focus()):
		return
	var jb := event as InputEventJoypadButton
	if jb and jb.pressed:
		match jb.button_index:
			JOY_BUTTON_X:
				backspace()
			JOY_BUTTON_Y:
				type_text(" ")
			JOY_BUTTON_START:
				submit()
			JOY_BUTTON_B:
				cancel()
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				turn_page(-1 if jb.button_index == JOY_BUTTON_LEFT_SHOULDER else 1)
			_:
				return
		get_viewport().set_input_as_handled()
		return
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	match k.keycode:
		KEY_BACKSPACE:
			backspace()
		KEY_ENTER, KEY_KP_ENTER:
			submit()
		KEY_ESCAPE:
			cancel()
		_:
			if k.unicode < 32 or k.ctrl_pressed or k.alt_pressed:
				return  # Arrows, Space (= press the focused key) and shortcuts go on.
			var ch := String.chr(k.unicode)
			if ch == " " and not _space_types():
				return  # Space = ui_accept: presses the focused key.
			if not _accepts(ch):
				return
			type_text(ch, false)
	get_viewport().set_input_as_handled()


## A physical Space types a space (UIKeyboard) instead of pressing the focused key (keypads).
func _space_types() -> bool:
	return false


## Whether a physical key's character may be typed here (UIKeypad: only what its keys type).
func _accepts(ch: String) -> bool:
	return true
