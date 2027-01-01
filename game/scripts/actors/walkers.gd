class_name Walkers
extends Node3D
## ناس ماشين على رجليهم حوالين اللاعب (docs/CITY_LIFE_PLAN.md، المراحل 7–9). كل زول ليهو مشوار حقيقي:
## من باب بيتو للدكان (يقيف، يشتري، ويرجع شايل)، أو للمدرسة، أو المؤسسة، أو الجامع، أو المستشفى، أو لجيرانو.
## الأماكن كلها من الخريطة: أبواب الحيشان والدكاكين (DistrictBuilder بيسجّلها)، والمرافق (WorldData.facilities).
## الرسم: 4 MultiMesh بس (walk_mesh.gd)، والحركة في الشادر.

const MAX := [10, 15, 22, 30]          # حسب مستوى التلفون
const SEE := [90.0, 110.0, 130.0, 150.0]
const CELL := 64.0
const R0 := 0.3                        # نص عرض الزول للحيطان
const STRIDE := 1.45                   # متر في الخطوتين
const UNIFORM_B := "9cc4e4"            # تقدير مننا للزي المدرسي، لحدي ما يأكدو صاحب اللعبة
const UNIFORM_G := "5b86b8"

# ------------------------------------------------------------------ الأبواب والدكاكين (مرة واحدة لكل بلاطة)
class End:
	var p: Vector2                     # آخر نقطة (على الباب، أو قدام الدكان)
	var out: Vector2                   # لبرّه الباب
	var thru := false                  # بيدخل الباب ويختفي
	var lift := 0.0                    # مصطبة الدكان
	var area: Area = null
	var node := -1                     # نقطة في شارع بعيد (ما باب)
	var shop := Vector2.INF            # مكان باب الدكان (للمواعيد)
	var yard := -1                     # جوه حوش البيت ده
	var via: Array = []                # باب البص: كيف يمرق من بين الباصات

static var doors := {}
static var shops := {}
static var yards := {}
static func reset() -> void: doors.clear(); shops.clear(); yards.clear()

class Yard:
	var id := 0
	var c: Vector2
	var rooms: Array[End] = []         # أبواب الأوض: بيطلعو منها وبيرجعو ليها
	var spots: Array[End] = []

## حوش فيهو ناس: rooms = [[باب، اتجاه]…]، free = نقاط فاضية في الحوش
static func add_yard(id: int, c: Vector2, rooms: Array, free: Array[Vector2]) -> void:
	if Collision.off_main(): Collision.rec.append(add_yard.bind(id, c, rooms.duplicate(), free.duplicate())); return
	var y := Yard.new()
	y.id = id; y.c = c
	for r: Array in rooms:
		var e := End.new()
		e.out = Vector2(sin(r[1]), cos(r[1])); e.p = (r[0] as Vector2) + e.out * 0.05; e.thru = true; e.yard = id
		y.rooms.append(e)
	for p in free:
		var e := End.new()
		e.p = p; e.out = (c - p).normalized() if c.distance_to(p) > 0.5 else Vector2(0, 1); e.yard = id
		y.spots.append(e)
	var k := Vector2i((c / CELL).floor())
	if not yards.has(k): yards[k] = []
	yards[k].append(y)

static func _put(d: Dictionary, e: End) -> void:
	var k := Vector2i((e.p / CELL).floor())
	if not d.has(k): d[k] = []
	d[k].append(e)

## باب بيت: p = نص الباب، yaw = لبرّه
static func add_door(p: Vector2, yaw: float) -> void:
	if Collision.off_main(): Collision.rec.append(add_door.bind(p, yaw)); return
	var e := End.new()
	e.out = Vector2(sin(yaw), cos(yaw)); e.p = p - e.out * 0.7; e.thru = true
	_put(doors, e)

## مكان الزبون قدام دكان أو فرشة: door = مكان الباب، yaw = لبرّه الدكان، far = كم متر قدامو
static func add_shop(door: Vector2, yaw: float, far: float, lift := 0.0, timed := false) -> void:
	if Collision.off_main(): Collision.rec.append(add_shop.bind(door, yaw, far, lift, timed)); return
	var e := End.new()
	e.out = Vector2(sin(yaw), cos(yaw)); e.p = door + e.out * far; e.lift = lift
	if timed: e.shop = door
	_put(shops, e)

# ------------------------------------------------------------------ ساحة فيها ممرات (السوق، المستشفى، المدارس): أقصر درب جواها
class Area:
	var f: Dictionary
	var id := ""
	var kind := ""
	var gate: End = null               # الباب البرّه
	var inner: Array[End] = []         # أبواب المباني جوه
	var spots: Array[End] = []         # نقاط في الحوش الفاضي
	var ready := false
	const EDGE := 16.0
	var _g := AStarGrid2D.new()
	var _row := 0
	var _n := Vector2i.ZERO
	var _o := Vector2.ZERO
	var _c := 1.0
	var _s := 0.0

	func _init(d: Dictionary) -> void:
		f = d; id = str(d.get("id", "")); kind = str(d.get("kind", "market"))
		_o = Vector2(d["x"], d["z"]); _c = cos(float(d["ry"])); _s = sin(float(d["ry"]))
		_n = Vector2i(ceili(float(d["w"]) + EDGE * 2.0), ceili(float(d["d"]) + EDGE * 2.0))
	func world(l: Vector2) -> Vector2: return _o + Vector2(l.x * _c + l.y * _s, -l.x * _s + l.y * _c)
	func local(p: Vector2) -> Vector2:
		var d := p - _o
		return Vector2(d.x * _c - d.y * _s, d.x * _s + d.y * _c)
	func dist(p: Vector2) -> float:
		var l := local(p).abs() - Vector2(f["w"], f["d"]) * 0.5
		return Vector2(maxf(l.x, 0.0), maxf(l.y, 0.0)).length()
	func _cell(p: Vector2) -> Vector2i: return Vector2i((local(p) + Vector2(_n) * 0.5).floor())
	func _at(c: Vector2i) -> Vector2: return world(Vector2(c) + Vector2(0.5, 0.5) - Vector2(_n) * 0.5)
	## صفين من الشبكة في كل نداء (الحيطان لازم تكون اتسجّلت)
	func step(rows: int) -> void:
		if _row == 0:
			_g.region = Rect2i(Vector2i.ZERO, _n)
			_g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
			_g.update()
		for y in range(_row, mini(_row + rows, _n.y)):
			for x in _n.x:
				var p := _at(Vector2i(x, y))
				var q := Collision.collide(Vector3(p.x, 0, p.y), 0.42)
				if absf(q.x - p.x) + absf(q.z - p.y) > 0.02: _g.set_point_solid(Vector2i(x, y))
		_row += rows
		ready = _row >= _n.y
		if ready and kind != "market" and gate:
			var r := RandomNumberGenerator.new()
			r.seed = hash(id)
			for t in 60:
				if spots.size() >= 14: break
				var l := Vector2(r.randf_range(-0.46, 0.46) * float(f["w"]), r.randf_range(-0.46, 0.46) * float(f["d"]))
				if _g.is_point_solid(_cell(world(l))): continue
				var e := End.new()
				e.p = world(l); e.out = Vector2.from_angle(r.randf() * TAU); e.area = self
				spots.append(e)
	func _free(p: Vector2) -> Vector2i:
		var c := _cell(p)
		var best := Vector2i(-1, -1); var bd := 1e9
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var q := c + Vector2i(dx, dy)
				if not _g.is_in_boundsv(q) or _g.is_point_solid(q): continue
				var d := _at(q).distance_to(p)
				if d < bd: bd = d; best = q
		return best
	func path(a: Vector2, b: Vector2) -> PackedVector2Array:
		var ca := _free(a); var cb := _free(b)
		if ca.x < 0 or cb.x < 0: return PackedVector2Array()
		var ids := _g.get_id_path(ca, cb)
		if ids.is_empty(): return PackedVector2Array()
		var out := PackedVector2Array([a])               # خطوط طويلة بدل درجات السلم
		var i := 0
		while i < ids.size() - 1:
			var j := mini(i + 24, ids.size() - 1)
			while j > i + 1 and not _clear(ids[i], ids[j]): j -= 1
			out.append(_at(ids[j])); i = j
		out.append(b)
		return out
	func _clear(a: Vector2i, b: Vector2i) -> bool:
		var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
		for k in range(1, n):
			if _g.is_point_solid(Vector2i((Vector2(a) + Vector2(b - a) * k / n + Vector2(0.5, 0.5)).floor())): return false
		return true

