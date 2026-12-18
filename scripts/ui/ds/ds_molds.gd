class_name DSMolds
extends RefCounted
## The molds of the Vivicobô HD Design System (docs/design-system.md, section 4). Screens build their rows,
## grids and gauges from here, and the showcase (scenes/test/design_system.tscn) shows every mold in every
## state. Colors only from HudStyle tokens. A mold returns a Control; it never reads game state.

const ICON_DIR := "res://assets/skins/hd/icons/%s.svg"
const CHECK_ICON := "res://assets/ui/icons/check.svg"
const SPECIAL_ICON := "res://assets/ui/icons/estrela4.svg"  ## 4-point sparkle: special finishes / patterns
const ROW_H := 52.0
const PARAM_H := 42.0
const SWATCH_PX := 68.0
const TOKEN_ICON := "res://assets/ui/icons/vivico_token.png"
const TOKEN_CROP := 150.0  ## px trimmed off each side of the 1024 square (the coin fills ~60%)
const MENU_H := 64.0
const RESULT_H := 46.0
const CONTRACT_H := 76.0
const TASK_H := 50.0
const SLOT_H := 84.0
const SHOP_H := 76.0
const BOX_W := 300.0
const BOX_H := 430.0
const SLIDER_W := 150.0
const GROUP := &"ds_mold"  ## every top-level mold joins this group (ui_check measures them)


## The one way a progress % is shown: floored, and 100 only when the fraction is exactly complete, so a part that
## is almost done never reads 100 while its owner (the room) still reads 99.
static func pct(f: float) -> int:
	return 100 if f >= 1.0 else clampi(floori(f * 100.0), 0, 99)


## A Phosphor icon (white art) tinted to the row colour. id = a name in assets/skins/hd/icons or a res:// path.
static func icon(id: String, px: float, tint: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(id if id.begins_with("res://") else ICON_DIR % id)
	t.modulate = tint
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## The "done" check: Phosphor check (assets/ui/icons/check.svg) thickened (the regular weight reads thin on a row), so it is
## the icon drawn a few times 1-2 px apart. Always this mold; never a text glyph.
static func check(px: float, tint: Color) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(px, px)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d := maxf(px * 0.045, 0.8)
	for o: Vector2 in [Vector2.ZERO, Vector2(d, 0), Vector2(-d, 0), Vector2(0, d), Vector2(0, -d)]:
		var t := icon(CHECK_ICON, px, tint)
		t.position = o
		box.add_child(t)
	return box


## Card: the white paper window, a fixed size.
static func card(w: float, h: float) -> PanelContainer:
	var p := HudStyle.panel(HudStyle.paper())
	p.custom_minimum_size = Vector2(w, h)
	p.add_to_group(GROUP)
	return p


## One tab of a tab strip: the active one is a purple pill.
static func tab_pill(text: String, on: bool) -> PanelContainer:
	var pill := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if on else HudStyle.PAPER_LOW, 20, 14, 7))
	pill.add_child(HudStyle.title(text, 20, HudStyle.PAPER if on else HudStyle.INK_SOFT))
	return pill


## List row. opts: selected, worn (check at the far right), suffix (text left of the check), swatch (Color dot),
## badge (true = the special sparkle), pop (selected row springs in).
static func list_row(text: String, opts := {}) -> PanelContainer:
	var sel: bool = opts.get("selected", false)
	var row := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if sel else Color(HudStyle.PAPER_LOW, 0.0), 22, 18, 9))
	row.custom_minimum_size.y = ROW_H
	var h := HudStyle.stack(false, 14)
	row.add_child(h)
	if opts.get("swatch") is Color:
		h.add_child(swatch(opts["swatch"], 28, 14))
	var lab := HudStyle.body(text, 27, HudStyle.PAPER if sel else HudStyle.INK, 700 if sel else 500)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.clip_text = true  # long names never widen the card
	lab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(lab)
	var tint: Color = HudStyle.PAPER if sel else HudStyle.PURPLE
	if opts.get("badge", false):
		h.add_child(icon(SPECIAL_ICON, 24, tint))
	if opts.get("locked", false):
		lab.modulate.a = 0.55
		for ch in h.get_children():  # the swatch / icon keeps its colours, faded (DS locked rule)
			if ch != lab:
				ch.modulate.a = HudStyle.LOCKED_ALPHA
		h.add_child(icon("lock", 24, HudStyle.INK_SOFT))  # a box item not won yet (always the far right)
	if opts.get("worn", false):
		if str(opts.get("suffix", "")) != "":
			h.add_child(HudStyle.body("(%s)" % opts["suffix"], 20, tint, 700))
		h.add_child(check(30, tint))  # always the far right
	if sel and opts.get("pop", true):
		row.pivot_offset = Vector2(320.0, ROW_H * 0.5)
		row.scale = Vector2(0.94, 0.94)
		row.create_tween().tween_property(row, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return row


## Parameter row: the name expands, the value is right-aligned in one column; the selected row shows ◂ value ▸.
static func param_row(name_text: String, value: String, selected: bool) -> PanelContainer:
	var row := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if selected else HudStyle.PAPER_LOW, 22, 18, 4))
	row.custom_minimum_size.y = PARAM_H
	var h := HudStyle.stack(false, 14)
	row.add_child(h)
	var lab := HudStyle.body(name_text, 23, HudStyle.PAPER if selected else HudStyle.INK_SOFT, 700)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.clip_text = true
	lab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(lab)
	var val := HudStyle.body(("◂ %s ▸" if selected else "%s") % value, 25, HudStyle.PAPER if selected else HudStyle.PURPLE, 700)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	return row


