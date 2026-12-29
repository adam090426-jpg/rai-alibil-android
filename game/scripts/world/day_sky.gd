class_name DaySky
extends Node3D
## السما والشمس والقمر ولون الجو حسب WorldClock. ضوء واحد بس (شمس، ولا قمر، ولا ضوء نجوم):
## بنبدّل المصدر لما قوتو تبقى صفر. كل الألوان من جدول واحد حسب ارتفاع الشمس بالدرجات.
## main.apply_graphics بيشغّل الظل حسب المستوى ويناديني، وأنا بس البكتب الطاقة والألوان والغبار.

const EVERY := 0.25                     # تحديث 4 مرات في الثانية
const STEP_STILL := 0.0045              # الضوء بيلف بخطوات (راديان) عشان طرف الظل ما يرجف
const STEP_MOVING := 0.0015             # والكاميرا ماشية ما في زول بيلاحظ
const SUN_E := 1.2
const AMB_E := 0.95
# من غير ظل، Godot بيجمع ضوء الشمس بطريقة تانية فالصورة بتطلع أغمق: بنعوّضها
const SUN_E_NO_SHADOW := 2.1
const AMB_E_NO_SHADOW := 1.15
const STAR_DIR := Vector3(0.45, 0.80, 0.40)

enum {EL, SUN, SUN_K, AMB, AMB_K, TOP, HOR, GLOW, GLOW_K, CLIT, CDARK}
## ارتفاع الشمس°، لون الضوء، قوتو، المحيط، قوتو، فوق، الأفق=الغبار، الشفق، قوتو، سحاب منوّر، سحاب ضل
static var NIGHT := [-15.0, Color("9db8f0"), 0.0, Color("8c9cc4"), 0.80, Color("22305e"), Color("56688f"), Color("000000"), 0.0, Color("5c6c94"), Color("303c60")]
static var DAY := [
	[27.0, Color("fff0da"), 1.0, Color("c2b4a9"), 1.0, Color("74addf"), Color("eee8db"), Color("ffc080"), 0.0, Color(1.05, 1.03, 0.99), Color("cccfd6")],
	[38.0, Color("fff0da"), 1.0, Color("c2b4a9"), 1.0, Color("74addf"), Color("eee8db"), Color("ffc080"), 0.0, Color(1.05, 1.03, 0.99), Color("cccfd6")],
	[65.0, Color("fff8ec"), 1.0, Color("c4bcb2"), 1.05, Color("64a6e0"), Color("eeebe2"), Color("ffc080"), 0.0, Color(1.06, 1.05, 1.03), Color("ccd1db")],
]
static var DUSK: Array = [NIGHT,
	[-8.0, Color("9db8f0"), 0.0, Color("8c90b4"), 0.80, Color("2e3e70"), Color("6e6888"), Color("e07850"), 0.40, Color("8a6c84"), Color("444668")],
	[-3.0, Color("ff9a60"), 0.0, Color("a094a4"), 1.30, Color("4c6ca4"), Color("b09086"), Color("ff8850"), 0.70, Color("f09c80"), Color("7a7490")],
	[1.5, Color("ff9a60"), 0.35, Color("b4a4a2"), 1.32, Color("5a86bc"), Color("cca898"), Color("ff9450"), 0.65, Color("ffbe98"), Color("a08c98")],
	[7.0, Color("ffb880"), 1.0, Color("c0aea4"), 1.0, Color("5c98cc"), Color("e2c4a4"), Color("ffa860"), 0.36, Color("ffdcb8"), Color("b8a8a8")],
	[15.0, Color("ffd8ac"), 1.05, Color("c2b0a2"), 0.98, Color("6ba6d8"), Color("e8d8bc"), Color("ffc080"), 0.10, Color("fff2e0"), Color("c6c0c2")],
	DAY[0], DAY[1], DAY[2]]
static var DAWN: Array = [NIGHT,
	[-8.0, Color("9db8f0"), 0.0, Color("8896bc"), 0.80, Color("304478"), Color("6c7496"), Color("d0808a"), 0.32, Color("807a98"), Color("444e74")],
	[-3.0, Color("ffb088"), 0.0, Color("969cb4"), 1.30, Color("5078b0"), Color("aa9caa"), Color("ff9c80"), 0.55, Color("f4b0a0"), Color("7c80a0")],
	[1.5, Color("ffb488"), 0.35, Color("aca4a4"), 1.32, Color("6092c4"), Color("d0b8ac"), Color("ffac78"), 0.50, Color("ffd0b4"), Color("a4a0b0")],
	[7.0, Color("ffd0a4"), 1.0, Color("bab0a8"), 1.0, Color("60a0d4"), Color("e0cebc"), Color("ffbc80"), 0.24, Color("ffe8d2"), Color("bcb8c0")],
	[15.0, Color("ffe6c8"), 1.05, Color("c0b2a8"), 0.98, Color("6caadc"), Color("e8dccc"), Color("ffd0a0"), 0.06, Color("fff6ea"), Color("c8c8ce")],
	DAY[0], DAY[1], DAY[2]]

