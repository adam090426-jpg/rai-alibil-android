class_name WayFinder
extends RefCounted
## أقصر درب بالشوارع من باب لباب، لـ NavGuide. RoadGraph بتفضل زي ما هي لحركة العربات والناس وحساب أجر المشاوير.
## الفرق منها: التقاطعات في مكانها الحقيقي (الاتجاه بيطلع صاح)، والشوارع المعزولة موصّلة، والدرب ما بيقطع حوش.
## والخلا بين القرى داخل في الشبكة بمربعات GRID: الدرب بيختصر بيهو لو أقصر من الشارع.
## البناء بياخد ~ثانيتين، فبيتعمل في خيط براهو أول ما تفتح الخريطة أو تحدد وجهة.

const STEP := 12.0
const END := 26.0                      # راس الزقاق بيقيف قبل الشارع بالقدر ده
const BRIDGE := 125.0                  # أبعد وصلة لشارع معزول
const COST := {"lane": 1.1, "town_street": 1.03, "track": 1.15}
const GRID := 150.0
const BUSH := 1.35                     # الشارع أحسن من الخلا، إلا لو الخلا بيختصر كتير
const BUSH_WHEELS := 3.0               # بالعربية والموتر الخلا أبطأ: الدليل بيمشي مع الشوارع، وبيقطع الخلا لو الشارع بعيد شديد
const WOOD := 1.6                      # وسط شجر الجنينة أبطأ من الخلا: دروبها أولى
const OUT := 1.8                       # بنقيف قدام الباب بالقدر ده
const MARKET := 90000
const FACILITY := 100000
const FIELD := 200000
const ROW := 300000                    # صفوف توسعة السوق: الدرب بيلف عليها

var star := AStar2D.new()
var road_of := PackedInt32Array()
var ms := 0
var _cells := {}
var _cross := {}                       # بداية القطعة ← [نقاط التقاطع عليها]
var _tmp := 0
var _bush := {}                        # مربع الخلا ← رقم النقطة
var _wood := {}                        # منها الوسط شجر جنينة
var _lock := Mutex.new()               # الدليل بيحسب في خيط، وبشير ممكن يسأل في نفس اللحظة
var _pos := PackedVector2Array()        # للبناء بس: أسرع من سؤال الشبكة

static var _one: WayFinder
static var _thread: Thread             # خيط براهو: خيوط اللعبة بتجهّز البلاطات، وما بنشغلها ثانيتين

## جاهزة؟ لو لا، بنبدا البناء وبنرجّع null. now = نستنى لحدي ما تخلص (الفحوص)
static func shared(now := false) -> WayFinder:
	if _one: return _one
	if not OS.has_feature("threads"): _one = WayFinder.new(); _one._build(); return _one        # نسخة الويب من غير خيوط
	if _thread == null:
		var w := WayFinder.new()
		_thread = Thread.new()
		_thread.start(func() -> WayFinder: w._build(); return w, Thread.PRIORITY_LOW)
	if now or not _thread.is_alive(): _one = _thread.wait_to_finish(); _thread = null
	return _one
## اللعبة بتقفل: ما نخلي خيط ماشي وراها
static func close() -> void:
	if _thread: shared(true)