# ------------------------------------------------------------------ زول
class Walker:
	var kind := 0
	var colour := Color.WHITE
	var seed := 0.0
	var size := 1.0
	var pace := 1.25
	var why := ""
	var item := 0.0
	var line := PackedVector2Array()
	var cum := PackedFloat32Array()
	var seg := 0
	var s := 0.0
	var v := 0.0
	var a: End
	var b: End
	var side := 0.0
	var side_goal := 0.0
	var lat := 0.0                     # ماشين مع بعض: كل واحد في صفو
	var lat_k := 1.0                   # الدرب ضيّق؟ بيمشوا ورا بعض
	var lat_goal := 1.0
	var turn := 0.0                    # بيفوت من اللاعب بياتو جهة (ما يغيّر رأيو في النص)
	var faced := 0.0                   # واقف قدام اللاعب من متين
	var pos := Vector2.ZERO
	var y := 0.0
	var h := 0.0
	var phase := 0.0
	var amt := 0.0
	var talk := 0.0
	var stand := 0.0                   # واقف كم ثانية باقية
	var next := false                  # محتاج مشوار جديد
	var tries := 0
	var stops := 0                     # كم دكان باقي
	var hold := false
	var stuck := 0.0
	var think := 0.0
	var unseen := 0.0
	var road := false                  # في الشارع: العربات بتعمل حسابو
	var owed := 0.0
	var lead: Walker = null
	var wave := 0.0                    # رافع يدو يسلّم 0..1
	var greet := 0.0                   # كم ثانية باقية من السلام
	var halt := true                   # بيقيف وهو بيسلّم
	var greeted := -999.0              # متين سلّم آخر مرة
	var panic := 0.0                   # سمع طلقة: بيجري كم ثانية

	func length() -> float: return cum[cum.size() - 1] if cum.size() > 0 else 0.0
	func left() -> float: return length() - s
	func set_line(l: PackedVector2Array, at := 0.0) -> void:
		line = l; cum.resize(l.size()); cum[0] = 0.0
		for i in range(1, l.size()): cum[i] = cum[i - 1] + l[i].distance_to(l[i - 1])
		s = at; seg = 0; side = 0.0; side_goal = 0.0
	func point(d: float) -> Vector2:
		while seg < cum.size() - 2 and cum[seg + 1] <= d: seg += 1
		while seg > 0 and cum[seg] > d: seg -= 1
		return line[seg].lerp(line[seg + 1], clampf((d - cum[seg]) / maxf(cum[seg + 1] - cum[seg], 0.001), 0.0, 1.0))
	func dir() -> Vector2: return (line[seg + 1] - line[seg]).normalized() if line.size() > 1 else Vector2(sin(h), cos(h))
	func vel() -> Vector2: return Vector2(sin(h), cos(h)) * v

var main: Node
var traffic: Traffic
var list: Array[Walker] = []
var lost := {}                         # للاختبار: ليه اختفوا
var areas: Array[Area] = []
var frozen := false                    # للاختبار
var us := 0
var prof := {}
var _herd_near := false                # في قطيع قريب؟
var _doors: Array = []
var _shops: Array = []
var _yards: Array = []                 # حيشان فيها ناس جنبنا شديد
var _near: Array[Area] = []            # ساحات حوالينا وجاهزة
var _at := Vector2(1e9, 0)
var _t := 0.0
var _turn := 0
var _first := true
var _job := {}
var calls: Array = []                  # ركاب الباصات (bus_line.gd): [باب البص، راكب ولا نازل]
var _rng := RandomNumberGenerator.new()
var _mm: Array[MultiMeshInstance3D] = []
const RING := 3                        # نسخ من كل شكل بتتبادل: الكتابة في نسخة كرت الشاشة لسه بيرسم بيها بتوقّف الفريم
var ring := RING                       # للقياس (1 = القديم)
var _now := 0

func setup(m: Node) -> void:
	main = m; traffic = m.traffic
	traffic.walkers = self
	_rng.randomize()
	if DebugShot.args.has("seed"): _rng.seed = int(DebugShot.args["seed"]) + 7
	if not WorldData.market.is_empty():
		var mk := Area.new(WorldData.market); mk.kind = "market"; areas.append(mk)
		for p: Dictionary in WorldData.market_parts: areas.append(Area.new(p))      # التوسعة: ممرات بين الصفوف
	for f: Dictionary in WorldData.facilities:
		if not f["kind"] in ["school", "public", "mosque", "health", "market", "hq", "police", "prison", "base"] or f["id"] == "quran_school": continue      # الخلوة: حيرانها جوه، ما بزي المدارس
		var a := Area.new(f)
		areas.append(a)
		if f["kind"] != "market" and f.get("wall", true): _facility_ends(a)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/walkers.gdshader")
	mat.set_shader_parameter("atlas", load(People.DIR + "T_Town_People.png"))
	var tobe: ShaderMaterial = mat.duplicate(); tobe.set_shader_parameter("tobe_on", true)
	for i in RING * WalkMesh.KEYS.size():
		var k: String = WalkMesh.KEYS[i % WalkMesh.KEYS.size()]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
		mm.mesh = WalkMesh.mesh(k)
		mm.instance_count = 48
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm; mi.material_override = tobe if k == "woman" else mat
		add_child(mi); _mm.append(mi)
	apply_quality()

func _exit_tree() -> void: reset()

func apply_quality() -> void:
	for mi in _mm: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Quality.shadows() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## شكل من كل نوع قدام الكاميرا ورا التحميل (main._warm_up)
func warm(on: bool) -> void:
	var c: Transform3D = main.cam.global_transform
	for i in 4:
		var mm := _mm[i].multimesh
		mm.visible_instance_count = 1 if on else 0
		mm.custom_aabb = AABB(c.origin - Vector3.ONE * 60.0, Vector3.ONE * 120.0)
		mm.set_instance_transform(0, Transform3D(Basis(), c.origin - c.basis.z * 8.0 + c.basis.x * (i - 1.5)))

