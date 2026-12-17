class_name Levels
extends RefCounted
## The playable levels, in order: the pause menu lists them, L (GameInput.NEXT_LEVEL) cycles them.
## A new level = one line here (name pt-BR, player-facing).

const LIST := [
	{"name": "Casa de teste", "scene": "res://scenes/levels/casa.tscn"},
	{"name": "Fase 1", "scene": "res://scenes/levels/fase1.tscn"},
]


## Index of the level whose scene is `path`, -1 if none (the floor gallery, a test scene).
static func index_of(path: String) -> int:
	for i in LIST.size():
		if LIST[i].scene == path:
			return i
	return -1
