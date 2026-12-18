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
var _obj_title: Label  ## the objective header (contract title)
var _obj_pct: Label
var _obj_bar: ProgressBar
var _obj_sum: Label    ## one-line summary of the current room while the panel is collapsed
var _rules_box: VBoxContainer  ## the contract's rules (restrictions from its tags)
var _indent: MarginContainer
var _expanded := false  ## ROOMS (d-pad down) toggles the full per-kind list of the current room
var _rules_key := ""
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
var _rug_row: RugRow
var _base_box: VBoxContainer  ## at the base: one summary row per room, no sub-tasks
var _sum_rows := {}  ## "area/room" -> DSMolds.SummaryRow
## Last frame's numbers for tests: the current room's {key, pct}; the sub-rows' pcts are in rows_pct().
var report := {}
var rooms_report := {}  ## every room's {pct, blockers} (what the overview shows)
var _peek_t := 0.0    ## the all-rooms overview shows for a few seconds after ROOMS (d-pad down)
var _peek_a := 0.0    ## its eased 0..1 cross-fade with the current room's panel
const PEEK_S := 4.0
var _done_t := 0.0   ## how long the current room has been fully done (its rug row folds a moment later)
var _kind_rows := {}
var _pet_cache := {}  ## "area/room" -> {pelo: Vector2i(cleared, total) (hair + fluff balls), patinha: Vector2i}
var _pet_t := 0.0
var _kinds_room := ""  # room the rows belong to (rows pop back in when you change room)
var _rug_initial := {}  ## room -> most dirty rugs seen in it (the denominator of its "tapete" row)
var _stuck_initial := {}  ## room -> most StuckSpots seen in it (the denominator of its "grudado" row)
## Dirt kinds the player has scanned (also read from robot.scanner.known).
var seen_kinds := {}
const ROW_H := 20.0
const CARD_W := 330.0  ## the left card's fixed width
## Label of a dirt kind not scanned yet (same as the scan card).
const UNKNOWN := "???"
## "Encerar" bar: saturated canary yellow (human preferred it over the deep honey);
## only this bar, the wheel and the sonar keep DirtKinds.PRODUCTS cera.
const WAX_BAR := Color("#ffc414")
const POLISH_BAR := Color("#ffe9a8")  ## lighter: the shine after the wax
var hint_bar: HintBar
var _scan_card: ScanCard
var _pad := false


