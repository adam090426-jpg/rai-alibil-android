class_name Traffic
extends Node3D
## حركة الشوارع حوالين اللاعب (docs/CITY_LIFE_PLAN.md): مواتر، جمال من الأرياف، كارو، ركشات، لواري ودفارات، وعربات.
## الوسايل موجودة حوالين اللاعب بس (العدد حسب مستوى التلفون)، وبتظهر وبتختفي وهي ما باينة.
## كل موتر ليهو مشوار حقيقي على شبكة الشوارع (RoadGraph)، وبيسوق باليمين زي السودان.

const MAX := [8, 12, 15, 18]           # السقف لكل الوسايل مع بعض، حسب مستوى التلفون
## الترتيب ده بيتاخد من أولو لحدي السقف: أي مستوى بيشوف كل الأنواع المهمة
const SLOTS := ["moto", "camel", "karo", "rickshaw", "truck", "moto", "car", "car", "trike", "rickshaw", "moto", "car", "camel", "karo", "truck", "moto", "car"]
const CARS := ["pickup", "sedan", "buffalo", "buffalo", "cruiser", "sedan", "cruiser"]
const COUNTRY := ["camel", "truck", "trike"]      # بيجوا من برّه المدينة وبيرجعوا (دروب الأرياف)
const NEAR_IN := 45.0                  # أقرب مكان ممكن يظهر فيهو (ورا حيطة أو ورا الكاميرا)
const NODES_FOR_ONE := 11.0            # كم نقطة شارع (كل 12 م) حوالينا بتستاهل موتر
const ROUND := 5.0                     # تدوير اللفّات

var main: Node
var graph: RoadGraph
var buses: BusLine                     # باصات الموقف، بتطلع برّه الخريطة وبترجع
var haul: MangoHaul                    # شحن المانجو في الموسم
var convoy: StoreHaul                  # عربات مندوب التاجر للمخازن (core/stores.gd)
var walkers: Walkers                   # الناس الماشين: العربات بتعمل حسابهم
var bikes: Array[TrafficBike] = []
var amb: TrafficCar                    # الإسعاف (واحدة بس)
var _amb_t := 0.0                      # بعد كم ثانية تجي
var _hosp := {}                        # باب المستشفى ولفّة الحوش
var _siren: AudioStreamPlayer
var frozen := false                    # للاختبار: ما في ظهور ولا اختفاء
var _ring := PackedInt32Array()
var _close := PackedInt32Array()
var _town := PackedInt32Array()        # وجهات في كل المدينة (نقطة من كل 7)
var _shop := PackedInt32Array()        # نقاط جنب السوق
var _routes: Array[PackedInt64Array] = []   # دروب الأرياف: من طرف الخريطة أو آخر الطريق لحدي السوق
var _on_route := {}                    # نقطة ← [رقم الدرب، مكانها فيهو، ...]
var _ring_route := PackedInt32Array()  # نقاط الدروب دي حوالينا
var _job: Array = []                   # موتر جديد بيتجهّز خطوة في كل فريم (عشان ما في فريم يقيف)
var _at := Vector2(1e9, 0)
var _was := Vector2(1e9, 0)
var _vel := Vector2.ZERO               # سرعة اللاعب (ناعمة)، عشان المواتر تجي على دربو
var _t := 0.0
var _first := true
var _rng := RandomNumberGenerator.new()
var _snd: Array[AudioStreamPlayer] = []
var _horn: AudioStreamPlayer
var prof := [0, 0, 0]
var _turn := 0
var us := 0                            # زمن آخر فريم (مايكرو) للقياس

func setup(m: Node) -> void:
	main = m
	graph = RoadGraph.shared()
	var mk: Dictionary = WorldData.market
	for id in graph.road_of.size():
		var p := graph.star.get_point_position(id)
		if id % 7 == 0 and WorldData.in_play(p.x, p.y): _town.append(id)
		if not mk.is_empty() and absf(p.x - mk["x"]) < 100.0 and absf(p.y - mk["z"]) < 100.0: _shop.append(id)
	_find_entries()
	_find_hospital()
	if not DebugShot.args.has("nohaul"): haul = MangoHaul.new(self)
	if not DebugShot.args.has("nobus"): buses = BusLine.new(self)
	_rng.randomize()
	if DebugShot.args.has("seed"): _rng.seed = int(DebugShot.args["seed"])
	for n: String in ["engine_low", "engine_low", "horn"]:
		var st: AudioStreamWAV = load("res://assets/vehicles/gn125/sounds/%s.wav" % n).duplicate()
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD if n != "horn" else AudioStreamWAV.LOOP_DISABLED
		if n != "horn": st.loop_end = int(round(st.get_length() * st.mix_rate))
		var a := AudioStreamPlayer.new()
		a.stream = st; a.bus = Sounds.bus(Sounds.VEHICLES)
		add_child(a)
		if n == "horn": _horn = a
		else: _snd.append(a)
	var si: AudioStreamWAV = load("res://assets/vehicles/traffic/siren.wav").duplicate()
	si.loop_mode = AudioStreamWAV.LOOP_FORWARD
	si.loop_end = int(round(si.get_length() * si.mix_rate))
	_siren = AudioStreamPlayer.new(); _siren.stream = si; _siren.bus = Sounds.bus(Sounds.VEHICLES)
	add_child(_siren)

func _exit_tree() -> void:
	_warm.clear()
	TrafficCar._glows.clear()
	TrafficBike._res.clear(); TrafficBike._glow_mat = null; TrafficBike._glow_mesh = null

func apply_quality() -> void:
	for b in bikes: b.apply_quality()

## شوف main._warm_up: نسخة من كل شكل قدام الكاميرا عشان الشادرات تتجهّز
var _warm: Array[TrafficBike] = []
func warm(on: bool) -> void:
	if on:
		var c: Transform3D = main.cam.global_transform
		for i in 4:
			var b := TrafficBike.new(i * 31 + 5)
			add_child(b)
			b.position = c.origin - c.basis.z * (9.0 if i < 2 else 34.0) + c.basis.x * (i - 1.5) * 1.6
			b._glow.visible = true
			_warm.append(b)
		for i in 6:                             # كل الألوان، والراكبين، والقريب والبعيد
			var m := TrafficCamel.new(i * 7 + 3)
			add_child(m)
			m.position = c.origin - c.basis.z * (11.0 if i % 2 == 0 else 38.0) + c.basis.x * (i - 2.5) * 1.8
			_warm.append(m)
		var n := 0
		for k: String in TrafficCar.KINDS:       # كل العربات، وبيحمّل ملفاتها قبل اللعب
			for i in 3:
				var m := TrafficCar.new(n * 11 + 2, k)
				add_child(m)
				n += 1
				m.position = c.origin - c.basis.z * (14.0 if n % 2 == 0 else 44.0) + c.basis.x * ((n % 9) - 4) * 2.5
				m._glow.visible = true
				_warm.append(m)
		for k: String in MangoHaul.FILL:         # بكراتين المانجو
			for i in 2:
				var m := TrafficCar.new(n * 11 + 2, k, 1.0)
				add_child(m)
				n += 1
				m.position = c.origin - c.basis.z * (14.0 if i == 0 else 44.0) + c.basis.x * ((n % 9) - 4) * 2.5
				_warm.append(m)
	else:
		for b in _warm: b.queue_free()
		_warm.clear()

# ------------------------------------------------------------------ كم موتر
## 0..1 حسب الساعة والمطر (تقدير مننا، مكتوب في CITY_LIFE_PLAN)
static func busy(h: float, rain: float) -> float:
	var k := smoothstep(5.0, 7.0, h) * (1.0 - 0.45 * smoothstep(11.8, 12.8, h) * (1.0 - smoothstep(14.5, 15.8, h)))
	k *= 1.0 - 0.65 * smoothstep(18.6, 20.0, h)
	k *= 1.0 - smoothstep(21.5, 23.0, h)
	return k * (1.0 - 0.6 * smoothstep(0.2, 0.5, rain))

## ناس الأرياف: بيجوا الصباح بدري وبيرجعوا العصر
static func camel_time(h: float, rain: float) -> float:
	var k := smoothstep(5.0, 6.5, h) * (1.0 - 0.5 * smoothstep(11.0, 12.5, h) * (1.0 - smoothstep(14.0, 15.5, h)))
	k *= 1.0 - smoothstep(18.3, 20.0, h)
	return k * (1.0 - 0.7 * smoothstep(0.2, 0.5, rain))

## داخل المدينة (true) ولا راجع؟
func _inbound() -> bool: return _rng.randf() < lerpf(0.88, 0.1, smoothstep(10.0, 15.0, WorldClock.hour))

## الكارو: من الصبح لحدي المغرب، وبيخف في الحر. اللواري: من الفجر لحدي العشا
static func karo_time(h: float, rain: float) -> float:
	return smoothstep(5.8, 7.0, h) * (1.0 - 0.4 * smoothstep(12.0, 13.0, h) * (1.0 - smoothstep(14.5, 15.5, h))) * (1.0 - smoothstep(17.8, 19.2, h)) * (1.0 - 0.6 * smoothstep(0.2, 0.5, rain))
static func truck_time(h: float, rain: float) -> float:
	return smoothstep(4.5, 5.5, h) * (1.0 - 0.8 * smoothstep(19.0, 20.5, h)) * (1.0 - smoothstep(21.5, 22.5, h)) * (1.0 - 0.5 * smoothstep(0.2, 0.5, rain))

