class_name CleanRewards
extends Node
## Cleaning -> Vivico Tokens (docs/arquitetura.md "Sources: cleaning -> wallet"). Level-attached adapter:
## cleaning systems never call Economy; this listens to their signals and calls Economy.earn with a
## stable unit key, so a piece pays once per save (Economy's ledger is the anti-farm rule).
##   CleanRewards.attach(level)   after the floors, rugs, stuck spots and robot exist
## Pays nothing outside Levels.LIST (gallery, test scenes). Also hands ownership to the robot there
## (Economy.apply_to) and tells Economy which bought tools the scanner found a need for.
## Progress steps (25/50/75 % of a floor's INITIAL dirt) use a high-water mark polled a few times a
## second: dirt added later (wet trace, mud, paint) lowers the fraction but never re-pays a step.

const PAY_STEP := 1        ## each 25 % of a 2 x 2 m floor
const PAY_PATCH := 5       ## a floor 100 %
const PAY_STUCK := 3       ## gum / sticker / tape scraped off
const PAY_RUG_PASS := 8    ## a rug wash pass
const PAY_WAX := 4         ## a wood floor waxed and polished
const PAY_RUG_PER_PASS := 10  ## a whole rug: x its passes
const PAY_ROOM := 30       ## a room 100 % ...
const PAY_ROOM_PER_PATCH := 4  ## ... + this per floor in it
const PAY_LEVEL := 150     ## every floor and rug of the level
const STEP_POLL := 0.25    ## s between progress-step checks
const GROUP := &"clean_rewards"  ## the active adapter (the HUD coin counter shows only when one exists)

var level: Node
var level_key := ""        ## the level scene path ("" = pays nothing)
## Contracts (Serviços): the terminal sets next_contract (a ContractCatalog dictionary) before loading the
## house; this adapter takes it, pays into the ledger "contract:<seed>" and tracks the job for the results
## screen: tally() (what was cleaned, Vivico Tokens per kind), penalties, result() = ContractCatalog.payout.
static var next_contract := {}
var contract := {}
var _tally := {}            ## reason -> {"count", "tokens"}
var _penalties: Array[String] = []
var _vases: Array = []      ## [{label, amount}] broken vases (add_vase_broken)
var _previewed := {}        ## contract piece keys already shown as "+N" this visit (they pay nothing: settle does)
var soap_wrong := false     ## soap was used at an allergic client without the Sabão Plus (the antiallergic one)
var _soap_last := -1.0      ## the robot's soap tank at the last poll (it drops = soap was used)
var _eco: Node
var _best := {}            ## FloorPatch -> highest step paid/seen (0..3)
var _poll := 0.5             ## first poll (start snapshot, step baseline) after the level's unreachable-dirt clear (2 physics frames, deferred)
var _checked := false
var _start := {}            ## amounts_left() at the start (first poll): measure() counts the work past it
var _snapped := false
const MIN_LEFT := 1e-3       ## less than this of a kind at the start = the room never had it


static func attach(lvl: Node) -> CleanRewards:
	var r := CleanRewards.new()
	r.name = "CleanRewards"
	r.level = lvl
	lvl.add_child(r)
	return r


func _ready() -> void:
	_eco = get_node_or_null(^"/root/Economy")
	if level == null:
		level = get_parent()
	contract = next_contract
	next_contract = {}
	if _eco == null or (contract.is_empty() and Levels.index_of(level.scene_file_path) == -1):
		level_key = ""
		set_process(false)
		return
	level_key = level.scene_file_path if contract.is_empty() else "contract:%d" % int(contract.get("seed", 0))
	add_to_group(GROUP)
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		_best[p] = -1  # baseline taken on the first poll (after the deferred unreachable-dirt clear)
		p.completed.connect(_on_patch_done)
		p.waxed_done.connect(_on_waxed)
	for r: Rug in get_tree().get_nodes_in_group(Rug.GROUP):
		r.pass_completed.connect(_on_rug_pass)
		r.completed.connect(_on_rug_done)
	for s: Node in level.find_children("*", "StuckSpot", true, false):
		(s as StuckSpot).scraped_off.connect(_on_stuck.bind(s))
	var tidy := level.get_node_or_null(^"PropTidy") as PropTidy
	if tidy:
		tidy.room_completed.connect(_on_room)
	var robot := _robot()
	if robot:
		_reapply()
		if robot.scanner:
			robot.scanner.scanned.connect(_on_scanned)
	_eco.unlocked.connect(_reapply.unbind(1))
	_eco.upgraded.connect(_reapply.unbind(2))
	if not (contract.get("lost", {}) as Dictionary).is_empty():
		LostCarry.attach.call_deferred(level)  # achados: vacuumed items stick to the robot, the pad by the dock takes them
	for pm: Node in get_tree().get_nodes_in_group(PetMess.GROUP):
		_hook_pet(pm)
	get_tree().node_added.connect(_hook_pet)


