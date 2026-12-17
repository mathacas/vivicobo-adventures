class_name UISizes
extends RefCounted
## Size scale (S / M / L...) of the pieces that come in sizes: banner, text button, item slot.
## WHERE THE NUMBERS LIVE: in the THEME (assets/ui/ui_theme.tres), tuned by hand in the Theme
## Editor. Each size is a theme type variation named base + size ("UIBannerS", "UIButtonPrimaryL",
## "UISlotL"); the default size has no suffix ("UIBanner" = M).
## The tables below are only (1) WHICH sizes exist and (2) the STARTING numbers of a size that is
## not in the theme yet: tools/ui_design/build_theme.gd creates what is missing from them and
## never touches what is already there.
## A NEW SIZE (say XL): add one entry to each table that should have it, then run build_theme.gd
## (without --force). The `ui_size` menus, the Design System page and the live theme showcase
## read these tables: they show it by themselves. Then tune it in the Theme Editor.
## The font never changes with the size (always Tiny5 8): a size is more or less AIR.

const P := preload("res://scripts/ui/ui_palette.gd")

## The size every piece has; its theme variation carries no suffix.
const DEFAULT := "M"
## A border of the skin (1 art px) and the room above the capitals for accents (Tiny5: 2 px).
const B := 1
const ACCENT := 2

## Banner: [padding above and below the text, padding at the ribbon ends].
const BANNER := {
	"S": [P.PAD_S, P.PAD_L],
	"M": [P.PAD_M, P.PAD_XL],
	"L": [P.PAD_XL, P.PAD_XXL],
}
## Text button (primary, secondary, ghost): [side padding, air above the accents, padding below
## the text]. No S: with M the accents and the tails (g, j, p) already sit at the 2 px minimum
## from the border.
const BUTTON := {
	"M": [P.PAD_M, P.SPACE_XS, P.PAD_S],
	"L": [P.PAD_XL, P.SPACE_L, P.PAD_L],
}
## An icon of the UI sheet in a slot (10 px art at 2x) and the cell of an ITEM of the game (its
## art is a 32x32 cell at 1x; the ruler is it_bread.png: cell 32, drawing 24x21).
const SLOT_ICON := 20
const ITEM_CELL := 32
## The size of the game's items in a slot (inventory, quick bar, info panel).
const ITEM := "Item"
## Item slot: [what it holds (px), the padding around it, the scale of its icon]. Side = content
## + 2 x padding. M and L hold a sheet icon with more or less air; Item holds a game item: the
## cell + a 1 px frame = 34. No S: the icon needs the M well.
const SLOT := {
	"M": [SLOT_ICON, P.PAD_S, 2],
	ITEM: [ITEM_CELL, B, 1],
	"L": [SLOT_ICON, P.PAD_XL, 2],
}


## Theme type variation of `base` in a size: "UIBanner" + "L" = "UIBannerL"; the default size is
## the base itself.
static func variation(base: StringName, size: String) -> StringName:
	return base if size == DEFAULT or size.is_empty() else StringName(String(base) + size)


## The sizes of a table, in order: an enum hint for the Inspector ("M,L").
static func hint(table: Dictionary) -> String:
	return ",".join(PackedStringArray(table.keys()))


## `size` if the table has it, else the default (a scene saved with a size that was removed).
static func valid(table: Dictionary, size: String) -> String:
	return size if table.has(size) else DEFAULT


## Banner content margins [left, top, right, bottom]: the piece's nine-slice border + the
## padding of the size. A thicker bottom (lip) pushes the text up by half the difference.
static func banner_margins(size: String) -> Array:
	var pad: Array = BANNER[valid(BANNER, size)]
	var m := UISkin.margins("banner") * UISkin.SCALE
	return [m.x + pad[1], m.y + pad[0] + (m.w - m.y) / 2, m.z + pad[1], m.w + pad[0]]


## Text button content margins [left, top, right, bottom]: side = border + padding; top = border
## + accent room + air; bottom = lip (2 borders) + padding. Pressed: the art and the text go
## 1 px down. M with the 5 px capitals: 4 + 5 + 4 = 13 = UIPalette.ROW_HEIGHT.
static func button_margins(size: String, pressed := false) -> Array:
	var pad: Array = BUTTON[valid(BUTTON, size)]
	var down := B if pressed else 0
	return [B + pad[0], B + ACCENT + pad[1] + down, B + pad[0], 2 * B + pad[2] - down]


## Top / bottom of a text row WITHOUT a box (ghost button) in a size: as tall as the button
## beside it.
static func row_margins(size: String, side: int) -> Array:
	var m := button_margins(size)
	return [side, m[1], side, m[3]]


## Side of an item slot (base px).
static func slot_side(size: String) -> int:
	var s: Array = SLOT[valid(SLOT, size)]
	return int(s[0]) + 2 * int(s[1])


## Scale of the icon inside a slot of this size (a sheet icon at 2x, an item cell at 1x).
static func slot_icon_scale(size: String) -> int:
	return SLOT[valid(SLOT, size)][2]
