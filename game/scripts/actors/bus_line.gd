class_name BusLine
extends RefCounted
## باصات موقف الباصات: بتطلع برّه الخريطة بناس وبترجع بناس (كلام صاحب اللعبة: حركة عادية، واللاعب ما بيركبها).
## المواعيد ثابتة كل يوم وطالعة من الساعة (WorldClock.t) بس: ما في شي محفوظ، وما في بص بيتحسب وهو بعيد.
##   بعيد: مكان البص رقم واحد (كم ثانية من طلوعو). قريب من اللاعب: عربية مرور عادية (TrafficCar "bus") في traffic.bikes.
##   واقف في الموقف: parked، يعني ما بيتحسب في الفريم.
## المواعيد والمخارج «حق اللعبة»، ما جدول حقيقي.

const BAYS := [-33.0, -26.5, -20.0, -13.5]      # x المحلي (StationYard: +z ناحية الشارع)
const BAY_Z := 7.5
const LANE_X := 4.2                             # من وين بيخش الحوش
const BACK_Z := -8.5
const EXITS := [Vector2(-9300, -8200), Vector2(6776, 9300)]      # طرف الخريطة: غرب، شرق
## لكل محل في الموقف: [الساعة، المخرج]، طالع ثم راجع ثم طالع… والأخير بيبيت
const DAY := [
	[[5.5, 0], [10.5, 0], [14.0, 1], [19.0, 1]],
	[[6.5, 1], [13.0, 1]],
	[[6.0, 1], [7.5, 1], [9.5, 0], [17.5, 0]],
	[[12.5, 0], [20.0, 0]]]
const DOOR := Vector2(-1.65, 4.2)               # الباب القدّام اليمين، من نص البص
const RIDERS := [2, 3, 5, 6]                    # كم زول بينزل ويركب، حسب مستوى التلفون
const CALL_S := 125.0                           # الركاب بيجو قبل القيام بكم ثانية
const HOLD_S := 35.0                            # وبيستنى الوصلو قريب

class Run:
	var b: TrafficCar
	var bay := 0
	var i := 0                          # رقم المشوار في DAY[bay] (واقف: الطالعة الجاية)
	var leave := 0.0                    # WorldClock.t
	var called := false
	var wait := 0.0
	var door: Walkers.End

var T: Traffic
var list: Array[Run] = []
var ms := 0
var off := 0                            # للاختبار: كم زول نزل، وكم ركب اتنادى
var on := 0
var _s := {}                            # الموقف
var _road := {}                         # مخرج، طالع؟ ← [الخط، نص العرض، السرعة]
var _full := {}                         # + الحوش والزمن
var _last := -1e9

## ساعة الباصات. لو اللاعب سرّع الوقت: الجدول بيمشي بالسرعة العادية، عشان الباص يلحق مشوارو
static func now() -> float: return WorldClock.t if WorldClock.fast() <= 1.0 else WorldClock.calm()
static func rate(h: float) -> float: return WorldClock.rate(h) / WorldClock.fast()

func _init(t: Traffic) -> void:
	T = t
	_s = Stations.yard("bus")
	if _s.is_empty(): return
	var t0 := Time.get_ticks_msec()
	var G := T.graph.star
	for e in 2:
		var x := G.get_closest_point(EXITS[e])
		var a := G.get_closest_point(at(Vector2(8 if e == 0 else -48, 29)))
		var z := G.get_closest_point(at(Vector2(18 if e == 0 else -12, 29)))
		_road[Vector2i(e, 1)] = T.drive_line(G.get_id_path(a, x), TrafficCar.TRUCK, 0.45, 2.6, 8.0)
		_road[Vector2i(e, 0)] = T.drive_line(G.get_id_path(x, z), TrafficCar.TRUCK, 0.45, 2.6, 8.0)
	ms = Time.get_ticks_msec() - t0
	print("bus roads %d ms" % ms)

func at(p: Vector2) -> Vector2:
	var c := cos(float(_s["ry"])); var n := sin(float(_s["ry"]))
	return Vector2(_s["x"] + p.x * c + p.y * n, _s["z"] - p.x * n + p.y * c)
