@tool
class_name UIFocusCursor
extends Control
## Keyboard / gamepad selection cursor for ONE open menu (its `scope`, default: the parent).
## Navigation model: planos/ui-navegacao.md, 2 (docs/design-system.md, "Navegação por teclado e
## controle"). While `active`:
##   - LIVE list: every DS component inside the scope takes focus (buttons, toggles, check boxes,
##     choice buttons, dropdowns, sliders, steppers, text fields), also the ones that appear,
##     get enabled or are created later (tab switched, group opened). The first one gets it.
##   - Arrows / d-pad / left stick move it (the focus neighbors); `wrap` = past the last goes back
##     to the first (up / down), only on a NEW touch. The cursor is the ONLY owner of the directions
##     while active: it notes keys, d-pad and stick in _input and steps in _process through ONE
##     repeat clock (UINavRepeat: a touch = a step; held: 0.40 s, then 8 per second; same on the
##     three devices). Rules R1 to R6 of "Padrão de controle" (docs/design-system.md).
##   - The scroll follows the focus (UIFocusScroll, S1 to S6): smooth, with a margin; after the
##     mouse wheel moved the page, the first touch takes the first control whole in view.
##   - ui_accept (Enter, Space, gamepad A) confirms; ui_cancel (Esc, B) emits `back`.
##   - EDITING (E1 to E4): the focused control took the directions. VALUE = slider / stepper in a
##     grid after A (left / right = a step, speeding up held; up / down = 10%; A keeps, B undoes);
##     TEXT = a text field typing (Esc / B gives the old text back, Enter keeps); LIST = a dropdown
##     or color picker open (its popup answers). Editing: no direction moves the focus, L1 / R1 do
##     nothing, the first B only leaves the edit; look `focus` + ◀ ▶ (value) and a VEIL over the
##     rest of the menu (`edit_dim`). DIRECT = a slider / stepper in a list (nothing focusable on
##     its sides): left / right change it at once, up / down move on; ◀ ▶ shown; no undo.
##     GRAB = the focused control picked itself up (a UIReorderList item after A): it answers
##     `nav_grabbed() -> bool`, takes every direction in `nav_step(dir)` and B in `nav_cancel()`;
##     its own A (pressed) drops it. Veil on, like the other edits.
##   - L1 / R1 (Q / E) switch the `tabs` (a UIChoiceRow or a TabContainer: its buttons are no
##     stops); the focus lands on the new tab's first control.
##   - The focused control hides or gets disabled: the focus jumps to the nearest one (a value
##     being edited stays as it is).
## Not active = focus off again, so in the game Space only means "interact" (components start
## with focus_mode NONE on purpose). While any cursor is active `active_count` > 0: the game
## reads no input then (the menu pauses or freezes it until the PlayerInput reads this).
## Look: the skin piece `focus` drawn AROUND the focused control (1 px of air), `focus_pressed`
## for a moment on confirm, `focus_edit` while adjusting (until Vivi draws it: `focus_pressed`).
## It slides between controls in whole pixels and only shows while the player uses keys /
## gamepad (it hides on mouse use; the mouse keeps its hover).
## UIModal brings its own: the window of a modal is a scope by itself.

## How a slider / stepper takes left / right (see the class doc).
enum SliderAdjust { AUTO, ALWAYS_PRESS, ALWAYS_DIRECT }
## What the focused control does with the directions now (see the class doc).
enum EditKind { NONE, DIRECT, VALUE, TEXT, LIST, GRAB }

## The menu root. Empty = the parent.
@export var scope: Control
## Focus on and cursor shown. Turn on when the menu opens, off when it closes.
@export var active := false:
	set(value):
		if active == value:
			return
		active = value
		if is_node_ready():
			_apply_active()
## Control focused first (empty = the first focusable one, in tree order).
@export var first_focus: Control
## Sliders / steppers: A to adjust, or left / right directly (AUTO: directly when nothing
## focusable sits on their left or right).
@export var slider_adjust := SliderAdjust.AUTO
## Up past the first / down past the last goes around.
@export var wrap := false
## Tabs switched with L1 / R1 (Q / E): a UIChoiceRow or a TabContainer. Their buttons are no stops.
@export var tabs: Control
## Seconds of the slide from one control to the next (0 = jump).
@export_range(0.0, 0.3, 0.01) var slide_time := 0.06
## Seconds the `focus_pressed` look stays after a confirm.
@export_range(0.0, 0.5, 0.01) var press_time := 0.12
## Editing: the veil over the rest of the menu (SHADOW, black, at this opacity; 0 = no veil).
## Black on purpose: over the INK menu panels a CANVAS veil would brighten them and an INK one
## would not show.
@export_range(0.0, 1.0, 0.05) var edit_dim := EDIT_DIM:
	set(value):
		edit_dim = value
		queue_redraw()
