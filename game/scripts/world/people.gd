class_name People
extends RefCounted
## ناس المدينة: أشكال حقيقية خفيفة من بلندر (assets/people، art/characters/town_people)، ثابتة (MultiMesh زي باقي حاجات الأحياء)، والنفَس ولفّة الراس في people.gdshader.
## الوش ناحية +z. لون النسخة = لون الجلابية أو التوب بس؛ البشرة والعِمّة والشعر من الصورة T_Town_People.
## simple(): الأشكال البسيطة القديمة، لركاب العربات البعيدين (gen_city_tool).
## ألفا اللون = نوع الحتة (فردي في العُشر = جزو من الراس وبيلف معاه):

const CLOTH := 1.0
const WOOD := 0.8
const WHITE := 0.6
const TOBE := 0.8                      # توب (في الأشكال الجديدة): النقشة والشريط من الشادر
const PLAIN := 0.4                     # لون الصورة زي ما هو
const DARK := 0.4
const SKIN := 0.2
const H_CLOTH := 0.9
const H_WHITE := 0.5
const H_DARK := 0.3
const H_SKIN := 0.1

const PANTS := 0.7                     # بنطلون: غامق من لون القميص
const KEYS := ["manStand", "manSit", "womanStand", "womanSit", "boyStand", "boySit", "girlStand", "girlSit", "shirtStand", "shirtSit", "capStand", "coatStand"]
const ROBES := ["f1ede4", "f1ede4", "ebe6da", "dfe6ea", "d9cfb8", "b9c4c8", "c9bda6", "8f9a94"]
const TOBES := ["c8503c", "d98a2b", "3f7fa8", "7a4a8c", "2f8f7a", "d8a8b4", "e0c060", "b03a5c", "f0e4d8", "5c8fb8"]

## مواعيد الزول: المجموعة مضروبة في ألفا لون النسخة، والشادر بيخفي الغايب. نفس الحساب هنا للعوائق (present)
enum {YARD, YARD_SIT, TRADER, BUYER, FIRE, MOTHER, FATHER, ELDER, KID, KID_PLAY, TODDLER, LINE, CLASS, BREAK, BREAK_PLAY, TEACHER, STAFF, GUARD, NURSE, INMATE, DRILL, VISITOR, COMMON}
const GROUP_A := [1.0, 12.0, 144.0, 1728.0, 20736.0]
## المجموعات من MOTHER لتحت: [بداية، فرق، نهاية، فرق] مرتين، وبعدها [نسبة الموجودين برّه المواعيد، بيدخلو من المطر؟]. الشادر بياخد نفس الجدول
const WHEN := [
	[5.6, 1.0, 11.0, 1.2, 14.6, 0.8, 18.8, 1.0, 0.0, 1.0],      # MOTHER
	[5.5, 0.6, 7.2, 0.8, 16.4, 1.2, 20.2, 1.2, 0.0, 1.0],       # FATHER: قبل الشغل وبعدو
	[6.2, 0.8, 11.4, 0.8, 15.0, 0.8, 20.0, 1.0, 0.0, 1.0],      # ELDER
	[5.8, 0.3, 6.5, 0.2, 14.3, 0.4, 18.9, 0.7, 0.0, 1.0],       # KID: في المدرسة الصباح
	[5.8, 0.3, 6.4, 0.2, 14.9, 0.8, 18.4, 0.6, 0.0, 1.0],       # KID_PLAY
	[7.2, 0.8, 11.6, 0.6, 15.0, 0.6, 18.4, 0.6, 0.0, 1.0],      # TODDLER
	[6.85, 0.12, 7.35, 0.05, 30.0, 0.0, 30.0, 0.0, 0.0, 1.0],   # LINE: طابور الصباح
	[7.42, 0.05, 9.95, 0.03, 10.7, 0.05, 13.2, 0.1, 0.0, 1.0],  # CLASS
	[10.0, 0.05, 10.6, 0.08, 30.0, 0.0, 30.0, 0.0, 0.0, 1.0],   # BREAK: فسحة الفطور
	[10.0, 0.05, 10.58, 0.08, 30.0, 0.0, 30.0, 0.0, 0.0, 1.0],  # BREAK_PLAY
	[6.6, 0.3, 13.6, 0.6, 30.0, 0.0, 30.0, 0.0, 0.0, 0.0],      # TEACHER
	[7.7, 0.7, 14.4, 0.8, 30.0, 0.0, 30.0, 0.0, 0.0, 0.0],      # STAFF
	[0.0, 0.0, 24.0, 0.0, 30.0, 0.0, 30.0, 0.0, 1.0, 0.0],      # GUARD: طول اليوم
	[6.4, 0.6, 20.0, 0.8, 30.0, 0.0, 30.0, 0.0, 0.4, 0.0],      # NURSE: وردية ليل صغيرة
	[8.4, 0.3, 11.0, 0.3, 15.4, 0.3, 17.4, 0.3, 0.0, 1.0],      # INMATE: ساعات الحوش
	[6.0, 0.05, 7.3, 0.05, 16.6, 0.05, 17.5, 0.05, 0.0, 1.0],   # DRILL
	[8.3, 0.9, 13.0, 0.9, 30.0, 0.0, 30.0, 0.0, 0.0, 1.0],      # VISITOR
	[6.8, 0.8, 11.2, 0.6, 14.8, 0.6, 20.6, 0.8, 0.2, 0.0]]      # COMMON: سكن القاعدة
