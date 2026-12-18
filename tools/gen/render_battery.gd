extends SceneTree
## Crops the flashlight battery badge (DS mold "Battery badge"): full, low, empty. Output: planos/prints/hud/battery.png
## Run: bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_battery.gd

func _init() -> void:
	await process_frame
	var bg := ColorRect.new()
	bg.color = HudStyle.NIGHT
	bg.size = Vector2(620, 80)
	root.add_child(bg)
	var x := 12.0
	for v in [0.9, 0.15, 0.0]:
		var b := BatteryBadge.new()
		b.showcase = true
		b.lit = true
		b.value = v
		b.position = Vector2(x, 18)
		bg.add_child(b)
		x += BatteryBadge.W + 20.0
	for i in 40:
		await process_frame
	var img := root.get_texture().get_image().get_region(Rect2i(0, 0, 620, 80))
	img.save_png("res://planos/prints/hud/battery.png")
	quit()