# ------------------------------------------------------------------ الشبكة
func _build() -> void:
	var W := WorldData
	var t0 := Time.get_ticks_msec()
	var ends := []
	var all: Array = W.roads.duplicate()                     # دروب الجناين شوارع برضو: الخط بيمشي فيها، ما بين الشجر
	for e: Dictionary in W.planted: for l: PackedVector2Array in e["tracks"]: if l.size() > 1: all.append({"pts": l, "kind": "track"})
	for ri in all.size():
		var r: Dictionary = all[ri]
		var pts := WorldData.densify(r["pts"], STEP)
		var first := road_of.size()
		for i in pts.size():
			_point(pts[i], ri, COST.get(r["kind"], 1.0))
			if i > 0: star.connect_points(first + i - 1, first + i)
		ends.append([first, first + 1]); ends.append([first + pts.size() - 1, first + pts.size() - 2])
	var n := road_of.size()
	# تقاطع القطع: نقطة في مكان التقاطع بالضبط
	for id in n - 1:
		if road_of[id + 1] != road_of[id]: continue
		var a := _pos[id]
		var b := _pos[id + 1]
		var ri := road_of[id]
		for o in _near(a):
			if o <= id or o >= n - 1 or road_of[o] == ri or road_of[o + 1] != road_of[o]: continue
			var q := _pos[o]
			if absf(q.x - a.x) > STEP * 2.1 or absf(q.y - a.y) > STEP * 2.1: continue
			var x: Variant = Geometry2D.segment_intersects_segment(a, b, q, _pos[o + 1])
			if x == null: continue
			var c := _point(x, -1, 1.0, false)
			_on_segment(id, c); _on_segment(o, c)
	# راس الشارع قبل الشارع التاني: بنوصّلو في خطو
	for e: Array in ends:
		var id: int = e[0]
		if _cross.has(mini(id, e[1])): continue
		var p := star.get_point_position(id)
		var bd := END
		var best := -1
		var at := Vector2.ZERO
		for o in _near(p):
			if o >= n - 1 or road_of[o] == road_of[id] or road_of[o + 1] != road_of[o]: continue
			var q := Geometry2D.get_closest_point_to_segment(p, star.get_point_position(o), star.get_point_position(o + 1))
			var d := q.distance_to(p)
			if d < bd and clear(p, q): bd = d; best = o; at = q
		if best >= 0:
			var c := _point(at, -1, 1.0, false)
			_on_segment(best, c); star.connect_points(id, c)
	_join_islands(n)
	_add_bush()
	_drop_closed(n)
	_pos.clear(); _cross.clear()
	ms = Time.get_ticks_msec() - t0

func _point(p: Vector2, road: int, cost: float, find := true) -> int:
	var id := road_of.size()
	star.add_point(id, p, cost)
	road_of.append(road); _pos.append(p)
	if find:
		var k := _cell(p)
		if not _cells.has(k): _cells[k] = PackedInt32Array()
		_cells[k].append(id)
	return id

func _on_segment(s: int, c: int) -> void:
	for o: int in [s, s + 1] + _cross.get(s, []): star.connect_points(o, c)
	if not _cross.has(s): _cross[s] = []
	_cross[s].append(c)

## كل مجموعة شوارع معزولة بتتوصّل بأقرب شارع برّاها
func _join_islands(n: int) -> void:
	var of := PackedInt32Array(); of.resize(road_of.size()); of.fill(-1)
	var groups := []
	for id in road_of.size():
		if of[id] >= 0: continue
		var g := PackedInt32Array([id])
		of[id] = groups.size()
		var i := 0
		while i < g.size():
			for o in star.get_point_connections(g[i]):
				if of[o] < 0: of[o] = groups.size(); g.append(o)
			i += 1
		groups.append(g)
	var main := 0
	for i in groups.size(): if groups[i].size() > groups[main].size(): main = i
	var into := PackedInt32Array(range(groups.size()))
	var root := func(i: int) -> int:
		while into[i] != i: i = into[i]
		return i
	for i in groups.size():
		if root.call(i) == root.call(main): continue
		var mine := {}                             # مجموعات اتوصّلت بيها خلاص
		for q in groups.size(): if root.call(q) == root.call(i): mine[q] = true
		var found := []                            # [بُعد، منّا، منهم]
		for id: int in groups[i]:
			if id >= n: continue
			var p := _pos[id]
			for o in _near(p, 7):
				if mine.has(of[o]): continue
				var d := _pos[o].distance_to(p)
				if d < BRIDGE: found.append([d, id, o])
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var pick := []
		for e: Array in found: if clear(_pos[e[1]], _pos[e[2]]): pick = e; break
		if not pick.is_empty(): star.connect_points(pick[1], pick[2]); into[root.call(i)] = root.call(of[pick[2]])
	_main = groups[main][0]