## لون الضوء على الحاجات الما بيمسّها الضوء (غبار الموتر مثلاً): أبيض بالنهار، أزرق غامق بالليل
static var air := Vector3.ONE

var main: Node
var env: Environment
var sun: DirectionalLight3D
var sky: ShaderMaterial
var _t := 0.0
var _dir := Vector3.ZERO
var _src := -1
var _cam_was := Transform3D.IDENTITY

## من main وقت تجهيز المشهد، قبل العالم يتبني (شاشة العنوان ذاتها بتاخد لون الساعة)
func attach(e: Environment, s: DirectionalLight3D) -> void:
	env = e; sun = s
	sky = e.sky.sky_material as ShaderMaterial

func setup(m: Node) -> void:
	main = m
	apply()

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = EVERY
	apply()

static func row_at(el: float, dawn: bool) -> Array:
	var tab: Array = DAWN if dawn else DUSK
	if el <= tab[0][EL]: return tab[0]
	for i in range(1, tab.size()):
		var b: Array = tab[i]
		if el > b[EL]: continue
		var a: Array = tab[i - 1]
		var k: float = (el - a[EL]) / (b[EL] - a[EL])
		var out := []
		for j in a.size(): out.append(lerp(a[j], b[j], k))
		return out
	return tab[tab.size() - 1]

static func _lin(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)

static func _lum(c: Color) -> float: return c.r * 0.3 + c.g * 0.59 + c.b * 0.11

## يميّل اللون ناحية tint بنفس سطوعو (× k)
static func _tint(c: Color, tint: Color, k: float, amount: float) -> Color:
	var l := _lum(c) / _lum(tint) * k
	return c.lerp(Color(tint.r * l, tint.g * l, tint.b * l), amount)

