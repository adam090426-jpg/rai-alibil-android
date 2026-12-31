class_name Props
extends RefCounted
## مكتبة المجسمات: أشجار كردفان، بيوت، سوق، جامع، خيام الرحّل، محاصيل...
## كل دالة بترجّع ArrayMesh ملوّن بالرؤوس (يستعمل مع MeshKit.material()).
## ملاحظة: الألوان sRGB. لما نجيب موديلات حقيقية (glTF) بنستبدل الدوال دي واحدة واحدة.

static var _rng := RandomNumberGenerator.new()
static func rr(a: float, b: float) -> float: return _rng.randf_range(a, b)
static func c(hex: String) -> Color: return Color(hex)

# ================================================================ أشجار
static func _r(key: String) -> Rect2: return FoliageAtlas.RECTS[key]

## التبلدي: ساق ضخم + أغصان، وأوراق قليلة (موسم ناشف) كبطاقات عريضة
static func baobab() -> ArrayMesh:
	var k := MeshKit.new(101)
	var prof := [Vector2(0, 0), Vector2(1.75, 0), Vector2(2.0, 0.35), Vector2(1.85, 1.6), Vector2(1.65, 3.0), Vector2(1.45, 4.3), Vector2(1.15, 5.2), Vector2(0.75, 5.8), Vector2(0, 6.0)]
	k.lathe(prof, 11, c("8f7f70"), Transform3D.IDENTITY, 0.06)
	var bark := c("7d6d60")
	var leaf := c("6f8036")
	for i in 7:
		var b := TAU * i / 7.0 + rr(0, 0.5)
		var a := 0.75 + rr(0, 0.5)
		var L := 2.2 + rr(0, 1.5)
		var P := Vector3(0.55, 0, 0).rotated(Vector3.UP, b) + Vector3(0, 5.5, 0)
		var br := MeshKit.branch(P, a, b, L)
		k.cyl(0.13, 0.38, L, 5, bark, br[0])
		var tw := MeshKit.branch(br[1], a - 0.45, b + 0.5, 1.3)
		k.cyl(0.05, 0.13, 1.3, 4, bark, tw[0])
		var tw2 := MeshKit.branch(br[1], a + 0.2, b - 0.6, 1.0)
		k.cyl(0.04, 0.11, 1.0, 4, bark, tw2[0])
		for e in [tw[1], tw2[1]]:
			if _rng.randf() < 0.8:
				for n in 2: k.card_random(e + Vector3(0, 0.2, 0), rr(1.4, 2.0), _r("broad"), leaf, Vector3(0, 6.5, 0), 0.6)
	return k.commit()

## الهشاب/الطلح: سنط بمظلة مسطحة من طبقات أوراق صغيرة
static func acacia(canopy: Color) -> ArrayMesh:
	var k := MeshKit.new(_rng.randi())
	var bark := c("5b4332")
	var tr := MeshKit.branch(Vector3.ZERO, 0.12, 0, 2.4)
	k.cyl(0.14, 0.22, 2.4, 6, bark, tr[0])
	var ends: Array = []
	for i in 3:
		var b := TAU * i / 3.0 + rr(0, 1)
		var L := 1.6 + rr(0, 0.6)
		var br := MeshKit.branch(tr[1], 0.55 + rr(0, 0.35), b, L)
		k.cyl(0.06, 0.12, L, 5, bark, br[0]); ends.append(br[1])
		var tw := MeshKit.branch(br[1], 0.9, b + rr(-0.4, 0.4), 1.1)
		k.cyl(0.03, 0.06, 1.1, 4, bark, tw[0]); ends.append(tw[1])
	var cy: float = tr[1].y + 1.4
	var nc := Vector3(0, cy - 2.2, 0)
	var flat := func(p: Vector3, s: Vector2, ry: float, tilt: float) -> void:
		var b := Basis(Vector3.UP, ry) * Basis(Vector3.RIGHT, -PI / 2 + tilt)
		k.card(Transform3D(b.scaled(Vector3(s.x, s.y, 1)), p), _r("acacia"), canopy, nc, 0.9)
	# طبقتين كبار فوق + بطاقة لكل غصن + حواف مايلة (عشان المظلة يكون ليها سُمك من الجنب)
	flat.call(Vector3(0.2, cy + 0.3, 0), Vector2(6.0, 5.4), rr(0, 3), rr(-0.08, 0.08))
	flat.call(Vector3(-0.1, cy - 0.05, 0.1), Vector2(4.8, 4.6), rr(0, 3), rr(-0.1, 0.1))
	for e in ends:
		flat.call(Vector3(e.x * 1.25, cy + rr(-0.25, 0.15), e.z * 1.25), Vector2(rr(2.6, 3.4), rr(2.4, 3.0)), rr(0, 3), rr(-0.2, 0.2))
	for i in 7:
		var a := TAU * i / 7.0 + rr(0, 0.4)
		var p := Vector3(cos(a) * 2.6, cy - 0.05, sin(a) * 2.4)
		var b := Basis(Vector3.UP, -a + PI / 2) * Basis(Vector3.RIGHT, -0.5)
		k.card(Transform3D(b.scaled(Vector3(rr(2.2, 2.8), rr(1.0, 1.4), 1)), p), _r("acacia"), canopy, nc, 0.9)
	return k.commit()

## الهجليج (اللالوب): تاج مدوّر من بطاقات عريضة
static func heglig() -> ArrayMesh:
	var k := MeshKit.new(202)
	var g := c("5c6e3c")
	var tr := MeshKit.branch(Vector3.ZERO, 0.15, rr(0, 6), 2.2)
	k.cyl(0.13, 0.2, 2.2, 6, c("4f3d2e"), tr[0])
	var e: Vector3 = tr[1] + Vector3(0, 1.2, 0)
	for i in 3:
		var br := MeshKit.branch(tr[1], 0.6, TAU * i / 3.0, 1.2)
		k.cyl(0.04, 0.08, 1.2, 4, c("4f3d2e"), br[0])
	k.leaf_ball(e, Vector3(1.25, 0.95, 1.2), 7, 4, _r("broad"), g.darkened(0.12), e)
	for i in 17:
		var y := 1.0 - 1.7 * (i + 0.5) / 17.0
		var r := sqrt(1.0 - y * y)
		var d := Vector3(cos(i * 2.39996) * r, y * 0.8, sin(i * 2.39996) * r)
		k.card_out(e + d * rr(1.15, 1.45), d, rr(1.2, 1.6), _r("broad"), g.darkened(0.25 * clampf(-y, 0.0, 1.0)), e, 0.35)
	return k.commit()

## النيم: شجرة ظل الحِلّة — تاج كبير كثيف
static func neem() -> ArrayMesh:
	var k := MeshKit.new(303)
	k.cyl(0.24, 0.38, 3.2, 7, c("85725e"), MeshKit.T(Vector3(0, 1.6, 0)), 0.0, false)
	for i in 4:
		var br := MeshKit.branch(Vector3(0, 3.0, 0), 0.7, TAU * i / 4.0 + 0.3, 1.8)
		k.cyl(0.08, 0.16, 1.8, 4, c("85725e"), br[0], 0.0, false)
	var g := c("4a6a35")
	var e := Vector3(0, 4.9, 0)
	# 3 كتل صماء جوه (بتتقص بيها البطاقات الورا قبل ما كرت الشاشة يلوّنها) وبطاقات على السطح بس.
	# قبل كده كانت 54 بطاقة فوق بعض، والنيم وحدو كان بياكل 5 ملي ثانية في السوق
	var lobes := [Vector4(0.75, 4.75, 0.5, 1.5), Vector4(-0.85, 4.95, 0.35, 1.45), Vector4(0.05, 5.35, -0.75, 1.5)]
	for l: Vector4 in lobes: k.leaf_ball(Vector3(l.x, l.y, l.z), Vector3(1, 0.86, 1) * l.w * 0.88, 7, 4, _r("broad"), g.darkened(0.12), e)
	for i in 27:
		var l: Vector4 = lobes[i % 3]
		var y := 1.0 - 1.75 * (i + 0.5) / 27.0
		var a := i * 2.39996
		var r := sqrt(maxf(1.0 - y * y, 0.0))
		var lc := Vector3(l.x, l.y, l.z)
		var d := Vector3(cos(a) * r, y * 0.88, sin(a) * r)
		if (lc + d - e).dot(d) < 0.25: d = (d + (lc - e).normalized()).normalized()      # البطاقة لبرّه، ما بين الكتل
		k.card_out(lc + d * l.w * rr(0.86, 1.02), d, rr(1.5, 2.0), _r("broad"), g.darkened(0.3 * clampf(-d.y + 0.2, 0.0, 1.0)).lightened(0.1 * clampf(d.y, 0.0, 1.0)), e, 0.35)
	return k.commit()

## المانجو: تاج مدوّر كثيف غامق نازل قريب من الأرض. جوّه كرة صماء عشان البطاقات تكون قليلة (الكرت الضعيف بيتعب من التراكب)
static func mango() -> ArrayMesh:
	var k := MeshKit.new(313)
	var bark := c("7d6a56")
	k.cyl(0.26, 0.38, 2.2, 6, bark, MeshKit.T(Vector3(0, 1.1, 0)), 0.0, false)
	var g := c("46622f")
	var e := Vector3(0, 4.3, 0)
	k.leaf_ball(e, Vector3(2.1, 1.8, 2.1), 8, 5, _r("broad"), g.darkened(0.12), e)
	for i in 30:
		var y := 1.0 - 1.72 * (i + 0.5) / 30.0             # توزيع متساوي على سطح التاج
		var a := i * 2.39996
		var r := sqrt(1.0 - y * y)
		var d := Vector3(cos(a) * r * 2.35, y * 2.0, sin(a) * r * 2.35)
		var col := g.darkened(0.25 * clampf(-y + 0.1, 0.0, 1.0)).lightened(0.07 * clampf(y, 0.0, 1.0))
		k.card_out(e + d * rr(0.86, 1.0), d, rr(1.7, 2.2), _r("broad"), col, e, 0.35)
	return k.commit()

