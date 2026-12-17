@tool
class_name UIFloatPanel
extends PanelContainer
## A floating panel (a WINDOW, "Anatomia de painel") opened by a button (e.g. a category of the
## debug menu): dark panel with its HEADER on top (UIWindowHeader: TITLE [master] ... [actions] [X];
## a panel inside hands its save corner to it, see UIFxPanelTop). Drag it by the header row; every time it
## is OPENED again (its own `visible` turned on: its category button) it goes back to where it was
## placed in the editor (`home`). When only an ancestor hides and shows it again (the ☰, the debug
## key, peeking with the right button) it stays where it was dragged. It always hugs its
## content (a subsection opens / closes = it grows / shrinks) and NEVER moves by itself: when the
## content does not fit between its place and the screen edge, the content scrolls instead.
## Put ONE container (VBoxContainer / HBoxContainer) inside and the controls inside that.
## Sections inside = UIGroupPanel (AUTO = the FRAME look in a window: 1 px line + legend).
## Parent: a plain Control (not a container, which would place it itself).

## Shown in CAPITALS, in the title style (UITitle).
@export var title := "Panel":
	set(value):
		title = value
		if header:
			header.title = value
		_update_size()
## Drag by the title row (the title row and its full width stay on screen).
@export var draggable := true
## X on the top right: hides the panel (`closed` signal; the opener button listens to it).
@export var show_close := true:
	set(value):
		show_close = value
		if header:
			header.show_close = value
		_update_size()

## Debug / tool window (every UIFloatPanel today): the purple strip on top of the Header and the
## bug icon before the title (theme UIWindowHeader > tint_color, tint_height). Off = no strip, no
## icon; other looks: set header.tinted / tint_color / icon_index (UIWindowHeader variants).
@export var debug := true:
	set(value):
		debug = value
		if header:
			header.debug = value
		queue_redraw()
		_update_size()

## A window floating over the game gets the hard "floating" shadow (UIFloatShadow, token
## FLOAT_SHADOW; DS rule: "janela flutuante por cima do jogo = com sombra"). On by default; a panel
## laid out by a container (a showcase page, a UIModal's window) never gets it.
@export var float_shadow := true

## Width in PARAMETER COLUMNS ("Anatomia de painel": 1, 2 or 3; UIPalette.PARAM_COLUMN each, plus
## the gaps and a section's frame). 0 = hug the content (the old way). Wider content still wins.
@export_range(0, 3) var columns := 0:
	set(value):
		columns = value
		_queue_fit()

## The X was clicked (the panel is already hidden).
signal closed

## Gap between the title row and the content (base px).
const HEADER_GAP := UIPalette.SPACE_L
## Dragged down, at least this much of the panel stays on screen (title row + some content).
const MIN_VISIBLE_HEIGHT := 48

## Start position (set from the editor position on ready). Back here on every show.
var home := Vector2.ZERO

var _style: StyleBox
## The header row (built in code): title, master, actions, X.
var header: UIWindowHeader
## The X (the header's).
var close_button: UIIconToggle
var _dragging := false
var _drag_from := Vector2.ZERO
var _update_pending := false
var _fit_pending := false
## In the game the content is moved into this (built in code; in the editor you edit it as is).
var _scroll: ScrollContainer
# Its own `visible` last time visibility changed (tells its own show from an ancestor's).
var _own_visible := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP  # Clicks on the panel never reach the game.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header = UIWindowHeader.new()
	header.title = title
	header.debug = debug
	add_child(header, false, Node.INTERNAL_MODE_BACK)
	close_button = header.close_button
	header.close_pressed.connect(close)
	for s: Signal in [header.minimum_size_changed, header.look_changed]:  # Strip / icon on or off.
		s.connect(func() -> void:
			if not _update_pending:
				_update_pending = true
				_update_size.call_deferred())


## The panel style is made in code (title row + theme panel): never save it in a scene.
func _validate_property(property: Dictionary) -> void:
	if property.name == "theme_override_styles/panel":
		property.usage = PROPERTY_USAGE_NONE


func _ready() -> void:
	home = position
	_own_visible = visible
	_update_size()
	if not Engine.is_editor_hint():
		visibility_changed.connect(_on_visibility_changed)
		_scroll = ScrollContainer.new()
		_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(_scroll, false, Node.INTERNAL_MODE_FRONT)
		for c in get_children():  # Internal children (X, scroll) are not listed.
			c.reparent(_scroll, false)
		if content():
			content().minimum_size_changed.connect(_queue_fit)  # A subsection opened / closed.
			if UISkin.flat:  # A skin: the content takes the window's whole width (a header wider
				# than the rows left the controls short of the X's margin).
				content().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if float_shadow and not get_parent() is Container:
			UIFloatShadow.attach(self)  # Floats over the game: the hard floating shadow.
		_maybe_add_collapse.call_deferred()  # After the owner set `draggable` in its own _ready.


# --- Compact: fold to the header (a skin's UIFloatPanel > collapsible = 1; rule 79) ---