## باب السور وأبواب المباني (نفس حساب FacilityBuilder)
func _facility_ends(a: Area) -> void:
	var f := a.f
	var hw := float(f["w"]) * 0.5
	var hd := float(f["d"]) * 0.5
	var gw := FacilityBuilder.GATE_W
	var g := End.new()
	g.out = (a.world(Vector2(0, 1)) - a.world(Vector2.ZERO)).normalized()
	g.p = a.world(Vector2(clampf(float(f.get("gate", 0.0)), -hw + gw, hw - gw), hd)); g.area = a
	a.gate = g
	for b: Array in f.get("blocks", []):
		var w: float = b[2]; var d: float = b[3]; var r: float = b[4]
		if w * d < 60.0: continue
		if w < d: r += PI * 0.5; var sw := w; w = d; d = sw
		if Vector2(sin(r), cos(r)).dot(Vector2(-float(b[0]), -float(b[1]))) < 0.0: r += PI
		for u: float in ([0.0] if w < 16.0 else [-0.25, 0.25]):
			var e := End.new()
			var v := Vector2(sin(r), cos(r))
			var mid := Vector2(b[0], b[1]) + Vector2(cos(r), -sin(r)) * w * u
			e.out = (a.world(v) - a.world(Vector2.ZERO)).normalized()
			e.p = a.world(mid + v * (d * 0.5 - (2.9 if d >= 7.0 and w >= 12.0 else 0.6)))
			e.thru = true; e.area = a; e.lift = 0.18 if d >= 7.0 and w >= 12.0 else 0.0
			a.inner.append(e)

# ------------------------------------------------------------------ كم زول، وماشي وين
## 0..1 حسب الساعة والمطر (تقدير مننا)
static func busy(h: float, rain: float) -> float:
	var k := smoothstep(5.2, 7.0, h) * (1.0 - 0.45 * smoothstep(12.2, 13.4, h) * (1.0 - smoothstep(14.8, 16.0, h)))
	k *= (1.0 - 0.45 * smoothstep(19.0, 20.5, h)) * (1.0 - smoothstep(21.0, 23.0, h))
	return k * (1.0 - 0.7 * smoothstep(0.2, 0.5, rain))

## نسبة كل غرض للمكان ده في الساعة دي
static func pull(kind: String, h: float) -> float:
	match kind:
		"shop": return 5.0 * smoothstep(6.8, 8.0, h) * (1.0 - 0.6 * smoothstep(12.3, 13.2, h) * (1.0 - smoothstep(14.2, 15.2, h))) * (1.0 - smoothstep(18.0, 20.0, h))
		"school": return 9.0 if (h > 6.3 and h < 7.8) or (h > 12.8 and h < 14.4) else (0.6 if h > 7.8 and h < 12.8 else 0.0)
		"public", "hq": return 3.0 * smoothstep(7.4, 8.4, h) * (1.0 - smoothstep(14.0, 15.0, h))
		"mosque": 
			for t: float in [5.0, 12.6, 16.0, 18.5, 19.8]: if absf(h - t) < 0.45: return 7.0
			return 0.0
		"police": return 0.5 + 1.2 * smoothstep(8.0, 9.0, h) * (1.0 - smoothstep(17.0, 19.0, h))
		"prison": return 1.4 if h > 9.0 and h < 13.0 else 0.0
		"yard": return smoothstep(5.6, 6.4, h) * (1.0 - smoothstep(20.5, 21.8, h)) * (0.5 if h > 11.5 and h < 14.0 else 1.0)
		"commute": return 5.0 if (h > 6.2 and h < 7.7) or (h > 13.0 and h < 14.4) else (1.6 if (h > 7.7 and h < 8.8) or (h > 14.4 and h < 17.6) else 0.0)
		"in_school": return 12.0 if h > 10.0 and h < 10.6 else (1.5 if h > 6.8 and h < 13.6 else 0.0)
		"in_health": return 2.0 + 2.5 * smoothstep(6.5, 8.0, h) * (1.0 - smoothstep(18.0, 20.0, h))
		"in_public", "in_hq": return 2.0 if h > 8.0 and h < 14.8 else 0.0
		"in_police": return 2.2 if h > 6.5 and h < 21.0 else 0.7
		"in_prison": return 3.0 if (h > 8.5 and h < 11.2) or (h > 15.5 and h < 17.5) else 1.0
		"in_base": return 3.5 if h > 5.6 and h < 20.5 else 0.8
		"health": return 1.2 + 6.0 * smoothstep(6.0, 7.5, h) * (1.0 - smoothstep(18.0, 21.0, h))
		"visit": return (1.0 + 2.0 * smoothstep(15.5, 17.0, h)) * smoothstep(5.5, 7.0, h) * (1.0 - smoothstep(20.5, 22.5, h))
	return 0.0

func _at_player() -> Vector2: return Vector2(main.player.pos.x, main.player.pos.z)
func see() -> float: return SEE[Quality.tier]

func wanted() -> int:
	var k := busy(WorldClock.hour, WorldClock.rain)
	var room := _doors.size() / 5.0 + _shops.size() / 3.0
	for a in _near:
		if a.kind in ["health", "police", "prison", "base"]: k = maxf(k, 0.2)             # المستشفى فاتح طول الليل
		if a.gate: room += 3.0 + (a.spots.size() * 0.45 if a.dist(_at_player()) < 25.0 else 0.0)
	room += mini(_yards.size(), 3)
	if scared > 0.0: k *= 0.35                                        # في ضرب نار: الشوارع بتفضى
	var c := GraphicsSettings.crowd_k()
	return ceili(minf(float(DebugShot.args.get("walkers", MAX[Quality.tier] * c)), room * c) * k - 0.2)

func _scan(c: Vector2) -> void:
	_at = c
	_doors.clear(); _shops.clear(); _near.clear(); _yards.clear()
	var r := see() * 0.8
	var o := Vector2i((c / CELL).floor())
	var n := ceili(r / CELL)
	for dx in range(-n, n + 1):
		for dy in range(-n, n + 1):
			var k := o + Vector2i(dx, dy)
			for e: End in doors.get(k, []): if e.p.distance_to(c) < r: _doors.append(e)
			for e: End in shops.get(k, []): if e.p.distance_to(c) < r: _shops.append(e)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for y: Yard in yards.get(o + Vector2i(dx, dy), []): if y.c.distance_to(c) < 42.0: _yards.append(y)
	for a in areas:
		if a.ready and a.dist(c) < r: _near.append(a)
	for e: End in _shops:
		if e.area: continue
		for a in _near: if a.dist(e.p) < 6.0: e.area = a

## الشبكات بتتجهّز شوية شوية لما نقرّب
func _areas(c: Vector2, rows: int) -> bool:
	for a in areas:
		if a.ready or a.dist(c) > 210.0: continue
		var r := Vector2(a.f["w"], a.f["d"]).length() * 0.5 + Area.EDGE
		for q: Vector2 in [Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r)]:
			if not main.world.collided.has(WorldData.tile_key(a._o.x + q.x, a._o.y + q.y)): return false
		a.step(rows)
		if a.ready: _at = Vector2(1e9, 0)
		return true
	return false

# ------------------------------------------------------------------ مشوار جديد
func _pick(a: Array) -> Variant: return a[_rng.randi() % a.size()]

func _open(e: End) -> bool:
	if e.shop != Vector2.INF and not People.shop_open(People.seed_of(e.shop.x, e.shop.y), WorldClock.hour): return false
	return not list.any(func(w: Walker) -> bool: return w.b == e)

func _shop_for(c: Vector2, most: float) -> End:
	for i in 8:
		var e: End = _pick(_shops)
		if e.p.distance_to(c) < most and _open(e): return e
	return null

## باب بيت معقول للمكان ده (ما بعيد شديد)، أو شارع بعيد ما باين لو ما في
func _home(c: Vector2) -> End:
	var best: End = null
	var bd := 1e9
	if not _doors.is_empty() and _rng.randf() < 0.75:
		for i in 6:
			var e: End = _pick(_doors)
			var d := e.p.distance_to(c)
			if d < 22.0 or e.area: continue
			d = absf(d - 70.0) + _rng.randf() * 60.0
			if d < bd: bd = d; best = e
		if best: return best
	return _street()

