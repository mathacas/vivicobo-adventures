extends Node
## Economy (autoload "Economy", the first game autoload; docs/arquitetura.md "Economy / unlocks").
## Plain state, nothing visual: the wallet (Vivico Tokens; `coins` in code, `tokens` for UI), owned items/tools,
## Oficina upgrade levels and the paid ledger (anti-farm). 3 save slots: user://slot_N/progress.cfg, debounced;
## the main menu picks one (slots() / load_slot / new_slot), the last one used loads at boot.
## Cleaning code never calls this: CleanRewards (scripts/level/clean_rewards.gd) turns level signals
## into earn(). The robot stays the runtime truth: apply_to(robot) writes its items / tanks / flags.
## Provisional rules (planos/decisoes.md [PROVISÓRIO] Economia): a key already paid pays 0 again;
## the Thinner is bought at the Oficina; a box always gives a new item (roll_box).

signal coins_changed(coins: int)
signal earned(amount: int, reason: StringName, world_pos: Vector3)
## A contract piece cleaned: shown as a "+N" preview, NOT in the wallet (human: money moves only on delivery,
## through the ledger in ContractFlow.settle). CleanRewards emits it; the coin counter pops it.
signal previewed(amount: int, reason: StringName, world_pos: Vector3)
signal unlocked(item_key: StringName)
signal upgraded(id: StringName, level: int)
signal changed  ## anything in the save changed (wallet, unlocks, upgrades, ledger, slot)

const SLOTS := 3
const SLOT_PATH := "user://slot_%d/progress.cfg"
const LAST_SLOT := "user://slots.cfg"  ## which slot loads at boot
const SAVE_DELAY := 1.0  ## s after the last change
const REPEAT_RATE := 0.0  ## share paid for a key already paid (human: 0 for now; ~0.2 would be "faxina de manutenção")

## Tools that are bought (or found) instead of built in: their Robot.items flag = owns("tool:<id>").
## Every other tool the robot has today stays built in.
const BUYABLE_TOOLS: Array[StringName] = [&"thinner"]

## Oficina, fixed prices (planos/economia_desbloqueio.md "Tabela de preços"). id -> prices per level,
## the tool it needs, and what it turns on. The shop UI only lists this.
## Every tool has two upgrades (human): a one-time PLUS (quality; price band 3, 400-600) and a second axis
## in 2-3 levels (capacity = the tanks, or reach; bands 1-2, 150 then ~300). Plus ids write a flag on
## Robot.items; "lv" ids write their level on Robot.levels; tanks write Robot.tank_cap. Numbers and the
## why: planos/economia_desbloqueio.md "Melhorias por ferramenta".
const SHOP := {
	&"tool_thinner": {"name": "Thinner", "prices": [300], "grants": &"tool:thinner"},
	# Água: tank + nozzle reach (the always-on vacuum: ~7 % past the body, then 11 %, 15 %)
	&"tank_agua": {"name": "Tanque de Água +250 ml", "prices": [150, 300, 500], "tank": &"agua"},
	&"alcance_agua": {"name": "Bocal mais largo", "prices": [150, 300], "lv": true},
	&"agua_plus": {"name": "Água Plus", "prices": [400], "flag": &"agua_plus"},
	# Sabão: Plus (the antiallergic one: spends less, oil in one pass) + tank. The scrub has no upgrade.
	&"tank_desengordurante": {"name": "Tanque de Sabão +250 ml", "prices": [150, 300, 500], "tank": &"desengordurante"},
	&"sabao_plus": {"name": "Sabão Plus (antialérgico)", "prices": [450], "flag": &"sabao_plus"},
	# Cera: ONE Plus (spends less) + tank; the Politriz pad grows in levels
	&"tank_cera": {"name": "Tanque de Cera +250 g", "prices": [120, 250], "tank": &"cera"},
	&"cera_plus": {"name": "Cera Plus", "prices": [400], "flag": &"cera_plus"},
	&"politriz": {"name": "Politriz maior", "prices": [150, 300], "lv": true},
	# Cortador: Plus (a clean cut, no tufts under the robot) + reach (blades and the Soprar wind)
	&"cortador_plus": {"name": "Cortador Plus", "prices": [400], "flag": &"lamina_plus"},
	&"alcance_cortador": {"name": "Lâminas e sopro mais longe", "prices": [150, 300], "lv": true},
	# Secador: Plus (dries faster, the warm area spreads faster) + reach (the still-standing area grows wider)
	&"secador_turbo": {"name": "Secador Plus", "prices": [450], "flag": &"secador_turbo"},
	&"alcance_secador": {"name": "Secador mais largo", "prices": [150, 300], "lv": true},
	# Thinner: tank + Plus (dried paint in one pass, the better spatula: much less scraping)
	&"tank_thinner": {"name": "Tanque de Thinner +250 ml", "prices": [150, 300], "tank": &"thinner", "needs": &"tool:thinner"},
	&"thinner_plus": {"name": "Thinner Plus", "prices": [500], "flag": &"thinner_plus", "needs": &"tool:thinner"},
	# Lanterna (RobotLights): Plus = the better lamp, second axis = the bigger battery
	&"lanterna_plus": {"name": "Lanterna melhor", "prices": [450], "flag": &"lanterna_plus"},
	&"bateria_plus": {"name": "Bateria maior", "prices": [250], "flag": &"bateria_plus"},
}
const TANK_STEP := 250.0  ## ml (g) per tank level
## Soaps the Sabão slot can carry (the robot's product "desengordurante"): id -> [name (pt-BR), owned key ("" = always)].
const SOAPS := {&"comum": ["Sabão comum", ""], &"plus": ["Sabão Plus (antialérgico)", "sabao_plus"]}  ## owned key = the SHOP id bought ("" = always)
const RETURN_CHANCE := 0.5  ## a board brings back a past client this often (once the book has one)
const DEBT_RATE := 0.15     ## share of each later payout that goes to a vase debt (human: 10-20 %)

