class_name ContractOverlay
extends CanvasLayer
## The active contract card over the game (L3 / K opens, L3 / ○ closes): the same ContractCard as the pause, time held while it
## is open. Tags: left / right; the task list: up / down.

const REASON := &"contract_overlay"
const W := 520.0
const H := 640.0

var card: ContractCard
var _veil: ColorRect


static func active_contract() -> Dictionary:
	var eco := (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"Economy")
	return eco.active_contract if eco else {}


func _ready() -> void:
	layer = 56
	process_mode = Node.PROCESS_MODE_ALWAYS
	_veil = ColorRect.new()
	_veil.color = Color(HudStyle.NIGHT, 0.45)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_veil)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	card = ContractCard.new()
	card.setup(active_contract(), ContractCard.room_progress(get_tree()), W, H)
	card.set_focus(0)
	center.add_child(card)
	TimeFlow.hold(REASON)
	UiSfx.play(&"tab")
	card.pivot_offset = Vector2(W, H) * 0.5
	card.scale = Vector2(0.6, 0.6)
	card.modulate.a = 0.0
	_veil.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_veil, ^"modulate:a", 1.0, 0.14)
	tw.tween_property(card, ^"modulate:a", 1.0, 0.1)
	tw.tween_property(card, ^"scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(_d: float) -> void:
	if Input.is_action_just_pressed(GameInput.MENU_LEFT):
		card.set_focus(card.tag_sel - 1)
	if Input.is_action_just_pressed(GameInput.MENU_RIGHT):
		card.set_focus(card.tag_sel + 1)
	card.scroll_by((Input.get_action_strength(GameInput.MENU_DOWN) - Input.get_action_strength(GameInput.MENU_UP)) * _d * 6.0)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(GameInput.CONTRACT) or event.is_action_pressed(GameInput.MENU_BACK):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	TimeFlow.release(REASON)
	UiSfx.play(&"back")
	queue_free()