## الخلا: نقطة كل GRID متر برّه الحيشان والحفاير، موصّلة بجيرانها وبأقرب شارع في كل ربع
func _add_bush() -> void:
	var W := WorldData
	for i in range(ceili(W.min_x / GRID), floori(W.max_x / GRID) + 1):
		for j in range(ceili(W.min_z / GRID), floori(W.max_z / GRID) + 1):
			var p := Vector2(i, j) * GRID
			if W.in_play(p.x, p.y) and yard(p) < 0 and not W.in_hafir(p.x, p.y, 8.0):
				_bush[Vector2i(i, j)] = _point(p, -2, BUSH, false)
				if trees(p): _wood[Vector2i(i, j)] = true; star.set_point_weight_scale(_bush[Vector2i(i, j)], BUSH * WOOD)
	# مربعات فيها أو جنبها حيشان: دي بس البنفحص فيها الخطوط
	var busy := {}
	var mark := func(x: float, z: float, r: float) -> void:
		for i in range(floori((x - r) / GRID), floori((x + r) / GRID) + 1):
			for j in range(floori((z - r) / GRID), floori((z + r) / GRID) + 1): busy[Vector2i(i, j)] = true
	for j in W.plot_count: if W.plots[j * 6 + 5] > -1.5: mark.call(W.plots[j * 6], W.plots[j * 6 + 1], maxf(W.plots[j * 6 + 2], W.plots[j * 6 + 3]) + 3.0)
	for e: Array in _bigs() + [[MARKET, float(W.market["x"]), float(W.market["z"]), Vector2(W.market["w"], W.market["d"]).length()]]: mark.call(e[1], e[2], e[3])
	for h: Dictionary in W.hafirs: mark.call(h["x"], h["z"], float(h["r"]) + 8.0)
	for e: Dictionary in W.planted: for w: Array in e["plan"]["walls"]: mark.call((w[0] + w[2]) * 0.5, (w[1] + w[3]) * 0.5, Vector2(w[0] - w[2], w[1] - w[3]).length() * 0.5 + 2.0)
	for k: Vector2i in _bush:
		var id: int = _bush[k]
		var p := _pos[id]
		var tight := busy.has(k) or busy.has(k - Vector2i(1, 0)) or busy.has(k - Vector2i(0, 1)) or busy.has(k - Vector2i.ONE)
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			var o: int = _bush.get(k + d, -1)
			if o >= 0 and (not busy.has(k + Vector2i(0, mini(d.y, 0))) or way(p, _pos[o])): star.connect_points(id, o)
		var near := []
		for o in _near(p, 4):
			var q := _pos[o] - p
			if maxf(absf(q.x), absf(q.y)) < GRID: near.append([q.length_squared(), o])
		if near.is_empty(): continue
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var got := 0
		var tries := 0
		for e: Array in near:
			var v := _pos[e[1]] - p
			var bit := 1 << (int(v.x > 0.0) + 2 * int(v.y > 0.0))
			if got & bit: continue
			tries += 1
			if tries > 24: break
			if not tight or way(p, _pos[e[1]]): star.connect_points(id, e[1]); got |= bit
			if got == 15: break

## زقاق مقفول بالحيشان من كل جهة: بنشيلو، وإلا الدرب بيقطع بيت
var _main := 0
func _drop_closed(n: int) -> void:
	var seen := PackedByteArray(); seen.resize(road_of.size())
	var g := PackedInt32Array([_main])
	seen[_main] = 1
	var i := 0
	while i < g.size():
		for o in star.get_point_connections(g[i]): if seen[o] == 0: seen[o] = 1; g.append(o)
		i += 1
	for id in road_of.size():
		if seen[id]: continue
		star.set_point_disabled(id)
		if id >= n: continue
		var c := _cell(_pos[id])
		var l: PackedInt32Array = _cells[c]
		l.remove_at(l.find(id)); _cells[c] = l

func _cell(p: Vector2) -> Vector2i: return Vector2i((p / 32.0).floor())
func _near(p: Vector2, r := 1) -> PackedInt32Array:
	var c := _cell(p)
	var out := PackedInt32Array()
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			var l: Variant = _cells.get(c + Vector2i(dx, dy))
			if l != null: out.append_array(l)
	return out

