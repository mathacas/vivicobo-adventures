@tool
class_name UISkinStyleBox
extends StyleBox
## A StyleBox drawn from the UI skin sheet (UISkin): one piece, nine-sliced, at a whole-number
## scale. Used by the theme (assets/ui/ui_theme.tres) for buttons, panels, popups, sliders...
## Edit `piece` in the Inspector to use another piece of the sheet; the space around the text is
## the usual "Content Margins" (screen px).

## Which piece of the sheet (see UISkin.PIECES: button_normal, primary_hover, panel...).
@export var piece := "button_normal":
	set(value):
		piece = value
		emit_changed()
## Screen pixels per art pixel.
@export_range(1, 6) var pixel_scale := UISkin.SCALE:
	set(value):
		pixel_scale = value
		emit_changed()
## Tint (white = as drawn).
@export var modulate := Color.WHITE:
	set(value):
		modulate = value
		emit_changed()
## Element color: the piece's BACKGROUND painted this color (its outline kept; the light line and
## the lip = 1 step up / down its Paleta Vivi ramp). Transparent = the colors drawn in the skin.
## The Theme Lab (scenes/test/theme_lab.tscn) sets it on every box of a component at once.
@export var color := Color(0, 0, 0, 0):
	set(value):
		color = value
		emit_changed()
## With `margins_like`: the text goes this many px down (top + n, bottom - n). 1 on the pressed
## boxes: the art sinks 1 px, the text sinks with it.
@export var text_down := 0:
	set(value):
		text_down = value
		_follow()
## With `margins_like`: copy only top and bottom (the ghost button: its own sides, the button's
## height).
@export var only_height := false:
	set(value):
		only_height = value
		_follow()
## Follow another box: this one COPIES its Content Margins whenever that box changes, so a size is
## tuned in one place (the "normal" box of the secondary button; hover, pressed, disabled and the
## primary button follow it). Empty = this box has its own margins.
@export var margins_like: StyleBox:
	set(value):
		if margins_like and margins_like.changed.is_connected(_follow):
			margins_like.changed.disconnect(_follow)
		margins_like = value
		if margins_like and margins_like != self:
			margins_like.changed.connect(_follow)
		_follow()


func _init() -> void:
	# Editor: re-draw buttons when the sheet is repainted (Godot redraws on `changed`).
	if Engine.is_editor_hint():
		var tex := UISkin.sheet()
		if tex:
			tex.changed.connect(emit_changed)


## Copies the margins of `margins_like` (only what differs: no `changed` storm).
func _follow() -> void:
	if margins_like == null or margins_like == self:
		return
	var want := {
		&"content_margin_top": margins_like.content_margin_top + text_down,
		&"content_margin_bottom": margins_like.content_margin_bottom - text_down,
	}
	if not only_height:
		want[&"content_margin_left"] = margins_like.content_margin_left
		want[&"content_margin_right"] = margins_like.content_margin_right
	for k: StringName in want:
		if get(k) != want[k]:
			set(k, want[k])


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if not UISkin.PIECES.has(piece):
		return
	if UISkin.flat:  # A skin draws it (rule 79): the box color, else the tint.
		UISkin.flat.draw_piece(to_canvas_item, piece, rect, color if color.a > 0.0 else modulate)
		return
	if color.a > 0.0:
		var tex := UISkin.recolored(piece, {"bg": color,
				"light": UIPalette.ramp_step(color, UIPalette.STEP_HIGHLIGHT),
				"shadow": UIPalette.ramp_step(color, UIPalette.STEP_SHADOW)})
		if tex:
			UISkin.nine_patch(to_canvas_item, piece, rect, pixel_scale, modulate, tex)
			return
	UISkin.nine_patch(to_canvas_item, piece, rect, pixel_scale, modulate)