const NODES := "life_people"
const DIR := "res://assets/people/"

## لون النسخة شايل المجموعة: الألفا للباقي من 5، وإشارة الأحمر والأخضر والأزرق للخمسات
static func paint(c: Color, g: int) -> Color:
	var k := g / 5
	c.a = GROUP_A[g % 5]
	if k & 1: c.r = -maxf(c.r, 0.01)
	if k & 2: c.g = -maxf(c.g, 0.01)
	if k & 4: c.b = -maxf(c.b, 0.01)
	return c

static func group_of(c: Color) -> int:
	return GROUP_A.find(snappedf(c.a, 1.0)) + (5 if c.r < 0.0 else 0) + (10 if c.g < 0.0 else 0) + (20 if c.b < 0.0 else 0)

## ناس البيت: من 4 لـ 7، نفس الأسرة كل مرة (الأب والأم، وأولاد، وحبوبة أو جد في بعض البيوت)
static func family(j: int) -> PackedStringArray:
	var out := PackedStringArray(["father", "mother"])
	for i in 2 + int(LifeClock.h01(j, 31) * 3.999):
		var r := LifeClock.h01(j, 32 + i)
		out.append(("grandma" if r < 0.09 else "grandpa") if r < 0.17 and i == 0 else ("toddler" if r < 0.34 else ("boy" if r < 0.68 else "girl")))
	return out

static var _mat: ShaderMaterial
static var _solid: Array = []          # [العائق, المجموعة, البذرة] للواقفين في السوق
static var _last := -1.0
static var _open := -1

static func seed_of(x: float, z: float) -> float: return fposmod(x * 0.137 + z * 0.219, 1.0)

## الزول ده موجود هسه؟ (نفس people.gdshader)
static func present(g: int, s: float, h: float, hot: bool, wet: float) -> bool:
	if g == FIRE: return true
	if g >= MOTHER:
		var t: Array = WHEN[g - MOTHER]
		if t[9] > 0.5 and wet > 0.3: return false
		var u := fposmod(s * 13.7, 1.0)
		var v := fposmod(s * 5.3, 1.0)
		if (h >= t[0] + t[1] * u and h <= t[2] + t[3] * v) or (h >= t[4] + t[5] * u and h <= t[6] + t[7] * v): return true
		return fposmod(s * 29.1, 1.0) < t[8]
	var a := fposmod(s * 13.7, 1.0)
	var b := fposmod(s * 5.3, 1.0)
	var c := fposmod(s * 29.1, 1.0)
	if g == TRADER:
		if h < 6.6 + 1.2 * a or h > (20.3 if c > 0.86 else 16.6 + 1.9 * b): return false
		return not (c < 0.3 and h > 12.2 + a * 0.5 and h < 14.4 + 0.7 * b)
	if wet > 0.3: return false
	if g == BUYER:
		if h < 7.0 + 1.8 * a or h > (20.0 if c > 0.88 else 15.7 + 1.8 * b): return false
		return not (c < 0.7 and h > 11.8 + a * 0.7 and h < 14.4 + 0.8 * b)
	if g == YARD: return (h > 5.7 + a and h < 10.6 + b) or (h > 14.8 + 0.5 * a and h < 18.2 + 0.8 * b)
	return (h > 6.0 + a and h < 11.0 + b) or (h > 14.4 + 0.8 * a and h < (21.6 + 2.2 * b if hot else 19.6 + 1.6 * b)) or (c < 0.3 and h > 11.0 and h < 15.3)