var coins := 0
var earned_total := 0
var owned := {}     ## item_key -> true
var unseen := {}    ## item_key -> true (NEW badge until mark_seen)
var upgrades := {}  ## shop id -> level
var paid := {}      ## level scene path -> {unit key: true}
var needed := {}    ## tool key -> true: the scanner met dirt that needs it (gate safety rule)
var clients := {}   ## client name -> ContractCatalog.past_from(...) of their last delivered contract (the client book)
var debts := {}     ## client name -> Vivico Tokens owed (broken vases only, ContractCatalog "Dívida")
var active_contract := {}  ## the contract being played (a ContractCatalog dictionary); {} = none. Set by ContractFlow.accept, cleared by settle
var slot := 1
var path := SLOT_PATH % 1  ## tests point it elsewhere
## UI names: the wallet as the player sees it.
var tokens: int:
	get: return coins
var brilhos: int:  ## old name, same value
	get: return coins
var _save_at := -1.0
var _look_kept := false  ## the look worn before ownership existed was granted (once per save)
var test_slots := false  ## tests: allow writing the real slot files while headless


func _ready() -> void:
	var cf := ConfigFile.new()
	var n := 1
	if cf.load(LAST_SLOT) == OK:
		n = clampi(int(cf.get_value("slots", "last", 1)), 1, SLOTS)
	slot = n
	path = SLOT_PATH % n
	load_progress()


func _process(delta: float) -> void:
	if _save_at < 0.0:
		return
	_save_at -= delta
	if _save_at < 0.0:
		save_progress()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if _save_at >= 0.0:
			save_progress()


# --- wallet -------------------------------------------------------------------------------------

## Pays `amount` for `key` in `level` once; a key already paid pays REPEAT_RATE of it. Returns what
## was paid. The whole anti-farm rule lives here: sources stay dumb.
func earn(level: String, key: StringName, amount: int, reason: StringName = &"", world_pos := Vector3.ZERO) -> int:
	var ledger: Dictionary = paid.get_or_add(level, {})
	var pay := amount if not ledger.has(key) else floori(amount * REPEAT_RATE)
	ledger[key] = true
	_changed()
	if pay <= 0:
		return 0
	coins += pay
	earned_total += pay
	coins_changed.emit(coins)
	earned.emit(pay, reason, world_pos)
	return pay


func was_paid(level: String, key: StringName) -> bool:
	return (paid.get(level, {}) as Dictionary).has(key)


func spend(n: int) -> bool:
	if n < 0 or coins < n:
		return false
	coins -= n
	coins_changed.emit(coins)
	_changed()
	return true


# --- unlocks --------------------------------------------------------------------------------------

func owns(item_key: StringName) -> bool:
	return owned.has(item_key)


func grant(item_key: StringName) -> void:
	if owned.has(item_key):
		return
	owned[item_key] = true
	unseen[item_key] = true
	_changed()
	unlocked.emit(item_key)


func mark_seen(item_key: StringName) -> void:
	if unseen.erase(item_key):
		_changed()


## The scanner met dirt that needs this tool: the Oficina shows it from now on.
func mark_needed(tool_key: StringName) -> void:
	if not needed.has(tool_key):
		needed[tool_key] = true
		_changed()


