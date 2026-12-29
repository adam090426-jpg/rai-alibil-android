class_name MangoHaul
extends RefCounted
## شحن المانجو في الموسم (المرحلة 4 من docs/MANGO_RESEARCH.md). كلام صاحب اللعبة: الدفارات واللواري لبرّه المدينة،
## والكوارو والتكاتك لجوّه (السوق)، بالكراتين، والعربات بتجي في الموسم بس، بتشيل وتمشي. الخريف (شهر 9) خُمس الصيف.
## ما عندو عربات زيادة: بيقول لـ traffic.gd أي واحدة من الوسايل الموجودة تكون عربية مانجو، وبيديها دربها.
##   جنب طاقم شغال: بتدخل بدرب الجنينة فاضية، بتقيف جنب الطاقم تتشحن، وبتمرق من الناحية التانية.
##   في الشوارع: مليانة من الجنينة لطرف الخريطة، أو فاضية جاية عليها، وكارو أو تكتك ماشي السوق.
## ما في شي محفوظ، والخريطة ما اتغيرت: الدروب هي شوارع الخريطة + دروب الجناين نفسها.

## وين درب الجنينة بيلاقي الشارع: [نقطة في الدرب، نقطة الشارع]. الحزام ما ليهو شارع لاصق فيهو:
## الوصلة خلا فاضي (150-260 م، اتقاست: ما فيها خور ولا حيطة)، والعربية بتقطعها على مهلها.
const GATES := {
	"osm_way_314025883": [[Vector2(-1491, 1619), Vector2(-1491, 1618)], [Vector2(-1570, 2163), Vector2(-1569, 2163)], [Vector2(-1901, 1261), Vector2(-1901, 1261)]],
	"osm_way_1344055557": [[Vector2(-7561, -5836), Vector2(-7377, -5954)], [Vector2(-2770, 249), Vector2(-2550, 118)]],
	"osm_way_1344058943": [[Vector2(-1496, 2831), Vector2(-1489, 2834)], [Vector2(-1806, 2694), Vector2(-1797, 2694)]]}
const NEAR_TOWN := ["osm_way_314025883", "osm_way_1344058943"]      # الكارو والتكتك من ديل بس، الحزام بعيد
const STEP := 10.0
const TRACK := {"hw": 1.6, "kind": "orchard"}                       # درب الجنينة، والوصلة في الخلا
const PACE := {"truck": 2.8, "karo": 1.5, "trike": 3.0, "rickshaw": 3.0}
const FILL := {"lorry": 55.0, "daffar": 42.0, "karo": 20.0, "trike": 18.0, "rickshaw": 12.0}      # ثواني الشحن
const ROAD := {"truck": 0.6, "karo": 0.45, "trike": 0.5, "rickshaw": 0.25}      # في الموسم: نسبة الشايلين مانجو في درب الجناين

class Orchard:
	var id := ""
	var star := AStar2D.new()
	var ends: Array = []                 # [نقطة في star، نقطة الشارع (أو -1 = آخر درب)]
	var outs: Array[PackedInt64Array] = []      # من الباب لطرف الخريطة
	var market := PackedInt64Array()

var T: Traffic
var G: AStar2D
var all: Array[Orchard] = []
var _exits := PackedInt64Array()
var _trips: Array = []                   # [النقط، للسوق؟]
var _on := {}                            # نقطة شارع ← [رقم المشوار، مكانها فيهو، ...]
var ring := PackedInt32Array()           # نقاط المشاوير دي حوالين اللاعب
var ms := 0

func _init(t: Traffic) -> void:
	T = t; G = t.graph.star
	var t0 := Time.get_ticks_msec()
	for r in T._routes:
		var p := G.get_point_position(r[0])
		if not WorldData.in_play(p.x, p.y): _exits.append(r[0])
	for e: Dictionary in WorldData.planted:
		if GATES.has(e["id"]): all.append(_orchard(e))
	ms = Time.get_ticks_msec() - t0
	print("mango trips %d, %d exits, %d ms" % [_trips.size(), _exits.size(), ms])