## Menu button (main menu): a big title-font row; the selected one is a purple pill. disabled = faded with a small note.
static func menu_button(text: String, selected: bool, disabled := false, note := "") -> PanelContainer:
	var row := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if selected else Color(HudStyle.PAPER_LOW, 0.0), 24, 22, 8))
	row.custom_minimum_size.y = MENU_H
	var h := HudStyle.stack(false, 14)
	row.add_child(h)
	var ink: Color = HudStyle.PAPER if selected else HudStyle.INK
	var lab := HudStyle.title(text, 34, ink)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.clip_text = true
	lab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(lab)
	if note != "":
		h.add_child(HudStyle.body(note, 19, HudStyle.PAPER if selected else HudStyle.INK_SOFT, 600))
	if disabled:
		row.modulate.a = 0.45
	return row


## Slider row: name, a bar (0..1) and the percentage, in one column like the parameter rows. The bar is meta "bar".
static func slider_row(name_text: String, f: float, selected: bool) -> PanelContainer:
	var row := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if selected else HudStyle.PAPER_LOW, 22, 18, 4))
	row.custom_minimum_size.y = PARAM_H + 6.0
	var h := HudStyle.stack(false, 14)
	row.add_child(h)
	var lab := HudStyle.body(name_text, 23, HudStyle.PAPER if selected else HudStyle.INK_SOFT, 700)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.clip_text = true
	lab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(lab)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(SLIDER_W, 12)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = f
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := HudStyle.box(HudStyle.PAPER if selected else HudStyle.PURPLE, 6)
	bar.add_theme_stylebox_override(&"background", HudStyle.box(HudStyle.PURPLE_DEEP if selected else HudStyle.TRACK, 6))
	bar.add_theme_stylebox_override(&"fill", fill)
	h.add_child(bar)
	row.set_meta(&"bar", bar)
	var val := HudStyle.body("%d%%" % roundi(f * 100.0), 23, HudStyle.PAPER if selected else HudStyle.PURPLE, 700)
	val.custom_minimum_size.x = 60
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	return row


## The Vivico Token coin (assets/ui/icons/vivico_token.png: gold coin, rendered 3/4 inside a transparent square): the
## art is cropped to the coin so it reads at icon size. Never tinted.
static func token_icon(px: float) -> TextureRect:
	var at := AtlasTexture.new()
	at.atlas = load(TOKEN_ICON)
	at.region = Rect2(TOKEN_CROP, TOKEN_CROP, 1024.0 - TOKEN_CROP * 2.0, 1024.0 - TOKEN_CROP * 2.0)
	var t := TextureRect.new()
	t.texture = at
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Hold button: for irreversible actions (buy, overwrite a save, finish a contract). Hold accept (Enter / cross / the mouse)
## and a ring fills; at the end `confirmed` fires once. Released early it drains back. Navigation stays a plain press.
## Drive it with `active` (the screen sets it while this row is the selected one).
class HoldButton extends PanelContainer:
	signal confirmed
	const HOLD_T := 0.7
	var progress := 0.0
	var active := false
	var done := false
	var _mouse := false
	var _was := false
	var _ring: Control

	func _init(text: String, selected: bool) -> void:
		add_theme_stylebox_override(&"panel", HudStyle.box(HudStyle.PURPLE if selected else Color(HudStyle.PAPER_LOW, 0.0), 24, 22, 8))
		custom_minimum_size.y = DSMolds.MENU_H
		active = selected
		mouse_filter = Control.MOUSE_FILTER_STOP
		var h := HudStyle.stack(false, 14)
		add_child(h)
		var lab := HudStyle.title(text, 34, HudStyle.PAPER if selected else HudStyle.INK)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lab.clip_text = true
		h.add_child(lab)
		h.add_child(HudStyle.body("segure", 19, HudStyle.PAPER if selected else HudStyle.INK_SOFT, 600))
		_ring = Control.new()
		_ring.custom_minimum_size = Vector2(36, 36)
		_ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var on_color: Color = HudStyle.PAPER if selected else HudStyle.PURPLE
		_ring.draw.connect(func() -> void:
			var c := _ring.size * 0.5
			_ring.draw_arc(c, 15.0, 0.0, TAU, 32, Color(on_color, 0.3), 5.0, true)
			if progress > 0.0:
				_ring.draw_arc(c, 15.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 32, on_color, 5.0, true))
		h.add_child(_ring)
		gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
				_mouse = e.pressed)

	## One step of the hold: `pressed` while held. Public so tests drive it.
	func hold(pressed: bool, delta: float) -> void:
		if pressed and not done:
			if not _was:
				UiSfx.hold_start()
			progress = minf(progress + delta / HOLD_T, 1.0)
			UiSfx.hold_progress(progress)
			if progress >= 1.0:
				done = true
				UiSfx.hold_stop(true)
				confirmed.emit()
		else:
			if _was and not done:
				UiSfx.hold_stop(false)
			progress = maxf(progress - delta * 3.0, 0.0)
			if not pressed:
				done = false if progress <= 0.0 else done
		_was = pressed and not done
		_ring.queue_redraw()

	func _process(delta: float) -> void:
		hold(active and (Input.is_action_pressed(GameInput.MENU_ACCEPT) or _mouse), delta)