## Pet mess gates the level bonus: re-check when the last piece goes (PetMess may be attached later).
func _hook_pet(n: Node) -> void:
	var pm := n as PetMess
	if pm == null or pm.has_meta(&"rewards_hooked"):
		return
	pm.set_meta(&"rewards_hooked", true)
	pm.cleared.connect(_check_level)


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = STEP_POLL
	if not _checked:  # a level instanced as a preview (not the scene being played) never pays
		_checked = true
		if get_tree().current_scene != level:
			if not contract.is_empty():
				next_contract = contract  # hand the job back to the level that is really played
			level_key = ""
			remove_from_group(GROUP)
			set_process(false)
			return
	_check_soap()
	if not _snapped:
		_snapped = true
		_start = amounts_left()  # same moment as the step baseline (after the deferred unreachable-dirt clear)
	for p: FloorPatch in _best:
		if not is_instance_valid(p):
			continue
		var step := mini(floori(p.clean_fraction() * 4.0 + 1e-4), 3)
		if _best[p] < 0:  # what the level starts with (clean floors, cleared corners) never pays
			_best[p] = 3 if p.done else step
			continue
		while _best[p] < step:
			_best[p] += 1
			_pay("patch:%s#%d" % [_where(p), _best[p]], PAY_STEP, &"piso", p.global_position)


func _robot() -> Robot:
	return get_tree().get_first_node_in_group(&"robot") as Robot


func _reapply() -> void:
	var robot := _robot()
	_eco.apply_to(robot)


## A unit key that survives reloads: what it is, its room name, and where it stands (cm).
func _where(n: Node3D) -> String:
	var room := ""
	var fp := n as FloorPatch
	if fp:
		room = fp.display_name
	return "%s@%d,%d" % [room, roundi(n.global_position.x * 100.0), roundi(n.global_position.z * 100.0)]


func _pay(key: String, amount: int, reason: StringName, pos: Vector3) -> int:
	if level_key == "":
		return 0
	var got := 0
	if contract.is_empty():
		got = _eco.earn(level_key, StringName(key), amount, reason, pos)
	elif not _previewed.has(key):  # a contract: nothing reaches the wallet before delivery (human), only a preview
		_previewed[key] = true
		got = amount
		_eco.previewed.emit(amount, reason, pos)
	var t: Dictionary = _tally.get_or_add(reason, {"count": 0, "tokens": 0})
	t.count += 1  # counted even when the ledger pays 0: the results screen lists what was cleaned
	t.tokens += got
	return got


func _on_patch_done(p: FloorPatch) -> void:
	_best[p] = 3  # any step not reached yet pays with it (finished fast between two polls)
	for s in range(1, 4):
		_pay("patch:%s#%d" % [_where(p), s], PAY_STEP, &"piso", p.global_position)
	_pay("patch:%s" % _where(p), PAY_PATCH, &"piso", p.global_position)
	_check_level()


func _on_waxed(p: FloorPatch) -> void:
	_pay("wax:%s" % _where(p), PAY_WAX, &"cera", p.global_position)


func _on_stuck(s: Node3D) -> void:
	_pay("stuck:%s" % _where(s), PAY_STUCK, &"grudado", s.global_position)


func _on_rug_pass(r: Rug, done: int, _total: int) -> void:
	_pay("rug:%s#%d" % [_where(r), done], PAY_RUG_PASS, &"lavagem", r.global_position)


func _on_rug_done(r: Rug) -> void:
	_pay("rug:%s" % _where(r), PAY_RUG_PER_PASS * maxi(r.wash_passes, 1), &"tapete", r.global_position)
	_check_level()


func _on_room(room_name: String, patches: Array) -> void:
	var c := Vector3.ZERO
	for p: FloorPatch in patches:
		c += p.global_position
	c /= maxf(patches.size(), 1)
	_pay("room:%s" % room_name, PAY_ROOM + PAY_ROOM_PER_PATCH * patches.size(), &"comodo", c)


func _check_level() -> void:
	var patches := get_tree().get_nodes_in_group(FloorPatch.GROUP)
	for p: FloorPatch in patches:
		if not p.done:
			return
	if PetMess.left_in_patches(get_tree(), patches) > 0:
		return
	for r: Rug in get_tree().get_nodes_in_group(Rug.GROUP):
		if not r.done:
			return
	var robot := _robot()
	_pay("level", PAY_LEVEL, &"fase", robot.global_position if robot else Vector3.ZERO)
	if level_key == "res://scenes/levels/fase1.tscn":
		_eco.grant(&"caixa_dourada")  # finishing Fase 1 opens the Caixinha Pro Max (BoxTable "needs")


