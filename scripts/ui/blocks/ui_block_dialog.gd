@tool
class_name UIBlockDialog
extends VBoxContainer
## Building block: a small dialog window: a Banner title, a Panel with the message, and up to two
## buttons. Every look is a UIVariant (UI Workshop); every text an @export. Signals: confirmed,
## cancelled. Scene: scenes/ui/blocks/block_dialog.tscn.

signal confirmed
signal cancelled

@export var title := "Pausado":
	set(value):
		title = value
		_build()
@export_multiline var message := "Quer mesmo voltar pro mapa? O progresso da missão fica salvo.":
	set(value):
		message = value
		_build()
@export var confirm_text := "Sim":
	set(value):
		confirm_text = value
		_build()
## Empty = no second button.
@export var cancel_text := "Não":
	set(value):
		cancel_text = value
		_build()
@export var title_variant: UIVariant = preload("res://assets/ui/variants/banner_amarelo.tres"):
	set(value):
		title_variant = value
		_build()
@export var body_variant: UIVariant = preload("res://assets/ui/variants/panel_papel.tres"):
	set(value):
		body_variant = value
		_build()
@export var confirm_variant: UIVariant = preload("res://assets/ui/variants/button_verde.tres"):
	set(value):
		confirm_variant = value
		_build()
@export var cancel_variant: UIVariant = preload("res://assets/ui/variants/button_azul.tres"):
	set(value):
		cancel_variant = value
		_build()
## The confirm button deletes or loses something (a save, progress): it becomes the destructive
## button (red, locked a moment, then HELD to confirm); `confirmed` comes from the hold.
@export var destructive := false:
	set(value):
		destructive = value
		_build()
## Width of the window (base px).
@export_range(80, 300, 1) var width := 150:
	set(value):
		width = value
		_build()


func _init() -> void:
	add_theme_constant_override(&"separation", UIPalette.SPACE_S)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	_build()


func _build() -> void:
	if not is_inside_tree():
		return
	for c in get_children(true):
		if c.get_meta(&"block_part", false):
			c.queue_free()
	custom_minimum_size.x = width
	var head := UIVariant.make_preview(title_variant, title) if title_variant else Label.new()
	head.size_flags_horizontal = Control.SIZE_FILL
	_part(head)
	var body := PanelContainer.new()
	body.set_script(load("res://scripts/ui/components/ui_variant_panel.gd"))
	body.set("variant", body_variant)
	_part(body)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", UIPalette.SPACE_XXL)
	body.add_child(col)
	var msg := Label.new()
	msg.text = message
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if body_variant:
		msg.add_theme_color_override(&"font_color", body_variant.text)
	col.add_child(msg)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override(&"separation", UIPalette.SPACE_L)
	col.add_child(row)
	if not cancel_text.is_empty():
		row.add_child(_button(cancel_text, cancel_variant, cancelled))
	if destructive:
		var d := UIDestructiveButton.new()
		d.text = d.variant.cased(confirm_text) if d.variant else confirm_text
		d.confirmed.connect(func() -> void: confirmed.emit())
		row.add_child(d)
	else:
		row.add_child(_button(confirm_text, confirm_variant, confirmed))


## The title Banner's rect in this window (UIModal centers its X on it). Empty = no banner yet.
func header_band() -> Rect2:
	for c in get_children(true):
		if c.get_meta(&"block_part", false) and not c.is_queued_for_deletion():
			# The banner is the first part (top, y = 0); its minimum height is right even before
			# this box has sorted.
			var h := (c as Control).get_combined_minimum_size().y
			return Rect2(0, 0, size.x, h) if title_variant else Rect2()
	return Rect2()


## The title Banner's text color: UIModal's X takes it (the "on a colored header" state).
func header_ink() -> Color:
	return title_variant.text if title_variant else Color(0, 0, 0, 0)


func _button(text: String, v: UIVariant, sig: Signal) -> Button:
	var b := UIVariant.make_preview(v, text) if v and v.kind == UIVariant.Kind.BUTTON else Button.new()
	if b is Button:
		(b as Button).text = v.cased(text) if v else text
		(b as Button).pressed.connect(func() -> void: sig.emit())
	return b


func _part(node: Control) -> void:
	node.set_meta(&"block_part", true)
	add_child(node, false, Node.INTERNAL_MODE_FRONT)
