class_name HerdDrive
extends RefCounted
## سوق القطيع: الإبل بتمشي ورا اللاعب على نفس الدرب المشى فيهو (نقطة كل STEP متر)، فما محتاجة حساب درب ولا بتخش في حيطة.
## كل جمل ليهو مكان في الصف: مسافة ورا اللاعب، وجهة يمين أو شمال. البعيد من الدرب بيجيهو أول بـ CamelCall.

const STEP := 1.5
const KEEP := 120                     # نقاط الدرب (180 م). الاتأخر أكتر من كده بيقيف
const MAX := 6
const TOP := 11.5 * Pace.K            # م/ث (اللاعب بيعدو 12 × Pace.K)

class Member:
	var c: Camel
	var gap := 6.0
	var side := 1.7
	var s := 0.0                      # مكانو على الدرب (متر)
	var v := 0.0
	var k := 1.0                      # كم من البُعد الجانبي (بيضيق في الأزقة)
	var join: CamelCall
	var goal := Vector2.INF
	var look := 0.0
	var still := 0.0
	var stuck := 0.0

var first := 6.0                      # بُعد الأول وراك
var lone := 0.0                       # جمل الراكبو بشير: على جنبك (0 = صف عادي)
var members: Array[Member] = []
var left: Array[Camel] = []           # وقفو في الدرب: Herd بيشيلهم
var _pts: Array[Vector2] = []
var _base := 0                        # كم نقطة مسحناها من الأول
var _head := 0.0
var _pace := 0.0                      # سرعة اللاعب
var _me := Vector2.INF

func _init(list: Array[Camel], me: Vector2, first_ := 6.0, lone_ := 0.0) -> void:
	first = first_; lone = lone_
	_pts = [me]; _me = me
	for i in list.size():
		var m := Member.new()
		m.c = list[i]
		_slot(m, i)
		m.join = CamelCall.new(m.c)
		m.join.trot = (11.0 if lone != 0.0 else 7.0) * Pace.K
		m.join.near = m.gap + 2.0
		members.append(m)

## بالتبادل يمين وشمال: في الزقاق الضيّق بيبقو صف واحد
func _slot(m: Member, i: int) -> void:
	m.gap = first + i * 2.8
	m.side = lone if lone != 0.0 else (1.75 if i % 2 else -1.75)

## القدام في الدرب بيفضل قدام، عشان ما يعدّو من جوه بعض
func _order() -> void:
	var on := members.filter(func(m: Member) -> bool: return m.join == null)
	on.sort_custom(func(a: Member, b: Member) -> bool: return a.s > b.s)
	for i in on.size(): _slot(on[i], i)
	var i := on.size()
	for m in members: if m.join: _slot(m, i); i += 1

func of(c: Camel) -> Member:
	for m in members: if m.c == c: return m
	return null
func has(c: Camel) -> bool: return of(c) != null

func remove(c: Camel) -> void:
	var m := of(c)
	if m == null: return
	if m.join: m.join.finish()
	members.erase(m)

func finish() -> void: for m in members: if m.join: m.join.finish()

## كل فريم: مكان اللاعب. false = نقل مفاجئ (الدرب انقطع)
func lead(p: Vector2, dt: float) -> bool:
	if dt > 0.0: _pace = lerpf(_pace, minf(p.distance_to(_me) / dt, 14.0 * Pace.K), minf(1.0, dt * 4.0))
	_me = p
	var last := _pts[-1]
	var d := last.distance_to(p)
	if d > 40.0: return false
	while d >= STEP:
		last = last.move_toward(p, STEP); _pts.append(last); d -= STEP
	while _pts.size() > KEEP: _pts.pop_front(); _base += 1
	_head = (_base + _pts.size() - 1) * STEP + d
	return true

func _at(s: float) -> Vector2:
	var f := s / STEP - _base
	if f <= 0.0: return _pts[0]
	var i := int(f)
	if i >= _pts.size() - 1: return _pts[-1]
	return _pts[i].lerp(_pts[i + 1], f - i)

