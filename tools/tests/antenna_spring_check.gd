extends SceneTree
## Antenna springs (AntennaSpring on SpringBoneSimulator3D): driving bends it back, a hard stop makes it
## wobble ("toin-oin": several swings), it settles, and "Duas" wears two springs. Prints ANTENNA: ok / FAIL.
## bash tools/gpc/qa/godot.sh --headless --fixed-fps 60 -s res://tools/tests/antenna_spring_check.gd
func _initialize() -> void:
	var w := Node3D.new()
	root.add_child(w)
	var m := RobotModel.new()
	w.add_child(m)
	await process_frame
	m.set_accessory(&"antena", &"bola")
	for i in 40:
		await process_frame
	var sp := m.find_child("AntennaSpring", true, false) as AntennaSpring
	if sp == null:
		print("ANTENNA: FAIL no spring")
		quit()
		return
	var dt := 1.0 / 60.0
	var drive := 0.0
	for i in 90:  # 1.5 s at 1.2 m/s forward (-Z)
		m.position.z -= 1.2 * dt
		await process_frame
		drive = maxf(drive, sp.tip_bend())
	var swings := 0
	var last := 0.0
	var peak := 0.0
	for i in 120:  # hard stop: count the sign changes of the tip's forward offset
		await process_frame
		var tip: Vector3 = sp.tip_offset()
		var s := signf(tip.z) if absf(tip.z) > 0.0004 else 0.0
		if s != 0.0 and last != 0.0 and s != last:
			swings += 1
		if s != 0.0:
			last = s
		peak = maxf(peak, sp.tip_bend())
	for i in 300:
		await process_frame
	var rest := sp.tip_bend()
	m.set_accessory_mounts(&"antena", [&"left", &"right"])
	for i in 10:
		await process_frame
	var two: int = m.find_children("AntennaSpring", "", true, false).size()
	var ok := drive > deg_to_rad(12.0) and swings >= 2 and rest < deg_to_rad(4.0) and two == 2
	print("ANTENNA: %s drive %.0f deg, stop peak %.0f deg, swings %d, rest %.1f deg, springs %d" % [
		"ok" if ok else "FAIL", rad_to_deg(drive), rad_to_deg(peak), swings, rad_to_deg(rest), two])
	quit()
