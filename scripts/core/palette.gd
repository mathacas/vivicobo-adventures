# GENERATED: do not edit, run tools/palette/palette_sync.gd
class_name Palette
extends RefCounted
## The Paleta Vivi as constants (docs/arquitetura.md, rule 72): the 128 colors by position,
## named RAMP_STEP (GRAY_0 dark ... GRAY_7 light), in file order. The raw layer of the UI color
## tokens (UIPalette points at these). Source: Paleta Vivi.hex.

const RAMP := 8
const RAMP_NAMES: Array[String] = ["GRAY", "SAND", "SLATE", "RED", "ORANGE", "YELLOW", "OLIVE", "GREEN", "SAGE", "TEAL", "BLUE", "PURPLE", "ROSE", "MAGENTA", "BROWN", "PEACH"]

const GRAY_0 := Color("000000")
const GRAY_1 := Color("2e222f")
const GRAY_2 := Color("3e3546")
const GRAY_3 := Color("625565")
const GRAY_4 := Color("7f708a")
const GRAY_5 := Color("9e8fa8")
const GRAY_6 := Color("d4cbdb")
const GRAY_7 := Color("ffffff")
const SAND_0 := Color("45302b")
const SAND_1 := Color("694f62")
const SAND_2 := Color("7e5f3e")
const SAND_3 := Color("966c6c")
const SAND_4 := Color("9c7c50")
const SAND_5 := Color("ab947a")
const SAND_6 := Color("d9c4a1")
const SAND_7 := Color("fff3d6")
const SLATE_0 := Color("1e2326")
const SLATE_1 := Color("313638")
const SLATE_2 := Color("4f5a61")
const SLATE_3 := Color("75858d")
const SLATE_4 := Color("889aa1")
const SLATE_5 := Color("9babb2")
const SLATE_6 := Color("c7dcd0")
const SLATE_7 := Color("e8f1ee")
const RED_0 := Color("451b22")
const RED_1 := Color("6e2727")
const RED_2 := Color("ae2334")
const RED_3 := Color("b33831")
const RED_4 := Color("e83b3b")
const RED_5 := Color("f25a4f")
const RED_6 := Color("ff9580")
const RED_7 := Color("ffc6bd")
const ORANGE_0 := Color("6b2d18")
const ORANGE_1 := Color("a8461f")
const ORANGE_2 := Color("ea4f36")
const ORANGE_3 := Color("fb6b1d")
const ORANGE_4 := Color("f57d4a")
const ORANGE_5 := Color("f79617")
const ORANGE_6 := Color("ffa65c")
const ORANGE_7 := Color("ffc58f")
const YELLOW_0 := Color("83460f")
const YELLOW_1 := Color("ae670b")
const YELLOW_2 := Color("d48e1e")
const YELLOW_3 := Color("f7b14d")
const YELLOW_4 := Color("f9c22b")
const YELLOW_5 := Color("ffe066")
const YELLOW_6 := Color("fff0a8")
const YELLOW_7 := Color("fff7c2")
const OLIVE_0 := Color("1a2f1b")
const OLIVE_1 := Color("304723")
const OLIVE_2 := Color("526629")
const OLIVE_3 := Color("77862c")
const OLIVE_4 := Color("9ea72f")
const OLIVE_5 := Color("c4c93d")
const OLIVE_6 := Color("e0e33b")
const OLIVE_7 := Color("fbff86")
const GREEN_0 := Color("08362e")
const GREEN_1 := Color("165a4c")
const GREEN_2 := Color("08865d")
const GREEN_3 := Color("21b166")
const GREEN_4 := Color("5ac96c")
const GREEN_5 := Color("91db69")
const GREEN_6 := Color("cce57b")
const GREEN_7 := Color("d9fbc8")
const SAGE_0 := Color("172b28")
const SAGE_1 := Color("374e4a")
const SAGE_2 := Color("496c5a")
const SAGE_3 := Color("688a6e")
const SAGE_4 := Color("89a580")
const SAGE_5 := Color("b2ba90")
const SAGE_6 := Color("ced5b4")
const SAGE_7 := Color("eef2dc")
const TEAL_0 := Color("06222e")
const TEAL_1 := Color("0a3a47")
const TEAL_2 := Color("0b5e65")
const TEAL_3 := Color("0b8a8f")
const TEAL_4 := Color("0eaf9b")
const TEAL_5 := Color("30e1b9")
const TEAL_6 := Color("5eedc9")
const TEAL_7 := Color("8ff8e2")
const BLUE_0 := Color("181a2e")
const BLUE_1 := Color("222743")
const BLUE_2 := Color("323353")
const BLUE_3 := Color("484a77")
const BLUE_4 := Color("4d65b4")
const BLUE_5 := Color("4d9be6")
const BLUE_6 := Color("8fd3ff")
const BLUE_7 := Color("cfe9ff")
const PURPLE_0 := Color("26113a")
const PURPLE_1 := Color("3e1f52")
const PURPLE_2 := Color("4a2b6b")
const PURPLE_3 := Color("6231ad")
const PURPLE_4 := Color("8549d0")
const PURPLE_5 := Color("a85ef2")
const PURPLE_6 := Color("c9b3ef")
const PURPLE_7 := Color("eaaded")
const ROSE_0 := Color("2e1424")
const ROSE_1 := Color("4d2338")
const ROSE_2 := Color("753c54")
const ROSE_3 := Color("a24b6f")
const ROSE_4 := Color("cf657f")
const ROSE_5 := Color("ed8099")
const ROSE_6 := Color("f6b5c3")
const ROSE_7 := Color("fbdbe3")
const MAGENTA_0 := Color("2b0824")
const MAGENTA_1 := Color("4e1040")
const MAGENTA_2 := Color("831c5d")
const MAGENTA_3 := Color("a51f5a")
const MAGENTA_4 := Color("c32454")
const MAGENTA_5 := Color("f04f78")
const MAGENTA_6 := Color("f68181")
const MAGENTA_7 := Color("ff9fb6")
const BROWN_0 := Color("2a1915")
const BROWN_1 := Color("3f261f")
const BROWN_2 := Color("5a3527")
const BROWN_3 := Color("7a3045")
const BROWN_4 := Color("733f30")
const BROWN_5 := Color("8a4b38")
const BROWN_6 := Color("9e4539")
const BROWN_7 := Color("b05d44")
const PEACH_0 := Color("cd683d")
const PEACH_1 := Color("d47b4a")
const PEACH_2 := Color("e6904e")
const PEACH_3 := Color("f2a07a")
const PEACH_4 := Color("fca790")
const PEACH_5 := Color("fdcbb0")
const PEACH_6 := Color("ffe2cc")
const PEACH_7 := Color("fff0e5")