## الدليب (Borassus): ساق واحد عالي منفوخ فوق النص، وتاج مدوّر صغير من سعف مروحة
static func deleib() -> ArrayMesh:
	var k := MeshKit.new(414)
	k.lathe([Vector2(0.42, 0), Vector2(0.3, 0.8), Vector2(0.24, 5.0), Vector2(0.27, 8.0), Vector2(0.4, 10.2), Vector2(0.37, 11.6), Vector2(0.22, 14.6), Vector2(0.2, 16.0)], 7, c("7a6f62"), Transform3D.IDENTITY, 0.05)
	var cc := Vector3(0, 16.0, 0)
	var leaf := c("57702f")
	k.sphere(0.55, 6, 4, c("6b5a35"), MeshKit.T(cc - Vector3(0, 0.1, 0)))
	for i in 18:
		var a := i * 2.39996
		var up := lerpf(1.2, -0.75, float(i) / 17.0)
		var out := Vector3(cos(a), 0, sin(a))
		var Y := (out * cos(up) + Vector3.UP * sin(up)).normalized()
		var X := Y.cross(Vector3.UP if absf(Y.y) < 0.95 else Vector3.RIGHT).normalized().rotated(Y, rr(-0.5, 0.5))
		var L := rr(1.9, 2.3)
		var b := Basis(X * rr(1.6, 1.9), Y * L, X.cross(Y).normalized())
		var col := leaf if i < 14 else c("8a7a48")           # السعف التحتاني ناشف
		k.card(Transform3D(b, cc + Y * (L * 0.5 + 0.25)), _r("frond"), col, cc - Vector3(0, 0.6, 0), 0.5)
	return k.commit()

## الدوم: جنب الخور، أحياناً ساقه بتتفرع. السعف بطاقات مروحة متدلية
static func doum(forked: bool) -> ArrayMesh:
	var k := MeshKit.new(404 if forked else 405)
	var bark := c("6e6050")
	var leaf := c("6c7d3a")
	var crowns: Array = []
	if not forked:
		var t := MeshKit.branch(Vector3.ZERO, rr(0.02, 0.1), rr(0, 6), 7.5)
		k.cyl(0.17, 0.27, 7.5, 7, bark, t[0], 0.05); crowns.append(t[1])
	else:
		var t := MeshKit.branch(Vector3.ZERO, 0.03, 0, 3.6)
		k.cyl(0.22, 0.3, 3.6, 7, bark, t[0], 0.05)
		for s in [0.0, PI]:
			var b := MeshKit.branch(t[1], 0.38, s + rr(-0.2, 0.2), 3.8)
			k.cyl(0.15, 0.2, 3.8, 6, bark, b[0], 0.05); crowns.append(b[1])
	for cc in crowns:
		k.cone(0.75, 1.4, 8, c("8a6a40"), MeshKit.T(cc - Vector3(0, 0.5, 0), Vector3(PI, 0, 0)), 0.12)
		for i in 12:
			var a := TAU * i / 12.0 + rr(0, 0.3)
			var up := rr(-0.35, 0.25)          # السعف متدلي لبرّه (ما واقف)
			var out := Vector3(cos(a), 0, sin(a))
			var Y := (out * cos(up) + Vector3.UP * sin(up)).normalized()      # طول السعفة
			var X := Y.cross(Vector3.UP).normalized().rotated(Y, rr(0.3, 0.7))  # عرضها (مايلة شوية)
			var L := rr(1.7, 2.1)
			var Wd := rr(1.3, 1.7)
			var b := Basis(X * Wd, Y * L, X.cross(Y).normalized())
			k.card(Transform3D(b, cc + Y * L * 0.5), _r("frond"), leaf, cc - Vector3(0, 0.8, 0), 0.5)
	return k.commit()

## شجيرة (لونها من لون النسخة)
static func shrub() -> ArrayMesh:
	var k := MeshKit.new(505)
	var nc := Vector3(0, 0.2, 0)
	k.leaf_ball(Vector3(0, 0.35, 0), Vector3(0.45, 0.42, 0.42), 6, 3, _r("broad"), Color(0.8, 0.8, 0.8), nc, 0.5)
	for i in 10:
		var y := 0.98 - 0.85 * (i + 0.5) / 10.0
		var r := sqrt(1.0 - y * y)
		var d := Vector3(cos(i * 2.39996) * r, y, sin(i * 2.39996) * r)
		k.card_out(Vector3(0, 0.3, 0) + d * Vector3(0.68, 0.6, 0.68) * rr(0.85, 1.15), d, rr(0.75, 1.05), _r("broad"), Color.WHITE, nc, 0.5, 0.95)
	return k.commit()

## حشيش ناشف: 3 بطاقات متقاطعة
static func grass() -> ArrayMesh:
	var k := MeshKit.new(606)
	k.cross(Vector3.ZERO, 1.0, 0.85, 3, _r("grass"), Color.WHITE)
	return k.commit()

## «سقط» جنب الخيران والطرق: حشيش أطول + شجيرة صغيرة
static func scrub() -> ArrayMesh:
	var k := MeshKit.new(616)
	k.cross(Vector3(0.3, 0, 0.1), 1.3, 1.1, 3, _r("grass"), Color.WHITE)
	k.cross(Vector3(-0.5, 0, -0.3), 0.9, 0.7, 2, _r("grass"), Color.WHITE)
	for i in 3:
		k.card_out(Vector3(rr(-0.3, 0.4), rr(0.3, 0.5), rr(-0.4, 0.3)), Vector3(cos(i * 2.1), 0.7, sin(i * 2.1)), rr(0.7, 1.0), _r("broad"), Color(0.85, 0.82, 0.6), Vector3(0, 0, 0), 0.6)
	return k.commit()

static func rock() -> ArrayMesh:
	var k := MeshKit.new(707)
	k.sphere(1.0, 6, 3, Color.WHITE, Transform3D.IDENTITY, 0.1)
	return k.commit()

