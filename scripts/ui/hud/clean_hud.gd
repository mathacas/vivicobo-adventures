class_name CleanHud
extends CanvasLayer
## HUD: water tank, clean % of the whole room and of the floor under the robot, controls hint and
## the scanner speech bubble. Built in code (look: HudStyle); pt-BR player text.
##   show_scan(result)   hide_scan()   (result format: see ScanCard)

const SCAN_ACTION := &"scan"
const LOW_WATER := 20.0

var robot: Robot
## The top-left card (the ToolWheel puts the current-product pill under it).
var card: Control

var _water_bar: ProgressBar
var _water_fill: HudStyle.Squircle
var _water_value: Label
var _water_status: Label
var _floor_chip: PanelContainer
## Wax meter under the room meter, shown on a clean wood floor (human: "embaixo da sala limpa, deck e a
## porcentagem quando eu tô encerando").
var _wax_box: VBoxContainer
var _wax_cap: Label
## Area header caption ("CASA") and the room block's fill (mint = clean, yellow = wax).
var _room_cap: Label
var _sub_fill: HudStyle.Squircle
var _last_patch: FloorPatch
var _wax_value: Label
var _wax_bar: ProgressBar
var _floor_label: Label
var _room_value: Label
var _room_bar: ProgressBar
## Per-kind sub-rows of the current room (human: "cada tipo de sujeira com a sua barrinha"; "???"
## until scanned; replaced by "Encerar" once the room is clean). id -> KindRow; &"__wax" = Encerar.
var _kinds_box: VBoxContainer
var _kind_rows := {}
var _kinds_room := ""  # room the rows belong to (rows pop back in when you change room)
## Dirt kinds the player has scanned (also read from robot.scanner.known).
var seen_kinds := {}
const ROW_H := 24.0
## Label of a dirt kind not scanned yet (same as the scan card).
const UNKNOWN := "???"
## "Encerar" bar: saturated canary yellow (human preferred it over the deep honey);
## only this bar, the wheel and the sonar keep DirtKinds.PRODUCTS cera.
const WAX_BAR := Color("#ffc414")
var hint_bar: HintBar
var _scan_card: ScanCard
var _pad := false