func _street() -> End:
	var star := traffic.graph.star
	for i in 10:                            # من آخر الشارع
		if traffic._ring.is_empty(): break
		var id: int = traffic._ring[_rng.randi() % traffic._ring.size()]
		var p := star.get_point_position(id)
		var d := p.distance_to(_at)
		if d > see() * 0.5 and d < see() * 0.85 and WorldData.in_play(p.x, p.y) and not _seen(p):
			var e := End.new(); e.p = p; e.node = id
			return e
	return null

## [السبب، من، لحدي]
func _trip() -> Array:
	var h: float = WorldClock.hour
	var bag := {}
	if not _shops.is_empty(): bag["shop"] = pull("shop", h) * (1.0 if _shops.size() < 12 else 2.2)
	if _doors.size() > 3: bag["visit"] = pull("visit", h); bag["commute"] = pull("commute", h)
	if not _yards.is_empty(): bag["yard"] = pull("yard", h) * minf(_yards.size(), 3) * 0.9
	for a in _near:
		if a.inner.is_empty(): continue
		bag[a] = pull(a.kind, h)
		if a.spots.size() > 2: bag[[a]] = pull("in_" + a.kind, h) * (1.0 if a.dist(_at) < 25.0 else 0.25)
	var sum := 0.0
	for k: Variant in bag: sum += bag[k]
	if sum <= 0.0: return []
	var x := _rng.randf() * sum
	for k: Variant in bag:
		x -= bag[k]
		if x > 0.0: continue
		if k is String and k == "visit":
			var a: End = _pick(_doors)
			var b := _home(a.p)
			return ["visit", a, b] if b and b != a else []
		if k is String and k == "yard":                      # من الأوضة للحوش
			var y: Yard = _pick(_yards)
			return ["yard", _pick(y.rooms), _pick(y.spots)] if list.filter(func(w: Walker) -> bool: return w.b.yard == y.id).size() < 3 else []
		if k is String and k == "commute":                   # مدرسة وشغل بعيد: من الباب لآخر الشارع، وبالعكس
			var a: End = _pick(_doors)
			var b := _street()
			if b == null: return []
			var kid := (h < 7.7 or (h > 13.0 and h < 14.4)) and _rng.randf() < 0.75
			return ["school" if kid else "work", a, b] if h < 10.0 else ["school" if kid else "work", b, a]
		if k is Array:                                       # جوه المرفق
			var ar: Area = k[0]
			var b: End = _pick(ar.spots)
			var a: End = _pick(ar.inner)
			return ["in_" + ar.kind, a, b] if b.p.distance_to(a.p) > 4.0 else []
		if k is String:
			var a := _shop_for(_at, 1e9)
			if a == null: return []
			var b: End = _shop_for(a.p, 60.0) if a.area and _rng.randf() < (0.6 if _shops.size() > 40 else 0.35) else null      # كان في دكان تاني
			if b == null or b == a: b = _home(a.p)
			return ["shop", b, a] if b else []
		var ar: Area = k
		var inn: End = _pick(ar.inner)
		var home := _home(ar.gate.p)
		if home == null: return []
		var going := 0.5
		if ar.kind == "school": going = 1.0 if h < 9.0 else 0.0
		elif ar.kind == "mosque":
			for t: float in [5.0, 12.6, 16.0, 18.5, 19.8]: if absf(h - t) < 0.45: going = 1.0 if h < t + 0.08 else 0.0
		elif ar.kind == "public": going = 0.8 if h < 10.0 else 0.35
		return [ar.kind, home, inn] if _rng.randf() < going else [ar.kind, inn, home]
	return []

# ------------------------------------------------------------------ الدرب: خطوة في كل فريم
func _start(why: String, a: End, b: End, w: Walker, anywhere: bool) -> void:
	_job = {"n": 0, "why": why, "a": a, "b": b, "w": w, "any": anywhere, "lap": 0}

## الطرف فيهو حيطة؟ نجرّب في نص الشارع مرة واحدة
func _narrow(k: int, p: Vector2) -> bool:
	_job["bad"] = [k, p]
	if _job["lap"] == 1 or not _job.has("ids"): return true
	_job["lap"] = 1; _job["n"] = 2
	return false

## نقطة الشارع القدام الباب
func _node(e: End) -> int:
	var star := traffic.graph.star
	if e.node >= 0: return e.node
	if e.area and e.area.gate: return star.get_closest_point(e.area.gate.p + e.area.gate.out * 6.0)
	if e.area:                                             # السوق: أقرب شارع برّه
		var best := -1; var bd := 1e9
		for id in traffic.graph._near(e.p):
			var p := star.get_point_position(id)
			var d := p.distance_to(e.p)
			if e.area.dist(p) < Area.EDGE - 2.0 and d < bd: bd = d; best = id
		return best if best >= 0 else star.get_closest_point(e.p)
	return star.get_closest_point(e.p + e.out * 5.0)

## من الباب لحدي الشارع
func _lead_out(e: End, node: int) -> PackedVector2Array:
	var q := traffic.graph.star.get_point_position(node)
	if e.node >= 0: return PackedVector2Array([q])
	var o := e.p + e.out * (1.8 if e.area else 2.4)
	if not e.via.is_empty(): var v := PackedVector2Array([e.p]); v.append_array(PackedVector2Array(e.via)); return v
	if e.area == null: return PackedVector2Array([e.p, o])
	var p := e.area.path(o, q if e.area.dist(q) < Area.EDGE - 1.0 else e.area.gate.p + e.area.gate.out * 4.0 if e.area.gate else q)
	if p.is_empty(): return p
	p.insert(0, e.p)
	return p