# ================================================================ مباني
static func _q(k: MeshKit, a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:
	for v: Vector3 in [a, b, d, a, d, e]:
		k.verts.append(v); k.cols.append(col)

## لوح واقف وشّه +z (باب، شباك): مربع واحد بس
static func _panel(k: MeshKit, x: float, y: float, z: float, w: float, h: float, col: Color) -> void:
	_q(k, Vector3(x - w * 0.5, y, z), Vector3(x - w * 0.5, y + h, z), Vector3(x + w * 0.5, y + h, z), Vector3(x + w * 0.5, y, z), col)

## القُطّية: حيطة قصيرة 1.6 م وقش كبير نازل عليها
static func tukul() -> ArrayMesh:
	var k := MeshKit.new(808)
	k.cyl(2.05, 2.12, 1.75, 12, c("a08260"), MeshKit.T(Vector3(0, 0.87, 0)), 0.05, false)
	k.lathe([Vector2(2.68, 1.3), Vector2(1.75, 2.3), Vector2(0.85, 3.32), Vector2(0.16, 4.1), Vector2(0.2, 4.28), Vector2(0.1, 4.55), Vector2(0, 4.6)], 12, c("a3977a"), Transform3D.IDENTITY, 0.08)
	k.lathe([Vector2(2.05, 1.5), Vector2(2.68, 1.3)], 12, c("6e5f42"))
	k.cyl(0.21, 0.21, 0.09, 6, c("8a4a34"), MeshKit.T(Vector3(0, 4.2, 0)), 0.0, false)
	k.box(Vector3(0.85, 1.42, 0.2), c("33271d"), MeshKit.T(Vector3(0, 0.71, 2.06)))
	return k.commit()

## سقف قش لأوضة مربعة صغيرة (4.6 × 4.2). قاعدته عند y = THATCH_Y (فوق حد «التراب» بتاع خامة الحيطة)
const THATCH_Y := 3.0
static func thatch() -> ArrayMesh:
	var k := MeshKit.new(818)
	var straw := c("a3977a")
	var rings: Array = []
	for lv: Vector3 in [Vector3(1.0, -0.42, 0.0), Vector3(0.52, 0.85, 0.0), Vector3(0.09, 1.95, 0.0)]:
		var pts: Array = []
		for i in 12:
			var a := TAU * (i + 0.5) / 12.0
			var q := Vector2(cos(a), sin(a))
			q /= maxf(absf(q.x), absf(q.y)) * 0.75 + 0.25          # دائرة مربّعة
			var j := sin(i * 2.6) * 0.07 if lv.x == 1.0 else 0.0
			pts.append(Vector3(q.x * 2.55 * (lv.x + (0.12 if lv.x < 0.5 else 0.0)), THATCH_Y + lv.y + j, q.y * 2.3 * lv.x))
		rings.append(pts)
	for r in 2:
		for i in 12:
			var n := (i + 1) % 12
			_q(k, rings[r][i], rings[r + 1][i], rings[r + 1][n], rings[r][n], straw.darkened(0.12 if i % 2 else 0.0))
	return k.commit()

## الراكوبة: عيدان معووجة وقش مدلدل من الطرف
static func rakuba() -> ArrayMesh:
	var k := MeshKit.new(909)
	for p in [Vector2(-1.8, -1.3), Vector2(1.8, -1.3), Vector2(-1.8, 1.3), Vector2(1.8, 1.3)]:
		k.cyl(0.05, 0.08, 2.4, 4, c("6b5540"), MeshKit.T(Vector3(p.x, 1.15, p.y), Vector3(p.y * 0.03, 0, p.x * 0.03)), 0.0, false)
	k.box(Vector3(4.4, 0.22, 3.4), c("a09478"), MeshKit.T(Vector3(0, 2.32, 0), Vector3(0.03, 0, 0.02)), 0.1)
	k.box(Vector3(3.7, 0.16, 2.8), c("948a70"), MeshKit.T(Vector3(0.1, 2.48, 0), Vector3(0, 0.06, 0)), 0.1)
	return k.commit()

static func stall_roof() -> ArrayMesh:
	# قماش مشدود على العيدان: نازل في النص، وطرفو مدلدل ومموّج
	var k := MeshKit.new(1)
	var NX := 6
	var NZ := 4
	var P := func(i: int, j: int) -> Vector3:
		var u := float(i) / NX * 2.0 - 1.0
		var v := float(j) / NZ * 2.0 - 1.0
		var y := 2.32 - v * 0.11 - 0.17 * (1.0 - u * u) * (1.0 - v * v)
		var edge := maxf(absf(u), absf(v))
		var x := u * 1.8
		var z := v * 1.4
		if edge > 0.99:                                  # الطرف المدلدل
			y -= 0.13 + 0.05 * sin(i * 2.1 + j * 1.7)
			x *= 0.985; z *= 0.985
		return Vector3(x, y, z)
	for i in NX:
		var tone := Color(1, 1, 1) if i % 2 == 0 else Color(0.86, 0.86, 0.86)     # أقلام القماش
		for j in NZ:
			var a: Vector3 = P.call(i, j)
			var b: Vector3 = P.call(i + 1, j)
			var d: Vector3 = P.call(i, j + 1)
			var e: Vector3 = P.call(i + 1, j + 1)
			for v in [a, b, d, b, e, d]: k.verts.append(v); k.cols.append(tone)
	return k.commit()

static func stall_posts() -> ArrayMesh:
	var k := MeshKit.new(2)
	for p in [Vector2(-1.6, -1.2), Vector2(1.6, -1.2), Vector2(-1.6, 1.2), Vector2(1.6, 1.2)]:
		k.cyl(0.045, 0.06, 2.35, 5, c("8f7a60"), MeshKit.T(Vector3(p.x, 1.15, p.y)), 0.0, false)
	k.box(Vector3(2.8, 0.7, 0.9), c("a58d68"), MeshKit.T(Vector3(0, 0.35, 0.7)))
	return k.commit()

static func stick() -> ArrayMesh:
	var k := MeshKit.new(3)
	k.cyl(0.06, 0.09, 1.7, 4, c("7a5a3a"), MeshKit.T(Vector3(0, 0.85, 0)), 0.15)
	return k.commit()

static func well() -> ArrayMesh:
	var k := MeshKit.new(4)
	var wood := c("5e4330")
	k.cyl(1.2, 1.3, 0.8, 12, c("9a8a78"), MeshKit.T(Vector3(0, 0.4, 0)), 0.08, false)
	k.cyl(1.0, 1.0, 0.05, 12, c("1d2a2a"), MeshKit.T(Vector3(0, 0.55, 0)))
	k.cyl(0.08, 0.1, 2.4, 5, wood, MeshKit.T(Vector3(-1.3, 1.2, 0)))
	k.cyl(0.08, 0.1, 2.4, 5, wood, MeshKit.T(Vector3(1.3, 1.2, 0)))
	k.cyl(0.07, 0.07, 2.8, 5, wood, MeshKit.T(Vector3(0, 2.35, 0), Vector3(0, 0, PI / 2)))
	k.cyl(0.4, 0.3, 0.7, 8, c("8a4f2e"), MeshKit.T(Vector3(0.9, 0.35, 1.5)))
	k.cyl(0.4, 0.3, 0.7, 8, c("8a4f2e"), MeshKit.T(Vector3(-0.6, 0.35, 1.7)))
	return k.commit()

## مكعب وحدة (للحيطان) قاعدته على الأرض، من غير الوش التحتاني (ما بيتشاف)
static func unit_box() -> ArrayMesh:
	var k := MeshKit.new(5)
	k.box(Vector3.ONE, Color.WHITE, MeshKit.T(Vector3(0, 0.5, 0)), 0.05)
	var v := PackedVector3Array()
	var c2 := PackedColorArray()
	for t in range(0, k.verts.size(), 3):
		if k.verts[t].y + k.verts[t + 1].y + k.verts[t + 2].y < 0.01: continue
		for i in 3: v.append(k.verts[t + i]); c2.append(k.cols[t + i])
	k.verts = v; k.cols = c2
	return k.commit()

# ---- تفاصيل حيطة الحوش (قريب بس): قطعة وحدة بتتمد على الحيطة. x = الطول (وحدة)، y = الارتفاع (وحدة)، z بالمتر. الحيطة نفسها ±0.15
## طين: راس مدوّر معووج بارز شوية، وتحت كعب تخين مايل (المطرة بتاكل الحيطة من تحت فبيزيدوها طين)
static func wall_mud() -> ArrayMesh:
	var k := MeshKit.new(71)
	var n := 3
	var up := [0.0, 0.016, -0.012, 0.0]
	var out := [0.0, 0.03, -0.012, 0.0]
	var foot := Color(0.84, 0.81, 0.78)
	var w := Color(1, 1, 1)
	for i in n:
		var a := -0.5 + float(i) / n
		var b := -0.5 + float(i + 1) / n
		for s: float in [1.0, -1.0]:
			var row: Array = []
			for q: Array in [[a, up[i], out[i]], [b, up[i + 1], out[i + 1]]]:
				row.append([Vector3(q[0], 0.02, s * (0.25 + q[2])), Vector3(q[0], 0.32 + q[1] * 3.0, s * 0.153), Vector3(q[0], 0.885 + q[1], s * 0.15), Vector3(q[0], 0.905 + q[1], s * (0.18 + q[2] * 0.5)),
					Vector3(q[0], 0.985 + q[1], s * (0.185 + q[2] * 0.5)), Vector3(q[0], 1.05 + q[1], 0.0)])
			for e: Array in [[0, 1, foot], [2, 3, w], [3, 4, w], [4, 5, w]]:
				var p0: Vector3 = row[0][e[0]]
				var p1: Vector3 = row[0][e[1]]
				var r0: Vector3 = row[1][e[0]]
				var r1: Vector3 = row[1][e[1]]
				if s > 0.0: _q(k, p0, p1, r1, r0, e[2])
				else: _q(k, r0, r1, p1, p0, e[2])
	return k.commit()

## طوب: بلاطة فوق الحيطة، وعمود في أول كل قطعة، وقدمة تحت
static func wall_brick() -> ArrayMesh:
	var k := MeshKit.new(72)
	var band := func(x0: float, x1: float, y0: float, y1: float, z: float, col: Color, ends: bool, under: bool) -> void:
		for s: float in [1.0, -1.0]:
			_q(k, Vector3(x0 * s, y0, z * s), Vector3(x0 * s, y1, z * s), Vector3(x1 * s, y1, z * s), Vector3(x1 * s, y0, z * s), col) if s > 0.0 \
				else _q(k, Vector3(x1, y0, -z), Vector3(x1, y1, -z), Vector3(x0, y1, -z), Vector3(x0, y0, -z), col)
			if under: _q(k, Vector3(x0, y0, z * s), Vector3(x1, y0, z * s), Vector3(x1, y0, 0.14 * s), Vector3(x0, y0, 0.14 * s), col * 0.7)
		_q(k, Vector3(x0, y1, z), Vector3(x0, y1, -z), Vector3(x1, y1, -z), Vector3(x1, y1, z), col)
		if ends:
			_q(k, Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x1, y1, -z), Vector3(x1, y0, -z), col)
			_q(k, Vector3(x0, y0, -z), Vector3(x0, y1, -z), Vector3(x0, y1, z), Vector3(x0, y0, z), col)
	band.call(-0.5, 0.5, 0.0, 0.23, 0.185, Color(0.80, 0.78, 0.76), false, false)
	band.call(-0.5, 0.5, 0.985, 1.035, 0.24, Color.WHITE, false, true)
	band.call(-0.5, -0.4, 0.0, 1.0, 0.25, Color(0.93, 0.92, 0.91), true, false)
	band.call(-0.516, -0.384, 1.0, 1.085, 0.30, Color.WHITE, true, true)
	return k.commit()

# ---- الأوض: كل أوضة = جسم بمقاسها الحقيقي + سقف زنك مايل + باب وشباك بمقاس ثابت (فما في شي بيتمطط)
## جسم الأوضة: مكعب وحدة قاعدته على الأرض، ضهره (−z) أعلى من وشّه عشان السقف المايل. من غير سقف ولا أرضية
static func body() -> ArrayMesh:
	var k := MeshKit.new(6)
	var f := 0.85
	var w := Color.WHITE
	_q(k, Vector3(-0.5, 0, 0.5), Vector3(-0.5, f, 0.5), Vector3(0.5, f, 0.5), Vector3(0.5, 0, 0.5), w)
	_q(k, Vector3(0.5, 0, -0.5), Vector3(0.5, 1, -0.5), Vector3(-0.5, 1, -0.5), Vector3(-0.5, 0, -0.5), w)
	_q(k, Vector3(0.5, 0, 0.5), Vector3(0.5, f, 0.5), Vector3(0.5, 1, -0.5), Vector3(0.5, 0, -0.5), w)
	_q(k, Vector3(-0.5, 0, -0.5), Vector3(-0.5, 1, -0.5), Vector3(-0.5, f, 0.5), Vector3(-0.5, 0, 0.5), w)
	return k.commit()

## جسم المبنى الطويل (فصل، عنبر، مكتب): وحدة، والحيطة لحد HALL_WALL من الارتفاع، وفوقها مثلث الجملون في الطرفين
const HALL_WALL := 0.72
static func hall() -> ArrayMesh:
	var k := MeshKit.new(26)
	var h := HALL_WALL
	var w := Color.WHITE
	for s: float in [1.0, -1.0]:
		_q(k, Vector3(-0.5 * s, 0, 0.5 * s), Vector3(-0.5 * s, h, 0.5 * s), Vector3(0.5 * s, h, 0.5 * s), Vector3(0.5 * s, 0, 0.5 * s), w)
		_q(k, Vector3(0.5 * s, 0, 0.5 * s), Vector3(0.5 * s, h, 0.5 * s), Vector3(0.5 * s, h, -0.5 * s), Vector3(0.5 * s, 0, -0.5 * s), w)
		for v: Vector3 in [Vector3(0.5 * s, h, 0.5 * s), Vector3(0.5 * s, 1, 0), Vector3(0.5 * s, h, -0.5 * s)]:
			k.verts.append(v); k.cols.append(w)
	return k.commit()