## Gate safety: a bought tool shows at the Oficina once the scanner met dirt that needs it.
func _on_scanned(result: Dictionary) -> void:
	for n: Dictionary in result.get("needs", []):
		if not n.get("owned", true) and StringName(n.id) in _eco.BUYABLE_TOOLS:
			_eco.mark_needed(StringName("tool:%s" % n.id))


# --- contract tracking (results screen) -----------------------------------------------------------

## What was cleaned this visit: reason -> {count, tokens}. Reasons: piso (25 % steps + floors), cera,
## grudado, lavagem, tapete, comodo, fase.
func tally() -> Dictionary:
	return _tally.duplicate(true)


## An "ônus" (a broken vase, soap on an allergic client's floor): one line each on the results.
func add_penalty(note: String) -> void:
	_penalties.append(note)


## A vase the robot broke (colecao_vasos): its value is a loss line that may take the contract below 0, a
## debt to the client (ContractCatalog.payout "vases"; Economy.add_debt on delivery).
func add_vase_broken(value: int, label := "Vaso quebrado") -> void:
	_vases.append({"label": label, "amount": value})


func penalties() -> Array[String]:
	return _penalties.duplicate()


## 0..1: the work done this visit, the mean over the rooms of how much of each dirt kind the room
## STARTED with is gone (human: delivering at once paid 23 and 1 star, because the start-clean floors
## counted). The contract's "Serviço N%". 0 until the start snapshot is taken; 1 when nothing was dirty.
func clean_fraction() -> float:
	if not _snapped:
		return 0.0
	var rooms: Array = measure().rooms
	if rooms.is_empty():
		return 1.0
	var s := 0.0
	for r: Dictionary in rooms:
		s += float(r.f)
	return s / rooms.size()


## 0..1: how clean the floors are right now, including what was already clean at the start.
func floor_state() -> float:
	var got := 0.0
	var total := 0.0
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		var w := p.size.x * p.size.y
		total += w
		got += w * (1.0 if p.done else p.clean_fraction())
	for r: Rug in get_tree().get_nodes_in_group(Rug.GROUP):
		total += 1.0
		got += 1.0 if r.done else 0.0
	return got / total if total > 0.0 else 1.0


## Dirt left right now, per room (FloorPatch.display_name) and kind: floor kinds (FloorPatch.kind_amounts:
## poeira, mancha / oleo / tinta_seca, tinta), pet mess (PetMess.kinds_in: pelo, bolinha, patinha; tufts by
## where they are now), rugs not washed (tapete, 1 each) and wood not waxed yet (cera, bonus only).
## Grass is not here: mowing is a bonus task, never required.
func amounts_left() -> Dictionary:
	var out := {}
	var pets := get_tree().get_nodes_in_group(PetMess.GROUP)
	var patches := get_tree().get_nodes_in_group(FloorPatch.GROUP)
	for p: FloorPatch in patches:
		var room: Dictionary = out.get_or_add(p.display_name if p.display_name != "" else "Casa", {})
		var a := p.kind_amounts()
		for k: StringName in a:
			if k != &"grama":
				room[k] = float(room.get(k, 0.0)) + float(a[k][0])
		if p.waxable:
			room[&"cera"] = float(room.get(&"cera", 0.0)) + 1.0 - p.wax_fraction()
		var rect := Rect2(p.global_position.x - p.size.x * 0.5, p.global_position.z - p.size.y * 0.5, p.size.x, p.size.y)
		for pm: PetMess in pets:
			var ks := pm.kinds_in(rect)
			for k: StringName in ks:
				var v: Vector2i = ks[k]
				if v.y > 0:
					room[k] = float(room.get(k, 0.0)) + float(v.y - v.x)
	for r: Rug in get_tree().get_nodes_in_group(Rug.GROUP):
		for p: FloorPatch in patches:
			if p.contains(r.global_position):
				var room: Dictionary = out.get_or_add(p.display_name if p.display_name != "" else "Casa", {})
				room[&"tapete"] = float(room.get(&"tapete", 0.0)) + (0.0 if r.done else 1.0)
				break
	return out