# ------------------------------------------------------------------ الحيشان والأبواب
## [نص x، نص z، نص العرض، نص العمق، cos، sin]
static func rect(id: int) -> Array:
	var W := WorldData
	if id < MARKET:
		var o := id * 6
		return [W.plots[o], W.plots[o + 1], W.plots[o + 2] * 0.5, W.plots[o + 3] * 0.5, cos(W.plots[o + 4]), sin(W.plots[o + 4])]
	var f: Dictionary = W.market if id == MARKET else W.market_rows[id - ROW] if id >= ROW else (W.sports_fields[id - FIELD] if id >= FIELD else W.facilities[id - FACILITY])
	return [float(f["x"]), float(f["z"]), float(f["w"]) * 0.5, float(f["d"]) * 0.5, cos(float(f["ry"])), sin(float(f["ry"]))]
static func _local(r: Array, p: Vector2) -> Vector2:
	var d := p - Vector2(r[0], r[1])
	return Vector2(d.x * r[4] - d.y * r[5], d.x * r[5] + d.y * r[4])
static func _world(r: Array, l: Vector2) -> Vector2: return Vector2(r[0] + l.x * r[4] + l.y * r[5], r[1] - l.x * r[5] + l.y * r[4])

static func _around(a: Vector2, b: Vector2) -> Dictionary:
	var W := WorldData
	var out := {}
	var lo := a.min(b)
	var hi := a.max(b)
	for i in range(floori(lo.x / W.PH), floori(hi.x / W.PH) + 1):
		for j in range(floori(lo.y / W.PH), floori(hi.y / W.PH) + 1):
			for q: int in W.plot_hash.get(Vector2i(i, j), []): out[MARKET if q >= W.plot_count else q] = true
	for e: Array in _bigs():
		if e[1] > lo.x - e[3] and e[1] < hi.x + e[3] and e[2] > lo.y - e[3] and e[2] < hi.y + e[3]: out[e[0]] = true
	return out

## المرافق والإستاد: [رقم، x، z، نصف القطر]
static var _big := []
static func _bigs() -> Array:
	if _big.is_empty():
		var l := []
		for i in WorldData.facilities.size(): l.append(FACILITY + i)
		for i in WorldData.sports_fields.size(): l.append(FIELD + i)
		for i in WorldData.market_rows.size(): l.append(ROW + i)
		var out := l.map(func(id: int) -> Array: var r := rect(id); return [id, r[0], r[1], Vector2(r[2], r[3]).length() + 2.0])
		_big = out
	return _big

static func _in(id: int, p: Vector2) -> bool:
	var r := rect(id)
	var l := _local(r, p)
	return absf(l.x) < r[2] and absf(l.y) < r[3]

## الحوش أو المكان المسوّر الفيهو النقطة، أو −1
static func yard(p: Vector2) -> int:
	var W := WorldData
	var l: Variant = W.plot_hash.get(Vector2i(floori(p.x / W.PH), floori(p.y / W.PH)))
	if l != null: for q: int in l: if _in(MARKET if q >= W.plot_count else q, p): return MARKET if q >= W.plot_count else q
	for e: Array in _bigs(): if absf(p.x - e[1]) < e[3] and absf(p.y - e[2]) < e[3] and _in(e[0], p): return e[0]
	return -1

