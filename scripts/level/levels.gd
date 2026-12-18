class_name Levels
extends RefCounted
## The playable levels, in order: the pause menu lists them, L (GameInput.NEXT_LEVEL) cycles them.
## A new level = one line here (name pt-BR, player-facing).

const LIST := [
	{"name": "Base", "scene": "res://scenes/levels/base.tscn"},  # the hub (HubLevel): its terminal lists the rest
	{"name": "Casa de teste", "scene": "res://scenes/levels/casa.tscn"},
	{"name": "Fase 1", "scene": "res://scenes/levels/fase1.tscn"},
	{"name": "Fase 1 escura", "scene": "res://scenes/levels/fase1_escura.tscn"},  # Fase 1, lights off: the robot's visor / flashlight / LED (lanterna_test.gd)
	{"name": "Kitnet", "scene": "res://scenes/levels/kitnet.tscn"},  # one-room studio: mini kitchen, bed, bathroom (kitnet.gd)
	{"name": "Mercadinho", "scene": "res://scenes/levels/mercadinho.tscn"},  # blockout: aisles, bakery, cold section, checkouts (mercadinho.gd)
	{"name": "Mercadinho escuro", "scene": "res://scenes/levels/mercadinho_escuro.tscn"},  # lights off: only fridges and the exit sign
	{"name": "Casa gerada", "scene": "res://scenes/levels/casa_gerada.tscn"},  # Serviços: a house built by rules from a contract seed (casa_gerada.gd, HouseGen)
]


const HUB_MENU := "res://scenes/ui/hub_menu.tscn"  ## the hub as a menu (Loja / Contratos) the main menu goes to, for now
const HUB := "res://scenes/levels/base.tscn"  ## the base hub (built by the level session); until it exists Fase 1 stands in


## Where a new game / continue goes: the hub when its scene exists, else Fase 1.
static func hub_scene() -> String:
	return HUB if ResourceLoader.exists(HUB) else "res://scenes/levels/fase1.tscn"


## Index of the level whose scene is `path`, -1 if none (the floor gallery, a test scene).
static func index_of(path: String) -> int:
	for i in LIST.size():
		if LIST[i].scene == path:
			return i
	return -1
