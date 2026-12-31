class_name MarketHall
extends RefCounted
## السوق المسقوف: المبنى الكبير الحقيقي في نص السوق (tools/market_hall.js). سقف زنك واحد متلاصق، تحتو ممرات ضيقة ومحلات صغيرة.
## المكان والمقاس من القمر الصناعي وصاحب اللعبة. التوزيع من جوه تصميم لعبة.
## المحلي: x على طول المبنى، +z = الجنوب. الصفوف ضهر لضهر، وكل ممر قسم: قماش، بهار وعطور، هدوم، بقالة، أواني.
## كل الدكاكين نفس نظام السوق (Walkers.add_shop): الفاتح بتقدر تشتري منو، والناس بتمشي عليهو.

const HX := 65.0
const HZ := 29.0
const DEEP := 2.8                                  # نص عمق صف الدكاكين
const ROWS := [-25.0, -15.0, -5.0, 5.0, 15.0, 25.0]
const INNER := 54.2                                # صفوف جوه بتقيف هنا، وبعدها ممر عرضي وصف المدخل
const SIDE_X := 61.0
const GAP := 2.0                                   # نص عرض الممر العرضي
const LOW := 3.4                                   # السقف لحدي وين فاضي تحتو (متر)
enum {CLOTH, SPICE, WEAR, FOOD, POTS, STREET}
const AISLES := {-20: CLOTH, -10: SPICE, 0: WEAR, 10: FOOD, 20: POTS}
const NAMES := {CLOTH: "القماش والتياب", SPICE: "البهارات والعطور", WEAR: "الملابس والمراكيب", FOOD: "البقالة والعسل", POTS: "الأواني والعدة"}
## الأبواب: [x، z، العرض على x؟]
const DOORS := [[-36.0, -HZ, true], [0.0, -HZ, true], [36.0, -HZ, true], [-36.0, HZ, true], [0.0, HZ, true], [36.0, HZ, true],
	[-HX, -20.0, false], [-HX, 0.0, false], [-HX, 20.0, false], [HX, -20.0, false], [HX, 0.0, false], [HX, 20.0, false]]
const OWN := ["shopFace", "trim", "zinc", "post", "drape", "pots", "goodsA", "sacks"]
const SHOPS := [CLOTH, SPICE, WEAR, FOOD, POTS]

static func rect() -> Dictionary:
	for r: Dictionary in WorldData.market_rows: if r["kind"] == "hall": return r
	return {}

## المكان ده تحت سقف السوق؟ (المواتر ما بتقيف جوه)
static func inside(p: Vector2) -> bool:
	var r := rect()
	return not r.is_empty() and WorldData.rect_sd(p.x, p.y, r) < -1.2

## فتحات الممرات العرضية في الصف ده: صفّين النص مزحوحين شوية، فالممر ما بيبان من طرف لطرف
static func gaps(z: float) -> Array: return [-30.0, 0.0, 30.0] if absf(z) < 6.0 else [-36.0, 0.0, 36.0]