## Editor: draw the cursor around `first_focus` (to see it in place).
@export var preview := false:
	set(value):
		preview = value
		queue_redraw()

## ui_cancel while active (the menu decides: close, go up a level...).
signal back
## The focus moved to `control` (inside the scope).
signal focus_moved(control: Control)
## Adjust mode of a slider / stepper started (true) or ended (false).
signal adjusting_changed(on: bool)
## Editing started / ended on `control` (VALUE, TEXT or LIST; see edit_kind()).
signal editing_changed(on: bool, control: Control)

## Air between the control and the cursor's inner line (art px), + the ring (outline + line).
const AIR := 1
const RING := 2
const GROW := AIR + RING
## How often the live list looks for new / shown / enabled controls (s).
const RESCAN := 0.2
## A menu that did not change (no node added / removed under the scope) looks again only this often
## (shown / enabled controls): a whole page (the Design System, ~300 controls) takes ~3 ms a look.
const RESCAN_IDLE := 1.0
## Up / down while adjusting: this part of the range.
const BIG_STEP := 0.1
## Default veil opacity while editing (`edit_dim`).
const EDIT_DIM := 0.35
## The four directions: action, focus side, vector.
const DIRS := [[&"ui_left", SIDE_LEFT, Vector2i.LEFT], [&"ui_right", SIDE_RIGHT, Vector2i.RIGHT],
		[&"ui_up", SIDE_TOP, Vector2i.UP], [&"ui_down", SIDE_BOTTOM, Vector2i.DOWN]]
## Actions of the tab switch (added at run time when the project has none).
const TAB_PREV := &"ui_tab_prev"
const TAB_NEXT := &"ui_tab_next"

## Keyboard / gamepad was the last input (cursor visible).
static var keyboard_mode := false
## Menus with an active cursor right now (> 0 = the game reads no input).
static var active_count := 0
## Active cursors, newest last: only the newest one (a modal over a menu) reads the keys and shows.
static var _stack: Array = []

var _rect := Rect2()
var _from := Rect2()
var _to := Rect2()
var _t := 1.0
var _target: Control
var _press_left := 0.0
var _granted: Array[Control] = []  # controls this cursor gave focus to (restored when off)
var _scan_left := 0.0
var _scope_changed := true  # a node came in or left under the scope since the last look
var _adjusting := false
var _adjust_from := 0.0
var _counted := false
# Directions (B1): keys / d-pad held (action -> true, newest last) and the left stick's axes, read
# from the events (never from Input: a test can push them); one repeat clock for all.
var _held: Array[StringName] = []
var _axes := {}  # joypad device -> its left stick (the strongest one counts: an idle second pad never cancels a push)
var _stick := Vector2i.ZERO
var _rep := UINavRepeat.new()
var _text_before := ""
var _editing_was := false
var _edit_control: Control
var _clicked := false  # the last press was a mouse button (a clicked field edits at once)
var _gamepad := false  # the last press was on a gamepad (a text field opens the screen keyboard)
var _typing := false  # the focused text field takes the keys (else the arrows move on)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	top_level = true
	z_index = 100
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	if scope == null and get_parent() is Control:
		scope = get_parent()
	if not Engine.is_editor_hint():
		ensure_actions()
		get_viewport().gui_focus_changed.connect(_on_focus_changed)
		get_tree().node_added.connect(_on_tree_changed)
		get_tree().node_removed.connect(_on_tree_changed)
	_apply_active()


func _exit_tree() -> void:
	if _counted:
		active_count -= 1
		_stack.erase(self)
		_counted = false


## L1 / R1 and Q / E for the tab switch, when the project doesn't map them; and gamepad A / B on
## ui_accept / ui_cancel (Godot's defaults have no gamepad button there).
static func ensure_actions() -> void:
	for pair: Array in [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]:
		if not InputMap.has_action(pair[0]):
			continue
		var has_joy := InputMap.action_get_events(pair[0]).any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton)
		if not has_joy:
			var jb := InputEventJoypadButton.new()
			jb.button_index = pair[1]
			InputMap.action_add_event(pair[0], jb)
	for pair: Array in [[TAB_PREV, KEY_Q, JOY_BUTTON_LEFT_SHOULDER], [TAB_NEXT, KEY_E, JOY_BUTTON_RIGHT_SHOULDER]]:
		if InputMap.has_action(pair[0]):
			continue
		InputMap.add_action(pair[0])
		var k := InputEventKey.new()
		k.physical_keycode = pair[1]
		InputMap.action_add_event(pair[0], k)
		var j := InputEventJoypadButton.new()
		j.button_index = pair[2]
		InputMap.action_add_event(pair[0], j)