## true = خلص (نفع أو ما نفع: _job["line"])
func _work() -> bool:
	var a: End = _job["a"]
	var b: End = _job["b"]
	match _job["n"]:
		0:
			if a.yard >= 0 and a.yard == b.yard:
				_job["raw"] = PackedVector2Array([a.p, a.p + a.out * (1.3 if a.thru else 0.3), b.p + b.out * (1.3 if b.thru else 0.3), b.p]); _job["n"] = 3
				return false
			if a.area and a.area == b.area:
				var p := a.area.path(a.p + a.out * 1.8, b.p + b.out * 1.8)
				if p.is_empty(): return true
				p.insert(0, a.p); p.append(b.p)
				_job["raw"] = p; _job["n"] = 3
				return false
			_job["na"] = _node(a); _job["nb"] = _node(b)
			_job["ids"] = traffic.graph.star.get_id_path(_job["na"], _job["nb"])
		1:
			var l1 := _lead_out(a, _job["na"])
			var l2 := _lead_out(b, _job["nb"])
			if l1.is_empty() or l2.is_empty(): return true
			_job["l1"] = l1; _job["l2"] = l2
		2:
			var l1: PackedVector2Array = _job["l1"]
			var l2: PackedVector2Array = (_job["l2"] as PackedVector2Array).duplicate()      # reverse تحت بيقلب الأصل، والمحاولة التانية بتلقاهو مقلوب
			var ids: PackedInt64Array = _job["ids"]
			var lane := PackedVector2Array()
			if ids.size() >= 4:
				var l := traffic.drive_line(ids, {}, 0.9 if _job["lap"] == 0 else 0.25, 3.6, 2.2)
				if not l.is_empty(): lane = l[0]
			var e1 := l1[l1.size() - 1]
			var e2 := l2[l2.size() - 1]
			var i0 := 0; var i1 := lane.size() - 1
			for i in lane.size(): if (lane[i] - e1).length() < (lane[i0] - e1).length() - 0.5 and i < 14: i0 = i
			for i in range(lane.size() - 1, i0, -1): if (lane[i] - e2).length() < (lane[i1] - e2).length() - 0.5 and i > lane.size() - 15: i1 = i
			var raw := l1.duplicate()
			_job["r0"] = _len(raw)
			for i in range(i0, i1 + 1): raw.append(lane[i])
			_job["r1"] = _len(raw)
			l2.reverse()
			raw.append_array(l2)
			if _len(raw) > 420.0: return true
			_job["raw"] = raw
		3:                                  # نقطة كل 1.2 م، والأركان مدوّرة
			var raw: PackedVector2Array = _job["raw"]
			var pts := PackedVector2Array([raw[0]])
			for i in range(1, raw.size()):
				var d := raw[i].distance_to(pts[pts.size() - 1])
				if d < 0.5 and i < raw.size() - 1: continue
				var q := pts[pts.size() - 1]
				var n := maxi(1, roundi(d / 1.2))
				for k in range(1, n + 1): pts.append(q.lerp(raw[i], float(k) / n))
			for r in 2:
				var c := pts.duplicate()
				for i in range(2, pts.size() - 2): pts[i] = c[i] * 0.4 + (c[i - 1] + c[i + 1]) * 0.3
			_job["pts"] = pts; _job["i"] = 0
		4:                                  # برّه الحيطان
			var pts: PackedVector2Array = _job["pts"]
			var i: int = _job["i"]
			var e := mini(i + 24, pts.size())
			while i < e:
				var from_a := i * 1.2; var from_b := (pts.size() - 1 - i) * 1.2
				if not ((a.thru and from_a < 1.4) or (b.thru and from_b < 1.4)):
					var p := pts[i]
					for k in 3:
						var q := Collision.collide(Vector3(p.x, 0, p.y), R0 + 0.06)
						if absf(q.x - p.x) + absf(q.z - p.y) < 0.01: break
						p = Vector2(q.x, q.z)
					var q := Collision.collide(Vector3(p.x, 0, p.y), R0 * 0.7)
					if absf(q.x - p.x) + absf(q.z - p.y) > 0.05 or p.distance_to(pts[i]) > 1.6: return _narrow(1, p)      # جوه مبنى: الدرب ده ما بينفع
					if i > 0:
						if p.distance_to(pts[i - 1]) > 3.4: return _narrow(2, p)
						for k: float in [0.25, 0.5, 0.75]:             # حيطة رفيعة بين النقطتين
							var m := pts[i - 1].lerp(p, k)
							var z := Collision.collide(Vector3(m.x, 0, m.y), 0.1)
							if absf(z.x - m.x) + absf(z.z - m.y) > 0.02: return _narrow(3, p)
					pts[i] = p
				i += 1
			_job["pts"] = pts; _job["i"] = i
			if i < pts.size(): return false
			_job["line"] = pts
			return true
	_job["n"] += 1
	return false

static func _len(p: PackedVector2Array) -> float: return RoadGraph.length(p)

## الدرب جهز
func _done() -> void:
	var j := _job
	_job = {}
	var w: Walker = j["w"]
	if not j.has("line") or (j["line"] as PackedVector2Array).size() < 4:
		var y := "nopath %d %s" % [j["n"], j.get("bad", [0])[0]]
		lost[y] = lost.get(y, 0) + 1
		if DebugShot.args.has("paths"): print("  hit path: %s from %s (%s) to %s step %d %s" % [j["why"], (j["a"] as End).p.round(), "door" if (j["a"] as End).thru else "", (j["b"] as End).p.round(), j["n"], j.get("bad", "")])
		if w: w.tries += 1; w.stand = 2.0 + _rng.randf() * 3.0
		if j.has("call"): _call_again(j["call"])
		return
	var line: PackedVector2Array = j["line"]
	if w:                                   # واقف كان مستني
		if not list.has(w): return
		w.a = j["a"]; w.b = j["b"]; w.set_line(line); w.next = false; w.tries = 0; w.stand = 0.0
		return
	var len := RoadGraph.length(line)
	var at := 0.0
	var a: End = j["a"]
	if j["any"]: at = _rng.randf() * len * 0.9
	elif not a.thru and [0, 1, 2, 3].any(func(k: int) -> bool: return _seen(line[k])):
		if j.has("call"): _call_again(j["call"])
		return
	var n := 1
	if j["why"] in ["visit", "school", "mosque", "health", "in_school"] and _rng.randf() < 0.45: n = 2 if _rng.randf() < 0.7 else 3
	var lead: Walker = null
	for i in n:
		w = _person(j["why"])
		w.a = a; w.b = j["b"]
		if j["why"] == "shop": w.stops = _rng.randi_range(1, 4 if _shops.size() > 40 else 2)
		elif j["why"] == "yard" or str(j["why"]).begins_with("in_"): w.stops = _rng.randi_range(2, 5)
		w.set_line(line, maxf(at - i * 0.35, 0.0))
		w.lat = [0.0, 0.85, -0.85][i]
		if lead: w.pace = lead.pace; w.lead = lead
		else: lead = w
		if i > 0 and at < 1.0: w.stand = i * 1.1            # بيطلعوا من الباب واحد ورا التاني
		w.pos = w.point(w.s); w.h = atan2(w.dir().x, w.dir().y)
		w.y = WorldData.get_height(w.pos.x, w.pos.y)
		if j["why"] == "shop" and a.shop == Vector2.INF and not a.thru and a.node < 0: w.item = 1.0
		if j["why"] == "bus" and _rng.randf() < 0.7: w.item = 1.0                                             # شايل شنطتو
		if a.area and a.area.kind in ["health"] and _rng.randf() < 0.4: w.item = 1.0                             # روشتة ودوا
		list.append(w)

func _person(why: String) -> Walker:
	var w := Walker.new()
	w.why = why; w.seed = _rng.randf()
	var r := _rng.randf()
	if why.begins_with("in_"): return _staff(w, why, r)
	match why:
		"yard":                                            # أولاد بيجرو، والأم والأب في شغل البيت
			w.kind = 2 if r < 0.34 else (3 if r < 0.62 else (1 if r < 0.88 else 0))
			w.colour = Color(str(_pick([TrafficBike.SHIRTS, People.TOBES, People.TOBES, People.ROBES][[2, 3, 1, 0].find(w.kind)])))
			w.size = _rng.randf_range(0.6, 0.86) if w.kind > 1 else _rng.randf_range(0.95, 1.03)
			w.pace = _rng.randf_range(1.6, 2.7) if w.kind > 1 else _rng.randf_range(0.8, 1.15)
			return w
		"school":
			w.kind = 2 if r < 0.5 else 3
			w.colour = Color(UNIFORM_B if w.kind == 2 else UNIFORM_G)
			w.size = _rng.randf_range(0.72, 0.92); w.item = 2.0; w.pace = _rng.randf_range(1.2, 1.55)
			if r > 0.94: w.kind = 0; w.size = 1.0; w.item = 1.0; w.colour = Color("f1ede4")        # أستاذ
			return w
		"mosque": w.kind = 0 if r < 0.85 else 2
		"health": w.kind = 1 if r < 0.5 else (0 if r < 0.85 else 2)
		_: w.kind = 0 if r < 0.42 else (1 if r < 0.78 else 2)
	var pal: Array = People.TOBES if w.kind == 1 else (TrafficBike.SHIRTS if w.kind == 2 else People.ROBES)
	w.colour = Color(str(_pick(pal))) * _rng.randf_range(0.92, 1.04)
	w.size = _rng.randf_range(0.94, 1.04)
	w.pace = _rng.randf_range(0.95, 1.4) * (0.9 if w.kind == 1 else 1.0)
	return w