func loc(p: Vector2) -> Vector2:
	var c := cos(float(_s["ry"])); var n := sin(float(_s["ry"]))
	var d := p - Vector2(_s["x"], _s["z"])
	return Vector2(d.x * c - d.y * n, d.x * n + d.y * c)

# ------------------------------------------------------------------ الخط
## [الخط، نص العرض، السرعة، الزمن لكل نقطة، مكان الوقوف]
func line(bay: int, e: int, out: bool) -> Array:
	var key := Vector3i(bay, e, 1 if out else 0)
	if _full.has(key): return _full[key]
	var l: Array = _road[Vector2i(e, key.z)]
	var ln: PackedVector2Array = l[0]; var hw: PackedFloat32Array = l[1]; var tp: PackedFloat32Array = l[2]
	var bx: float = BAYS[bay]
	var dir := -1.0 if (e == 0) == out else 1.0        # ماشي على ناقص x ولا زايد؟
	var yard := PackedVector2Array()
	var turn_x := bx if out else LANE_X
	var k := 0                                          # نقطة الشارع بعد (أو قبل) اللفّة
	if out: while k < ln.size() - 2 and (loc(ln[k]).x - turn_x) * dir < 10.0: k += 1
	else:
		k = ln.size() - 1
		while k > 1 and (loc(ln[k]).x - turn_x) * dir > -10.0: k -= 1
	var j := loc(ln[k])
	var corner := Vector2(turn_x, j.y)
	if out:
		for z: float in [-4.5, 1.5, BAY_Z, 12.0]: yard.append(Vector2(bx, z))
		_bend(yard, Vector2(bx, 16.5), corner, j)
	else:
		_bend(yard, j, corner, Vector2(LANE_X, corner.y - 11.0))
		for z: float in [11.0, 5.0]: yard.append(Vector2(LANE_X, z))
		_bend(yard, Vector2(LANE_X, BACK_Z + 8.0), Vector2(LANE_X, BACK_Z), Vector2(LANE_X - 8.0, BACK_Z))
		_bend(yard, Vector2(bx + 8.0, BACK_Z), Vector2(bx, BACK_Z), Vector2(bx, BACK_Z + 8.0))
		for z: float in [3.5, BAY_Z, BAY_Z + 6.0]: yard.append(Vector2(bx, z))
	var w := PackedVector2Array()
	for p in yard: w.append(at(p))
	var yh := PackedFloat32Array(); yh.resize(w.size()); yh.fill(1.8)
	var yt := PackedFloat32Array(); yt.resize(w.size()); yt.fill(3.4)
	var stop := 0.0
	if out:
		w.append_array(ln.slice(k + 1)); yh.append_array(hw.slice(k + 1)); yt.append_array(tp.slice(k + 1))
		ln = w; hw = yh; tp = yt; stop = 12.0
	else:
		ln = ln.slice(0, k); hw = hw.slice(0, k); tp = tp.slice(0, k)
		ln.append_array(w); hw.append_array(yh); tp.append_array(yt)
		stop = RoadGraph.length(ln) - 6.0
	var tm := PackedFloat32Array(); tm.resize(ln.size())
	for i in range(1, ln.size()): tm[i] = tm[i - 1] + ln[i].distance_to(ln[i - 1]) / (tp[i - 1] * 0.92)
	_full[key] = [ln, hw, tp, tm, stop]
	return _full[key]

static func _bend(out: PackedVector2Array, a: Vector2, c: Vector2, b: Vector2) -> void:
	for i in 9:
		var u := i / 8.0
		out.append(a.lerp(c, u).lerp(c.lerp(b, u), u))

## كم متر بعد كم ثانية
static func along(l: Array, sec: float) -> float:
	var i := (l[3] as PackedFloat32Array).bsearch(sec)
	var ln: PackedVector2Array = l[0]
	i = clampi(i, 1, ln.size() - 1)
	var s := RoadGraph.length(ln.slice(0, i))
	return s + ln[i].distance_to(ln[i - 1]) * clampf((sec - l[3][i - 1]) / maxf(l[3][i] - l[3][i - 1], 0.001), 0.0, 1.0)