# --- Oficina --------------------------------------------------------------------------------------

func level_of(id: StringName) -> int:
	return int(upgrades.get(id, 0))


## Price of the next level, or -1 when maxed / unknown / its tool is missing.
func price_of(id: StringName) -> int:
	var e: Dictionary = SHOP.get(id, {})
	if e.is_empty():
		return -1
	if e.has("needs") and not owns(e.needs):
		return -1
	var lv := level_of(id)
	var prices: Array = e.prices
	if e.has("grants") and owns(e.grants):
		return -1
	return int(prices[lv]) if lv < prices.size() else -1


## Spends and applies one level of a shop entry. False when it cannot be bought (price or wallet).
func buy(id: StringName) -> bool:
	var price := price_of(id)
	if price < 0 or not spend(price):
		return false
	var e: Dictionary = SHOP[id]
	upgrades[id] = level_of(id) + 1
	if e.has("grants"):
		grant(e.grants)
	_changed()
	upgraded.emit(id, upgrades[id])
	return true


# --- robot ----------------------------------------------------------------------------------------

## Writes ownership and upgrades onto the robot (its fields are the in-game truth; it never reads
## the save). Called by CleanRewards when a level starts and again on every unlock / upgrade.
func apply_to(robot: Node) -> void:
	if robot == null or not is_instance_valid(robot):
		return
	var items: Dictionary = robot.get(&"items")
	for t: StringName in BUYABLE_TOOLS:
		items[t] = owns(StringName("tool:%s" % t))
	for id: StringName in SHOP:
		var e: Dictionary = SHOP[id]
		if e.has("flag"):
			items[e.flag] = level_of(id) > 0
	var cap: Dictionary = robot.get(&"tank_cap")
	for id: StringName in SHOP:
		var e: Dictionary = SHOP[id]
		if e.has("tank"):
			cap[e.tank] = float(Robot.TANK_BASE.get(e.tank, 500.0)) + TANK_STEP * level_of(id)
	if &"levels" in robot:  # second-axis levels (reach, pad size)
		var lv: Dictionary = robot.get(&"levels")
		for id: StringName in SHOP:
			if SHOP[id].get("lv", false):
				lv[id] = level_of(id)
	if &"soap_kind" in robot:
		robot.set(&"soap_kind", best_soap())


# --- save -----------------------------------------------------------------------------------------

func _changed() -> void:
	_save_at = SAVE_DELAY
	changed.emit()


func save_progress() -> Error:
	_save_at = -1.0
	if path.begins_with("user://slot_") and DisplayServer.get_name() == "headless" and not test_slots:
		return OK  # headless runs (smoke, probes) never touch the player's save slots
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var cf := ConfigFile.new()
	cf.set_value("meta", "saved_at", int(Time.get_unix_time_from_system()))
	cf.set_value("meta", "pct", done_pct())
	cf.set_value("wallet", "coins", coins)
	cf.set_value("wallet", "earned_total", earned_total)
	cf.set_value("contract", "active", active_contract)
	cf.set_value("clients", "book", clients)
	cf.set_value("clients", "debts", debts)
	cf.set_value("unlocks", "owned", owned.keys())
	cf.set_value("unlocks", "unseen", unseen.keys())
	cf.set_value("unlocks", "needed", needed.keys())
	cf.set_value("unlocks", "look_kept", _look_kept)
	cf.set_value("upgrades", "levels", upgrades)
	for level: String in paid:
		cf.set_value("paid", level, (paid[level] as Dictionary).keys())
	return cf.save(path)


func load_progress() -> void:
	coins = 0
	earned_total = 0
	owned = {}
	unseen = {}
	_look_kept = false
	needed = {}
	upgrades = {}
	paid = {}
	active_contract = {}
	clients = {}
	debts = {}
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		_keep_worn_look()
		return
	coins = int(cf.get_value("wallet", "coins", 0))
	earned_total = int(cf.get_value("wallet", "earned_total", 0))
	active_contract = cf.get_value("contract", "active", {})
	clients = cf.get_value("clients", "book", {})
	debts = cf.get_value("clients", "debts", {})
	for k: Variant in cf.get_value("unlocks", "owned", []):
		owned[StringName(k)] = true
	for k: Variant in cf.get_value("unlocks", "unseen", []):
		unseen[StringName(k)] = true
	for k: Variant in cf.get_value("unlocks", "needed", []):
		needed[StringName(k)] = true
	var ups: Dictionary = cf.get_value("upgrades", "levels", {})
	for k: Variant in ups:
		upgrades[StringName(k)] = int(ups[k])
	if cf.has_section("paid"):
		for level: String in cf.get_section_keys("paid"):
			var ledger := {}
			for k: Variant in cf.get_value("paid", level, []):
				ledger[StringName(k)] = true
			paid[level] = ledger
	_look_kept = bool(cf.get_value("unlocks", "look_kept", false))
	coins_changed.emit(coins)
	changed.emit()
	_keep_worn_look()