func _orchard(e: Dictionary) -> Orchard:
	var o := Orchard.new()
	o.id = e["id"]
	var cells := {}
	for l: PackedVector2Array in e["tracks"]:
		var prev := -1
		for p in WorldData.densify(l, STEP):
			var id := o.star.get_available_point_id() if prev < 0 else prev + 1
			o.star.add_point(id, p)
			if prev >= 0: o.star.connect_points(prev, id)
			var c := Vector2i((p / 16.0).floor())
			for i in 9:
				for q: int in cells.get(c + Vector2i(i % 3 - 1, i / 3 - 1), []):
					if q != prev and o.star.get_point_position(q).distance_squared_to(p) < 49.0: o.star.connect_points(q, id)
			if not cells.has(c): cells[c] = []
			cells[c].append(id)
			prev = id
	for g: Array in GATES[o.id]: o.ends.append([o.star.get_closest_point(g[0]), G.get_closest_point(g[1])])
	var tips := o.star.get_point_ids()
	for id in tips: if o.star.get_point_connections(id).size() == 1 and not o.ends.any(func(q: Array) -> bool: return q[0] == id): o.ends.append([id, -1])
	var gate: int = o.ends[0][1]
	for x in _exits:
		var p := G.get_id_path(gate, x)
		if p.size() > 40: o.outs.append(p); _trip(p, false)
	if o.id in NEAR_TOWN and not T._shop.is_empty():
		o.market = G.get_id_path(gate, T._shop[T._shop.size() / 2])
		_trip(o.market, true)
	return o

func _trip(p: PackedInt64Array, market: bool) -> void:
	var k := _trips.size()
	_trips.append([p, market])
	for i in p.size():
		if not _on.has(p[i]): _on[p[i]] = PackedInt32Array()
		_on[p[i]].append(k); _on[p[i]].append(i)

func scan() -> void:
	ring.clear()
	for id in T._ring: if _on.has(id): ring.append(id)

# ------------------------------------------------------------------ متين وكم
## 1 في موسم الصيف، 0.2 في الخريف، 0 برّه الموسم وفي المطر
static func share() -> float:
	if WorldClock.rain > 0.3: return 0.0
	var k := OrchardCrew.in_season(WorldClock.month)
	return 0.0 if k <= 0.0 else (1.0 if k >= OrchardCrew.PART else 0.2)

## في الخريف: ساعة من كل خمسة فيها عربية (ثابتة لليوم والساعة، ما بتتغير كل نص ثانية)
static func _luck(slot: int) -> bool:
	return share() >= 1.0 or (share() > 0.0 and WorldData._hash(WorldClock.day * 31 + slot * 7, int(WorldClock.hour) * 13 + 5) < 0.2)

## الطواقم الشغالة هسه الممكن عربية تقيف جنبها: [الطاقم، الجنينة، نقطة الدرب]
func docks() -> Array:
	var out := []
	if share() <= 0.0 or OrchardCrew.shift(WorldClock.hour, WorldClock.rain) != OrchardCrew.WORK: return out
	for w: OrchardCrew.Crew in T.main.crew.crews:
		if _mine(w) and not MangoTrade.waiting(str(OrchardOwners.at(w.tree.x, w.tree.y).get("id", ""))): continue      # جنينتك: العربية بتجي بعد ما تتفق مع تاجر
		if w.state == OrchardCrew.WORK and w.dock.is_empty(): w.dock = _dock(w)
		if w.state == OrchardCrew.WORK and w.dock[0] >= 0: out.append([w, all[w.dock[0]], w.dock[1]])
	return out

static func _mine(w: OrchardCrew.Crew) -> bool: return Groves.owned(str(OrchardOwners.at(w.tree.x, w.tree.y).get("id", "")))

## أقرب نقطة في درب الجنينة لكراتين الطاقم، لو الشيّال بيصلها من غير شجرة في النص
func _dock(w: OrchardCrew.Crew) -> Array:
	var e: Variant = WorldData.orchard_at(w.tree.x, w.tree.y)
	for i in all.size():
		if e == null or all[i].id != e["id"]: continue
		var id := all[i].star.get_closest_point(w.stack)
		var p := all[i].star.get_point_position(id)
		var far := p.distance_to(w.stack)
		if far > 30.0: break
		var clear := true
		for k in range(2, int(far) - 2): clear = clear and not OrchardCrew._blocked(w.stack.lerp(p, k / far), 0.35)
		if clear: return [i, id]
	return [-1, -1]