## الدكان فاتح هسه؟ (نفس shop_open.gdshader)
static func shop_open(s: float, h: float) -> bool:
	var a := fposmod(s * 13.7, 1.0)
	var b := fposmod(s * 5.3, 1.0)
	var c := fposmod(s * 29.1, 1.0)
	if c > 0.86 or h < 6.7 + 1.3 * a or h > (20.0 + b if c < 0.3 else 17.2 + 1.6 * b): return false
	return not (c > 0.62 and h > 12.4 + a * 0.4 and h < 14.4 + 0.6 * b)

## في أي زول من المجموعات دي ممكن يكون برّه هسه؟ (العقدة كلها بتتقفل)
static func _windows(h: float) -> int:
	var m := 1 << FIRE
	if h > 6.5 and h < 20.4: m |= 1 << TRADER
	if h > 6.9 and h < 20.1 and WorldClock.rain <= 0.3: m |= 1 << BUYER
	if WorldClock.rain <= 0.3:
		if (h > 5.6 and h < 11.7) or (h > 14.7 and h < 19.1): m |= 1 << YARD
		if h > 5.9 and h < 23.9: m |= 1 << YARD_SIT
	for i in WHEN.size():
		var t: Array = WHEN[i]
		if t[9] > 0.5 and WorldClock.rain > 0.3: continue
		if t[8] > 0.0 or (h >= t[0] and h <= t[2] + t[3]) or (h >= t[4] and h <= t[6] + t[7]): m |= 1 << (MOTHER + i)
	return m

static func solid(x: float, z: float, r: float, g: int) -> void:
	if Collision.off_main(): Collision.rec.append(solid.bind(x, z, r, g)); return
	Collision.add_circle(x, z, r)
	var col: Collision.Col = Collision.grid[Vector2i(floori(x / Collision.CG), floori(z / Collision.CG))][-1]
	var s := seed_of(x, z)
	_solid.append([col, g, s])
	col.roof = not present(g, s, WorldClock.hour, WorldClock.season == WorldClock.SAYF, WorldClock.rain)

## بيتنادى مرتين في الثانية (NightLights). ما بيعمل شي لو الوقت واقف
static func tick(tree: SceneTree) -> void:
	var h: float = WorldClock.hour
	var hot: bool = WorldClock.season == WorldClock.SAYF
	mat().set_shader_parameter("hot", 1.0 if hot else 0.0)
	mat().set_shader_parameter("rain", WorldClock.rain)
	var m := _windows(h)
	if m != _open:
		_open = m
		for n: Node3D in tree.get_nodes_in_group(NODES): n.visible = (int(n.get_meta("g")) & m) != 0
	var key := h + WorldClock.rain * 100.0
	if absf(key - _last) < 0.04: return
	_last = key
	for e: Array in _solid: (e[0] as Collision.Col).roof = not present(e[1], e[2], h, hot, WorldClock.rain)      # roof = بتمشي تحتو

## بعد ما قطع البلاطة تتبني: كل عقدة بتعرف مجموعاتها
static func tag(sc: Scatter) -> void:
	var m := _windows(WorldClock.hour)
	var i := 0
	for items: Array in sc.cells.values():
		var g := 0
		for it: Array in items: g |= 1 << group_of(it[1])
		var n := sc.nodes[i]
		n.set_meta("g", g)
		if DebugShot.args.has("folktest"): n.set_meta("who", items.map(func(it: Array) -> Array: return [group_of(it[1]), (it[0] as Transform3D).origin]))
		n.add_to_group(NODES)
		n.visible = (g & m) != 0
		i += 1

