class_name DistrictBuilder
extends RefCounted
## الأحياء المفصّلة (الأول والشمالي والجنوبي والشرقي وحي السوق) + السوق.
## البيانات كلها من world.json (sectors.districts[].plots و sectors.market_district) — اتولّدت من خريطة OSM
## بـ tools/build_settlements.js. هنا بس بنحوّل كل «حوش» لمجسمات:
##   حيطان جالوص/طوب/ملبّسة، باب حديد بضلفتين، بيت في آخر الحوش، أوضة جانبية أو قطية، راكوبة وعنقريب،
##   حمّالة أزيار (وسبيل برّه الباب أحياناً)، شجرة في الحوش (نيم غالباً، وهجليج وطلح ودوم) ونيمة في الشارع، مصطبة.
## بيتبني «بلاطة بلاطة» مع الأرض (نفس بلاطات الـ 300 م) — الحيشان اللي مركزها جوه البلاطة بس،
## وكل حاجة MultiMesh (Scatter). العوائق (Collision) بتتسجّل أول مرة البلاطة تتبني بس.
## نفس الحوش بيطلع نفس الشكل كل مرة (البذرة = رقم الحوش).

const KEYS := ["wall", "gate", "houseMud", "houseZinc", "houseWhite", "houseBrick", "room", "tukul", "rakuba", "neem", "heglig", "acaciaA", "doumA",
	"zir", "angareb", "bench", "shops", "stallRoof", "stallPosts", "tank", "well", "mosque"]
const NO_SHADOW := ["gate", "zir", "angareb", "bench", "stallPosts"]
const SMALL := ["zir", "angareb", "bench"]          # تفاصيل ما بتتشاف من بعيد
const HEAVY := ["rakuba", "neem", "houseMud", "houseBrick", "room", "tukul"]
const HOUSE := ["houseMud", "houseWhite", "houseZinc", "houseBrick", "houseMud"]   # حسب kind
const STALL_COLS := ["2f6fa8", "3f8f58", "b2342a", "2b2b2b", "d0a030", "5a8fa0", "7a3e8a", "e7dcc6", "e0b23a"]

var B   # WorldBuilder
var W   # WorldData
var R := RandomNumberGenerator.new()
var _c := 1.0
var _s := 0.0
var _px := 0.0
var _pz := 0.0

func _init(builder) -> void:
	B = builder
	W = WorldData

func rr(a: float, b: float) -> float: return R.randf_range(a, b)
func gh(x: float, z: float) -> float: return W.get_height(x, z)

## نقطة محلية في الحوش (x عرض الواجهة، z العمق، +z = جهة الشارع) → العالم
func _w(lx: float, lz: float) -> Vector2:
	return Vector2(_px + lx * _c + lz * _s, _pz - lx * _s + lz * _c)

func _frame(x: float, z: float, ry: float) -> void:
	_px = x; _pz = z; _c = cos(ry); _s = sin(ry)

## بُعد النقطة من حافة أقرب شارع/طريق (متر)
func _street_edge(p: Vector2) -> float:
	return W.road_dist(p.x, p.y) - WorldData.STREET_HW

# ------------------------------------------------------------------ بلاطة
func build_tile(k: Vector2i, node: Node3D, col_on: bool, sync: bool) -> void:
	var idx: Array = W.plot_tiles.get(k, [])
	var has_market: bool = not W.market.is_empty() and W.tile_key(float(W.market["x"]), float(W.market["z"])) == k
	if idx.is_empty() and not has_market: return
	var t0 := Time.get_ticks_usec()
	var L := {}
	for key in KEYS:
		var src: Scatter = B.S[key]
		# قطعة = البلاطة كلها (draw calls أقل)، والحاجات الصغيرة من غير ظل.
		# التقيل (مضلعات كتيرة) قطعته أصغر: البرّه الكاميرا أو البعيد من الظل ما بيترسم
		var small: bool = SMALL.has(key)
		var ch: float = 75.0 if small else (150.0 if HEAVY.has(key) else WorldData.TILE)
		L[key] = Scatter.new(src.mesh, ch, minf(src.max_dist, Quality.small_props()) if small else src.max_dist, src.cast and not NO_SHADOW.has(key), src.mat)
	var n := 0
	for j in idx:
		_plot(int(j), L, col_on)
		n += 1
		if not sync and (n & 7) == 0 and Time.get_ticks_usec() - t0 > B.budget_us:
			await B.get_tree().process_frame
			t0 = Time.get_ticks_usec()
	if has_market: _market(L, col_on)
	for key in L: L[key].build(node)

