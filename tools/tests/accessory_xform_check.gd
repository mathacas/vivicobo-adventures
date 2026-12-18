extends SceneTree
## RobotModel.set_accessory_transform: offset / yaw / scale land on the holder, survive a mount change,
## and the antenna spring still runs. Prints XFORM: ok / FAIL.
func _initialize() -> void:
	var w := Node3D.new()
	root.add_child(w)
	var m := RobotModel.new()
	w.add_child(m)
	await process_frame
	m.set_accessory(&"chapeu", &"bone")
	m.set_accessory_transform(&"chapeu", Vector2(0.02, 0.01), 30.0, 1.5)
	for i in 30:
		await process_frame
	var h: Node3D = m.get("_worn")[&"chapeu"][0]
	var ok := absf(h.scale.x - 3.0) < 0.01 and h.position.distance_to(Vector3(0.02, 0, -0.01)) < 0.002
	ok = ok and absf(h.basis.get_euler().y - deg_to_rad(30.0)) < 0.02
	var t := m.accessory_transform(&"chapeu")
	ok = ok and is_equal_approx(t.yaw, 30.0) and is_equal_approx(t.scale, 1.5)
	m.set_accessory(&"antena", &"bola")
	m.set_accessory_transform(&"antena", Vector2(0.0, 0.01), 0.0, 1.2)
	m.set_accessory_mount(&"antena", &"left")
	for i in 20:
		await process_frame
	var a: Node3D = m.get("_worn")[&"antena"][0]
	ok = ok and absf(a.scale.x - 2.4) < 0.01 and is_equal_approx(m.accessory_transform(&"antena").scale, 1.2)
	print("XFORM: ", "ok" if ok else "FAIL %s %s %s %s" % [h.scale, h.position, h.basis.get_euler(), a.scale])
	quit()