## Save slot row: "Jogo N", the date (or "Vazio"), and for a used slot the progress % and the Tokens. entry = Economy.slots()[i].
static func slot_row(entry: Dictionary, selected: bool) -> PanelContainer:
	var row := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if selected else Color(HudStyle.PAPER_LOW, 0.0), 24, 22, 8))
	row.custom_minimum_size.y = SLOT_H
	var h := HudStyle.stack(false, 14)
	row.add_child(h)
	var ink: Color = HudStyle.PAPER if selected else HudStyle.INK
	var soft: Color = Color(HudStyle.PAPER, 0.8) if selected else HudStyle.INK_SOFT
	var col := HudStyle.stack(true, 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(col)
	col.add_child(HudStyle.title("Jogo %d" % int(entry.n), 32, ink))
	var dt := HudStyle.body(entry.date if entry.used else "Vazio", 19, soft, 600)
	dt.clip_text = true
	col.add_child(dt)
	if entry.used:
		var pc := HudStyle.body("%d%%" % int(entry.pct), 24, ink, 700)
		pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(pc)
		h.add_child(price_tag(int(entry.tokens), true, selected))
	return row


## A small pill with a word on a token colour (size P/M/G, modifiers, NOVO).
static func chip(text: String, bg: Color, ink: Color) -> PanelContainer:
	var c := HudStyle.panel(HudStyle.box(bg, 999, 14, 3))
	c.add_child(HudStyle.title(text, 19, ink))
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


## Locked reason: a padlock icon + why (the rule: a locked thing says what unlocks it, e.g. "precisa do Detergente").
static func locked_note(text: String, tint: Color, size := 19, icon_id := "lock") -> HBoxContainer:
	var h := HudStyle.stack(false, 6)
	h.add_child(icon(icon_id, float(size) + 3.0, tint))
	var l := HudStyle.body(text, size, tint, 700)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


## Contract row (Contratos list): the title, who hires (client) and the size chip, the base pay; "NOVO" when just unlocked.
static func contract_row(c: Dictionary, selected: bool, is_new: bool) -> PanelContainer:
	var row := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if selected else Color(HudStyle.PAPER_LOW, 0.0), 22, 16, 8))
	row.custom_minimum_size.y = CONTRACT_H
	var h := HudStyle.stack(false, 12)
	row.add_child(h)
	var ink: Color = HudStyle.PAPER if selected else HudStyle.INK
	var soft: Color = Color(HudStyle.PAPER, 0.8) if selected else HudStyle.INK_SOFT
	h.add_child(RobotGlyph.new(36.0, HudStyle.PAPER if selected else HudStyle.PURPLE, HudStyle.PURPLE if selected else HudStyle.PAPER))  # every contract: the robot (human: no per-tool icons)
	var col := HudStyle.stack(true, 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(col)
	var line := HudStyle.stack(false, 8)  # NOVO sits on the title line, so the right side keeps its room
	var nm := HudStyle.title(str(c.title), 25, ink)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(nm)
	if is_new:
		line.add_child(chip("NOVO", HudStyle.MINT, HudStyle.INK))
	col.add_child(line)
	var cl := HudStyle.body("%s · %s" % [c.client, c.household_label], 17, soft, 600)
	cl.clip_text = true
	cl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(cl)
	h.add_child(chip(str(c.size), HudStyle.PAPER if selected else HudStyle.LAVENDER, HudStyle.PURPLE_DEEP))
	var nmiss := lacking_count(c)
	if nmiss > 0:  # compact warning: a padlock + how many tools are missing
		var lk := HudStyle.stack(false, 2)
		lk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lk.add_child(icon("lock", 20, ink if selected else HudStyle.PEACH.darkened(0.45)))
		lk.add_child(HudStyle.title(str(nmiss), 20, ink if selected else HudStyle.PEACH.darkened(0.45)))
		h.add_child(lk)
	h.add_child(price_tag(int(c.base_pay), true, selected))
	return row


## Task row (contract card): tool icon, the task, and its tag: "obrigatória" / "bônus", or the padlock + why when the tool is missing.
## opts: text, icon (path or ""), required, bonus (a share, 0 = none), lock (reason text or "").
static func task_row(opts: Dictionary) -> PanelContainer:
	# THE task row, 3 states (opts.f): todo = neutral row + empty circle, in progress = the room %, done = the WHOLE row green,
	# white text and a white check (reads at a glance from across the room). Without opts.f it is a plain list row.
	var done: bool = opts.has("f") and float(opts.f) >= 0.995
	var row := HudStyle.panel(HudStyle.box(HudStyle.MINT.darkened(0.3) if done else HudStyle.PAPER_LOW, 16, 12, 5))
	row.custom_minimum_size.y = TASK_H
	var h := HudStyle.stack(false, 10)
	row.add_child(h)
	var col := HudStyle.stack(true, 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(col)
	var t := HudStyle.body(str(opts.text), 20, HudStyle.PAPER if done else HudStyle.INK, 600)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(t)
	if str(opts.get("lock", "")) != "":
		col.add_child(locked_note(str(opts.lock), HudStyle.PEACH.darkened(0.35), 16))
	if opts.get("tag", true):
		h.add_child(chip("obrigatória" if opts.get("required", false) else "bônus", HudStyle.PURPLE if opts.get("required", false) else HudStyle.MINT_SOFT,
			HudStyle.PAPER if opts.get("required", false) else HudStyle.INK))
	if opts.has("f"):  # progress in a run, at the far right: done = check, started = the room %, not started = an empty circle.
		var f: float = opts.f  # (never an X: that mark is only the final ledger's loss)
		if f >= 0.995:
			h.add_child(check(26, HudStyle.PAPER))
		elif pct(f) >= 1:
			var pc := HudStyle.title("%d%%" % pct(f), 20, HudStyle.PURPLE_DEEP)
			pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(pc)
		else:
			h.add_child(HalfGlyph.new(26.0, HudStyle.INK_SOFT, false))
	return row


const TOOL_NAMES := {&"aspirador": "Aspirador", &"agua": "Água", &"desengordurante": "Sabão", &"cera": "Cera", &"thinner": "Thinner",
	&"cortador": "Cortador", &"secador": "Secador"}


## What the player lacks for a contract: {tools: [ids], required: bool (a required task is locked), bonus: bool, soap: bool (needs Sabão Plus)}.
static func lacking(c: Dictionary) -> Dictionary:
	var out := {"tools": [], "required": false, "bonus": false, "soap": false}
	for t: Dictionary in c.get("tasks", []):
		if t.get("locked", false):
			if not t.tool in out.tools and str(t.tool) != "":
				out.tools.append(t.tool)
			if t.required:
				out.required = true
			else:
				out.bonus = true
	var eco := (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"Economy")
	if eco and eco.has_method(&"contract_requires"):
		var rq: Dictionary = eco.contract_requires(c)
		out.soap = not rq.is_empty() and not rq.get("owned", true)
	return out


static func lacking_count(c: Dictionary) -> int:
	var l := lacking(c)
	return (l.tools as Array).size() + (1 if l.soap else 0)


## THE missing-tools warning of the contract card (list detail, pause, overlay, base): "Você não tem: Cera, Cortador" with the
## locked tool icons (faded + padlock), then what it costs. null when nothing is missing.
static func missing_note(c: Dictionary) -> Control:
	var l := lacking(c)
	var names := PackedStringArray()
	for t_id: StringName in l.tools:
		names.append(TOOL_NAMES.get(t_id, str(t_id)))
	if l.soap:
		names.append("Sabão Plus (loja)")
	if names.is_empty():
		return null
	var box := HudStyle.stack(true, 2)
	var tint: Color = HudStyle.PEACH.darkened(0.45)
	var h := HudStyle.stack(false, 6)
	h.add_child(icon("lock", 22, tint))
	for t_id: StringName in l.tools:
		var path := "res://assets/ui/icons/%s.svg" % t_id
		if ResourceLoader.exists(path):
			var ic := icon(path, 24, Color.WHITE)
			ic.modulate.a = HudStyle.LOCKED_ALPHA * 1.4
			h.add_child(ic)
	var lab := HudStyle.body("Você não tem: %s" % ", ".join(names), 17, tint, 700)
	lab.clip_text = true
	lab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(lab)
	box.add_child(h)
	var costs: Array[String] = []
	if l.required:
		costs.append("sem isso não chega a 100%")
	if l.bonus:
		costs.append("tarefa bônus indisponível")
	if l.soap:
		costs.append("sem o Sabão Plus o pagamento perde pontos")
	for cs in costs:
		var cl := HudStyle.body(cs, 15, HudStyle.INK_SOFT, 600)
		cl.clip_text = true
		cl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var pad := MarginContainer.new()
		pad.add_theme_constant_override(&"margin_left", 28)
		pad.add_child(cl)
		box.add_child(pad)
	return box


## A contract tag chip: the first tag (Cliente novo / de volta) MINT, the twists PEACH: the same colours on every screen.
static func tag_chip(index: int, label: String) -> PanelContainer:
	return chip(label, HudStyle.MINT if index == 0 else HudStyle.PEACH, HudStyle.INK)


## The contract's task rows, the ONE rendering (list detail card, pause card). progress: {room name: f 0..1} adds the marks.
static func contract_tasks(c: Dictionary, progress := {}) -> VBoxContainer:
	var tl := HudStyle.stack(true, 6)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for tk: Dictionary in c.tasks:
		var o := {"text": tk.text, "required": tk.required}
		if not progress.is_empty() and tk.required:
			for k: String in progress:
				if str(tk.get("id", "")) == "comodo_" + k.to_lower().replace(" ", "_") or str(tk.text).to_lower().ends_with(k.to_lower()):
					o["f"] = progress[k]
					o["tag"] = false
		tl.add_child(task_row(o))
	return tl


## Result row (results screen): a line of the work and its pay, with the coin; negative (ônus) in the warning colour.
## kind: "gain" (check) / "partial" (half circle) / "loss" (cross) lead the line with a status glyph; note = the one short sub-line
## ("faltou: manchas, óleo"). Bonus / other rows have no glyph.
static func result_row(label: String, amount: int, kind := "", note := "") -> PanelContainer:
	var row := HudStyle.panel(HudStyle.box(HudStyle.PAPER_LOW, 16, 16, 6))
	row.custom_minimum_size.y = RESULT_H
	var h := HudStyle.stack(false, 10)
	row.add_child(h)
	match kind:
		"gain":
			h.add_child(check(26, HudStyle.MINT.darkened(0.3)))
		"partial":
			h.add_child(HalfGlyph.new(26.0, HudStyle.PURPLE))
		"loss":
			h.add_child(cross(26, HudStyle.PEACH.darkened(0.5)))
	var tcol := HudStyle.stack(true, 0)
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(tcol)
	var l := HudStyle.body(label, 22, HudStyle.INK, 600)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tcol.add_child(l)
	if note != "":
		var nl := HudStyle.body(note, 15, HudStyle.INK_SOFT, 500)
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tcol.add_child(nl)
	var ink: Color = HudStyle.PEACH.darkened(0.4) if amount < 0 else HudStyle.PURPLE_DEEP
	h.add_child(amount_cell(amount, 26, ink))
	return row


## An amount gained or lost: sign + number in one right-aligned column, then the coin on the RIGHT ("+23" coin).
## Every amount column (result rows, the total) uses AMOUNT_W / AMOUNT_ICON so the numbers line up.
const AMOUNT_W := 120.0
const WALLET_TEXT_W := 100.0  ## the wallet's number box once it passes 5 digits (the text shrinks inside it)
const AMOUNT_ICON := 30.0
static func amount_cell(amount: int, font: int, ink: Color, signed := true) -> HBoxContainer:
	var h := HudStyle.stack(false, 8)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := HudStyle.title(("%s%d" % ["−" if amount < 0 else "+", absi(amount)]) if signed else str(amount), font, ink)
	v.name = "Value"
	v.custom_minimum_size.x = AMOUNT_W
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(v)
	h.add_child(token_icon(AMOUNT_ICON))
	return h


## Focus / hover on a pill (chip, tag, tab pill): a purple OUTLINE around it with a small gap, never a purple fill (the fill
## says "selected", it hides what the pill is). Exception: a primary button (Aceitar contrato) is filled when focused.
const RING_GAP := 5.0
const RING_W := 3.0
## The Vivicobô as a small icon (round body, visor with two eyes): the same on every contract row.
class RobotGlyph extends Control:
	var body: Color
	var visor: Color

	func _init(px: float, body_color: Color, visor_color: Color) -> void:
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		body = body_color
		visor = visor_color

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, body)
		var v := Rect2(c + Vector2(-r * 0.62, -r * 0.38), Vector2(r * 1.24, r * 0.76))
		var sb := StyleBoxFlat.new()
		sb.bg_color = visor
		sb.set_corner_radius_all(int(r * 0.34))
		draw_style_box(sb, v)
		draw_circle(c + Vector2(-r * 0.24, -r * 0.02), r * 0.12, body)
		draw_circle(c + Vector2(r * 0.24, -r * 0.02), r * 0.12, body)


## A circle with its left half filled: a room cleaned only in part.
class HalfGlyph extends Control:
	var tint: Color
	var filled := true  ## false: an empty circle (not started)

	func _init(px: float, c: Color, fill := true) -> void:
		filled = fill
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		tint = c

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		draw_arc(c, r, 0.0, TAU, 32, tint, 3.0, true)
		if not filled:
			return
		var pts := PackedVector2Array()
		for i in 17:
			var a := PI * 0.5 + PI * i / 16.0
			pts.append(c + Vector2(cos(a), sin(a)) * (r - 1.5))
		draw_colored_polygon(pts, tint)


class RingShape extends Control:
	## The outline is a SQUIRCLE like the element it wraps (a StyleBoxFlat circle would read as a pill around a rounded tag):
	## its corner radius = the element's radius + the offset, so the two outlines stay concentric.
	var element_r := 999.0   ## the wrapped element's Squircle radius token
	var element_h := 40.0

	func _draw() -> void:
		var grow := RING_GAP + RING_W * 0.5
		var eff := minf(element_r * HudStyle.Squircle.EXTENT, element_h * 0.5)  # the element's drawn corner radius
		var sq := HudStyle.Squircle.new()
		sq.radius = (eff + grow) / HudStyle.Squircle.EXTENT
		var pts := sq.outline(Rect2(Vector2.ONE * RING_W * 0.5, size - Vector2.ONE * RING_W))
		if pts.size() < 3:
			return
		pts.append(pts[0])
		draw_polyline(pts, HudStyle.PURPLE, RING_W, true)


static func focus_ring(pill: Control) -> Control:
	var ring := RingShape.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.name = "FocusRing"
	ring.top_level = true  # a container would squeeze a child into the pill: the ring sits OUTSIDE, so it places itself
	pill.add_child(ring)
	var follow := func() -> void:
		if not is_instance_valid(pill) or not is_instance_valid(ring) or not pill.is_inside_tree():
			return
		var r := pill.get_global_rect().grow(RING_GAP + RING_W)
		ring.global_position = r.position
		if not ring.size.is_equal_approx(r.size):
			ring.size = r.size
			ring.queue_redraw()
		var psb := pill.get_theme_stylebox(&"panel") if pill is PanelContainer else null
		var er := (psb as HudStyle.Squircle).radius if psb is HudStyle.Squircle else 999.0
		if not is_equal_approx(ring.element_r, er) or not is_equal_approx(ring.element_h, pill.size.y):
			ring.element_r = er
			ring.element_h = pill.size.y
			ring.queue_redraw()
		ring.visible = pill.is_visible_in_tree()
	var frame := (Engine.get_main_loop() as SceneTree).process_frame
	frame.connect(follow)  # follows the card while it rises / scrolls
	ring.tree_exited.connect(func() -> void: if frame.is_connected(follow): frame.disconnect(follow))
	follow.call()
	return ring


## The primary button of a screen ("Aceitar contrato"): always a filled shape (lavender), filled PURPLE when focused.
static func primary_button(text: String, focused: bool, w := 330.0) -> PanelContainer:
	var b := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if focused else HudStyle.LAVENDER, 24, 22, 8))
	b.custom_minimum_size = Vector2(w, MENU_H)
	var l := HudStyle.title(text, 32, HudStyle.PAPER if focused else HudStyle.PURPLE_DEEP)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	b.add_child(l)
	return b