# ------------------------------------------------------------------ الحوش
func _wall(L: Dictionary, a: Vector2, b: Vector2, H: float, col: Color, col_on: bool) -> void:
	var len := a.distance_to(b)
	if len < 0.3: return
	var m := (a + b) * 0.5
	var ry := atan2(-(b.y - a.y), b.x - a.x)
	L["wall"].add(m.x, gh(m.x, m.y) - 0.25, m.y, ry, len + 0.3, H + 0.25, col, 0, 0, 0.3)
	if col_on: Collision.add_box(m.x, m.y, len * 0.5, 0.18, ry)

func _plot(j: int, L: Dictionary, col_on: bool) -> void:
	var o := j * 6
	var px: float = W.plots[o]
	var pz: float = W.plots[o + 1]
	var w: float = W.plots[o + 2]
	var d: float = W.plots[o + 3]
	var ry: float = W.plots[o + 4]
	var kind := int(W.plots[o + 5])
	R.seed = j * 7919 + 1301
	_frame(px, pz, ry)
	var hw := w * 0.5
	var hd := d * 0.5
	# لون الحيطة: 0 جالوص، 1 ملبّس (جير)، 2 جالوص وسقف زنك، 3 طوب أحمر، 4 دكان قدّام
	var wc: Color
	match kind:
		1, 4: wc = WorldBuilder.lin_hsl(0.09, rr(0.18, 0.3), rr(0.6, 0.72))
		3: wc = WorldBuilder.lin_hsl(rr(0.025, 0.04), rr(0.45, 0.55), rr(0.28, 0.34))
		_: wc = WorldBuilder.lin_hsl(rr(0.06, 0.08), rr(0.35, 0.45), rr(0.2, 0.27))
	var H := rr(2.0, 2.6)
	var BL := _w(-hw, -hd)
	var BR := _w(hw, -hd)
	var FR := _w(hw, hd)
	var FL := _w(-hw, hd)
	_wall(L, BL, BR, H, wc, col_on)
	_wall(L, BL, FL, H, wc, col_on)
	_wall(L, BR, FR, H, wc, col_on)
	var gx := rr(-w * 0.22, w * 0.22)
	if kind == 4:
		# دكاكين على الشارع بدل الحيطة القدّامية
		var sp := _w(0, hd - 5.3)
		var sx := (w - 1.0) / 30.0
		L["shops"].add(sp.x, gh(sp.x, sp.y) - 0.1, sp.y, ry, sx, 1, Color.WHITE, 0, 0, 1)
		if col_on: Collision.add_box(sp.x, sp.y, (w - 1.0) * 0.5, 2.6, ry)
		gx = 1e9
	else:
		var gw := 2.8
		_wall(L, FL, _w(gx - gw * 0.5, hd), H, wc, col_on)
		_wall(L, _w(gx + gw * 0.5, hd), FR, H, wc, col_on)
		# باب حديد بضلفتين (فاتح لجوه شوية)
		var gc := Color(WorldBuilder.GATE_COLS[R.randi() % WorldBuilder.GATE_COLS.size()])
		var a1 := rr(0.0, 1.2) if R.randf() < 0.7 else 0.0
		var a2 := rr(0.0, 1.2) if R.randf() < 0.5 else 0.0
		var g1 := _w(gx - gw * 0.5, hd - 0.05)
		var g2 := _w(gx + gw * 0.5, hd - 0.05)
		L["gate"].add(g1.x, gh(g1.x, g1.y), g1.y, ry + a1, 0.56, 1.0, gc, 0, 0, 1.0)
		L["gate"].add(g2.x, gh(g2.x, g2.y), g2.y, ry + PI - a2, 0.56, 1.0, gc, 0, 0, 1.0)
	# البيت في آخر الحوش، وشّه للباب
	var hx := rr(-(hw - 4.6), hw - 4.6)
	var hz := -hd + 2.7
	var hp := _w(hx, hz)
	var tint := WorldBuilder.lin_hsl(0.08, 0.12, rr(0.86, 1.0))
	L[HOUSE[kind]].add(hp.x, gh(hp.x, hp.y) - 0.1, hp.y, ry, 1, rr(0.92, 1.05), tint)
	if col_on: Collision.add_box(hp.x, hp.y, 4.05, 2.3, ry)
	var busy: Array = []         # [Vector2 محلي، نص قطر] عشان الحاجات ما تركب في بعض
	# أوضة جانبية أو قطية
	var r2 := R.randf()
	if r2 < 0.5:
		var sg := -signf(hx) if absf(hx) > 1.0 else (1.0 if R.randf() < 0.5 else -1.0)
		var z0 := -hd + 5.6 + 2.3
		var z1 := hd - 3.4 - 2.3
		if z1 > z0:
			var rz := rr(z0, z1)
			var rx := sg * (hw - 2.0)
			var rp := _w(rx, rz)
			var rry := ry - sg * PI * 0.5
			L["room"].add(rp.x, gh(rp.x, rp.y) - 0.08, rp.y, rry, 1, rr(0.95, 1.05), tint)
			if col_on: Collision.add_box(rp.x, rp.y, 2.3, 1.8, rry)
			busy.append([Vector2(rx, rz), 3.2])
	elif r2 < 0.72 and gx < 1e8:
		var sg := -signf(gx) if absf(gx) > 0.5 else 1.0
		var tx := sg * (hw - 3.0)
		var tz := hd - 3.1
		var tp := _w(tx, tz)
		L["tukul"].add(tp.x, gh(tp.x, tp.y) - 0.05, tp.y, ry + PI, 0.8, rr(0.8, 0.9), tint)
		if col_on: Collision.add_circle(tp.x, tp.y, 1.9)
		busy.append([Vector2(tx, tz), 3.0])
	# راكوبة قدّام البيت + عنقريب تحتها
	if R.randf() < 0.72:
		var kx := clampf(hx + rr(-1.5, 1.5), -hw + 2.4, hw - 2.4)
		var kz := hz + 2.25 + 1.9
		var kp := _w(kx, kz)
		L["rakuba"].add(kp.x, gh(kp.x, kp.y), kp.y, ry, 1, rr(0.95, 1.05))
		busy.append([Vector2(kx, kz), 2.4])
		if R.randf() < 0.65:
			var ap := _w(kx + rr(-0.8, 0.8), kz + rr(-0.3, 0.3))
			L["angareb"].add(ap.x, gh(ap.x, ap.y), ap.y, ry + rr(-0.3, 0.3) + (PI * 0.5 if R.randf() < 0.4 else 0.0))
	elif R.randf() < 0.4:
		var ap := _w(rr(-hw + 2, hw - 2), rr(-hd + 6.5, hd - 3))
		L["angareb"].add(ap.x, gh(ap.x, ap.y), ap.y, ry + rr(0, TAU))
	# الأزيار: جوه جنب الباب، أو «سبيل» برّه الباب
	if gx < 1e8:
		var side := 2.3 if R.randf() < 0.5 else -2.3
		if R.randf() < 0.22:
			var zp := _w(gx + side, hd + 0.55)
			if _street_edge(zp) > 0.4:
				L["zir"].add(zp.x, gh(zp.x, zp.y), zp.y, ry)
				if col_on: Collision.add_circle(zp.x, zp.y, 0.45)
		elif R.randf() < 0.85:
			var zp := _w(gx + side, hd - 0.75)
			L["zir"].add(zp.x, gh(zp.x, zp.y), zp.y, ry + PI)
			if col_on: Collision.add_circle(zp.x, zp.y, 0.45)
		if R.randf() < 0.16:
			var bp := _w(gx - side * 1.15, hd + 0.5)
			if _street_edge(bp) > 0.3:
				L["bench"].add(bp.x, gh(bp.x, bp.y), bp.y, ry)
	# نيمة في الحوش
	if R.randf() < 0.55:
		for t in 6:
			var nx := rr(-hw + 2.5, hw - 2.5)
			var nz := rr(-hd + 6.6, hd - 2.6)
			var ok := absf(nx - gx) > 2.2 or nz < hd - 5.0
			for bz in busy:
				if Vector2(nx, nz).distance_to(bz[0]) < float(bz[1]) + 1.2: ok = false
			if not ok: continue
			var np := _w(nx, nz)
			var tr := R.randf()
			var tkey := "neem" if tr < 0.7 else ("heglig" if tr < 0.86 else ("acaciaA" if tr < 0.95 else "doumA"))
			L[tkey].add(np.x, gh(np.x, np.y) - 0.1, np.y, R.randf() * TAU, rr(0.6, 0.88) if tkey == "neem" else rr(0.55, 0.75))
			if col_on: Collision.add_circle(np.x, np.y, 0.45)
			break
	# نيمة في الشارع قدّام الحوش
	if R.randf() < 0.28:
		var sx := rr(-hw + 2.0, hw - 2.0)
		if absf(sx - gx) > 2.8:
			var sp := _w(sx, hd + rr(1.2, 1.8))
			if _street_edge(sp) > 0.8:
				L["neem"].add(sp.x, gh(sp.x, sp.y) - 0.1, sp.y, R.randf() * TAU, rr(0.7, 1.0))
				if col_on: Collision.add_circle(sp.x, sp.y, 0.4)

