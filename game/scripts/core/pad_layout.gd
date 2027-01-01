class_name PadLayout
extends RefCounted
## وين بيقعد كل زرار تحت الإبهام، حسب حجم الأزرار واليد والسحب من شاشة «رتّب الأزرار» (ui/pad_editor.gd).
## المكان محسوب من ركن اليد: (لي جوه الشاشة، لي فوق) بمقاس «وسط». بيتحفظ مع GraphicsSettings.
## الجويستيك ما بيتغيّر حجمو ولا إحساسو، بس بيمشي الجهة التانية لو اللاعب بيلعب بيدو الشمال.

const SIZES := {"small": 0.85, "medium": 1.0, "large": 1.18}
const D := {"run": 108.0, "jump": 96.0, "act": 128.0, "mount": 108.0, "gas": 128.0, "brake": 112.0, "mode": 88.0, "horn": 78.0, "hand": 92.0, "fire": 128.0, "aim": 96.0, "gun": 84.0}
const D_IN := {"ride": {"run": 128.0, "act": 108.0}, "moto": {"act": 108.0}, "arm": {"act": 100.0, "mount": 96.0}}      # الأقطار المختلفة في الحالة دي
## الدواسات مستطيلة (العرض والطول). القطر الفوق هو مكان اللمس
const SLAB := {"gas": Vector2(98, 132), "brake": Vector2(120, 104)}
## الأماكن زي الرسمة المعتمدة (art/ui/design: hud.jpg و hud_ride.jpg و car.jpg). ride = فوق الجمل: الجري هو الكبير
const HOME := {
	"foot": {"run": Vector2(260, 56), "jump": Vector2(50, 48), "act": Vector2(132, 148), "mount": Vector2(54, 268), "gun": Vector2(262, 176)},
	# السلاح في يدو: «اضرب» في نص الإبهام، والجري والقفز مكانهم
	"arm": {"fire": Vector2(132, 148), "run": Vector2(260, 56), "jump": Vector2(50, 48), "gun": Vector2(262, 176), "aim": Vector2(54, 262), "act": Vector2(172, 290), "mount": Vector2(290, 288)},
	"ride": {"run": Vector2(132, 128), "act": Vector2(260, 56), "mount": Vector2(54, 268)},
	"moto": {"gas": Vector2(64, 66), "brake": Vector2(202, 54), "hand": Vector2(184, 182), "mount": Vector2(54, 218), "horn": Vector2(314, 42), "mode": Vector2(316, 158), "act": Vector2(172, 300)},
}
const GAP := 10.0                        # أقل مسافة بين زرارين
const LIFT := 14.0                       # الصفر بتاع «فوق»: شوية فوق الهامش الآمن
const TOP_R := 240.0                     # الخريطة والساعة فوق يمين
const TOP_L := 150.0                     # الركن وسطر المشوار فوق شمال
const SIDE := 0.58                       # الباقي حق الجويستيك

static var size := "medium"
static var left := false
static var has_gun := false              # من غير سلاح زرارو ما بياخد مكان
static var moved := {}                   # "foot/run" ← مكانو

static func k() -> float: return SIZES[size]
static func reset() -> void: size = "medium"; left = false; moved = {}

## من ملف اللاعب: أي حاجة غريبة بتتشال
static func read(sz: Variant, lf: Variant, mv: Variant) -> void:
	reset()
	if sz is String and SIZES.has(sz): size = sz
	if lf is bool: left = lf
	if mv is Dictionary:
		for m: String in HOME: for n: String in HOME[m]:
			var v: Variant = mv.get(m + "/" + n)
			if v is Vector2 and v.is_finite(): moved[m + "/" + n] = v

static func names(mode: String) -> Array:
	return HOME[mode].keys().filter(func(n: String) -> bool: return (n != "gas" or GraphicsSettings.moto_ctl != "stick") and (n != "gun" or mode != "foot" or has_gun))

static func dia(mode: String, n: String) -> float: return D_IN.get(mode, {}).get(n, D[n])

static func want(mode: String, n: String) -> Vector2:
	# من غير زرار بنزين، الفرامل بتاخد مكانو تحت الإبهام
	if n == "brake" and GraphicsSettings.moto_ctl == "stick" and not moved.has("moto/brake"): return Vector2(60, 60)
	return moved.get(_mine(mode, n), HOME[mode][n])

## الزرار السحبو اللاعب وهو على رجليه بيقعد في نفس مكانو فوق الجمل
static func _mine(mode: String, n: String) -> String:
	if mode == "arm" and n in ["act", "mount"]: return "arm/" + n
	return "foot/" + n if mode in ["ride", "arm"] and HOME["foot"].has(n) and not moved.has(mode + "/" + n) else mode + "/" + n