## المطلوب هسه من كل نوع
func wanted() -> Dictionary:
	var room := int(DebugShot.args.get("traffic", roundi(MAX[Quality.tier] * GraphicsSettings.crowd_k()))) - (1 if amb else 0) - (buses.moving() if buses else 0) - (convoy.count() if convoy else 0)
	var n := mini(room, ceili((_ring.size() + _close.size()) / NODES_FOR_ONE * GraphicsSettings.crowd_k() - 0.15))
	var h: float = WorldClock.hour
	var rain: float = WorldClock.rain
	var k := {"camel": camel_time(h, rain), "karo": karo_time(h, rain), "truck": truck_time(h, rain), "trike": camel_time(h, rain)}
	var all := {}
	for i in n: all[SLOTS[i % SLOTS.size()]] = all.get(SLOTS[i % SLOTS.size()], 0) + 1
	for c: String in all:
		if c in COUNTRY and _ring_route.is_empty() and (c == "truck" or _ring.size() < 60): all[c] = 0
		all[c] = ceili(float(all[c]) * k.get(c, busy(h, rain)) - 0.3)
	if haul: haul.tweak(all, room)
	return all

## كم واحد موجود من كل نوع
func _have() -> Dictionary:
	var all := {}
	for b in bikes: if b != amb and not b.cls in ["bus", "convoy"]: all[b.cls] = all.get(b.cls, 0) + 1
	return all

func reach() -> float: return 190.0

func _scan(c: Vector2) -> void:
	_at = c
	_ring.clear(); _close.clear(); _ring_route.clear()
	var r := reach()
	var n := ceili(r / 32.0)
	var o := graph._cell(c)
	var soon := c + (_vel * 10.0).limit_length(90.0)
	for dx in range(-n, n + 1):
		for dy in range(-n, n + 1):
			var ids: Variant = graph._cells.get(o + Vector2i(dx, dy))
			if ids == null: continue
			for id: int in ids:
				var d := graph.star.get_point_position(id).distance_to(c)
				if graph.star.get_point_position(id).distance_to(soon) < 90.0: _close.append(id)
				if d > NEAR_IN and d < r:
					_ring.append(id)
					if _on_route.has(id): _ring_route.append(id)
	if haul: haul.scan()

# ------------------------------------------------------------------ دروب الأرياف
## كل طريق آخرو في الخلا أو في طرف الخريطة = باب بيجي منو ناس الأرياف. ما بنخترع قرى
func _find_entries() -> void:
	if _shop.is_empty(): return
	var c := Vector2(WorldData.market["x"], WorldData.market["z"])
	var t0 := Time.get_ticks_msec()
	var got := PackedVector2Array()
	for r: Dictionary in WorldData.roads:
		if not r["kind"] in ["arterial", "connector", "outskirt_track"]: continue
		for p: Vector2 in [r["pts"][0], r["pts"][-1]]:
			var id := graph.star.get_closest_point(p)
			if p.distance_to(c) < 1800.0 or graph.star.get_point_connections(id).size() > 1: continue
			if Array(got).any(func(q: Vector2) -> bool: return q.distance_to(p) < 250.0): continue
			got.append(p); _add_route(id)
	print("camel roads %d from %d ends, %d ms" % [_routes.size(), got.size(), Time.get_ticks_msec() - t0])

func _add_route(from: int) -> void:
	var p := graph.star.get_id_path(from, _shop[_shop.size() / 2])
	if p.size() < 40: return
	var k := _routes.size()
	_routes.append(p)
	for i in p.size():
		if not _on_route.has(p[i]): _on_route[p[i]] = PackedInt32Array()
		_on_route[p[i]].append(k); _on_route[p[i]].append(i)

## مشوار على درب من الدروب دي: نقطة قريبة، واتجاهو بيمر جنب اللاعب. فاضي = ما لقينا
func _country_trip(anywhere: bool, stay := false) -> PackedInt64Array:
	var star := graph.star
	var c := _at + (_vel * 10.0).limit_length(90.0)
	for i in 10:
		var id := _pick(_ring_route)
		var p := star.get_point_position(id)
		if not WorldData.in_play(p.x, p.y) or (not anywhere and _seen2(p)): continue
		if bikes.any(func(b: TrafficBike) -> bool: return b.flat().distance_to(p) < 20.0): continue
		var on: PackedInt32Array = _on_route[id]
		var k := (_rng.randi() % (on.size() / 2)) * 2
		var road := _routes[on[k]]
		var out := PackedInt64Array()
		if _inbound():
			out = road.slice(on[k + 1])
			if stay:                                 # اللوري بيقيف في السوق ينزّل البضاعة، ما بيلف في الضيق
				if out.size() < 12: continue
				return out
			var home: PackedInt64Array = _routes[_rng.randi() % _routes.size()].duplicate()      # قضى غرضو وراجع بأي درب
			home.reverse()
			out.append_array(home.slice(1))
		else:
			out = road.slice(0, on[k + 1] + 1)
			out.reverse()
		if out.size() < 12: continue
		for m in mini(24, out.size()):
			if star.get_point_position(out[m]).distance_to(c) < 65.0: return out.slice(0, 220)
	return PackedInt64Array()

# ------------------------------------------------------------------ الإسعاف
## من نص الشارع القدام الباب ← الباب ← لفّة في الحوش ← موقفها، وشها على الباب. بمقاس الحوش (x يمين، z لي برّه)
const AMB_IN := [Vector2(22, 88), Vector2(22, 78), Vector2(21.4, 71.5), Vector2(18, 66.2), Vector2(12, 63.8), Vector2(6.3, 63.4), Vector2(3.1, 64.6), Vector2(2.0, 67.4), Vector2(3.2, 70.1), Vector2(6.2, 71.1), Vector2(9.6, 70.1), Vector2(13, 68.8)]
const AMB_OUT := [Vector2(6.2, 71.1), Vector2(9.6, 70.1), Vector2(13, 68.8), Vector2(17, 68.4), Vector2(20.6, 70.6), Vector2(22, 75), Vector2(22, 81), Vector2(22, 88)]

func _find_hospital() -> void:
	for f: Dictionary in WorldData.facilities:
		if str(f["id"]) != "hospital": continue
		var o := Vector2(float(f["x"]), float(f["z"]))
		var c := cos(float(f["ry"]))
		var sn := sin(float(f["ry"]))
		var w := func(l: Vector2) -> Vector2: return o + Vector2(l.x * c + l.y * sn, -l.x * sn + l.y * c)
		var node := graph.star.get_closest_point(w.call(Vector2(22, 102)))
		if graph.star.get_point_position(node).distance_to(w.call(Vector2(22, 102))) > 14.0: return
		_hosp = {"node": node, "gate": w.call(Vector2(22, 88)), "far": w.call(Vector2(22, 78)), "park": w.call(AMB_IN[-1]),
			"in": _smooth(AMB_IN.map(w)), "out": _smooth(AMB_OUT.map(w))}

