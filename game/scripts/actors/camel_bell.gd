class_name CamelBell
extends AudioStreamPlayer
## جرس الجمل: بيرن مع خطوات الجمل الراكبو اللاعب. الصوت من tools/build_bell_sound.js

var camel: Camel
var _t := 0.0

func _init(c: Camel) -> void:
	camel = c
	stream = load("res://assets/sounds/camel_bell.wav")
	volume_db = -17.0
	max_polyphony = 2

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or camel._v < 0.4: return
	_t = lerpf(0.95, 0.30, clampf(camel._v / 12.0, 0.0, 1.0)) * randf_range(0.85, 1.2)
	pitch_scale = randf_range(0.94, 1.07)
	play()
