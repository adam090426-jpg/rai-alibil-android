class_name OrchardBuilder
extends RefCounted
## الجناين المزروعة (world.json: sectors.orchards[].plan — tools/orchard_plan.js): مانجو كبيرة، وبقع جوافة وليمون،
## حيطان طين وزرايب شوك، دروب ترابية، والمباني الحقيقية. الجنينة من غير plan بتفضل حدود على الخريطة بس.
## الشجر ما محفوظ في الملف: كل خلية (CELL متر) شجرتها من رقمها، فالمكان ثابت في كل مرة وفي كل مستوى جودة.
## بيتبني مع بلاطتو زي الأحياء، وكلو MultiMesh. الكثافة 45–60 شجرة في الهكتار (docs/MANGO_RESEARCH.md).

const CELL := 11.5
const TREES := ["omango", "omango2", "guava", "lemon"]
const KEYS := ["omango", "omango2", "guava", "lemon", "wall", "wmud", "wbrick", "trim", "thorn", "body", "zinc", "thatch", "tukul", "frontM", "frontS", "post", "hall", "angareb", "rakuba", "zir", "yardGoat"]
const THORN := [Color("8a6f4a"), Color("7a6040"), Color("96805a")]
const MUD := [Color("b08a62"), Color("a98258"), Color("b8946c")]

var B   # WorldBuilder
var W   # WorldData
var log: Variant = null     # orchard_test: قائمة بتستلم كل شجرة [النوع، المكان]
var log_life: Array = []    # hero_life_test: [النوع، المكان] لناس البيوت وغنمهم
var fruit: OrchardFruit
var tufts := {}             # البلاطة ← أماكن القش الطويل
var mangoes := {}           # البلاطة ← [[مكان، مقاس، نوع]…]: OrchardCrew بيختار منها شجرة الشغل
var _walls: Array = []      # الحيطان القريبة من البلاطة

func _init(builder) -> void:
	B = builder
	W = WorldData
	fruit = OrchardFruit.new(builder)

## بيتندا قبل المستوى يتغيّر برضو: كل القياسات من الـ Scatter الأصلي
func build_tile(k: Vector2i, node: Node3D, col_on: bool, sync: bool) -> void:
	var o: Vector2 = W.tile_origin(k)
	var T := WorldData.TILE
	var box := Rect2(o, Vector2(T, T))
	var all := []
	for e: Dictionary in W.planted:
		if not (e["bb"] as Rect2).intersects(box): continue
		var L := {}
		var F := {}
		L["fruit"] = F
		L["trees"] = all
		for key: String in KEYS:
			var src: Scatter = B.S[key]
			L[key] = src.like(100.0, src.max_dist, src.cast) if key != "yardGoat" else src.like(60.0, minf(src.max_dist, Quality.small_props()), src.cast)
		for key: String in People.KEYS: L[key] = (B.S[key] as Scatter).like(30.0, Quality.people_range(), (B.S[key] as Scatter).cast)
		var plan: Dictionary = e["plan"]
		_walls.clear()
		for w: Array in plan["walls"]:
			if box.grow(6.0).intersects(Rect2(w[0], w[1], 0, 0).expand(Vector2(w[2], w[3])).grow(0.1)): _walls.append(w)
		_fences(L, box, col_on)
		for h: Array in plan["houses"]:
			if box.has_point(Vector2(h[0], h[1])): _house(L, e, h, col_on)
		var t0 := Time.get_ticks_usec()
		for i in range(floori(o.x / CELL) - 1, floori((o.x + T) / CELL) + 2):
			for j in range(floori(o.y / CELL) - 1, floori((o.y + T) / CELL) + 2): _cell(L, e, i, j, box, col_on)
			if not sync and Time.get_ticks_usec() - t0 > B.budget_us:
				await B.get_tree().process_frame
				t0 = Time.get_ticks_usec()
		L.erase("fruit"); L.erase("trees")
		fruit.hang(node, F, sync)
		for key: String in L:
			L[key].build(node)
			if People.KEYS.has(key): People.tag(L[key])
			if not sync and Time.get_ticks_usec() - t0 > B.budget_us:
				await B.get_tree().process_frame
				t0 = Time.get_ticks_usec()
	if not all.is_empty(): mangoes[k] = all

static func _h(i: int, j: int, n: int) -> float: return WorldData._hash(i * 7 + n * 131, j * 5 - n * 97)

static func _spot(i: int, j: int) -> Vector2: return Vector2(i + 0.5, j + 0.5) * CELL + Vector2(_h(i, j, 1) - 0.5, _h(i, j, 2) - 0.5) * CELL * 0.55

## شجرة المانجو في الخلية دي (أو INF)، من غير ما نبني حاجة: core/groves.gd بيعد بيها شجر القطعة. walls = الحيطان القريبة
static func mango_at(e: Dictionary, i: int, j: int, walls: Array) -> Vector2:
	if _h(i >> 2, j >> 2, 9) < 0.14: return Vector2.INF
	var p := _spot(i, j)
	return Vector2.INF if _h(i, j, 3) > WorldData.orchard_fill(p.x, p.y) * 0.94 or not _free(e, p, 4.6, walls) else p

