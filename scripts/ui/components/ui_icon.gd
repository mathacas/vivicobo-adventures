@tool
class_name UIIcon
extends TextureRect
## A pixel art icon at a whole-number scale (never blurred, never stretched).
## Default: one icon of the UI icon sheet (assets/sprites/ui/icons/icon_atlas.png, by Vivi): white,
## no outline. One 22x22 cell per icon (column = Icon enum), one row per size, the icon at (3, 3)
## inside its cell: row 0 = G 16 (weather only), row 1 = L 12 (the default: the 10 px drawing
## centered in a 12 px box), row 2 = M 11 (weather only), row 3 = S 7 (1 px lines, odd so a line has
## a center pixel), row 4 = MINI 5 (the − / + of the step buttons). Pick it with `index` and
## `icon_size` (or the old `small` / `mini`); color it with `color`. Or set `icon` to any texture and
## `index` = -1 (whole texture).

enum Icon { MENU, CLOSE, BACK, SETTINGS, SOUND, MUTE, MUSIC, MAP, ZOOM_IN, ZOOM_OUT, QUEST, PAUSE,
		SUN, SUNSET, MOON, CLOUD, RAIN, LIGHTNING, STORM, CAMERA, GRID, EYE, COLLIDER, PLAYER,
		CHEVRON_UP, CHEVRON_DOWN, CHEVRON_LEFT, CHEVRON_RIGHT, ARROW_UP, ARROW_DOWN, ARROW_LEFT,
		ARROW_RIGHT, HASH, LOCK, UNLOCK, CHECK, REFRESH, PLAY, STOP, BACKSPACE, SHIFT, SHIFT_LOCK, SPACE, PAGE, PAD_SOUTH, HEART, MANA,
		COIN, BAG, GIFT, RETURN, TRADE, STAR, CONSUMABLE, EQUIPMENT, SELLABLE, INFO, EXIT, SAVE, PERSON,
		MONSTER, PLACE, ALBUM, SHOP, PAD_NORTH, PAD_EAST, PAD_WEST, BUG, SKULL }

## The sizes of the sheet (one row each). G and M exist only for the weather icons (SUN..STORM):
## any other icon is empty in them.
enum Size { L, S, MINI, M, G }

const SHEET := "res://assets/sprites/ui/icons/icon_atlas.png"
const CELL := 22
const INSET := 3
const ICON_SIZE := 12  ## L (default).
const SMALL_SIZE := 7  ## S.
const MINI_SIZE := 5
const MEDIUM_SIZE := 11  ## M (weather only).
const BIG_SIZE := 16  ## G (weather only).
## Sheet row of each size.
const ROWS := {Size.G: 0, Size.L: 1, Size.M: 2, Size.S: 3, Size.MINI: 4}
const SIDES := {Size.G: BIG_SIZE, Size.L: ICON_SIZE, Size.M: MEDIUM_SIZE, Size.S: SMALL_SIZE, Size.MINI: MINI_SIZE}
## The icons that have the G and M sizes.
const WEATHER_FIRST := Icon.SUN
const WEATHER_LAST := Icon.STORM


## Where icon `index` is on the sheet in size `s`.
static func region_of(index: int, s: Size) -> Rect2:
	var side: int = SIDES[s]
	return Rect2(index * CELL + INSET, int(ROWS[s]) * CELL + INSET, side, side)


## Where icon `index` is on the sheet: L (12) by default, `small` = S (7), `mini` = 5 (wins).
static func region(index: int, small := false, mini := false) -> Rect2:
	return region_of(index, size_of(small, mini))


## The Size for the old flags.
static func size_of(small := false, mini := false) -> Size:
	return Size.MINI if mini else (Size.S if small else Size.L)


## Side of an icon in art px.
static func side(small := false, mini := false) -> int:
	return SIDES[size_of(small, mini)]


## Side of size `s` in art px.
static func side_of(s: Size) -> int:
	return SIDES[s]


## Icon `index` is drawn in size `s` (G and M: only the weather icons).
static func has_size(index: int, s: Size) -> bool:
	if s == Size.G or s == Size.M:
		return index >= WEATHER_FIRST and index <= WEATHER_LAST
	return true