func _ready() -> void:
	var ps := HudStyle.paper()
	ps.content_margin_top = 14  # a little less tall (human)
	card = HudStyle.panel(ps)
	card.position = Vector2(HudStyle.SAFE, HudStyle.SAFE)
	card.custom_minimum_size = Vector2(400, 0)
	# fixed width: long texts clip with "…" instead of stretching the card (human)
	add_child(card)
	var col := HudStyle.stack(true, 6)
	card.add_child(col)

	col.add_child(HudStyle.title("Vivicobô", 48, HudStyle.PURPLE))
	# no tank meter here (human): the tank shows on the robot and the L1 wheel; only its warnings stay
	_water_value = _meter_header(col, "ÁGUA")
	_water_value.get_parent().visible = false
	_water_fill = _fill(HudStyle.WATER)
	_water_bar = _bar(_water_fill)
	_water_bar.visible = false
	col.add_child(_water_bar)
	_water_status = HudStyle.body("", 18, HudStyle.INK_SOFT, 600)
	_water_status.visible = false
	_water_status.clip_text = true
	_water_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(_water_status)
	_room_value = _meter_header(col, "SALA LIMPA")
	_room_cap = _room_value.get_parent().get_child(0)
	_room_bar = _bar(_fill(HudStyle.WATER))  # clean bars in blue (human)
	_room_bar.value = 0.0
	col.add_child(_room_bar)
	# the room you are in, indented under its area (human: "embaixo da área externa, identado, o deck")
	var indent := MarginContainer.new()
	indent.add_theme_constant_override(&"margin_left", 22)
	indent.add_theme_constant_override(&"margin_top", 4)
	col.add_child(indent)
	_wax_box = VBoxContainer.new()
	_wax_box.add_theme_constant_override(&"separation", 4)
	_wax_box.visible = false
	indent.add_child(_wax_box)
	_wax_value = _meter_header(_wax_box, "")
	_wax_cap = _wax_value.get_parent().get_child(0)
	_wax_value.add_theme_font_size_override(&"font_size", 24)  # smaller than the area: it sits under it
	_wax_cap.add_theme_font_size_override(&"font_size", 16)
	_wax_cap.clip_text = true
	_wax_cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sub_fill = _fill(HudStyle.WATER)
	_wax_bar = _bar(_sub_fill)
	_wax_bar.custom_minimum_size.y = 16
	_wax_bar.value = 0.0
	_wax_box.add_child(_wax_bar)
	_kinds_box = VBoxContainer.new()
	_kinds_box.add_theme_constant_override(&"separation", 0)
	_wax_box.add_child(_kinds_box)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	col.add_child(gap)
	_floor_chip = HudStyle.panel(HudStyle.box(HudStyle.LAVENDER, 999, 16, 6))
	_floor_chip.size_flags_horizontal = Control.SIZE_FILL
	_floor_chip.visible = false
	col.add_child(_floor_chip)
	_floor_label = HudStyle.body("", 20, HudStyle.PURPLE_DEEP, 600)
	_floor_label.clip_text = true
	_floor_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_floor_chip.add_child(_floor_label)

	hint_bar = HintBar.new()
	hint_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint_bar.offset_bottom = -HudStyle.SAFE
	add_child(hint_bar)
	hint_bar.has_scan = InputMap.has_action(SCAN_ACTION)
	if Input.get_connected_joypads().size() > 0:
		hint_bar.use_pad(Input.get_connected_joypads()[0])

	_scan_card = ScanCard.new()
	add_child(_scan_card)


## Scanner speech bubble over result.point. Stays a few seconds or until the next scan.
func show_scan(result: Dictionary) -> void:
	hint_bar.has_scan = true
	var k: StringName = result.get("kind", &"")
	if k != &"":
		seen_kinds[k] = true
	_scan_card.present(result)


func hide_scan() -> void:
	_scan_card.dismiss()


## The controls hint follows the last device used (keyboard/mouse or the pad in hand).
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		hint_bar.use_pad(event.device)
	elif event is InputEventKey or event is InputEventMouseButton:
		hint_bar.use_keys()