## Every control in the scope that takes focus while active (visible, enabled, not internal).
func focusables() -> Array[Control]:
	var out: Array[Control] = []
	if scope:
		_collect(scope, out)
	return out


## This cursor is the newest active one (a modal's over the menu's): it reads the keys.
func is_top() -> bool:
	return not _stack.is_empty() and _stack.back() == self


## The control with the cursor (null = none).
func target() -> Control:
	return _target


## A slider / stepper is being adjusted (A pressed on it).
func is_adjusting() -> bool:
	return _adjusting


## What the focused control does with the directions now (EditKind).
func edit_kind() -> EditKind:
	if _target == null or not is_instance_valid(_target):
		return EditKind.NONE
	if _list_open(_target):
		return EditKind.LIST
	if _target.has_method(&"nav_grabbed") and _target.call(&"nav_grabbed"):
		return EditKind.GRAB
	if _target is LineEdit and _typing:
		return EditKind.TEXT
	if _is_adjustable(_target):
		if _adjusting:
			return EditKind.VALUE
		if _direct(_target):
			return EditKind.DIRECT
	return EditKind.NONE


## The focused control captured the directions (VALUE, TEXT or LIST): the veil is on.
func is_editing() -> bool:
	return edit_kind() in [EditKind.VALUE, EditKind.TEXT, EditKind.LIST, EditKind.GRAB]


## A dropdown or a color picker with its list open.
static func _list_open(c: Control) -> bool:
	if c is OptionButton:
		return (c as OptionButton).get_popup().visible
	var n: Node = c
	while n:
		if n is UIColorPicker:
			var p: Variant = n.get(&"_popup")
			return p is Window and (p as Window).visible
		n = n.get_parent()
	return false


## The cursor's ART rect on screen (canvas coords; empty = hidden).
func cursor_rect() -> Rect2:
	return _rect if visible and _target else Rect2()


func _collect(n: Node, out: Array[Control]) -> void:
	for c in n.get_children(true):  # Internal too: blocks build their buttons as internal parts.
		if c is Window:
			continue  # A popup (a color picker's, a dropdown's list) is another menu with its own keys.
		if c is Control and not (c as Control).visible:
			continue
		if c == tabs or c == self:
			continue  # Tabs: L1 / R1, no stops.
		if _can_focus(c):
			out.append(c)
		if c is UISlider or c is UIStepper:
			continue  # ONE stop: its field and − + are no stops.
		_collect(c, out)


## A clicked text area (TextEdit, editable) keeps the focus: it is not a stop of the cursor (arrows
## move its caret, not the cursor), but the cursor never takes the focus away from it.
static func holds_focus(c: Node) -> bool:
	return c is TextEdit and (c as TextEdit).editable


static func _can_focus(c: Node) -> bool:
	if c.has_meta(&"nav_skip"):
		return false  # Shows something (a keyboard's display); not a stop.
	if c is UIStepButtons:
		return false
	if c is BaseButton:
		return not (c as BaseButton).disabled
	if c is UISlider:
		return (c as UISlider).editable
	if c is UIStepper:
		return (c as UIStepper).editable
	if c is UITextField:
		return (c as LineEdit).editable
	return false


## Slider / stepper: the controls the adjust mode works on.
static func _is_adjustable(c: Control) -> bool:
	return c is UISlider or c is UIStepper


func _apply_active() -> void:
	if Engine.is_editor_hint():
		return
	if active != _counted:
		active_count += 1 if active else -1
		if active:
			_stack.append(self)
		else:
			_stack.erase(self)
		_counted = active
	_set_adjusting(false)
	if active:
		_grant()
		var first := first_focus if first_focus and _can_focus(first_focus) else null
		if first == null:
			var all := focusables()
			first = all[0] if not all.is_empty() else null
		if first:
			first.grab_focus.call_deferred()
	else:
		for c in _granted:
			if is_instance_valid(c) and c.has_meta(&"focus_mode_before"):
				c.focus_mode = c.get_meta(&"focus_mode_before")
				c.remove_meta(&"focus_mode_before")
		_granted.clear()
		var owner_now := get_viewport().gui_get_focus_owner()
		if owner_now and scope and scope.is_ancestor_of(owner_now):
			owner_now.release_focus()
		_target = null
	set_process(active)
	queue_redraw()


## refresh() on the newest active cursor (a component that rebuilt its parts, e.g. a keyboard page).
static func refresh_top() -> void:
	if not _stack.is_empty() and is_instance_valid(_stack.back()):
		(_stack.back() as UIFocusCursor).refresh()