# ------------------------------------------------------------------ السوق
func _market(L: Dictionary, col_on: bool) -> void:
	var m: Dictionary = W.market
	var mw: float = m["w"]
	var md: float = m["d"]
	var mry: float = m["ry"]
	R.seed = 777
	_frame(float(m["x"]), float(m["z"]), mry)
	var hw := mw * 0.5
	var hd := md * 0.5
	# صفوف الدكاكين على الجهتين الطوال، وشّها لجوه
	var n := int((mw - 24.0) / 31.0)
	for side in [-1.0, 1.0]:
		for i in n:
			var lx := (i - (n - 1) * 0.5) * 33.0
			var sp := _w(lx, side * (hd - 3.2))
			var sry := mry if side < 0 else mry + PI
			L["shops"].add(sp.x, gh(sp.x, sp.y) - 0.1, sp.y, sry)
			if col_on: Collision.add_box(sp.x, sp.y, 15.0, 2.6, sry)
	# صف في الجهة الغربية القصيرة
	var wp := _w(-(hw - 3.2), 0)
	var wry := mry + PI * 0.5
	L["shops"].add(wp.x, gh(wp.x, wp.y) - 0.1, wp.y, wry)
	if col_on: Collision.add_box(wp.x, wp.y, 15.0, 2.6, wry)
	# الجامع في الجهة التانية، وشّه للسوق
	var mp := _w(hw - 12.0, 0)
	var mo_ry := mry - PI * 0.5
	L["mosque"].add(mp.x, gh(mp.x, mp.y) - 0.1, mp.y, mo_ry)
	if col_on:
		Collision.add_box(mp.x, mp.y, 7.6, 7.6, mo_ry)
		var mn := mp + Vector2(6.3 * cos(mo_ry) + 6.3 * sin(mo_ry), -6.3 * sin(mo_ry) + 6.3 * cos(mo_ry))
		Collision.add_circle(mn.x, mn.y, 1.4)
	# الفرشات (رواكيب صغيرة) في النص
	var lx := -hw + 26.0
	while lx < hw - 26.0:
		for row in [-9.0, -3.0, 3.0, 9.0]:
			if R.randf() < 0.15: continue
			var sp := _w(lx, row)
			var sry := mry if row > 0 else mry + PI
			L["stallPosts"].add(sp.x, gh(sp.x, sp.y), sp.y, sry)
			L["stallRoof"].add(sp.x, gh(sp.x, sp.y), sp.y, sry, 1, 1, Color(STALL_COLS[R.randi() % STALL_COLS.size()]))
		lx += 5.6
	# صهريج الموية وبير ونيم في الساحة الغربية
	var tp := _w(-hw + 15.0, -7.0)
	L["tank"].add(tp.x, gh(tp.x, tp.y), tp.y, mry)
	if col_on:
		for q in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(-1.6, 1.6), Vector2(1.6, 1.6)]:
			var cp := tp + Vector2(q.x * cos(mry) + q.y * sin(mry), -q.x * sin(mry) + q.y * cos(mry))
			Collision.add_circle(cp.x, cp.y, 0.3)
	var bw := _w(-hw + 15.0, 9.0)
	L["well"].add(bw.x, gh(bw.x, bw.y), bw.y, mry + 0.4)
	if col_on: Collision.add_circle(bw.x, bw.y, 1.4)
	for i in 8:
		var a := i / 8.0 * TAU + 0.3
		var np := _w(-hw + 15.0 + cos(a) * 12.0, sin(a) * 15.0)
		L["neem"].add(np.x, gh(np.x, np.y) - 0.1, np.y, R.randf() * TAU, rr(0.95, 1.2))
		if col_on: Collision.add_circle(np.x, np.y, 0.5)
	# عناقريب قدّام الدكاكين
	for i in 10:
		var ap := _w(rr(-hw + 30, hw - 28), (1.0 if R.randf() < 0.5 else -1.0) * rr(hd - 10.5, hd - 8.5))
		L["angareb"].add(ap.x, gh(ap.x, ap.y), ap.y, mry + rr(-0.4, 0.4))