## Folded to its header (title, status, X): the content is hidden, the window stays open.
var collapsed := false
## The fold button (before the X); null without the theme constant.
var collapse_button: UIIconToggle


## A floating, draggable window only (a modal's fixed window or a laid-out panel never folds).
func _maybe_add_collapse() -> void:
	if collapse_button or not is_inside_tree() or not draggable or get_parent() is Container:
		return
	if has_theme_constant(&"collapsible", &"UIFloatPanel") and get_theme_constant(&"collapsible", &"UIFloatPanel") == 1:
		_add_collapse()


func _add_collapse() -> void:
	# The window's own controls (– and X) sit apart from the panel's actions (status, Default...),
	# after a thin line: a chevron next to Default read as Default's dropdown.
	var line := UIDivider.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(1, UIPalette.ROW_HEIGHT - 2)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(line, false, Node.INTERNAL_MODE_FRONT)
	collapse_button = UIIconToggle.new()
	collapse_button.icons = [UIIcon.Icon.ZOOM_OUT, UIIcon.Icon.ZOOM_IN]  # – minimize / + open (skin icons).
	collapse_button.state_names = ["Minimize to the title", "Open"]
	collapse_button.variant = UITextButton.Variant.GHOST
	collapse_button.small = close_button.small
	collapse_button.ink = close_button.ink
	collapse_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	collapse_button.state_changed.connect(func(s: int) -> void: set_collapsed(s == 1))
	header.add_child(collapse_button, false, Node.INTERNAL_MODE_FRONT)
	header.remove_child(close_button)  # The X stays the last thing on the row.
	header.add_child(close_button, false, Node.INTERNAL_MODE_FRONT)


## Folds (true) or opens the window. Folded = the header only; the content keeps its state.
func set_collapsed(on: bool) -> void:
	collapsed = on
	if collapse_button:
		collapse_button.set_state(1 if on else 0, false)
	if _scroll:
		_scroll.visible = not on
	if on and _scroll:
		_scroll.custom_minimum_size = Vector2(_scroll.size.x, 0)
	_update_size()
	if not on:
		_queue_fit()
	reset_size()


## The content container (the ONE child you put inside).
func content() -> Control:
	var holder: Node = _scroll if _scroll else self
	return holder.get_child(0) as Control if holder.get_child_count() > 0 else null


func close() -> void:
	hide()
	closed.emit()


func _on_visibility_changed() -> void:
	_dragging = false
	var opened := visible and not _own_visible  # Its own show, not an ancestor's.
	_own_visible = visible
	if opened:
		position = home  # Moved last time? Starts at its place again.
	if is_visible_in_tree():
		_fit()


## The content width `columns` asks for (0 with columns 0): n parameter columns, the grid gaps
## between them and one section's frame (1 px line + PAD_L on each side).
func columns_width() -> float:
	if columns <= 0:
		return 0.0
	return columns * UIPalette.PARAM_COLUMN + (columns - 1) * UIPalette.GRID_GAP + 2 * (1 + UIGroupPanel.frame_padding(self))


## Once per frame, after the containers settled.
func _queue_fit() -> void:
	if not _fit_pending:
		_fit_pending = true
		_fit.call_deferred()


## Hug the content, but only down to the screen edge from where the panel is: past that the
## content scrolls (the panel itself never moves).
func _fit() -> void:
	_fit_pending = false
	if not is_inside_tree() or _scroll == null or content() == null or _style == null:
		return
	if collapsed:  # Folded: the header only.
		reset_size()
		return
	var need := content().get_combined_minimum_size()
	need.x = maxf(need.x, columns_width())
	var frame := Vector2(_style.content_margin_left + _style.content_margin_right,
			_style.content_margin_top + _style.content_margin_bottom)
	var room := (get_viewport_rect().size - global_position - frame).floor()
	if get_parent() is Container:  # Laid out by a container (a showcase page that scrolls): no screen edge.
		room = Vector2(INF, INF)
	var gap := float(_scroll.get_theme_constant(&"h_separation"))
	var w := need.x
	var h := need.y
	if h > room.y:
		h = room.y
		w += _scroll.get_v_scroll_bar().get_combined_minimum_size().x + gap
	if w > room.x:
		w = room.x
		h = minf(h + _scroll.get_h_scroll_bar().get_combined_minimum_size().y + gap, room.y)
	var target := Vector2(maxf(w, 0.0), maxf(h, 0.0))
	if _scroll.custom_minimum_size != target:
		_scroll.custom_minimum_size = target
	if UISkin.flat:
		# A skin: when everything fits nothing is cut at the scroll's edge (a button's ledge, a focus
		# ring); it clips only while it really scrolls.
		_scroll.clip_contents = h < need.y or w < need.x
	reset_size()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_THEME_CHANGED:
			if not _update_pending:
				_update_pending = true
				_update_size.call_deferred()
		NOTIFICATION_SORT_CHILDREN:
			_place_header()  # After the container stretched every child over the content.


