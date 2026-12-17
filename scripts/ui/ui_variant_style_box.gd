@tool
class_name UIVariantStyleBox
extends StyleBox
## Draws a UIVariant with the SKIN's own drawing (the hand-drawn piece in
## assets/sprites/ui/ui_skin_atlas.png), only in the variant's colors. Redraw the banner in the
## skin = every banner variant changes shape and keeps its colors.
## Piece per kind: Header → "header", Banner → "banner", Panel → "panel_light",
## Tag → "badge", Button → "button_<state>". The roles of the piece's colors (outline, light
## line, background, lip/shadow) come from the drawing itself: UISkin.roles().
## The editor redraws by itself when the sheet is reimported (UISkin.watch_style).

enum State { NORMAL, HOVER, PRESSED, DISABLED }

@export var variant: UIVariant:
	set(value):
		if variant and variant.changed.is_connected(emit_changed):
			variant.changed.disconnect(emit_changed)
		variant = value
		if variant:
			variant.changed.connect(emit_changed)
		_update_margins()
		emit_changed()
@export var state := State.NORMAL:
	set(value):
		state = value
		_update_margins()
		emit_changed()

const A := UISkin.SCALE
const KIND_PIECES := {
	UIVariant.Kind.HEADER: "header",
	UIVariant.Kind.BANNER: "banner",
	UIVariant.Kind.PANEL: "panel_light",
	UIVariant.Kind.TAG: "badge",
}


func _init() -> void:
	UISkin.watch_style(self)


## The skin piece this variant / state is drawn with.
static func piece_for(kind: int, st: int) -> String:
	if kind == UIVariant.Kind.BUTTON:
		return "button_" + UISkin.BUTTON_STATES[st]
	return KIND_PIECES[kind]


## The padding around the text for a variant kind: [left, top, right, bottom] (screen px).
## Piece border (its nine-slice margins) + the padding scale; pressed = text 1 art px lower.
static func margins_for(kind: int, pressed := false) -> Array:
	var m := UISkin.margins(piece_for(kind, State.PRESSED if pressed else State.NORMAL)) * A
	var side := UIPalette.PAD_S if kind == UIVariant.Kind.TAG else UIPalette.PAD_M
	if kind == UIVariant.Kind.PANEL:
		return [m.x + UIPalette.PAD_L, m.y + UIPalette.PAD_L, m.z + UIPalette.PAD_L, m.w + UIPalette.PAD_L]
	# Top: + room for accents (Tiny5 accents go 4 px above the capitals).
	var top := m.y + UIPalette.PAD_S + A
	var bottom := m.w + UIPalette.PAD_S
	if pressed:
		return [m.x + side, top + A, m.z + side, bottom - A]
	return [m.x + side, top, m.z + side, bottom]


func _update_margins() -> void:
	var m := margins_for(variant.kind if variant else UIVariant.Kind.HEADER, state == State.PRESSED)
	content_margin_left = m[0]
	content_margin_top = m[1]
	content_margin_right = m[2]
	content_margin_bottom = m[3]


## The variant's colors for each role of the piece, in this state.
func colors() -> Dictionary:
	var bg := variant.bg
	match state:
		State.HOVER:
			bg = UIPalette.ramp_step(bg, UIPalette.STEP_HOVER)
		State.DISABLED:
			bg = UIPalette.ramp_step(bg, UIPalette.STEP_DISABLED)
	return {"border": variant.border, "bg": bg, "light": variant.highlight_color(bg),
			"shadow": variant.shadow_color(bg)}


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if variant == null:
		return
	var piece := piece_for(variant.kind, state)
	if UISkin.flat:  # A skin draws it (rule 79) in the variant's background (the skin shades the states).
		UISkin.flat.draw_piece(to_canvas_item, piece, rect, variant.bg)
		return
	var tex := UISkin.recolored(piece, colors())
	if tex:
		UISkin.nine_patch(to_canvas_item, piece, rect, A, Color.WHITE, tex)
