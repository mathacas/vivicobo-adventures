class_name UIFocusScroll
extends RefCounted
## The scroll that follows the focus (docs/design-system.md, "Padrão de controle", S1 to S5). The
## UIFocusCursor calls follow() when the focus moves by keys / gamepad; Godot's own follow_focus
## stays OFF in every menu scroll (it jumps with no margin).
##   S1 the focused item whole in view with MARGIN_Y px above and below (MARGIN_X on the sides); a
##      small view shrinks the margin equally; an item taller than the view aligns its top.
##   S2 already in the safe zone = 0 px; else only what is missing.
##   S3 less than the margin from an end of the content = all the way to that end.
##   S4 smooth: TIME s, easing out, whole pixels; a new target mid-way goes on from where it is.
##   S5 scroll inside scroll: from the inside out.

const MARGIN_Y := 24
const MARGIN_X := 16
const TIME := 0.12
const TWEEN_META := &"_focus_scroll_tween"


## One axis: the scroll that shows an item at `item_pos` (content space) of `item_size` in a view
## of `view` px of a content of `content` px, now scrolled to `scroll`.
static func target(scroll: int, view: int, content: int, item_pos: int, item_size: int, margin: int) -> int:
	var max_s := maxi(content - view, 0)
	if item_size > view:
		return clampi(item_pos, 0, max_s)  # Taller than the view: its top.
	var m := mini(margin, (view - item_size) / 2)
	var s := scroll
	var lo := item_pos - m  # The scroll can't be past this (the item's top + margin in view).
	var hi := item_pos + item_size + m - view  # Nor before this (its bottom + margin).
	if s > lo:
		s = lo
	elif s < hi:
		s = hi
	# S3, in the way it moves: going up and less than the margin left to the top = the top; going
	# down and less than the margin left to the end = the end.
	if s < scroll and s < m:
		s = 0
	elif s > scroll and s > max_s - m:
		s = max_s
	return clampi(s, 0, max_s)


## Scrolls every ScrollContainer around `control` (inside out) to show it (S1 to S5).
static func follow(control: Control, animate := true) -> void:
	if control == null or not control.is_inside_tree():
		return
	var shift := Vector2.ZERO  # How much the item will still move on screen (inner scrolls).
	var n := control.get_parent()
	while n:
		var sc := n as ScrollContainer
		if sc and sc.is_visible_in_tree():
			shift = _follow_one(sc, control, shift, animate)
		n = n.get_parent()


static func _follow_one(sc: ScrollContainer, control: Control, shift: Vector2, animate: bool) -> Vector2:
	var content := _content_of(sc)
	if content == null:
		return shift
	var item := control.get_global_rect()
	item.position += shift
	var c0 := content.get_global_rect().position
	var view := sc.size
	var csize := content.size
	var to := Vector2i(sc.scroll_horizontal, sc.scroll_vertical)
	var now := to
	if sc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		to.y = target(now.y, int(view.y), int(csize.y), int(item.position.y - c0.y), int(item.size.y), MARGIN_Y)
	if sc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		to.x = target(now.x, int(view.x), int(csize.x), int(item.position.x - c0.x), int(item.size.x), MARGIN_X)
	if to == now:
		return shift
	var old: Tween = sc.get_meta(TWEEN_META) if sc.has_meta(TWEEN_META) else null
	if old and old.is_valid():
		old.kill()  # A new target mid-way: on from where it is now.
	if animate and TIME > 0.0:
		var tw := sc.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if to.y != now.y:
			tw.tween_property(sc, ^"scroll_vertical", to.y, TIME)
		if to.x != now.x:
			tw.tween_property(sc, ^"scroll_horizontal", to.x, TIME)
		sc.set_meta(TWEEN_META, tw)
	else:
		sc.scroll_vertical = to.y
		sc.scroll_horizontal = to.x
	return shift - Vector2(to - now)


## The scrolled content of `sc` (its child that is not a scroll bar).
static func _content_of(sc: ScrollContainer) -> Control:
	for c in sc.get_children():
		if c is Control and not c is ScrollBar:
			return c
	return null


## Whether `control` is whole inside the visible part of every scroll around it.
static func is_in_view(control: Control) -> bool:
	var r := control.get_global_rect()
	var n := control.get_parent()
	while n:
		if n is ScrollContainer and not (n as Control).get_global_rect().grow(0.5).encloses(r):
			return false
		n = n.get_parent()
	return true


## A follow() animation is still running on a scroll around `control` (its view is on the way).
static func is_moving(control: Control) -> bool:
	var n := control.get_parent()
	while n:
		if n is ScrollContainer and n.has_meta(TWEEN_META):
			var tw: Tween = n.get_meta(TWEEN_META)
			if tw and tw.is_valid() and tw.is_running():
				return true
		n = n.get_parent()
	return false