## لوح زنك وحدة (الخامة zinc.gdshader بترسم التمويج بالمتر). السطح عند y = 0
static func zinc_sheet() -> ArrayMesh:
	var k := MeshKit.new(27)
	var w := Color.WHITE
	var e := Color(0.62, 0.62, 0.62)
	_q(k, Vector3(-0.5, 0, 0.5), Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), w)
	for s: float in [1.0, -1.0]:
		_q(k, Vector3(-0.5 * s, -1, 0.5 * s), Vector3(-0.5 * s, 0, 0.5 * s), Vector3(0.5 * s, 0, 0.5 * s), Vector3(0.5 * s, -1, 0.5 * s), e)
		_q(k, Vector3(0.5 * s, -1, 0.5 * s), Vector3(0.5 * s, 0, 0.5 * s), Vector3(0.5 * s, 0, -0.5 * s), Vector3(0.5 * s, -1, -0.5 * s), e)
	return k.commit()

## قطعة بارزة من الحيطة لقدّام (إطار، عتبة، مظلة): الوش والأربعة جوانب، من غير ضهر
static func _slab(k: MeshKit, x: float, y: float, w: float, h: float, z: float, col: Color) -> void:
	var x0 := x - w * 0.5
	var x1 := x + w * 0.5
	var y1 := y + h
	_panel(k, x, y, z, w, h, col)
	_q(k, Vector3(x0, y1, z), Vector3(x0, y1, 0), Vector3(x1, y1, 0), Vector3(x1, y1, z), col)
	_q(k, Vector3(x1, y, z), Vector3(x1, y, 0), Vector3(x0, y, 0), Vector3(x0, y, z), col * 0.75)
	_q(k, Vector3(x0, y, 0), Vector3(x0, y1, 0), Vector3(x0, y1, z), Vector3(x0, y, z), col * 0.9)
	_q(k, Vector3(x1, y, z), Vector3(x1, y1, z), Vector3(x1, y1, 0), Vector3(x1, y, 0), col * 0.9)

## باب داخل في إطارو: كتفين وعتبة فوق، ألواح وعوارض ومسكة، مظلة صغيرة فوق ودرجة تحت
static func _door(k: MeshKit, x: float, w: float, h: float) -> void:
	var frame := Color(0.80, 0.80, 0.80)
	var line := Color(0.42, 0.42, 0.42)
	for s: float in [-1.0, 1.0]: _slab(k, x + s * (w * 0.5 + 0.055), 0.0, 0.11, h + 0.1, 0.12, frame)
	_slab(k, x, h, w, 0.1, 0.12, frame)
	_panel(k, x, 0.0, 0.055, w, h, Color.WHITE)
	_panel(k, x, 0.0, 0.06, 0.025, h, line)
	for y: float in [0.24, h * 0.5, h - 0.2]: _panel(k, x, y, 0.066, w, 0.08, Color(0.74, 0.74, 0.74))
	_panel(k, x + 0.09, h * 0.5 - 0.17, 0.072, 0.05, 0.14, c("2c2824"))
	_slab(k, x, h + 0.14, w + 0.5, 0.07, 0.34, Color(0.97, 0.95, 0.90))
	_slab(k, x, 0.0, w + 0.34, 0.19, 0.3, Color(0.88, 0.84, 0.76))

## شباك بضلفتين شيش جوه إطار، وتحتو عتبة وفوقو مظلة
static func _window(k: MeshKit, x: float, y: float) -> void:
	var frame := Color(0.80, 0.80, 0.80)
	for s: float in [-1.0, 1.0]:
		_slab(k, x + s * 0.5, y - 0.06, 0.09, 1.12, 0.12, frame)
		_panel(k, x + s * 0.23, y, 0.055, 0.42, 1.0, Color.WHITE)
		for i in 4: _panel(k, x + s * 0.23, y + 0.12 + i * 0.21, 0.062, 0.31, 0.05, Color(0.5, 0.5, 0.5))
	_slab(k, x, y + 1.0, 0.92, 0.08, 0.12, frame)
	_panel(k, x, y, 0.062, 0.035, 1.0, Color(0.36, 0.36, 0.36))
	_slab(k, x, y - 0.13, 1.24, 0.08, 0.17, Color(0.97, 0.95, 0.90))
	_slab(k, x, y + 1.12, 1.36, 0.07, 0.32, Color(0.97, 0.95, 0.90))

## باب وشباك (عرض 2.9 م)، الوش عند z = 0. اللون من النسخة (ضلف الحديد)
static func front_m() -> ArrayMesh:
	var k := MeshKit.new(28)
	_door(k, -0.85, 0.9, 2.0)
	_window(k, 0.85, 1.0)
	return k.commit()

## باب براهو (المطبخ والحمّام والأوض الصغيرة)
static func front_s() -> ArrayMesh:
	var k := MeshKit.new(29)
	_door(k, 0.0, 0.8, 1.85)
	return k.commit()

## شباك براهو (ضهر الفصول والعنابر)
static func window() -> ArrayMesh:
	var k := MeshKit.new(30)
	_window(k, 0.0, 1.1)
	return k.commit()

## عود/ماسورة وحدة: ارتفاعها من تكبير y
static func post() -> ArrayMesh:
	var k := MeshKit.new(34)
	k.cyl(0.05, 0.06, 1.0, 3, Color.WHITE, MeshKit.T(Vector3(0, 0.5, 0)), 0.0, false)
	return k.commit()

## سور قش وعيدان، قطعة 4 م بطرف معووج، سُمكه ورقتين
static func fence() -> ArrayMesh:
	var k := MeshKit.new(35)
	var N := 8
	for lay in 2:
		var z := 0.07 if lay == 0 else -0.07
		for i in N:
			var x0 := -2.0 + 4.0 * i / N
			var x1 := x0 + 4.0 / N
			var y0 := 1.0 + 0.1 * sin(i * 2.4 + lay * 1.7)
			var y1 := 1.0 + 0.1 * sin((i + 1) * 2.4 + lay * 1.7)
			if i == 0: y0 = 1.0
			if i == N - 1: y1 = 1.0
			_q(k, Vector3(x0, 0, z), Vector3(x0, y0, z), Vector3(x1, y1, z), Vector3(x1, 0, z), Color.WHITE.darkened(0.16 * float((i * 3 + lay) % 4) / 3.0))
	for x: float in [-1.7, -0.35, 1.1]:
		k.cyl(0.035, 0.05, 1.28, 3, c("8a745c"), MeshKit.T(Vector3(x, 0.62, 0.12), Vector3(0.03, 0, x * 0.05)), 0.0, false)
	for s: float in [0.13, -0.13]:
		_q(k, Vector3(-2, 0.62, s), Vector3(-2, 0.68, s), Vector3(2, 0.7, s), Vector3(2, 0.63, s), c("8a745c"))
	return k.commit()

## عمود كهربا خشب 8.5 م بعارضة وعازلين
static func power_pole() -> ArrayMesh:
	var k := MeshKit.new(36)
	k.cyl(0.09, 0.15, 8.6, 5, c("6e6252"), MeshKit.T(Vector3(0, 4.3, 0)), 0.0, false)
	k.box(Vector3(1.7, 0.1, 0.1), c("5e5346"), MeshKit.T(Vector3(0, 8.0, 0)))
	for x: float in [-0.75, 0.0, 0.75]: k.cyl(0.05, 0.05, 0.22, 4, c("d8d4c8"), MeshKit.T(Vector3(x, 8.16 if x != 0.0 else 8.7, 0)), 0.0, false)
	return k.commit()

## سارية العلم على قاعدة أسمنت مدرّجة
static func flagpole() -> ArrayMesh:
	var k := MeshKit.new(37)
	for i in 3: k.box(Vector3(2.4 - i * 0.7, 0.25, 2.4 - i * 0.7), c("b8b0a0"), MeshKit.T(Vector3(0, 0.12 + i * 0.25, 0)), 0.03)
	k.cyl(0.04, 0.06, 7.0, 5, c("d8d8d4"), MeshKit.T(Vector3(0, 4.2, 0)), 0.0, false)
	var cols := [c("c8202c"), c("f2f0ea"), c("1c1c1c")]
	for i in 3:
		var y := 7.6 - (i + 1) * 0.37
		var a := Vector3(0.05, y, 0)
		_q(k, a, a + Vector3(0, 0.37, 0), a + Vector3(0.9, 0.31, 0.14), a + Vector3(0.9, -0.06, 0.14), cols[i])
		_q(k, a + Vector3(0.9, -0.06, 0.14), a + Vector3(0.9, 0.31, 0.14), a + Vector3(1.7, 0.27, -0.04), a + Vector3(1.7, -0.1, -0.04), cols[i])
	for s: float in [0.02, -0.02]:                       # المثلث الأخضر من الوشين
		for v: Vector3 in [Vector3(0.05, 6.49, s), Vector3(0.05, 7.6, s), Vector3(0.6, 7.02, 0.09 + s)]:
			k.verts.append(v); k.cols.append(c("2a7a45"))
	return k.commit()

## حمّالة الأزيار: إطار خشب + زيرين فخار بغطا وكوز (جوه الحوش أو «سبيل» برّه الباب)
static func zir_stand() -> ArrayMesh:
	var k := MeshKit.new(17)
	var wood := c("5e4330")
	for p in [Vector2(-0.6, -0.3), Vector2(0.6, -0.3), Vector2(-0.6, 0.3), Vector2(0.6, 0.3)]:
		k.cyl(0.04, 0.05, 1.5, 4, wood, MeshKit.T(Vector3(p.x, 0.75, p.y)))
	k.box(Vector3(1.45, 0.06, 0.75), wood, MeshKit.T(Vector3(0, 0.62, 0)))
	k.box(Vector3(1.6, 0.06, 0.9), c("b49a66"), MeshKit.T(Vector3(0, 1.52, 0)), 0.1)
	for x in [-0.33, 0.33]:
		k.lathe([Vector2(0.06, 0.0), Vector2(0.2, 0.06), Vector2(0.3, 0.3), Vector2(0.27, 0.52), Vector2(0.17, 0.66), Vector2(0.15, 0.7)], 9,
			c("9a5a36"), MeshKit.T(Vector3(x, 0.45, 0)), 0.05)
		k.cyl(0.17, 0.17, 0.03, 9, c("6b4c33"), MeshKit.T(Vector3(x, 1.17, 0)))
	k.cyl(0.05, 0.04, 0.09, 6, c("8a8f92"), MeshKit.T(Vector3(0.33, 1.23, 0)))
	return k.commit()