## The strip (when the Header is `tinted`): from the window's top edge down `tint_height()` px,
## inside the 1 px outline. Drawn with the panel, before every child = BEHIND the Header.
func _draw() -> void:
	var h := tint_height()
	if h <= 0:
		return
	var outline := UISkin.SCALE
	header.draw_strip(self, Rect2(outline, outline, size.x - 2 * outline, h - outline))


## The strip's height (0 without a strip), from the theme (UIWindowHeader > tint_height).
func tint_height() -> int:
	if header == null or not header.tinted:
		return 0
	return get_theme_constant(&"tint_height", &"UIWindowHeader") if has_theme_constant(&"tint_height", &"UIWindowHeader") \
			else UIPalette.DEBUG_TINT_HEIGHT


func tint_color() -> Color:
	return header.strip_color() if header else UIPalette.DEBUG_TINT


func _header_height() -> float:
	return ceilf(header.get_combined_minimum_size().y) if header else 0.0


func _base_style() -> StyleBox:
	return get_theme_stylebox(&"panel", &"UIPanel")


func _update_size() -> void:
	_update_pending = false
	if not is_inside_tree():
		return
	var base := _base_style()
	if base == null:
		return
	var top := base.content_margin_top + _header_height() + header_gap()
	if tint_height() > 0:  # With a strip: the content starts TINT_GAP below its bottom.
		top = maxf(top, tint_height() + UIPalette.TINT_GAP)
	var bottom := base.content_margin_bottom
	if UISkin.flat and has_theme_constant(&"bottom_gap", &"UIFloatPanel"):  # A skin: the last row (a footer
		bottom += get_theme_constant(&"bottom_gap", &"UIFloatPanel")  # button and its ledge) breathes.
	if collapsed:  # Folded: the header with the same room under it as over it (a pill).
		top = base.content_margin_top  # The header is placed in this margin AND counted as a child.
		bottom = base.content_margin_top
	if _style == null or _style.content_margin_top != top or _style.content_margin_bottom != bottom \
			or _style.content_margin_left != base.content_margin_left:
		_style = base.duplicate()
		_style.content_margin_top = top
		_style.content_margin_bottom = bottom
		add_theme_stylebox_override(&"panel", _style)
	custom_minimum_size.x = ceilf(base.content_margin_left + header.get_combined_minimum_size().x + base.content_margin_right)
	queue_sort()
	queue_redraw()
	if not Engine.is_editor_hint() and visible:
		_queue_fit()


func _place_header() -> void:
	if not header or _style == null:
		return
	var base := _base_style()
	fit_child_in_rect(header, Rect2(base.content_margin_left, base.content_margin_top,
			size.x - base.content_margin_left - base.content_margin_right, _header_height()))


# --- Drag by the title row ---

## Hint on the Header's empty parts (its buttons have their own).
const HEADER_TIP := "Drag to move. Double-click: back to its place"


## Back to where it opens (`home`): a double-click on the Header does this.
func go_home() -> void:
	position = home
	_fit()


func _get_tooltip(at: Vector2) -> String:
	if draggable and not Engine.is_editor_hint() and _header_rect().has_point(at):
		return HEADER_TIP
	return tooltip_text

func _header_rect() -> Rect2:
	return Rect2(0, 0, size.x, _style.content_margin_top if _style else 0.0)


func _gui_input(event: InputEvent) -> void:
	if not draggable or Engine.is_editor_hint():
		return
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed and mb.double_click and _header_rect().has_point(mb.position):
			_dragging = false
			go_home()
			accept_event()
		elif mb.pressed and _header_rect().has_point(mb.position):
			_dragging = true
			_drag_from = mb.global_position - global_position
			accept_event()
		elif not mb.pressed and _dragging:
			_dragging = false
			accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm:
		mouse_default_cursor_shape = Control.CURSOR_MOVE if _header_rect().has_point(mm.position) or _dragging \
				else Control.CURSOR_ARROW
		if _dragging:
			global_position = _clamped((mm.global_position - _drag_from).round())
			_fit()  # More / less room under it: the scroll part changes, the content stays.
			accept_event()


## Whole pixels; the full width on screen, and at least MIN_VISIBLE_HEIGHT of it (the rest scrolls).
func _clamped(pos: Vector2) -> Vector2:
	var screen := get_viewport_rect().size
	pos.x = maxf(0.0, minf(pos.x, screen.x - size.x))
	pos.y = maxf(0.0, minf(pos.y, screen.y - minf(size.y, MIN_VISIBLE_HEIGHT)))
	return pos.round()


## Room between the header and the content: HEADER_GAP, or a skin's (theme UIFloatPanel >
## header_gap; rule 79: the title breathes above the first section).
func header_gap() -> int:
	if UISkin.flat != null and has_theme_constant(&"header_gap", &"UIFloatPanel"):
		return get_theme_constant(&"header_gap", &"UIFloatPanel")
	return HEADER_GAP
