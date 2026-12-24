class_name FoliageAtlas
extends RefCounted
## صورة الأوراق (512×512) بأربعة أرباع — بتتعمل بالكود، وبتتحفظ في assets/textures/foliage_atlas.png:
##   فوق-شمال: أوراق السنط/الهشاب الصغيرة   فوق-يمين: أوراق عريضة (نيم، هجليج، تبلدي، شجيرات)
##   تحت-شمال: حشيش ناشف                  تحت-يمين: سعفة دوم
## الأحمر = درجة النور (الشادر بيضربه في لون الشجرة)، الألفا = شكل الورقة.
## مكان «أصل يدوي»: ممكن ترسم صورة أحلى بنفس الترتيب وتحطها مكان الـ PNG.
##   إعادة التوليد:  godot --headless --path game --script res://scripts/core/gen_foliage_atlas_tool.gd

const N := 512
const H := 256
const RECTS := {
	"acacia": Rect2(0, 0, 0.5, 0.5), "broad": Rect2(0.5, 0, 0.5, 0.5),
	"grass": Rect2(0, 0.5, 0.5, 0.5), "frond": Rect2(0.5, 0.5, 0.5, 0.5),
}

static var img: Image
static var rng := RandomNumberGenerator.new()

static func _put(x: int, y: int, v: float, a: float) -> void:
	if x < 0 or y < 0 or x >= N or y >= N: return
	var c := img.get_pixel(x, y)
	if a >= c.a: img.set_pixel(x, y, Color(v, v, v, a))

## ورقة بيضاوية
static func _leaf(cx: float, cy: float, ra: float, rb: float, ang: float, v: float, clip: Rect2i) -> void:
	var ca := cos(ang); var sa := sin(ang)
	var R := int(ceil(maxf(ra, rb))) + 1
	for y in range(int(cy) - R, int(cy) + R + 1):
		for x in range(int(cx) - R, int(cx) + R + 1):
			if not clip.has_point(Vector2i(x, y)): continue
			var dx := x - cx; var dy := y - cy
			var u := (dx * ca + dy * sa) / ra
			var w := (-dx * sa + dy * ca) / rb
			var q := u * u + w * w
			if q <= 1.0: _put(x, y, v * (0.85 + 0.15 * (1.0 - q)), 1.0)

## خط مسحوب (ساق/عرق/عود حشيش)
static func _stroke(a: Vector2, b: Vector2, w0: float, w1: float, v0: float, v1: float, clip: Rect2i) -> void:
	var n := int(a.distance_to(b)) + 1
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t)
		var w := lerpf(w0, w1, t)
		var v := lerpf(v0, v1, t)
		var r := int(ceil(w))
		for y in range(int(p.y) - r, int(p.y) + r + 1):
			for x in range(int(p.x) - r, int(p.x) + r + 1):
				if clip.has_point(Vector2i(x, y)) and Vector2(x, y).distance_to(p) <= w: _put(x, y, v, 1.0)

static func generate() -> Image:
	img = Image.create(N, N, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.55, 0.55, 0.55, 0.0))   # لون الشفاف قريب من الأوراق عشان الحواف ما تسود في الـ mipmaps
	rng.seed = 77
	_acacia(Rect2i(0, 0, H, H))
	_broad(Rect2i(H, 0, H, H))
	_grass(Rect2i(0, H, H, H))
	_frond(Rect2i(H, H, H, H))
	img.generate_mipmaps()
	return img

## سنط: أغصان رفيعة وعليها وريقات صغيرة كتيرة (شكل مظلة من فوق)
static func _acacia(c: Rect2i) -> void:
	var o := Vector2(c.position) + Vector2(H, H) / 2
	for k in 150:
		var a := rng.randf() * TAU
		var r0 := sqrt(rng.randf()) * 92.0
		var p := o + Vector2(cos(a), sin(a)) * r0
		var L := rng.randf_range(22, 50)
		var b := a + rng.randf_range(-1.2, 1.2)
		var dir := Vector2(cos(b), sin(b))
		var q := p + dir * L
		if q.distance_to(o) > 118: q = o + (q - o).normalized() * 118
		_stroke(p, q, 1.2, 0.6, 0.35, 0.45, c)
		var steps := int(p.distance_to(q) / 4.0)
		var nrm := Vector2(-dir.y, dir.x)
		for s in steps:
			var t := float(s) / maxf(1, steps)
			var m := p.lerp(q, t)
			for side in [-1.0, 1.0]:
				var lp: Vector2 = m + nrm * side * rng.randf_range(3, 6)
				_leaf(lp.x, lp.y, rng.randf_range(2.6, 4.0), rng.randf_range(1.2, 1.8), atan2(nrm.y, nrm.x) + rng.randf_range(-0.4, 0.4), rng.randf_range(0.55, 1.0), c)