## العنقريب (سرير حبال)
static func angareb() -> ArrayMesh:
	var k := MeshKit.new(18)
	var wood := c("6b4a30")
	for p in [Vector2(-0.88, -0.4), Vector2(0.88, -0.4), Vector2(-0.88, 0.4), Vector2(0.88, 0.4)]:
		k.cyl(0.045, 0.035, 0.5, 5, wood, MeshKit.T(Vector3(p.x, 0.25, p.y)))
	for z in [-0.42, 0.42]: k.box(Vector3(1.9, 0.07, 0.07), wood, MeshKit.T(Vector3(0, 0.47, z)))
	for x in [-0.9, 0.9]: k.box(Vector3(0.07, 0.07, 0.9), wood, MeshKit.T(Vector3(x, 0.47, 0)))
	k.box(Vector3(1.78, 0.04, 0.78), c("d6c08a"), MeshKit.T(Vector3(0, 0.48, 0)), 0.06)
	return k.commit()

## مصطبة طين جنب الباب
static func bench() -> ArrayMesh:
	var k := MeshKit.new(19)
	k.box(Vector3(2.0, 0.45, 0.6), c("a08a68"), MeshKit.T(Vector3(0, 0.22, 0)), 0.06)
	k.box(Vector3(2.05, 0.06, 0.65), c("94805f"), MeshKit.T(Vector3(0, 0.46, 0)))
	return k.commit()

const SHOP_DOORS := ["7fa3b8", "3f8a56", "8f979b", "7fa3b8", "6fa0c8", "7d8a86"]
const SHOP_FRONTS := ["a8916a", "b8a27a", "b08a48", "a8916a", "6f9a8a", "c4b088"]

## باب دكان بضلفتين حديد، الوش عند z = 0 واللون من النسخة (براهو عشان لون الحيطة ما يغمّقو)
static func shop_door() -> ArrayMesh:
	var k := MeshKit.new(46)
	_shop_door(k, 0.0, 0.0, 1.0, Color.WHITE)
	return k.commit()

static func _shop_door(k: MeshKit, x: float, z: float, s: float, col: Color) -> void:
	# ضلفتين حديد بعارضة وخط في النص
	for p: Array in [[0.0, 2.35, 0.03, 2.4, c("3c3630")], [-0.53, 2.2, 0.06, 1.03, col], [0.53, 2.2, 0.06, 1.03, col.darkened(0.08)]]:
		var hw: float = float(p[3]) * 0.5 * s
		var cx: float = x + float(p[0]) * s
		var zz: float = z + float(p[2]) * s
		_q(k, Vector3(cx - hw, 0.1, zz), Vector3(cx - hw, p[1], zz), Vector3(cx + hw, p[1], zz), Vector3(cx + hw, 0.1, zz), p[4])
	for u: float in [-0.53, 0.53]:
		for y: float in [0.24, 1.32]:
			_panel(k, x + u * s, y, z + 0.065 * s, 0.78 * s, 0.72, col.darkened(0.2))
			_panel(k, x + u * s, y + 0.05, z + 0.07 * s, 0.68 * s, 0.62, col.lightened(0.04))
	for u: float in [-1.12, 1.12]: _slab(k, x + u * s, 0.0, 0.13 * s, 2.4, z + 0.14 * s, c("5a4c40"))
	_slab(k, x, 2.36, 2.5 * s, 0.13, z + 0.16 * s, c("5a4c40"))
	_q(k, Vector3(x - 1.06 * s, 1.1, z + 0.08 * s), Vector3(x - 1.06 * s, 1.2, z + 0.08 * s), Vector3(x + 1.06 * s, 1.2, z + 0.08 * s), Vector3(x + 1.06 * s, 1.1, z + 0.08 * s), col.darkened(0.3))

## الدكان وهو فاتح (shop_open.gdshader): الألوان في UV عشان لون النسخة للضلفتين بس
static func shop_open() -> ArrayMesh:
	var k := MeshKit.new(47)
	_panel(k, 0, 0.1, 0.13, 2.08, 2.25, c("1d1712"))
	var cols := ["b8402c", "d8a838", "3f7f4c", "3f6fa0", "e6dcc6", "9a5a2c", "c86a90", "f0c85a", "5a8fb8", "d8d0bc"]
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for r in 3:
		var y := 1.0 + r * 0.42
		_panel(k, 0, y - 0.04, 0.15, 1.9, 0.04, c("7a5a3c"))
		var x := -0.9
		while x < 0.82:
			var w := rng.randf_range(0.09, 0.2)
			_panel(k, x + w * 0.5, y, 0.155 + rng.randf() * 0.01, w - 0.015, rng.randf_range(0.16, 0.33), c(cols[rng.randi() % cols.size()]))
			x += w
	# الطربيزة قدام، وفوقها حاجات
	k.box(Vector3(1.35, 0.84, 0.36), c("8a6a48"), MeshKit.T(Vector3(-0.28, 0.42, 0.36)))
	for i in 5: k.box(Vector3(0.18, 0.12 + 0.08 * (i % 3), 0.2), c(cols[(i * 3) % 10]), MeshKit.T(Vector3(-0.82 + i * 0.27, 0.9 + 0.04 * (i % 3), 0.36)))
	var a := k.verts.size()
	for s: float in [-1.0, 1.0]:                       # الضلفتين مفتوحات على الحيطة
		_panel(k, s * 1.58, 0.1, 0.1, 1.02, 2.2, Color.WHITE)
		_panel(k, s * 1.58, 1.08, 0.115, 1.02, 0.09, c("5a5a5a"))
	var arr := k.commit().surface_get_arrays(0)
	var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var white := PackedColorArray()
	for i in k.verts.size():
		var q := k.cols[i]
		uv.append(Vector2(q.r, q.g)); uv2.append(Vector2(q.b, 1.0 if i >= a else 0.0)); white.append(Color.WHITE if q == Color.WHITE else Color(0.7, 0.7, 0.7))
	arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = uv2; arr[Mesh.ARRAY_COLOR] = white
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func shop_open_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/shop_open.gdshader")
	return m

## صف دكاكين 30 م (6 دكاكين): طوب مصفر، حافة مخرّمة فوق، أبواب حديد. الزنك (السقف والمظلة) نسخ براها — DistrictBuilder._shop_row
static func shops() -> ArrayMesh:
	var k := MeshKit.new(7)
	var side := c("a8916a")
	_q(k, Vector3(15, 0, -2.5), Vector3(15, 3.3, -2.5), Vector3(-15, 3.3, -2.5), Vector3(-15, 0, -2.5), side)
	_q(k, Vector3(15, 0, 2.5), Vector3(15, 3.3, 2.5), Vector3(15, 3.3, -2.5), Vector3(15, 0, -2.5), side)
	_q(k, Vector3(-15, 0, -2.5), Vector3(-15, 3.3, -2.5), Vector3(-15, 3.3, 2.5), Vector3(-15, 0, 2.5), side)
	_slab(k, 0, 4.0, 30.1, 0.07, 2.58, side * 1.1)                # بلاطة فوق الساتر
	for i in 7: k.box(Vector3(0.3, 3.98, 0.16), side * 1.06, MeshKit.T(Vector3(-15.0 + i * 5.0, 1.99, 2.56)))      # أعمدة بين الدكاكين
	k.box(Vector3(30.0, 0.13, 0.1), c("6e6252"), MeshKit.T(Vector3(0, 2.62, 5.2)))      # مرينة المظلة
	for i in 6:
		var x := -12.5 + i * 5
		var fc := c(SHOP_FRONTS[i])
		k.box(Vector3(4.96, 0.72, 0.2), fc.darkened(0.04), MeshKit.T(Vector3(x, 3.64, 2.4)))
		for s: float in [2.505, 2.295]:                       # الفتحات المخرّمة: مربعات غامقة (أرخص من طوب مفرّغ)
			for j in 5: _panel(k, x - 2.0 + j, 3.58, s, 0.5, 0.26, c("4e4334"))
		HallShops.face(k, func(u: float, y: float, z: float) -> Vector3: return Vector3(x + u, y, 2.5 + z), 2.5, 3.3, fc)
	for i in 7: k.cyl(0.05, 0.06, 2.75, 3, c("6e6252"), MeshKit.T(Vector3(-14.9 + i * 4.966, 1.37, 5.2)), 0.0, false)
	_q(k, Vector3(-15, 0.22, 4.9), Vector3(-15, 0.22, 2.5), Vector3(15, 0.22, 2.5), Vector3(15, 0.22, 4.9), c("98876c"))
	_q(k, Vector3(-15, 0, 4.9), Vector3(-15, 0.22, 4.9), Vector3(15, 0.22, 4.9), Vector3(15, 0, 4.9), c("98876c"))
	return k.commit()

## وحدة دكانين ضهر لضهر في نص السوق: 5 م عرض × 5.6 م عمق، وباب في كل جهة
static func shop_pair() -> ArrayMesh:
	var k := MeshKit.new(38)
	var w := Color.WHITE
	for s: float in [1.0, -1.0]:
		_q(k, Vector3(-2.5 * s, 0, 2.8 * s), Vector3(-2.5 * s, 2.75, 2.8 * s), Vector3(2.5 * s, 2.75, 2.8 * s), Vector3(2.5 * s, 0, 2.8 * s), w)
		_q(k, Vector3(2.5 * s, 0, 2.8 * s), Vector3(2.5 * s, 2.75, 2.8 * s), Vector3(2.5 * s, 2.75, -2.8 * s), Vector3(2.5 * s, 0, -2.8 * s), w)
		for v: Vector3 in [Vector3(2.5 * s, 2.75, 2.8 * s), Vector3(2.5 * s, 3.42, 0), Vector3(2.5 * s, 2.75, -2.8 * s)]:
			k.verts.append(v); k.cols.append(w)
	return k.commit()