static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/people.gdshader")
		_mat.set_shader_parameter("atlas", load(DIR + "T_Town_People.png"))
		var w := PackedVector4Array()
		for t: Array in WHEN: w.append_array([Vector4(t[0], t[1], t[2], t[3]), Vector4(t[4], t[5], t[6], t[7]), Vector4(t[8], t[9], 0, 0)])
		_mat.set_shader_parameter("when_t", w)
	return _mat

static func mesh(key: String) -> ArrayMesh: return load(DIR + key + ".res")

static func simple(key: String) -> ArrayMesh:
	var k := MeshKit.new(77)
	var sit := key.ends_with("Sit")
	if key.begins_with("man"): _man(k, sit)
	elif key.begins_with("woman"): _woman(k, sit)
	elif key.begins_with("boy") or key.begins_with("girl"): _child(k, key.begins_with("girl"), sit)
	else: _shirt(k, sit, key.begins_with("cap"), key.begins_with("coat"))
	return k.commit()

static func _a(part: float, shade := 1.0) -> Color: return Color(shade, shade, shade, part)

## قماش حوالين الجسم: حلقات [الارتفاع، نص العرض، نص التخانة، إزاحة لقدام]
static func _loft(k: MeshKit, rings: Array, seg: int, c: Color, fold := 0.0) -> void:
	# fold: طيّات القماش، بتزيد لتحت (آخر حلقة فوق ملساء)
	var top: float = rings[-1][0]
	var tall: float = maxf(top - float(rings[0][0]), 0.01)
	for r in rings.size() - 1:
		var p: Array = rings[r]
		var q: Array = rings[r + 1]
		for i in seg:
			var a := TAU * i / seg
			var b := TAU * (i + 1) / seg
			var fp: float = fold * (top - p[0]) / tall
			var fq: float = fold * (top - q[0]) / tall
			var ea := -1.0 if i % 2 else 1.0
			var v := [Vector3(cos(a) * p[1], p[0], sin(a) * p[2]) * Vector3(1 + fp * ea, 1, 1 + fp * ea) + Vector3(0, 0, p[3]), Vector3(cos(b) * p[1], p[0], sin(b) * p[2]) * Vector3(1 - fp * ea, 1, 1 - fp * ea) + Vector3(0, 0, p[3]),
				Vector3(cos(a) * q[1], q[0], sin(a) * q[2]) * Vector3(1 + fq * ea, 1, 1 + fq * ea) + Vector3(0, 0, q[3]), Vector3(cos(b) * q[1], q[0], sin(b) * q[2]) * Vector3(1 - fq * ea, 1, 1 - fq * ea) + Vector3(0, 0, q[3])]
			for j in ([0, 1, 2, 1, 3, 2] if q[1] > 0.0 else [0, 1, 2]):
				k.verts.append(v[j]); k.cols.append(c)

static func _limb(k: MeshKit, a: Vector3, b: Vector3, ra: float, rb: float, c: Color) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	k.cyl(rb, ra, a.distance_to(b), 5, c, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), 0.0, false)

## الكُم أنبوبة واحدة من الكتف للكوع للطرف، وبعدو الإيد
static func _arm(k: MeshKit, sh: Vector3, el: Vector3, ha: Vector3, sleeve: float, c: Color) -> void:
	var cuff := el.lerp(ha, sleeve)
	var up := (el - sh).normalized()
	var fore := (ha - el).normalized()
	var at := [sh - up * 0.065, sh - up * 0.02, el, cuff]
	var dir := [up, up, (up + fore).normalized(), fore]
	var rad := [0.028, 0.072, 0.068, 0.076]
	var rings := []
	for n in 4:
		var x: Vector3 = (dir[n] as Vector3).cross(Vector3.BACK).normalized()
		var z: Vector3 = x.cross(dir[n])
		var ring := []
		for q in 6: ring.append(at[n] + (x * cos(TAU * q / 6.0) + z * sin(TAU * q / 6.0)) * rad[n])
		rings.append(ring)
	for n in 3:
		for q in 6:
			var w := (q + 1) % 6
			for v: Vector3 in [rings[n][q], rings[n][w], rings[n + 1][q], rings[n][w], rings[n + 1][w], rings[n + 1][q]]:
				k.verts.append(v); k.cols.append(c)
	_limb(k, cuff - fore * 0.03, ha, 0.036, 0.03, _a(SKIN))
	k.sphere(0.042, 5, 2, _a(SKIN), MeshKit.T(ha + fore * 0.03, Vector3.ZERO, Vector3(0.8, 1.0, 1.0)))