## أقرب نقطة في الدرب: رقمها، من الجديد للقديم
func _nearest(p: Vector2) -> int:
	var best := 0
	var bd := INF
	for i in range(_pts.size() - 1, -1, -1):
		var d := _pts[i].distance_squared_to(p)
		if d < bd - 0.01: bd = d; best = i
	return best

func step(m: Member, dt: float) -> float:
	return _join(m, dt) if m.join else _follow(m, dt)

func _join(m: Member, dt: float) -> float:
	var at := Vector2(m.c.position.x, m.c.position.z)
	m.look -= dt
	if m.look <= 0.0:
		m.look = 0.4
		var i := _nearest(at)
		m.goal = _pts[i]
		if _pts.size() > 5 and m.goal.distance_to(at) < 6.0 and not CamelCall._walled(at, m.goal):       # وصل الدرب نفسو
			_latch(m, i); return m.v
	var go := m.join.step(dt, m.goal)
	if m.join.result == "": return go
	if m.join.result == "here": _latch(m, _nearest(at))
	else: left.append(m.c)
	return go

func _latch(m: Member, i: int) -> void:
	m.v = m.join.v
	m.join.finish(); m.join = null
	m.s = (_base + i) * STEP
	m.stuck = 0.0; m.k = 0.0
	_order()

func _follow(m: Member, dt: float) -> float:
	var c := m.c
	var at := Vector2(c.position.x, c.position.z)
	if m.s < _base * STEP - 0.1: left.append(c); return 0.0                    # الدرب اتمسح من وراهو
	var behind := _head - m.gap - m.s
	var want := clampf(behind * 0.8 + _pace * 0.85, 0.0, TOP if lone == 0.0 else TOP * 1.15) if behind > (0.3 if m.v > 0.2 else 1.6) else 0.0
	for o in members:                          # القدامو قريب شديد: يديهو فرقة
		if o != m and o.join == null and o.gap < m.gap and o.s - m.s < 2.5: want = minf(want, o.v * 0.75)
	if want > 0.0 and (c.lie > 0.0 or c.graze > 0.3): c.want_lie = false; c.want_graze = false; return 0.0
	m.v = move_toward(m.v, want, dt * (4.0 if want > m.v else 6.0) * Pace.K)
	m.still = 0.0 if m.v > 0.1 else m.still + dt
	c.want_lie = false
	c.want_graze = m.still > 4.0 + 3.0 * c.day_k                               # واقفين: ياكلو شوية
	if m.v <= 0.0: return 0.0
	m.s = minf(m.s + m.v * dt, maxf(m.s, _head - m.gap))
	var on := _at(m.s)
	var dir := _at(m.s + 2.0) - _at(m.s - 0.5)
	dir = dir.normalized() if dir.length() > 0.05 else Vector2(sin(c.rotation.y), cos(c.rotation.y))
	# يمين أو شمال الدرب لو المكان فاضي
	var q := on + Vector2(dir.y, -dir.x) * m.side
	var w := Collision.collide(Vector3(q.x, 0, q.y), 1.1)
	m.k = move_toward(m.k, 1.0 if Vector2(w.x - q.x, w.z - q.y).length() < 0.05 else 0.0, dt * 0.9)
	var to := on.lerp(q, m.k) - at
	var go := to.limit_length((m.v + 1.8) * dt)
	var p := Collision.collide(Vector3(at.x + go.x, 0, at.y + go.y), 0.9)
	c.position.x = p.x; c.position.z = p.z
	var real := Vector2(p.x - at.x, p.z - at.y)
	var face := to if to.length() > 2.5 else dir
	c.rotation.y += clampf(angle_difference(c.rotation.y, atan2(face.x, face.y)), -2.4 * dt, 2.4 * dt)
	m.stuck = m.stuck + dt if to.length() > 5.0 and real.length() < m.v * dt * 0.3 else maxf(0.0, m.stuck - dt)
	if to.length() > 9.0: m.s = maxf(m.s - m.v * dt, _base * STEP)                                      # يستنى الجمل يلحق نقطتو
	if m.stuck > 1.5:
		m.join = CamelCall.new(c); m.join.trot = (11.0 if lone != 0.0 else 7.0) * Pace.K; m.join.near = 3.3; m.look = 0.0
	return real.length() / maxf(dt, 0.0001)
