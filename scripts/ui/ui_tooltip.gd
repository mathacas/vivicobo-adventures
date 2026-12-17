class_name UITooltip
extends RefCounted
## Tooltip of the design system: small pixel font (Mercadola Small at 2x = 14, pixel perfect),
## wrapped to MAX_WIDTH so long texts become a few short lines. Box: "popup" piece of the skin
## (theme TooltipPanel); text: theme type UITooltipLabel.
## Components use it from _make_custom_tooltip(); any Control can do the same:
##   func _make_custom_tooltip(for_text: String) -> Object: return UITooltip.make(self, for_text)

## Widest line (screen px) before the text wraps.
const MAX_WIDTH := 110


static func make(owner: Control, text: String) -> Control:
	if text.is_empty():
		return null
	var label := Label.new()
	label.theme_type_variation = &"UITooltipLabel"
	label.text = text
	var font := owner.get_theme_font(&"font", &"UITooltipLabel")
	var font_size := owner.get_theme_font_size(&"font_size", &"UITooltipLabel")
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if w > MAX_WIDTH:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = MAX_WIDTH
	if UISkin.flat == null:
		label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return label
	var k := owner.get_global_transform_with_canvas().get_scale().y
	return _scaled(owner, label, font, font_size, k) if k > 1.01 else label


## A skin (rule 79): Godot's tooltip window is not inside the owner's scaled frame (it draws at
## 1x), so the tooltip scales itself by the owner's on-screen scale `k`: font size and its trims,
## wrap width, and its own box (the skin's popup, shadow included); the window's box is emptied.
static func _scaled(owner: Control, label: Label, font: Font, font_size: int, k: float) -> Control:
	label.add_theme_font_size_override(&"font_size", roundi(font_size * k))
	var v := font as FontVariation
	if v:
		var f := v.duplicate() as FontVariation
		f.spacing_top = roundi(v.spacing_top * k)
		f.spacing_bottom = roundi(v.spacing_bottom * k)
		label.add_theme_font_override(&"font", f)
	label.add_theme_constant_override(&"line_spacing",
			roundi(owner.get_theme_constant(&"line_spacing", &"UITooltipLabel") * k))
	if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		label.custom_minimum_size.x = roundi(MAX_WIDTH * k)
	var src := owner.get_theme_stylebox(&"panel", &"TooltipPanel")
	var flat_box: Variant = UISkin.flat.call(&"style_for", "popup", Color.WHITE)
	var box := (flat_box as StyleBoxFlat).duplicate() as StyleBoxFlat if flat_box is StyleBoxFlat else StyleBoxFlat.new()
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_content_margin(side, roundf((src.get_margin(side) if src else 2.0) * k))
	for c in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_LEFT, CORNER_BOTTOM_RIGHT]:
		box.set_corner_radius(c, roundi(box.get_corner_radius(c) * k))
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_border_width(side, roundi(box.get_border_width(side) * k))
	var tokens: Variant = UISkin.flat.get(&"tokens")
	var shadow := Vector2.ZERO
	if tokens is Resource:
		shadow = ((tokens as Resource).get(&"shadow_offset") as Vector2) * k
		box.shadow_color = (tokens as Resource).get(&"shadow_color")
		box.shadow_offset = shadow
		box.shadow_size = 1  # 0 draws no shadow; 1 = a solid one with a soft px.
	box.anti_aliasing_size = 0.6
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", box)
	card.add_child(label)
	var room := MarginContainer.new()  # Room for the shadow inside the window.
	room.add_theme_constant_override(&"margin_right", ceili(maxf(shadow.x, 0.0)))
	room.add_theme_constant_override(&"margin_bottom", ceili(maxf(shadow.y, 0.0)))
	room.add_child(card)
	room.tree_entered.connect(func() -> void:
		var win := room.get_parent() as Window
		if win:
			win.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new()), CONNECT_ONE_SHOT)
	return room


## RULE (feedback round 3): a tooltip CARD (UIHoverCard, UISkillTip) never opens by itself. It
## shows while its target is pointed (mouse over or focus) and hides when it leaves. `on_show`
## (optional) gets the target, to fill the card for it.
static func attach(card: Control, target: Control, on_show := Callable()) -> void:
	var show_it := func() -> void:
		if on_show.is_valid():
			on_show.call(target)
		card.show()
	var hide_it := func() -> void:
		var over := target.get_global_rect().has_point(target.get_global_mouse_position())
		if not target.has_focus() and not over:
			card.hide()
	target.mouse_entered.connect(show_it)
	target.focus_entered.connect(show_it)
	target.mouse_exited.connect(hide_it)
	target.focus_exited.connect(hide_it)


## Content-sized card: as wide as its widest line, at most `max_width` (base px, box included).
## Wrapping labels (autowrap) count with their one-line width; they wrap only past the cap.
static func fit_width(card: Control, max_width: int) -> void:
	var box := card.get_theme_stylebox(&"panel")
	var sides := int(box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)) if box else 0
	card.custom_minimum_size.x = 0
	var want := 0.0
	for l in card.find_children("*", "Label", true, false):
		var label := l as Label
		if not label.visible:
			continue
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			var font := label.get_theme_font(&"font")
			var line := 0.0
			for part in label.text.split("\n"):
				line = maxf(line, font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1,
						label.get_theme_font_size(&"font_size")).x)
			want = maxf(want, ceilf(line))
	var rows := card.get_combined_minimum_size().x - sides
	card.custom_minimum_size.x = mini(int(maxf(want, rows)) + sides, max_width)
	card.size = Vector2.ZERO  # Shrink back to the minimum (it may have been wider).
