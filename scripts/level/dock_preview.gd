extends Node
## Preview wrapper (human review): Casa gerada (-- seed=N) with the new round DockPad instead of the
## old garage dock. Until the coordinator swaps it in test_room._water_station.

func _ready() -> void:
	var lvl: Node = load("res://scenes/levels/casa_gerada.tscn").instantiate()
	add_child(lvl)
	await get_tree().process_frame
	await get_tree().process_frame
	DockPad.replace_all(lvl)