## y = نص الراس
static func _face(k: MeshKit, y: float, z: float) -> void:
	k.sphere(0.1, 8, 4, _a(H_SKIN), MeshKit.T(Vector3(0, y, z), Vector3.ZERO, Vector3(0.95, 1.27, 1.04)))
	k.cone(0.02, 0.055, 4, _a(H_SKIN), MeshKit.T(Vector3(0, y - 0.005, z + 0.098), Vector3(-0.35, 0, 0)))
	for s: float in [1.0, -1.0]:
		k.box(Vector3(0.028, 0.012, 0.012), _a(H_DARK), MeshKit.T(Vector3(s * 0.036, y + 0.022, z + 0.088)))

static func _man(k: MeshKit, sit: bool) -> void:
	var c := _a(CLOTH)
	var o := 0.0
	if sit:                                              # متربّع
		o = -0.6
		_loft(k, [[0.0, 0.40, 0.33, 0.12], [0.12, 0.42, 0.34, 0.12], [0.22, 0.32, 0.26, 0.07], [0.32, 0.21, 0.17, 0.0], [0.5, 0.205, 0.15, 0.0]], 10, c, 0.06)
		for s: float in [1.0, -1.0]: k.box(Vector3(0.2, 0.06, 0.09), _a(SKIN), MeshKit.T(Vector3(s * 0.13, 0.05, 0.43), Vector3(0, s * 0.4, 0)))
	else:
		_loft(k, [[0.1, 0.27, 0.23, 0.0], [0.5, 0.235, 0.2, 0.0], [0.92, 0.21, 0.165, 0.0], [1.1, 0.205, 0.15, 0.0]], 10, c, 0.09)
		for s: float in [1.0, -1.0]:
			k.box(Vector3(0.09, 0.07, 0.25), _a(WOOD), MeshKit.T(Vector3(s * 0.1, 0.035, 0.06)))
			_limb(k, Vector3(s * 0.1, 0.05, 0), Vector3(s * 0.1, 0.2, 0), 0.04, 0.045, _a(SKIN))
	_loft(k, [[1.1 + o, 0.205, 0.15, 0.0], [1.32 + o, 0.225, 0.14, 0.0], [1.41 + o, 0.19, 0.115, 0.0], [1.47 + o, 0.07, 0.07, 0.0]], 8, c)
	k.box(Vector3(0.035, 0.2, 0.012), _a(CLOTH, 0.9), MeshKit.T(Vector3(0, 1.31 + o, 0.139), Vector3(-0.06, 0, 0)))      # فتحة الجلابية
	_limb(k, Vector3(0, 1.44 + o, 0), Vector3(0, 1.57 + o, 0.01), 0.055, 0.05, _a(H_SKIN))
	if sit:
		_arm(k, Vector3(0.21, 1.36 + o, 0), Vector3(0.31, 0.5, 0.08), Vector3(0.24, 0.27, 0.3), 0.7, c)
		_arm(k, Vector3(-0.21, 1.36 + o, 0), Vector3(-0.32, 0.52, 0.06), Vector3(-0.2, 0.3, 0.32), 0.7, c)
	else:
		_arm(k, Vector3(0.21, 1.36, 0), Vector3(0.29, 1.09, -0.02), Vector3(0.27, 0.86, 0.09), 0.75, c)
		_arm(k, Vector3(-0.21, 1.36, 0), Vector3(-0.29, 1.09, 0.0), Vector3(-0.13, 1.1, 0.24), 0.7, c)
	var y := 1.645 + o
	_face(k, y, 0.012)
	k.sphere_part(0.095, 5, 2, PI / 2 - 1.0, 2.0, PI * 0.58, PI * 0.36, _a(H_DARK), MeshKit.T(Vector3(0, y - 0.035, 0.028)))       # دقن
	# العِمّة
	_loft(k, [[y + 0.035, 0.105, 0.115, 0.0], [y + 0.055, 0.143, 0.15, 0.0], [y + 0.105, 0.155, 0.16, -0.005], [y + 0.15, 0.125, 0.13, -0.01], [y + 0.18, 0.065, 0.07, -0.01], [y + 0.19, 0.0, 0.0, -0.01]], 8, _a(H_WHITE))
	k.box(Vector3(0.3, 0.03, 0.03), _a(H_WHITE, 0.86), MeshKit.T(Vector3(0, y + 0.1, 0.145), Vector3(0, 0, 0.35), Vector3(0.75, 1, 1)))