## The sheet already has the small row (row 3).
static func has_small() -> bool:
	return (load(SHEET) as Texture2D).get_height() >= CELL * 4


## The sheet already has the mini row (row 4).
static func has_mini() -> bool:
	return (load(SHEET) as Texture2D).get_height() >= CELL * 5

## The sheet (or a single icon texture when index = -1).
@export var icon: Texture2D = preload(SHEET):
	set(value):
		icon = value
		_rebuild()
## Which icon of the sheet (Icon enum order). -1 = use the whole texture.
@export var index := Icon.MENU:
	set(value):
		index = value
		_rebuild()
## Size of the sheet: L 12 (default), S 7, MINI 5, and M 11 / G 16 (weather icons only).
## `small` and `mini` win over it (older scenes).
@export var icon_size := Size.L:
	set(value):
		icon_size = value
		_rebuild()
## Small version (S 7x7, row 3 of the sheet): close buttons, chevrons, tight rows.
@export var small := false:
	set(value):
		small = value
		_rebuild()
## Mini version (5x5, row 4 of the sheet): inside the step buttons and other 9 px buttons.
@export var mini := false:
	set(value):
		mini = value
		_rebuild()
## Icons are white: this paints them (modulate).
@export var color := UIPalette.WHITE:
	set(value):
		color = value
		self_modulate = value
## Screen pixels per art pixel (2 = same pixel size as the game world at 720p).
@export_range(1, 6) var pixel_scale := UIPalette.ICON_SCALE:
	set(value):
		pixel_scale = value
		_rebuild()


## Under a skin with vector icons: the icon's side (kit px) instead of the sheet's (0 = the same).
var skin_side := 0.0:
	set(value):
		skin_side = value
		_rebuild()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	_rebuild()


## A skin's vector icon needs the tree (its screen scale): an index set before entering it (a
## header picking its variant on ENTER_TREE, before its children are in) is redone here.
func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and UISkin.flat and index >= 0 and is_node_ready():
		_rebuild.call_deferred()
	elif what == NOTIFICATION_READY and UISkin.flat and index >= 0:
		_rebuild.call_deferred()  # After the parent's own ready changed the index.


func _rebuild() -> void:
	if icon == null:
		texture = null
		return
	if index < 0:
		texture = icon
	else:
		var atlas := AtlasTexture.new()
		atlas.atlas = icon
		var s := icon_size
		if small and has_small():
			s = Size.S
		if mini and has_mini():
			s = Size.MINI
		atlas.region = region_of(index, s)
		texture = atlas
	custom_minimum_size = texture.get_size() * pixel_scale
	if index >= 0 and is_inside_tree():
		# A skin with vector icons (rule 79): the same box (or `skin_side`), its icon at the
		# screen's resolution.
		var side_px := skin_side if skin_side > 0.0 and UISkin.flat else custom_minimum_size.y
		var skin_tex := skin_texture(self, index, side_px)
		if skin_tex:
			texture = skin_tex
			custom_minimum_size = Vector2(side_px, side_px)


## The active skin's vector icon for `index`, sized for a `side` px box of `item` (its screen scale
## included), or null (pixel skin, or the skin has no such icon: the sheet is used).
static func skin_texture(item: CanvasItem, index: int, side: float) -> Texture2D:
	if UISkin.flat == null or not UISkin.flat.has_method(&"icon_texture") or index < 0 or index >= Icon.size():
		return null
	var k := item.get_global_transform_with_canvas().get_scale().y if item.is_inside_tree() else 1.0
	return UISkin.flat.call(&"icon_texture", StringName(Icon.keys()[index]), roundi(side * maxf(k, 0.01)))


## Draws icon `index` of the sheet in `rect` of `item` painted `color`, or the active skin's vector
## icon in its place (UIIconToggle, UITextButton, UIMiniIconButton...).
static func draw_icon(item: CanvasItem, index: int, rect: Rect2, small: bool, color: Color) -> void:
	var tex := skin_texture(item, index, rect.size.y)
	if tex:
		item.draw_texture_rect(tex, rect, false, color)
		return
	item.draw_texture_rect_region(load(SHEET), rect, region(index, small), color)