func _ready() -> void:
	var ps := HudStyle.paper(22, 18, 12)  # compact card (human: the panel took too much room)
	card = HudStyle.panel(ps)
	card.position = Vector2(HudStyle.SAFE, HudStyle.SAFE)
	card.custom_minimum_size = Vector2(CARD_W, 0)
	# fixed width: long texts clip with "…" instead of stretching the card (human)
	add_child(card)
	var col := HudStyle.stack(true, 4)
	card.add_child(col)

	# ONE objective panel (human): the contract + its overall %, the contract rules, a one-line summary of the room when collapsed
	# (ROOMS = d-pad down toggles the full list of what is left in this room)
	var oh := HudStyle.stack(false, 8)
	_obj_title = HudStyle.body("OBJETIVO", 15, HudStyle.PURPLE, 700)
	_obj_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_obj_title.clip_text = true
	_obj_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	oh.add_child(_obj_title)
	_obj_pct = HudStyle.title("0%", 22, HudStyle.INK)
	oh.add_child(_obj_pct)
	col.add_child(oh)
	_obj_bar = _bar(_fill(HudStyle.WATER))
	_obj_bar.value = 0.0
	col.add_child(_obj_bar)
	_rules_box = HudStyle.stack(true, 2)
	_rules_box.visible = false
	col.add_child(_rules_box)
	_obj_sum = HudStyle.body("", 17, HudStyle.INK_SOFT, 600)
	_obj_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_sum.max_lines_visible = 2
	_obj_sum.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(_obj_sum)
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
	_indent = indent
	indent.add_theme_constant_override(&"margin_left", 12)
	indent.add_theme_constant_override(&"margin_top", 2)
	col.add_child(indent)
	_wax_box = VBoxContainer.new()
	_wax_box.add_theme_constant_override(&"separation", 4)
	_wax_box.visible = false
	indent.add_child(_wax_box)
	_wax_value = _meter_header(_wax_box, "")
	_wax_cap = _wax_value.get_parent().get_child(0)
	_wax_value.add_theme_font_size_override(&"font_size", 20)  # smaller than the area: it sits under it
	_wax_cap.add_theme_font_size_override(&"font_size", 14)
	_wax_cap.clip_text = true
	_wax_cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sub_fill = _fill(HudStyle.WATER)
	_wax_bar = _bar(_sub_fill)
	_wax_bar.custom_minimum_size.y = 10
	_wax_bar.value = 0.0
	_wax_box.add_child(_wax_bar)
	_kinds_box = VBoxContainer.new()
	_kinds_box.add_theme_constant_override(&"separation", 0)
	_wax_box.add_child(_kinds_box)
	_rug_row = RugRow.new()
	_wax_box.add_child(_rug_row)
	_base_box = VBoxContainer.new()
	_base_box.add_theme_constant_override(&"separation", 2)
	_base_box.visible = false
	indent.add_child(_base_box)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	CoinCounter.shared()  # top right: the ONE wallet, shared with every menu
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

	var speech := RobotSpeech.new()
	speech.robot = robot
	add_child(speech)
	var customizer := RobotCustomizer.new()
	customizer.robot = robot
	add_child(customizer)
	_scan_card = ScanCard.new()
	add_child(_scan_card)
	_battery = BatteryBadge.new()  # bottom-left, above the tool badge (flashlight battery)
	_battery.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_battery.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_battery.offset_left = HudStyle.SAFE
	_battery.offset_right = HudStyle.SAFE + BatteryBadge.W
	_battery.offset_bottom = -(HudStyle.SAFE + 84.0 + 14.0)
	_battery.offset_top = _battery.offset_bottom - BatteryBadge.H
	add_child(_battery)


## Scanner speech bubble over result.point. Stays a few seconds or until the next scan.
func show_scan(result: Dictionary) -> void:
	hint_bar.has_scan = true
	for need: Dictionary in result.get("needs", []):
		if not need.get("owned", false):
			RobotSpeech.say("Falta ferramenta!")
			break
	var k: StringName = result.get("kind", &"")
	if k != &"":
		seen_kinds[k] = true
	_scan_card.present(result)


func hide_scan() -> void:
	_scan_card.dismiss()


## The controls hint follows the last device used (keyboard/mouse or the pad in hand).
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(GameInput.CONTRACT) and not TimeFlow.is_held() and not ContractOverlay.active_contract().is_empty():
		add_child(ContractOverlay.new())  # L3 / K: the active contract card over the game (L3 or ○ closes it)
		return
	if event.is_action_pressed(GameInput.ROOMS) and not TimeFlow.is_held():
		_expanded = not _expanded  # down expands the list of what is left here; down again folds it to the summary
		UiSfx.play(&"tab")
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		hint_bar.use_pad(event.device)
	elif event is InputEventKey or event is InputEventMouseButton:
		hint_bar.use_keys()


var _battery: BatteryBadge
var _lights_hooked := false


## The flashlight battery lives in the robot's RobotLights: hook its signals once the model exists.
func _hook_battery() -> void:
	if _lights_hooked or robot == null or robot.model() == null or robot.model().lights == null:
		return
	var lt: RobotLights = robot.model().lights
	_lights_hooked = true
	lt.battery_changed.connect(_battery.on_battery)
	lt.battery_empty.connect(_battery.on_empty)
	_battery.on_battery(lt.battery, lt.battery_max)


