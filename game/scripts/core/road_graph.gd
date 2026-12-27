class_name RoadGraph
extends RefCounted
## شبكة كل الدروب (طرق + شوارع + أزقة) لحساب أقصر درب بين نقطتين — بيستعملها NavGuide.
## نقطة كل STEP متر على كل شارع، والشوارع اللي نقاطها قريبة من بعض (تقاطع) بتتوصّل.

const STEP := 12.0
const JOIN := 10.0            # تقاطع خطين نقاطهم كل 12 م: أبعد نقطتين 8.5 م
const END_JOIN := 26.0        # راس الزقاق بيقيف قبل نص الشارع
const COST := {"lane": 1.25, "town_street": 1.05}

var star := AStar2D.new()
var _cells := {}
var ms := 0
var road_of := PackedInt32Array()      # رقم الشارع لكل نقطة

## شبكة واحدة للكل (NavGuide والحركة)
static var _one: RoadGraph
static func shared() -> RoadGraph:
	if _one == null: _one = RoadGraph.new(); _one.build(WorldData)
	return _one

func build(W) -> void:
	var t0 := Time.get_ticks_msec()
	var ends: Array = []
	for ri in W.roads.size():
		var r: Dictionary = W.roads[ri]
		var pts: PackedVector2Array = WorldData.densify(r["pts"], STEP)
		var first := star.get_available_point_id() if road_of.is_empty() else road_of.size()
		for i in pts.size():
			var id := first + i
			star.add_point(id, pts[i], COST.get(r["kind"], 1.0))
			road_of.append(ri)
			if i > 0: star.connect_points(id - 1, id)
			var k := _cell(pts[i])
			if not _cells.has(k): _cells[k] = PackedInt32Array()
			_cells[k].append(id)
		ends.append(first); ends.append(first + pts.size() - 1)
	for id in road_of.size():
		var p := star.get_point_position(id)
		for o in _near(p):
			if o > id and road_of[o] != road_of[id] and star.get_point_position(o).distance_squared_to(p) <= JOIN * JOIN: star.connect_points(id, o)
	for id: int in ends:
		var p := star.get_point_position(id)
		var best := -1
		var bd := END_JOIN
		for o in _near(p):
			if road_of[o] == road_of[id]: continue
			var d := star.get_point_position(o).distance_to(p)
			if d < bd: bd = d; best = o
		if best >= 0: star.connect_points(id, best)
	ms = Time.get_ticks_msec() - t0

func _cell(p: Vector2) -> Vector2i: return Vector2i((p / 32.0).floor())
func _near(p: Vector2) -> PackedInt32Array:
	var c := _cell(p)
	var out := PackedInt32Array()
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			if _cells.has(c + Vector2i(dx, dy)): out.append_array(_cells[c + Vector2i(dx, dy)])
	return out

static func length(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in range(1, p.size()): s += p[i].distance_to(p[i - 1])
	return s

## الدرب من a لـ b: بالشوارع، أو خط مستقيم في الخلا لو أقصر وما فيهو بيوت (الجمل بيمشي في أي حتة)
func path(W, a: Vector2, b: Vector2) -> PackedVector2Array:
	var p := _path(W, a, b)
	var dl := a.distance_to(b)
	if length(p) < dl * 1.8 or length(p) - dl < 700.0: return p
	var back := _path(W, b, a)            # لفّة كبيرة: القطع في الخلا بيختلف من الجهة التانية، ناخد الأقصر
	if length(back) >= length(p): return p
	back.reverse()
	return back

func _path(W, a: Vector2, b: Vector2) -> PackedVector2Array:
	var direct := PackedVector2Array([a, b])
	var dl := a.distance_to(b)
	var ids := star.get_id_path(star.get_closest_point(a), star.get_closest_point(b)) if star.get_point_count() > 0 else PackedInt64Array()
	var clear := _open(W, a, b)
	if ids.is_empty(): return direct
	var road := PackedVector2Array([a])
	for id in ids: road.append(star.get_point_position(id))
	# ما نرجع لورا عشان نصل أول نقطة: نبدأ من أقرب مكان في الخط
	road = _trim_start(road)
	road.reverse()
	road[0] = b if road[0].distance_to(b) < 0.1 else road[0]
	if road[0] != b: road.insert(0, b)
	road = _trim_start(road)
	road = _cut_across(W, road)      # من جهة الوجهة، وبعدها من جهة البداية
	road.reverse()
	road = _cut_across(W, road)
	if length(road) > dl * 1.8 and length(road) - dl > 700.0: road = _shortcut(W, road)
	if clear and dl * 1.15 < length(road): return direct
	return road

## خلا مفتوح بين النقطتين؟ (ما فيهو بيوت)
static func _open(W, a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 8.0)
	for i in range(5, n, 11):      # نظرة سريعة أول: أغلب الخطوط بتقع في بيت طوالي
		var c := a.lerp(b, float(i) / n)
		if W.in_town(c.x, c.y, 1.0): return false
	for i in range(1, n):
		var q := a.lerp(b, float(i) / n)
		if W.in_town(q.x, q.y, 1.0): return false
	return true

## الدرب بيلف لفّة كبيرة (أكتر من مرة ونص) والخلا قدامك مفتوح؟ نقطع طوالي لآخر الدرب من أول نقطة بتشوفو
static func _cut_across(W, p: PackedVector2Array) -> PackedVector2Array:
	var e := p[p.size() - 1]
	var left := length(p)
	var next := 0.0
	var gone := 0.0
	for i in p.size() - 2:
		if i > 0:
			var d := p[i].distance_to(p[i - 1])
			left -= d; gone += d
		if gone < next: continue
		next = gone + 96.0
		if left > p[i].distance_to(e) * 1.6 and _open(W, p[i], e):
			var out := p.slice(0, i + 1)
			out.append(e)
			return out
	return p

## لفّة بعيدة بين قريتين: نقطع الخلا من نص الدرب لنصو، من أكبر توفير لأصغرو
static func _shortcut(W, p: PackedVector2Array) -> PackedVector2Array:
	var at := PackedFloat32Array([0.0])
	for i in range(1, p.size()): at.append(at[i - 1] + p[i].distance_to(p[i - 1]))
	var pick := PackedInt32Array([0])
	for i in range(1, p.size()): if at[i] - at[pick[-1]] > 90.0 or i == p.size() - 1: pick.append(i)
	var pairs := []
	for i in pick.size():
		for j in range(i + 1, pick.size()):
			var d := p[pick[i]].distance_to(p[pick[j]])
			var far := at[pick[j]] - at[pick[i]]
			if far > d * 1.6 and far - d > 400.0: pairs.append([far - d, pick[i], pick[j]])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e: Array in pairs.slice(0, 60):
		if _open(W, p[e[1]], p[e[2]]): return p.slice(0, e[1] + 1) + p.slice(e[2])
	return p

static func _trim_start(p: PackedVector2Array) -> PackedVector2Array:
	if p.size() < 3: return p
	var q := Geometry2D.get_closest_point_to_segment(p[0], p[1], p[2])
	p[1] = q
	return p
