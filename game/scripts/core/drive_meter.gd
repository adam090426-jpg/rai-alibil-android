class_name DriveMeter
extends RefCounted
## عدّادات السواقة (ساحة التجربة والفحص): بتقرا من المركبة بس، وما بتغيّر فيها شي.
## feed() كل فريم بعد ما المركبة تتحرّك. النتايج: run (0 لـ 100)، stop (الفرملة)، crash (الخبطة).

const G := 9.81
var kmh := 0.0
var steer := 0.0              # -1 شمال، +1 يمين
var wheel := 0.0              # زاوية العجل المرسوم بالدرجات
var gas := 0.0
var brake := 0.0
var hand := 0.0
var yaw := 0.0                # درجة/ث
var side := 0.0               # g على الجنب
var push := 0.0               # g لقدام (بالسالب فرملة)
var rear := 0.0               # زحف العجل الورا بالجنب، بالدرجات
var ground := ""
var state := ""

var run := -1.0               # ث، 0 لـ 100
var stop: Array = []          # [من كم/س، متر، ث]
var crash: Array = []         # [قبل كم/س، بعد نص ثانية، نطّة سم]

var _m: Motorbike
var _p := Vector3.ZERO
var _h := 0.0
var _v := 0.0
var _run := -1.0
var _stop: Array = []
var _crash: Array = []

func reset(m: Motorbike) -> void:
	_m = m; _p = m.position; _h = m.heading(); _v = m.v
	yaw = 0.0; side = 0.0; push = 0.0; rear = 0.0
	_run = -1.0; _stop = []; _crash = []

func clear() -> void: run = -1.0; stop = []; crash = []

func feed(dt: float, m: Motorbike) -> void:
	if dt <= 0.0: return
	if m != _m: reset(m)
	var moved := Vector3(m.position.x - _p.x, 0, m.position.z - _p.z)
	var turned := angle_difference(_h, m.heading())
	var k := 1.0 - exp(-dt * 12.0)
	var kick := absf(m.v - _v) > 3.0                      # خبطة: ما تسارع
	kmh = m.kmh(); steer = m.steer; wheel = -rad_to_deg(m.bar)
	gas = m._gas; brake = m._brake; hand = m.hand
	yaw = lerpf(yaw, rad_to_deg(-turned / dt), k)
	side = lerpf(side, -turned / dt * m.v / G, k)
	if not kick: push = lerpf(push, (m.v - _v) / dt / G, k)
	rear = lerpf(rear, _rear(m, moved), k) if absf(m.v) > 1.0 else 0.0
	ground = _ground(m)
	state = _state(m)
	_time_run(dt, m); _time_stop(dt, m, moved.length()); _time_crash(dt, m, moved.length())
	_p = m.position; _h = m.heading(); _v = m.v

## اتجاه حركة نص المحور الورا مقارنة باتجاه العربية. في العربية الحقيقية قريب من الصفر
func _rear(m: Motorbike, moved: Vector3) -> float:
	var back := m.rear - (0.3 if m is Car else 0.0)
	var f0 := Vector3(sin(_h), 0, cos(_h))
	var f1 := Vector3(sin(m.heading()), 0, cos(m.heading()))
	var d := moved - (f1 - f0) * back
	if d.length() < 0.01: return rear
	var f := (f0 + f1).normalized() * signf(m.v)
	return absf(rad_to_deg(atan2(f.cross(d).y, f.dot(d))))

func _ground(m: Motorbike) -> String:
	var l := Motorbike.ground_limit(m.position.x, m.position.z)
	return "أسفلت" if l >= Motorbike.ROAD else ("شارع تراب" if l >= Motorbike.TRACK else ("رملة" if l <= Motorbike.SAND else ("زقاق" if l <= Motorbike.LANE else "خلا")))

func _state(m: Motorbike) -> String:
	if m._touch < 0.2: return "لامس حاجة"
	if absf(m.v) < 0.2: return "واقف"
	if hand > 0.0: return "فرامل يد"
	if brake > 0.05 and m.v > 0.0: return "بيفرمل"
	if m.v < 0.0: return "راجع لورا"
	if absf(m.slip) > 0.12: return "بيزحلق"
	return "بيزيد" if gas > 0.05 and push > 0.03 else "ماشي"

func _time_run(dt: float, m: Motorbike) -> void:
	if m.v < 0.3 or brake > 0.05: _run = 0.0 if brake <= 0.05 and m.v > -0.3 else -1.0
	elif _run >= 0.0:
		_run += dt
		if kmh >= 100.0: run = _run; _run = -1.0

func _time_stop(dt: float, m: Motorbike, d: float) -> void:
	if brake <= 0.05 or m._touch < 0.2: _stop = []; return
	if _stop.is_empty():
		if _v * 3.6 > 30.0 and _p != Vector3.ZERO: _stop = [_v * 3.6, 0.0, 0.0]
		else: return
	_stop[1] += d; _stop[2] += dt
	if m.v < 0.3: stop = _stop; _stop = []

func _time_crash(dt: float, m: Motorbike, d: float) -> void:
	if _crash.is_empty():
		if m._touch < dt * 1.5 and absf(_v) * 3.6 > 15.0: _crash = [absf(_v) * 3.6, 0.0, 0.0, 0.0]
		else: return
	_crash[2] = maxf(_crash[2], (d - maxf(absf(_v), absf(m.v)) * dt) * 100.0)
	_crash[3] += dt
	if _crash[3] >= 0.5: crash = [_crash[0], kmh, _crash[2]]; _crash = [] if m._touch > 0.4 else _crash
	if not _crash.is_empty() and _crash[3] >= 2.0: _crash = []
