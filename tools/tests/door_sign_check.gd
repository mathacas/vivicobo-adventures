extends SceneTree
## Room names at the crossings (DoorSign) on Fase 1: the robot goes Cozinha -> Corredor -> Sala.
## In a crossing zone both names of that crossing show; no other crossing shows (a pair fading out
## as the next zone starts may overlap for a few frames).
## Prints "RESULTADO: ok" or "FALHA <what>" lines.

const OVERLAP_FRAMES := 8  # a pair leaving fast (0.18 s) while the next one pops

var _fails := PackedStringArray()
var room: Node3D


func _initialize() -> void:
	room = load("res://scenes/levels/fase1.tscn").instantiate()
	root.add_child(room)
	for i in 5:
		await process_frame
	room.robot.set_physics_process(false)  # moved by hand along the path
	var path := [Vector3(-3.0, 0, -2.0), Vector3(-0.75, 0, -2.0), Vector3(-0.75, 0, 1.2), Vector3(-2.6, 0, 1.2)]
	var seen := {}  # "a + b" pairs seen
	var overlap := 0
	for k in path.size() - 1:
		var steps := 160
		for i in steps:
			room.robot.global_position = (path[k] as Vector3).lerp(path[k + 1], float(i + 1) / steps)
			await process_frame
			var lit: Array = []  # signs with a label above half alpha
			for n: Node in get_nodes_in_group(&"door_sign"):
				var ds := n as DoorSign
				var names: Array = []
				for l: Label3D in ds._labels:
					if l and l.visible and l.modulate.a > 0.5:
						names.append(l.text)
				if not names.is_empty():
					names.sort()
					lit.append(" + ".join(names))
			if lit.size() > 1:
				overlap += 1
			elif lit.size() == 1:
				seen[lit[0]] = true
	_check(overlap <= OVERLAP_FRAMES * 2, "no máximo um par aceso por vez (%d quadros com mais)" % overlap)
	for want: String in ["Corredor + Cozinha", "Corredor + Sala"]:
		_check(seen.has(want), "par visto: %s (vistos %s)" % [want, seen.keys()])
	_check(seen.size() == 2, "só os pares do caminho (%s)" % [seen.keys()])
	print("RESULTADO: %s" % ("ok" if _fails.is_empty() else "%d falhas" % _fails.size()))
	quit(0 if _fails.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
		print("FALHA " + what)