static func _woman(k: MeshKit, sit: bool) -> void:
	var c := _a(CLOTH)
	var o := 0.0
	if sit:
		o = -0.55
		_loft(k, [[0.0, 0.38, 0.36, 0.12], [0.15, 0.39, 0.37, 0.13], [0.26, 0.31, 0.3, 0.09], [0.36, 0.24, 0.2, 0.01], [0.45, 0.235, 0.18, 0.0]], 10, c, 0.06)
	else:
		_loft(k, [[0.05, 0.225, 0.21, 0.0], [0.45, 0.24, 0.21, 0.0], [0.85, 0.25, 0.195, 0.0], [1.0, 0.235, 0.18, 0.0]], 10, c, 0.08)
		for s: float in [1.0, -1.0]: k.box(Vector3(0.08, 0.05, 0.22), _a(WOOD), MeshKit.T(Vector3(s * 0.09, 0.025, 0.12)))
	# التوب: ملفوف على الكتفين والراس
	_loft(k, [[1.0 + o, 0.235, 0.18, 0.0], [1.22 + o, 0.245, 0.165, 0.0], [1.33 + o, 0.215, 0.14, -0.005], [1.4 + o, 0.14, 0.115, -0.015], [1.46 + o, 0.105, 0.105, -0.025]], 8, c)
	var y := 1.56 + o
	_loft(k, [[1.42 + o, 0.125, 0.115, -0.03], [y - 0.04, 0.122, 0.118, -0.035], [y + 0.05, 0.12, 0.122, -0.03], [y + 0.11, 0.09, 0.1, -0.025], [y + 0.14, 0.04, 0.05, -0.03], [y + 0.147, 0.0, 0.0, -0.03]], 8, _a(H_CLOTH))
	_face(k, y - 0.015, 0.03)
	k.sphere_part(0.108, 6, 1, PI / 2 - 1.1, 2.2, PI * 0.16, PI * 0.18, _a(H_DARK), MeshKit.T(Vector3(0, y - 0.01, 0.018)))        # شعر قدام التوب
	# طرف التوب فوق الكتف الشمال ونازل لورا، وطية قدام
	_limb(k, Vector3(0.2, 1.0 + o, 0.15), Vector3(-0.17, 1.35 + o, 0.08), 0.05, 0.045, _a(CLOTH, 0.88))
	k.box(Vector3(0.22, 0.62 if not sit else 0.42, 0.02), _a(CLOTH, 0.94), MeshKit.T(Vector3(-0.1, (1.03 if not sit else 0.6), -0.178), Vector3(0.06, 0, 0.04)))
	if sit:
		_arm(k, Vector3(0.21, 0.74, 0), Vector3(0.29, 0.47, 0.1), Vector3(0.14, 0.4, 0.34), 0.45, c)
		_arm(k, Vector3(-0.21, 0.74, 0), Vector3(-0.29, 0.47, 0.1), Vector3(-0.12, 0.33, 0.36), 0.45, c)
	else:
		_arm(k, Vector3(0.21, 1.27, 0), Vector3(0.28, 1.02, 0.02), Vector3(0.09, 1.0, 0.23), 0.45, c)
		_arm(k, Vector3(-0.21, 1.27, 0), Vector3(-0.28, 1.02, -0.01), Vector3(-0.27, 0.8, 0.09), 0.6, c)