## ثواني حقيقية بين ساعتين في نفس اليوم (الليل أسرع)
static func secs(a: float, b: float) -> float:
	var day := clampf(b, WorldClock.NIGHT_TO, WorldClock.NIGHT_FROM) - clampf(a, WorldClock.NIGHT_TO, WorldClock.NIGHT_FROM)
	return 60.0 * (day / rate(12.0) + (b - a - day) / rate(0.0))

# ------------------------------------------------------------------ الجدول
## كم مشوار فات لحدي الساعة دي. زوجي = البص في محلو
static func past(bay: int, h: float) -> int:
	var n := 0
	for e: Array in DAY[bay]: if h >= e[0]: n += 1
	return n

## الطالعة الجاية للبص الواقف: [رقمها، متين (WorldClock.t)]
static func next(bay: int, n: int) -> Array:
	var d := floorf(now() / 24.0) * 24.0
	return [n, d + DAY[bay][n][0]] if n < DAY[bay].size() else [0, d + 24.0 + DAY[bay][0][0]]

## كل البصات الفي الشارع هسه: [المحل، رقم المشوار، المكان على الخط]
func roads(h: float) -> Array:
	var out := []
	for bay in DAY.size():
		for i in DAY[bay].size():
			var ev: Array = DAY[bay][i]
			var go: bool = i % 2 == 0
			var sec := secs(ev[0], h) if go else -secs(h, ev[0])
			if (go and sec < 0.0) or (not go and sec >= 0.0) or absf(sec) > 1500.0: continue
			var l := line(bay, ev[1], go)
			var all: float = l[3][l[3].size() - 1]
			if not go: sec += all
			if sec > 0.0 and sec < all: out.append([bay, i, sec])
	return out

# ------------------------------------------------------------------ الظهور والاختفاء
func moving() -> int: return list.filter(func(r: Run) -> bool: return r.b.state != "park").size()

func clear() -> void: list.clear(); _last = -1e9
func dropped(b: TrafficBike) -> void: list.assign(list.filter(func(r: Run) -> bool: return r.b != b))

func _new(bay: int, i: int, state: String, s: float) -> Run:
	var ev: Array = DAY[bay][i]
	var r := Run.new()
	r.bay = bay; r.i = i
	var b := TrafficCar.new(bay * 7 + i, "bus")
	b.cls = "bus"; b.speed_k = 1.0
	var stay: int = (i / 2 if i % 2 == 0 else (i + 1) / 2) % (DAY[bay].size() / 2)      # نفس اللون من الوصول لحدي القيام
	b.set_paint(Color(str(StationYard.PAINT["bus"][(bay + stay * 2) % 4])))
	var l: Array
	if state == "park":                 # خط الوصول، واقف في آخرو
		l = line(bay, ev[1], false); s = l[4]; b.parked = true; b.engine = false
	else: l = line(bay, ev[1], state == "out")
	b.state = state
	b.set_line(l[0], l[1], l[2], s)
	if state == "in": b.stop_at = l[4]
	r.b = b
	T.add_child(b); T.bikes.append(b); list.append(r)
	return r