## Gives focus NOW to what just appeared in the menu (the live list also does it by itself every
## RESCAN seconds): call it after showing a page from code when the focus must go there at once.
func refresh() -> void:
	if active:
		_grant()


## Live list: focus on for every focusable not granted yet (new, shown, enabled).
func _grant() -> void:
	for c in focusables():
		if not c.has_meta(&"focus_mode_before"):
			c.set_meta(&"focus_mode_before", c.focus_mode)
			_granted.append(c)
		c.focus_mode = Control.FOCUS_ALL
	_granted.assign(_granted.filter(func(c: Variant) -> bool: return is_instance_valid(c)))


func _on_tree_changed(n: Node) -> void:
	if not _scope_changed and scope and scope.is_ancestor_of(n):
		_scope_changed = true
		_scan_left = minf(_scan_left, RESCAN)


func _on_focus_changed(c: Control) -> void:
	if not active or scope == null or not is_top():
		return
	if not (scope == c or scope.is_ancestor_of(c)):
		_target = null  # Focus left the menu.
		queue_redraw()
		return
	if c != _target:
		_set_adjusting(false)
	# A field reached by keys / gamepad is a stop: typing starts with A or a typed key; a clicked
	# one types at once.
	_typing = c is LineEdit and _clicked
	if _typing:
		_text_before = (c as LineEdit).text
	if keyboard_mode:
		UIFocusScroll.follow(c)  # S1 to S5: the page follows, smooth, with a margin.
	var jump := _target == null
	_target = c
	_to = _rect_of(c)
	_from = _to if jump or slide_time <= 0.0 else _rect
	_t = 0.0 if not jump and slide_time > 0.0 else 1.0
	focus_moved.emit(c)


func _rect_of(c: Control) -> Rect2:
	# A control may say where its ring goes (UIToggleSwitch: its track, not its wider box).
	var r: Rect2 = c.call(&"focus_rect") if c.has_method(&"focus_rect") else c.get_global_rect()
	return Rect2(r.position.round(), r.size.round()).grow(GROW)