## الناس الشغالين جوه المرفق
func _staff(w: Walker, why: String, r: float) -> Walker:
	w.pace = _rng.randf_range(1.0, 1.4); w.kind = 2; w.colour = Color("e8ecea")
	match why:
		"in_school":
			if WorldClock.hour > 10.0 and WorldClock.hour < 10.65:         # الفسحة: جري ولعب
				w.kind = 2 if r < 0.55 else 3
				w.colour = Color(UNIFORM_B if w.kind == 2 else UNIFORM_G); w.size = _rng.randf_range(0.7, 0.9); w.pace = _rng.randf_range(2.0, 3.0)
			elif r < 0.6: w.kind = 1; w.colour = Color(FacilityLife.WHITE_TOBE)
		"in_health": w.kind = 1 if r < 0.7 else 2; w.colour = Color(FacilityLife.WHITE_TOBE)
		"in_hq":
			if r < 0.3: w.colour = Color("e08a2a")                         # عمال البلدية
			elif r < 0.6: w.kind = 0; w.colour = Color("f1ede4")
			elif r < 0.75: w.kind = 1; w.colour = Color(str(_pick(People.TOBES)))
			w.item = 1.0 if r > 0.5 else 0.0
		"in_public": w.kind = 0 if r < 0.4 else (1 if r < 0.6 else 2); w.colour = Color(str(_pick(People.TOBES if w.kind == 1 else (People.ROBES if w.kind == 0 else TrafficBike.SHIRTS))))
		"in_police": w.colour = Color(FacilityLife.POLICE)
		"in_prison": w.colour = Color("6f7f6a")
		"in_base": w.colour = Color(FacilityLife.ARMY); w.pace *= 1.0 if r < 0.6 else 1.9
	return w

func _seen(p: Vector2) -> bool: return traffic.seen(Vector3(p.x, WorldData.get_height(p.x, p.y), p.y))

# ------------------------------------------------------------------ الظهور والاختفاء
func clear() -> void:
	list.clear(); calls.clear(); _job = {}; _t = 0.0; _first = true; _at = Vector2(1e9, 0)

func _manage(c: Vector2, dt: float) -> void:
	if c.distance_to(_at) > 25.0:
		if c.distance_to(_at) > 220.0 and _at.x < 1e8: clear()
		if _first: while _areas(c, 40): pass
		_scan(c)
	_herd_near = traffic._herd.any(func(t: Array) -> bool: return (t[0] as Vector2).distance_to(c) < see())
	var want := wanted()
	var extra := list.size() - want
	for i in range(list.size() - 1, -1, -1):
		var w := list[i]
		var d := w.pos.distance_to(c)
		if d > see() * 1.25: list.remove_at(i); lost["far"] = lost.get("far", 0) + 1; continue
		var gone := d > see() or (d > see() * 0.72 and w.vel().dot(w.pos - c) > 0.0) or (extra > 0 and d > 30.0 and w.why != "bus") or w.tries > 3 or (w.b.node >= 0 and w.left() < 2.0) or w.stuck > 14.0
		w.unseen = w.unseen + dt if gone and not _seen(w.pos) else 0.0
		if w.unseen > 1.0:
			list.remove_at(i); extra -= 1
			var r := "gone" if d > see() * 0.75 else ("extra" if extra >= 0 else ("tries" if w.tries > 3 else ("stuck" if w.stuck > 14.0 else "street")))
			lost[r] = lost.get(r, 0) + 1
	if _first:
		_first = false
		for i in want * 3:
			if list.size() >= want: break
			var t := _trip()
			if t.is_empty(): continue
			_start(t[0], t[1], t[2], null, true)
			while not _work(): pass
			_done()
		return
	if not _job.is_empty(): return
	if not calls.is_empty():
		var q: Array = calls.pop_front()
		var e := _home((q[0] as End).p)
		if e: _start("bus", e if q[1] else q[0], q[0] if q[1] else e, null, false); _job["call"] = q
		return
	for w in list:
		if w.next and w.stand <= 0.0:
			_again(w)
			if not _job.is_empty(): return
	if list.size() < want:
		var t := _trip()
		if not t.is_empty(): _start(t[0], t[1], t[2], null, false)

## الدرب ما نفع: بيت تاني
func _call_again(q: Array) -> void:
	if q.size() < 3: q.append(0)
	q[2] += 1
	if q[2] < 8: calls.append(q)

## البص قام: الما لحقو يرجعو
func missed(door: End) -> void:
	calls.assign(calls.filter(func(q: Array) -> bool: return q[0] != door))
	if not _job.is_empty() and _job["b"] == door: _job = {}
	for w in list:
		if w.b != door: continue
		var e := End.new(); e.p = w.pos; e.out = Vector2(sin(w.h), cos(w.h))
		w.b = e; w.next = true; w.stand = 1.0 + _rng.randf() * 3.0; w.stops = 0

## خلّص من الدكان: دكان تاني، أو البيت
func _again(w: Walker) -> void:
	var e: End = null
	if w.why == "yard" or w.why.begins_with("in_"):        # نقطة تانية، أو يرجع الأوضة
		var rooms: Array = []; var spots: Array = []
		if w.b.area: rooms = w.b.area.inner; spots = w.b.area.spots
		else:
			for y: Yard in _yards: if y.id == w.b.yard: rooms = y.rooms; spots = y.spots
		if rooms.is_empty(): w.tries += 1; w.stand = 3.0; return
		e = _pick(spots if w.stops > 0 and w.tries < 2 else rooms)
		if e == w.b: w.stand = 0.4; return
		_start(w.why, w.b, e, w, false)
		return
	if w.stops > 0 and not _shops.is_empty(): e = _shop_for(w.pos, 45.0)
	if e == null: e = _home(w.pos)
	if e: _start(w.why, w.b, e, w, false)
	else: w.tries += 1; w.stand = 3.0