func _process(delta: float) -> void:
	_hook_battery()
	if _lights_hooked:
		_battery.lit = robot.model().lights.flashlight_on()
	if robot == null:
		return
	if hint_bar:
		hint_bar.product = robot.product  # circle / square labels follow the tool
		hint_bar.at_base = robot.at_base()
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
	var pol_sum := 0.0
	var wax_n := 0  # waxable floor patches only: pet mess adds to room_n but has no wax (bars stuck at 50%)
	var waxing := cur != null and (cur.wants_wax() or cur.waxed)
	var kinds := {}  # kind -> [left, initial] summed over the room's patches
	_pet_t -= delta
	if _pet_t <= 0.0:
		_pet_t = 0.2
		_pet_cache = _pet_by_room()
	var rooms := {}  # "area/room" -> [sum, n, stuck] over every patch (the base overview)
	var all_patches: Array[FloorPatch] = []
	var room_patches: Array[FloorPatch] = []
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		var rk0 := p.area + "/" + p.display_name
		var ra: Array = rooms.get(rk0, [0.0, 0, 0])
		ra[0] += _patch_frac(p)
		ra[1] += 1
		rooms[rk0] = ra
		all_patches.append(p)
		if p.area != area:
			continue
		total += _patch_frac(p)
		n += 1
		if cur and p.display_name == cur.display_name:
			room_sum += _patch_frac(p)
			wax_sum += p.wax_fraction()
			pol_sum += p.polish_fraction()
			if p.waxable:
				wax_n += 1
			room_n += 1
			room_patches.append(p)
			var ka := p.kind_amounts()
			for k: StringName in ka:
				var acc: Array = kinds.get(k, [0.0, 0.0])
				acc[0] += ka[k][0]
				acc[1] += ka[k][1]
				kinds[k] = acc
	# pet mess counts as one more piece of the room it started in (like one more patch), and a room with some left never reads 100
	for rk: String in _pet_cache:
		var pf := _pet_frac(_pet_cache[rk])
		if rk in rooms:
			rooms[rk][0] += pf
			rooms[rk][1] += 1
			if pf < 1.0:
				rooms[rk][2] += 1
		if rk.begins_with(area + "/") and area != "":
			total += pf
			n += 1
		if cur and rk == cur.area + "/" + cur.display_name:
			room_sum += pf
			room_n += 1
			for k: StringName in _pet_cache[rk]:
				var c: Vector2i = _pet_cache[rk][k]
				if c.y > 0:
					kinds[k] = [float(c.y - c.x), float(c.y)]
	# stuck things (StuckSpot) belong to no patch mask: count the ones standing in this room as one more kind
	if cur:
		var stuck_left := 0
		for s: StuckSpot in get_tree().get_nodes_in_group(StuckSpot.GROUP):
			for p: FloorPatch in room_patches:
				if p.contains(s.global_position, 0.0):
					stuck_left += 1
					break
		var rk := cur.area + "/" + cur.display_name
		var rugs_left := 0
		for r: Rug in get_tree().get_nodes_in_group(Rug.GROUP):
			if not r.done:
				for p: FloorPatch in room_patches:
					if p.contains(r.global_position, 0.0):
						rugs_left += 1
						break
		_rug_initial[rk] = maxi(_rug_initial.get(rk, 0), rugs_left)
		if _rug_initial[rk] > 0:
			kinds[&"tapete"] = [float(rugs_left), float(_rug_initial[rk])]
		_stuck_initial[rk] = maxi(_stuck_initial.get(rk, 0), stuck_left)
		if _stuck_initial[rk] > 0:
			kinds[&"grudado"] = [float(stuck_left), float(_stuck_initial[rk])]
	# things that are not in a patch's mask but count in their room: stuck things (gum, stickers, tape) and dirty rugs.
	# A room with one left never reads 100 (rooms[key][2] = how many).
	for s: StuckSpot in get_tree().get_nodes_in_group(StuckSpot.GROUP):
		for p: FloorPatch in all_patches:
			if p.contains(s.global_position, 0.05):
				rooms[p.area + "/" + p.display_name][2] += 1
				break
	for r: Rug in get_tree().get_nodes_in_group(Rug.GROUP):
		if r.done:
			continue
		for p: FloorPatch in all_patches:
			if p.contains(r.global_position, 0.0):
				rooms[p.area + "/" + p.display_name][2] += 1
				break
	var area_stuck := false
	for rk: String in rooms:
		if rk.begins_with(area + "/") and rooms[rk][2] > 0:
			area_stuck = true
	var room := minf(total / maxf(n, 1), 0.99) if area_stuck else total / maxf(n, 1)
	_room_cap.text = "SALA LIMPA" if area.is_empty() else area.to_upper()
	_room_bar.value = room * 100.0
	_room_value.text = "%d%%" % DSMolds.pct(room)
	_floor_chip.visible = false
	_update_goal(rooms)
	rooms_report = {}
	for rk: String in rooms:
		var rf := (rooms[rk][0] as float) / maxf(float(rooms[rk][1]), 1.0)
		rooms_report[rk] = {"pct": DSMolds.pct(minf(rf, 0.99) if (rooms[rk][2] as int) > 0 else rf), "blockers": rooms[rk][2]}
	_peek_t = maxf(_peek_t - delta, 0.0)
	var at_base := _expanded  # EXPANDED (d-pad down): every room with its %, plus the current room's open work and the rules
	_peek_a = lerpf(_peek_a, 1.0 if at_base else 0.0, 1.0 - exp(-9.0 * delta))
	if absf(_peek_a - (1.0 if at_base else 0.0)) < 0.01:
		_peek_a = 1.0 if at_base else 0.0
	_base_box.visible = _peek_a > 0.0
	_base_box.modulate.a = _peek_a
	if _peek_a > 0.0:
		_update_overview(rooms)
	var detail := _expanded  # collapsed (default): the contract + total %, the current room and what is left in it
	_rules_box.visible = detail and _rules_box.get_child_count() > 0
	_room_value.get_parent().visible = detail
	_room_bar.visible = detail
	_indent.visible = detail
	_obj_sum.visible = not detail
	_wax_box.modulate.a = 1.0
	_wax_box.visible = cur != null and not area.is_empty()  # (the indent container hides it while collapsed; the numbers keep updating)
	if _wax_box.visible:
		var v := room_sum / maxf(room_n, 1)
		if (rooms.get(cur.area + "/" + cur.display_name, [0, 0, 0])[2] as int) > 0:
			v = minf(v, 0.99)
		_wax_cap.text = cur.display_name.to_upper()
		_wax_bar.value = lerpf(_wax_bar.value, v * 100.0, 0.25)  # eases in, no jumps
		_wax_value.text = "%d%%" % DSMolds.pct(v)
		report = {"key": cur.area + "/" + cur.display_name, "pct": DSMolds.pct(v)}
		_obj_sum.text = _summary(cur.display_name, v, kinds, waxing)
		_update_kind_rows(cur.area + "/" + cur.display_name, kinds, waxing, wax_sum / maxf(wax_n, 1), pol_sum / maxf(wax_n, 1))
	elif not _kind_rows.is_empty():
		_update_kind_rows("", {}, false, 0.0)
	# a room that is completely done shows only its name and 100%: the sub-task rows fold away
	var room_done := _wax_box.visible and not waxing and _kind_rows.is_empty()
	_done_t = _done_t + delta if room_done else 0.0
	_rug_row.track(Rug.at(get_tree(), robot.global_position) if _wax_box.visible and _done_t < 1.2 else null, delta)
	card.reset_size()  # shrinks back when sub-rows fold away