func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		_clicked = event is InputEventMouseButton
		_gamepad = event is InputEventJoypadButton
	if event is InputEventKey or event is InputEventJoypadButton:
		if event.is_pressed():
			keyboard_mode = true
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > UINavRepeat.ENGAGE:
			keyboard_mode = true
	elif event is InputEventMouseButton or (event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 0.0):
		keyboard_mode = false
	if not active or Engine.is_editor_hint() or _target == null or not is_top() or holds_focus(_target):
		_forget_directions()
		return
	var kind := edit_kind()
	if kind == EditKind.LIST:
		_forget_directions()
		return  # The open list (Godot's popup) answers: ▲ ▼ choose, A picks, B closes.
	if _target is LineEdit and _field_move(event):
		get_viewport().set_input_as_handled()
		return
	if kind == EditKind.GRAB and event.is_action_pressed(&"ui_cancel"):
		_target.call(&"nav_cancel")  # B puts the picked item back (E2: no "back" now).
		get_viewport().set_input_as_handled()
		return
	if kind != EditKind.TEXT and _note_direction(event):
		get_viewport().set_input_as_handled()
		_touch()
		return
	if _is_adjustable(_target) and _adjust_input(event):
		get_viewport().set_input_as_handled()
		return
	if tabs and (event.is_action_pressed(TAB_PREV) or event.is_action_pressed(TAB_NEXT)):
		if not is_editing():  # E1: editing, L1 / R1 (Q / E) do nothing.
			_switch_tab(-1 if event.is_action(TAB_PREV) else 1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_accept"):
		_press_left = press_time
		queue_redraw()
	elif event.is_action_pressed(&"ui_cancel"):
		back.emit()


## Notes a direction key / d-pad button going down or up (the OS echo is ignored: the repeat is
## UINavRepeat's) or the left stick's axes. True = it was a direction (consumed).
func _note_direction(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if m.axis != JOY_AXIS_LEFT_X and m.axis != JOY_AXIS_LEFT_Y:
			return false
		var a: Vector2 = _axes.get(m.device, Vector2.ZERO)
		if m.axis == JOY_AXIS_LEFT_X:
			a.x = m.axis_value
		else:
			a.y = m.axis_value
		_axes[m.device] = a
		return true
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	for d: Array in DIRS:
		if event.is_action(d[0], true):
			if event.is_echo():
				return true
			_held.erase(d[0])
			if event.is_pressed():
				_held.append(d[0])
			return true
	return false


func _forget_directions() -> void:
	_held.clear()
	_axes.clear()
	_stick = Vector2i.ZERO
	_rep.advance(Vector2i.ZERO, 0.0)


## A new direction held (a key or button down, the stick crossing ENGAGE): its first step NOW, in
## the event (a press and release in the same frame still count); the repeats come in _process.
func _touch() -> void:
	var dir := _held_direction()
	if dir == _rep.direction():
		return
	_rep.advance(dir, 0.0)
	if dir != Vector2i.ZERO:
		_step(dir, true)


## The direction held now: the newest key / d-pad button, else the stick.
func _held_direction() -> Vector2i:
	if not _held.is_empty():
		for d: Array in DIRS:
			if d[0] == _held.back():
				return d[2]
	var axis := Vector2.ZERO
	for a: Vector2 in _axes.values():
		if a.length_squared() > axis.length_squared():
			axis = a
	_stick = UINavRepeat.stick_dir(_stick, axis)
	return _stick


## One step of the held direction (`fresh` = a new touch; `mult` = steps per repeat for a value).
func _step(dir: Vector2i, fresh: bool, mult := 1) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var kind := edit_kind()
	if kind == EditKind.GRAB:
		_target.call(&"nav_step", dir)
		return
	if kind == EditKind.VALUE:
		if dir.x != 0:
			_nudge(dir.x, false, mult)
		else:
			_nudge(-dir.y, true)  # Up = more.
		return
	if kind == EditKind.DIRECT and dir.x != 0:
		_nudge(dir.x, false, mult)
		return
	# S6: the wheel moved the page and the focus is out of view: the first touch takes the first
	# control whole in view, no scroll.
	if fresh and keyboard_mode and not UIFocusScroll.is_in_view(_target) and not UIFocusScroll.is_moving(_target):
		var seen := focusables().filter(func(c: Control) -> bool: return UIFocusScroll.is_in_view(c))
		if not seen.is_empty():
			_target = null  # A jump, not a slide from out of view.
			(seen[0] as Control).grab_focus()
			return
	if fresh and wrap and dir.y != 0 and _wrap_dir(dir.y > 0):
		return
	var n := neighbor(_target, dir)
	if n:
		n.grab_focus()


## Where one step `dir` from `from` lands (null = nowhere). Explicit neighbors (a screen keyboard's
## keys) win; else the cursor's own search, which also sees what is off screen (Godot's only looks
## at what is on screen) and behaves the same in every menu.
func neighbor(from: Control, dir: Vector2i) -> Control:
	var side := SIDE_LEFT
	for d: Array in DIRS:
		if d[2] == dir:
			side = d[1]
	var n: Control = null
	if not (from.get(["focus_neighbor_left", "focus_neighbor_top", "focus_neighbor_right", "focus_neighbor_bottom"][side]) as NodePath).is_empty():
		n = from.find_valid_focus_neighbor(side)
	if n == null or not scope or not scope.is_ancestor_of(n) or not n.is_visible_in_tree() or not _can_focus(n):
		n = _nearest_toward(from, dir)  # (An explicit neighbor that is no stop, e.g. a part of a slider, too.)
	return n


## The closest focusable of the scope in direction `dir` (also off screen, in a scrolled page): the
## nearest along that way, preferring the ones in line with the target.
func _nearest_toward(c: Control, dir: Vector2i) -> Control:
	var from := c.get_global_rect()
	var best: Control = null
	var best_score := INF
	for o in focusables():
		if o == c:
			continue
		var r := o.get_global_rect()
		var along: float
		var across: float
		if dir.y != 0:
			along = (r.position.y - from.end.y) if dir.y > 0 else (from.position.y - r.end.y)
			across = maxf(0.0, maxf(r.position.x - from.end.x, from.position.x - r.end.x))
		else:
			along = (r.position.x - from.end.x) if dir.x > 0 else (from.position.x - r.end.x)
			across = maxf(0.0, maxf(r.position.y - from.end.y, from.position.y - r.end.y))
		if along < -1.0:
			continue  # Not that way.
		var score := maxf(along, 0.0) + across * 3.0
		if score < best_score:
			best_score = score
			best = o
	return best


## A text field not typing is one stop like a button (the arrows move on, through the repeat
## clock). A, Enter or a typed key start typing (the key goes on to the field); Enter while typing
## keeps the text, Esc / B gives the old one back (E2: only the next B goes "back"). True = used.
func _field_move(event: InputEvent) -> bool:
	var field := _target as LineEdit
	if _typing:
		if event.is_action_pressed(&"ui_cancel"):
			field.text = _text_before
			field.text_changed.emit(field.text)
			_typing = false
			field.unedit()
			return true
		if event.is_action_pressed(&"ui_accept"):
			_typing = false
			field.unedit()
			field.text_submitted.emit(field.text)
			return true
		return false
	var k := event as InputEventKey
	if field.editable and event.is_action_pressed(&"ui_accept") and field is UITextField \
			and (field as UITextField).wants_screen_keyboard(_gamepad):
		(field as UITextField).open_screen_keyboard()
		return true
	var typed := k != null and k.pressed and k.unicode >= 32 and not _is_direction_key(k)
	if field.editable and (event.is_action_pressed(&"ui_accept") or typed):
		_typing = true
		_text_before = field.text
		field.edit()
		return event.is_action_pressed(&"ui_accept")  # A typed key goes on to the field.
	return false


static func _is_direction_key(k: InputEventKey) -> bool:
	for d: Array in DIRS:
		if k.is_action(d[0], true):
			return true
	return false


## Slider / stepper: A enters the edit (not in DIRECT), A keeps, B undoes; true = used.
func _adjust_input(event: InputEvent) -> bool:
	if _adjusting:
		if event.is_action_pressed(&"ui_accept"):
			_set_adjusting(false)  # A keeps the value.
			return true
		if event.is_action_pressed(&"ui_cancel"):
			_set_value(_target, _adjust_from)  # B undoes (E2: no "back" now).
			_set_adjusting(false)
			return true
		return false
	if _direct(_target):
		return false
	if event.is_action_pressed(&"ui_accept"):
		_adjust_from = _value(_target)
		_set_adjusting(true)
		return true
	return false


func _set_adjusting(on: bool) -> void:
	if _adjusting == on:
		return
	_adjusting = on
	adjusting_changed.emit(on)
	queue_redraw()


## Left / right adjust directly: forced, or (AUTO) nothing focusable on its left or right.
func _direct(c: Control) -> bool:
	match slider_adjust:
		SliderAdjust.ALWAYS_DIRECT:
			return true
		SliderAdjust.ALWAYS_PRESS:
			return false
	var r := c.get_global_rect()
	for o in focusables():
		if o == c:
			continue
		var orr := o.get_global_rect()
		if orr.position.y < r.end.y and orr.end.y > r.position.y:
			return false  # A neighbor on the same row: left / right must move to it.
	return true


## `mult` steps (R4: held, from UINavRepeat.multiplier), or 10% of the range (`big`). Stops at
## the ends (R5).
func _nudge(dir: int, big: bool, mult := 1) -> void:
	var lo := 0.0
	var hi := 1.0
	var step := 0.0
	if _target is Range:
		var r := _target as Range
		lo = r.min_value
		hi = r.max_value
		step = r.step
	elif _target is UIStepper:
		var s := _target as UIStepper
		lo = s.min_value
		hi = s.max_value
		step = s.step
	if step <= 0.0:
		step = (hi - lo) / 100.0
	var amount := step * mult
	if big:
		amount = maxf(snappedf((hi - lo) * BIG_STEP, step), step)
	var v := _value(_target)
	# A typed value above the max stays put going up; going down it steps from where it is.
	var nv := v + dir * amount
	if dir > 0:
		nv = minf(nv, maxf(hi, v))
	_set_value(_target, maxf(nv, lo) if nv < v else nv)
	UIValueTag.touched(_target)


## Steps in the focused value's range (for the speed-up cap).
func _steps_in_range() -> float:
	var lo := 0.0
	var hi := 1.0
	var step := 0.0
	if _target is Range:
		lo = (_target as Range).min_value
		hi = (_target as Range).max_value
		step = (_target as Range).step
	elif _target is UIStepper:
		lo = (_target as UIStepper).min_value
		hi = (_target as UIStepper).max_value
		step = (_target as UIStepper).step
	return (hi - lo) / step if step > 0.0 else 100.0


static func _value(c: Control) -> float:
	if c is Range:
		return (c as Range).value
	if c is UIStepper:
		return (c as UIStepper).value
	return 0.0


static func _set_value(c: Control, v: float) -> void:
	if c is Range:
		(c as Range).value = v
	elif c is UIStepper:
		(c as UIStepper).value = v


## L1 / R1: the next / previous tab; the focus lands on its first control.
func _switch_tab(dir: int) -> void:
	if tabs is UIChoiceRow:
		var row := tabs as UIChoiceRow
		var n := row.options.size()
		if n > 0:
			row.call(&"_on_pressed", posmod(row.selected + dir, n))
	elif tabs is TabContainer:
		var tc := tabs as TabContainer
		tc.current_tab = posmod(tc.current_tab + dir, tc.get_tab_count())
	_focus_first_later.call_deferred()


func _focus_first_later() -> void:
	await get_tree().process_frame  # The new tab laid out.
	_grant()
	var all := focusables()
	if not all.is_empty():
		all[0].grab_focus()


## Up past the top / down past the bottom: around (only with `wrap`, on a new touch). True = used.
func _wrap_dir(down: bool) -> bool:
	var all := focusables()
	if all.size() < 2:
		return false
	var cy := _target.get_global_rect().get_center().y
	for o in all:
		var oy := o.get_global_rect().get_center().y
		if (down and oy > cy + 1.0) or (not down and oy < cy - 1.0):
			return false  # Something further that way: the normal move.
	var by_y := all.duplicate()
	by_y.sort_custom(func(a: Control, b: Control) -> bool:
		var ra := a.get_global_rect()
		var rb := b.get_global_rect()
		return ra.position.y < rb.position.y or (is_equal_approx(ra.position.y, rb.position.y) and ra.position.x < rb.position.x))
	var to: Control = by_y[0] if down else by_y[-1]
	to.grab_focus()
	return true


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = RESCAN if _scope_changed else RESCAN_IDLE
		_scope_changed = false
		_grant()
	if _target and not is_instance_valid(_target):
		_target = null
	if _target and is_top() and (not _target.is_visible_in_tree() or not (_can_focus(_target) or holds_focus(_target))):
		_refocus_nearest()
	# Directions: one repeat clock for keys, d-pad and stick (B1).
	if _target and is_top():
		var dir := _held_direction()
		var reps := 0
		if dir != _rep.direction():
			_touch()
		else:
			reps = _rep.advance(dir, delta)
		if reps > 0:
			var value := edit_kind() in [EditKind.VALUE, EditKind.DIRECT] and dir.x != 0
			var mult := UINavRepeat.multiplier(_rep.held_time(), _steps_in_range()) if value else 1
			for i in reps:
				_step(dir, false, mult)
	# Editing on / off (E4: the hint and the veil follow it).
	var editing := _target != null and is_editing()
	if editing != _editing_was:
		_editing_was = editing
		if editing:
			_edit_control = _target
		editing_changed.emit(editing, _edit_control)
		queue_redraw()
	if _target:
		_to = _rect_of(_target)  # It follows a control that moves (scroll, layout).
		_t = minf(_t + (delta / slide_time if slide_time > 0.0 else 1.0), 1.0)
		var r := Rect2(_from.position.lerp(_to.position, _t).round(), _from.size.lerp(_to.size, _t).round())
		r = _keep_in_view(r)  # S4: while the page scrolls, the frame never leaves the view.
		if r != _rect:
			_rect = r
			queue_redraw()
	var was_pressed := _press_left > 0.0
	_press_left = maxf(_press_left - delta, 0.0)
	if was_pressed != (_press_left > 0.0):
		queue_redraw()
	var show := keyboard_mode and _target != null and _target.is_visible_in_tree() and is_top()
	if visible != show:
		visible = show


## `r` moved inside the scrolls around the target (when it fits): the slide from the old place never
## shows the frame outside the view while the page catches up.
func _keep_in_view(r: Rect2) -> Rect2:
	var clip := Rect2()
	var n := _target.get_parent()
	while n:
		if n is ScrollContainer:
			if UISkin.flat and not (n as ScrollContainer).clip_contents:
				n = n.get_parent()  # A skin's scroll that fits (no clip): the ring may leave it.
				continue
			var sr := (n as Control).get_global_rect()
			clip = sr if not clip.has_area() else clip.intersection(sr)
		n = n.get_parent()
	if not clip.has_area() or r.size.x > clip.size.x or r.size.y > clip.size.y:
		return r
	var p := r.position.clamp(clip.position, clip.end - r.size)
	return Rect2(p.round(), r.size)


## The focused control went away (hidden, disabled): the nearest focusable takes the focus.
func _refocus_nearest() -> void:
	var from := _to.get_center()
	var best: Control = null
	var best_d := INF
	for o in focusables():
		var d := o.get_global_rect().get_center().distance_squared_to(from)
		if d < best_d:
			best_d = d
			best = o
	_set_adjusting(false)
	if best:
		best.focus_mode = Control.FOCUS_ALL
		best.grab_focus()
	else:
		_target = null
		queue_redraw()


func _draw() -> void:
	if Engine.is_editor_hint():
		if preview and first_focus:
			UISkin.draw_nine(self, "focus", _rect_of(first_focus))
		return
	if _target == null:
		return
	var kind := edit_kind()
	if kind in [EditKind.VALUE, EditKind.TEXT, EditKind.LIST, EditKind.GRAB] and edit_dim > 0.0:
		_draw_veil()
	var piece := "focus_pressed" if _press_left > 0.0 and kind == EditKind.NONE else "focus"
	var k := scope.get_global_transform_with_canvas().get_scale().y if UISkin.flat and scope else 1.0
	if k > 1.0:
		# A skin in a scaled frame (the kit's, rule 79): this cursor is top level (unscaled), so the
		# ring is drawn in the frame's scale: the same width and radius as the controls around it.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		var kr := Rect2(_rect.position / k, _rect.size / k)
		if (_target is UITextButton or _target is UIToggleSwitch) and UISkin.flat.has_method(&"box"):
			# The skin's buttons and switches are pills: a pill ring, so its inside follows their
			# curve (a fixed radius left a gap at the round ends).
			var w := int(UISkin.flat.call(&"tok", &"focus_width", 2))
			var ring: StyleBox = UISkin.flat.call(&"box", Color(0, 0, 0, 0), UISkin.flat.call(&"tok", &"focus_color", UIPalette.ACCENT), w, 99)
			ring.draw(get_canvas_item(), kr.grow(1))
		else:
			UISkin.draw_nine(self, piece, kr)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		UISkin.draw_nine(self, piece, _rect)
	if kind == EditKind.VALUE or kind == EditKind.DIRECT:
		draw_edit_arrows(self, _rect)


## Editing: the rest of the menu under a veil (4 rects around the frame, inside the scope's
## visible rect), so the eye stays on the control being edited.
func _draw_veil() -> void:
	var area := _visible_scope_rect()
	if not area.has_area():
		return
	var col := UIPalette.SHADOW
	col.a = edit_dim
	var hole := _rect.intersection(area)
	if not hole.has_area():
		draw_rect(area, col)
		return
	draw_rect(Rect2(area.position, Vector2(area.size.x, hole.position.y - area.position.y)), col)
	draw_rect(Rect2(Vector2(area.position.x, hole.end.y), Vector2(area.size.x, area.end.y - hole.end.y)), col)
	draw_rect(Rect2(Vector2(area.position.x, hole.position.y), Vector2(hole.position.x - area.position.x, hole.size.y)), col)
	draw_rect(Rect2(Vector2(hole.end.x, hole.position.y), Vector2(area.end.x - hole.end.x, hole.size.y)), col)


## The scope's rect on screen, cut by every scroll around it and by the screen.
func _visible_scope_rect() -> Rect2:
	if scope == null:
		return Rect2()
	var r := scope.get_global_rect()
	var n := scope.get_parent()
	while n:
		if n is ScrollContainer:
			r = r.intersection((n as Control).get_global_rect())
		n = n.get_parent()
	r = r.intersection(get_viewport_rect())
	return Rect2(r.position.round(), r.size.round())


## Adjust mode: the ◀ ▶ of the skin piece "focus_edit" over the frame, in the middle of the left
## and right sides at their drawn size (the piece's middle rows would stretch on a tall control).
## The arrows = where "focus_edit" differs from "focus" (found once from the sheet).
static var _arrow_src: Array[Rect2i] = []


static func draw_edit_arrows(ci: CanvasItem, rect: Rect2) -> void:
	var tex := UISkin.sheet()
	if tex == null:
		return
	var edit := UISkin.cell("focus_edit")
	if _arrow_src.is_empty():
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		var plain := UISkin.cell("focus")
		var half := edit.size.x / 2
		for side in 2:
			var used := Rect2i()
			for y in edit.size.y:
				for x in range(side * half, (side + 1) * half):
					if img.get_pixel(edit.position.x + x, edit.position.y + y) != img.get_pixel(plain.position.x + x, plain.position.y + y):
						used = used.merge(Rect2i(x, y, 1, 1)) if used.has_area() else Rect2i(x, y, 1, 1)
			_arrow_src.append(used)
	var pad := UISkin.padding("focus_edit")
	var art := UISkin.art("focus_edit")
	var art_mid := float(art.position.y - edit.position.y) + art.size.y / 2.0  # in the cell
	var mid := rect.get_center().y
	for side in 2:
		var src: Rect2i = _arrow_src[side]
		if not src.has_area():
			continue
		# Left arrow from the left edge of the cell, right one from its right edge.
		var x := rect.position.x - pad.x + src.position.x if side == 0 \
				else rect.end.x + pad.z - (edit.size.x - src.position.x)
		var y := floorf(mid + src.position.y - art_mid)
		ci.draw_texture_rect_region(tex, Rect2(x, y, src.size.x, src.size.y), Rect2(edit.position + src.position, src.size))