## قميص وبنطلون: موظف، وعسكري بكاب، ودكتور بلابكوت
static func _shirt(k: MeshKit, sit: bool, cap: bool, coat: bool, hair := true) -> void:
	var c := _a(CLOTH)
	var o := -0.42 if sit else 0.0
	for s: float in [1.0, -1.0]:
		if sit:                                          # قاعد على كرسي
			_limb(k, Vector3(s * 0.1, 0.5, 0.0), Vector3(s * 0.11, 0.5, 0.42), 0.085, 0.07, _a(PANTS))
			_limb(k, Vector3(s * 0.11, 0.5, 0.42), Vector3(s * 0.11, 0.08, 0.40), 0.07, 0.055, _a(PANTS))
			k.box(Vector3(0.09, 0.07, 0.25), _a(DARK), MeshKit.T(Vector3(s * 0.11, 0.035, 0.46)))
		else:
			_limb(k, Vector3(s * 0.09, 0.9, 0), Vector3(s * 0.1, 0.08, 0), 0.088, 0.062, _a(PANTS))
			k.box(Vector3(0.09, 0.07, 0.25), _a(DARK), MeshKit.T(Vector3(s * 0.1, 0.035, 0.05)))
	if coat and not sit: _loft(k, [[0.52, 0.225, 0.17, 0.0], [0.9, 0.2, 0.145, 0.0]], 8, c, 0.05)
	else: _loft(k, [[0.84 + o, 0.165, 0.12, 0.0], [0.93 + o, 0.17, 0.125, 0.0]], 8, _a(PANTS))
	_loft(k, [[0.9 + o, 0.185, 0.135, 0.0], [1.1 + o, 0.18, 0.13, 0.0], [1.32 + o, 0.205, 0.13, 0.0], [1.41 + o, 0.17, 0.105, 0.0], [1.47 + o, 0.065, 0.065, 0.0]], 8, c)
	_limb(k, Vector3(0, 1.44 + o, 0), Vector3(0, 1.57 + o, 0.01), 0.052, 0.05, _a(H_SKIN))
	var y := 1.645 + o
	_face(k, y, 0.012)
	if cap:
		k.box(Vector3(0.37, 0.035, 0.25), _a(DARK), MeshKit.T(Vector3(0, 0.935 + o, 0)))                              # حزام
		_loft(k, [[y + 0.04, 0.108, 0.118, -0.005], [y + 0.12, 0.112, 0.122, -0.005], [y + 0.14, 0.06, 0.07, -0.01], [y + 0.145, 0.0, 0.0, -0.01]], 8, _a(H_CLOTH, 0.62))
		k.box(Vector3(0.15, 0.015, 0.1), _a(H_CLOTH, 0.5), MeshKit.T(Vector3(0, y + 0.05, 0.15), Vector3(0.2, 0, 0)))
	elif hair:
		k.sphere_part(0.108, 8, 3, 0.0, TAU, 0.0, PI * 0.46, _a(H_DARK), MeshKit.T(Vector3(0, y + 0.02, -0.004), Vector3(-0.25, 0, 0), Vector3(0.98, 1.2, 1.06)))
	if sit:
		_arm(k, Vector3(0.2, 1.36 + o, 0), Vector3(0.27, 1.08 + o, 0.05), Vector3(0.14, 1.04 + o, 0.32), 0.35, c)
		_arm(k, Vector3(-0.2, 1.36 + o, 0), Vector3(-0.27, 1.08 + o, 0.05), Vector3(-0.12, 1.04 + o, 0.34), 0.35, c)
	else:
		_arm(k, Vector3(0.2, 1.36, 0), Vector3(0.255, 1.09, -0.02), Vector3(0.24, 0.86, 0.07), 0.3, c)
		_arm(k, Vector3(-0.2, 1.36, 0), Vector3(-0.255, 1.09, -0.02), Vector3(-0.24, 0.86, 0.07), 0.3, c)