## "Cozinha 40% · falta: pó, mancha": the collapsed panel's one line about the room you are in.
func _summary(room: String, v: float, kinds: Dictionary, waxing: bool) -> String:
	var left := PackedStringArray()
	if waxing:
		left.append("encerar")
	var known: Dictionary = robot.scanner.known if robot.scanner else {}
	for k: StringName in DirtKinds.KINDS:
		if kinds.has(k) and (kinds[k] as Array)[0] > 0.0:
			var nm := str(DirtKinds.KINDS[k]["name"])
			if k == &"pelo":
				nm = "Pelos"
			elif k == &"patinha":
				nm = "Patinhas de lama"
			var shown := k == &"poeira" or seen_kinds.has(k) or known.has(k)
			left.append(nm.to_lower() if shown else UNKNOWN)
	return "%s %d%%" % [room, DSMolds.pct(v)] + (" · falta: %s" % ", ".join(left) if not left.is_empty() else " · tudo limpo aqui")


## A patch's share of its room: the cleaning, plus the wax and polish steps of a waxable floor (so a room
## reads 100% only when everything in it is done).
## Pet mess per room (the room of the patch whose footprint holds where each piece started): hair + fluff merged.
func _pet_by_room() -> Dictionary:
	var out := {}
	var pets := get_tree().get_nodes_in_group(PetMess.GROUP)
	if pets.is_empty():
		return out
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		var rect := Rect2(p.global_position.x - p.size.x * 0.5, p.global_position.z - p.size.y * 0.5, p.size.x, p.size.y)
		var rk := p.area + "/" + p.display_name
		var e: Dictionary = out.get(rk, {&"pelo": Vector2i.ZERO, &"patinha": Vector2i.ZERO})
		for pm: PetMess in pets:
			var k: Dictionary = pm.kinds_in(rect)
			e[&"pelo"] += (k[&"pelo"] as Vector2i) + (k[&"bolinha"] as Vector2i)
			e[&"patinha"] += k[&"patinha"] as Vector2i
		out[rk] = e
	for rk: String in out.keys():
		var e: Dictionary = out[rk]
		if (e[&"pelo"] as Vector2i).y + (e[&"patinha"] as Vector2i).y == 0:
			out.erase(rk)
	return out