## A cross (not done), the pair of check: two rounded strokes; never a text glyph.
static func cross(px: float, tint: Color) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(px, px)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := px * 0.24
	for pts: Array in [[Vector2(m, m), Vector2(px - m, px - m)], [Vector2(px - m, m), Vector2(m, px - m)]]:
		var l := Line2D.new()
		l.points = PackedVector2Array(pts)
		l.width = maxf(px * 0.14, 2.0)
		l.default_color = tint
		l.begin_cap_mode = Line2D.LINE_CAP_ROUND
		l.end_cap_mode = Line2D.LINE_CAP_ROUND
		l.antialiased = true
		box.add_child(l)
	return box


## Price tag: the Vivico Token coin + the number; faded when the wallet cannot pay.
static func price_tag(n: int, affordable: bool, selected: bool) -> PanelContainer:
	var tag := HudStyle.panel(HudStyle.box(HudStyle.PAPER if selected else HudStyle.PAPER_LOW, 999, 14, 4))
	var h := HudStyle.stack(false, 6)
	tag.add_child(h)
	var ink: Color = HudStyle.PURPLE_DEEP if affordable else HudStyle.INK_SOFT
	h.add_child(HudStyle.title(str(n), 24, ink))  # the number, then the coin on the right (one rule for every token amount)
	h.add_child(token_icon(26))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not affordable:
		tag.modulate.a = 0.75
	return tag