## أقمشة وهدوم معلّقة فوق قدام المحل (العارضة على 2.95 م، وأوطى حتة على 1.95: ما بتلمس راس زول)
static func drape() -> ArrayMesh:
	var k := MeshKit.new(49)
	var cols := ["b0453a", "e8d9a8", "3f6f9a", "d59a2e", "8a4a7a", "3f8a66", "e6e0d2", "c46a86", "2f4f7a"]
	_panel(k, 0, 2.93, 0.0, 3.5, 0.045, c("5b4630"))
	for i in 8:
		var x := -1.54 + i * 0.44
		var h := 0.62 + 0.36 * absf(sin(i * 2.1))
		_q(k, Vector3(x - 0.19, 2.95 - h, 0.05), Vector3(x - 0.17, 2.95, 0.0), Vector3(x + 0.17, 2.95, 0.0), Vector3(x + 0.19, 2.95 - h, -0.03), c(cols[(i * 4) % 9]))
	return k.commit()

## أواني وبلاستيك مرصوصة: حلل ألمونيوم فوق بعض، وجرادل وصحون
static func pots() -> ArrayMesh:
	var k := MeshKit.new(50)
	var tin := c("b9bfc2")
	for i in 3: k.cyl(0.27 - i * 0.05, 0.25 - i * 0.05, 0.22, 7, tin.darkened(0.06 * i), MeshKit.T(Vector3(-0.42, 0.11 + i * 0.23, 0.0)), 0.0, true)
	for i in 3: k.cyl(0.2, 0.15, 0.2, 7, c(["3a7fb0", "c23b2a", "3f9a5a"][i]), MeshKit.T(Vector3(0.08, 0.1 + i * 0.19, -0.05)), 0.0, true)
	for i in 2: k.cyl(0.21, 0.13, 0.12, 7, c(["e0b030", "d8d4c8"][i]), MeshKit.T(Vector3(0.5, 0.06 + i * 0.12, 0.08)), 0.0, true)
	return k.commit()

## كشك زنك مدهون 2.2 × 2 م، شباكو +z ومظلة قدامو
static func kiosk() -> ArrayMesh:
	var k := MeshKit.new(39)
	k.box(Vector3(2.2, 2.2, 2.0), Color.WHITE, MeshKit.T(Vector3(0, 1.1, 0)), 0.03)
	_panel(k, 0, 1.0, 1.02, 1.7, 0.95, c("2b2620"))
	k.box(Vector3(1.9, 0.07, 0.4), c("8a7a60"), MeshKit.T(Vector3(0, 0.98, 1.15)))
	for i in 4: k.box(Vector3(0.26, 0.24, 0.2), [c("c0522f"), c("d0a030"), c("4f8f5e"), c("d8d0bc")][i], MeshKit.T(Vector3(-0.6 + i * 0.4, 1.14, 1.12)))
	return k.commit()

## هدوم معلقة على حبل بين عمودين
static func clothes() -> ArrayMesh:
	var k := MeshKit.new(40)
	for x: float in [-1.7, 1.7]: k.cyl(0.04, 0.05, 2.1, 4, c("6b5540"), MeshKit.T(Vector3(x, 1.05, 0)), 0.0, false)
	var cols := ["b0453a", "e8e2d2", "3f6f9a", "c99a3a", "7a4f7a", "4f8a66", "d8d0c0"]
	for i in 7:
		var x := -1.42 + i * 0.47
		var h := 0.95 + 0.25 * sin(i * 2.3)
		_q(k, Vector3(x - 0.2, 2.0 - h, 0.06), Vector3(x - 0.15, 2.0, 0), Vector3(x + 0.15, 2.0, 0), Vector3(x + 0.2, 2.0 - h, -0.03), c(cols[i]))
	_q(k, Vector3(-1.7, 1.98, 0), Vector3(-1.7, 2.02, 0), Vector3(1.7, 2.02, 0), Vector3(1.7, 1.98, 0), c("5b4630"))
	return k.commit()

## فرشة على الأرض: مشمع وأكوام. kind: "spice" بهار وحبوب، "mango" مانجو وكراتين
static func goods(kind: String) -> ArrayMesh:
	var k := MeshKit.new(41)
	var tarp := c("3f6f9f") if kind == "spice" else c("c2a052")
	_q(k, Vector3(-1.0, 0.05, 0.75), Vector3(-1.0, 0.05, -0.75), Vector3(1.0, 0.05, -0.75), Vector3(1.0, 0.05, 0.75), tarp)
	if kind == "spice":
		var cols := ["8a3a24", "b98a44", "6b4a30", "c8b486", "9a5a2c", "5e6a38"]
		for i in 6: k.cyl(0.02, 0.27, 0.3, 5, c(cols[i]), MeshKit.T(Vector3(-0.65 + (i % 3) * 0.65, 0.2, -0.35 + int(i / 3.0) * 0.7)), 0.06, false)
	else:
		for i in 3: k.sphere(0.34, 6, 2, c("d09a34") if i != 1 else c("9a9a3c"), MeshKit.T(Vector3(-0.6 + i * 0.6, 0.05, 0.25), Vector3.ZERO, Vector3(1, 0.8, 1)), 0.12, true)
		for i in 2: k.box(Vector3(0.5, 0.3, 0.36), c("a98456"), MeshKit.T(Vector3(-0.45 + i * 0.8, 0.2, -0.42), Vector3(0, i * 0.3, 0)))
	return k.commit()

## الجزارة: قطع لحم معلّقة على عارضة فوق تربيزة الفرشة (stall_posts)، وميزان وحتة لحم على التربيزة
static func meat() -> ArrayMesh:
	var k := MeshKit.new(43)
	k.box(Vector3(3.2, 0.06, 0.06), c("5b4630"), MeshKit.T(Vector3(0, 1.98, 0.75)))
	for i in 4:
		var x := -1.15 + i * 0.72
		var h: float = [0.62, 0.48, 0.7, 0.42][i]
		k.box(Vector3(0.02, 0.16, 0.02), c("8a8a88"), MeshKit.T(Vector3(x, 1.88, 0.75)))
		k.cyl(0.05, 0.15, h, 6, c(["8c2f2a", "a2433a", "7f2a26", "96382f"][i]), MeshKit.T(Vector3(x, 1.8 - h * 0.5, 0.75)), 0.05)
		k.box(Vector3(0.05, h * 0.7, 0.07), c("e6d3bd"), MeshKit.T(Vector3(x + 0.1, 1.8 - h * 0.55, 0.78)))
	k.box(Vector3(0.7, 0.14, 0.5), c("8f7350"), MeshKit.T(Vector3(-0.8, 0.77, 0.72)))
	k.box(Vector3(0.36, 0.1, 0.24), c("96382f"), MeshKit.T(Vector3(-0.8, 0.89, 0.72)), 0.03)
	k.box(Vector3(0.3, 0.2, 0.26), c("7f8f98"), MeshKit.T(Vector3(0.7, 0.8, 0.72)))
	k.cyl(0.17, 0.12, 0.04, 8, c("c8ccca"), MeshKit.T(Vector3(0.7, 0.93, 0.72)))
	return k.commit()

## خضار وفاكهة على تربيزة الفرشة: طماطم وبصل وبامية وليمون، وبطيخ على الأرض
static func veg() -> ArrayMesh:
	var k := MeshKit.new(44)
	var cols := ["c23b2a", "a8587a", "5f8a3a", "d9c23c"]
	for i in 4:
		var x := -1.02 + i * 0.68
		k.box(Vector3(0.6, 0.12, 0.7), c("a98456"), MeshKit.T(Vector3(x, 0.76, 0.7)))
		k.sphere(0.3, 7, 3, c(cols[i]), MeshKit.T(Vector3(x, 0.8, 0.7), Vector3.ZERO, Vector3(0.95, 0.75, 1.1)), 0.14, true)
	for i in 3: k.sphere(0.2, 7, 4, c("3f6b34") if i != 1 else c("5d8a44"), MeshKit.T(Vector3(-0.5 + i * 0.44, 0.17, 1.38 + 0.1 * (i % 2)), Vector3.ZERO, Vector3(1.2, 0.95, 1)), 0.04)
	return k.commit()

## كوم محصول على مشمع. لون النسخة = لون الحبوب (عيش، سمسم، كركدي)، وجنبو كيلة
static func grain_heap() -> ArrayMesh:
	var k := MeshKit.new(45)
	k.lathe([Vector2(1.0, 0.03), Vector2(0.86, 0.16), Vector2(0.55, 0.5), Vector2(0.26, 0.74), Vector2(0.0, 0.8)], 10, Color.WHITE, Transform3D.IDENTITY, 0.05)
	_q(k, Vector3(-1.2, 0.03, 1.1), Vector3(-1.2, 0.03, -1.1), Vector3(1.2, 0.03, -1.1), Vector3(1.2, 0.03, 1.1), c("8a9aa4"))
	k.cyl(0.16, 0.14, 0.2, 8, c("b9bdb8"), MeshKit.T(Vector3(0.85, 0.12, 0.75)))
	return k.commit()

## رصّة شوالات (دخن، سمسم، صمغ)
static func sacks() -> ArrayMesh:
	var k := MeshKit.new(42)
	for p: Vector3 in [Vector3(-0.55, 0, -0.3), Vector3(0.55, 0, -0.3), Vector3(-0.55, 0, 0.3), Vector3(0.55, 0, 0.3), Vector3(-0.3, 1, 0), Vector3(0.6, 1, 0.05), Vector3(0.1, 2, 0)]:
		k.box(Vector3(1.02, 0.32, 0.55), c("b08d5c").darkened(0.05 * fposmod(p.x * 7.0, 2.0)), MeshKit.T(Vector3(p.x, 0.16 + p.y * 0.31, p.z), Vector3(0, p.x * 0.12, 0)), 0.05)
	return k.commit()