func _pet_frac(e: Dictionary) -> float:
	var done := 0
	var all := 0
	for k: StringName in e:
		done += (e[k] as Vector2i).x
		all += (e[k] as Vector2i).y
	return 1.0 if all == 0 else float(done) / float(all)


## The objective header: the active contract (or "Deixar tudo limpo") and how much of the whole level is done, plus its rules.
func _update_goal(rooms: Dictionary) -> void:
	var sum := 0.0
	var cnt := 0.0
	for rk: String in rooms:
		sum += rooms[rk][0]
		cnt += rooms[rk][1]
	var eco := get_node_or_null(^"/root/Economy")
	var contract: Dictionary = eco.active_contract if eco else {}
	var title := str(contract.get("title", "Deixar tudo limpo"))
	var f := sum / cnt if cnt > 0.0 else 0.0
	_obj_title.text = ("OBJETIVO · %s" % title).to_upper() if not contract.is_empty() else "OBJETIVO · DEIXAR TUDO LIMPO"
	_obj_pct.text = "%d%%" % DSMolds.pct(f)
	_obj_bar.value = lerpf(_obj_bar.value, f * 100.0, 0.25)
	_update_rules(contract)
	hint_bar.has_contract = not contract.is_empty()


const RULE_TEXT := {
	&"alergico": "Precisa do Sabão Plus",
	&"noite": "À noite, sem luz: use a lanterna",
	&"frageis": "Objetos frágeis: não derrube nada",
	&"capricho": "Exigente: 5 estrelas pagam mais",
}

## One line per active twist that changes play (a red stop icon, then the rule).
func _update_rules(contract: Dictionary) -> void:
	var tags: Array = contract.get("tags", [])
	var key := ",".join(PackedStringArray(tags.map(func(t: Dictionary) -> String: return str(t.id))))
	if key == _rules_key:
		return
	_rules_key = key
	for c in _rules_box.get_children():
		_rules_box.remove_child(c)
		c.queue_free()
	for t: Dictionary in tags:
		if RULE_TEXT.has(t.id):
			_rules_box.add_child(DSMolds.locked_note(RULE_TEXT[t.id], HudStyle.PEACH.darkened(0.4), 16, "stop"))
	_rules_box.visible = _rules_box.get_child_count() > 0


func _patch_frac(p: FloorPatch) -> float:
	var f := p.clean_fraction()
	if p.waxable:
		f = 0.5 * f + 0.25 * p.wax_fraction() + 0.25 * p.polish_fraction()
	return f