func apply() -> void:
	if env == null: return
	var W := WorldClock
	var el := rad_to_deg(asin(clampf(W.sun_dir.y, -1.0, 1.0)))
	var r := row_at(el, W.hour < 12.0)
	var shadows := sun.shadow_enabled
	var clouds: float = W.clouds
	var dust: float = W.dust
	var night := 1.0 - smoothstep(-10.0, -1.0, el)
	var wetness := clampf((W.green - 0.42) / 0.58, 0.0, 1.0)        # الخريف: هوا مغسول وسحاب أكتر

	# ---- الضوء: مصدر واحد، والتبديل عند الصفر
	var full := 0.5 - 0.5 * cos(W.moon_phase * TAU)                 # 0 محاق … 1 بدر
	var e_sun: float = r[SUN_K] * smoothstep(0.0, 5.0, el)
	var dark := 1.0 - smoothstep(-7.0, -2.0, el)
	var e_moon := dark * smoothstep(0.10, 0.35, W.moon_dir.y) * lerpf(0.55, 1.0, full)
	var e_star := dark * smoothstep(0.10, -0.10, W.moon_dir.y) * 0.55
	var e_night := maxf(e_moon, e_star)
	var src := 0
	var e := e_sun
	var c: Color = r[SUN]
	var want: Vector3 = W.sun_dir
	if dark > 0.0:
		c = Color("b8c8ec")
		if e_moon >= e_star: src = 1; e = e_moon; want = W.moon_dir
		else: src = 2; e = e_star; want = STAR_DIR
		e *= MOON_E if shadows else MOON_E_NO_SHADOW
	else:
		e *= SUN_E if shadows else SUN_E_NO_SHADOW
		e *= lerpf(1.0, 0.80 if shadows else 0.90, smoothstep(0.53, 0.95, W.sun_dir.y))      # الشمس العالية ما تحرق الأرض الفاتحة
	e *= (1.0 - lerpf(0.88, 0.45, night) * clouds) * (1.0 - 0.6 * dust)
	c = _tint(c, Color("e0b88c"), 0.95, dust * 0.5 * (1.0 - night))
	want.y = maxf(want.y, 0.42 if src > 0 else 0.11)                # ضوء واطي شديد = ظلال ما بتنتهي
	_aim(want.normalized(), src)
	# ما تقفل الضوء (visible): قفلو بيجهّز كل الشادرات من جديد، وكان بيوقّف أول مغرب 6 ثواني
	var glow := lerpf(1.0, BRIGHT, night) if GraphicsSettings.bright_night else 1.0      # «ليل منوّر» من الإعدادات: الأرض والناس بيبانوا، والسما زي ما هي
	e *= glow
	sun.light_energy = e
	sun.light_color = c
	sky.set_shader_parameter("light_dir", _dir)
	sky.set_shader_parameter("light_col", _lin(c) * e)
	sun.shadow_opacity = lerpf(0.78, 0.62, night) * (1.0 - 0.75 * maxf(clouds, dust))

	# ---- المحيط
	var amb: Color = r[AMB]
	amb = _tint(amb, Color("aab4c4"), 1.0, clouds * 0.7)
	amb = _tint(amb, Color("c4ac94"), 1.0, dust * 0.7 * (1.0 - night * 0.6))
	var ae: float = r[AMB_K] * (1.0 + 0.12 * clouds + W.wet * lerpf(0.50, 0.80, night)) * (1.0 - 0.12 * dust)      # الأرض المبلولة بتغمق براها: بنرفع المحيط
	if shadows: ae *= 1.0 + 0.30 * night
	ae *= lerpf(1.0, lerpf(0.85, 1.0, full * smoothstep(-0.05, 0.3, W.moon_dir.y)), night)
	# القمر نازل أو بنبدّل المصدر: المحيط بيعوّض، عشان الأرض ما تضلّم فجأة
	ae *= 1.0 + 0.75 * dark * (1.0 - clampf(e_night / 0.55, 0.0, 1.0))
	ae *= glow
	env.ambient_light_color = amb
	env.ambient_light_energy = ae * (AMB_E if shadows else AMB_E_NO_SHADOW)
	env.fog_sun_scatter = lerpf(0.25, 0.012, night)                  # بالليل كان بيعمل شريط منوّر تحت القمر. ما تخليهو صفر: الصفر بيجهّز كل الشادرات من جديد
	env.adjustment_saturation = lerpf(1.06, 0.78, night)

	# ---- السما والغبار (لون الأفق = لون الغبار دايماً)
	var top: Color = r[TOP]
	var hor: Color = r[HOR]
	hor = hor.lerp(Color(hor.r * 0.93, hor.g * 0.99, hor.b * 1.10), wetness * (1.0 - night))
	top = _tint(top, Color("8e99a8"), lerpf(1.05, 1.5, night), clouds * 0.9)
	hor = _tint(hor, Color("98a2ae"), lerpf(0.78, 1.15, night), clouds * 0.9)
	var brown := Color("b09674")
	top = top.lerp(_tint(hor, brown, 0.92, 1.0), dust * 0.88)
	hor = _tint(hor, brown, 0.82, dust * 0.9)
	var hl := _lin(hor)
	env.fog_light_color = Color(hl.x, hl.y, hl.z)                   # هنا Godot بياخد اللون خطي زي ما هو، ما بيحوّلو
	var fe := Quality.fog_end()
	env.fog_depth_end = minf(fe, lerpf(fe, 95.0, dust)) * (1.0 - 0.35 * W.rain)
	env.fog_depth_begin = lerpf(40.0, 6.0, maxf(dust, W.rain * 0.7))
	var clear := (1.0 - clouds * 0.95) * (1.0 - dust * 0.9)
	var gl: Vector3 = _lin(r[GLOW]) * float(r[GLOW_K]) * clear
	var lit := _lin(_tint(r[CLIT], Color("a8b0bc"), lerpf(0.72, 0.95, night), clouds))
	var shade := _lin(_tint(r[CDARK], Color("7c8696"), lerpf(0.72, 1.35, night), clouds))
	sky.set_shader_parameter("top", _lin(top))
	sky.set_shader_parameter("horizon", hl)
	sky.set_shader_parameter("glow", gl)
	sky.set_shader_parameter("sun_col", _lin(r[SUN]) * (SUN_E if shadows else 1.6) * clear * smoothstep(-2.0, 1.0, el) * lerpf(0.55, 1.0, smoothstep(2.0, 20.0, el)))
	sky.set_shader_parameter("sun_dir", W.sun_dir)
	sky.set_shader_parameter("moon_dir", W.moon_dir)
	sky.set_shader_parameter("moon_col", Vector3(1.0, 0.97, 0.88) * lerpf(0.10, 1.0, night) * (1.0 - dust * 0.8))
	sky.set_shader_parameter("cloud_lit", lit * (1.0 if night > 0.5 else 1.12))
	sky.set_shader_parameter("cloud_dark", shade)
	sky.set_shader_parameter("cloud_sun", Vector3(0.25, 0.2, 0.12) * clear * smoothstep(-6.0, 4.0, el))
	sky.set_shader_parameter("cloud_cover", lerpf(lerpf(0.58, 0.52, wetness), 1.1, dust))
	sky.set_shader_parameter("overcast", clouds)
	sky.set_shader_parameter("stars", night * night * clear * lerpf(1.0, 0.65, full))
	air = (hl / 0.81).max(Vector3(0.30, 0.30, 0.33)).lerp(Vector3.ONE, W.daylight * (1.0 - 0.4 * clouds))

const BRIGHT := 2.8
const MOON_E := 0.20
const MOON_E_NO_SHADOW := 0.62

## بيلف الضوء بخطوات صغيرة. up ثابت ناحية الشمال: الشمس ما بتقرب منو أبداً، فما في مشكلة وهي فوق الراس
func _aim(d: Vector3, src: int) -> void:
	var moving := false
	if main and main.cam:
		var t: Transform3D = main.cam.transform
		moving = t.origin.distance_squared_to(_cam_was.origin) > 0.04 or t.basis.z.dot(_cam_was.basis.z) < 0.9995
		_cam_was = t
	if src == _src and _dir.angle_to(d) < (STEP_MOVING if moving else STEP_STILL): return
	_src = src; _dir = d
	sun.basis = Basis.looking_at(-d, Vector3.FORWARD)