# ------------------------------------------------------------------ يشوف قدامو
func _look(w: Walker, c: Vector2) -> void:
	w.hold = false
	w.side_goal = 0.0
	if w.stand > 0.0: return
	var f := w.dir()
	var r := Vector2(-f.y, f.x)
	if w.lat != 0.0:
		w.lat_goal = 1.0
		for m: float in [0.0, 1.2, 2.6]:
			var q := w.line[mini(w.seg + int(m), w.line.size() - 1)]
			for k: float in [0.5, 1.0]:
				var z := q + r * w.lat * k
				var e := Collision.collide(Vector3(z.x, 0, z.y), R0)
				if absf(e.x - z.x) + absf(e.z - z.y) > 0.02: w.lat_goal = 0.0
	var near_end := w.s < 2.5 or w.left() < 2.5
	# الناس والبهايم واللاعب: يتزحزح منهم
	var best := 2.6
	var pr: float = 1.3 if main.player.ride or main.player.on_moto else 0.4
	var tight := [false]
	var seen_pl := [false]
	var dodge := func(p: Vector2, rad: float, is_player: bool) -> void:
		var d := p - w.pos
		if absf(d.x) > 5.0 or absf(d.y) > 5.0: return
		var ahead := d.dot(f)
		var la := d.dot(r)
		if ahead < -rad or ahead > best + rad or absf(la) > rad + 0.42: return
		best = maxf(ahead, 0.0)
		var sgn := -1.0 if la > 0.0 else 1.0
		var go := clampf(sgn * (rad + 0.55) + la + w.side, -1.8, 1.8)
		if is_player:                                    # الجنب دا حيطة؟ الجنب التاني. الاتنين حيطة؟ يستنى
			seen_pl[0] = true
			if w.turn != 0.0: sgn = w.turn; go = clampf(sgn * (rad + 0.55) + la + w.side, -1.8, 1.8)
			if not _free_side(w, r, go, ahead):
				var other := clampf(-sgn * (rad + 0.55) + la + w.side, -1.8, 1.8)
				if _free_side(w, r, other, ahead): go = other; sgn = -sgn
				else: tight[0] = true
			w.turn = sgn
		w.side_goal = go
		if is_player and ahead > 0.1 and ahead < rad + 0.55 and absf(la) < rad + 0.2: w.hold = true
	if not near_end:
		for o in list:
			if o == w or o.lead == w or w.lead == o or (w.lead and w.lead == o.lead): continue
			if absf(o.pos.x - w.pos.x) > 3.0 or absf(o.pos.y - w.pos.y) > 3.0 or (o.v > 0.3 and o.vel().dot(f) > 0.3): continue
			dodge.call(o.pos, 0.25, false)
		if _herd_near:
			for t: Array in traffic._herd: if absf(t[0].x - w.pos.x) < 5.0 and absf(t[0].y - w.pos.y) < 5.0: dodge.call(t[0], t[1], false)
	dodge.call(c, pr, true)
	if not seen_pl[0]: w.turn = 0.0; w.faced = 0.0
	elif w.hold:
		w.faced += 0.2
		if w.faced > (12.0 if tight[0] else 3.0): w.hold = false
	# العربات: ما يقطع قدامها
	if not w.road and (traffic.amb == null or traffic.amb.flat().distance_squared_to(w.pos) > 400.0): return
	var next := w.pos + f * 1.5
	for b in traffic.bikes:
		var d := w.pos - b.flat()
		if absf(d.x) < 6.0 and absf(d.y) < 6.0:             # لاصق في عربة ماشية بالراحة: ما يمشي جواها
			var fw := b.forward()
			var k := d.dot(fw)
			var lv := d.dot(b.right())
			if absf(k) < b.half_len + 0.5 and absf(lv) < b.wide + 0.35:
				if k < -b.half_len + 0.4 and f.dot(fw) > 0.5 and w.stuck < 9.0: w.hold = true; return
				var ou := b.right() * (1.0 if lv >= 0.0 else -1.0)
				var ls := ou.dot(r)
				if absf(ls) > 0.3: w.side_goal = clampf(w.side + signf(ls) * (b.wide + 0.6 - absf(lv)), -2.6, 2.6); return
		if b.v < 0.8 or absf(b.position.x - w.pos.x) > 32.0 * Pace.K or absf(b.position.z - w.pos.y) > 32.0 * Pace.K: continue
		var m := b.wide + 0.6
		var now := 1e9; var then := 1e9; var at := Vector2.ZERO
		var from := clampi(int(b.half_len / TrafficBike.STEP), 0, b.path.size())
		for k in range(from, b.path.size()):
			var dn := b.path[k].distance_squared_to(w.pos)
			if dn < now: now = dn; at = b.path[k]
			then = minf(then, b.path[k].distance_squared_to(next))
		if now > m * m and then < m * m and w.stuck < 9.0: w.hold = true; return
		if now < m * m and b.flat().distance_to(w.pos) < 9.0 + b.v:         # جاية عليهو: يفسح ليها
			var la := (w.pos - at).dot(r)
			w.side_goal = clampf(w.side + (1.0 if la > 0.0 else -1.0) * (m - sqrt(now) + 0.25), -2.4, 2.4)

func _free_side(w: Walker, r: Vector2, side: float, ahead: float) -> bool:
	for m: float in [0.0, maxf(ahead, 0.5)]:
		var q := w.point(w.s + m) + r * side
		var e := Collision.collide(Vector3(q.x, 0, q.y), R0)
		if absf(e.x - q.x) + absf(e.z - q.y) > 0.03: return false
	return true

# ------------------------------------------------------------------ كل فريم
func _process(dt: float) -> void:
	if main == null or main.player == null or not main.hud.started: return
	var t0 := Time.get_ticks_usec()
	tick(minf(dt, 0.1))
	us = Time.get_ticks_usec() - t0

func tick(dt: float) -> void:
	var c := _at_player()
	_clock += dt
	scared = maxf(0.0, scared - dt)
	_t -= dt
	var t0 := Time.get_ticks_usec()
	var what := "step"
	if _t <= 0.0 and not frozen: _t = 0.3; what = "manage"; _manage(c, 0.3)
	elif not _job.is_empty():
		what = "job%d" % _job["n"]
		if _work(): _done()
	elif not frozen: what = "area"; _areas(c, 1)
	prof[what] = maxi(prof.get(what, 0), Time.get_ticks_usec() - t0)
	t0 = Time.get_ticks_usec()
	_turn += 1
	var cam: Transform3D = main.cam.global_transform
	var n := [0, 0, 0, 0]
	var old := _now * 4
	_now = (_now + 1) % ring
	var set := _now * 4
	var i := list.size() - 1
	while i >= 0:
		var w := list[i]
		w.owed += dt
		var to := Vector2(w.pos.x - cam.origin.x, w.pos.y - cam.origin.z)
		var behind := -to.dot(Vector2(cam.basis.z.x, cam.basis.z.z)) < -4.0
		var d2 := to.length_squared()
		if (i + _turn) % (3 if behind or d2 > 3600.0 else (2 if d2 > 700.0 else 1)) != 0: pass
		else:
			_step(w, w.owed, c)
			w.owed = 0.0
			if w.b.thru and w.left() < 0.05 and not w.next: list.remove_at(i); i -= 1; lost["door"] = lost.get("door", 0) + 1; continue
		if not behind and n[w.kind] < 48:
			var mm := _mm[set + w.kind].multimesh
			var k: int = n[w.kind]
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, w.h).scaled(Vector3.ONE * w.size), Vector3(w.pos.x, w.y, w.pos.y)))
			mm.set_instance_custom_data(k, Color(w.phase, w.amt - w.talk, w.seed, w.item + w.wave * 0.45))
			mm.set_instance_color(k, w.colour)
			n[w.kind] = k + 1
		i -= 1
	prof["all_steps"] = prof.get("all_steps", 0) + Time.get_ticks_usec() - t0
	for k in 4:
		var mm := _mm[set + k].multimesh
		if old != set: _mm[old + k].multimesh.visible_instance_count = 0
		if n[k] > 0: mm.custom_aabb = AABB(cam.origin - Vector3(160, 60, 160), Vector3(320, 120, 320))
		mm.visible_instance_count = n[k]

## طلقة هنا: كل زول قريب بيجري، والماشي عليها بيرجع بي دربو (actors/gunfight.gd)
var scared := 0.0
func scare(at: Vector2, r: float) -> void:
	scared = 40.0
	for w in list:
		if w.pos.distance_to(at) > r: continue
		var fresh := w.panic <= 0.0
		w.panic = _rng.randf_range(7.0, 11.0); w.greet = 0.0; w.talk = 0.0; w.stand = 0.0; w.lead = null
		if fresh and w.a != null and w.line.size() > 3 and (w.next or w.dir().dot(w.pos - at) < 0.0) and (w.next or w.s > 1.5):
			var l := w.line.duplicate(); l.reverse()
			var s := w.length() - w.s
			var e := w.a; w.a = w.b; w.b = e
			w.set_line(l, s); w.next = false; w.tries = 0

