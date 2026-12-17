extends Label3D
## Room name lying on the floor at the room's top corner on screen, reading straight across the
## screen (human). Always faintly there; when the robot walks into the room it pops in bright white,
## holds, then fades back to the resting alpha.

const REST_A := 0.32
const PEAK_A := 1.0
const HOLD := 1.6
const FADE := 1.4

var patch: FloorPatch
var _inside := false
var _tw: Tween


func _ready() -> void:
	modulate.a = REST_A


func _process(_dt: float) -> void:
	if patch == null:
		return
	var robot := get_tree().get_first_node_in_group(&"robot") as Node3D
	if robot == null:
		return
	var p := robot.global_position - patch.global_position
	var inside := absf(p.x) <= patch.size.x * 0.5 and absf(p.z) <= patch.size.y * 0.5
	if inside and not _inside:
		_announce()
	_inside = inside


## Anticipation dip, overshoot pop to full white, hold, ease back to the resting alpha.
func _announce() -> void:
	if _tw:
		_tw.kill()
	var s := scale
	_tw = create_tween()
	_tw.tween_property(self, "scale", s * 0.94, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tw.tween_property(self, "modulate:a", PEAK_A, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tw.parallel().tween_property(self, "scale", s * 1.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_interval(HOLD)
	_tw.tween_property(self, "modulate:a", REST_A, FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