func _process(_delta: float) -> void:
	if robot == null:
		return
	# the tank meter follows the product picked on the L1 wheel (its name and colour)
	var pinfo: Array = DirtKinds.PRODUCTS[robot.product]
	(_water_value.get_parent().get_child(0) as Label).text = (pinfo[0] as String).to_upper()
	var water := robot.water / robot.water_max * 100.0
	_water_bar.value = water
	_water_value.text = "%d%%" % roundi(water)
	_water_fill.bottom = HudStyle.PEACH if water <= LOW_WATER else (pinfo[1] as Color)
	_water_fill.top = _water_fill.bottom.lightened(0.45)
	var status := ""
	if robot.water <= 0.0:
		status = "%s acabou! Volte pra base" % DirtKinds.PRODUCTS[robot.product][0]
	elif robot.mopping:
		status = "Encerando…" if robot.product == &"cera" else "Passando %s…" % (DirtKinds.PRODUCTS[robot.product][0] as String).to_lower()
	_water_status.text = status
	_water_status.visible = not status.is_empty()

	# area you are in (Casa / Área externa) with its %, and the room under the robot indented below
	# with its own bar; the room bar turns to wax on clean wood (human). The last ones stay while
	# the robot is between floors.
	var here := robot.patch_here
	if here:
		_last_patch = here
	var cur := _last_patch
	var area := cur.area if cur else ""
	var total := 0.0
	var n := 0
	var room_sum := 0.0
	var room_n := 0
	var wax_sum := 0.0
	var waxing := cur != null and (cur.wants_wax() or cur.waxed)
	var kinds := {}  # kind -> [left, initial] summed over the room's patches
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if p.area != area:
			continue
		total += p.clean_fraction()
		n += 1
		if cur and p.display_name == cur.display_name:
			room_sum += p.clean_fraction()
			wax_sum += p.wax_fraction()
			room_n += 1
			var ka := p.kind_amounts()
			for k: StringName in ka:
				var acc: Array = kinds.get(k, [0.0, 0.0])
				acc[0] += ka[k][0]
				acc[1] += ka[k][1]
				kinds[k] = acc
	var room := total / maxf(n, 1)
	_room_cap.text = "SALA LIMPA" if area.is_empty() else area.to_upper()
	_room_bar.value = room * 100.0
	_room_value.text = "%d%%" % roundi(room * 100.0)
	_floor_chip.visible = false
	_wax_box.visible = cur != null and not area.is_empty()
	if _wax_box.visible:
		var v := room_sum / maxf(room_n, 1)
		_wax_cap.text = cur.display_name.to_upper()
		_wax_bar.value = lerpf(_wax_bar.value, v * 100.0, 0.25)  # eases in, no jumps
		_wax_value.text = "%d%%" % roundi(v * 100.0)
		_update_kind_rows(cur.area + "/" + cur.display_name, kinds, waxing, wax_sum / maxf(room_n, 1))
	elif not _kind_rows.is_empty():
		_update_kind_rows("", {}, false, 0.0)
	card.reset_size()  # shrinks back when sub-rows fold away


## Sub-rows under the current room: one per dirt kind still in it (name or "???" until scanned; poeira is known from the start: you drive over it), or
## one yellow "Encerar" row once the room is clean wood. Rows pop in/out (KindRow).
func _update_kind_rows(room: String, kinds: Dictionary, waxing: bool, wax: float) -> void:
	if room != _kinds_room:
		_kinds_room = room
		for id: StringName in _kind_rows.keys():
			_kind_rows[id].fold()
		_kind_rows.clear()
	var want := {}  # id -> [label, fraction, color]
	if waxing:
		want[&"__wax"] = ["Encerar", wax, WAX_BAR]
	else:
		var known: Dictionary = robot.scanner.known if robot.scanner else {}
		for k: StringName in DirtKinds.KINDS:  # fixed order
			if not kinds.has(k):
				continue
			var a: Array = kinds[k]
			if a[0] <= 0.0:
				continue  # this kind is all gone: its row folds away
			var label: String = DirtKinds.KINDS[k]["name"] if (k == &"poeira" or seen_kinds.has(k) or known.has(k)) else UNKNOWN
			want[k] = [label, clampf(1.0 - a[0] / a[1], 0.0, 1.0), HudStyle.WATER]
	for id: StringName in _kind_rows.keys():
		if not want.has(id):
			_kind_rows[id].fold()
			_kind_rows.erase(id)
	var i := 0
	for id: StringName in want:
		var row: KindRow = _kind_rows.get(id)
		if row == null:
			row = KindRow.new(want[id][2])
			_kinds_box.add_child(row)
			_kind_rows[id] = row
			row.pop(i * 0.06)
		_kinds_box.move_child(row, i)
		row.set_info(want[id][0], want[id][1])
		i += 1