## Rarity chip: the tier name on its colour (HudStyle.RARITY).
static func rarity_chip(rarity: StringName, text: String) -> PanelContainer:
	var chip := HudStyle.panel(HudStyle.box(HudStyle.RARITY[rarity], 999, 14, 3))
	chip.add_child(HudStyle.title(text, 20, HudStyle.PAPER if rarity != &"comum" else HudStyle.INK))
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return chip


## Shop row (Oficina): icon, name + detail line, and on the right a price tag (buy / poor), a check (owned / maxed)
## or a short note (locked). opts: icon, name, detail, state (buy | poor | owned | max | locked), price, note, selected.
static func shop_row(opts: Dictionary) -> PanelContainer:
	var sel: bool = opts.get("selected", false)
	var state: String = opts.get("state", "buy")
	var row := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if sel else Color(HudStyle.PAPER_LOW, 0.0), 22, 16, 8))
	row.custom_minimum_size.y = SHOP_H
	var h := HudStyle.stack(false, 14)
	row.add_child(h)
	var ink: Color = HudStyle.PAPER if sel else HudStyle.INK
	var soft: Color = Color(HudStyle.PAPER, 0.8) if sel else HudStyle.INK_SOFT
	var pic := icon(opts.get("icon", "agua"), 40, HudStyle.PAPER)  # the product icons are coloured art: no tint
	if state == "locked":
		pic.modulate.a = HudStyle.LOCKED_ALPHA  # locked rule: its own colours, faded, and the padlock beside the note
	h.add_child(pic)
	var col := HudStyle.stack(true, 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(col)
	var nm := HudStyle.body(opts.get("name", ""), 25, ink, 700)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(nm)
	var dt := HudStyle.body(opts.get("detail", ""), 18, soft, 500)
	dt.clip_text = true
	dt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(dt)
	match state:
		"owned", "max":
			h.add_child(check(32, HudStyle.PAPER if sel else HudStyle.MINT.darkened(0.2)))
		"locked":
			h.add_child(icon("lock", 22, soft))
			h.add_child(HudStyle.body(opts.get("note", ""), 18, soft, 600))
		_:
			h.add_child(price_tag(int(opts.get("price", 0)), state == "buy", sel))
	return row


## Box card (gacha shop): the art (any Control) on top, name, items per box, the odds by rarity and the price (or a note
## when it is locked). Fixed size; the selected one is a purple card.
static func box_card(art: Control, name_text: String, count: int, odds: Dictionary, price: int, affordable: bool, selected: bool, note := "") -> PanelContainer:
	var card := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if selected else HudStyle.PAPER, 28, 22, 18))
	card.custom_minimum_size = Vector2(BOX_W, BOX_H)
	var col := HudStyle.stack(true, 6)
	card.add_child(col)
	art.custom_minimum_size = Vector2(BOX_W - 44.0, 130.0)
	col.add_child(art)
	var ink: Color = HudStyle.PAPER if selected else HudStyle.INK
	var soft: Color = Color(HudStyle.PAPER, 0.8) if selected else HudStyle.INK_SOFT
	var nm := HudStyle.title(name_text, 30, ink)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	col.add_child(nm)
	var cnt := HudStyle.body("%d %s" % [count, "item" if count == 1 else "itens"], 20, soft, 600)
	cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(cnt)
	for r: StringName in [&"comum", &"raro", &"epico", &"lendario"]:
		if not odds.has(r):
			continue
		var line := HudStyle.stack(false, 10)
		line.add_child(swatch(HudStyle.RARITY[r], 16, 8))
		var rn := HudStyle.body({&"comum": "Comum", &"raro": "Raro", &"epico": "Épico", &"lendario": "Lendário"}[r], 19, soft, 600)
		rn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(rn)
		line.add_child(HudStyle.body("%d%%" % int(odds[r]), 19, ink, 700))
		col.add_child(line)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)
	if note != "":
		var nt := HudStyle.body(note, 19, soft, 700)
		nt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(nt)
		card.modulate.a = 0.65
	else:
		var pt := price_tag(price, affordable, selected)
		pt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(pt)
	return card


