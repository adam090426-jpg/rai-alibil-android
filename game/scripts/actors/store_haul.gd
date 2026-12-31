class_name StoreHaul
extends RefCounted
## عربات مندوب التاجر (core/stores.gd): بتجي من طرف الخريطة، تقيف في مكان اللقاء على جنب، تمشي المخزن، تتشحن، وتطلع.
## كلها خط سواقة واحد على شوارع الخريطة نفسها. بعيد من اللاعب: رقم واحد (m = كم متر مشت أول عربية). قريب: عربيات مرور
## عادية (TrafficCar) في traffic.bikes، محسوبة من نفس السقف. ما في فيزياء زيادة.

## المندوب مستعجل، والدرب فاضي قدامو: أسرع شوية من لواري المرور جوه الأحياء
const SPEED := {"arterial": 13.0, "connector": 12.0, "outskirt_track": 9.0, "town_street": 8.5, "lane": 3.5}
const GAP := 8.8                         # من عربية للوراها
const PACE := 12.0                       # م/ث وهي بعيدة
const IN_N := 60                         # آخر كم نقطة شارع (12 م) من الدرب الجاي

class Truck:
	var b: TrafficCar
	var k := 0

var T: Traffic
var G: AStar2D
var line := []                           # [نقط، نص العرض، السرعة]
var cum := PackedFloat32Array()
var s_meet := 0.0
var s_store := 0.0
var start := 0.0
var meet_at := Vector2.ZERO              # المندوب واقف هنا
var cars: Array[Truck] = []
var gone: Array[TrafficCar] = []         # خلّصت وطالعة
var crews: Array[OrchardCrew.Crew] = []
var ms := 0
var _key := ""
var _fit := []
var _hid := 0.0
var _held := 0.0

func _init(t: Traffic) -> void: T = t; G = t.graph.star; t.convoy = self

# ------------------------------------------------------------------ الدرب
func plan(d: Dictionary) -> void:
	if d.is_empty(): return
	var key := "%s %d %d" % [d["store"], d["meet"], d["n"]]
	if key == _key: return
	_key = key; drop()
	var t0 := Time.get_ticks_msec()
	_fit = Stores.trucks(d["n"])
	var f := Stores.of(d["store"])
	route(Stores.meet_pos(d["meet"]), Stores.gate(f), _exit(int(d["who"])))
	ms = Time.get_ticks_msec() - t0

func _exit(who: int) -> int:
	var l := T.haul._exits if T.haul else PackedInt64Array()
	return l[who % l.size()] if not l.is_empty() else G.get_closest_point(Vector2(-9300, -8200))

func _node(p: Vector2) -> int:             # أقرب نقطة شارع واسع
	var best := -1; var bd := INF
	for id in G.get_point_ids():
		var d := G.get_point_position(id).distance_squared_to(p)
		if d < bd and WorldData.roads[T.graph.road_of[id]]["hw"] >= 3.0 and G.get_point_connections(id).size() == 2 and not _inside(G.get_point_position(id)): bd = d; best = id
	return best
static func _inside(p: Vector2) -> bool:
	return WorldData.rect_sd(p.x, p.y, WorldData.market) < 3.0 or WorldData.market_parts.any(func(q: Dictionary) -> bool: return WorldData.rect_sd(p.x, p.y, q) < 1.0)

## من غير ما نرجع على دربنا (اللوري ما بيلف في نص الشارع)، إلا لو ما في درب تاني قريب
func _path(a: int, b: int, not_by: int) -> PackedInt64Array:
	var free := G.get_id_path(a, b)
	if not_by < 0 or not free.has(not_by): return free
	G.set_point_disabled(not_by, true)
	var p := G.get_id_path(a, b)
	G.set_point_disabled(not_by, false)
	return p if p.size() > 1 and p.size() < free.size() + 90 else free

func route(meet: Vector2, gate: Vector2, exit: int) -> void:
	var m := _node(meet)
	var z := G.get_closest_point(gate)
	var way := T.graph.road_of[z]
	# ناحية المخزن تكون على يمين العربية: العتّالة ما بيقطعو الشارع
	var pre := -1; var post := -1
	for q in G.get_point_connections(z):
		if T.graph.road_of[q] != way: continue
		var a := (G.get_point_position(z) - G.get_point_position(q)).normalized()
		if Vector2(-a.y, a.x).dot(gate - G.get_point_position(z)) > 0.0: pre = q
		else: post = q
	var from := G.get_id_path(exit, m)
	from = from.slice(maxi(0, from.size() - IN_N))
	if pre < 0: pre = post; post = -1
	var mid := _path(m, pre, from[-2] if from.size() > 1 else -1)
	if mid.has(z) and mid.size() > 2:                 # بيصل من الناحية التانية: نلف من شارع تاني لو في
		G.set_point_disabled(z, true)
		var p := G.get_id_path(m, pre)
		G.set_point_disabled(z, false)
		if p.size() > 1 and p.size() < mid.size() + 90: mid = p
		else: mid = mid.slice(0, mid.find(z))
	var ids := from.duplicate()
	ids.append_array(mid.slice(1))
	if ids[-1] != z: ids.append(z)
	var out := _path(z, exit, ids[-2])
	ids.append_array(out.slice(1, 200))
	line = T.drive_line(ids, SPEED, 0.45, 2.6, 8.0)
	_measure()
	var n := _fit.size()
	start = (n - 1) * GAP + 6.0
	s_store = _closest(gate, true) + (n - 1) * GAP * 0.5
	s_meet = _straight(_closest(G.get_point_position(m), false), n)
	s_meet = clampf(s_meet, start + 4.0, s_store - 30.0)
	_aside(s_store, n); _aside(s_meet, n)
	var p := at(s_meet + 1.6)
	meet_at = p[0] + Vector2(-p[1].y, p[1].x) * 2.3