static func _smooth(p: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in p.size() - 1:
		var a: Vector2 = p[maxi(i - 1, 0)]; var d: Vector2 = p[mini(i + 2, p.size() - 1)]
		for k in 4: out.append((p[i] as Vector2).cubic_interpolate(p[i + 1], a, d, k / 4.0))
	out.append(p[-1])
	return out

## خط الشارع + خط الحوش، ولفّة مدوّرة بيناتهم
func _join_yard(l: Array, inward: bool) -> Array:
	var ln: PackedVector2Array = l[0]
	var hw: PackedFloat32Array = l[1]
	var tp: PackedFloat32Array = l[2]
	if not inward: ln.reverse(); hw.reverse(); tp.reverse()
	var g: Vector2 = _hosp["gate"]
	var ax := (g - (_hosp["far"] as Vector2)).normalized()      # من الباب لي برّه
	var i := 0
	var turn := func(p: Vector2) -> float: return absf((p - g).cross(ax))
	while i < ln.size() - 1 and not ((ln[i] - g).length() < 45.0 and turn.call(ln[i]) < 13.0): i += 1
	if i < 2 or ln[i].distance_to(g) > 45.0: return []
	var p0 := ln[i - 1]
	var x := g + ax * clampf((ln[i] - g).dot(ax), 6.0, 30.0)      # الركن: على محور الباب
	p0 = x + (p0 - x).limit_length(11.0)
	ln = ln.slice(0, i - 1); hw = hw.slice(0, i - 1); tp = tp.slice(0, i - 1)
	for k in 8:
		var u := k / 7.0
		ln.append(p0.lerp(x, u).lerp(x.lerp(g, u), u)); hw.append(2.4); tp.append(5.0)
	var yard: PackedVector2Array = _hosp["in" if inward else "out"].duplicate()
	if not inward: yard.reverse()
	for p in yard.slice(1): ln.append(p); hw.append(1.6); tp.append(3.6)
	if not inward: ln.reverse(); hw.reverse(); tp.reverse()
	return [ln, hw, tp]

func _amb_new(l: Array, state: String, at: float) -> void:
	amb = TrafficCar.new(_rng.randi(), "ambulance")
	amb.cls = "ambulance"; amb.state = state
	amb.set_line(l[0], l[1], l[2], at)
	add_child(amb)
	bikes.append(amb)

func _manage_amb(c: Vector2, dt: float, first: bool) -> void:
	if _hosp.is_empty() or DebugShot.args.has("noamb"): return
	var near := c.distance_to(_hosp["gate"]) < 200.0
	if amb == null:
		_amb_t -= dt
		if first: _amb_t = _rng.randf_range(5.0, 25.0) if near else _rng.randf_range(60.0, 240.0)
		if near and (first or (_amb_t <= 0.0 and _rng.randf() < 0.15 and not _seen2(_hosp["park"]))):      # واقفة في الحوش
			var y: PackedVector2Array = _hosp["in"]
			var h := PackedFloat32Array(); h.resize(y.size()); h.fill(1.6)
			var t := PackedFloat32Array(); t.resize(y.size()); t.fill(3.6)
			_amb_new([y, h, t], "park", RoadGraph.length(y))
			amb.rest = _rng.randf_range(12.0, 40.0)
			return
		if _amb_t > 0.0 or not _job.is_empty() or _ring.is_empty(): return
		_amb_t = 4.0                              # ما لقينا درب؟ نجرّب بعد شوية
		if not near and _ring.size() < 60: return
		var id := _pick(_ring)
		var p := graph.star.get_point_position(id)
		if not WorldData.in_play(p.x, p.y) or _seen2(p) or bikes.any(func(b: TrafficBike) -> bool: return b.flat().distance_to(p) < 25.0): return
		if near: _job = [2, id, graph.star.get_id_path(id, _hosp["node"]), 0, false, "ambulance", "in"]
		else: _job = [0, id, null, 0, false, "ambulance", "in"]
		return
	var d := amb.flat().distance_to(c)
	match amb.state:
		"in":
			if amb.left() < 60.0: amb.siren = false
			if amb.left() < 0.7: amb.state = "park"; amb.rest = _rng.randf_range(30.0, 80.0)
		"park":
			amb.rest -= dt
			if amb.rest <= 0.0 and _job.is_empty():
				amb.rest = 5.0
				_job = [2, _hosp["node"], graph.star.get_id_path(_hosp["node"], _goal()), 0, false, "ambulance", "out"]
	var away := d > 230.0 if amb.state == "park" else (d > 90.0 and not (near and amb.state == "in") and amb.forward().dot(amb.flat() - c) > 0.0) or amb.left() < 1.0 or d > reach() + 40.0
	amb.unseen = amb.unseen + dt if away and not seen(amb.position) else 0.0
	if amb.unseen > 3.0 or d > Quality.fog_end() + 20.0:
		_drop(amb)
		_amb_t = _rng.randf_range(35.0, 90.0) if near else _rng.randf_range(150.0, 400.0)

# ------------------------------------------------------------------ المشوار
func _pick(a: PackedInt32Array) -> int: return a[_rng.randi() % a.size()]

## الوجهة: الصباح لحدي العصر كتار ماشين السوق
func _goal() -> int:
	var h: float = WorldClock.hour
	if not _shop.is_empty() and h > 6.5 and h < 17.0 and _rng.randf() < 0.35:
		var id := _pick(_shop)
		if graph.star.get_point_position(id).distance_to(_at) < 1300.0: return id
	var best := _pick(_town)
	for i in 12:
		var d := graph.star.get_point_position(best).distance_to(_at)
		if d > 250.0 and d < 900.0: break
		best = _pick(_town)
	return best

## نقطة جنب اللاعب يمر بيها المشوار. بنفضّل الشارع القدام الكاميرا
func _via() -> int:
	var cam: Transform3D = main.cam.global_transform
	var o := Vector2(cam.origin.x, cam.origin.z)
	var f := Vector2(-cam.basis.z.x, -cam.basis.z.z).normalized()
	var best := _pick(_close)
	var score := -INF
	for i in 5:
		var id := _pick(_close)
		var d := graph.star.get_point_position(id) - o
		var k := (30.0 if d.dot(f) > d.length() * 0.8 else 0.0) - d.length() * 0.35 + _rng.randf() * 15.0
		if k > score: score = k; best = id
	return best

## موتر جديد: خطوة واحدة في كل نداء. من a، وغالباً بيمر جنب اللاعب (via)، لوجهتو. true = خلصنا (نفع أو ما نفع)
func _work() -> bool:
	var star := graph.star
	match _job[0]:
		0:                                  # درب لحدي جنب اللاعب
			_job[2] = star.get_id_path(_job[1], _via()) if not _close.is_empty() and _rng.randf() < 0.8 else PackedInt64Array([_job[1]])
			_job[0] = 1
		1:                                  # وبعدو للوجهة، من غير ما يرجع بنفس الدرب
			var p: PackedInt64Array = _job[2]
			if p.is_empty(): return true
			var q := star.get_id_path(p[p.size() - 1], _goal() if _job[5] != "ambulance" else _hosp["node"])
			var back := q.size() < 6
			for k in range(1, mini(6, q.size())): if p.find(q[k]) >= 0: back = true
			if back and _job[3] < 4:
				_job[3] += 1
				return false                    # حارة مقفولة؟ بعد 4 محاولات بيلف ويرجع بنفس الدرب
			if q.size() < 6: return true
			p.append_array(q.slice(1))
			_job[2] = p.slice(0, 260) if _job[5] != "ambulance" else p
			_job[0] = 2
		2:
			var kd: String = _job[5]
			var top: Dictionary = TrafficBike.TOP if kd == "moto" else (TrafficCamel.PACE if kd == "camel" else TrafficCar.KINDS[kd]["top"])
			_job[2] = drive_line(_job[2], top, 0.45, 1.7 if kd == "moto" else (2.6 if kd in ["lorry", "daffar"] else 2.4), 8.0 if kd in ["lorry", "daffar"] else ROUND)
			if _job[2].is_empty() or (u_turn and not kd in ["moto", "rickshaw", "camel"]): return true      # درب مقفول: العربية ما بتلف حول نفسها، ندوّر مشوار تاني
			if kd == "ambulance":
				_job[2] = _join_yard(_job[2], _job[6] == "in")
				if _job[2].is_empty(): return true
			_job[0] = 3
		5: haul.finish(_job)                # عربية مانجو داخلة الجنينة (MangoHaul): الدرب بعد الشحن
		4:                                  # وبعدو خط السواقة
			var l := haul.line(_job)
			if l.is_empty(): return true
			_job[2] = l
			_job[0] = 3
		3:
			var kd: String = _job[5]
			if kd == "ambulance":
				if _job[6] == "out":
					if amb == null or amb.state != "park": return true
					var l: Array = _job[2]
					var at := amb.flat()
					var best := 0.0                 # من نفس مكانها
					var far := INF
					var gone := 0.0
					var ln: PackedVector2Array = l[0]
					for k in ln.size() - 1:
						if gone > 9.0: break
						var q := Geometry2D.get_closest_point_to_segment(at, ln[k], ln[k + 1])
						if q.distance_to(at) < far - 0.01: far = q.distance_to(at); best = gone + q.distance_to(ln[k])
						gone += ln[k].distance_to(ln[k + 1])
					amb.set_line(l[0], l[1], l[2], best)
					amb.state = "out"; amb.siren = true
				elif amb == null:
					_amb_new(_job[2], "in", 1.0)
					var hid := amb.length() > 110.0
					for m: float in [0.0, 1.0, 2.5, 4.0, 9.0]: hid = hid and not _seen2(amb.point(m))
					if not hid: _drop(amb); return true
					amb.v = 6.0; amb.siren = true
				return true
			var b: TrafficBike = TrafficBike.new(_rng.randi()) if kd == "moto" else (TrafficCamel.new(_rng.randi()) if kd == "camel" else TrafficCar.new(_rng.randi(), kd, _job[6]["load"] if _job.size() > 6 else -1.0))
			b.cls = "truck" if kd in ["lorry", "daffar"] else ("car" if kd in CARS else kd)
			b.set_line(_job[2][0], _job[2][1], _job[2][2], 1.0)
			if _job.size() > 6 and not haul.dress(b, _job[6], _job[4]): b.free(); return true
			var bad := b.length() < 80.0 or bikes.any(func(o: TrafficBike) -> bool: return o.flat().distance_to(b.flat()) < 6.0 + (o.half_len + b.half_len) * 1.5)
			if not _job[4]: for m: float in [0.0, 1.0, 2.5, 4.0, 9.0]: bad = bad or _seen2(b.point(m))      # ما يطلع قدام عينك
			if bad: b.free(); return true
			if b.stop_at == INF or not _job[4]: b.v = b.top[0] * 0.8
			add_child(b)
			bikes.append(b)
			return true
	return false

## نقاط الشبكة ← خط سواقة: تقاطعات مظبوطة، مسار اليمين، ولفّات مدوّرة. [الخط، نص العرض، السرعة]
func drive_line(ids: PackedInt64Array, speeds: Dictionary = TrafficBike.TOP, lap := 0.45, lane_max := 1.7, rounding := ROUND) -> Array:
	var star := graph.star
	var pts := PackedVector2Array()
	var rd := PackedInt32Array()
	# البداية والنهاية على شارع واحد، مش على ركن (الركن بيقطع الحيطة)
	while ids.size() > 3 and graph.road_of[ids[0]] != graph.road_of[ids[1]]: ids = ids.slice(1)
	while ids.size() > 3 and graph.road_of[ids[-1]] != graph.road_of[ids[-2]]: ids = ids.slice(0, -1)
	for k in ids.size():
		var p := star.get_point_position(ids[k])
		var r := graph.road_of[ids[k]]
		if k > 0 and rd[rd.size() - 1] != r and pts.size() > 1 and k < ids.size() - 1:
			# شارع جديد: نمشي لحدي نقطة التقاطع الحقيقية
			var q := pts[pts.size() - 1]
			var d1 := q - pts[pts.size() - 2]
			var d2 := star.get_point_position(ids[k + 1]) - p
			if graph.road_of[ids[k + 1]] == r and d1.length() > 0.5 and d2.length() > 0.5 and absf(sin(d1.angle_to(d2))) > 0.3:
				var x: Variant = Geometry2D.line_intersects_line(q, d1, p, d2)
				if x != null and (x as Vector2).distance_to(q) < 28.0 and (x as Vector2).distance_to(p) < 28.0:
					if (((x as Vector2) - q).dot(d1) < 0.5 or (x as Vector2).distance_to(q) < 5.0) and pts.size() > 2: pts.remove_at(pts.size() - 1); rd.remove_at(rd.size() - 1)
					pts.append(x); rd.append(rd[rd.size() - 1])
					if (p - (x as Vector2)).dot(d2) < 0.5 or p.distance_to(x) < 5.0: continue
		if pts.is_empty() or pts[pts.size() - 1].distance_to(p) > 5.0: pts.append(p); rd.append(r)
	return lane_line(pts, rd, speeds, lap, lane_max, rounding)

## نص الشارع ← خط سواقة. rd: رقم الشارع لكل نقطة، و-1 = درب جنينة (MangoHaul.TRACK)
var u_turn := false                    # آخر خط اتعمل فيهو لفّة كاملة؟
func lane_line(pts: PackedVector2Array, rd: PackedInt32Array, speeds: Dictionary, lap: float, lane_max: float, rounding: float) -> Array:
	u_turn = false
	if pts.size() < 3: return []
	var roads: Array = WorldData.roads
	if rd.has(-1): roads = roads.duplicate(); roads.append(MangoHaul.TRACK)      # roads[-1]
	# مسار اليمين
	var lane := PackedVector2Array()
	var lr := PackedInt32Array()
	for i in pts.size():
		var a := (pts[i] - pts[i - 1]).normalized() if i > 0 else (pts[1] - pts[0]).normalized()
		var b := (pts[i + 1] - pts[i]).normalized() if i < pts.size() - 1 else a
		var off := clampf(float(roads[rd[i]]["hw"]) * lap, 0.5, lane_max)
		if i < pts.size() - 1: off = minf(off, clampf(float(roads[rd[i + 1]]["hw"]) * lap, 0.5, lane_max))
		var na := Vector2(-a.y, a.x)
		if a.dot(b) < -0.7:                                    # آخر الزقاق: لفّة كاملة لمسار الرجعة
			u_turn = true
			for k in 7: lane.append(pts[i] + (na * cos(PI * k / 6.0) + a * sin(PI * k / 6.0)) * off); lr.append(rd[i])
			continue
		var nb := Vector2(-b.y, b.x)
		lane.append(pts[i] + (na + nb) * off / maxf(1.0 + na.dot(nb), 0.6)); lr.append(rd[i])
	# تدوير اللفّات
	var out := PackedVector2Array()
	var hw := PackedFloat32Array()
	var top := PackedFloat32Array()
	for i in lane.size():
		var h: float = roads[lr[i]]["hw"]
		var t: float = speeds.get(roads[lr[i]]["kind"], 7.0)
		t *= Pace.TOWN if t > 2.5 and roads[lr[i]]["kind"] in ["town_street", "lane", "cross_lane"] else Pace.K      # الجمل والكارو بطيئين أصلاً: الزيادة كاملة
		var bend := absf((lane[i] - lane[i - 1]).angle_to(lane[i + 1] - lane[i])) if i > 0 and i < lane.size() - 1 else 0.0
		if bend < 0.2: out.append(lane[i]); hw.append(h); top.append(t); continue
		var ra := minf(rounding, lane[i].distance_to(lane[i - 1]) * 0.48)
		var rb := minf(rounding, lane[i].distance_to(lane[i + 1]) * 0.48)
		var p0 := lane[i] + (lane[i - 1] - lane[i]).normalized() * ra
		var p2 := lane[i] + (lane[i + 1] - lane[i]).normalized() * rb
		for k in 6:
			var u := k / 5.0
			out.append(p0.lerp(lane[i], u).lerp(lane[i].lerp(p2, u), u)); hw.append(h); top.append(t)
	return [out, hw, top]

# ------------------------------------------------------------------ الظهور والاختفاء
## الكاميرا شايفة النقطة دي؟ (جوه الشاشة، وما في حيطة بيناتهم)
func seen(p: Vector3) -> bool:
	var cam: Camera3D = main.cam
	if cam.global_position.distance_to(p) > Quality.fog_end() * 0.97: return false
	if not cam.is_position_in_frustum(p) and not cam.is_position_in_frustum(p + Vector3.UP * 1.6): return false
	return Collision.sight(cam.global_position, p + Vector3.UP * 1.5, 0.0) > 0.97

## آخر حل (يمر من جوه حاجة): بس لو اللاعب ما شايفها، أو محشورة أكتر من most ثانية
func may_ghost(b: TrafficBike, most: float) -> bool:
	if maxf(b.wedged, b.waiting) > most: return true
	return not seen(b.position) and not (is_instance_valid(b.jam) and seen(b.jam.position))

func _seen2(p: Vector2) -> bool: return seen(Vector3(p.x, WorldData.get_height(p.x, p.y), p.y))

func _spawn(anywhere: bool, cls := "moto") -> void:
	_job = []
	if haul and haul.spawn(anywhere, cls): return
	var kd := cls
	if cls == "truck": kd = "lorry" if _rng.randf() < 0.45 else "daffar"
	elif cls == "car": kd = CARS[_rng.randi() % CARS.size()]
	if (cls in COUNTRY or (cls == "karo" and _rng.randf() < 0.35)) and not _ring_route.is_empty():
		var trip := _country_trip(anywhere, cls == "truck")
		if not trip.is_empty(): _job = [2, trip[0], trip, 0, anywhere, kd]; return
	if _ring.is_empty() or cls == "truck": return
	for i in 4:
		var id := _pick(_ring)
		if anywhere:                            # أول ما تصل: في حركة قريبة منك طوالي
			for k in 2:
				var o := _pick(_ring)
				if graph.star.get_point_position(o).distance_squared_to(_at) < graph.star.get_point_position(id).distance_squared_to(_at): id = o
		var p := graph.star.get_point_position(id)
		if not WorldData.in_play(p.x, p.y): continue
		if not anywhere and seen(Vector3(p.x, WorldData.get_height(p.x, p.y), p.y)): continue
		if bikes.any(func(b: TrafficBike) -> bool: return b.flat().distance_to(p) < 25.0): continue
		_job = [0, id, null, 0, anywhere, kd]
		return

func _drop(b: TrafficBike) -> void:
	bikes.erase(b)
	if b == amb: amb = null
	if b.cls == "bus": buses.dropped(b)
	if bikes.size() < 2: _turn_of.clear()
	b.queue_free()

func clear() -> void:
	for b in bikes: b.queue_free()
	if buses: buses.clear()
	bikes.clear(); amb = null; _turn_of.clear(); _herd_age = 0
	_job = []
	_t = 0.0
	_first = true; _at = Vector2(1e9, 0)

func _manage(c: Vector2, dt: float) -> void:
	_vel = _vel.lerp((c - _was) / dt, 0.25) if c.distance_to(_was) < 20.0 else Vector2.ZERO
	_was = c
	if c.distance_to(_at) > 45.0:
		if c.distance_to(_at) > 220.0 and not _first: clear()      # نقلة (بداية من مكان، تحميل حفظ)
		_scan(c)
	var want := wanted()
	var extra := _have()
	for k: String in extra: extra[k] -= want.get(k, 0)
	for b: TrafficBike in bikes.duplicate():
		if b == amb or b.cls in ["bus", "convoy"]: continue
		var d := b.flat().distance_to(c)
		if d > Quality.fog_end() or (d > reach() + 40.0 and not seen(b.position)): _drop(b); continue
		if extra[b.cls] > 0: b.leaving = true
		if b.leaving: extra[b.cls] -= 1
		var gone := d > 120.0 and b.forward().dot(b.flat() - c) > 0.0      # فات وماشي بعيد: مكانو لواحد جاي
		if b.busy and d < 170.0: b.unseen = 0.0; continue      # بتتشحن
		if not (b.leaving or gone or b.left() < 1.0 or b.waiting > 12.0): b.unseen = 0.0; continue
		b.unseen = 0.0 if d < 40.0 or seen(b.position) else b.unseen + dt
		if b.unseen > (6.0 if gone else 1.5): _drop(b)
	if buses: buses.manage(c, dt, _first)
	if convoy: convoy.manage(c)
	if _first:
		_first = false                          # البداية ورا التحميل: كلهم مرة واحدة
		for k: String in want:
			var goal: int = bikes.size() + want[k]
			for i in int(want[k]) * 4:
				if bikes.size() >= goal: break
				_spawn(true, k)
				while not _job.is_empty(): if _work(): _job = []
		_manage_amb(c, dt, true)
	elif _job.is_empty():
		var have := _have()                     # الناقص أكتر أول (وبالقرعة لو متساويين)
		var pick := ""
		var most := 0.0
		for k: String in want:
			var miss: float = want[k] - have.get(k, 0)
			if miss > 0.0 and miss + _rng.randf() > most: most = miss + _rng.randf(); pick = k
		if pick != "": _spawn(false, pick)
	_manage_amb(c, dt, false)

# ------------------------------------------------------------------ منو قدامو؟
## حاجات الموتر لازم يعمل حسابها: [مكان، نصف قطر، هل اللاعب، سرعتها، الموتر نفسو، (زول ماشي: هو البيفسح)]
func _things(c: Vector2) -> Array:
	var pl: Player = main.player
	var out: Array = []
	var r := 0.45
	var vel := Vector2(sin(pl.heading), cos(pl.heading)) * pl.cur_speed()
	if pl.on_moto: r = 0.8 if pl.veh == pl.moto else 1.1; vel = Vector2(sin(pl.veh.heading()), cos(pl.veh.heading())) * pl.veh.v
	elif pl.ride: r = 1.2
	out.append([c, r, true, vel, null])
	if pl.on_moto and pl.veh is Car:                     # العربية طويلة: وشّها وضهرها كمان
		var me: Array = TrafficBike.solids[0]
		for k: float in [1.0, -1.0]: out.append([me[0] + me[1] * (me[2] - 1.0) * k, r, true, vel, null])
	_herd_age -= 1
	if _herd_age <= 0:
		_herd_age = 6
		_herd_things(c, pl)
	out.append_array(_herd)
	for b in bikes: out.append([b.flat(), b.rad, false, b.forward() * b.v, b])
	if walkers: for w in walkers.list: if w.road or (amb and amb.state != "park" and amb.flat().distance_squared_to(w.pos) < 200.0): out.append([w.pos, 0.3, false, w.vel(), null, true])
	return out

## أجسام اللاعب وعربياتو بمقاسها الحقيقي (TrafficBike.solids)
func _solids(c: Vector2) -> void:
	var pl: Player = main.player
	var all: Array = []
	if pl.on_moto: all.append(_body_of(pl.veh))
	elif pl.ride: all.append([c, Vector2(sin(pl.ride.rotation.y), cos(pl.ride.rotation.y)), 1.25, 0.6])
	else: all.append([c, Vector2(0, 1), 0.35, 0.35])
	for v in pl.fleet: if not (pl.on_moto and v == pl.veh): all.append(_body_of(v))
	TrafficBike.solids = all

static func _body_of(v: Motorbike) -> Array:
	var f := Vector2(sin(v.heading()), cos(v.heading()))
	var at := Vector2(v.position.x, v.position.z)
	if v is Car: return [at + f * float((v as Car).q["mid"]), f, (v as Car).q["half"], (v as Car).hw]
	return [at, f, 0.95, 0.4]

## القطيع والموتر الواقف: مرة كل كم نداء بتكفّي
var _herd: Array = []
var _herd_age := 0
func _herd_things(c: Vector2, pl: Player) -> void:
	var out: Array = []
	for v in pl.fleet:
		if pl.on_moto and v == pl.veh: continue
		if v == pl.moto: out.append([Vector2(v.position.x, v.position.z), 0.8, false, Vector2.ZERO, null]); continue
		var q := _body_of(v)                                 # بمقاسها الحقيقي: دواير على طولها
		for k: float in [1.0, 0.33, -0.33, -1.0]: out.append([q[0] + q[1] * (q[2] - q[3]) * k, q[3] + 0.08, false, Vector2.ZERO, null])
	for cm in main.herd.camels:
		if cm != pl.ride and absf(cm.position.x - c.x) < 260.0 and absf(cm.position.z - c.y) < 260.0: out.append([Vector2(cm.position.x, cm.position.z), 1.3, false, Vector2.ZERO, null])
	for g: Dictionary in main.herd.goats:
		var n: Node3D = g["node"]
		if n.visible: out.append([Vector2(n.position.x, n.position.z), 0.45, false, Vector2.ZERO, null])
	_herd = out

## تقاطع أو دخول في صف: دروبهم بتتلاقى؟ البيصل أول يمر، والتاني يقيف قبل النقطة. true = خلاص اتحسب
var _turn_of := {}                     # اتنين ← رقم الأولى بالمرور
func _cross(b: TrafficBike, o: TrafficBike, f: Vector2) -> bool:
	var ib := b.get_instance_id()
	var io := o.get_instance_id()
	var key := Vector2i(int(mini(ib, io) & 0x7fffffff), int(maxi(ib, io) & 0x7fffffff))
	# التقاطع خلص وبقى قدام عربية المندوب في نفس الصف: ينتهي حساب الدور، عشان تقدر تفوتو
	if b.cls == "convoy" and o.forward().dot(f) > 0.97 and (o.flat() - b.flat()).dot(f) > b.half_len + o.half_len: _turn_of.erase(key)
	if o.forward().dot(f) > 0.97 and not _turn_of.has(key): return false      # نفس الصف: الحساب التحت
	if o.path.is_empty(): return false
	var rr := pow(b.wide + o.wide + 0.4, 2)
	for k in b.path.size():
		var p := b.path[k]
		if p.distance_squared_to(o.path[o.path.size() / 2]) > 1600.0: break
		for j in o.path.size():
			if p.distance_squared_to(o.path[j]) > rr: continue
			var db := b.path_s + k * TrafficBike.STEP - b.s - b.half_len      # من قدّامي لحدي نقطة اللقاء
			var dn := o.path_s + j * TrafficBike.STEP - o.s - o.half_len
			var turn := b.path_dir(k).dot(o.path_dir(j))
			if turn < -0.8: return false       # وش لوش
			if not _turn_of.has(key):
				var late_b := db < b.v * b.v / (9.0 * Pace.K) + 0.5      # ما بيلحق يقيف؟ الأولوية ليهو
				var late_o := dn < o.v * o.v / (9.0 * Pace.K) + 0.5
				if b.siren != o.siren and late_b == late_o: _turn_of[key] = ib if b.siren else io
				elif late_b != late_o: _turn_of[key] = ib if late_b else io
				else: _turn_of[key] = ib if maxf(db, 0.0) / maxf(b.v, 1.0) + (0.0 if ib < io else 0.01) < maxf(dn, 0.0) / maxf(o.v, 1.0) else io
			elif _turn_of[key] == io and o.waiting > 0.8 and dn > 0.4: _turn_of[key] = ib       # الأولى واقف لسبب تاني؟ نمر نحن
			if db <= 0.0 and dn > 0.4: _turn_of[key] = ib
			elif dn <= 0.0 and db > 0.4: _turn_of[key] = io
			if _turn_of[key] == io: b.gap = minf(b.gap, maxf(db + 0.3, 0.0))
			else: _body_in_way(b, o)
			return true
	_turn_of.erase(key)
	return o.forward().dot(f) > -0.8 and o.forward().dot(f) < 0.97

## المرور لينا، لكن جسم التاني واقف في دربنا: نقيف قبلو، ما ندخل فيهو (بعد شوية المرور بيبقى ليهو ويطلع)
func _body_in_way(b: TrafficBike, o: TrafficBike) -> void:
	var h := o.forward() * o.half_len
	var c := o.flat()
	var near := pow((b.wide + o.wide) * 0.6 + 0.15, 2)
	for k in b.path.size():
		if b.path[k].distance_squared_to(Geometry2D.get_closest_point_to_segment(b.path[k], c - h, c + h)) > near: continue
		var d := b.path_s + k * TrafficBike.STEP - b.s - b.half_len
		if d > 0.0: b.gap = minf(b.gap, maxf(d - 0.4, 0.0))      # لو لامسين خلاص: يطلع
		return

func _look(b: TrafficBike, things: Array) -> void:
	var p := b.flat()
	var fb := b.forward()                                     # الجسم: ممكن يكون مايل وهو بيلف
	var rb := b.right()
	var f := b.chord(b.s)                                     # الشارع: القرارات بتتقاس منو
	var r := Vector2(-f.y, f.x)
	var mid := b.point(b.s)
	b.plan()
	b.trace_path()
	var see := 4.0 + b.half_len + b.v * 1.2 + b.v * b.v / (5.0 * Pace.K)
	b.gap = INF
	var by_man := b.blocked_by_player
	b.blocked_by_player = false
	var bends := absf(f.angle_to(b.dir_at(b.s + see * 0.5))) > 0.12 or absf(f.angle_to(b.dir_at(b.s + see))) > 0.12
	var goal := 0.0
	var nearest := INF
	var lane := clampf(b.half_here() * b.lap, 0.5, b.lane_max)
	var meet := 0.0                                           # جاي في الوش والشارع ضيّق: كل واحد ياخد طرفو
	var edge := b.half_here() - b.wide + 0.2 - lane
	var aside := false                                        # إسعاف جاي بالسرينة: على جنب
	for t: Array in things:
		var o: TrafficBike = t[4]
		if o != null and o.siren and o != b and absf(o.forward().dot(f)) > 0.7:
			var k: float = (t[0] - p).dot(o.forward()) * -1.0
			if k > -2.0 and k < 38.0 and absf((t[0] - p).cross(f)) < 6.0: aside = true
		if o == b or (o != null and (o.parked or b.ghost > 0.0)): continue      # بص واقف في الموقف: _bodies بيكفّي
		var d: Vector2 = t[0] - p
		var tl: float = t[1]                                # نص طولو على خطنا، ونص عرضو
		var tw: float = t[1]
		if o != null:
			if absf(o.forward().dot(f)) > 0.7: tl = o.half_len; tw = o.wide + 0.15
			else: tl = o.wide + 0.2; tw = o.half_len
		if d.length_squared() > (see + 2.0 + tl) * (see + 2.0 + tl): continue
		var ahead := d.dot(f)
		var vel: Vector2 = t[3]
		if t.size() > 5 and b.waiting < 3.0 and absf(d.dot(rb)) < b.wide + 0.3 and d.dot(fb) > -b.half_len - 0.2 and d.dot(fb) < b.half_len + 1.0:
			b.gap = minf(b.gap, maxf(ahead - b.half_len - 0.5, 0.0))      # زول لاصق في الجسم نفسو (لفّة طويلة، أو دخل من الجنب): يقيف لحدي ما يفسح
		if o != null and _cross(b, o, f): continue
		var base := (t[0] - mid as Vector2).dot(r)          # بعدو من خط السواقة (+ يمين)
		if bends and d.length() > 1.0:                      # لفّة: نقيس بطول الدرب، ما بخط مستقيم
			var best := d.length_squared()
			var m := 0.0
			while m < see:
				m += 0.8
				var q := t[0] - b.point(b.s + m) as Vector2
				if q.length_squared() < best:
					best = q.length_squared()
					var w := b.dir_at(b.s + m)
					ahead = m; base = q.dot(Vector2(-w.y, w.x))
		if ahead < -(tl + b.half_len + 0.9): continue
		var lat := base - b.side_goal          # بالنسبة للمسار البنمشيهو
		var need: float = tw + b.body_w
		var towards := -vel.dot(f)
		if o != null and ahead > 0.0 and o.forward().dot(f) < -0.8 and base < 0.0 and ahead < b.half_len + o.half_len + 6.0 + (b.v + o.v) * 1.6:
			var tight := o.wide + b.wide + 0.3
			if -base < tight + 0.1:
				meet = maxf(meet, clampf(tight + 0.1 + base, 0.0, edge)); b.cap = minf(b.cap, 4.5)
				lat = base - maxf(b.side_goal, meet)
			need = tight
		if t.size() > 5 and ahead > 0.0 and ahead < 3.0 + b.half_len + b.v * 1.6 and absf(lat) < need + 0.9: b.cap = minf(b.cap, 4.0)      # جنب زول ماشي: بالراحة
		# الفايتين في نفس الاتجاه وأسرع مننا ما بيهمّونا
		# عربات المندوب ورا جمل أو كارو: بيفوتوه حتى لو هسه ماشين بسرعتو (b.v نازلة بسببو هو)
		var crawl := b.cls == "convoy" and o != null and o.slow and vel.dot(f) < b.pass_under
		if vel.dot(f) > b.v and ahead > 0.0 and not crawl:
			if o != null and ahead < tl + b.nose + 0.9 and absf(lat) < need: b.cap = minf(b.cap, vel.dot(f) * (0.6 if ahead > (tl + b.half_len) else 0.25))      # لاصقين: الورا يهدا
			elif o == null and not t[2] and ahead < tl + b.nose + 1.0 and absf(lat) < need: b.cap = minf(b.cap, vel.dot(f) * 0.6)      # زول ماشي قدامو في الضيق: وراهو بالراحة
			continue
		if absf(lat) < need and ahead > 0.4:
			var g: float = ahead - tl - b.nose - maxf(towards, 0.0) * 0.8
			if o == null and t.size() < 6 and tw > 0.75 and vel.length() < 0.5: g -= clampf(2.2 * sqrt(maxf(need - absf(base - b.side), 0.0) / (b.slope_max * 0.8)), 0.0, 5.0)      # حاجة واقفة: يقيف بعيد منها بالقدر البيلف فيهو ويفوت
			if g < b.gap:
				b.gap = g - (0.6 if o != null else 0.0)      # بين العربات مسافة تتشاف
				b.blocked_by_player = t[2]
				if o != null and g < 0.0 and b.waiting > 1.2: b.ghost = 2.0      # لمسوا بعض خلاص: يفكّوا بسرعة
		# لسه ما خلّص الزحزحة وهو قرّب: يهدا لحدي ما يفضى الجنب
		var now := absf(base - b.side)
		if now < need and ahead > 0.4 and b.shift_len(need - now) > ahead - tl - b.nose + 0.4:
			var g2: float = ahead - tl - b.nose
			if g2 < b.gap: b.gap = g2; b.blocked_by_player = t[2]
		# بنفوت منو؟ بالشمال أو باليمين، جوه الشارع بس
		# السريعين ما بيفوتوا من بعض (كل واحد في صفو)، إلا الواقف من زمان. الجمل والكارو بيتفات منهم
		var force := o == null and t.size() < 6             # اللاعب والقطيع: يفوتهم حتى لو ضيّق
		var may := o == null or o.left() < 1.0 or o.busy or o.waiting > 3.0 or (o.slow and not b.slow) or b.siren
		if may and o != null and b.cls == "convoy" and o.cls == "convoy": may = false      # ما بيفوتوا بعض: الترتيب بيتلخبط
		if may and ahead < nearest and vel.dot(f) < b.pass_under:
			if absf(base) < need + 0.15:
				nearest = ahead
				var go_r := base + need + 0.25
				var go_l := base - need - 0.25
				var room_r := b.half_here() - b.wide - 0.13 - lane
				var room_l := -(b.half_here() - b.wide - 0.13 + lane)
				var ok_r := go_r <= room_r
				var ok_l := go_l >= room_l
				if (ok_l or (force and ahead < 12.0)) and b.side_goal < -0.05: goal = go_l       # بدا يفوت من جهة: ما يغيّر رأيو في النص
				elif (ok_r or (force and ahead < 12.0)) and b.side_goal > 0.05: goal = go_r
				elif ok_r and (not ok_l or absf(go_r) <= absf(go_l)): goal = go_r
				elif ok_l: goal = go_l
				elif force and b.waiting > 1.5 and minf(go_r - room_r, room_l - go_l) < 1.2: goal = go_r if go_r - room_r < room_l - go_l else go_l      # ضيّق: يطلع من طرف الشارع حبة، والحيطان محسوبة تحت
				else: goal = b.side_goal
	# الفوتة بالشمال: بس لو ما في زول جاي في الاتجاه التاني. لو في، نستنى ورا
	if goal < -0.3 and b.side > goal * 0.6:
		for t: Array in things:
			var o: TrafficBike = t[4]
			if o == null or o == b or o.forward().dot(f) > -0.5: continue
			var d: Vector2 = t[0] - p
			var ahead := d.dot(f)
			if ahead > 0.0 and ahead < 12.0 + (b.half_len + o.half_len) * 1.6 + (b.v + o.v) * 4.0 and absf(d.dot(r) + b.side - goal) < o.wide + 0.15 + b.body_w: goal = 0.0; break
	if aside and absf(goal) < 0.01:
		goal = maxf(0.0, b.half_here() - b.wide - 0.13 - lane)
		b.cap = minf(b.cap, 2.5)
	if b.left() < 26.0 and b.stop_at == INF and not b.cls in ["ambulance", "bus", "convoy"]: meet = maxf(meet, edge)      # آخر مشوارو: يقيف على الجنب، ما في نص الشارع
	if meet > 0.0 and goal > -0.05: goal = maxf(goal, meet)
	# عمود أو شجرة في طرف الشارع
	if absf(goal) < 0.01:
		var m := -0.6
		while m < 3.0 + b.v * 1.1:
			m += 1.1
			var q := b.point(b.s + m)
			var w := Collision.collide(Vector3(q.x, 0, q.y), b.wide + 0.18)
			var push := Vector2(w.x - q.x, w.z - q.y)
			if push.length() > 0.02:
				var w2 := b.dir_at(b.s + m)
				var lat := push.dot(Vector2(-w2.y, w2.x))
				if absf(lat) < 0.3 and push.length() > 0.35: lat = -0.9          # في النص بالظبط: بنفوت من جهة نص الشارع
				goal = clampf(lat * 1.2, -2.2 * lane, 0.8)
				break
	if b.detour_t > 0.0: goal = b.detour
	elif by_man and b.waiting > 3.0 and b.v < 0.15 and b.tried <= 0.0: goal = _way_round(b, things, goal)
	if absf(goal) > 0.3:                                      # الجنب دا فيهو حيطة لاصقة؟ نص المسافة، أو ما يتزحزح
		for k: float in [1.0, 0.7, 0.4, 0.0]:
			if k == 0.0: goal = minf(absf(goal), 0.3) * signf(goal); break
			var free := true
			for m: float in [-0.7, 0.0, 0.7]:
				var q := b.point(b.s + m * b.half_len)
				var w2 := b.dir_at(b.s + m * b.half_len)
				q += Vector2(-w2.y, w2.x) * goal * k
				var w := Collision.collide(Vector3(q.x, 0, q.y), b.wide * 0.85)
				if absf(w.x - q.x) + absf(w.z - q.y) > 0.1: free = false
			if free: goal *= k; break
	b.side_goal = goal
	# ركن حيطة داخل في الخط؟ يتزحزح منو بالقدر البيكفّي بس
	b.nudge_goal = Vector2.ZERO
	for m: float in ([0.0] if b.half_len < 1.2 else [-b.half_len * 0.7, 0.0, b.half_len * 0.8 + b.v * 0.3]):
		var n := b.point(b.s + m + b.v * 0.2) + r * b.side if m >= 0.0 else b.flat() + f * m - b.nudge      # الضهر: مكانو الحقيقي (بيقطع اللفّة)
		var clear := Collision.collide(Vector3(n.x, 0, n.y), b.wide + (0.1 if b.half_len < 1.2 else 0.25))
		var w := (Vector2(clear.x, clear.z) - n).limit_length(1.2)
		if w.length_squared() > b.nudge_goal.length_squared(): b.nudge_goal = w
	# في اللفّة الضهر بيقطع الركن (زي أي عربية طويلة): يوسّع من بدري
	if bends and b.half_len > 1.2:
		var rear := b.rp
		var m := 0.0
		while m < b.half_len * 2.0 + 2.0 + b.v * 0.6:
			m += 0.9
			var fr := b.front(b.s + m, b.side, b.nudge)
			var w := (fr - rear).normalized()
			rear = fr - w * b.wb * 2.0
			for k: float in [-0.75, 0.0]:
				var q := fr - w * b.wb + w * b.half_len * k
				var c := Collision.collide(Vector3(q.x, 0, q.y), b.wide * 0.85 + 0.12)
				var out := Vector2(c.x - q.x, c.z - q.y)
				if out.length_squared() < 1e-4: continue
				out = (b.nudge + out * 1.6).limit_length(1.6)
				if out.length_squared() > b.nudge_goal.length_squared(): b.nudge_goal = out
	_spare_player(b)
	_bodies(b)
	# لاصق ورا حاجة ودايرة يفوتها، وما في مساحة يلف: يرجع شوية وبعدين يطلع، زي أي سواق
	if b.waiting > 1.0 and b.v < 0.15 and b.back <= 0.0 and b.hold <= 0.0 and b.tried <= 0.0 and b.rounds < 3 and absf(b.side_goal - b.side) > 0.3:
		var most := clampf(b.shift_len(absf(b.side_goal - b.side)) - maxf(b.gap, 0.0), 1.0, 6.0)
		var room := _room(b, things, most)
		b.tried = 4.0
		if room > 0.9: b.back = room; b.rounds += 1; backs += 1
	if b.waiting > 1.6 and b.jam and b.tried <= 0.0 and b.back <= 0.0 and b.hold <= 0.0: _unjam(b, things)
	if b.wedged > 11.0 and may_ghost(b, INF) and not b.near.any(func(o: TrafficBike) -> bool: return is_instance_valid(o) and o.thru > 0.0): b.thru = 4.0; b.wedged = 5.0; thrus += 1      # واحد واحد
	if b.thru > 0.0: b.ghost = maxf(b.ghost, 0.5)
	if b.waiting > 4.0 and not b.blocked_by_player: b.ghost = 3.0        # اتنين وقفوا لبعض: ينسو الدور، والأجسام لسه ما بتدخل في بعض
	if b.blocked_by_player and b.waiting > 1.2 and b.waiting < 1.45 and b.engine and not _horn.playing:
		_horn.volume_db = -16.0 - p.distance_to(_at_player()) * 0.4
		_horn.play()

func _at_player() -> Vector2: return Vector2(main.player.pos.x, main.player.pos.z)

## واقف قدام اللاعب من زمان: بندوّر أقرب جنب بيمر منو الجسم كلو، من غير حيطة ولا زول ولا عربية
func _way_round(b: TrafficBike, things: Array, goal: float) -> float:
	for i in 13:
		var c := (i + 1) / 2 * 0.5 * (1.0 if i % 2 == 1 else -1.0)
		if absf(c) > b.half_here() + 1.0: continue
		var free := true
		var m := 0.0
		var keep := b.nudge
		b.nudge = Vector2.ZERO
		while free and m < b.half_len * 2.0 + 5.0:
			m += 0.8
			var p := b.pose(b.s + m, move_toward(b.side, c, m * b.slope_max * 0.7))
			for t: Array in things:
				if t[4] == b: continue
				if t[4] == null and TrafficBike.apart(p[0], p[1], b.half_len, b.wide, t[0], p[1], t[1], t[1]) < 0.2: free = false; break
				if t[4] != null and TrafficBike.apart(p[0], p[1], b.half_len, b.wide, t[0], t[4].forward(), t[4].half_len, t[4].wide) < 0.2: free = false; break
			for k: float in [-0.75, 0.0, 0.75]:
				if not free: break
				var e: Vector2 = p[0] + p[1] * b.half_len * k
				var w := Collision.collide(Vector3(e.x, 0, e.y), b.wide * 0.95)
				if absf(w.x - e.x) + absf(w.z - e.y) > 0.05:
					free = false
		b.nudge = keep
		if free: b.detour = c; b.detour_t = 6.0; b.nudge_goal = Vector2.ZERO; return c
	b.tried = 2.0
	if b.back <= 0.0 and b.rounds < 3:                    # ما في فتحة من هنا: يرجع شوية ويلف من بدري
		var r := _room(b, things, 6.0)
		b.tried = 4.0; b.rounds += 1
		if r > 1.5: b.back = r; b.waiting = 3.0; backs += 1
	return goal

## جسم زول تاني في الدرب البيمشيهو فعلاً؟ يقيف قبلو. (الدور والمسافات فوق، ودي للجسم ذاتو)
func _bodies(b: TrafficBike) -> void:
	b.near.clear()
	b.jam = null
	var far := minf(1.4 + b.v * b.v / 11.0, 14.0)
	for o in bikes:
		if o == b: continue
		var r := b.half_len + o.half_len + 3.0 + far + (b.v + o.v) * 0.4
		if absf(o.position.x - b.position.x) < r and absf(o.position.z - b.position.z) < r: b.near.append(o)
	if b.near.is_empty() or b.back > 0.0 or b.thru > 0.0: return
	var f := b.forward()
	var front: Array[TrafficBike] = []                  # القدّام بس، والباقي ما بيستاهل حساب
	for o in b.near:
		var d := o.flat() - b.flat()
		if d.dot(f) > -b.half_len - o.half_len and d.length() < far + b.half_len + o.half_len + 1.5: front.append(o)
	if front.is_empty(): return
	var m := 0.35
	var was := 0.0
	var sh := [b.side, b.slope]
	var rear := b.rp
	while m < far:
		sh = b.shifted(sh[0], sh[1], b.side_goal, m - was); was = m
		var fr := b.front(b.s + m, sh[0], b.nudge)            # نفس حركة الجسم الحقيقية، خطوة خطوة
		var w := (fr - rear).normalized()
		rear = fr - w * b.wb * 2.0
		var p := [fr - w * b.wb, w]
		for o in front:
			var at := o.flat()
			if o.v > 0.3 and o.forward().dot(f) > 0.5: at += o.forward() * o.v * m / maxf(b.v, 1.0)      # ماشي قدامو
			var g := TrafficBike.apart(p[0] + p[1] * 0.35, p[1], b.half_len + 0.35, b.wide, at, o.forward(), o.half_len, o.wide)
			if g > 0.15 or g > TrafficBike.apart(b.flat() + f * 0.35, f, b.half_len + 0.35, b.wide, o.flat(), o.forward(), o.half_len, o.wide) - 0.01: continue
			b.jam = o
			b.gap = minf(b.gap, m + 0.4)
			return
		m += 0.5 + m * 0.08

## اتنين قفلو على بعض: واحد يرجع لورا لحدي ما يفضى درب التاني، زي الحقيقة. الصغير بيرجع للكبير
const YIELD := {"moto": 0, "rickshaw": 1, "sedan": 2, "pickup": 2, "cruiser": 2, "buffalo": 3, "trike": 4, "daffar": 5, "lorry": 6, "ambulance": 7, "bus": 8, "karo": 9, "camel": 10}
func _unjam(b: TrafficBike, things: Array) -> void:
	var o := b.jam
	if o.parked or o.v > 0.2 or o.back > 0.0 or o.hold > 0.0: return
	if o.jam != b and b.waiting < 4.0: return          # التاني واقف لسبب تاني: نستنى
	b.tried = 2.0; o.tried = 2.0
	var kb: int = YIELD.get(b.kind, 5); var ko: int = YIELD.get(o.kind, 5)
	var first := b if kb < ko or (kb == ko and b.get_instance_id() < o.get_instance_id()) else o
	var other := o if first == b else b
	if _back_off(first, other, things) or _back_off(other, first, things) or b.wedged < 4.0: return
	for a: TrafficBike in [first, other]:               # عقدة من تلاتة: العندو فرقة وراهو يرجع فيها، ولو شوية
		var r := _room(a, things, 8.0)
		if r < 1.0: continue
		a.back = r; a.hold = 4.0; a.waiting = 0.0; backs += 1
		return

func _back_off(a: TrafficBike, o: TrafficBike, things: Array) -> bool:
	var way: Array = []                                 # درب التاني لحدي ما يفوت
	var d := 0.0
	while d < 2.0 * (a.half_len + o.half_len) + 5.0:
		way.append(o.pose(o.s + d, move_toward(o.side, o.side_goal, d * o.slope_max)))
		d += 1.2
	var m := 0.0
	while m < 36.0:
		m += 0.8 if m < 10.0 else 1.6
		var p := a.past_pose(a.s - m)
		if p.is_empty(): return false
		for q in bikes:
			if q == a or q == o: continue
			if TrafficBike.apart(p[0], p[1], a.half_len, a.wide, q.flat(), q.forward(), q.half_len, q.wide) < 0.12:
				if not q.parked and q.v < 0.2 and q.back <= 0.0:              # الورا يرجع أول
					var r := _room(q, things, 7.0)
					if r > 1.5: q.back = r; q.hold = 5.0; a.tried = 1.2; o.tried = 1.2; backs += 1
				return false
		for t: Array in things:
			if t[4] == null and TrafficBike.apart(p[0], p[1], a.half_len, a.wide, t[0], p[1], t[1], t[1]) < 0.3: return false
		for k: float in [-0.75, 0.0, 0.75]:
			var e: Vector2 = p[0] + p[1] * a.half_len * k
			var w := Collision.collide(Vector3(e.x, 0, e.y), a.wide * 0.85)
			if absf(w.x - e.x) + absf(w.z - e.y) > 0.06: return false
		if way.any(func(q: Array) -> bool: return TrafficBike.apart(p[0], p[1], a.half_len, a.wide, q[0], q[1], o.half_len, o.wide) < 0.15): continue
		a.back = m; a.hold = 3.0 + (a.half_len + o.half_len) * 0.7
		a.waiting = 0.0
		o.ghost = 2.5                                    # الدور بقى ليهو
		_turn_of[Vector2i(int(mini(a.get_instance_id(), o.get_instance_id()) & 0x7fffffff), int(maxi(a.get_instance_id(), o.get_instance_id()) & 0x7fffffff))] = o.get_instance_id()
		backs += 1
		return true
	return false

## كم متر فاضية وراهو
func _room(a: TrafficBike, things: Array, most: float) -> float:
	var m := 0.0
	while m < most:
		m += 0.7
		var p := a.past_pose(a.s - m)
		if p.is_empty(): return m - 0.7
		for t: Array in things:
			var q: TrafficBike = t[4]
			if q == a: continue
			var g := TrafficBike.apart(p[0], p[1], a.half_len, a.wide, t[0], p[1], t[1], t[1]) if q == null else TrafficBike.apart(p[0], p[1], a.half_len, a.wide, t[0], q.forward(), q.half_len, q.wide)
			if g < (0.3 if q == null else 0.12) and (q == null or g < TrafficBike.apart(a.flat(), a.forward(), a.half_len, a.wide, t[0], q.forward(), q.half_len, q.wide)): return m - 0.7
		for k: float in [-0.75, 0.0]:
			var e: Vector2 = p[0] + p[1] * a.half_len * k
			var w := Collision.collide(Vector3(e.x, 0, e.y), a.wide * 0.85)
			if absf(w.x - e.x) + absf(w.z - e.y) > 0.06: return m - 0.7
	return m

var backs := 0                         # للاختبار: كم مرة واحد رجع لورا، وكم مرة احتاجو آخر حل (thru)
var thrus := 0

## آخر كلمة: الدرب البيمشيهو الجسم فعلاً (مع زحزحة الحيطة) فيهو اللاعب؟ يقيف قبلو مهما كان، ويستنى
func _spare_player(b: TrafficBike) -> void:
	var t: Array = TrafficBike.solids[0]
	var half: Vector2 = t[1] * maxf(t[2] - t[3], 0.0)
	var far := b.half_len + 1.4 + b.v * 0.5 + b.v * b.v / (7.0 * Pace.K)
	if b.flat().distance_to(t[0]) > far + b.wide + 2.0 + t[2]: return
	var need: float = b.wide + t[3] + 0.15
	var rate := minf(b.slope_max, 1.8 / maxf(b.v, 0.5))
	var m := b.half_len * 0.6
	while m < far:
		var w := b.dir_at(b.s + m)
		var q := b.point(b.s + m) + Vector2(-w.y, w.x) * move_toward(b.side, b.side_goal, rate * maxf(m - b.half_len, 0.0)) + b.nudge
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, t[0] - half, t[0] + half)) < need:
			var room := maxf(m - b.half_len - 0.3, 0.0)
			if room < b.gap: b.gap = room; b.blocked_by_player = true
			return
		m += 0.5