## What this visit did, measured from the start snapshot (ContractCatalog.payout input):
##   {rooms: [{name, task, f, kinds: {kind: 0..1 cleaned}, area (m², the room's weight)}], heavy: {kind: 0..1 cleaned, whole house}}
## Only rooms (and kinds) that started dirty are listed; f = mean of their kinds; task = the contract's
## comodo_<room> id when one matches the room name (else &"").
func measure() -> Dictionary:
	var now := amounts_left()
	var start: Dictionary = _start if _snapped else now
	var rooms: Array = []
	var h0 := {}
	var h1 := {}
	var area := {}  # room -> m² of floor: its weight in the contract
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		var nm := p.display_name if p.display_name != "" else "Casa"
		area[nm] = float(area.get(nm, 0.0)) + p.size.x * p.size.y
	for room: String in start:
		var kinds := {}
		var s := 0.0
		for k: StringName in start[room]:
			var l0 := float(start[room][k])
			var l := float((now.get(room, {}) as Dictionary).get(k, 0.0))
			if k in ContractCatalog.HEAVY:
				h0[k] = float(h0.get(k, 0.0)) + l0
				h1[k] = float(h1.get(k, 0.0)) + minf(l, l0)
			if k == &"cera" or l0 <= MIN_LEFT:
				continue
			kinds[k] = clampf(1.0 - l / l0, 0.0, 1.0)
			s += kinds[k]
		if not kinds.is_empty():
			rooms.append({"name": room, "task": _task_for(room), "f": s / kinds.size(), "kinds": kinds, "area": float(area.get(room, 1.0))})
	var heavy := {}
	for k: StringName in h0:
		if h0[k] > MIN_LEFT:
			heavy[k] = clampf(1.0 - h1[k] / h0[k], 0.0, 1.0)
	return {"rooms": rooms, "heavy": heavy}


func _task_for(room: String) -> StringName:
	var want := "comodo_" + room.to_lower().replace(" ", "_")
	for t: Dictionary in contract.get("tasks", []):
		var id := str(t.id)
		if id == want or (id.begins_with(want + "_") and want != "comodo_quarto"):
			return t.id
	return &""


## The results screen: ContractCatalog.payout (rows: base, one "Não limpou" minus per room / kind left,
## bonuses, total; stars) plus the tally, the penalty notes and what cleaning itself paid on the way.
## Does not pay: the caller hands the total to Economy.earn(level_key, &"contract", total, ...) once
## (so redoing a contract pays 0). "measure" is what payout read (hosts that re-run payout pass it back).
func result(extras_done: Array = [], time_left := -1.0) -> Dictionary:
	var m := measure()
	var out := {"tally": tally(), "penalty_notes": penalties(), "clean": clean_fraction(), "floor_state": floor_state(),
		"measure": m, "level_key": level_key}
	var earned := 0
	for t: Dictionary in _tally.values():
		earned += int(t.tokens)
	out.earned_cleaning = earned  # free play: what was paid live; a contract: only the "+N" previews (never paid: the total is)
	if not contract.is_empty():
		var drop := get_tree().get_first_node_in_group(LostDrop.GROUP) as LostDrop
		var dropped: Array = drop.items() if drop else []
		var named: Array = []
		if soap_wrong:
			named.append({"label": "Sabão comum (cliente alérgico)", "amount": int(round(int(contract.base_pay) * ContractCatalog.SOAP_WRONG))})
		var p := ContractCatalog.payout(contract, m, extras_done, time_left, _penalties.size(), _vases, dropped, named)
		# a vase debt to an earlier client takes DEBT_RATE of this pay first: one "Dívida com" line each
		var cut: Array = _eco.debt_cut(int(p.total)) if int(p.total) > 0 else []
		if not cut.is_empty():
			var rows: Array = p.rows
			var total_row: Dictionary = rows.pop_back()
			for d: Dictionary in cut:
				rows.append({"label": "Dívida com %s" % d.client, "amount": -int(d.amount), "kind": "debt", "client": d.client})
				p.lines.append(["Dívida com %s" % d.client, -int(d.amount)])
				p.total = int(p.total) - int(d.amount)
			total_row.amount = p.total
			rows.append(total_row)
		p.debt_cut = cut
		p.dropped = dropped
		out.merge(p)
	return out


## The allergic client (Economy.contract_requires): soap leaving the robot's Sabão tank without the Sabão
## Plus (the antiallergic one) is a loss line on the ledger (once per job).
func _check_soap() -> void:
	var need: Dictionary = _eco.contract_requires(contract) if _eco and not contract.is_empty() else {}
	var robot := _robot()
	if need.is_empty() or robot == null or soap_wrong:
		return
	var tank := float(robot.tanks.get(&"desengordurante", 0.0))
	if _soap_last >= 0.0 and tank < _soap_last - 0.01 and robot.soap_kind != &"plus":
		soap_wrong = true
		RobotSpeech.say("Ih! Esse cliente é alérgico... precisa do Sabão Plus.")
	_soap_last = tank
