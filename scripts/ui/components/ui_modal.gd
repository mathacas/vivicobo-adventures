@tool
class_name UIModal
extends Container
## Modal window: dims everything behind, blocks clicks to the rest (mouse STOP on the whole
## screen) and closes on Back (`ui_cancel`: Esc / gamepad B). Its ONE child is the window,
## centered (usually a UIBlockDialog: its `confirmed` / `cancelled` close the modal by themselves).
## Starts hidden: call `open()`. Optional: pause the game while open (`pause_game`).
## From code: `UIModal.show_dialog(host, dialog)` wraps a window and opens it.

## Dim color over the game (a role: INK at most of its opacity).
@export var dim_color := Color(UIPalette.INK, 0.75):
	set(value):
		dim_color = value
		queue_redraw()
## Dark veil over the game (off = no veil: the game and the field being typed stay visible;
## clicks outside are still stopped). A floating panel without the veil wants `float_shadow`.
@export var dimmed := true:
	set(value):
		dimmed = value
		queue_redraw()
## How the window comes in and goes out (rule 53; a preset from assets/ui/motion/). None = it
## appears and disappears at once. Closing never waits for it: `closed` comes at once and the
## window leaves as a ghost (no input), then the modal hides (or frees).
@export var motion: UIMotion
## The "floating" hard shadow under the window (UIFloatShadow), for a modal without the veil.
@export var float_shadow := false
## Back (`ui_cancel`) closes it (emits `cancelled`).
@export var close_on_back := true
## A click outside the window (on the dim area) closes it. On by default: a modal that does not
## need a decision closes when the player clicks away. Turn it off only when a choice is
## mandatory (e.g. a destructive confirmation).
@export var close_on_dim_click := true
## Pauses the SceneTree while open (the modal itself keeps working).
@export var pause_game := false

## Who else may hold the tree pause (injected, so the DS never names the game, rule 66): a
## Callable returning true while another owner holds it; then a `pause_game` modal leaves the
## pause alone. The game's screen stack registers itself here. Empty = the modal pauses alone.
static var pause_owner: Callable
## Frees the modal (and its window) when it closes. Used by `show_dialog`.
@export var free_on_close := false
## The window sits at the bottom of the screen (centered across) instead of the middle: an
## on-screen keyboard, so the field above it stays visible.
@export var dock_bottom := false:
	set(value):
		dock_bottom = value
		queue_sort()
## The window sits at the TOP of the screen (centered across): the on-screen keyboard when, at
## the bottom, it would cover the field being typed. `dock_bottom` wins if both are on.
@export var dock_top := false:
	set(value):
		dock_top = value
		queue_sort()
## X on the window's top right corner (closes as "cancelled"): a pop-up over the game (item
## panel, hand over, item received). Screens of the stack go back with B and have no X.
@export var show_close := false:
	set(value):
		show_close = value
		if close_button:
			close_button.visible = value
		queue_sort()
## Editor: show it open (to edit the window in place).
@export var preview_open := true:
	set(value):
		preview_open = value
		if Engine.is_editor_hint():
			visible = value

signal opened
## Closed by any way (after `confirmed` / `cancelled`).
signal closed
## Closed by Back, a dim click or the window's cancel.
signal cancelled
## The window's confirm (UIBlockDialog.confirmed).
signal confirmed

var _did_pause := false  # this modal paused the tree on open (so it frees it on close)
## Closed, with the window still on its way out (no input; hidden at the end).
var _ghost := false
## Keyboard / gamepad cursor of the window (focus on while open; first = the first button, so
## on a yes / no question it starts on the safe answer).
var focus_cursor: UIFocusCursor
## The X (show_close). Same size and inset on every modal (planos/ui-prototipo-v2.md 1b).
var close_button: UIIconToggle

## Inset of the X from the window's right and top edges.
const CLOSE_INSET := Vector2(UIPalette.PAD_L, UIPalette.PAD_S)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_cursor = UIFocusCursor.new()
	add_child(focus_cursor, false, Node.INTERNAL_MODE_BACK)
	close_button = UIIconToggle.new()
	close_button.icons = [UIIcon.Icon.CLOSE]
	close_button.state_names = ["Fechar"]
	close_button.variant = UITextButton.Variant.GHOST
	close_button.small = true
	close_button.visible = show_close
	add_child(close_button, false, Node.INTERNAL_MODE_BACK)
	close_button.pressed.connect(cancel)


func _ready() -> void:
	for c in get_children():
		_wire(c)
	child_entered_tree.connect(_wire)
	if Engine.is_editor_hint():
		visible = preview_open
	else:
		visible = false


## Wraps `dialog` in a new modal under `host` (e.g. a CanvasLayer) and opens it.
static func show_dialog(host: Node, dialog: Control, pause := false) -> UIModal:
	var m := UIModal.new()
	m.free_on_close = true
	m.pause_game = pause
	m.add_child(dialog)
	host.add_child(m)
	m.open()
	return m


## Open (a ghost on its way out counts as closed).
func is_open() -> bool:
	return visible and not _ghost


