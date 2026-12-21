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
	for i in 18:
		var d := Vector3(rr(-1, 1), rr(-0.5, 0.8), rr(-1, 1)).normalized() * rr(0.6, 1.3)
		k.card_random(e + d, rr(1.4, 1.9), _r("broad"), g, e, 0.35)
	return k.commit()

## النيم: شجرة ظل الحِلّة — تاج كبير كثيف
static func neem() -> ArrayMesh:
	var k := MeshKit.new(303)
	k.cyl(0.3, 0.45, 3.2, 7, c("4e3a2b"), MeshKit.T(Vector3(0, 1.6, 0)))
	for i in 4:
		var br := MeshKit.branch(Vector3(0, 3.0, 0), 0.7, TAU * i / 4.0 + 0.3, 1.8)
		k.cyl(0.08, 0.16, 1.8, 5, c("4e3a2b"), br[0])
	var g := c("456331")
	var e := Vector3(0, 4.9, 0)
	for i in 24:
		var d := Vector3(rr(-1, 1), rr(-0.45, 0.75), rr(-1, 1)).normalized() * rr(0.9, 2.3)
		k.card_random(e + d, rr(1.9, 2.5), _r("broad"), g, e, 0.35)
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
	for i in 7:
		k.card_random(Vector3(rr(-0.5, 0.5), rr(0.45, 0.85), rr(-0.5, 0.5)), rr(1.1, 1.5), _r("broad"), Color.WHITE, nc, 0.5)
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
		k.card_random(Vector3(rr(-0.3, 0.4), rr(0.35, 0.6), rr(-0.4, 0.3)), rr(0.8, 1.1), _r("broad"), Color(0.85, 0.82, 0.6), Vector3(0, 0, 0), 0.6)
	return k.commit()

static func rock() -> ArrayMesh:
	var k := MeshKit.new(707)
	k.sphere(1.0, 6, 3, Color.WHITE, Transform3D.IDENTITY, 0.1)
	return k.commit()

# ================================================================ مباني
## القُطّية
static func tukul() -> ArrayMesh:
	var k := MeshKit.new(808)
	k.cyl(2.2, 2.35, 2.2, 14, c("9c6a45"), MeshKit.T(Vector3(0, 1.1, 0)), 0.05)
	k.cone(2.95, 2.9, 14, c("c9a560"), MeshKit.T(Vector3(0, 3.6, 0)), 0.08)
	k.cyl(2.97, 2.97, 0.18, 14, c("a88645"), MeshKit.T(Vector3(0, 2.2, 0)))
	k.cone(0.35, 0.9, 6, c("8f7340"), MeshKit.T(Vector3(0, 5.3, 0)))
	k.box(Vector3(0.95, 1.6, 0.3), c("2e2119"), MeshKit.T(Vector3(0, 0.8, 2.22)))
	return k.commit()

## الراكوبة
static func rakuba() -> ArrayMesh:
	var k := MeshKit.new(909)
	for p in [Vector2(-1.8, -1.3), Vector2(1.8, -1.3), Vector2(-1.8, 1.3), Vector2(1.8, 1.3)]:
		k.cyl(0.07, 0.09, 2.3, 5, c("6b4c33"), MeshKit.T(Vector3(p.x, 1.15, p.y)))
	k.box(Vector3(4.4, 0.28, 3.4), c("c2a160"), MeshKit.T(Vector3(0, 2.35, 0)), 0.1)
	return k.commit()

static func stall_roof() -> ArrayMesh:
	var k := MeshKit.new(1)
	k.box(Vector3(3.6, 0.12, 2.8), Color.WHITE, MeshKit.T(Vector3(0, 2.3, 0), Vector3(0.08, 0, 0)))
	return k.commit()

static func stall_posts() -> ArrayMesh:
	var k := MeshKit.new(2)
	for p in [Vector2(-1.6, -1.2), Vector2(1.6, -1.2), Vector2(-1.6, 1.2), Vector2(1.6, 1.2)]:
		k.cyl(0.06, 0.08, 2.35, 5, c("6b4c33"), MeshKit.T(Vector3(p.x, 1.15, p.y)))
	k.box(Vector3(2.8, 0.7, 0.9), c("7a5536"), MeshKit.T(Vector3(0, 0.35, 0.7)))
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

## مكعب وحدة (للحيطان) قاعدته على الأرض
static func unit_box() -> ArrayMesh:
	var k := MeshKit.new(5)
	k.box(Vector3.ONE, Color.WHITE, MeshKit.T(Vector3(0, 0.5, 0)), 0.05)
	return k.commit()