func _measure() -> void:
	var l: PackedVector2Array = line[0]
	cum.resize(l.size()); cum[0] = 0.0
	for i in range(1, l.size()): cum[i] = cum[i - 1] + l[i].distance_to(l[i - 1])

## [المكان، الاتجاه] بعد s متر
func at(s: float) -> Array:
	var i := clampi(cum.bsearch(s) - 1, 0, cum.size() - 2)
	var a: Vector2 = line[0][i]; var b: Vector2 = line[0][i + 1]
	return [a.lerp(b, clampf((s - cum[i]) / maxf(cum[i + 1] - cum[i], 0.001), 0.0, 1.0)), (b - a).normalized()]

func _closest(p: Vector2, last: bool) -> float:
	var best := 0.0; var bd := INF
	var s := 0.0
	while s < cum[-1]:
		var d: float = (at(s)[0] as Vector2).distance_to(p)
		if d < bd - 0.01 or (last and d < bd + 0.3): bd = d; best = s
		s += 1.0
	if last: return best
	s = 0.0                                          # أول مرة: الدرب ممكن يفوت من هنا مرتين
	while (at(s)[0] as Vector2).distance_to(p) > bd + 1.5: s += 1.0
	return s

## حتة عديلة قريبة، ما تقاطع
func _straight(s: float, n: int) -> float:
	var best := s; var bs := INF
	for o: float in [0.0, 12.0, -12.0, 24.0, -24.0, 36.0, -36.0, 48.0, -48.0]:
		var a: Vector2 = at(s + o + 9.0)[1]
		var bend := 0.0
		var q := s + o - (n - 1) * GAP - 9.0
		while q < s + o + 9.0: bend = maxf(bend, absf(a.angle_to(at(q)[1]))); q += 3.0
		var v := bend * 100.0 + absf(o) * 0.12
		if v < bs: bs = v; best = s + o
	return best

## عند المحطة العربيات بتقيف على جنب الشارع، والمرور يفوت
func _aside(s: float, n: int) -> void:
	var a := s - (n - 1) * GAP - 16.0
	var b := s + 14.0
	var l := PackedVector2Array(); var hw := PackedFloat32Array(); var tp := PackedFloat32Array()
	var pts: PackedVector2Array = line[0]
	for i in pts.size():
		if cum[i] <= a or cum[i] >= b: l.append(pts[i]); hw.append(line[1][i]); tp.append(line[2][i])
		if i == pts.size() - 1 or cum[i + 1] <= a or cum[i] >= b: continue
		var q := maxf(a, cum[i])
		while q < minf(b, cum[i + 1]):
			var p := at(q + 0.001)
			var h: float = line[1][i]
			var off := clampf(h + 0.45 - 1.2 - clampf(h * 0.45, 0.5, 2.6), 0.0, 1.3) * smoothstep(a, a + 13.0, q) * (1.0 - smoothstep(b - 10.0, b, q))
			l.append(p[0] + Vector2(-p[1].y, p[1].x) * off); hw.append(h); tp.append(minf(line[2][i], 6.0))
			q += 3.0
	line = [l, hw, tp]
	_measure()

# ------------------------------------------------------------------ الحركة
func _ok(b: TrafficCar) -> bool: return is_instance_valid(b) and not b.is_queued_for_deletion()
func lead() -> TrafficCar:
	for t in cars: if t.k == 0 and _ok(t.b): return t.b
	return null
func count() -> int: return cars.size() + gone.size()

## كم متر مشت أول عربية بعد dt. to = المحطة الجاية
func move(d: Dictionary, dt: float, to: float) -> float:
	var b := lead()
	if b:
		_held = _held + dt if b.v < 0.1 and to - b.s < 14.0 else 0.0      # ناس أو عربية قدامو: وصل برضو
		return to if _held > 5.0 or (b.v <= 0.1 and to - b.s <= 1.2) else minf(b.s, to)
	return minf(float(d["m"]) + PACE * dt, to)