## اللاعب (أو جملو أو موترو) ما بيدخل في موتر ماشي
var parked: Parked                    # مواتر واقفة وحمير مربوطة
func push(p: Vector3, r: float) -> Vector3:
	for b in bikes:
		var dx := p.x - b.position.x
		var dz := p.z - b.position.z
		if absf(dx) > b.half_len + 2.0 or absf(dz) > b.half_len + 2.0: continue
		var f := b.forward()
		var k := clampf(dx * f.x + dz * f.y, -b.half_len, b.half_len)        # أقرب نقطة على طول الموتر
		var e := Vector2(dx - f.x * k, dz - f.y * k)
		var mn := r + b.wide
		var l := e.length()
		if l >= mn: continue
		if l < 0.01: e = b.right(); l = 1.0
		p.x = b.position.x + f.x * k + e.x / l * mn
		p.z = b.position.z + f.y * k + e.y / l * mn
	if parked: p = parked.push(p, r)
	return walkers.push(p, r) if walkers else p

# ------------------------------------------------------------------ كل فريم
func _process(dt: float) -> void:
	if main == null or main.player == null or not main.hud.started: return
	var t0 := Time.get_ticks_usec()
	tick(minf(dt, 0.1))
	us = Time.get_ticks_usec() - t0

func tick(dt: float) -> void:
	var c := _at_player()
	_solids(c)
	_t -= dt
	if _t <= 0.0 and not frozen:
		_t = 0.4
		_manage(c, 0.4)
	elif not _job.is_empty():
		if _work(): _job = []
	var things: Array = []
	for b in bikes:
		if b.parked: continue
		b.think -= dt
		if b.think <= 0.0:
			b.think = 0.12 if b.flat().distance_to(c) < 45.0 else (0.22 if b.owed == 0.0 else 0.35)
			var t0 := Time.get_ticks_usec()
			if things.is_empty(): things = _things(c)
			prof[0] += Time.get_ticks_usec() - t0; t0 = Time.get_ticks_usec()
			_look(b, things)
			prof[1] += Time.get_ticks_usec() - t0
	var lamps: float = WorldClock.lamps
	if bikes.size() > 0 and TrafficBike._glow_mat: TrafficBike._glow_mat.set_shader_parameter("power", smoothstep(0.3, 0.65, lamps))
	# الورا الكاميرا بنحرّكهم مرة كل 3 فريمات (بنفس السرعة)، ما في زول شايفهم
	var cam: Transform3D = main.cam.global_transform
	_turn += 1
	var t1 := Time.get_ticks_usec()
	for i in bikes.size():
		var b := bikes[i]
		if b.parked: continue
		b.owed += dt
		var to := b.position - cam.origin
		if (_turn + i) % 3 != 0 and b.owed < 0.12 and to.dot(cam.basis.z) > 6.0 and to.length_squared() > 400.0: continue
		b.step(b.owed, lamps)
		b.owed = 0.0
	prof[2] += Time.get_ticks_usec() - t1
	_shade()
	_sound(c)