func _cell(L: Dictionary, e: Dictionary, i: int, j: int, box: Rect2, col_on: bool) -> void:
	# بقع الجوافة والليمون: كل مربع 4×4 خلايا نوع واحد
	var grove := _h(i >> 2, j >> 2, 9)
	if grove < 0.14:
		for n in 4:
			var q := Vector2(i + 0.25 + 0.5 * (n & 1), j + 0.25 + 0.5 * (n >> 1)) * CELL + Vector2(_h(i, j, n) - 0.5, _h(i, j, n + 4) - 0.5) * 2.4
			if box.has_point(q) and _h(i, j, n + 10) < 0.82 and _free(e, q, 3.6, _walls): _plant(L, "guava" if grove < 0.08 else "lemon", q, 0.8 + 0.45 * _h(i, j, n + 20), _h(i, j, n + 30), col_on)
		return
	var p := _spot(i, j)
	if not box.has_point(p) or _h(i, j, 3) > W.orchard_fill(p.x, p.y) * 0.94 or not _free(e, p, 4.6, _walls): return
	var big := _h(i, j, 4) < 0.62
	_plant(L, "omango" if big else "omango2", p, 0.84 + 0.30 * _h(i, j, 5), _h(i, j, 6), col_on)

## فاضي للشجرة؟ جوه الجنينة، وبعيد من الدروب والشوارع والخور والحيطان والبيوت
static func _free(e: Dictionary, p: Vector2, r: float, walls: Array) -> bool:
	var W := WorldData
	# is_same: البلاطة ممكن تلمس جنينتين، وكل واحدة بتزرع أرضها هي بس
	if not is_same(W.orchard_at(p.x, p.y), e) or W.orchard_track(e, p.x, p.y) < r or W.road_dist(p.x, p.y) < r + 1.5 or W.khor_dist(p.x, p.y) < 8.0: return false
	if W.plot_at(p.x, p.y).z < r * 0.6: return false
	for w: Array in walls:
		if WorldData.seg_dist(p, Vector2(w[0], w[1]), Vector2(w[2], w[3])) < r * 0.55: return false
	for h: Array in e["plan"]["houses"]:
		if p.distance_to(Vector2(h[0], h[1])) < float(h[2]) * 0.5 + r + 1.5: return false
	return true

func _plant(L: Dictionary, key: String, p: Vector2, s: float, v: float, col_on: bool) -> void:
	# شوية شجر ورقو جديد فاتح، والباقي غامق بدرجات
	var c := Color(1.30, 1.22, 0.92) if v > 0.93 else Color(0.88 + 0.22 * v, 0.90 + 0.18 * v, 0.88 + 0.12 * v)
	var y: float = B.gh(p.x, p.y) - 0.08
	var sy := s * (0.92 + 0.14 * fmod(v * 13.0, 1.0))
	L[key].add(p.x, y, p.y, v * 97.0, s, sy, c)
	fruit.add(L["fruit"], key, p, y, v * 97.0, s, sy)
	if key.begins_with("omango"): L["trees"].append([p, s, key])
	if log != null: log.append([key, p])
	if col_on: Collision.add_circle(p.x, p.y, (0.46 if key.begins_with("omango") else 0.22) * s)

func _fences(L: Dictionary, box: Rect2, col_on: bool) -> void:
	for w: Array in _walls:
		var a := Vector2(w[0], w[1])
		var b := Vector2(w[2], w[3])
		var mud: bool = int(w[4]) == 1
		var len := a.distance_to(b)
		var ry := atan2(-(b.y - a.y), b.x - a.x)
		var n := maxi(1, roundi(len / (5.0 if mud else 1.1)))
		for i in n:
			var p := a.lerp(b, (i + 0.5) / n)
			if not box.has_point(p): continue
			var v := WorldData._hash(int(p.x * 10.0), int(p.y * 10.0))
			if mud: L["wall"].add(p.x, B.gh(p.x, p.y) - 0.3, p.y, ry, len / n + 0.12, 1.55 + 0.14 * v, MUD[int(v * 2.99)], 0, 0, 0.36)
			else: L["thorn"].add(p.x, B.gh(p.x, p.y) - 0.12, p.y, v * TAU, 1.15 + 0.3 * v, 2.3 + 0.8 * fmod(v * 7.0, 1.0), THORN[int(v * 2.99)])
			# العائق قطعة قطعة: كل بلاطة بتسجّل بتاعها بس
			if col_on and (mud or i % 3 == 1 or n < 3): Collision.add_box(p.x, p.y, len / n * (0.5 if mud else 1.5), 0.2 if mud else 0.35, ry, 1.2)