## الأسهم والدركسون في إيد التوجيه: [مركز الشمال، مركز اليمين، القطر]
static func steering(vs: Vector2, sx: float, sy: float) -> Array:
	var d := minf(150.0 * k(), (vs.x * 0.42 - sx - 14.0) / 2.0)
	var x := sx + d * 0.5
	var y := vs.y - sy - LIFT - d * 0.5 - 16.0
	var a := Vector2(x, y)
	var b := Vector2(x + d + 14.0, y)
	return [Vector2(vs.x - b.x, y), Vector2(vs.x - a.x, y), d] if left else [a, b, d]

## المساحة المسموحة لمركز زرار نص قطرو r
static func area(vs: Vector2, sx: float, sy: float, r: float) -> Rect2:
	var a := Vector2(r, r - LIFT)
	var b := Vector2(vs.x * SIDE - sx - 6.0 - r, vs.y - 2.0 * sy - LIFT - (TOP_L if left else TOP_R) - r)
	return Rect2(a, (b - a).max(Vector2.ZERO))

static func to_screen(p: Vector2, vs: Vector2, sx: float, sy: float) -> Vector2:
	return Vector2(sx + p.x if left else vs.x - sx - p.x, vs.y - sy - LIFT - p.y)
static func from_screen(q: Vector2, vs: Vector2, sx: float, sy: float) -> Vector2:
	return Vector2(q.x - sx if left else vs.x - sx - q.x, vs.y - sy - LIFT - q.y)

## اسم ← [المركز في الشاشة، القطر]. مهما كان الحجم والشاشة: جوه المساحة، وما في زرار فوق زرار. last = دا بيشيل نفسو من الباقين
static func place(mode: String, vs: Vector2, sx: float, sy: float, last := "") -> Dictionary:
	var order := names(mode)
	order.sort_custom(func(a: String, b: String) -> bool: return _rank(mode, a, last) < _rank(mode, b, last))
	var put := {}
	for f: float in [1.0, 0.9, 0.8, 0.7]:                # شاشة ضيقة وأزرار كبيرة: بتصغر لحدي ما كلها تدخل
		put = {}
		var all := true
		for n: String in order:
			var r: float = dia(mode, n) * k() * f * 0.5
			put[n] = [_free(want(mode, n) * k() * f, r, area(vs, sx, sy, r), put, n), r]
			var other := put.duplicate(); other.erase(n)
			all = all and _ok(put[n][0], r - 0.5, other, n)
		if all: break
	var out := {}
	for n: String in put: out[n] = [to_screen(put[n][0], vs, sx, sy), put[n][1] * 2.0]
	return out

static func _rank(mode: String, n: String, last: String) -> int:
	return (200 if n == last else (0 if moved.has(_mine(mode, n)) else 100)) + HOME[mode].keys().find(n)

static func _free(p: Vector2, r: float, a: Rect2, put: Dictionary, n: String) -> Vector2:
	var at := p.clamp(a.position, a.end)
	if _ok(at, r, put, n): return at
	for ring in range(1, 90):
		for i in 32:
			var q := at + Vector2.from_angle(i * TAU / 32.0) * ring * 8.0
			if q == q.clamp(a.position, a.end) and _ok(q, r, put, n): return q
	return at

static func _ok(p: Vector2, r: float, put: Dictionary, n: String) -> bool:
	for m: String in put:
		if p.distance_to(put[m][0]) < r + float(put[m][1]) + GAP: return false
		if (SLAB.has(n) or SLAB.has(m)) and apart(n, p, r, m, put[m][0], put[m][1]) < GAP * 0.6: return false      # ركن الدواسة طالع من دايرتها
	return true

## الفاضي بين شكلين مرسومين: دايرة أو دواسة. r = نص قطر اللمس
static func apart(n: String, p: Vector2, r: float, m: String, q: Vector2, r2: float) -> float:
	var a := _core(n, r); var b := _core(m, r2)
	return ((p - q).abs() - a[0] - b[0]).max(Vector2.ZERO).length() - a[1] - b[1]
static func _core(n: String, r: float) -> Array:
	if not SLAB.has(n): return [Vector2.ZERO, r]
	var s: float = r / D[n]
	return [SLAB[n] * s - Vector2(32, 32) * s, 32.0 * s]

## بعد السحب: q مكان المركز في الشاشة
static func drop(mode: String, n: String, q: Vector2, vs: Vector2, sx: float, sy: float) -> void:
	moved[mode + "/" + n] = from_screen(q, vs, sx, sy) / k()
	moved[mode + "/" + n] = from_screen(place(mode, vs, sx, sy, n)[n][0], vs, sx, sy) / k()