## Every color in file order (index = ramp * RAMP + step).
const ALL: Array[Color] = [
	GRAY_0, GRAY_1, GRAY_2, GRAY_3, GRAY_4, GRAY_5, GRAY_6, GRAY_7,
	SAND_0, SAND_1, SAND_2, SAND_3, SAND_4, SAND_5, SAND_6, SAND_7,
	SLATE_0, SLATE_1, SLATE_2, SLATE_3, SLATE_4, SLATE_5, SLATE_6, SLATE_7,
	RED_0, RED_1, RED_2, RED_3, RED_4, RED_5, RED_6, RED_7,
	ORANGE_0, ORANGE_1, ORANGE_2, ORANGE_3, ORANGE_4, ORANGE_5, ORANGE_6, ORANGE_7,
	YELLOW_0, YELLOW_1, YELLOW_2, YELLOW_3, YELLOW_4, YELLOW_5, YELLOW_6, YELLOW_7,
	OLIVE_0, OLIVE_1, OLIVE_2, OLIVE_3, OLIVE_4, OLIVE_5, OLIVE_6, OLIVE_7,
	GREEN_0, GREEN_1, GREEN_2, GREEN_3, GREEN_4, GREEN_5, GREEN_6, GREEN_7,
	SAGE_0, SAGE_1, SAGE_2, SAGE_3, SAGE_4, SAGE_5, SAGE_6, SAGE_7,
	TEAL_0, TEAL_1, TEAL_2, TEAL_3, TEAL_4, TEAL_5, TEAL_6, TEAL_7,
	BLUE_0, BLUE_1, BLUE_2, BLUE_3, BLUE_4, BLUE_5, BLUE_6, BLUE_7,
	PURPLE_0, PURPLE_1, PURPLE_2, PURPLE_3, PURPLE_4, PURPLE_5, PURPLE_6, PURPLE_7,
	ROSE_0, ROSE_1, ROSE_2, ROSE_3, ROSE_4, ROSE_5, ROSE_6, ROSE_7,
	MAGENTA_0, MAGENTA_1, MAGENTA_2, MAGENTA_3, MAGENTA_4, MAGENTA_5, MAGENTA_6, MAGENTA_7,
	BROWN_0, BROWN_1, BROWN_2, BROWN_3, BROWN_4, BROWN_5, BROWN_6, BROWN_7,
	PEACH_0, PEACH_1, PEACH_2, PEACH_3, PEACH_4, PEACH_5, PEACH_6, PEACH_7,
]


## The color at (ramp, step).
static func at(ramp: int, step: int) -> Color:
	return ALL[ramp * RAMP + step]