func manage(c: Vector2, dt: float, first: bool) -> void:
	if _s.is_empty() or _road.values().any(func(l: Array) -> bool: return l.is_empty()): return
	var t := now()
	if absf(t - _last) > 0.2:                          # نوم أو سفر: الكل من جديد حسب الساعة
		for r: Run in list.duplicate(): T._drop(r.b)
		first = true
	_last = t
	var far := minf(T.reach(), Quality.fog_end() - 15.0)
	for r: Run in list.duplicate(): _run(r, c, dt, t)
	var h := fposmod(t, 24.0)
	var near := at(Vector2(-23, 7)).distance_to(c) < far
	if near:
		for bay in DAY.size():
			if list.any(func(r: Run) -> bool: return r.bay == bay and (r.b.state != "out" or r.b.s < 50.0)): continue
			var n := past(bay, h)
			if n % 2 == 1: continue
			var p := at(Vector2(BAYS[bay], BAY_Z))
			if not first and (T._seen2(p) or T._seen2(at(Vector2(BAYS[bay], BAY_Z + 5.0))) or T._seen2(at(Vector2(BAYS[bay], BAY_Z - 5.0)))): continue
			var go := next(bay, n)
			var r := _new(bay, go[0], "park", 0.0)
			r.leave = go[1]
	for q: Array in roads(h):
		if list.any(func(r: Run) -> bool: return r.bay == q[0] and r.i == q[1] and r.b.state != "park"): continue
		var go: bool = q[1] % 2 == 0
		var l := line(q[0], DAY[q[0]][q[1]][1], go)
		var i := clampi((l[3] as PackedFloat32Array).bsearch(q[2]), 1, l[0].size() - 1)
		var p: Vector2 = l[0][i]
		if p.distance_to(c) > far: continue
		if go and list.any(func(r: Run) -> bool: return r.bay == q[0] and r.b.state == "park"): continue      # لسه واقف مستني راكب
		if not first and (T._seen2(p) or T._seen2(l[0][i - 1])): continue
		if T.bikes.any(func(o: TrafficBike) -> bool: return o.flat().distance_to(p) < 9.0 + o.half_len): continue
		var s := along(l, q[2])
		if not go and s > l[4] - 20.0: continue
		var r := _new(q[0], q[1], "out" if go else "in", s)
		if p.distance_to(at(Vector2.ZERO)) > 60.0: r.b.v = r.b.top[r.b._seg] * 0.8

func _run(r: Run, c: Vector2, dt: float, t: float) -> void:
	var b := r.b
	var d := b.flat().distance_to(c)
	var gone := d > T.reach() + 40.0 or b.left() < 1.0 or b.wedged > 13.0
	b.unseen = b.unseen + dt if gone and not T.seen(b.position) else 0.0
	if d > Quality.fog_end() or b.unseen > 0.7: T._drop(b); return
	if b.state == "in" and b.stop_at - b.s < 0.6 and b.v < 0.1:
		b.v = 0.0; b.parked = true; b.engine = false; b.state = "park"; b.stop_at = INF
		b._glow.visible = false
		var go := next(r.bay, r.i + 1)
		r.i = go[0]; r.leave = maxf(go[1], t + 0.2); r.called = false; r.wait = 0.0
		_people(r, false)
	elif b.state == "park":
		var sec := (r.leave - t) * 60.0 / rate(fposmod(t, 24.0))
		if not r.called and sec < CALL_S: r.called = true; _people(r, true)
		if sec > 0.0: return
		r.wait += dt
		if r.wait < HOLD_S and r.door and T.walkers and T.walkers.list.any(func(w: Walkers.Walker) -> bool: return w.b == r.door and w.pos.distance_to(r.door.p) < 16.0): return
		_go(r)

func _go(r: Run) -> void:
	var b := r.b
	var was := b.flat()
	var l := line(r.bay, DAY[r.bay][r.i][1], true)
	b.set_line(l[0], l[1], l[2], 12.0)
	b.set_line(l[0], l[1], l[2], 12.0 + (was - b.flat()).dot(b.forward()))
	b.nudge = Vector2.ZERO
	b.parked = false; b.engine = true; b.state = "out"
	if r.door and T.walkers: T.walkers.missed(r.door)
	r.door = null

## النازلين بيمشو بيوتهم، والراكبين بيجو من الشارع ويخشو من الباب
func _people(r: Run, board: bool) -> void:
	if T.walkers == null or WorldClock.rain > 0.5: return
	var e := Walkers.End.new()
	var bx: float = BAYS[r.bay]
	e.p = at(Vector2(bx, BAY_Z) + DOOR); e.out = (at(Vector2(-1, 0)) - at(Vector2.ZERO)).normalized(); e.thru = true
	e.via = [at(Vector2(bx - 3.2, BAY_Z + DOOR.y + 0.6)), at(Vector2(bx - 3.0, 18.0))]
	if board: r.door = e
	var n := ceili(RIDERS[Quality.tier] * GraphicsSettings.crowd_k())
	for k in n: T.walkers.calls.append([e, board])
	if board: on += n
	else: off += n