## أبواب المكان: [قدام الباب، جوه الباب]
static func gates(id: int) -> Array:
	var r := rect(id)
	var hw: float = r[2]
	var hd: float = r[3]
	var out := []
	var add := func(x: float, z: float, n: Vector2) -> void:
		var to := _world(r, Vector2(x, z) + n * OUT)
		for o: float in [1.2, 0.7]: if yard(to) >= 0: to = _world(r, Vector2(x, z) + n * o)      # ركن حوش الجار داخل قدام الباب
		out.append([to, _world(r, Vector2(x, z) - n * OUT)])
	if id >= ROW and WorldData.market_rows[id - ROW]["kind"] == "hall":      # مداخل السوق المسقوف
		for d: Array in MarketHall.DOORS: add.call(d[0], d[1], Vector2(0, signf(d[1])) if d[2] else Vector2(signf(d[0]), 0))
	elif id >= ROW: add.call(0.0, hd + 1.5, Vector2(0, 1)); add.call(0.0, -hd - 1.5, Vector2(0, -1))
	elif id >= FIELD:
		add.call(StadiumBuilder.GATE_X, -hd, Vector2(0, -1)); add.call(hw, StadiumBuilder.GATE_Z, Vector2(1, 0))
	elif id >= FACILITY and WorldData.facilities[id - FACILITY]["kind"] == "square":      # الميدان مفتوح من الأربعة جهات
		add.call(0.0, hd, Vector2(0, 1)); add.call(0.0, -hd, Vector2(0, -1)); add.call(hw, 0.0, Vector2(1, 0)); add.call(-hw, 0.0, Vector2(-1, 0))
	elif id >= FACILITY:
		var g := FacilityBuilder.GATE_W
		add.call(clampf(float(WorldData.facilities[id - FACILITY].get("gate", 0.0)), -hw + g, hw - g), hd, Vector2(0, 1))
	elif id == MARKET:                                 # الفتحات بين صفوف الدكاكين (district_builder._market)
		for x: float in [-16.5, 16.5]: add.call(x, hd, Vector2(0, 1)); add.call(x, -hd, Vector2(0, -1))
	elif not Homes.of_plot(id).is_empty(): add.call(HomeBuilder.gate_x(hw), hd, Vector2(0, 1))
	else: add.call(DistrictBuilder.gate_x(id), hd, Vector2(0, 1))
	return out

## خط طويل في الخلا: نقطة كل 4 م من جهة b (البيوت بتكون عندها)
static func _clear_far(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 4.0)
	for i in range(1, n): if yard(b.lerp(a, float(i) / n)) >= 0: return false
	return true

## النقطة وسط شجر جنينة، بعيد من دروبها؟
static func trees(p: Vector2) -> bool:
	for e: Dictionary in WorldData.planted:
		if (e["bb"] as Rect2).has_point(p) and is_same(WorldData.orchard_at(p.x, p.y), e) and WorldData.orchard_track(e, p.x, p.y) > 4.0: return true
	return false

## كم مرة الخط ده وسط الشجر (نقطة كل 9 م)
static func _woods(p: PackedVector2Array) -> int:
	var n := 0
	for i in range(1, p.size()):
		var m := maxi(1, ceili(p[i].distance_to(p[i - 1]) / 9.0))
		for k in m: if trees(p[i - 1].lerp(p[i], float(k) / m)): n += 1
	return n

## حيطان الجناين وزرايبها: مربع FC ← قطع الحيطان الفيهو. الدرب ما بيقطعها
const FC := 64.0
static var _walls := {}
static func _fence(a: Vector2, b: Vector2) -> bool:
	if _walls.is_empty():
		var g := {Vector2i(1 << 30, 0): PackedVector2Array()}
		for e: Dictionary in WorldData.planted: for w: Array in e["plan"]["walls"]:
			var p := Vector2(w[0], w[1]); var q := Vector2(w[2], w[3])
			var r := Rect2(p, Vector2.ZERO).expand(q)
			for i in range(floori(r.position.x / FC), floori(r.end.x / FC) + 1): for j in range(floori(r.position.y / FC), floori(r.end.y / FC) + 1):
				var k := Vector2i(i, j)
				if not g.has(k): g[k] = PackedVector2Array()
				g[k].append(p); g[k].append(q)
		_walls = g
	var r := Rect2(a, Vector2.ZERO).expand(b)
	for i in range(floori(r.position.x / FC), floori(r.end.x / FC) + 1): for j in range(floori(r.position.y / FC), floori(r.end.y / FC) + 1):
		var l: Variant = _walls.get(Vector2i(i, j))
		if l != null: for k in range(0, l.size(), 2): if Geometry2D.segment_intersects_segment(a, b, l[k], l[k + 1]) != null: return true
	return false

