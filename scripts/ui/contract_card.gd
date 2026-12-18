class_name ContractCard
extends PanelContainer
## THE contract card (DS mold "Contract card"): the client header (name · household, the tags as small chips UNDER it, the focused
## tag's hint), the room tasks with their progress marks (DSMolds.contract_tasks) and the rules the tags set. Used by the pause
## and by the L3 / K overlay over the game; same rows, same tag colours as the Contratos screen. Tags are focusable (left / right),
## the task list scrolls (up / down).

const HINT_H := 44.0
const SCROLL_SPEED := 90.0

var contract: Dictionary
var progress := {}   ## room name -> 0..1 (the marks on the room tasks)
var tag_sel := -1    ## the focused tag (-1: the card has no focus)
var _scroll: ScrollContainer


## Room name -> mean clean fraction of its floors (done floors count 1), grass excluded: what the task marks show.
static func room_progress(tree: SceneTree) -> Dictionary:
	var sums := {}
	for fp: FloorPatch in tree.get_nodes_in_group(FloorPatch.GROUP):
		if fp.grass:
			continue
		var e: Array = sums.get(fp.display_name, [0.0, 0])
		e[0] += 1.0 if fp.done else fp.clean_fraction()
		e[1] += 1
		sums[fp.display_name] = e
	var out := {}
	for k: String in sums:
		out[k] = float(sums[k][0]) / maxf(float(sums[k][1]), 1.0)
	return out


func setup(c: Dictionary, prog: Dictionary, w: float, h: float) -> void:
	contract = c
	progress = prog
	add_theme_stylebox_override(&"panel", HudStyle.paper())
	custom_minimum_size = Vector2(w, h)
	add_to_group(DSMolds.GROUP)
	_build()


func tag_count() -> int:
	return (contract.get("tags", []) as Array).size()


## Focus a tag (or -1 to drop the focus); the ring and the hint follow.
func set_focus(i: int) -> void:
	i = clampi(i, -1, tag_count() - 1)
	if i == tag_sel:
		return
	tag_sel = i
	UiSfx.play(&"nav")
	_build()


func scroll_by(d: float) -> void:
	if _scroll:
		_scroll.scroll_vertical = clampi(_scroll.scroll_vertical + int(d * SCROLL_SPEED), 0, int(_scroll.get_v_scroll_bar().max_value))


func _build() -> void:
	var keep := _scroll.scroll_vertical if _scroll else 0
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var col := HudStyle.stack(true, 8)
	add_child(col)
	col.add_child(HudStyle.body("CONTRATO ATIVO", 18, HudStyle.PURPLE, 700))
	var t := HudStyle.title(str(contract.title), 36, HudStyle.INK)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(t)
	# client header: the name, the tags as small chips UNDER it
	var who := HudStyle.body("%s · %s" % [contract.client, contract.get("household_label", "")], 19, HudStyle.PURPLE_DEEP, 700)
	who.clip_text = true
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(who)
	var tags := contract.get("tags", []) as Array
	var strip := HFlowContainer.new()
	strip.add_theme_constant_override(&"h_separation", 14)
	strip.custom_minimum_size.y = 40  # room for the focus ring
	for i in tags.size():
		var chip := DSMolds.tag_chip(i, str(tags[i].label))
		if i == tag_sel:
			DSMolds.focus_ring(chip)
		strip.add_child(chip)
	col.add_child(strip)
	var hint := HudStyle.body(str(tags[tag_sel].hint) if tag_sel >= 0 and tag_sel < tags.size() else "", 17, HudStyle.PURPLE_DEEP, 600)
	hint.custom_minimum_size.y = HINT_H
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.max_lines_visible = 2
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(hint)
	var warn := DSMolds.missing_note(contract)
	if warn:
		col.add_child(warn)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	col.add_child(_scroll)
	_scroll.add_child(DSMolds.contract_tasks(contract, progress))
	for tg: Dictionary in tags:
		if CleanHud.RULE_TEXT.has(tg.id):
			col.add_child(DSMolds.locked_note(CleanHud.RULE_TEXT[tg.id], HudStyle.PEACH.darkened(0.4), 16, "stop"))
	_restore.call_deferred(keep)


func _restore(v: int) -> void:
	if _scroll:
		_scroll.scroll_vertical = v