## طفل طولو حوالي 1.25 م: نفس الجسم مصغّر، وراسو أكبر شوية
static func _child(k: MeshKit, girl: bool, sit: bool) -> void:
	var from := k.verts.size()
	if girl:
		var c := _a(CLOTH)
		var o := -0.6 if sit else 0.0
		if sit: _loft(k, [[0.0, 0.36, 0.32, 0.12], [0.13, 0.37, 0.33, 0.12], [0.24, 0.28, 0.24, 0.07], [0.34, 0.185, 0.145, 0.0], [0.46, 0.175, 0.13, 0.0]], 9, c, 0.07)
		else:
			for s: float in [1.0, -1.0]:
				_limb(k, Vector3(s * 0.085, 0.62, 0), Vector3(s * 0.09, 0.07, 0), 0.05, 0.042, _a(WHITE))
				k.box(Vector3(0.085, 0.07, 0.23), _a(DARK), MeshKit.T(Vector3(s * 0.09, 0.035, 0.04)))
			_loft(k, [[0.32, 0.25, 0.22, 0.0], [0.6, 0.22, 0.185, 0.0], [0.92, 0.175, 0.135, 0.0], [1.06, 0.175, 0.13, 0.0]], 9, c, 0.09)
		_loft(k, [[1.05 + o, 0.175, 0.13, 0.0], [1.3 + o, 0.195, 0.13, 0.0], [1.4 + o, 0.15, 0.105, 0.0], [1.46 + o, 0.07, 0.07, 0.0]], 8, c)
		_loft(k, [[1.24 + o, 0.2, 0.15, 0.0], [1.36 + o, 0.19, 0.14, -0.01], [1.46 + o, 0.12, 0.115, -0.025]], 8, _a(WHITE))
		if sit:
			_arm(k, Vector3(0.19, 1.34 + o, 0), Vector3(0.27, 0.48, 0.08), Vector3(0.16, 0.34, 0.3), 0.7, c)
			_arm(k, Vector3(-0.19, 1.34 + o, 0), Vector3(-0.27, 0.48, 0.08), Vector3(-0.16, 0.34, 0.3), 0.7, c)
		else:
			_arm(k, Vector3(0.19, 1.34, 0), Vector3(0.25, 1.07, -0.02), Vector3(0.24, 0.84, 0.07), 0.7, c)
			_arm(k, Vector3(-0.19, 1.34, 0), Vector3(-0.25, 1.07, -0.02), Vector3(-0.24, 0.84, 0.07), 0.7, c)
		var y := 1.58 + o
		_loft(k, [[y - 0.14, 0.125, 0.115, -0.03], [y - 0.04, 0.122, 0.118, -0.035], [y + 0.05, 0.12, 0.122, -0.03], [y + 0.11, 0.09, 0.1, -0.025], [y + 0.147, 0.0, 0.0, -0.03]], 8, _a(H_WHITE))
		_face(k, y - 0.015, 0.03)
	elif sit:
		var c := _a(CLOTH)
		_loft(k, [[0.0, 0.36, 0.30, 0.12], [0.1, 0.38, 0.31, 0.12], [0.2, 0.27, 0.22, 0.07], [0.3, 0.17, 0.13, 0.0]], 9, _a(PANTS), 0.05)
		_loft(k, [[0.28, 0.185, 0.135, 0.0], [0.5, 0.18, 0.13, 0.0], [0.72, 0.205, 0.13, 0.0], [0.81, 0.17, 0.105, 0.0], [0.87, 0.065, 0.065, 0.0]], 8, c)
		_limb(k, Vector3(0, 0.84, 0), Vector3(0, 0.97, 0.01), 0.052, 0.05, _a(H_SKIN))
		_face(k, 1.045, 0.012)
		k.sphere_part(0.106, 8, 3, 0.0, TAU, 0.0, PI * 0.46, _a(H_DARK), MeshKit.T(Vector3(0, 1.063, -0.004), Vector3(-0.25, 0, 0), Vector3(0.98, 1.18, 1.06)))
		_arm(k, Vector3(0.2, 0.76, 0), Vector3(0.28, 0.48, 0.08), Vector3(0.16, 0.34, 0.3), 0.3, c)
		_arm(k, Vector3(-0.2, 0.76, 0), Vector3(-0.28, 0.48, 0.08), Vector3(-0.16, 0.34, 0.3), 0.3, c)
	else: _shirt(k, false, false, false)
	var neck := (1.47 if not girl else 1.42) - (0.6 if sit else 0.0)
	for i in range(from, k.verts.size()):
		var v: Vector3 = k.verts[i]
		var part := int(k.cols[i].a * 10.0 + 0.5)
		if part % 2 == 1 and part != 7: v = Vector3(0, neck, 0) + (v - Vector3(0, neck, 0)) * 1.4
		k.verts[i] = v * 0.7