## Tests and the dev keys: back to a fresh save (nothing written until the next change).
func reset() -> void:
	var keep := path
	path = "user://__none__.cfg"
	load_progress()
	path = keep
	coins_changed.emit(coins)


# --- soaps: the robot always uses its best owned soap (human: no consumables, no equip choice) -----

## Soaps the player has, in SOAPS order (the regular one is always there).
func owned_soaps() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in SOAPS:
		var key: String = SOAPS[id][1]
		if key == "" or level_of(StringName(key)) > 0:
			out.append(id)
	return out


## The soap the robot uses: its best owned one (Sabão Plus once bought; it is the antiallergic one).
func best_soap() -> StringName:
	return owned_soaps().back()


## What a contract needs: {"upgrade": shop id, "label": pt-BR, "owned": bool} for the allergic client,
## {} for the rest. Without it the job still runs; soap used there is the "Sabão comum (cliente alérgico)"
## loss on the ledger. The ui shows it on the contract card ("Precisa do Sabão Plus", padlock if not owned).
func contract_requires(c: Dictionary) -> Dictionary:
	if &"alergico" in c.get("modifiers", []):
		return {"upgrade": &"sabao_plus", "label": "Precisa do Sabão Plus", "owned": level_of(&"sabao_plus") > 0}
	return {}


# --- clients: the book of past clients and what you owe them -------------------------------------

## A delivered contract's client goes into the book (ContractCatalog.past_from: one more visit), so the
## board can bring them back ("Cliente de volta", the painter's career, the collectors' episodes).
func remember_client(c: Dictionary) -> void:
	if c.is_empty() or str(c.get("client", "")) == "":
		return
	clients[str(c.client)] = ContractCatalog.past_from(c)
	_changed()


## The board's returning-client offer for board slot `seed`, or {} (none this time). About 1 in 2 boards
## bring one back once the book has someone; which client and whether depend only on the seed and the
## book, so the board is stable while you browse it.
func returning_offer(seed: int, owned_tools: Array) -> Dictionary:
	if clients.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	var visits := 0
	for k: String in clients:
		visits += int(clients[k].get("visits", 0))
	rng.seed = hash([seed, clients.size(), visits])
	if rng.randf() >= RETURN_CHANCE:
		return {}
	var names: Array = clients.keys()
	names.sort()
	var past: Dictionary = clients[names[rng.randi() % names.size()]]
	# a new seed per visit: its ledger key "contract:<seed>" pays again (the same seed twice would pay 0)
	return ContractCatalog.generate(seed + 7919 * visits, {"past_client": past, "owned_tools": owned_tools})


## Total owed to every client (the wallet shows it beside the Tokens).
func debt_total() -> int:
	var n := 0
	for k: String in debts:
		n += int(debts[k])
	return n


## A contract that broken vases pushed below 0: the client is owed the difference.
func add_debt(client: String, amount: int) -> void:
	if amount <= 0:
		return
	debts[client] = int(debts.get(client, 0)) + amount
	changed.emit()
	_changed()


## What a payout of `total` sends to the debts: DEBT_RATE of it, oldest client first, never more than owed.
## [{client, amount}] (does not change anything: settle_debts does).
func debt_cut(total: int) -> Array:
	var out: Array = []
	var left := int(round(total * DEBT_RATE))
	for k: String in debts:
		if left <= 0:
			break
		var n := mini(left, int(debts[k]))
		if n > 0:
			out.append({"client": k, "amount": n})
			left -= n
	return out


## Pays the debt_cut lines (ContractFlow.settle, after the contract's total was earned).
func settle_debts(cut: Array) -> void:
	for d: Dictionary in cut:
		var k := str(d.client)
		var rest := int(debts.get(k, 0)) - int(d.amount)
		if rest > 0:
			debts[k] = rest
		else:
			debts.erase(k)
	if not cut.is_empty():
		changed.emit()
		_changed()


# --- dev keys (debug builds): F9 +500 Vivico Tokens, F10 buy the Thinner (no shop UI yet) ----------------

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_F9:
		coins += 500
		coins_changed.emit(coins)
		_changed()
	elif k.keycode == KEY_F10:
		buy(&"tool_thinner")