func show(d: Dictionary, dt: float) -> void:
	var c := T._at_player()
	var leg: int = d["leg"]
	cars.assign(cars.filter(func(t: Truck) -> bool: return _ok(t.b)))
	if leg == Stores.WAIT: drop(); return
	var to: float = s_meet if leg <= Stores.MEET else s_store
	for t: Truck in cars.duplicate():
		var far := t.b.flat().distance_to(c)
		t.b.stop_at = to - t.k * GAP
		if t.b.wedged > 13.0 or t.b.waiting > 14.0: t.b.thru = maxf(t.b.thru, 1.5)       # زحمة ما انفكّت
		if far > Quality.fog_end() or (far > T.reach() + 40.0 and not T.seen(t.b.position)): cars.erase(t); T._drop(t.b)
	var near := minf(T.reach(), Quality.fog_end() - 15.0)
	for k in _fit.size():
		if cars.any(func(t: Truck) -> bool: return t.k == k): continue
		if k > 0 and lead() == null and leg != Stores.LOADING: break                       # أول عربية بتحدد الباقي
		var s: float = (lead().s if lead() else float(d["m"])) - k * GAP
		if s < 5.0: continue
		var p: Vector2 = at(s)[0]
		if p.distance_to(c) > near: continue
		if T._seen2(p) and p.distance_to(c) < 150.0 and _hid < 5.0: _hid += dt; continue
		var clash := T.bikes.filter(func(o: TrafficBike) -> bool: return o.flat().distance_to(p) < 5.0 + o.half_len)
		if not clash.is_empty():
			for o: TrafficBike in clash: if o.cls != "bus" and o.cls != "convoy" and o != T.amb and not T.seen(o.position): T._drop(o)
			continue
		_spawn(k, s, to, d)
	if cars.size() == _fit.size(): _hid = 0.0
	_porters(d, leg)

func _spawn(k: int, s: float, to: float, d: Dictionary) -> void:
	var b := TrafficCar.new(int(d["name"]) * 7 + k * 13 + 3, _fit[k][0], 0.0)
	b.cls = "convoy"; b.speed_k = 1.0; b.load_s = 1e9
	b.set_line(line[0], line[1], line[2], s)
	b.stop_at = to - k * GAP
	if b.stop_at - s > 25.0: b.v = b.top[b._seg] * 0.7
	var t := Truck.new(); t.b = b; t.k = k
	T.add_child(b); T.bikes.append(b); cars.append(t)

## frac = كم خلص من الشحن
func loaded(frac: float) -> float:
	for t in cars: if _ok(t.b): _fill(t, frac)
	return frac
func _fill(t: Truck, frac: float) -> void:
	t.b.load = minf(frac * _fit[t.k][1] / float(Stores.CAPS[_fit[t.k][0]]), 0.999)
	for q in t.b._bodies: q.set_instance_shader_parameter("load", t.b.load)

func leave() -> void:
	for t in cars:
		if not _ok(t.b): continue
		_fill(t, 1.0); t.b.stop_at = INF; t.b.busy = false; gone.append(t.b)
	cars.clear(); _off(); _key = ""

func drop() -> void:
	for t in cars: if _ok(t.b): T._drop(t.b)
	cars.clear(); _off()

## الطالعة: بتختفي لما تبعد (traffic._manage)
func manage(c: Vector2) -> void:
	for b: TrafficCar in gone.duplicate():
		if not _ok(b): gone.erase(b); continue
		var far := b.flat().distance_to(c)
		if b.wedged > 13.0: b.thru = maxf(b.thru, 1.5)
		if far > Quality.fog_end() or b.left() < 1.0 or (far > T.reach() + 40.0 and not T.seen(b.position)): gone.erase(b); T._drop(b)

# ------------------------------------------------------------------ العتّالة: اتنين لكل عربية، من باب المخزن
func _porters(d: Dictionary, leg: int) -> void:
	var crew: OrchardCrew = T.main.get("crew")
	if crew == null: return
	var f := Stores.of(d["store"])
	if leg < Stores.READY or Stores.gate(f).distance_to(T._at_player()) > OrchardCrew.SEE[Quality.tier] + 25.0: _off(); return
	if crews.is_empty():
		var r := RandomNumberGenerator.new(); r.seed = hash(d["store"])
		for k in _fit.size():
			var w := OrchardCrew.Crew.new()
			w.state = OrchardCrew.WORK
			var mid := StoreBuilder.world(f, Vector2(float(f["gate"]), float(f["d"]) * 0.5 - 2.0))
			w.tree = mid; w.c = mid; w.stack = mid
			for i in 2:
				var home := StoreBuilder.world(f, Vector2(float(f["gate"]) - 1.6 + (k * 2 + i) * 3.2 / maxf(1.0, _fit.size() * 2 - 1), float(f["d"]) * 0.5 + 0.25))
				var h := crew._hand(w, r, "porter", home, mid)
				h.way = [home, home]; h.wait = i * 1.3 + k * 0.5
			crews.append(w)
		crew.guests = crews; crew._dirty = true
	for k in crews.size():
		crews[k].truck = null
		if leg == Stores.LOADING: for t in cars: if t.k == k and _ok(t.b): crews[k].truck = t.b
func _off() -> void:
	if crews.is_empty(): return
	crews = []
	var crew: OrchardCrew = T.main.get("crew")
	if crew: crew.guests = crews; crew._dirty = true