## بيت حقيقي بمقاسو ومكانو: نفس أوض الأحياء (DistrictBuilder)، وقدامو راكوبة وزير
func _house(L: Dictionary, e: Dictionary, h: Array, col_on: bool) -> void:
	var D: DistrictBuilder = B.district
	var w := float(h[2])
	var d := float(h[3])
	D.R.seed = int(h[0]) * 7919 + int(h[1])
	D._frame(h[0], h[1], h[4])
	var none: Array[float] = []
	D._lamps = none
	D._rm = PackedFloat32Array([0.0, 0.0, w, d])
	D._rooms(L, w * 0.5 + 6.0, d * 0.5 + 6.0, 1, MUD[0], col_on)
	var p: Vector2 = D._w(w * 0.5 + 3.4, 0.0)
	L["rakuba"].add(p.x, B.gh(p.x, p.y), p.y, h[4])
	p = D._w(-w * 0.5 - 1.2, 0.6)
	L["zir"].add(p.x, B.gh(p.x, p.y), p.y, h[4])
	_family(L, D, e, w)

## ناس البيت وغنمهم في الفسحة القدّام الراكوبة: بمواعيد ناس الأحياء (People). من غير عوائق جديدة
func _family(L: Dictionary, D: DistrictBuilder, e: Dictionary, w: float) -> void:
	var P := D.P
	P.seed = hash("grove%d_%d" % [roundi(D._px * 10.0), roundi(D._pz * 10.0)])
	var front := w * 0.5 + 3.4
	var used: Array[Vector2] = []
	var spot := func(x0: float, x1: float, z: float, gap: float) -> Vector2:          # محلي: +x قدام البيت
		for t in 12:
			var q := Vector2(P.randf_range(x0, x1), P.randf_range(-z, z))
			if used.all(func(o: Vector2) -> bool: return o.distance_to(q) > gap) and _open(e, D._loc(q)): used.append(q); return q
		return Vector2.INF
	var play: Vector2 = spot.call(front + 3.6, front + 7.5, 5.0, 0.0)
	var kids := 0
	var old := 0
	for who: String in People.family(P.randi() % 100000):
		if who in ["boy", "girl", "toddler"]:
			if play == Vector2.INF or kids > 3: continue
			var a := TAU * kids * 0.27 + P.randf_range(-0.2, 0.2)
			var big := who != "toddler"
			var g := D._loc(play + Vector2(sin(a), cos(a)) * 0.95)
			var sit := P.randf() < (0.35 if big else 0.6)
			kids += 1
			D.person(L, ("girl" if who == "girl" else "boy") + ("Sit" if sit else "Stand"), g, B.gh(g.x, g.y), D._ry + a + PI, false, People.TODDLER if not big else (People.KID if sit else People.KID_PLAY), "", P.randf_range(0.82, 1.16) if big else P.randf_range(0.6, 0.72))
			continue
		var man := who in ["father", "grandpa"]
		var q := Vector2(front + (0.7 if old % 2 else -0.6), -0.9 + 0.95 * old)          # على البرش تحت الراكوبة
		used.append(q); old += 1
		var g := D._loc(q)
		var stand := who == "mother" and P.randf() < 0.4
		D.person(L, "manSit" if man else ("womanStand" if stand else "womanSit"), g, B.gh(g.x, g.y) + (0.0 if stand else 0.03), D._ry + PI * 0.5 + P.randf_range(-0.5, 0.5), false, People.MOTHER if who == "mother" else (People.FATHER if who == "father" else People.ELDER))
	if DebugShot.args.has("herolife"): for key: String in People.KEYS: for it: Array in (L[key] as Scatter).cells.values(): for q: Array in it: log_life.append([key, Vector2((q[0] as Transform3D).origin.x, (q[0] as Transform3D).origin.z)])
	var mat: Vector2 = D._w(front, 0.0)
	L["wall"].add(mat.x, B.gh(mat.x, mat.y) - 0.01, mat.y, D._ry, 2.4, 0.04, Color(str(["a8503c", "c4a868", "4f7f8a", "7a5a7a"][P.randi() % 4])), 0, 0, 3.0)
	if play != Vector2.INF: used.append(play)
	for i in 2 + P.randi() % 4:
		var q: Vector2 = spot.call(front + 2.0, front + 9.0, 8.0, 1.7)
		if q == Vector2.INF: continue
		var g := D._loc(q)
		if DebugShot.args.has("herolife"): log_life.append(["yardGoat", g])
		L["yardGoat"].add(g.x, B.gh(g.x, g.y) - (0.3 if P.randf() < 0.6 else 0.0), g.y, P.randf() * TAU, P.randf_range(0.8, 1.05), -1.0, Color(str(["f2ece0", "8a6a4a", "4a3c34", "c8b090"][P.randi() % 4])))

## الحتة فاضية: بعيد من ساق الشجر والدرب والحيطة
func _open(e: Dictionary, p: Vector2) -> bool:
	if not is_same(W.orchard_at(p.x, p.y), e) or W.orchard_track(e, p.x, p.y) < 2.2 or W.road_dist(p.x, p.y) < 2.0: return false
	for l: Array in _walls: if WorldData.seg_dist(p, Vector2(l[0], l[1]), Vector2(l[2], l[3])) < 1.0: return false
	var c := Vector2i((p / CELL).floor())
	for i in range(c.x - 1, c.x + 2): for j in range(c.y - 1, c.y + 2): if _spot(i, j).distance_to(p) < 1.7: return false
	return true