## ضل الملامسة: رسمة واحدة للعربات كلها (ومعاها عربيات اللاعب)
const SHADES := 32
var _mm: MultiMesh
func _shade() -> void:
	if _mm == null:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]: st.set_normal(Vector3.UP); st.add_vertex(Vector3(q.x, 0.02, q.y))
		_mm = MultiMesh.new()
		_mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_custom_data = true
		_mm.mesh = st.commit(); _mm.instance_count = SHADES
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/contact_shadow.gdshader"); m.render_priority = 3      # بعد الشارع (الأسفلت 2)
		var mi := MultiMeshInstance3D.new(); mi.name = "Shade"; mi.multimesh = _mm; mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5))
		add_child(mi)
	var n := 0
	var eye: Vector3 = main.cam.global_position
	for b in bikes:
		if n >= SHADES: break
		if b.position.distance_squared_to(eye) > 4900.0: continue
		_mm.set_instance_transform(n, b.transform); _mm.set_instance_custom_data(n, Color(b.wide, b.half_len, 0.85 if b is TrafficCar else 0.6)); n += 1
	for v in main.player.fleet:
		if n >= SHADES: break
		if v.position.distance_squared_to(eye) > 4900.0 or not v.is_visible_in_tree(): continue
		var k := _body_of(v)
		_mm.set_instance_transform(n, v.transform.translated_local(Vector3(0, 0, float((v as Car).q["mid"]) if v is Car else 0.0))); _mm.set_instance_custom_data(n, Color(k[3], k[2], 0.85 if v is Car else 0.6)); n += 1
	_mm.visible_instance_count = n

