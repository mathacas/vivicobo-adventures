extends SceneTree
## Overview shots of generated houses (HouseGen / CasaGeradaLevel): planos/prints/casa_gerada_<seed>.png,
## the whole house from the game's 45 degree angle, HUD hidden. top=1 also writes a top-down plan
## (casa_gerada_<seed>_planta.png) for checking the layout.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 640x360 -s res://tools/gen/render_casa_gerada.gd -- seeds=11,42 [dir=<abs>] [top=1]
## clientes=17,23: each house seed with each client (the same plan, other families): casa_gerada_<seed>_c<client>.png

func _initialize() -> void:
	var dir := "res://planos/prints"
	var seeds := [44, 1, 9, 230, 8]
	var top := false
	var close := false
	var game := false
	var clients: Array = [0]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
		elif a.begins_with("seeds="):
			seeds = Array(a.substr(6).split(",")).map(func(x: String) -> int: return int(x))
		elif a.begins_with("clientes="):
			clients = Array(a.substr(9).split(",")).map(func(x: String) -> int: return int(x))
		elif a == "jogo=1":
			game = true
		elif a == "perto=1":
			close = true
		elif a == "top=1":
			top = true
	for pair: Array in seeds.reduce(func(acc: Array, s: int) -> Array: return acc + clients.map(func(cl: int) -> Array: return [s, cl]), []):
		var s: int = pair[0]
		var cl: int = pair[1]
		var tag := ("%d" % s) if cl == 0 else ("%d_c%d" % [s, cl])
		if cl != 0:
			var c := ContractCatalog.generate(cl, {"size": "P"})
			c.house_seed = s
			CasaGeradaLevel.pending_contract = c
		var lvl: CasaGeradaLevel = load("res://scenes/levels/casa_gerada.tscn").instantiate()
		lvl.house_seed = s
		root.add_child(lvl)
		for i in 20:
			await process_frame
		lvl.hud.visible = false
		for c: Node in lvl.hud.get_children():
			if c is CanvasItem:
				(c as CanvasItem).visible = false
		for n: Node in lvl.find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).visible = false
		if game:  # jogo=1: the game's own camera at the spawn, as the player first sees the house
			for i in 60:
				await process_frame
			root.get_texture().get_image().save_png(dir + "/casa_gerada_%s_jogo.png" % tag)
			print("shot %s %s (jogo)" % [tag, lvl.data.style])
			lvl.queue_free()
			await process_frame
			continue
		lvl.camera.set_process(false)
		lvl.camera.set_physics_process(false)
		var d: Dictionary = lvl.data
		var w: float = d.house_w
		var dd: float = d.house_d + d.yard_d
		var centre := Vector3(0, 0, d.yard_d * 0.5)
		var cam := Camera3D.new()
		lvl.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(w, dd) * 1.05
		var dirv := Vector3(0.62, 0.75, 0.62).normalized() * 30.0
		cam.look_at_from_position(centre + dirv, centre, Vector3.UP)
		cam.current = true
		for i in 30:
			await process_frame
		root.get_texture().get_image().save_png(dir + "/casa_gerada_%s.png" % tag)
		if close:  # close-ups (perto=1): the sofa, the TV rack, the armchair, the dock, the yard corner
			var spots: Array = []
			for fu: Dictionary in d.furniture:
				if String(fu.id) in ["sofa_3", "sofa_2", "sofa_l", "sofa_1"] or String(fu.id).begins_with("rack_"):
					spots.append([String(fu.id), fu.pos as Vector3])
			if d.has("dock_pos"):
				spots.append(["base", d.dock_pos as Vector3])
			spots.append(["quintal", Vector3(-w * 0.5, 0, d.house_d * 0.5)])
			for sp: Array in spots:
				cam.size = 1.8
				cam.look_at_from_position(sp[1] + Vector3(0, 0.3, 0) + dirv, sp[1] + Vector3(0, 0.3, 0), Vector3.UP)
				for i in 8:
					await process_frame
				root.get_texture().get_image().save_png(dir + "/casa_gerada_%s_perto_%s.png" % [tag, sp[0]])
		if top:
			cam.size = maxf(w * 0.5625, dd) * 1.04 / 0.5625 * 0.5625 if w / dd > 16.0 / 9.0 else dd * 1.04
			cam.look_at_from_position(centre + Vector3(0, 30, 0.001), centre, Vector3.FORWARD)
			for i in 10:
				await process_frame
			root.get_texture().get_image().save_png(dir + "/casa_gerada_%s_planta.png" % tag)
		print("shot %s %s %s %s" % [tag, d.style, lvl.contract.household, lvl.contract.rooms.get("kids", [])])
		lvl.queue_free()
		await process_frame
	quit()