## Value row: name on the left, the chosen value's name and a colour swatch on the right (opens a swatch grid).
static func value_row(name_text: String, value_name: String, c: Color, selected: bool) -> PanelContainer:
	var row := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if selected else Color(HudStyle.PAPER_LOW, 0.0), 22, 18, 9))
	row.custom_minimum_size.y = ROW_H + 8.0
	var h := HudStyle.stack(false, 14)
	row.add_child(h)
	var lab := HudStyle.body(name_text, 27, HudStyle.PAPER if selected else HudStyle.INK, 700 if selected else 500)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.clip_text = true
	h.add_child(lab)
	h.add_child(HudStyle.body(value_name, 20, HudStyle.PAPER if selected else HudStyle.INK_SOFT, 600))
	h.add_child(swatch(c, 34, 10))
	return row


static func swatch(c: Color, px: float, radius := 12) -> PanelContainer:
	var p := HudStyle.panel(HudStyle.box(c, radius, 0, 0))
	p.custom_minimum_size = Vector2(px, px)
	return p


## Colour swatch grid: `cols` squares per row, a purple ring on the cursor, a check on the worn one.
## same_as (a Color) adds a first "=" cell ("same as ...") painted with that colour; cursor / worn count it.
static func swatch_grid(colors: Array, cursor: int, worn: int, cols: int, same_as: Variant = null) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var all: Array = colors.duplicate()
	if same_as is Color:
		all.push_front(same_as)
	for i in all.size():
		var col: Color = all[i]
		var cur := i == cursor
		var ring := HudStyle.panel(HudStyle.box(HudStyle.PURPLE if cur else Color(HudStyle.PAPER_LOW, 0.0), 20, 4, 4))
		var sw := swatch(col, SWATCH_PX, 18)
		ring.add_child(sw)
		var mark := HudStyle.PAPER if col.get_luminance() < 0.6 else HudStyle.INK
		if same_as is Color and i == 0:
			var eq := HudStyle.title("=", 34, mark)
			eq.set_anchors_preset(Control.PRESET_FULL_RECT)
			eq.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			eq.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sw.add_child(eq)
		if i == worn:
			var ck := check(34, mark)
			ck.position = Vector2(17, 17)
			sw.add_child(ck)
		if cur:
			ring.pivot_offset = Vector2(38, 38)
			ring.scale = Vector2(0.9, 0.9)
			ring.create_tween().tween_property(ring, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		grid.add_child(ring)
	return grid


## Hold gauge: "what is being done" + a fill, shown above the hint bar while a hold gesture runs.
class HoldGauge extends PanelContainer:
	var _label: Label
	var _bar: Control
	var progress := 0.0

	func _init() -> void:
		add_theme_stylebox_override(&"panel", HudStyle.box(Color(HudStyle.NIGHT, 0.9), 22, 18, 12))
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col := HudStyle.stack(true, 8)
		_label = HudStyle.body("", 20, HudStyle.PAPER, 600)
		col.add_child(_label)
		_bar = Control.new()
		_bar.custom_minimum_size = Vector2(280, 10)
		_bar.draw.connect(func() -> void:
			var r := Rect2(Vector2.ZERO, _bar.size)
			_bar.draw_rect(r, Color(HudStyle.PAPER, 0.2))
			_bar.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(progress, 0.0, 1.0), r.size.y)), HudStyle.PURPLE))
		col.add_child(_bar)
		add_child(col)
		visible = false

	func show_progress(text: String, p: float) -> void:
		_label.text = text
		progress = p
		visible = p > 0.0
		_bar.queue_redraw()


