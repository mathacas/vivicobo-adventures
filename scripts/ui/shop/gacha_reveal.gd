class_name GachaReveal
extends Control
## The gacha shop and reveal (hub machine): pick a box tier (price and odds on the card), a parcel drops, wobbles with
## anticipation and squash, light leaks in the rarity colour and the flaps pop open with a confetti/sparkle burst;
## then "Você ganhou X!" with the item on a mini robot (the customizer's preview rig). A Caixinha has 3 items, shown
## one after another; confirm during the opening skips the animation. Standalone UI scene (scenes/ui/gacha_reveal.tscn).
## The roll is Economy.roll_box (BoxTable odds; it grants and saves before any animation: quitting midway never loses the item).
## The price is spent here and the refund paid back.
## Molds: DSMolds.box_card, card, rarity_chip, menu_button, price_tag, CoinCounter, HintBar.

signal closed
signal opened(items: Array)
signal equip_requested(item: Dictionary)

enum Stage { PICK, OPENING, REVEAL }

const REPEAT_FIRST := 0.38
const REPEAT_EVERY := 0.12
const CARD_W := 520.0
const CARD_H := 640.0
const BURST_COUNT := {&"comum": 12, &"raro": 20, &"epico": 32, &"lendario": 48}
const YAW0 := PI + deg_to_rad(32.0)

var stage := Stage.PICK
var sel := 0              ## box tier index in BoxTable.ORDER
var items: Array = []     ## the items of the box being opened
var item_i := 0
var reveal_sel := 0       ## 0 Equipar, 1 OK
var speed := 1.0          ## tests raise it
var last_refund := 0
var hold: DSMolds.HoldButton  ## "Comprar e abrir" under the cards
var embedded := false  ## inside the Loja (its tab strip sits above)
var eco: Node  ## the Economy autoload (by path: scripts compile without the autoload being registered)

var _veil: ColorRect
var _stage_box: Control   ## everything of the current stage; rebuilt on every stage change
var _hints: PauseMenu.MenuHints
var _msg: Label
var _seq: Tween
var _parcel: Control      ## the 3D box (BoxStage) during the opening
var refund_slots := 0     ## box slots with nothing new left: each one gets its own refund card after the items
var refund_each := 0
var _fly: Array[Control] = []
var _preview: ItemPreview
var _reveal_card: PanelContainer
var _repeat_t := 0.0


## The cardboard parcel (drawn, so it squashes and its flaps open): body, tape, two flaps and a glow that leaks out.
class ParcelBox extends Control:
	var open := 0.0:   ## 0 shut .. 1 flaps wide open
		set(v):
			open = v
			queue_redraw()
	var glow := 0.0:   ## light leaking from the seam / beam above
		set(v):
			glow = v
			queue_redraw()
	var tint := HudStyle.PURPLE
	var tape := HudStyle.PAPER

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var top := h * 0.38
		var body := HudStyle.PEACH.darkened(0.28)
		if glow > 0.0:  # the beam above the open box, and the seam light
			var a := glow * 0.55
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.18, top), Vector2(w * 0.82, top), Vector2(w * 1.15, -h * 0.9), Vector2(-w * 0.15, -h * 0.9)]), Color(tint, a * open))
			draw_rect(Rect2(w * 0.1, top - 4.0, w * 0.8, 8.0), Color(tint, minf(glow * 1.4, 1.0)))
		draw_style_box(HudStyle.box(body, 14), Rect2(w * 0.1, top, w * 0.8, h - top))
		draw_style_box(HudStyle.box(body.darkened(0.12), 14), Rect2(w * 0.1, h - 14.0, w * 0.8, 14.0))
		draw_style_box(HudStyle.box(tape, 4), Rect2(w * 0.5 - w * 0.07, top, w * 0.14, h - top - 10.0))
		var fw := w * 0.4
		var fh := h * 0.2
		var ang := open * deg_to_rad(105.0)
		draw_set_transform(Vector2(w * 0.1, top), -ang)  # left flap, hinged on the body's top-left edge
		draw_style_box(HudStyle.box(body.lightened(0.1), 8), Rect2(0.0, -fh, fw, fh))
		draw_set_transform(Vector2(w * 0.9, top), ang)
		draw_style_box(HudStyle.box(body.lightened(0.1), 8), Rect2(-fw, -fh, fw, fh))
		draw_set_transform(Vector2.ZERO, 0.0)
		if open < 0.2:  # tape across the closed flaps
			draw_style_box(HudStyle.box(tape, 4), Rect2(w * 0.5 - w * 0.07, top - fh, w * 0.14, fh))