## بيت جالوص: kind = "mud" | "zinc" | "white" | "brick" (طوب أحمر)
static func house(kind: String) -> ArrayMesh:
	var k := MeshKit.new(6)
	var body := c("ddd2bf") if kind == "white" else (c("9c5a3e") if kind == "brick" else c("ab7d55"))
	if kind == "brick":
		for i in 6: k.box(Vector3(8.03, 0.035, 4.53), c("c9b8a0"), MeshKit.T(Vector3(0, 0.45 + i * 0.45, 0)))
	k.box(Vector3(8, 3, 4.5), body, MeshKit.T(Vector3(0, 1.5, 0)), 0.04)
	if kind == "zinc":
		k.box(Vector3(8.6, 0.08, 5.3), c("9ea3a6"), MeshKit.T(Vector3(0, 3.15, 0), Vector3(0.1, 0, 0)), 0.05)
	else:
		k.box(Vector3(8.2, 0.4, 4.7), c("cfc3ae") if kind == "white" else c("9a6e4a"), MeshKit.T(Vector3(0, 3.15, 0)))
		for x in [-2.8, 2.8]: k.box(Vector3(0.18, 0.18, 0.6), c("4a4a4a"), MeshKit.T(Vector3(x, 3.0, 2.5)))
	k.box(Vector3(1.1, 2.15, 0.12), c("2f3a4a"), MeshKit.T(Vector3(1.3, 1.07, 2.26)))
	for x in [-2.1, 3.3]: k.box(Vector3(0.85, 0.8, 0.1), c("23262a"), MeshKit.T(Vector3(x, 1.85, 2.26)))
	k.box(Vector3(8.1, 0.25, 4.6), c("6e5038"), MeshKit.T(Vector3(0, 0.12, 0)))
	return k.commit()

## أوضة جانبية في الحوش (مطبخ/مخزن/أوضة ضيوف) 4.6 × 3.6، الباب في +z
static func room() -> ArrayMesh:
	var k := MeshKit.new(16)
	k.box(Vector3(4.6, 2.7, 3.6), c("a47650"), MeshKit.T(Vector3(0, 1.35, 0)), 0.04)
	k.box(Vector3(4.8, 0.3, 3.8), c("8f6644"), MeshKit.T(Vector3(0, 2.8, 0)))
	k.box(Vector3(0.95, 1.95, 0.1), c("3a3026"), MeshKit.T(Vector3(-0.9, 0.98, 1.81)))
	k.box(Vector3(0.7, 0.6, 0.08), c("23262a"), MeshKit.T(Vector3(1.1, 1.7, 1.81)))
	k.box(Vector3(4.7, 0.2, 3.7), c("6e5038"), MeshKit.T(Vector3(0, 0.1, 0)))
	k.cyl(0.05, 0.05, 0.6, 4, c("4a4a4a"), MeshKit.T(Vector3(1.9, 2.9, 1.6), Vector3(PI / 2, 0, 0)))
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
	k.box(Vector3(2.0, 0.45, 0.6), c("9a7050"), MeshKit.T(Vector3(0, 0.22, 0)), 0.06)
	k.box(Vector3(2.05, 0.06, 0.65), c("8a6246"), MeshKit.T(Vector3(0, 0.46, 0)))
	return k.commit()

## صف دكاكين السوق
static func shops() -> ArrayMesh:
	var k := MeshKit.new(7)
	var cols := ["2f6fa8", "3f8f58", "b2342a", "6a6f74", "d0a030", "3a8a8a"]
	k.box(Vector3(30, 3.6, 5), c("c9a47a"), MeshKit.T(Vector3(0, 1.8, 0)), 0.03)
	k.box(Vector3(30.4, 0.35, 5.2), c("b38f66"), MeshKit.T(Vector3(0, 3.75, 0)))
	k.box(Vector3(30.6, 0.08, 3), c("a3a8ab"), MeshKit.T(Vector3(0, 3.25, 3.9), Vector3(-0.12, 0, 0)))
	for i in 7: k.cyl(0.07, 0.07, 3.1, 5, c("4a4a4a"), MeshKit.T(Vector3(-15 + i * 5, 1.55, 5.2)))
	for i in 6:
		k.box(Vector3(3, 2.7, 0.1), c(cols[i]), MeshKit.T(Vector3(-12.5 + i * 5, 1.35, 2.52)), 0.08)
		k.box(Vector3(3.4, 0.6, 0.08), c("eee6d6"), MeshKit.T(Vector3(-12.5 + i * 5, 3.0, 2.54)))
	k.box(Vector3(30, 0.3, 2.6), c("8f7a64"), MeshKit.T(Vector3(0, 0.15, 3.8)))
	return k.commit()

