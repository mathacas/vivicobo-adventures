class_name Loja
extends Control
## The shop screen (hub menu and the base station): two pages, Oficina (tools / tanks / upgrades) and Caixas (gacha), switched with
## Q / E (L1 / R1). A page's own back closes the Loja; the tab strip is DS tab pills. A box opening in progress locks the tabs.
## Buying a missing product mid-level works the same: the station instances this scene.

signal closed

const PAGES := ["Oficina", "Caixas"]

var page := 0
var content: Control  ## the open page (Oficina or GachaReveal)

var _tabs: HBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tabs = HudStyle.stack(false, 8)
	_tabs.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_tabs.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tabs.offset_top = HudStyle.TAB_TOP
	add_child(_tabs)
	_open_page(0)


func _open_page(i: int) -> void:
	page = wrapi(i, 0, PAGES.size())
	if content:
		content.queue_free()
	content = load(["res://scenes/ui/oficina.tscn", "res://scenes/ui/gacha_reveal.tscn"][page]).instantiate()
	content.set(&"embedded", true)
	content.closed.connect(func() -> void: closed.emit())
	add_child(content)
	move_child(_tabs, get_child_count() - 1)  # the strip stays above the page
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	for k in PAGES.size():
		_tabs.add_child(DSMolds.tab_pill(PAGES[k], k == page))


## Locked while a box is opening (the animation owns the screen).
func busy() -> bool:
	return page == 1 and content != null and content.get(&"stage") != 0


func switch(d: int) -> void:
	if busy():
		return
	UiSfx.play(&"tab")
	_open_page(page + d)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed(GameInput.TAB_NEXT):
		switch(1)
	elif Input.is_action_just_pressed(GameInput.TAB_PREV):
		switch(-1)