## نفس السقف بتاع الشوارع: عربات المانجو بتاخد مكان غيرها، ما زيادة عليهم
func tweak(want: Dictionary, room: int) -> void:
	if share() <= 0.0 or room <= 0: return
	var here := docks()
	if not here.is_empty():
		var town: bool = here.any(func(d: Array) -> bool: return d[1].id in NEAR_TOWN)
		if _luck(0) or here.any(func(d: Array) -> bool: return _mine(d[0])): want["truck"] = maxi(want.get("truck", 0), 2 if share() >= 1.0 and here.size() > 1 and not town and Quality.tier > Quality.LOW else 1)
		if town and _luck(1): var c := _small(); want[c] = maxi(want.get(c, 0), 1)
	elif not ring.is_empty() and T._ring.size() > 24:
		if _luck(2) and Traffic.truck_time(WorldClock.hour, 0.0) > 0.5: want["truck"] = maxi(want.get("truck", 0), 1)
	var sum := 0
	for k: String in want: sum += want[k]
	for least in [1, 0]:
		for k: String in ["car", "moto", "camel", "rickshaw", "trike", "karo"]:
			while sum > room and want.get(k, 0) > least: want[k] -= 1; sum -= 1

## كارو ولا تكتك؟ بالساعة، عشان التنين يتشافو
static func _small() -> String: return ["trike", "karo", "rickshaw"][(int(WorldClock.hour) + WorldClock.day) % 3]

# ------------------------------------------------------------------ مشوار جديد
## true = عملنا مشوار مانجو (T._job)، false = خلي المرور العادي يتصرف
func spawn(anywhere: bool, cls: String) -> bool:
	var k := share()
	if k <= 0.0 or not ROAD.has(cls): return false
	var kd: String = cls if cls != "truck" else ("lorry" if T._rng.randf() < 0.45 else "daffar")
	var here := docks() if T._vel.length() < 11.0 else []      # اللاعب سايق بسرعة: ما بيشوف شحن، وما نشغّل المعالج
	here.shuffle()
	for d: Array in here:
		if cls != "truck" and (not d[1].id in NEAR_TOWN or _mine(d[0])): continue
		if is_instance_valid(d[0].truck) and not d[0].truck.is_queued_for_deletion(): continue
		if _load_trip(d, cls, kd, anywhere): return true
	if ring.is_empty() or T._rng.randf() > ROAD[cls] * k: return false
	return _road_trip(anywhere, cls, kd)

## عربية ماشة في الشارع: من الجنينة مليانة، أو جاية عليها فاضية
func _road_trip(anywhere: bool, cls: String, kd: String) -> bool:
	var c := T._at + (T._vel * 10.0).limit_length(90.0)
	for i in 8:
		var id := T._pick(ring)
		var p := G.get_point_position(id)
		if not WorldData.in_play(p.x, p.y) or (not anywhere and T._seen2(p)): continue
		if T.bikes.any(func(b: TrafficBike) -> bool: return b.flat().distance_to(p) < 20.0): continue
		var on: PackedInt32Array = _on[id]
		var j := (T._rng.randi() % (on.size() / 2)) * 2
		var trip: Array = _trips[on[j]]
		if trip[1] == (cls == "truck"): continue
		var full: bool = trip[1] or T._rng.randf() < 0.6
		var way: PackedInt64Array = (trip[0] as PackedInt64Array).slice(on[j + 1]) if full else (trip[0] as PackedInt64Array).slice(0, on[j + 1] + 1)
		if not full: way.reverse()
		if way.size() < 12: continue
		for m in mini(24, way.size()):
			if G.get_point_position(way[m]).distance_to(c) < 65.0:
				T._job = [2, way[0], way.slice(0, 220), 0, anywhere, kd, {"load": 1.0 if full else 0.0}]
				return true
	return false

## بتدخل من ناحية، تقيف جنب الطاقم، وتمرق من الناحية التانية (ما بتلف في درب ضيق)
func _load_trip(d: Array, cls: String, kd: String, anywhere: bool) -> bool:
	var o: Orchard = d[1]
	var by := {}                             # الجيران: كل نواحي الدرب من هنا
	for e: Array in o.ends:
		var p := o.star.get_id_path(d[2], e[0])
		if p.size() < (2 if e[1] >= 0 else 9): continue
		var good := (1000.0 if e[1] >= 0 else 0.0) - p.size() + T._rng.randf() * 60.0
		if not by.has(p[1]) or by[p[1]][0] < good: by[p[1]] = [good, p, e[1]]
	if by.size() < 2: return false
	var sides := by.values()
	sides.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	if cls != "truck" and sides[0][2] < 0: return false
	# الخارجة على باب أحسن، والداخلة من الناحية التانية. لو اللاعب شايف الناحية دي: بالعكس
	return _through(d, cls, kd, anywhere, sides[1], sides[0]) or (cls == "truck" and _through(d, cls, kd, anywhere, sides[0], sides[1]))