## بالات قطن مرصوصة: خيش فاتح وأحزمة غامقة، 3 صفوف
static func bales() -> ArrayMesh:
	var k := MeshKit.new(61)
	for p: Vector3 in [Vector3(-1.2, 0, -0.45), Vector3(0, 0, -0.45), Vector3(1.2, 0, -0.45), Vector3(-1.2, 0, 0.45), Vector3(0, 0, 0.45), Vector3(1.2, 0, 0.45), Vector3(-0.6, 1, 0), Vector3(0.62, 1, 0.05)]:
		var at := MeshKit.T(Vector3(p.x, 0.4 + p.y * 0.8, p.z), Vector3(0, p.x * 0.05, 0))
		k.box(Vector3(1.14, 0.8, 0.82), c("ddd2b6").darkened(0.04 * fposmod(p.x * 5.0 + p.z, 2.0)), at, 0.04)
		for sx: float in [-0.3, 0.3]: k.box(Vector3(0.05, 0.83, 0.85), c("6e6250"), at * MeshKit.T(Vector3(sx, 0, 0)))
	return k.commit()

## كوم قطن خام
static func cotton_heap() -> ArrayMesh:
	var k := MeshKit.new(62)
	k.lathe([Vector2(3.0, 0.0), Vector2(2.7, 0.35), Vector2(1.9, 1.05), Vector2(1.0, 1.6), Vector2(0.35, 1.85), Vector2(0.0, 1.9)], 11, c("ece7da"), Transform3D.IDENTITY, 0.05)
	return k.commit()

## ضلفة باب حديد 2.5 × 2.1 (المفصلة عند x=0): صاج وإطار وعارضة ومربعات بارزة
static func gate() -> ArrayMesh:
	var k := MeshKit.new(8)
	k.box(Vector3(2.5, 2.0, 0.04), Color(0.93, 0.93, 0.93), MeshKit.T(Vector3(1.25, 1.1, 0)))
	var rim := Color(0.74, 0.74, 0.74)
	for s: float in [0.04, -0.04]:                       # معيّن بارز في كل مربع، زي أبواب الحدادين
		for u: float in [0.65, 1.85]:
			for v: float in [0.62, 1.57]:
				for e: Array in [[0.34, 1.0, Color(0.80, 0.80, 0.80)], [0.24, 1.3, Color(1, 1, 1)]]:
					var r: float = e[0]
					var z: float = s * e[1]
					_q(k, Vector3(u - r * 1.25, v, z), Vector3(u, v + r, z), Vector3(u + r * 1.25, v, z), Vector3(u, v - r, z), e[2])
	for i in 9:                                           # سنون حديد فوق الباب
		var u := 0.17 + i * 0.27
		_q(k, Vector3(u - 0.03, 2.08, 0.0), Vector3(u, 2.24, 0.0), Vector3(u, 2.24, 0.0), Vector3(u + 0.03, 2.08, 0.0), Color(0.7, 0.7, 0.7))
	for s: float in [0.035, -0.035]:
		for q: Array in [[0.06, 0.1, 0.12, 2.0], [2.44, 0.1, 0.12, 2.0], [1.25, 0.1, 2.5, 0.12], [1.25, 1.98, 2.5, 0.12], [1.25, 1.05, 2.5, 0.12]]:
			_panel(k, q[0], q[1], s, q[2], q[3], rim)
	return k.commit()

## ضلفة بوابة شبك (المدارس): إطار وأعواد
static func gate_bars() -> ArrayMesh:
	var k := MeshKit.new(43)
	for y: float in [0.15, 1.15, 2.05]: k.box(Vector3(2.5, 0.07, 0.05), Color.WHITE, MeshKit.T(Vector3(1.25, y, 0)))
	for i in 9: _panel(k, 0.04 + i * 0.3025, 0.15, 0, 0.05, 1.9, Color.WHITE)
	return k.commit()

## بيت البرش (خيمة الرحّل)
static func mat_hut() -> ArrayMesh:
	# بيت الرحّل: قبة شِقّة وبروش على عيدان محنية، مربوطة بحبال، وباب واطي عليهو ستارة ملفوفة
	var k := MeshKit.new(9)
	var bands := [c("8d7350"), c("b89c6c"), c("a5865a"), c("c4ab7c"), c("ae9164"), c("bda274"), c("9c8058")]
	var pt := func(t: float) -> Vector2: return Vector2(pow(cos(t * PI * 0.5), 0.72), pow(sin(t * PI * 0.5), 0.86))
	var xf := MeshKit.T(Vector3.ZERO, Vector3.ZERO, Vector3(2.7, 2.3, 2.3))
	for i in bands.size():
		var a: Vector2 = pt.call(float(i) / bands.size())
		var b: Vector2 = pt.call(minf(float(i + 1) / bands.size(), 0.999))
		k.lathe([a, a.lerp(b, 0.5) * 1.012, b], 22, bands[i], xf, 0.07)
	var rope := c("5b4630")
	for m in 5:                                         # حبال من الأرض للأرض فوق القبة
		var ang := PI * m / 5.0 + 0.31
		for s in 10:
			var q := []
			for e in [s, s + 1]:
				var u := float(e) / 10.0 * 2.0 - 1.0
				var r: Vector2 = pt.call(minf(1.0 - absf(u), 0.999)) * 1.025
				q.append(Vector3(cos(ang) * r.x * signf(u) * 2.7, r.y * 2.3, sin(ang) * r.x * signf(u) * 2.3))
			var d: Vector3 = q[1] - q[0]
			if d.length() < 0.01: continue
			k.cyl(0.02, 0.02, d.length(), 3, rope, Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (q[0] + q[1]) * 0.5), 0.0, false)
	for i in 26:                                        # ذيل الشقة على الأرض: أحجار وتراب
		var a := TAU * i / 26.0
		if absf(angle_difference(a, PI * 0.5)) < 0.3: continue
		k.blob(0.13 + 0.05 * sin(i * 2.7), c("8b7a66") if i % 3 else c("6f6152"), MeshKit.T(Vector3(cos(a) * 2.76, 0.04, sin(a) * 2.36), Vector3(i, i * 2, 0), Vector3(1.3, 0.8, 1.0)), 0.15)
	k.box(Vector3(1.0, 1.35, 0.5), c("1c130d"), MeshKit.T(Vector3(0, 0.67, 2.02)))
	for x in [-0.55, 0.55]: k.cyl(0.045, 0.055, 1.5, 6, c("6b4c33"), MeshKit.T(Vector3(x, 0.74, 2.3)))
	k.cyl(0.05, 0.05, 1.35, 6, c("6b4c33"), MeshKit.T(Vector3(0, 1.47, 2.3), Vector3(0, 0, PI / 2)))
	k.cyl(0.13, 0.13, 1.05, 9, c("8a3a2c"), MeshKit.T(Vector3(0, 1.36, 2.33), Vector3(0, 0, PI / 2)), 0.12)
	return k.commit()

static func stubble() -> ArrayMesh:
	var k := MeshKit.new(10)
	for i in 4:
		k.cyl(0.025, 0.035, rr(0.5, 1.1), 3, Color.WHITE, MeshKit.T(Vector3(rr(-0.25, 0.25), 0.35, rr(-0.15, 0.15)), Vector3(rr(-0.25, 0.25), 0, rr(-0.25, 0.25))), 0.15)
	k.cone(0.06, 0.6, 3, c("e0d0a0"), MeshKit.T(Vector3(0.1, 0.6, 0), Vector3(0.9, 0, 0.6)))
	return k.commit()

static func sesame() -> ArrayMesh:
	var k := MeshKit.new(11)
	k.cone(0.85, 2.3, 8, c("a8916a"), MeshKit.T(Vector3(0, 1.15, 0)), 0.15)
	k.cyl(0.88, 0.9, 0.12, 8, c("7a6648"), MeshKit.T(Vector3(0, 0.9, 0)))
	return k.commit()

static func trough() -> ArrayMesh:
	var k := MeshKit.new(12)
	k.box(Vector3(2.6, 0.55, 0.8), c("5a4330"), MeshKit.T(Vector3(0, 0.28, 0)), 0.1)
	k.box(Vector3(2.3, 0.05, 0.55), c("40585a"), MeshKit.T(Vector3(0, 0.5, 0)))
	return k.commit()

## نار الفريق + الكفتيرة والجبنة
static func fire() -> ArrayMesh:
	var k := MeshKit.new(13)
	for i in 7:
		var a := TAU * i / 7.0
		k.sphere(0.22, 5, 3, c("6a6058"), MeshKit.T(Vector3(cos(a) * 0.6, 0.1, sin(a) * 0.6)), 0.1)
	k.cyl(0.5, 0.5, 0.05, 8, c("1a1410"), MeshKit.T(Vector3(0, 0.03, 0)))
	for i in 3: k.cyl(0.05, 0.06, 0.9, 4, c("3a2618"), MeshKit.T(Vector3(0, 0.15, 0), Vector3(PI / 2, i * 1.05, 0)))
	k.cyl(0.12, 0.16, 0.25, 8, c("3a3a3a"), MeshKit.T(Vector3(0.9, 0.12, 0.3)))
	k.sphere(0.11, 8, 4, c("5a3020"), MeshKit.T(Vector3(1.1, 0.1, -0.1)))
	return k.commit()

## مئذنة رفيعة 8 أضلاع بتلات بلكونات وراس مدبب بهلال (24 م)
static func _minaret(k: MeshKit, at: Vector3, col: Color, trim: Color, s := 1.0) -> void:
	var T := func(y: float) -> Transform3D: return Transform3D(Basis().scaled(Vector3(s, s, s)), at + Vector3(0, y * s, 0))
	k.box(Vector3(2.6, 3.0, 2.6), col, T.call(1.5), 0.02)
	k.lathe([Vector2(1.12, 3.0), Vector2(1.0, 9.0), Vector2(0.9, 9.0), Vector2(0.82, 14.5), Vector2(0.72, 14.5), Vector2(0.62, 19.2)], 8, col, T.call(0.0), 0.02)
	for q: Vector2 in [Vector2(9.0, 1.5), Vector2(14.5, 1.3), Vector2(19.2, 1.1)]:
		k.lathe([Vector2(q.y * 0.6, q.x - 0.55), Vector2(q.y, q.x), Vector2(q.y, q.x + 0.75), Vector2(q.y - 0.12, q.x + 0.75), Vector2(q.y - 0.12, q.x + 0.1), Vector2(0.4, q.x + 0.1)], 8, trim, T.call(0.0))
	k.cyl(0.42, 0.5, 1.9, 8, col, T.call(20.1), 0.0, false)
	k.cone(0.68, 2.4, 8, trim, T.call(22.2))
	k.cyl(0.03, 0.03, 0.9, 4, c("d8b040"), T.call(23.7), 0.0, false)
	k.torus(0.2, 0.045, c("d8b040"), T.call(24.3) * MeshKit.T(Vector3.ZERO, Vector3(PI / 2, 0, 0)), 8, 4)