## A mini robot on its own transparent world (the customizer's preview rig, smaller): `show_item` puts the item on it.
class ItemPreview extends SubViewportContainer:
	var model: RobotModel
	var _turn: Node3D
	var _t := 0.0

	func _init() -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(440, 330)
		var vp := SubViewport.new()
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		add_child(vp)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = HudStyle.LAVENDER
		env.ambient_light_energy = 0.9
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		var key := DirectionalLight3D.new()
		key.rotation_degrees = Vector3(-42, 28, 0)
		key.light_color = Color(1.0, 0.91, 0.77)
		key.light_energy = 1.2
		vp.add_child(key)
		var rim := DirectionalLight3D.new()
		rim.rotation_degrees = Vector3(-20, 205, 0)
		rim.light_color = Color(0.75, 0.89, 1.0)
		rim.light_energy = 0.7
		vp.add_child(rim)
		_turn = Node3D.new()
		vp.add_child(_turn)
		model = RobotModel.new()
		_turn.add_child(model)
		var cam := Camera3D.new()
		cam.fov = 28.0
		var d := 1.05
		cam.position = Vector3(0.0, 0.1 + d * sin(deg_to_rad(28.0)), d * cos(deg_to_rad(28.0)))
		vp.add_child(cam)
		cam.look_at_from_position(cam.position, Vector3(0.0, 0.1, 0.0))
		_turn.rotation.y = GachaReveal.YAW0

	func show_item(item: Dictionary) -> void:
		var base: Color = RobotModel.BODY_COLORS[&"roxo"][0]
		match item.kind:
			"acc":
				model.set_body(base, &"plastico", &"lisa")
				model.set_accessory(item.slot, item.id)
			"fin":
				model.set_body(base, item.id, &"lisa")
			"pat":
				model.set_body(base, &"plastico", item.id)

	func _process(delta: float) -> void:
		_t += delta
		_turn.rotation.y = GachaReveal.YAW0 + deg_to_rad(14.0) * sin(_t * 0.9)  # a gentle sway keeps it alive


func _enter_tree() -> void:
	eco = get_node("/root/Economy")


func _ready() -> void:
	GameInput.ensure()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_veil = ColorRect.new()
	_veil.color = Color(HudStyle.NIGHT, 0.82)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	_stage_box = Control.new()
	_stage_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage_box)
	CoinCounter.shared()  # the ONE wallet (persistent, on its own top layer): never a copy per menu
	_hints = PauseMenu.MenuHints.new()
	_hints.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints.offset_bottom = -HudStyle.SAFE
	add_child(_hints)
	if not Input.get_connected_joypads().is_empty():
		_hints.use_pad(Input.get_connected_joypads()[0])
	_show_pick()


# ------------------------------------------------------------------ data
func tier() -> StringName:
	return BoxTable.ORDER[sel]


## "" when the box can be opened now, else why not (pt-BR, shown to the player).
func blocked(t: StringName) -> String:
	var box: Dictionary = BoxTable.BOXES[t]
	if box.has("needs") and not eco.owns(box.needs):
		return "Termine a Fase 1"
	var price: int = box.price
	if eco.coins < price:
		return "Faltam %d Vivico Tokens" % (price - eco.coins)
	return ""


func _roll(t: StringName) -> Dictionary:
	return eco.roll_box(t)  # grants and saves by itself, returns {items, refund}


# ------------------------------------------------------------------ stages
func _clear_stage() -> void:
	if _seq:
		_seq.kill()
	for c in _stage_box.get_children():
		_stage_box.remove_child(c)
		c.queue_free()
	_parcel = null
	_preview = null
	_reveal_card = null