# --- save slots (the main menu picks one) ---------------------------------------------------------

## Share of the game's levels finished 100 % in this save (0..100), for the slot card.
func done_pct() -> int:
	var n := 0
	for level: String in paid:
		if (paid[level] as Dictionary).has(&"level") and Levels.index_of(level) != -1:
			n += 1
	return roundi(100.0 * n / maxf(Levels.LIST.size(), 1.0))


func has_save(n := -1) -> bool:
	return FileAccess.file_exists(SLOT_PATH % (slot if n < 0 else n))


## One entry per slot for the menu: {n, used, date ("dd/mm/aaaa hh:mm", "" if empty), pct, tokens}.
func slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n in range(1, SLOTS + 1):
		var cf := ConfigFile.new()
		var used := cf.load(SLOT_PATH % n) == OK
		var date := ""
		if used:
			var t := Time.get_datetime_dict_from_unix_time(int(cf.get_value("meta", "saved_at", 0)) + int(Time.get_time_zone_from_system().bias) * 60)
			date = "%02d/%02d/%04d %02d:%02d" % [t.day, t.month, t.year, t.hour, t.minute]
		out.append({"n": n, "used": used, "date": date, "pct": int(cf.get_value("meta", "pct", 0)) if used else 0,
				"tokens": int(cf.get_value("wallet", "coins", 0)) if used else 0})
	return out


## Switches to slot n (saving the current one first if it has pending changes).
func load_slot(n: int) -> void:
	if _save_at >= 0.0:
		save_progress()
	slot = clampi(n, 1, SLOTS)
	path = SLOT_PATH % slot
	load_progress()
	_remember_slot()


## Starts slot n fresh (erases what was there) and switches to it.
func new_slot(n: int) -> void:
	if _save_at >= 0.0:
		save_progress()
	slot = clampi(n, 1, SLOTS)
	path = SLOT_PATH % slot
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	load_progress()
	save_progress()
	_remember_slot()


func _remember_slot() -> void:
	if DisplayServer.get_name() == "headless" and not test_slots:
		return
	var cf := ConfigFile.new()
	cf.set_value("slots", "last", slot)
	cf.save(LAST_SLOT)


# --- boxes ----------------------------------------------------------------------------------------

## Opens one box (BoxTable.BOXES id: caixinha, premium, dourada): BoxTable.roll picks the items (always new,
## a complete rarity moves up; item keys "<slot>:<id>", "fin:<id>", "pat:<id>", the same ones owns/grant/save use), this grants them and
## saves at once, before any animation (quitting mid-reveal never loses one). Returns BoxTable's
## {items: [{key, name, rarity, kind, slot, id}], refund}. The caller spends the price before and hands
## `refund` back (earn) after: this never touches the wallet.
func roll_box(box_id: StringName, rng: RandomNumberGenerator = null) -> Dictionary:
	var r := BoxTable.roll(box_id, func(k: String) -> bool: return owns(StringName(k)), rng)
	for it: Dictionary in r.items:
		grant(StringName(it.key))
	save_progress()
	return r


## Unlocked by default: everything no box gives is free (BoxTable.key_for == ""), and whatever box item
## the robot already wears (user://robot_look.cfg, from before ownership existed) is granted once per
## save, so nobody loses a look. Keys: "<slot>:<id>" accessories, "fin:<id>" finish, "pat:<id>" pattern.
var look_path := RobotLook.PATH  ## tests point it elsewhere


func _keep_worn_look() -> void:
	if _look_kept:
		return
	_look_kept = true
	# the starting look (RobotModel defaults: Plástico, Lisa, no accessory) is free in the plan; granted anyway
	# in case a box ever lists one of them
	var worn := [[&"acabamento", "plastico"], [&"estampa", "lisa"]]
	var cf := ConfigFile.new()
	if cf.load(look_path) == OK:
		worn.append([&"acabamento", cf.get_value("look", "body_finish", "")])
		worn.append([&"estampa", cf.get_value("look", "body_pattern", "")])
		for slot: StringName in RobotModel.ACCESSORIES:
			worn.append([slot, cf.get_value("look", str(slot), "")])
	for w: Array in worn:
		if str(w[1]) == "":
			continue
		var k := BoxTable.key_for(w[0], StringName(str(w[1])))
		if k != "" and not owned.has(StringName(k)):
			owned[StringName(k)] = true  # already theirs: no NEW badge, no unlock fanfare
	_changed()
