@tool
class_name UIMiniIconButton
extends BaseButton
## One small 9x9 button with a MINI 5x5 icon: the look of ONE of the − / + of UIStepButtons (skin
## pieces "button_*", same states: normal, hover, pressed, disabled). For a tiny action on a row of
## a tool panel where a full button would crowd the rows, e.g. the ▶ / ⏸ of a list of sounds
## (UIFxBlock.add_play_param). The owner swaps `icon` to show a state (PLAY while idle, PAUSE while
## playing). No focus of its own (like the − +).

## Side of the button (base px): the − + button's.
const BUTTON := UIStepButtons.BUTTON

## The MINI icon drawn in the middle (UIIcon.Icon; must exist in the sheet's MINI row).
@export var icon := UIIcon.Icon.PLAY:
	set(value):
		icon = value
		queue_redraw()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_NONE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(BUTTON, BUTTON)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func _ready() -> void:
	UISkin.watch(self)


func _draw() -> void:
	var r := Rect2(Vector2(0, floorf((size.y - BUTTON) / 2.0)), Vector2(BUTTON, BUTTON))
	var mode := get_draw_mode()
	var down := mode == DRAW_PRESSED or mode == DRAW_HOVER_PRESSED
	var piece := "button_disabled" if disabled else ("button_pressed" if down else ("button_hover" if mode == DRAW_HOVER else "button_normal"))
	UISkin.draw_nine(self, piece, r)
	var mini := UIIcon.has_mini()
	var src := UIIcon.region(icon, not mini, mini)
	# Like UIStepButtons: in the middle of the face (its bottom px is the rim); pressed = 1 px down.
	var at := r.position + ((r.size - src.size) / 2.0).floor() + Vector2(0, 1 if down and not disabled else 0)
	var c := UIPalette.TEXT_DISABLED if disabled else (UIPalette.HOVER if mode == DRAW_HOVER else UIPalette.TEXT)
	draw_texture_rect_region(load(UIIcon.SHEET), Rect2(at - Vector2(0, 1), src.size), src, c)


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)
