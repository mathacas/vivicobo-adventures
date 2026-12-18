class_name ContractFlow
extends RefCounted
## Contract flow glue (data-driven): which level a contract plays in, the active contract in the save, and the payment at the end.
##   accept(contract)  -> stores Economy.active_contract, hands the contract to the level loaders, returns the level scene
##   settle(result)    -> pays the total once (ledger "contract:<seed>"), clears the active contract, saves
## The mapping lives in LEVEL_BY_SIZE / DARK_VARIANT: a new level for a contract kind = one line here.

## Contract size -> the level it is played in (until HouseGen builds one per contract, Casa gerada takes the big ones).
const LEVEL_BY_SIZE := {
	"PP": "res://scenes/levels/kitnet.tscn",
	"P": "res://scenes/levels/kitnet.tscn",
	"M": "res://scenes/levels/fase1.tscn",
	"G": "res://scenes/levels/casa_gerada.tscn",
	"GG": "res://scenes/levels/casa_gerada.tscn",
}
## The same level with the lights off (contracts with the "noite" twist) where one exists.
const DARK_VARIANT := {
	"res://scenes/levels/fase1.tscn": "res://scenes/levels/fase1_escura.tscn",
	"res://scenes/levels/mercadinho.tscn": "res://scenes/levels/mercadinho_escuro.tscn",
}
const FALLBACK := "res://scenes/levels/fase1.tscn"


static func _eco() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("/root/Economy")


## The level scene a contract is played in.
static func scene_for(contract: Dictionary) -> String:
	var scene: String = LEVEL_BY_SIZE.get(str(contract.get("size", "M")), FALLBACK)
	if contract.get("dark", false):
		scene = DARK_VARIANT.get(scene, scene)
	return scene if ResourceLoader.exists(scene) else FALLBACK


## The player took a contract: it becomes the save's active one and the level loaders pick it up. Returns the scene to load.
static func accept(contract: Dictionary) -> String:
	var eco := _eco()
	eco.active_contract = contract.duplicate(true)
	eco.save_progress()
	CleanRewards.next_contract = contract
	CasaGeradaLevel.pending_contract = contract
	return scene_for(contract)


## The results were confirmed: pay the total (once per contract), clear the active contract, save. Returns the tokens paid.
static func settle(result: Dictionary, level_key := "") -> int:
	var eco := _eco()
	var c: Dictionary = eco.active_contract
	if level_key == "":
		level_key = "contract:%d" % int(c.get("seed", 0))
	var first: bool = not eco.was_paid(level_key, &"contract")
	var paid: int = eco.earn(level_key, &"contract", int(result.get("total", 0)))  # same key again pays 0
	if first:  # a replayed contract neither pays nor moves debts again
		eco.settle_debts(result.get("debt_cut", []))  # the "Dívida com" lines went to the clients they owed
		eco.add_debt(str(c.get("client", "")), int(result.get("debt", 0)))  # broken vases took it below 0
	eco.remember_client(c)  # the client book: the board may bring them back (ContractCatalog.past_from)
	eco.active_contract = {}
	eco.save_progress()
	return paid


## Scene change with a soft start (human: the level used to pop in): a quick fade to black, the change, black held until the new
## scene's first frames are ready, then an ease-out fade (~0.4 s). The black layer lives on the root, so it survives the change.
static func go(scene: String, fade_out := 0.18, fade_in := 0.4) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var layer := CanvasLayer.new()
	layer.layer = 200
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_STOP  # no clicks while it covers the screen
	black.modulate.a = 0.0
	layer.add_child(black)
	tree.root.add_child(layer)
	var t := layer.create_tween()
	t.tween_property(black, ^"modulate:a", 1.0, fade_out).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await t.finished
	tree.change_scene_to_file(scene)
	for i in 6:  # hold black until the first frames of the new scene are drawn
		await tree.process_frame
	var t2 := layer.create_tween()
	t2.tween_property(black, ^"modulate:a", 0.0, fade_in).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await t2.finished
	layer.queue_free()