func open() -> void:
	if is_open() and is_inside_tree() and not Engine.is_editor_hint():
		return
	_ghost = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true
	_did_pause = _pauses()
	if _did_pause:
		TimeFlow.hold(_pause_reason())
	queue_sort()
	focus_cursor.active = true
	var r := _reveal()
	if r:
		r.play_in()  # Input is on in this same frame, with the window still coming in.
	opened.emit()


func close() -> void:
	if not is_open():
		return
	focus_cursor.active = false
	if _did_pause:
		_did_pause = false
		TimeFlow.release(_pause_reason())
	var r := _reveal()
	if r and not Engine.is_editor_hint():
		# The ghost: everything logical is done now; only the window's way out is left.
		_ghost = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.play_out()
	else:
		_hide_closed()
	closed.emit()


## The end of a close: hidden, or freed (`free_on_close`).
func _hide_closed() -> void:
	_ghost = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	if free_on_close:
		queue_free()


## The window's UIReveal (made on first use when `motion` is set), its shadow too.
func _reveal() -> UIReveal:
	if motion == null:
		return null
	var win := _window()
	if win == null:
		return null
	if float_shadow:
		UIFloatShadow.attach(win)
	for c in win.get_children(true):
		if c is UIReveal:
			(c as UIReveal).motion = motion
			return c
	var r := UIReveal.new()
	r.motion = motion
	win.add_child(r, false, Node.INTERNAL_MODE_BACK)
	r.finished.connect(func(shown: bool) -> void:
		if not shown and _ghost:
			_hide_closed())
	return r


## The window: the first Control child (not the X).
func _window() -> Control:
	for c in get_children():
		if c is Control:
			return c
	return null


## Pauses the tree itself: asked to, and nobody else holds the pause (a modal inside a game
## screen leaves it to the screen stack through `pause_owner`, planos/jogo-de-teste.md 3.1 rule 4).
func _pauses() -> bool:
	if not pause_game or Engine.is_editor_hint():
		return false
	return not (pause_owner.is_valid() and bool(pause_owner.call()))


## Closes as "cancelled" (Back / dim click / the window's cancel).
func cancel() -> void:
	if not is_open():
		return
	cancelled.emit()
	close()


func _wire(c: Node) -> void:
	var d := c as UIBlockDialog
	if d == null:
		return
	if not d.confirmed.is_connected(_on_confirmed):
		d.confirmed.connect(_on_confirmed)
	if not d.cancelled.is_connected(cancel):
		d.cancelled.connect(cancel)


func _on_confirmed() -> void:
	confirmed.emit()
	close()


## Container: every child window sits centered at its minimum size, on whole pixels (re-sorted
## whenever the window grows or shrinks).
func _notification(what: int) -> void:
	# Freed while open (scene change, a parent freed): its pause must not stay held forever.
	if what == NOTIFICATION_PREDELETE and _did_pause:
		_did_pause = false
		TimeFlow.release(_pause_reason())
	if what == NOTIFICATION_SORT_CHILDREN:
		for c in get_children():
			if c is Control and (c as Control).visible:
				var s := (c as Control).get_combined_minimum_size()
				var at := ((size - s) / 2.0).round()
				if dock_bottom:
					at.y = size.y - s.y - UIPalette.PAD_XL
				elif dock_top:
					at.y = UIPalette.PAD_XL
				fit_child_in_rect(c, Rect2(at, s))
				if show_close and close_button:
					_place_close(c as Control, at, s)


## The X on the window's top right. A window with a colored header (duck-typed, like a
## UIBlockDialog: `header_band() -> Rect2` in window px, `header_ink() -> Color`) gets the X
## centered on that band and in its text color (UIIconToggle.ink); any other keeps CLOSE_INSET.
func _place_close(win: Control, at: Vector2, s: Vector2) -> void:
	var x := close_button.get_combined_minimum_size()
	var y := CLOSE_INSET.y
	var ink := Color(0, 0, 0, 0)
	if win.has_method(&"header_band"):
		var band: Rect2 = win.call(&"header_band")
		if band.size.y > 0.0:
			y = band.position.y + floorf((band.size.y - x.y) / 2.0)
			if win.has_method(&"header_ink"):
				ink = win.call(&"header_ink")
	close_button.ink = ink
	fit_child_in_rect(close_button, Rect2(at + Vector2(s.x - x.x - CLOSE_INSET.x, y), x))


func _draw() -> void:
	if dimmed:
		draw_rect(Rect2(Vector2.ZERO, size), dim_color)


func _gui_input(event: InputEvent) -> void:
	if _ghost:
		return
	# Clicks on the dim area stop here (never reach the game).
	if close_on_dim_click and event is InputEventMouseButton and event.pressed:
		cancel()
	accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or Engine.is_editor_hint():
		return
	if close_on_back and event.is_action_pressed(&"ui_cancel"):
		cancel()
	# Keys and gamepad stop here while open: the game behind never gets them.
	get_viewport().set_input_as_handled()


## This modal's TimeFlow reason (rule 44): one per modal, so a modal over a modal lets go only
## of its own pause.
func _pause_reason() -> StringName:
	return StringName("modal_%d" % get_instance_id())