## One sub-row: name (or "???"), a slim bar and the %. Its height eases open with an overshoot and the
## content pops in; fold() squashes it away and frees it.
class KindRow extends Control:
	var _inner: HBoxContainer
	var _name: Label
	var _bar: ProgressBar
	var _value: Label
	var _tw: Tween

	func _init(color: Color) -> void:
		custom_minimum_size.y = 0.0
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_inner = HudStyle.stack(false, 8)
		_inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_inner.offset_top = 4
		_inner.modulate.a = 0.0
		add_child(_inner)
		_name = HudStyle.body("", 15, HudStyle.INK_SOFT, 700)
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name.clip_text = true
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_inner.add_child(_name)
		_bar = ProgressBar.new()
		_bar.custom_minimum_size = Vector2(130, 10)
		_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_bar.show_percentage = false
		_bar.step = 0.1
		_bar.value = 0.0
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill := HudStyle.box(color, 5)
		fill.top = color.lightened(0.45)
		_bar.add_theme_stylebox_override(&"background", HudStyle.box(HudStyle.TRACK, 5))
		_bar.add_theme_stylebox_override(&"fill", fill)
		_inner.add_child(_bar)
		_value = HudStyle.body("0%", 15, HudStyle.INK, 700)
		_value.custom_minimum_size.x = 42
		_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_inner.add_child(_value)

	func set_info(text: String, frac: float) -> void:
		if _name.text != text:
			var reveal := _name.text == CleanHud.UNKNOWN
			_name.text = text
			if reveal:  # just scanned: the real name pops (squash, overshoot, settle)
				_name.pivot_offset = Vector2(0, _name.size.y * 0.5)
				var t := _name.create_tween()
				t.tween_property(_name, ^"scale", Vector2(1.25, 0.8), 0.08).set_ease(Tween.EASE_OUT)
				t.tween_property(_name, ^"scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_name.add_theme_color_override(&"font_color", HudStyle.PURPLE if text == CleanHud.UNKNOWN else HudStyle.INK_SOFT)
		_bar.value = lerpf(_bar.value, frac * 100.0, 0.25)  # eases in, no jumps
		_value.text = "%d%%" % roundi(frac * 100.0)

	## Opens: height eases out past full and settles, content fades in with a little stretch.
	func pop(delay: float) -> void:
		_inner.pivot_offset = Vector2(0, CleanHud.ROW_H * 0.5)
		_inner.scale = Vector2(0.85, 1.2)
		_tw = create_tween().set_parallel()
		_tw.tween_property(self, ^"custom_minimum_size:y", CleanHud.ROW_H, 0.4).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tw.tween_property(_inner, ^"modulate:a", 1.0, 0.2).set_delay(delay + 0.05)
		_tw.tween_property(_inner, ^"scale", Vector2.ONE, 0.45).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	## Closes: a tiny lift (anticipation), then squashes shut and frees itself.
	func fold() -> void:
		if _tw:
			_tw.kill()
		_inner.pivot_offset = Vector2(0, size.y * 0.5)
		_tw = create_tween()
		_tw.tween_property(_inner, ^"scale", Vector2(1.04, 1.1), 0.08).set_ease(Tween.EASE_OUT)
		_tw.set_parallel()
		_tw.chain().tween_property(_inner, ^"scale", Vector2(1.1, 0.0), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_tw.tween_property(_inner, ^"modulate:a", 0.0, 0.18)
		_tw.tween_property(self, ^"custom_minimum_size:y", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_tw.chain().tween_callback(queue_free)



## Caption on the left, big number on the right; returns the number.
func _meter_header(parent: Control, caption: String) -> Label:
	var row := HudStyle.stack(false, 8)
	parent.add_child(row)
	var cap := HudStyle.body(caption, 18, HudStyle.INK_SOFT, 700)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(cap)
	var value := HudStyle.title("0%", 32, HudStyle.INK)
	row.add_child(value)
	return value


## Bar fill with a glossy top edge (vinyl toy).
func _fill(color: Color) -> HudStyle.Squircle:
	var s := HudStyle.box(color, 11)
	s.top = color.lightened(0.45)
	return s


func _bar(fill: HudStyle.Squircle) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 22)
	b.show_percentage = false
	b.step = 0.1
	b.value = 100.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override(&"background", HudStyle.box(HudStyle.TRACK, 11))
	b.add_theme_stylebox_override(&"fill", fill)
	return b
