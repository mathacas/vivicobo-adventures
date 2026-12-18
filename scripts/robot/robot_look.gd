class_name RobotLook
extends RefCounted
## The robot's saved look in user://robot_look.cfg (ConfigFile): skin/body (colour, finish, pattern), one
## accessory per slot, the antenna mount, and a per-accessory-id fine-tune (offset, yaw, scale).
## Static, no autoload. Unknown ids are ignored on load (a removed accessory never breaks it).
##   RobotLook.apply(robot)   at start      RobotLook.save(robot)   when the player equips / leaves edit mode

const PATH := "user://robot_look.cfg"
const OFFSET_MAX := 0.14   ## m: the fine-tune offset stays on the robot's top
const SCALE_MIN := 0.5
const SCALE_MAX := 2.0
const STRETCH_MIN := 0.3  ## width / height multipliers
const STRETCH_MAX := 2.5
const LIFT_MIN := -0.04  ## m: Posição Z (up)
const LIFT_MAX := 0.15
const DEFAULT_XF := {"x": 0.0, "y": 0.0, "yaw": 0.0, "scale": 1.0, "sw": 1.0, "sh": 1.0, "z": 0.0, "sd": 1.0}

## accessory id -> {"x": m, "y": m, "yaw": deg, "scale": ×}. Defaults (0, 0, 0, 1) are not stored.
static var xf := {}


static func apply(robot: Robot) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	var skin := StringName(str(cfg.get_value("look", "skin", robot.skin)))
	if Robot.SKINS.has(skin):
		robot.set_skin(skin)
	xf.clear()
	if cfg.has_section("xf"):
		for k in cfg.get_section_keys("xf"):
			var a: Variant = cfg.get_value("xf", k)
			if a is Array and ((a as Array).size() == 4 or (a as Array).size() == 6 or (a as Array).size() == 8):
				var t: Dictionary = DEFAULT_XF.duplicate()
				for i in (a as Array).size():
					t[["x", "y", "yaw", "scale", "sw", "sh", "z", "sd"][i]] = float(a[i])
				xf[StringName(k)] = t
	var model := robot.model()
	if model == null:
		return
	var variant := StringName(str(cfg.get_value("look", "antena_pos", "center")))
	model.mount[&"antena"] = &"left" if variant == &"duas" else variant  # before set_accessory: it wears it there
	model.set_meta(&"antena_variant", variant)
	if cfg.has_section_key("look", "body_color"):  # after set_skin: it overwrites the body
		model.set_body(Color.html(str(cfg.get_value("look", "body_color"))), StringName(str(cfg.get_value("look", "body_finish", "plastico"))), StringName(str(cfg.get_value("look", "body_pattern", "lisa"))))
		var c2 := str(cfg.get_value("look", "body_color2", ""))
		model.set_body_color2(Color.html(c2) if c2 != "" else null)
	for slot: StringName in RobotModel.ACCESSORIES:
		var v := str(cfg.get_value("look", str(slot), ""))
		if v != "" and (RobotModel.ACCESSORIES[slot] as Array).has(StringName(v)):
			model.set_accessory(slot, StringName(v))
			apply_xf(model, slot, StringName(v))
	if variant == &"duas":
		set_antenna(model, variant)


## Antenna variants: centro / esquerda / direita (one mount) or duas (left + right at once).
## set_accessory_mounts is blender-robo's multi-antenna call; until it exists "duas" falls back to the left mount.
static func set_antenna(model: RobotModel, variant: StringName) -> void:
	model.set_meta(&"antena_variant", variant)
	if variant == &"duas":
		if model.has_method("set_accessory_mounts"):
			model.call("set_accessory_mounts", &"antena", [&"left", &"right"])
			return
		variant = &"left"
	model.set_accessory_mount(&"antena", variant)


## The fine-tune of `id` onto the model (a no-op until RobotModel.set_accessory_transform exists).
static func apply_xf(model: RobotModel, slot: StringName, id: StringName) -> void:
	if not model.has_method("set_accessory_transform"):
		return
	var t := get_xf(id)
	model.call("set_accessory_transform", slot, Vector2(t["x"], t["y"]), t["yaw"], t["scale"], Vector3(t["sw"], t["sh"], t["sd"]), t["z"])


static func get_xf(id: StringName) -> Dictionary:
	var t: Dictionary = DEFAULT_XF.duplicate()
	t.merge(xf.get(id, {}), true)
	return t


static func set_xf(id: StringName, t: Dictionary) -> void:
	var d: Dictionary = DEFAULT_XF.duplicate()
	d.merge(t, true)
	t = d
	if is_zero_approx(t["x"]) and is_zero_approx(t["y"]) and is_zero_approx(t["yaw"]) and is_equal_approx(t["scale"], 1.0) \
			and is_equal_approx(t["sw"], 1.0) and is_equal_approx(t["sh"], 1.0) \
			and is_zero_approx(t["z"]) and is_equal_approx(t["sd"], 1.0):
		xf.erase(id)
	else:
		xf[id] = t


static func save(robot: Robot) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("look", "skin", str(robot.skin))
	var model := robot.model()
	if model != null:
		for slot: StringName in RobotModel.ACCESSORIES:
			var id: Variant = model.accessory.get(slot)
			cfg.set_value("look", str(slot), "" if id == null else str(id))
		cfg.set_value("look", "antena_pos", str(model.get_meta(&"antena_variant", model.mount.get(&"antena", &"center"))))
		cfg.set_value("look", "body_color", (model.body["color"] as Color).to_html(false))
		cfg.set_value("look", "body_finish", str(model.body["finish"]))
		cfg.set_value("look", "body_pattern", str(model.body["pattern"]))
		cfg.set_value("look", "body_color2", (model.body["color2"] as Color).to_html(false) if model.body.get("color2") is Color else "")
	for id: StringName in xf:
		var t: Dictionary = xf[id]
		cfg.set_value("xf", str(id), [t["x"], t["y"], t["yaw"], t["scale"], t["sw"], t["sh"], t["z"], t["sd"]])
	return cfg.save(PATH)