## صوت أقرب موترين بس
func _sound(c: Vector2) -> void:
	var a: Array[TrafficBike] = bikes.filter(func(b: TrafficBike) -> bool: return b.engine and b.flat().distance_squared_to(c) < 3600.0)
	a.sort_custom(func(x: TrafficBike, y: TrafficBike) -> bool: return x.flat().distance_squared_to(c) < y.flat().distance_squared_to(c))
	var loud := 0.0
	if amb and amb.siren and main.hud.started:
		var away := amb.flat() - c
		var far := away.length()
		loud = 0.30 / (1.0 + far * far / 1600.0) * (1.0 - smoothstep(130.0, 180.0, far))
		_siren.pitch_scale = clampf(1.0 - amb.forward().dot(away / maxf(far, 1.0)) * amb.v / 340.0, 0.9, 1.1)
	if loud > 0.001:
		_siren.volume_db = linear_to_db(loud)
		if not _siren.playing: _siren.play()
	elif _siren.playing: _siren.stop()
	for i in _snd.size():
		var p := _snd[i]
		if i >= a.size() or not main.hud.started:
			if p.playing: p.stop()
			continue
		var d := a[i].flat().distance_to(c)
		var vol := 0.34 * a[i].loud / (1.0 + d * d / 60.0) * (1.0 - smoothstep(40.0, 60.0, d))
		p.volume_db = linear_to_db(maxf(vol, 0.0005))
		p.pitch_scale = (0.75 + fmod(a[i].v / Pace.K, 4.5) * 0.12 + a[i].v / Pace.K * 0.035) * a[i].pitch
		if not p.playing: p.play(_rng.randf() * 0.2)
