class_name MotoSound
extends Node
## صوت الموتر: طبقتين للمكنة (واطي وعالي) بيتبدلو حسب اللفات، وصوت الهوا والتراب، والبوري والمارش والخبطة.
## الملفات من tools/build_moto_sounds.js

const DIR := "res://assets/vehicles/gn125/sounds/"
const LOW_RPM := 1800.0
const HIGH_RPM := 5400.0
var _p := {}
var _load := 0.0
var _gain := 0.0                # بيعلى مع التشغيل وينزل مع القفل

func _init() -> void:
	for n: String in ["engine_low", "engine_high", "roll", "horn", "start", "crash", "skid", "wind"]:
		var s: AudioStreamWAV = load(DIR + n + ".wav" if n != "wind" else "res://assets/sounds/wind.wav")
		if not n in ["start", "crash"]:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(round(s.get_length() * s.mix_rate))
		var a := AudioStreamPlayer.new()
		a.stream = s; a.bus = Sounds.bus(Sounds.VEHICLES)
		add_child(a)
		_p[n] = a

func start() -> void:
	(_p["start"] as AudioStreamPlayer).volume_db = -9.0
	_p["start"].play()
	_gain = -0.8                # المكنة بتمسك بعد المارش

func crash(k: float) -> void:
	_p["crash"].volume_db = linear_to_db(clampf(k, 0.1, 1.0)) - 4.0
	_p["crash"].play()

func horn(on: bool) -> void:
	var h: AudioStreamPlayer = _p["horn"]
	h.volume_db = -11.0
	if on and not h.playing: h.play()
	elif not on and h.playing: h.stop()

func _layer(n: String, vol: float, pitch: float) -> void:
	var a: AudioStreamPlayer = _p[n]
	if vol < 0.004:
		if a.playing: a.stop()
		return
	a.volume_db = linear_to_db(vol)
	a.pitch_scale = clampf(pitch, 0.3, 3.0)
	if not a.playing: a.play()

## throttle 0..1، v بالمتر/ث
func step(dt: float, on: bool, rpm: float, throttle: float, v: float) -> void:
	_gain = move_toward(_gain, 1.0 if on else 0.0, dt * (2.0 if on else 3.0))
	_load = lerpf(_load, throttle, 1.0 - exp(-dt * 9.0))
	var g := clampf(_gain, 0.0, 1.0)
	var x := smoothstep(2400.0, 4300.0, rpm)
	var loud := lerpf(0.30, 0.52, _load) * g
	_layer("engine_low", loud * sqrt(1.0 - x), rpm / LOW_RPM)
	_layer("engine_high", loud * 0.85 * sqrt(x), rpm / HIGH_RPM)
	_layer("roll", 0.30 * smoothstep(4.0, 34.0 * Pace.K, absf(v)), lerpf(0.7, 1.4, clampf(absf(v) / (34.0 * Pace.K), 0.0, 1.0)))
	# الهوا: من 120 كم/س لفوق، وبيعلى لحدي 200
	var air := smoothstep(WIND_FROM, WIND_FULL, absf(v))
	_layer("wind", 0.62 * air, lerpf(1.0, 1.55, air))

const WIND_FROM := 120.0 / 3.6
const WIND_FULL := 200.0 / 3.6
var _skid := 0.0
## زحلقة العجل: على الأسفلت بيصرّ، وعلى التراب احتكاك واطي
func skid(dt: float, k: float, tar: bool) -> void:
	_skid = move_toward(_skid, k, dt * (8.0 if k > _skid else 5.0))
	_layer("skid", _skid * (0.42 if tar else 0.30), lerpf(0.92, 1.08, _skid) if tar else 0.5)

func silence() -> void:
	for a: AudioStreamPlayer in _p.values(): a.stop()
	_gain = 0.0
