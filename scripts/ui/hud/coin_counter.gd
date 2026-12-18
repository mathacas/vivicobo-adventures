class_name CoinCounter
extends Control
## Vivico Tokens WALLET (DS mold "Wallet", docs/design-system.md): the ONE wallet of every screen (house HUD, contracts, shop,
## results, hub, customizer). It anchors itself top-right at the SAFE margin: the number first, the coin on the RIGHT edge; the pill
## grows LEFTWARD with the digits up to 5 (99999), past that the width stops and the text shrinks. In the house HUD it shows only
## in levels that pay (CleanRewards active); elsewhere set `showcase = true`.
## On Economy.earned: a "+N" chip with the sparkle pops up from the pill (anticipation dip, back-ease
## pop, drift up, fade), the pill squashes and settles, and the number rolls up with an ease-out.


const ROLL_TIME := 0.6
const K := 320.0   ## pill spring (squash on a gain)
const C := 15.0

var _eco: Node
var _pill: PanelContainer
var _value: Label
var _icon: TextureRect
var _shown := 0.0      ## the number on screen (rolls toward Economy.coins)
var _from := 0.0
var _roll_t := 1.0
var _s := 0.0          ## pill squash spring
var _sv := 0.0
var _checked := false
var showcase := false   ## the DS showcase: always visible, no Economy needed


const GROUP := &"wallet"
static var _shared: CoinCounter
const LAYER := 120  ## over every menu (58 stations, 50 pause) and under the scene-change fade (200)


## THE wallet: one persistent instance on a top CanvasLayer of the root, created on first use and reused by every HUD / menu
## (the human: two wallets stacked over the base menu). It survives scene changes and is always visible.
static func shared() -> CoinCounter:
	var tree := Engine.get_main_loop() as SceneTree
	if is_instance_valid(_shared):
		return _shared
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	layer.name = "WalletLayer"
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var w := CoinCounter.new()
	w.showcase = true
	_shared = w
	layer.add_child(w)
	tree.root.add_child.call_deferred(layer)
	return w


const MAX_DIGITS := 5
const FONT := 28

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if self == _shared:
		add_to_group(GROUP)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN  # the pill grows toward the left edge, the right edge stays at the margin
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(HudStyle.SAFE))
	visible = false
	_eco = get_node_or_null(^"/root/Economy")
	_pill = HudStyle.panel(HudStyle.paper(999, 16, 6))
	add_child(_pill)
	var row := HudStyle.stack(false, 8)
	_pill.add_child(row)
	_value = HudStyle.title("0", FONT, HudStyle.PURPLE_DEEP)
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_value)
	_icon = DSMolds.token_icon(30)  # the coin on the right edge
	row.add_child(_icon)
	if _eco:
		_shown = _eco.coins
		_from = _shown
		_set_text(str(_eco.coins))
		_eco.coins_changed.connect(_on_coins)
		_eco.earned.connect(_on_earned)
		_eco.previewed.connect(_on_earned)  # a contract piece: the "+N" pops, the number waits for delivery


func _process(delta: float) -> void:
	if not _checked:  # the level's adapter exists only where cleaning pays (Levels.LIST)
		_checked = true
		visible = showcase or _eco != null and get_tree().get_first_node_in_group(CleanRewards.GROUP) != null
	if not visible:
		return
	_pill.pivot_offset = _pill.size * Vector2(1.0, 0.5)
	custom_minimum_size = _pill.size  # the top-right column lays this out by the pill's real width
	_sv += (-K * _s - C * _sv) * delta
	_s += _sv * delta
	_pill.scale = Vector2(1.0 + _s, 1.0 - _s * 0.7)  # squash and stretch, volume kept
	if _roll_t < 1.0:
		_roll_t = minf(_roll_t + delta / ROLL_TIME, 1.0)
		var e := 1.0 - pow(1.0 - _roll_t, 3.0)  # ease out: fast first, settles on the value
		_shown = lerpf(_from, float(_eco.coins), e)
		_set_text(str(roundi(_shown)))


func _on_coins(coins: int) -> void:
	_from = _shown
	_roll_t = 0.0 if coins > _shown else 1.0
	if coins <= _shown:
		_shown = coins
		_set_text(str(coins))


func _on_earned(amount: int, _reason: StringName, _pos: Vector3) -> void:
	if not visible:
		return
	_sv += 2.2 + minf(amount, 50) * 0.04  # a bigger prize kicks harder
	_pop(amount)


## "+N ✦" rises from the pill: dips first (anticipation), pops with a back ease, drifts up, fades.
func _pop(amount: int) -> void:
	var chip := HudStyle.panel(HudStyle.box(HudStyle.PURPLE, 999, 12, 4))
	var row := HudStyle.stack(false, 4)
	chip.add_child(row)
	row.add_child(HudStyle.title("+%d" % amount, 24 if amount < 20 else 30, HudStyle.PAPER))  # "+N", then the coin on the right
	row.add_child(DSMolds.token_icon(24))
	add_child(chip)
	chip.reset_size()
	chip.position = Vector2(_pill.size.x - chip.size.x, _pill.size.y * 0.4)  # under the pill, right-aligned: the amount pops out of it
	chip.pivot_offset = chip.size * 0.5
	chip.scale = Vector2(0.3, 0.3)
	chip.modulate.a = 0.0
	var tw := chip.create_tween()
	tw.tween_property(chip, ^"position:y", _pill.size.y * 0.5, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(chip, ^"modulate:a", 1.0, 0.08)
	tw.tween_property(chip, ^"scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(chip, ^"position:y", _pill.size.y + 16.0, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(chip, ^"modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(chip.queue_free)


## The number; past MAX_DIGITS the text shrinks so the pill stops growing.
func _set_text(t: String) -> void:
	_value.text = t
	var f := FONT if t.length() <= MAX_DIGITS else int(floor(FONT * float(MAX_DIGITS) / float(t.length())))
	_value.add_theme_font_size_override(&"font_size", f)
	_value.custom_minimum_size.x = DSMolds.WALLET_TEXT_W if t.length() > MAX_DIGITS else 0.0