func _show_pick() -> void:
	_clear_stage()
	stage = Stage.PICK
	var col := HudStyle.stack(true, 18)
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	_stage_box.add_child(col)
	var title := HudStyle.title("Caixas", 64, HudStyle.PAPER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var row := HudStyle.stack(false, 24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	for i in BoxTable.ORDER.size():
		var t: StringName = BoxTable.ORDER[i]
		var box: Dictionary = BoxTable.BOXES[t]
		var art := ParcelBox.new()
		art.tape = [HudStyle.PAPER, HudStyle.PURPLE, HudStyle.RARITY[&"lendario"]][i]
		var locked: bool = box.has("needs") and not eco.owns(box.needs)
		var c := DSMolds.box_card(art, box.name, box.count, box.odds, box.price, eco.coins >= int(box.price), i == sel, "Termine a Fase 1" if locked else "")
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.gui_input.connect(_card_input.bind(i))
		c.mouse_entered.connect(_hover.bind(i))
		c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
		row.add_child(c)
		if i == sel:
			c.scale = Vector2(0.96, 0.96)
			c.create_tween().tween_property(c, ^"scale", Vector2(1.04, 1.04), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var why := blocked(tier())
	hold = DSMolds.HoldButton.new("Comprar e abrir", true)  # buying is irreversible: hold accept
	hold.custom_minimum_size.x = 440.0
	hold.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hold.confirmed.connect(open_selected)
	if why != "":
		hold.modulate.a = 0.5
	col.add_child(hold)
	_msg = HudStyle.body(why, 24, HudStyle.PAPER, 600)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_msg)


## Buys and rolls the selected box, then plays the opening. Returns false (with a message) when it cannot.
func open_selected() -> bool:
	if stage != Stage.PICK:
		return false
	var t := tier()
	var why := blocked(t)
	if why != "":
		_msg.text = why
		UiSfx.play(&"locked")
		return false
	var box: Dictionary = BoxTable.BOXES[t]
	if not eco.spend(int(box.price)):
		return false
	var res := _roll(t)
	items = res.items
	last_refund = int(res.get("refund", 0))
	refund_each = int(box.price) / int(box.count)
	refund_slots = int(box.count) - items.size() if last_refund > 0 else 0
	if last_refund > 0:
		eco.earn("gacha", StringName("refund_%d" % Time.get_ticks_msec()), last_refund, &"refund")
	UiSfx.play(&"purchase")
	opened.emit(items)
	_play(t)  # a fully refunded box opens too: its slots show as refund cards (never vanish)
	return true


## The opening, in beats (Disney): 1 the box drops and lands squashed; 2 anticipation: it shakes, stronger per tier, light leaking
## from the seam; 3 it crouches (squash); 4 the lid pops up and spins with overshoot while the box stretches; light burst +
## confetti + sparkles scaled by the best rarity drawn; 5 the items fly out; then the first card.
func _play(t: StringName) -> void:
	_clear_stage()
	stage = Stage.OPENING
	var best := &"comum"
	for it in items:
		if BoxTable.rarity_index(it.rarity) > BoxTable.rarity_index(best):
			best = it.rarity
	var color: Color = HudStyle.RARITY[best]
	var ti := maxi(BoxTable.ORDER.find(t), 0)
	var k := 1.0 + ti * 0.5  # shake strength per tier
	var bx := BoxStage.new(t)
	_parcel = bx
	var rest := Vector2(960.0 - BoxStage.SIZE.x * 0.5, 540.0 - BoxStage.SIZE.y * 0.5)
	bx.position = Vector2(rest.x, -BoxStage.SIZE.y - 40.0)
	_stage_box.add_child(bx)
	var d := 1.0 / speed
	UiSfx.play(&"gacha_shake")
	_seq = create_tween()
	# 1: drop (ease-in: gravity), land squashed, rebound
	_seq.tween_property(bx, ^"position:y", rest.y, 0.36 * d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_seq.tween_property(bx, ^"squash", Vector2(1.28, 0.72), 0.07 * d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_seq.tween_property(bx, ^"squash", Vector2(0.93, 1.1), 0.1 * d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_seq.tween_property(bx, ^"squash", Vector2.ONE, 0.14 * d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_seq.tween_interval(0.1 * d)
	# 2: anticipation: the shake builds (ease-in), the seam glows
	_seq.tween_property(bx, ^"shake", k, 0.55 * d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_seq.parallel().tween_property(bx, ^"glow", 0.6 + 0.2 * ti, 0.55 * d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_seq.tween_callback(UiSfx.play.bind(&"gacha_shake"))
	# 3: crouch
	_seq.tween_property(bx, ^"shake", 0.0, 0.08 * d)
	_seq.parallel().tween_property(bx, ^"squash", Vector2(1.16, 0.82), 0.1 * d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# 4: the pop
	_seq.tween_callback(_pop.bind(color, best))
	_seq.tween_property(bx, ^"squash", Vector2(0.9, 1.18), 0.08 * d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_seq.parallel().tween_property(bx, ^"lid_lift", 1.0, 0.36 * d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_seq.parallel().tween_property(bx, ^"lid_spin", TAU * 1.5, 0.5 * d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_seq.tween_property(bx, ^"squash", Vector2.ONE, 0.2 * d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_seq.tween_property(bx, ^"lid_lift", 1.25, 0.3 * d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 5: the items fly out of the open box
	_seq.tween_callback(_fly_out.bind(color, best))
	_seq.tween_interval(0.7 * d)
	_seq.tween_callback(_show_reveal.bind(0, true))


func _box_center() -> Vector2:
	return _parcel.position + BoxStage.SIZE * Vector2(0.5, 0.42) if _parcel else Vector2(960.0, 500.0)


func _pop(color: Color, rarity: StringName) -> void:
	if _parcel == null:
		return
	UiSfx.play(&"gacha_open")
	UiSfx.rarity(BoxTable.rarity_index(rarity))
	var n: int = BURST_COUNT[rarity]
	(_parcel as BoxStage).burst(color, n)  # 3D light flash + confetti
	_flash(_box_center(), color, 0.5 + 0.25 * BoxTable.rarity_index(rarity))  # the 2D light burst
	ShopFx.burst(_stage_box, _box_center(), [color, HudStyle.PAPER, color.lightened(0.4), HudStyle.PEACH], n, 340.0)


## A soft radial flash (additive) that blooms out of the box and fades: bigger for rarer draws.
func _flash(at: Vector2, color: Color, strength: float) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(color.lightened(0.5), 1.0))
	g.set_color(1, Color(color, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	var r := TextureRect.new()
	r.texture = gt
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var px := 720.0 * strength + 240.0
	r.size = Vector2(px, px)
	r.pivot_offset = r.size * 0.5
	r.position = at - r.size * 0.5
	r.scale = Vector2(0.3, 0.3)
	r.modulate.a = 0.95
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	r.material = mat
	_stage_box.add_child(r)
	_stage_box.move_child(r, 0)  # behind the box: the glow halos it instead of washing it out
	var tw := r.create_tween().set_parallel(true)
	tw.tween_property(r, ^"scale", Vector2(1.25, 1.25), 0.45 / speed).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, ^"modulate:a", 0.0, 0.5 / speed).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(r.queue_free)


## The prizes leave the box as glowing stars (one per card, rarity colour) on high arcs and fade into the reveal.
func _fly_out(color: Color, _rarity: StringName) -> void:
	var from := _box_center()
	var n := items.size() + refund_slots
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in n:
		var col: Color = HudStyle.RARITY[items[i].rarity] if i < items.size() else HudStyle.RARITY[&"comum"]
		var s := DSMolds.icon(ShopFx.SPARK, 64.0, col)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.pivot_offset = s.custom_minimum_size * 0.5
		s.position = from - s.custom_minimum_size * 0.5
		s.scale = Vector2(0.2, 0.2)
		_stage_box.add_child(s)
		var side := (float(i) - (n - 1) * 0.5) * 150.0
		var apex := from + Vector2(side + rng.randf_range(-30.0, 30.0), -230.0 - rng.randf_range(0.0, 60.0)) - s.custom_minimum_size * 0.5
		var t := s.create_tween()
		t.tween_property(s, ^"scale", Vector2(1.3, 1.3), 0.1 / speed).set_delay(0.08 * i / speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(s, ^"position", apex, 0.5 / speed).set_delay(0.08 * i / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(s, ^"rotation", rng.randf_range(-1.5, 1.5), 0.5 / speed).set_delay(0.08 * i / speed)
		t.tween_property(s, ^"modulate:a", 0.0, 0.2 / speed)
		t.tween_callback(s.queue_free)


## Shows item `i`: rarity chip, "NOVO", the mini robot wearing it, its name and the two buttons.
func _show_reveal(i: int, after_box := false) -> void:
	var total := items.size() + refund_slots
	if i >= total:
		_show_pick()
		return
	var box_node := _parcel
	if _seq:
		_seq.kill()
	for c in _stage_box.get_children():
		if c != box_node:
			c.queue_free()
	if box_node:  # the empty parcel sinks away
		var gone := box_node
		gone.create_tween().tween_property(gone, ^"modulate:a", 0.0, 0.25 / speed)
		gone.create_tween().tween_callback(gone.queue_free).set_delay(0.3 / speed)
		_parcel = null
	stage = Stage.REVEAL
	item_i = i
	reveal_sel = 0
	var is_refund := i >= items.size()
	var it: Dictionary = items[i] if not is_refund else {}
	var card := DSMolds.card(CARD_W, CARD_H)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.offset_left = -CARD_W * 0.5
	card.offset_right = CARD_W * 0.5
	card.offset_top = -CARD_H * 0.5
	card.offset_bottom = CARD_H * 0.5
	_stage_box.add_child(card)
	_reveal_card = card
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	var col := HudStyle.stack(true, 6)
	card.add_child(col)
	var head := HudStyle.stack(false, 8)
	var cap := HudStyle.body("Você ganhou", 24, HudStyle.INK_SOFT, 600)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(cap)
	if total > 1:  # "1/3, 2/3, 3/3" while a multi-item box opens
		var cnt := DSMolds.chip("%d/%d" % [i + 1, total], HudStyle.LAVENDER, HudStyle.PURPLE_DEEP)
		cnt.name = "Counter"
		head.add_child(cnt)
	col.add_child(head)
	if is_refund:
		_fill_refund_card(col)
		_pop_card(card, i)
		return
	var name_l := HudStyle.title("%s!" % it.name, 46, HudStyle.INK)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	col.add_child(name_l)
	var chips := HudStyle.stack(false, 10)
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_child(DSMolds.rarity_chip(it.rarity, BoxTable.RARITY_NAMES[it.rarity]))
	var new_chip := HudStyle.panel(HudStyle.box(HudStyle.MINT, 999, 14, 3))
	new_chip.add_child(HudStyle.title("NOVO", 20, HudStyle.INK))
	new_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chips.add_child(new_chip)
	col.add_child(chips)
	_preview = ItemPreview.new()
	_preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_preview)
	_preview.show_item(it)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	for k in 2:
		var b := DSMolds.menu_button(["Equipar", "OK"][k], k == reveal_sel)
		b.name = "Btn%d" % k
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.gui_input.connect(_reveal_input.bind(k))
		b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
		col.add_child(b)
	_pop_card(card, i)
	if not after_box:
		ShopFx.burst(_stage_box, Vector2(960.0, 330.0), [HudStyle.RARITY[it.rarity], HudStyle.PAPER], BURST_COUNT[it.rarity], 260.0)


## The card pops in: anticipation dip, overshoot, settle.
func _pop_card(card: Control, _i: int) -> void:
	card.modulate.a = 0.0
	card.scale = Vector2(0.6, 0.6)
	var t := card.create_tween()
	t.tween_property(card, ^"modulate:a", 1.0, 0.1 / speed)
	t.parallel().tween_property(card, ^"scale", Vector2(1.08, 1.08), 0.16 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(card, ^"scale", Vector2.ONE, 0.2 / speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A slot with nothing new left: its own card (never vanishes): "Já tem tudo dessa raridade" and the Tokens that came back.
func _fill_refund_card(col: VBoxContainer) -> void:
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	var big := DSMolds.token_icon(150)
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(big)
	var t := HudStyle.title("Já tem tudo dessa raridade", 34, HudStyle.INK)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	var amt := HudStyle.stack(false, 8)
	amt.alignment = BoxContainer.ALIGNMENT_CENTER
	amt.add_child(HudStyle.title("+%d" % refund_each, 56, HudStyle.PURPLE_DEEP))
	amt.add_child(DSMolds.token_icon(48))
	col.add_child(amt)
	var fill2 := Control.new()
	fill2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill2)
	var b := DSMolds.menu_button("OK", true)
	b.name = "Btn0"
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.gui_input.connect(_reveal_input.bind(0))
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	col.add_child(b)
	UiSfx.play(&"token")
	ShopFx.burst(_stage_box, Vector2(960.0, 330.0), [HudStyle.RARITY[&"lendario"], HudStyle.PAPER], 18, 240.0)


func _is_refund_card() -> bool:
	return stage == Stage.REVEAL and item_i >= items.size()


func _repaint_reveal() -> void:
	if _reveal_card == null:
		return
	var col := _reveal_card.get_child(0)
	if _is_refund_card():
		return  # one OK button, always selected
	for k in 2:
		var old := col.get_node("Btn%d" % k)
		old.name = "old%d" % k  # free the name FIRST: a clash made the new button "@Btn0@n", so every repaint added more (human: buttons kept spawning)
		old.queue_free()
		var nb := DSMolds.menu_button(["Equipar", "OK"][k], k == reveal_sel)
		nb.name = "Btn%d" % k
		nb.mouse_filter = Control.MOUSE_FILTER_STOP
		nb.gui_input.connect(_reveal_input.bind(k))
		nb.resized.connect(func() -> void: nb.pivot_offset = nb.size * 0.5)
		col.add_child(nb)
	col.move_child(col.get_node("Btn0"), col.get_child_count() - 2)
	col.move_child(col.get_node("Btn1"), col.get_child_count() - 1)


# ------------------------------------------------------------------ input
func move(d: int) -> void:
	UiSfx.play(&"nav")
	if stage == Stage.PICK:
		sel = wrapi(sel + d, 0, BoxTable.ORDER.size())
		_show_pick()
	elif stage == Stage.REVEAL:
		if _is_refund_card():
			return
		reveal_sel = wrapi(reveal_sel + d, 0, 2)
		_repaint_reveal()


func press() -> void:
	match stage:
		Stage.PICK:
			var why := blocked(tier())  # the purchase itself is the hold button; a plain press only says why not
			if why != "":
				_msg.text = why
				UiSfx.play(&"locked")
		Stage.OPENING:
			if _seq:
				_seq.custom_step(30.0)  # skip: every remaining step and callback runs at once
		Stage.REVEAL:
			if reveal_sel == 0 and not _is_refund_card():
				equip_requested.emit(items[item_i])
			_show_reveal(item_i + 1)


func back() -> void:
	match stage:
		Stage.PICK:
			closed.emit()
		Stage.OPENING:
			press()
		Stage.REVEAL:
			_show_reveal(item_i + 1)


func _hover(i: int) -> void:
	if stage == Stage.PICK and i != sel:
		sel = i
		_show_pick()


func _card_input(event: InputEvent, i: int) -> void:
	if stage == Stage.PICK and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		sel = i
		press()


func _reveal_input(event: InputEvent, k: int) -> void:
	if stage == Stage.REVEAL and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		reveal_sel = k
		press()


func _process(delta: float) -> void:
	var lr := int(Input.is_action_pressed(GameInput.MENU_RIGHT) or Input.is_action_pressed(GameInput.MENU_DOWN)) \
		- int(Input.is_action_pressed(GameInput.MENU_LEFT) or Input.is_action_pressed(GameInput.MENU_UP))
	if Input.is_action_just_pressed(GameInput.MENU_LEFT) or Input.is_action_just_pressed(GameInput.MENU_RIGHT) \
			or Input.is_action_just_pressed(GameInput.MENU_UP) or Input.is_action_just_pressed(GameInput.MENU_DOWN):
		if lr != 0:
			move(lr)
		_repeat_t = REPEAT_FIRST
	elif lr != 0:
		_repeat_t -= delta
		if _repeat_t <= 0.0:
			move(lr)
			_repeat_t = REPEAT_EVERY
	if Input.is_action_just_pressed(GameInput.MENU_ACCEPT):
		press()
	elif Input.is_action_just_pressed(GameInput.MENU_BACK) or Input.is_action_just_pressed(GameInput.PAUSE):
		back()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		_hints.use_pad(event.device)
	elif event is InputEventKey or event is InputEventMouseButton:
		_hints.use_keys()