## غصون نيم/مانجو: عيدان طالعة من النص لبرّه وعلى الجنبين وريقات طويلة، والحافة مكسّرة (ما دايرة)
static func _broad(c: Rect2i) -> void:
	var o := Vector2(c.position) + Vector2(H, H) / 2
	var twigs := 34
	for k in twigs:
		var inner := k >= 22                                       # أول 22 للحافة، والباقي بيملا النص
		var a := (TAU * k / 22.0 if not inner else rng.randf() * TAU) + rng.randf_range(-0.12, 0.12)
		var reach := rng.randf_range(84, 122) if not inner else rng.randf_range(38, 80)
		var p := o + Vector2(cos(a), sin(a)) * rng.randf_range(2, 26)
		var bend := rng.randf_range(-0.45, 0.45)
		var dir := Vector2(cos(a), sin(a))
		var q := p
		var n := int(reach / 7.5)
		for s in n:
			var t := float(s) / n
			dir = dir.rotated(bend / n)
			var nx := q + dir * 7.5
			_stroke(q, nx, 1.5 * (1.0 - t) + 0.6, 1.2 * (1.0 - t) + 0.5, 0.4, 0.45, c)
			var len := lerpf(13.0, 8.0, t) * rng.randf_range(0.85, 1.15)
			for side: float in [-1.0, 1.0]:
				var la := dir.angle() + side * rng.randf_range(0.65, 1.0)
				var lp := nx + Vector2(cos(la), sin(la)) * len * 0.95
				if lp.distance_to(o) < 124.0 - len: _leaf(lp.x, lp.y, len, len * 0.3, la, rng.randf_range(0.5, 0.78) + 0.25 * t, c)
			q = nx
		if q.distance_to(o) < 114.0: _leaf(q.x + dir.x * 6.0, q.y + dir.y * 6.0, 9.0, 3.0, dir.angle(), 1.0, c)

## حزمة حشيش: الأعواد طالعة من قاعدة ضيقة ومنحنية لبرّه، والطرفانية أقصر (ما صف مستقيم زي السور)
static func _grass(c: Rect2i) -> void:
	var x0 := float(c.position.x)
	var yb := float(c.position.y + H - 2)
	for k in 78:
		var u := rng.randf_range(-1.0, 1.0)
		u = signf(u) * pow(absf(u), 1.3)                       # أكترها في النص
		var bx := x0 + H * 0.5 + u * 46.0
		var h := rng.randf_range(120, 242) * (1.0 - 0.5 * absf(u))
		var lean := u * rng.randf_range(35, 78) + rng.randf_range(-16, 16)
		var a := Vector2(bx, yb)
		var ctrl := Vector2(bx + lean * 0.25, yb - h * 0.7)
		var top := Vector2(clampf(bx + lean, x0 + 6, x0 + H - 6), yb - h)
		var last := a
		for s in range(1, 9):
			var t := s / 8.0
			var q := a.lerp(ctrl, t).lerp(ctrl.lerp(top, t), t)
			_stroke(last, q, lerpf(2.7, 0.7, (s - 1) / 8.0), lerpf(2.7, 0.7, t), lerpf(0.32, 1.0, (s - 1) / 8.0), lerpf(0.32, 1.0, t), c)
			last = q
		if rng.randf() < 0.3:                                 # سبلة
			for s in 6: _leaf(top.x + rng.randf_range(-3, 3), top.y + s * 4.0, 3.5, 1.6, PI / 2 + rng.randf_range(-0.5, 0.5), 0.95, c)

## سعفة دوم: مروحة من الوريقات الطويلة من نقطة تحت
static func _frond(c: Rect2i) -> void:
	var o := Vector2(c.position.x + H / 2.0, c.position.y + H - 6.0)
	for k in 30:
		var a := lerpf(-PI * 0.9, -PI * 0.1, float(k) / 29.0) + rng.randf_range(-0.03, 0.03)
		var L := rng.randf_range(185, 240)
		var tip := o + Vector2(cos(a), sin(a)) * L
		var mid := o + Vector2(cos(a), sin(a)) * L * 0.5 + Vector2(0, L * 0.06)
		_stroke(o, mid, 3.2, 2.4, 0.55, 0.85, c)
		_stroke(mid, tip, 2.4, 0.6, 0.85, 1.0, c)

## اتشغّل كـ سكربت: بيحفظ الـ PNG
static func save_png() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/textures"))
	var im := generate()
	im.clear_mipmaps()
	im.save_png("res://assets/textures/foliage_atlas.png")
	print("saved foliage_atlas.png")