static func minaret() -> ArrayMesh:
	var k := MeshKit.new(44)
	_minaret(k, Vector3.ZERO, c("c9bd9e"), c("a9b596"))
	return k.commit()

static func dome() -> ArrayMesh:
	var k := MeshKit.new(45)
	k.cyl(2.5, 2.6, 0.8, 12, c("c9b48a"), MeshKit.T(Vector3(0, 0.3, 0)), 0.0, false)
	k.sphere(2.5, 12, 5, c("a6b88e"), MeshKit.T(Vector3(0, 0.7, 0), Vector3.ZERO, Vector3(1, 1.05, 1)), 0.0, true)
	k.cyl(0.05, 0.05, 1.1, 4, c("d8b040"), MeshKit.T(Vector3(0, 3.8, 0)), 0.0, false)
	return k.commit()

static func mosque() -> ArrayMesh:
	var k := MeshKit.new(14)
	var cream := c("cfc3a2")
	var green := c("5f9a78")
	k.box(Vector3(15, 5.2, 15), cream, MeshKit.T(Vector3(0, 2.6, 0)), 0.03)
	k.box(Vector3(15.4, 0.55, 15.4), c("bdb08e"), MeshKit.T(Vector3(0, 5.35, 0)))
	for s: float in [0.0, PI * 0.5, PI, -PI * 0.5]:                # شبابيك قوس من فوق في كل الجهات
		var b := Basis(Vector3.UP, s)
		for i in range(-2, 3):
			if i == 0 and s == 0.0: continue
			var x := i * 2.8
			k.box(Vector3(1.2, 1.9, 0.1), green, Transform3D(b, b * Vector3(x, 2.0, 7.51)))
			k.cyl(0.6, 0.6, 0.1, 8, green, Transform3D(b, b * Vector3(x, 2.95, 7.51)) * MeshKit.T(Vector3.ZERO, Vector3(PI / 2, 0, 0)))
	k.box(Vector3(2.2, 3.2, 0.14), c("3f6f55"), MeshKit.T(Vector3(0, 1.6, 7.55)))
	k.cyl(3.3, 3.5, 1.0, 14, cream, MeshKit.T(Vector3(0, 6.1, 0)), 0.0, false)
	k.sphere(3.3, 14, 6, c("8fb79c"), MeshKit.T(Vector3(0, 6.6, 0)), 0.0, true)
	k.cyl(0.06, 0.06, 1.3, 4, c("d8b040"), MeshKit.T(Vector3(0, 10.4, 0)), 0.0, false)
	_minaret(k, Vector3(6.3, 0, 6.3), c("b0a88e"), c("9fa587"))
	return k.commit()

## صهريج الموية
static func tank() -> ArrayMesh:
	var k := MeshKit.new(15)
	var steel := c("7c8284")
	for p in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(-1.6, 1.6), Vector2(1.6, 1.6)]:
		k.cyl(0.12, 0.15, 8, 5, steel, MeshKit.T(Vector3(p.x, 4, p.y)))
	for h in [2.5, 5.5]:
		k.box(Vector3(3.3, 0.1, 0.1), steel, MeshKit.T(Vector3(0, h, 1.6)))
		k.box(Vector3(3.3, 0.1, 0.1), steel, MeshKit.T(Vector3(0, h, -1.6)))
	k.cyl(2.6, 2.6, 3.2, 14, c("8f8a80"), MeshKit.T(Vector3(0, 9.6, 0)), 0.06)
	k.cone(2.7, 0.8, 14, c("7a7570"), MeshKit.T(Vector3(0, 11.6, 0)))
	k.cyl(0.15, 0.15, 8, 5, c("5a6062"), MeshKit.T(Vector3(0.9, 4, 0)))
	return k.commit()

# ================================================================ حيوانات
const CAMEL_C := "bd9161"
const CAMEL_LEG := "a77d52"
static func camel_body(blanket: Color) -> ArrayMesh:
	var k := MeshKit.new(16)
	var cc := c(CAMEL_C)
	k.sphere(1.0, 10, 6, cc, MeshKit.T(Vector3(0, 1.95, 0), Vector3.ZERO, Vector3(0.55, 0.5, 1.05)))
	k.sphere(0.5, 8, 5, cc, MeshKit.T(Vector3(0, 2.4, -0.05), Vector3.ZERO, Vector3(0.8, 0.85, 1)))
	k.cyl(0.03, 0.05, 0.8, 4, c("8a6640"), MeshKit.T(Vector3(0, 1.7, -1.05), Vector3(-0.3, 0, 0)))
	k.box(Vector3(1.05, 0.1, 1.15), blanket, MeshKit.T(Vector3(0, 2.72, -0.05)), 0.06)
	k.box(Vector3(1.12, 0.5, 0.06), blanket, MeshKit.T(Vector3(0, 2.5, 0.5)))
	k.box(Vector3(1.12, 0.5, 0.06), blanket, MeshKit.T(Vector3(0, 2.5, -0.6)))
	k.box(Vector3(0.62, 0.14, 0.9), c("6b4a2e"), MeshKit.T(Vector3(0, 2.82, -0.05)))
	k.cyl(0.04, 0.05, 0.45, 5, c("5a3d25"), MeshKit.T(Vector3(0, 3.05, 0.42)))
	k.cyl(0.04, 0.05, 0.45, 5, c("5a3d25"), MeshKit.T(Vector3(0, 3.05, -0.52)))
	for s in [1.0, -1.0]: k.cone(0.06, 0.25, 4, c("e8c040"), MeshKit.T(Vector3(s * 0.58, 2.2, -0.05), Vector3(PI, 0, 0)))
	return k.commit(true)

static func camel_neck() -> ArrayMesh:
	var k := MeshKit.new(17)
	var cc := c(CAMEL_C)
	k.cyl(0.14, 0.24, 1.4, 6, cc, MeshKit.T(Vector3(0, 0.3, 0.25), Vector3(0.95, 0, 0)))
	k.box(Vector3(0.26, 0.26, 0.62), cc, MeshKit.T(Vector3(0, 0.8, 0.8), Vector3(0.15, 0, 0)))
	for s in [1.0, -1.0]: k.sphere(0.07, 5, 3, c("2a1d14"), MeshKit.T(Vector3(s * 0.14, 0.88, 0.7)))
	return k.commit(true)

static func camel_leg() -> ArrayMesh:
	var k := MeshKit.new(18)
	k.cyl(0.08, 0.11, 0.9, 5, c(CAMEL_LEG), MeshKit.T(Vector3(0, -0.45, 0)))
	k.cyl(0.06, 0.08, 0.9, 5, c(CAMEL_LEG), MeshKit.T(Vector3(0, -1.3, 0)))
	k.cyl(0.11, 0.12, 0.08, 6, c("7a5a3a"), MeshKit.T(Vector3(0, -1.73, 0.03)))
	return k.commit(true)

static func goat() -> ArrayMesh:
	# الجسم بروفايل دوراني راقد على z، وبعدو الرقبة والراس والأضنين والضنب والرجلين
	var k := MeshKit.new(19)
	var w := Color.WHITE
	var shade := Color(0.72, 0.7, 0.68)
	k.lathe([Vector2(0, -0.44), Vector2(0.13, -0.42), Vector2(0.2, -0.3), Vector2(0.215, -0.08), Vector2(0.2, 0.16), Vector2(0.17, 0.32), Vector2(0.08, 0.42), Vector2(0, 0.44)], 10, w, MeshKit.T(Vector3(0, 0.6, 0), Vector3(PI / 2, 0, 0), Vector3(0.92, 1, 1.12)), 0.06)
	k.cyl(0.075, 0.13, 0.36, 8, w, MeshKit.T(Vector3(0, 0.79, 0.41), Vector3(0.6, 0, 0)), 0.04)
	k.lathe([Vector2(0, -0.13), Vector2(0.075, -0.1), Vector2(0.085, 0.0), Vector2(0.055, 0.12), Vector2(0.045, 0.18), Vector2(0, 0.2)], 8, w, MeshKit.T(Vector3(0, 0.96, 0.56), Vector3(PI / 2 + 0.45, 0, 0)), 0.04)
	k.sphere(0.03, 6, 3, c("3a3028"), MeshKit.T(Vector3(0, 0.875, 0.735)))
	for s in [1.0, -1.0]:
		k.sphere(0.06, 6, 4, shade, MeshKit.T(Vector3(s * 0.12, 0.95, 0.5), Vector3(0, 0, s * -0.9), Vector3(0.45, 1.7, 0.8)))
		k.cone(0.022, 0.2, 5, c("3a3028"), MeshKit.T(Vector3(s * 0.045, 1.1, 0.46), Vector3(-0.6, 0, s * -0.2)))
		k.sphere(0.013, 5, 3, c("15110d"), MeshKit.T(Vector3(s * 0.075, 0.985, 0.6)))
	k.cone(0.03, 0.13, 5, shade, MeshKit.T(Vector3(0, 0.82, 0.66), Vector3(PI, 0, 0)))
	k.cone(0.035, 0.16, 5, w, MeshKit.T(Vector3(0, 0.76, -0.47), Vector3(-0.7, 0, 0)))
	for p in [Vector2(0.11, 0.27), Vector2(-0.11, 0.27), Vector2(0.11, -0.3), Vector2(-0.11, -0.3)]:
		k.cyl(0.055, 0.03, 0.26, 6, w, MeshKit.T(Vector3(p.x, 0.4, p.y)))
		k.cyl(0.026, 0.024, 0.26, 6, w, MeshKit.T(Vector3(p.x, 0.17, p.y)))
		k.cyl(0.027, 0.034, 0.06, 6, c("3a3028"), MeshKit.T(Vector3(p.x, 0.03, p.y)))
	return k.commit()