## Summary row: one line per item, "name | thin bar | %" (a check at 100%). No sub-rows: details live in the item you are in.
class SummaryRow extends HBoxContainer:
	const BAR_W := 70.0
	var _label: Label
	var _bar: Control
	var _value: Label
	var _check: Control
	var fraction := 0.0

	func _init(text: String) -> void:
		add_theme_constant_override(&"separation", 10)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.y = 24.0
		_label = HudStyle.body(text, 17, HudStyle.INK_SOFT, 600)
		_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label.clip_text = true
		_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(_label)
		_bar = Control.new()
		_bar.custom_minimum_size = Vector2(BAR_W, 8)
		_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.draw.connect(func() -> void:
			_bar.draw_rect(Rect2(Vector2.ZERO, _bar.size), HudStyle.TRACK)
			_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(_bar.size.x * fraction, _bar.size.y)), HudStyle.WATER))
		add_child(_bar)
		var slot := Control.new()  # the % and the check share one fixed column
		slot.custom_minimum_size = Vector2(46, 0)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(slot)
		_value = HudStyle.body("0%", 17, HudStyle.INK, 700)
		_value.set_anchors_preset(Control.PRESET_FULL_RECT)
		_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slot.add_child(_value)
		_check = DSMolds.check(22, HudStyle.PURPLE)
		_check.anchor_left = 1.0
		_check.anchor_right = 1.0
		_check.anchor_top = 0.5
		_check.anchor_bottom = 0.5
		_check.offset_left = -22.0
		_check.offset_top = -11.0
		_check.offset_bottom = 11.0
		_check.visible = false
		slot.add_child(_check)

	func set_fraction(f: float) -> void:
		fraction = clampf(f, 0.0, 1.0)
		var pct := DSMolds.pct(fraction)
		_value.text = "%d%%" % pct
		_value.visible = pct < 100
		_check.visible = pct >= 100
		_bar.queue_redraw()


static func summary_row(text: String, f: float) -> SummaryRow:
	var r := SummaryRow.new(text)
	r.set_fraction(f)
	return r


static func hold_gauge() -> HoldGauge:
	var g := HoldGauge.new()
	g.add_to_group(GROUP)
	return g
