class_name ShopFx
extends RefCounted
## Small celebrations shared by the shop screens: a burst of sparkles (sparkles) that fly out, spin and fade.
## Ease-out flight (fast then slow), a tiny pop in, no linear tweens.

const SPARK := "res://assets/ui/icons/estrela4.svg"


## `at` is in `parent`'s local space. `colors` are HudStyle tokens (rarity colours for the gacha).
static func burst(parent: Control, at: Vector2, colors: Array, count := 18, spread := 220.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in count:
		var s := DSMolds.icon(SPARK, rng.randf_range(18.0, 38.0), colors[i % colors.size()])
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.pivot_offset = s.custom_minimum_size * 0.5
		s.position = at - s.custom_minimum_size * 0.5
		s.scale = Vector2.ZERO
		parent.add_child(s)
		var a := TAU * (float(i) / count) + rng.randf_range(-0.2, 0.2)
		var d := spread * rng.randf_range(0.55, 1.0)
		var to := s.position + Vector2(cos(a), sin(a)) * d + Vector2(0.0, 30.0)  # a little gravity
		var t := s.create_tween()
		t.tween_property(s, ^"scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(s, ^"position", to, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(s, ^"rotation", rng.randf_range(-2.5, 2.5), 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_property(s, ^"modulate:a", 0.0, 0.25).set_delay(0.1)
		t.tween_callback(s.queue_free)


## A text that pops in (anticipation dip, overshoot, settle), holds and floats away. Centered on `at`.
static func toast(parent: Control, text: String, at: Vector2, color: Color) -> void:
	var l := HudStyle.title(text, 40, color)
	l.pivot_offset = Vector2(0.0, 24.0)
	parent.add_child(l)
	l.position = at - Vector2(l.get_minimum_size().x * 0.5, 30.0)
	l.pivot_offset = l.get_minimum_size() * 0.5
	l.scale = Vector2.ZERO
	var t := l.create_tween()
	t.tween_property(l, ^"scale", Vector2(0.9, 0.9), 0.06).set_trans(Tween.TRANS_SINE)
	t.tween_property(l, ^"scale", Vector2(1.18, 1.18), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(l, ^"scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.5)
	t.tween_property(l, ^"position:y", l.position.y - 50.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(l, ^"modulate:a", 0.0, 0.4)
	t.tween_callback(l.queue_free)