## At the base: one summary row per room with its %, grouped by area, no sub-tasks.
func _update_overview(rooms: Dictionary) -> void:
	var keys: Array = rooms.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:  # by area (Casa first), then the order patches were found
		var aa := a.get_slice("/", 0)
		var ab := b.get_slice("/", 0)
		return aa < ab if aa != ab else false)
	var i := 0
	var last_area := ""
	for key: String in keys:
		var area := key.get_slice("/", 0)
		if area != last_area:  # a small caption per area
			last_area = area
			var cap: Label = _sum_rows.get("#" + area)
			if cap == null:
				cap = HudStyle.body(area.to_upper(), 14, HudStyle.INK_SOFT, 700)
				_sum_rows["#" + area] = cap
				_base_box.add_child(cap)
			_base_box.move_child(cap, i)
			i += 1
		var row: DSMolds.SummaryRow = _sum_rows.get(key)
		if row == null:
			row = DSMolds.summary_row(key.get_slice("/", 1), 0.0)
			_sum_rows[key] = row
			_base_box.add_child(row)
		_base_box.move_child(row, i)
		i += 1
		var rf := (rooms[key][0] as float) / maxf(float(rooms[key][1]), 1.0)
		row.set_fraction(minf(rf, 0.99) if (rooms[key][2] as int) > 0 else rf)


## The % each visible sub-row of the current room shows (tests: none may read 100 while the room is below it).
func rows_pct() -> Array[int]:
	var out: Array[int] = []
	for id: StringName in _kind_rows:
		var v := (_kind_rows[id] as KindRow).pct()
		out.append(v)
	return out


## Sub-rows under the current room: one per dirt kind still in it (name or "???" until scanned; poeira is known from the start: you drive over it), or
## one yellow "Encerar" row once the room is clean wood. Rows pop in/out (KindRow).
func _update_kind_rows(room: String, kinds: Dictionary, waxing: bool, wax: float, polish := 0.0) -> void:
	if room != _kinds_room:
		_kinds_room = room
		for id: StringName in _kind_rows.keys():
			_kind_rows[id].fold()
		_kind_rows.clear()
	var want := {}  # id -> [label, fraction, color]
	if waxing:
		# wax in two steps, both bars together: circle applies (Encerar), square polishes (Polir)
		want[&"__wax"] = ["Encerar", wax, WAX_BAR]
		want[&"__polish"] = ["Polir", polish, POLISH_BAR]
	else:
		var known: Dictionary = robot.scanner.known if robot.scanner else {}
		for k: StringName in DirtKinds.KINDS:  # fixed order
			if not kinds.has(k):
				continue
			var a: Array = kinds[k]
			if a[0] <= 0.0:
				continue  # this kind is all gone: its row folds away
			var label: String = DirtKinds.KINDS[k]["name"] if (k == &"poeira" or seen_kinds.has(k) or known.has(k)) else UNKNOWN
			if k == &"pelo":
				label = "Pelos" if (seen_kinds.has(k) or known.has(k) or known.has(&"bolinha") or seen_kinds.has(&"bolinha")) else UNKNOWN
			elif k == &"patinha" and label != UNKNOWN:
				label = "Patinhas de lama"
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
		_name = HudStyle.body("", 14, HudStyle.INK_SOFT, 700)
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name.clip_text = true
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_inner.add_child(_name)
		_bar = ProgressBar.new()
		_bar.custom_minimum_size = Vector2(100, 8)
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
		_value = HudStyle.body("0%", 14, HudStyle.INK, 700)
		_value.custom_minimum_size.x = 38
		_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_inner.add_child(_value)

	func pct() -> int:
		return _last_pct

	var _last_pct := 0

	func set_info(text: String, frac: float) -> void:
		_last_pct = DSMolds.pct(frac)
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
		_value.text = "%d%%" % DSMolds.pct(frac)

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
	var cap := HudStyle.body(caption, 16, HudStyle.INK_SOFT, 700)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(cap)
	var value := HudStyle.title("0%", 26, HudStyle.INK)
	row.add_child(value)
	return value


## Bar fill with a glossy top edge (vinyl toy).
func _fill(color: Color) -> HudStyle.Squircle:
	var s := HudStyle.box(color, 11)
	s.top = color.lightened(0.45)
	return s


func _bar(fill: HudStyle.Squircle) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 14)
	b.show_percentage = false
	b.step = 0.1
	b.value = 100.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override(&"background", HudStyle.box(HudStyle.TRACK, 7))
	b.add_theme_stylebox_override(&"fill", fill)
	return b