## ضلفة باب حديد (المفصلة عند x=0)
static func gate() -> ArrayMesh:
	var k := MeshKit.new(8)
	k.box(Vector3(2.5, 2.1, 0.08), Color.WHITE, MeshKit.T(Vector3(1.25, 1.05, 0)), 0.04)
	return k.commit()

## بيت البرش (خيمة الرحّل)
static func mat_hut() -> ArrayMesh:
	var k := MeshKit.new(9)
	k.sphere(1.0, 12, 6, c("c4ad80"), MeshKit.T(Vector3.ZERO, Vector3.ZERO, Vector3(2.7, 2.3, 2.3)), 0.18, true)
	k.box(Vector3(1.0, 1.4, 0.3), c("2a1d14"), MeshKit.T(Vector3(0, 0.7, 2.15)))
	k.cyl(2.75, 2.8, 0.35, 12, c("7a6040"), MeshKit.T(Vector3(0, 0.17, 0)), 0.1)
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		k.box(Vector3(1.6, 0.05, 0.9), c("8a5a3a"), MeshKit.T(Vector3(cos(a) * 1.6, 1.7, sin(a) * 1.6), Vector3(0, -a, 0.8)), 0.1)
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

static func mosque() -> ArrayMesh:
	var k := MeshKit.new(14)
	var cream := c("e9dfc8")
	var green := c("3f7f5a")
	k.box(Vector3(15, 5.5, 15), cream, MeshKit.T(Vector3(0, 2.75, 0)), 0.03)
	k.box(Vector3(15.4, 0.5, 15.4), c("d6c9ae"), MeshKit.T(Vector3(0, 5.6, 0)))
	for i in range(-2, 3): k.box(Vector3(1.4, 2.6, 0.12), green, MeshKit.T(Vector3(i * 2.8, 1.8, 7.52)))
	k.box(Vector3(2.2, 3.4, 0.14), c("2c4a3a"), MeshKit.T(Vector3(0, 1.7, 7.55)))
	k.cyl(3.2, 3.4, 1.0, 16, cream, MeshKit.T(Vector3(0, 6.3, 0)))
	k.sphere(3.2, 16, 8, green, MeshKit.T(Vector3(0, 6.8, 0)), 0.0, true)
	k.cyl(0.06, 0.06, 1.3, 5, c("d8b040"), MeshKit.T(Vector3(0, 10.5, 0)))
	k.cyl(1.0, 1.25, 15, 10, cream, MeshKit.T(Vector3(6.3, 7.5, 6.3)), 0.03)
	k.cyl(1.6, 1.4, 0.5, 12, c("d6c9ae"), MeshKit.T(Vector3(6.3, 11.8, 6.3)))
	k.cyl(0.8, 1.0, 2.4, 10, cream, MeshKit.T(Vector3(6.3, 13.3, 6.3)))
	k.cone(0.95, 2.2, 10, green, MeshKit.T(Vector3(6.3, 15.6, 6.3)))
	k.torus(0.25, 0.05, c("d8b040"), MeshKit.T(Vector3(6.3, 17.0, 6.3), Vector3(PI / 2, 0, 0)), 12, 5)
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
	var k := MeshKit.new(19)
	k.sphere(1.0, 8, 5, Color.WHITE, MeshKit.T(Vector3(0, 0.6, 0), Vector3.ZERO, Vector3(0.25, 0.25, 0.46)))
	k.sphere(0.15, 6, 4, Color.WHITE, MeshKit.T(Vector3(0, 0.82, 0.45), Vector3.ZERO, Vector3(0.9, 1, 1.3)))
	for s in [1.0, -1.0]: k.cone(0.03, 0.22, 4, c("3a3028"), MeshKit.T(Vector3(s * 0.07, 1.0, 0.4), Vector3(-0.5, 0, 0)))
	for p in [Vector2(0.13, 0.3), Vector2(-0.13, 0.3), Vector2(0.13, -0.3), Vector2(-0.13, -0.3)]:
		k.cyl(0.03, 0.035, 0.5, 4, Color.WHITE, MeshKit.T(Vector3(p.x, 0.25, p.y)))
	return k.commit(true)