func _through(d: Array, cls: String, kd: String, anywhere: bool, from: Array, away: Array) -> bool:
	var o: Orchard = d[1]
	var pts := PackedVector2Array()
	var rd := PackedInt32Array()
	# الداخلة: من جنب اللاعب بمسافة، ما من آخر الدنيا
	var back := _side(o, from, false, "")
	var c: Vector2 = T._at_player()
	var cut := -1
	for i in range(4, back[0].size()):
		var p: Vector2 = back[0][i]
		var far := p.distance_to(c)
		if not anywhere and far > 215.0: break
		if anywhere or (far > 62.0 and i > 6 and not T._seen2(p)):
			cut = i
			if i > (8 if anywhere else 13): break
	if cut < 0: return false
	for i in range(cut, 0, -1): pts.append(back[0][i]); rd.append(back[1][i])
	T._job = [5, pts, rd, 0, anywhere, kd, {"load": 0.0, "crew": d[0], "dock": o.star.get_point_position(d[2]), "cls": cls, "away": [o, away]}]
	return true

## الخطوة 5: باقي الدرب بعد الشحن (براها في فريم)
func finish(job: Array) -> void:
	var m: Dictionary = job[6]
	var on := _side(m["away"][0], m["away"][1], true, "market" if m["cls"] != "truck" else "")
	job[1].append_array(on[0]); job[2].append_array(on[1])
	job[0] = 4

## من المحطة لي برّه: درب الجنينة، وبعدو الشارع لو في باب. [النقط، رقم الشارع أو -1]
func _side(o: Orchard, way: Array, out: bool, to: String) -> Array:
	var pts := PackedVector2Array()
	var rd := PackedInt32Array()
	for id: int in way[1]: pts.append(o.star.get_point_position(id)); rd.append(-1)
	if way[2] < 0 or pts.size() * STEP > 420.0: return [pts, rd]
	var goal := T._shop[T._shop.size() / 2] if to == "market" else (_exits[(WorldClock.day + int(WorldClock.hour)) % _exits.size()] if not _exits.is_empty() else T._shop[0])
	var ids := _road(way[2], goal)
	var a := pts[-1]
	var b := G.get_point_position(way[2])
	for k in range(1, int(a.distance_to(b) / 14.0)): pts.append(a.lerp(b, k * 14.0 / a.distance_to(b))); rd.append(-1)
	for id in ids.slice(0, 200 if out else 26): pts.append(G.get_point_position(id)); rd.append(T.graph.road_of[id])
	return [pts, rd]

## أقصر درب في الشوارع من الباب: بيتحسب مرة (5-8 ms) وبيتحفظ في الذاكرة
var _roads := {}
func _road(from: int, to: int) -> PackedInt64Array:
	var k := Vector2i(from, to)
	if not _roads.has(k): _roads[k] = G.get_id_path(from, to)
	return _roads[k]

## الخطوة 4 من traffic._work: النقط ← خط سواقة
func line(job: Array) -> Array:
	var pts := PackedVector2Array()
	var rd := PackedInt32Array()
	for i in job[1].size():
		if pts.is_empty() or pts[-1].distance_to(job[1][i]) > 5.0: pts.append(job[1][i]); rd.append(job[2][i])
	var kd: String = job[5]
	var big := kd in ["lorry", "daffar"]
	var speeds: Dictionary = (TrafficCar.KINDS[kd]["top"] as Dictionary).duplicate()
	speeds["orchard"] = PACE[job[6]["cls"]]
	return T.lane_line(pts, rd, speeds, 0.45, 2.6 if big else 2.4, 8.0 if big else Traffic.ROUND)

## العربية اتعملت: وين تقيف، وكم زمن الشحن
func dress(b: TrafficCar, m: Dictionary, anywhere: bool) -> bool:
	if not m.has("dock"): return true
	var best := INF
	var at := 0.0
	var q := 0.0
	while q < minf(b.length(), 420.0):
		var far := b.point(q).distance_squared_to(m["dock"])
		if far < best: best = far; at = q
		q += 2.0
	if best > 36.0 or at < 12.0: return false
	b.stop_at = at; b.load_s = FILL[b.kind]
	if anywhere:                             # أول ما تصل: واقفة خلاص، ونصها مليان
		b.set_line(b.line, b.half, b.top, at - 0.1)
		b.load = T._rng.randf_range(0.2, 0.6)
		for q2 in b._bodies: q2.set_instance_shader_parameter("load", b.load)
	m["crew"].truck = b
	return true