func _step(w: Walker, dt: float, c: Vector2) -> void:
	w.think -= dt
	if w.think <= 0.0:
		w.think = 0.2 if w.pos.distance_to(c) < 30.0 else 0.4
		var tt := Time.get_ticks_usec()
		var l := w.length()
		w.road = w.stand <= 0.0 and not w.next and (w.s > 1.5 or not w.a.thru) and (l - w.s > 1.5 or not w.b.thru)
		_look(w, c)
		prof["look"] = prof.get("look", 0) + Time.get_ticks_usec() - tt
	_greet(w, dt, c)
	var want := 0.0
	if w.stand > 0.0:
		w.stand -= dt
	elif not w.next and not w.hold and (w.greet <= 0.0 or not w.halt): want = w.pace * minf(1.0, 0.45 + w.left())
	if w.panic > 0.0:
		w.panic -= dt
		if want > 0.0: want = maxf(want * 2.3, 3.1)
	if w.lead and list.has(w.lead) and not w.next and w.lead.stand <= 0.0: want *= clampf(1.0 + (w.lead.s - 0.3 - w.s) * 0.25, 0.6, 1.4)
	w.v = move_toward(w.v, want, dt * 2.6)
	w.stuck = w.stuck + dt if w.hold and w.v < 0.1 else maxf(0.0, w.stuck - dt * 0.5)
	var arrived := false
	if w.v > 0.01:
		w.s = minf(w.s + w.v * dt, w.length())
		if w.left() < 0.05 and not w.next: arrived = true
	w.side = move_toward(w.side, w.side_goal, dt * (0.45 + w.v * 0.5))
	var p := w.point(w.s)
	var f := w.dir()
	var ends := clampf(minf(w.s, w.left()) / 3.0, 0.0, 1.0)
	w.lat_k = move_toward(w.lat_k, w.lat_goal, dt * 1.2)
	var off := Vector2(-f.y, f.x) * (w.side + w.lat * w.lat_k * ends)
	if not ((w.a.thru and w.s < 1.5) or (w.b.thru and w.left() < 1.5)):
		for k: float in ([1.0, 0.6, 0.3, 0.0] if off.length_squared() > 0.001 else [0.0]):       # ضيّق؟ أقرب للخط
			var z := p + off * k
			var q := Collision.collide(Vector3(z.x, 0, z.y), R0)
			if k > 0.0:
				if absf(q.x - z.x) + absf(q.z - z.y) > 0.03: continue
				var wall := false
				for u: float in ([0.35, 0.7] if off.length_squared() * k * k > 0.8 else [0.5]):
					var mid := p + off * k * u
					var e := Collision.collide(Vector3(mid.x, 0, mid.y), 0.2)
					if absf(e.x - mid.x) + absf(e.z - mid.y) > 0.02: wall = true
				if wall: continue
			p = Vector2(q.x, q.z)
			break
	var mv := p - w.pos
	var most := (w.v + 0.9) * dt + 0.02                       # ركن حيطة ما بينطّطو
	if mv.length() > most and mv.length() < 9.0: p = w.pos + mv.normalized() * most
	mv = p - w.pos
	w.pos = p
	var gone := mv.length()
	w.phase = fmod(w.phase + gone / (STRIDE * w.size) * TAU, TAU)
	w.amt = move_toward(w.amt, clampf(w.v / 1.0, 0.0, 1.0), dt * 4.0)
	var at_shop := w.next or w.stand > 0.0 and w.left() < 0.05
	w.talk = move_toward(w.talk, 1.0 if at_shop and w.b.shop != Vector2.INF or at_shop and w.b.lift == 0.0 and not w.b.thru and w.b.node < 0 else 0.0, dt * 1.5)
	if w.amt > 0.05: w.talk = 0.0
	var face := atan2(-w.b.out.x, -w.b.out.y) if at_shop and w.b.node < 0 else (atan2(mv.x, mv.y) if gone > 0.004 and gone / dt > 0.35 else atan2(f.x, f.y))
	if w.greet > 0.0 and w.halt: face = atan2(c.x - w.pos.x, c.y - w.pos.y)
	w.h += clampf(angle_difference(w.h, face) * (1.0 - exp(-dt * 7.0)), -3.6 * dt, 3.6 * dt)
	var lift := 0.0
	if w.a.lift > 0.0: lift = w.a.lift * (1.0 - smoothstep(0.7, 1.4, w.s))
	if w.b.lift > 0.0: lift = maxf(lift, w.b.lift * (1.0 - smoothstep(0.7, 1.4, w.left())))
	w.y = WorldData.get_height(p.x, p.y) + lift
	if arrived and not w.b.thru:
		w.next = true
		if w.why == "yard" or w.why.begins_with("in_"): w.stand = _rng.randf_range(0.3, 2.5) if w.pace > 1.55 else _rng.randf_range(4.0, 18.0); w.stops -= 1
		elif w.b.node < 0: w.stand = _rng.randf_range(10.0, 38.0); w.stops -= 1; if _rng.randf() < 0.75: w.item = 1.0
		else: w.tries = 9; w.stand = 1e6                       # آخر الشارع: يختفي أول ما ما يكون باين

## السلام: لما تجي قريب منو بالراحة، بيقيف شوية ويلتفت عليك ويرفع يدو. لو في عربية قريبة من الشارع بيرفع يدو وهو ماشي. مرة في الدقيقتين لكل زول، وما كلهم سوا
const GREET_R := 4.2
const GREET_T := 2.1
var _clock := 0.0
var _greet_free := 0.0                 # متين ممكن الجاي يسلّم
func _greet(w: Walker, dt: float, c: Vector2) -> void:
	w.wave = move_toward(w.wave, 1.0 if w.greet > 0.35 else 0.0, dt * 3.2)
	if w.greet > 0.0:
		w.greet -= dt
		if w.pos.distance_squared_to(c) > 64.0: w.greet = 0.0
		return
	if scared > 0.0 or _clock < _greet_free or _clock - w.greeted < 120.0 or w.pos.distance_squared_to(c) > GREET_R * GREET_R: return
	var pl: Player = main.player
	if pl.on_moto or pl.lying or absf(pl.ride_speed if pl.ride else pl.speed) > 3.2 or (w.a.thru and w.s < 2.0) or (w.b.thru and w.left() < 2.0 and not w.next): return
	if w.road and w.pace > 1.55: return                            # بيجري في الشارع
	var to := (c - w.pos).normalized()
	if to.dot(Vector2(sin(w.h), cos(w.h))) < -0.35: return         # ضهرو عليك: ما شافك
	w.greet = GREET_T; w.greeted = _clock; w.halt = true
	if w.road:
		for b: TrafficBike in main.traffic.bikes:
			if Vector2(b.position.x, b.position.z).distance_squared_to(w.pos) < 1600.0: w.halt = false; break
	_greet_free = _clock + 2.6
	greets += 1
var greets := 0                        # للاختبار

## اللاعب ما بيدخل في زول
func push(p: Vector3, r: float) -> Vector3:
	for w in list:
		var dx := p.x - w.pos.x
		var dz := p.z - w.pos.y
		var m := r + 0.24
		var d2 := dx * dx + dz * dz
		if d2 >= m * m: continue
		var d := maxf(sqrt(d2), 0.01)
		p.x = w.pos.x + dx / d * m; p.z = w.pos.y + dz / d * m
	if main and main.get("life"): p = main.life.stores.push(p, r)      # رصّات الكراتين في مخزنك
	return main.crew.push(p, r) if main and main.get("crew") else p      # وعمال الجناين