## قطع الصف بين الفتحات: Vector2(من، لحدي)
static func parts(z: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var end := HX if absf(z) > 20.0 else INNER
	var a := -end
	for g: float in gaps(z):
		out.append(Vector2(a, g - GAP)); a = g + GAP
	out.append(Vector2(a, end))
	return out

static func build(D: DistrictBuilder, r: Dictionary, L: Dictionary, col_on: bool, node: Node3D, sync: bool) -> void:
	var lamps := D._lamps
	var keep := [D.R.state, D.P.state]
	var H := {}
	for k: String in OWN:
		var src: Scatter = D.B.S[k]
		# قطع صغيرة: الورا الكاميرا والبعيد في الممر التاني ما بيترسم
		var far := minf(minf(src.max_dist, Quality.town_far()), 1e9 if k == "zinc" else Quality.small_props() * 0.8)
		H[k] = src.like(60.0 if k == "zinc" else 25.0, far, src.cast and k == "zinc")
	H["pair"] = Scatter.new(HallShops.mesh("pair"), 60.0, minf(D.B.S["shopPair"].max_dist, Quality.town_far()))
	H["door"] = Scatter.new(HallShops.mesh("door"), 40.0, Quality.small_props() * 1.4, false, HallShops.mat(true))
	for w: int in SHOPS: H[w] = Scatter.new(HallShops.mesh(str(w)), 25.0, Quality.small_props() * 1.1, false, HallShops.mat(false))
	D.R.seed = hash(r["id"]); D.P.seed = hash(str(r["id"]) + "p")
	var fr := [float(r["x"]), float(r["z"]), float(r["ry"])]
	D._frame(fr[0], fr[1], fr[2])
	var y := D.gh(fr[0], fr[1])
	var t0 := Time.get_ticks_usec()
	var jobs: Array[Callable] = []
	for z: float in ROWS:
		for s: Vector2 in parts(z): jobs.append(func() -> void: _row(D, L, H, y, s, z, false, col_on))
	for x: float in [-SIDE_X, SIDE_X]:
		for s: Vector2 in [Vector2(-17.8, -2.2), Vector2(2.2, 17.8)]: jobs.append(func() -> void: _row(D, L, H, y, s, x, true, col_on))
	jobs.append(func() -> void: _roof(D, H, y))
	jobs.append(func() -> void: _doors(D, L, H, y, col_on))
	jobs.append(func() -> void: _floor(D, y, node))
	jobs.append(func() -> void: _names(D, y, node))
	for k: Variant in H: jobs.append(func() -> void: H[k].build(node))
	for j in jobs:
		if not sync and Time.get_ticks_usec() - t0 > D.B.budget_us:
			var st := [D.R.state, D.P.state]
			await D.B.get_tree().process_frame
			D.R.state = st[0]; D.P.state = st[1]
			D._frame(fr[0], fr[1], fr[2]); D._lamps = lamps
			t0 = Time.get_ticks_usec()
		j.call()
	if col_on:
		Collision.add_roof(D._px, D._pz, HX, HZ, D._ry, LOW, LOW + 1.0)
	D.R.state = keep[0]; D.P.state = keep[1]

## صف دكاكين ضهر لضهر من s.x لحدي s.y. turn: الصف ماشي على z (صف المدخل) و at هي x بتاعتو
static func _row(D: DistrictBuilder, L: Dictionary, H: Dictionary, y: float, s: Vector2, at: float, turn: bool, col_on: bool) -> void:
	var R := D.R
	var P := D.P
	var n := maxi(1, roundi((s.y - s.x) / 4.1))
	var step := (s.y - s.x) / n
	var ry := D._ry + (PI * 0.5 if turn else 0.0)
	for i in n:
		var u := s.x + (i + 0.5) * step
		var lx := at if turn else u
		var lz := u if turn else at
		var p := D._w(lx, lz)
		var fc := Color(str(Props.SHOP_FRONTS[R.randi() % 6])) * D.rr(0.86, 1.02)
		H["pair"].add(p.x, y - 0.08, p.y, ry, step / 4.0, 1.0, fc, 0, 0, 1.0)
		# السقف: كل دكانين لوح، بارتفاع وميلة شوية مختلفين
		DistrictBuilder.sheet(H["zinc"], p.x, y + 3.5 + D.rr(0.0, 0.16), p.y, ry, D.rr(-0.035, 0.035), step + 0.16, 5.95, D.zinc_col(0.62, 0.07))
		for side: float in [1.0, -1.0]:
			var a := ry + (0.0 if side > 0.0 else PI)
			var out := Vector2(sin(a), cos(a))
			var along := Vector2(out.y, -out.x)
			var door := p + out * (DEEP + 0.01)
			var street := (absf(at) > 60.0 and at * side > 0.0) if turn else (absf(at) > 20.0 and at * side > 0.0)
			var what: int = STREET if street else (WEAR if turn else int(AISLES[int(at + side * 5.0)]))
			var col := Color(str(Props.SHOP_DOORS[R.randi() % 6])).lerp(Color("8a8a84"), 0.3)
			var kind: int = what if what != STREET else [FOOD, POTS, WEAR, FOOD, CLOTH][R.randi() % 5]
			H["door"].add(door.x, y - 0.08, door.y, a, step / 4.0, 1, col, 0, 0, 1)
			H[kind].add(door.x, y - 0.08, door.y, a, step / 4.0, 1, col, 0, 0, 1)
			DistrictBuilder.shop_face(H, door, a, y - 0.08, step / 4.0, 1.0, fc)
			if col_on: Walkers.add_shop(door, a, 1.0, 0.0, true)
			_goods(H, D, what, door, out, along, a, y, col_on)
			if street:      # مظلة على الشارع
				var m := p + out * (DEEP + 0.75)
				DistrictBuilder.sheet(H["zinc"], m.x, y + 2.95, m.y, a, 0.2, step + 0.1, 1.75, D.zinc_col(0.45, 0.18))
				DistrictBuilder.awning_wood(H, m, y + 2.95, a, 0.2, step, 1.75, true)
			var ls := LifeClock.h01(roundi(door.x * 2.0), roundi(door.y * 2.0))
			if ls < 0.12: D.lamp(door.x + out.x * 0.12, y + 2.6, door.y + out.y * 0.12, a, NightLights.STALL, ls / 0.12)
			elif ls > 0.8:
				var man := P.randf() < 0.78
				D.person(L, "manStand" if man else "womanStand", door + along * -1.45 + out * 0.42, y, a, false, People.TRADER)
			elif ls > 0.72: D.person(L, "manStand" if P.randf() < 0.5 else "womanStand", door + along * P.randf_range(-0.4, 0.4) + out * 1.0, y, a + PI, false, People.BUYER)
	if col_on:
		var c := D._w(at, (s.x + s.y) * 0.5) if turn else D._w((s.x + s.y) * 0.5, at)
		Collision.add_box(c.x, c.y, (s.y - s.x) * 0.5, DEEP, ry, 3.6)

## البضاعة قدام المحل حسب القسم. الممر عرضو 4.4 متر: الفرش ما بيطلع أكتر من متر، فالنص فاضي
static func _goods(H: Dictionary, D: DistrictBuilder, what: int, door: Vector2, out: Vector2, along: Vector2, a: float, y: float, col_on: bool) -> void:
	var R := D.R
	var g := R.randf()
	var by := door + along * 1.45 + out * 0.5
	var drape := func(k: float) -> void:
		if g < k: H["drape"].add(door.x + out.x * 0.82, y, door.y + out.y * 0.82, a, 1, D.rr(0.97, 1.03), Color.from_hsv(R.randf(), 0.25, 1.0))
	match what:
		CLOTH: drape.call(0.85)
		WEAR: drape.call(0.6)
		SPICE:
			if g < 0.6: H["goodsA"].add(by.x, y, by.y, a, 0.62, D.rr(0.8, 1.0))
		FOOD:
			if g < 0.45:
				H["sacks"].add(by.x, y, by.y, a + D.rr(-0.06, 0.06), 0.55, D.rr(0.55, 0.8))
				if col_on: Collision.add_box(by.x, by.y, 0.6, 0.32, a)
			elif g < 0.65: H["goodsA"].add(by.x, y, by.y, a, 0.6, 0.8)
		POTS:
			if g < 0.8: H["pots"].add(by.x, y, by.y, a, D.rr(0.92, 1.08))
		STREET:
			if g < 0.16: H["drape"].add(door.x + out.x * 0.82, y - 0.25, door.y + out.y * 0.82, a, 0.95, 0.95)
			elif g < 0.3: H["pots"].add(by.x, y, by.y, a)
			elif g < 0.42: H["goodsA"].add(by.x, y, by.y, a, 0.7, 0.9)

## كل ممر مسقوف؟ [نص x، نص z، الطول على x، الطول على z] لكل حتة تحت السقف ما فيها دكان
static func lanes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for z: float in [-20.0, -10.0, 0.0, 10.0, 20.0]:
		var e := HX if absf(z) != 10.0 else 58.2
		out.append(Rect2(-e, z - 2.2, e * 2.0, 4.4))
	for z: float in ROWS:
		for g: float in gaps(z): out.append(Rect2(g - GAP, z - DEEP, GAP * 2.0, DEEP * 2.0))
	for s: float in [-1.0, 1.0]:
		for z: float in [-15.0, -5.0, 5.0, 15.0]: out.append(Rect2(s * 56.2 - 2.0, z - DEEP, 4.0, DEEP * 2.0))
	return out

## منور: حتة من السقف مفتوحة، والنور نازل منها على الأرض
static func well(x: float, z: float) -> bool: return LifeClock.h01(roundi(x * 3.0), roundi(z * 7.0) + 11) < 0.2

static func _tiles(q: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var n := maxi(1, roundi(q.size.x / 4.4))
	for i in n: out.append(Rect2(q.position.x + q.size.x * i / n, q.position.y, q.size.x / n, q.size.y))
	return out

static func _roof(D: DistrictBuilder, H: Dictionary, y: float) -> void:
	for q in lanes():
		for t in _tiles(q):
			var c := t.get_center()
			if well(c.x, c.y): continue
			var p := D._w(c.x, c.y)
			DistrictBuilder.sheet(H["zinc"], p.x, y + 3.72 + D.rr(0.0, 0.2), p.y, D._ry, D.rr(-0.04, 0.04), t.size.x + 0.12, t.size.y + 0.7, D.zinc_col(0.66, 0.07))

static func _doors(D: DistrictBuilder, L: Dictionary, H: Dictionary, y: float, col_on: bool) -> void:
	for d: Array in DOORS:
		# عمودين في المدخل: الناس والموتر بيمرّو، والعربية والجمل لا
		for s: float in [-0.72, 0.72]:
			var inn := 1.0 - 1.4 / (HZ if d[2] else HX)
			var p := D._w(d[0] + s, d[1] * inn) if d[2] else D._w(d[0] * inn, d[1] + s)
			H["post"].add(p.x, y - 0.05, p.y, D._ry, 2.0, 3.6, Color("6b5540"), 0, 0, 2.0)
			if col_on: Collision.add_circle(p.x, p.y, 0.12)
	# شجر على طول الجهة الغربية (باين في القمر الصناعي)، بين المبنى والشارع
	for z: float in [-26.0, -11.5, 8.5, 25.0]:
		var t := D._w(-HX - 4.2, z)
		L["neem"].add(t.x, D.gh(t.x, t.y) - 0.05, t.y, D.R.randf() * TAU, D.rr(0.62, 0.8), D.rr(0.65, 0.8))
		if col_on: Collision.add_circle(t.x, t.y, 0.35)
	# ستات الشاي في مفارق الممرات
	for q: Vector2 in [Vector2(1.2, 1.5), Vector2(-37.2, 8.6), Vector2(37.0, -8.7), Vector2(-56.9, -1.2), Vector2(56.8, 1.3)]:
		var p := D._w(q.x, q.y)
		D.person(L, "womanSit", p, y, D._ry + (PI if q.y > 0.0 else 0.0), false, People.TRADER)
		var e := D._w(q.x + 0.75, q.y + (0.1 if q.y > 0.0 else -0.1))
		H["pots"].add(e.x, y, e.y, D._ry, 0.5)

## أرض الممرات: تراب مدقوق غامق في الضل، وفاتح تحت المناور. رسمة واحدة
static func _floor(D: DistrictBuilder, y: float, node: Node3D) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var cl := PackedColorArray()
	var shade := Color("6a5239")
	var lit := Color("c7a878")
	for q in lanes():
		for t in _tiles(q):
			var c := t.get_center()
			var open := well(c.x, c.y)
			var col := shade * (0.92 + 0.16 * LifeClock.h01(roundi(c.x), roundi(c.y)))
			var mid := t.grow_individual(-t.size.x * 0.22, -t.size.y * 0.22, -t.size.x * 0.22, -t.size.y * 0.22)
			var o := [t.position, Vector2(t.end.x, t.position.y), t.end, Vector2(t.position.x, t.end.y)]
			var m := [mid.position, Vector2(mid.end.x, mid.position.y), mid.end, Vector2(mid.position.x, mid.end.y)]
			var tri := func(a: Vector2, b: Vector2, e: Vector2, ca: Color, cb: Color, ce: Color) -> void:
				for w: Array in [[a, ca], [b, cb], [e, ce]]:
					var g := D._w(w[0].x, w[0].y)
					v.append(Vector3(g.x, D.gh(g.x, g.y) + 0.05, g.y)); n.append(Vector3.UP); cl.append(w[1])
			if not open:
				tri.call(o[0], o[1], o[2], col, col, col); tri.call(o[0], o[2], o[3], col, col, col)
				continue
			for i in 4:
				var k := (i + 1) % 4
				tri.call(o[i], o[k], m[k], col, col, lit); tri.call(o[i], m[k], m[i], col, lit, lit)
			tri.call(m[0], m[1], m[2], lit, lit, lit); tri.call(m[0], m[2], m[3], lit, lit, lit)
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = cl
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "HallFloor"
	mi.mesh = mesh; mi.material_override = Looks.surface()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 140.0
	node.add_child(mi)

## اللافتات: اسم السوق فوق المداخل، واسم القسم معلّق في أول كل ممر
static func _names(D: DistrictBuilder, y: float, node: Node3D) -> void:
	var name := ""
	for p: Dictionary in WorldData.market_parts: if p["id"] == "market_hall": name = p["name"]
	for d: Array in [DOORS[1], DOORS[4], DOORS[7], DOORS[10]]:
		var a := (0.0 if d[1] > 0.0 else PI) if d[2] else (PI * 0.5 if d[0] > 0.0 else -PI * 0.5)
		_board(D, node, name, Vector2(d[0], d[1]) * 1.012, y + 3.0, a, 3.7, 0.78, Color("7a3b22"), false)
	for z: int in AISLES:
		for x: float in [-46.0, 0.0, 46.0]: _board(D, node, NAMES[AISLES[z]], Vector2(x, z), y + 3.05, PI * 0.5, 2.5, 0.5, Color("21405f"), true)

static func _board(D: DistrictBuilder, node: Node3D, text: String, at: Vector2, y: float, a: float, w: float, h: float, col: Color, both: bool) -> void:
	var p := D._w(at.x, at.y)
	var root := Node3D.new()
	root.position = Vector3(p.x, y, p.y); root.rotation.y = D._ry + a
	node.add_child(root)
	var k := MeshKit.new(1)
	k.box(Vector3(w, h, 0.06), Color("d8b25a"), MeshKit.T(Vector3.ZERO))
	k.box(Vector3(w - 0.1, h - 0.1, 0.08), col, MeshKit.T(Vector3.ZERO))
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(); mi.material_override = Looks.surface()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 45.0
	root.add_child(mi)
	for side: float in ([0.0, PI] if both else [0.0]):
		var lb := Label3D.new()
		lb.text = text; lb.font = WorldBuilder.ui_font(); lb.font_size = 72
		lb.pixel_size = h * 0.0072; lb.outline_size = 5; lb.outline_modulate = Color.WHITE; lb.shaded = true; lb.double_sided = false
		lb.position = Vector3(0, 0, 0.05).rotated(Vector3.UP, side); lb.rotation.y = side
		lb.visibility_range_end = 45.0
		root.add_child(lb)