## خط في الخلا لأي مسافة: لا حوش ولا حفير ولا حيطة جنينة
static func way(a: Vector2, b: Vector2) -> bool:
	for h: Dictionary in WorldData.hafirs:
		var c := Vector2(h["x"], h["z"])
		if Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) < float(h["r"]) + 6.0: return false
	var n := ceili(a.distance_to(b) / 64.0)
	for i in n: if not clear(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), -1, 0.8): return false
	return true

## الخط ما بيقطع أي حوش (غير skip)؟ للمسافات القصيرة
static func clear(a: Vector2, b: Vector2, skip := -1, off := -0.15) -> bool:
	if _fence(a, b): return false
	if a.distance_to(b) > 200.0: return _clear_far(a, b)
	for id: int in _around(a, b):
		if id == skip: continue
		var r := rect(id)
		var p := _local(r, a)
		var d := _local(r, b) - p
		var t0 := 0.0
		var t1 := 1.0
		for i in 2:
			var h: float = r[2 + i] + off
			if absf(d[i]) < 1e-5:
				if absf(p[i]) >= h: t1 = -1.0
				continue
			var u := (-h - p[i]) / d[i]
			var v := (h - p[i]) / d[i]
			t0 = maxf(t0, minf(u, v)); t1 = minf(t1, maxf(u, v))
		if t0 < t1: return false
	return true

# ------------------------------------------------------------------ الدرب
## من a لحدي b. b جوه حوش: بنقيف قدام بابو، ولو into بندخل من الباب لحدّ b. wheels: سايق عربية أو موتر
func find(a: Vector2, b: Vector2, into := false, wheels := false) -> PackedVector2Array:
	_lock.lock()
	if wheels != _wheels:
		_wheels = wheels
		for k: Vector2i in _bush: star.set_point_weight_scale(_bush[k], (BUSH_WHEELS if wheels else BUSH) * (WOOD if _wood.has(k) else 1.0))
	var p := _find(a, b, into)
	_lock.unlock()
	return p

var _wheels := false
func _find(a: Vector2, b: Vector2, into: bool) -> PackedVector2Array:
	var W := WorldData
	var ya := yard(a)
	var yb := yard(b)
	if ya >= 0 and ya == yb: return PackedVector2Array([a, b])
	_tmp = road_of.size()
	var s := _add(a)
	var e := _add(b)
	if ya < 0: _enter(s)
	else: for g: Array in gates(ya): _gate(s, g)
	if yb < 0: _enter(e)
	else: for g: Array in gates(yb): _gate(e, g)
	if ya < 0 and yb < 0 and a.distance_to(b) < 60.0 and clear(a, b): star.connect_points(s, e)
	for id in range(road_of.size(), _tmp): star.set_point_disabled(id, false)
	var ids := star.get_id_path(s, e)
	var p := PackedVector2Array()
	for id in ids: p.append(star.get_point_position(id))
	var head := 0 if ya < 0 else 2                     # النقاط قبل الشارع: [a، جوه الباب، قدام الباب]
	var tail := 0 if yb < 0 else 2
	for id in range(road_of.size(), _tmp): star.remove_point(id)
	if p.size() < 2: return PackedVector2Array([a, b])
	var mid := _pull(p.slice(head, p.size() - tail), ids.slice(head, ids.size() - tail))
	mid = _tidy(W, mid)
	var out := p.slice(0, head)
	out.append_array(mid)
	if into and tail > 0: out.append_array(p.slice(p.size() - tail))
	return out

## الخلا بيطلع مسنّن من المربعات: بنشدّو خط مستقيم لأبعد نقطة بتنشاف، ومعاهو شوية من الشارع قبلو وبعدو
func _pull(p: PackedVector2Array, ids: PackedInt64Array) -> PackedVector2Array:
	var loose := PackedByteArray(); loose.resize(p.size())
	for i in p.size():
		if ids[i] < road_of.size() and road_of[ids[i]] == -2:
			for k in range(maxi(0, i - 14), mini(p.size(), i + 15)): loose[k] = 1
	var out := PackedVector2Array([p[0]])
	var i := 0
	while i < p.size() - 1:
		var j := i + 1
		if loose[i]:
			var e := j
			while e < p.size() - 1 and loose[e]: e += 1
			var see := func(q: int) -> bool: return way(p[i], p[q]) and _woods(PackedVector2Array([p[i], p[q]])) <= _woods(p.slice(i, q + 1))
			while e > j and not see.call(e): e = i + (e - i) * 3 / 4
			j = maxi(j, e)
			while j < p.size() - 1 and loose[j] and see.call(j + 1): j += 1
		out.append(p[j])
		i = j
	return out

func _add(p: Vector2) -> int:
	var id := _tmp
	_tmp += 1
	star.add_point(id, p); star.set_point_disabled(id)
	return id

func _gate(id: int, g: Array) -> void:
	var o := _add(g[0])
	var i := _add(g[1])
	star.connect_points(id, i); star.connect_points(i, o)
	_enter(o)

## نوصّل النقطة بالشوارع القريبة البتوصل ليها من غير ما تقطع حوش
func _enter(id: int) -> void:
	var p := star.get_point_position(id)
	var near := []
	for r: int in [1, 3, 7]:
		for o in _near(p, r): near.append([star.get_point_position(o).distance_to(p), o])
		if not near.is_empty(): break
	var bush := 0
	var k0 := Vector2i((p / GRID).floor())
	for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var o: int = _bush.get(k0 + d, -1)
		if o >= 0 and way(p, star.get_point_position(o)): star.connect_points(id, o); bush += 1
	if near.is_empty():
		if bush == 0: star.connect_points(id, _closest(p))
		return
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var n := 0
	for e: Array in near.slice(0, 40):
		if n > 0 and e[0] > near[0][0] * 1.5 + 30.0: break
		if clear(p, star.get_point_position(e[1])): star.connect_points(id, e[1]); n += 1
	if n > 0 or bush > 0: return
	# الباب قدامو حوش تاني: بنلف من ركنو
	for y: int in _around(p - Vector2(30, 30), p + Vector2(30, 30)):
		var r := rect(y)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var c := _world(r, q * (Vector2(r[2], r[3]) + Vector2(1.2, 1.2)))
			if c.distance_to(p) > 45.0 or not clear(p, c): continue
			for e: Array in near.slice(0, 12):
				if clear(c, star.get_point_position(e[1])):
					var k := _add(c)
					star.connect_points(id, k); star.connect_points(k, e[1]); n += 1
					break
	if n == 0: for e: Array in near.slice(0, 3): star.connect_points(id, e[1])

## في الخلا بعيد من الشوارع: أقرب شارع خطو ما بيقطع حوش
func _closest(p: Vector2) -> int:
	var first := star.get_closest_point(p)                   # النقاط المؤقتة مقفولة (_add)، فدي نقطة شارع
	if clear(p, star.get_point_position(first)): return first
	var all := []
	for id in range(0, road_of.size(), 12): if not star.is_point_disabled(id): all.append([star.get_point_position(id).distance_squared_to(p), id])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in all.slice(0, 150): if clear(p, star.get_point_position(e[1])): return e[1]
	return all[0][1]

## الدرب بيفضل في الشوارع. بيقطع طوالي بس لو الخلا فاضي تمام وبيوفّر كتير وانت ما سايق، وبعدها نشيل الكسرات الصغيرة
func _tidy(_W, road: PackedVector2Array) -> PackedVector2Array:
	var a := road[0]
	var b := road[-1]
	var dl := a.distance_to(b)
	for i in 2:
		road = _trim(road)
		road.reverse()
	if not _wheels and dl * BUSH < RoadGraph.length(road) and way(a, b) and _woods(PackedVector2Array([a, b])) == 0: return PackedVector2Array([a, b])
	var out := PackedVector2Array([road[0]])
	for i in range(1, road.size()): if i == road.size() - 1 or road[i].distance_to(out[-1]) > 0.8: out.append(road[i])
	return out

## ما نرجع لورا عشان نصل أول نقطة في الشارع
static func _trim(p: PackedVector2Array) -> PackedVector2Array:
	if p.size() < 3: return p
	var q := Geometry2D.get_closest_point_to_segment(p[0], p[1], p[2])
	if clear(p[0], q): p[1] = q
	return p
