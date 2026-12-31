class_name UiKit
extends RefCounted
## هوية كردفان: الألوان والخط والزراير واللوحات والحدود والزخرفة. أي شاشة جديدة تستعمل ده بس.
## القاعدة: ألوان مليانة (ما في شفافية ولا قزاز)، وحد دهبي، وكلام فاتح على كحلي أو حبر على دهبي.
## المعنى: دهبي = المهم، كحلي = العادي، أخضر = امشي ودخل، طوبي = قفل ومسح وطالع، بني = العصاية والنزول.

# الكلام والأيقونات
const GOLD := Color("f4cc72")       # العناوين والأرقام
const SAND := Color("fff3d6")       # الكلام العادي
const DUST := Color("e9c77b")       # السطر التاني
const INK := Color("2a160b")        # فوق الدهبي
const GREEN := Color("b4cc6a")
const WARN := Color("ffb48a")
const MUTE := Color("c9c3b2")       # المقفول
# الأرضيات
const NAVY := Color("0e1d36")       # اللوحات
const CARD := Color("172b4b")       # الكروت والزراير
const DARK := Color("0a1322")       # الشرايط والزراير المدوّرة
const PAGE := Color("3a2314")       # ورا الصفحات الكاملة
const DEEP := Color("24150b")       # الحد البرّاني
const BROWN := Color("4a2e1b")
const PICKED := Color("6b452a")     # الكرت المختار
const FILL := Color("d9a441")       # الدهبي المليان وحد اللوحات
const LINE := Color("9c7730")       # حد الكروت
const RIM := Color("e6c783")        # إطار الزراير المدوّرة
const CLAY := Color("a2441f")
const LEAF := Color("567028")
const RED := Color("c93a2b")        # ناقص شديد
const OFF := Color("3a4152")

## نوع الزرار ← [اللون، الحد، الحرف التحت، الكلام، فوقو الماوس، مضغوط]. الما عندو حرف بيكون كرت
const KINDS := {
	"": [CARD, FILL, DARK, SAND, Color("20395f"), Color("2e4a78")],
	"gold": [FILL, GOLD, Color("7a5218"), INK, Color("e6b555"), Color("c08e30")],
	"go": [LEAF, FILL, Color("3c5020"), SAND, Color("647f31"), Color("47601f")],
	"stop": [CLAY, FILL, Color("7c3014"), SAND, Color("b65026"), Color("8a3919")],
	"brown": [BROWN, FILL, DEEP, SAND, Color("5c3a23"), PAGE],
	"card": [CARD, LINE, Color.TRANSPARENT, SAND, Color("20395f"), Color("2e4a78")],
	"picked": [PICKED, GOLD, Color.TRANSPARENT, SAND, Color("7a5033"), Color("5a3822")],
}

const LEAN := 0.158                 # ميلان زراير القائمة (9 درجات)

static var _fonts := {}
static var _tight := {}
static var _boxes := {}
static var _line: StyleBoxFlat
static var _pat: Texture2D

## خط اللعبة بتقل حقيقي (400 رفيع … 900 تقيل). لازم رقم الوسم: كلمة "wght" براها ما بتعمل شي
static func font(w := 600) -> Font:
	if not _fonts.has(w):
		var v: FontVariation = WorldBuilder.ui_font().duplicate()
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
		_fonts[w] = v
	return _fonts[w]

## نفس الخط بسطر أقصر: سطر الخط العربي طولو ضعف الحرف، وكان بيكبّر الزرار الرفيع غصباً عنو. cut = البكسل المقصوص من السطر
static func tight_font(w: int, cut: int) -> Font:
	var k := w * 1000 + cut
	if not _tight.has(k):
		var v: FontVariation = font(w).duplicate()
		v.spacing_top = -(cut / 2); v.spacing_bottom = -(cut - cut / 2)
		_tight[k] = v
	return _tight[k]

static func box(bg: Color, border := Color.TRANSPARENT, r := 16, bw := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(r)
	if border.a > 0.0: s.border_color = border; s.set_border_width_all(bw)
	s.content_margin_left = 12; s.content_margin_right = 12
	return s

## لوحة كبيرة، وكرت جوه اللوحة، وشريط صغير فوق الدنيا
static func panel(r := 16) -> StyleBoxFlat:
	var s := box(NAVY, FILL, r)
	s.shadow_color = DEEP; s.shadow_size = 3
	return s
static func card(on := false) -> StyleBoxFlat: return box(PICKED, GOLD, 12, 3) if on else box(CARD, LINE, 12)
static func strip(r := 9, border := FILL) -> StyleBoxFlat:
	var s := box(DARK, border, r)
	s.shadow_color = DEEP; s.shadow_size = 2
	return s

## اللوحة بحدودها كلها: خط رفيع جوه الحد، ومعيّنات في الأركان
static func dress(c: Control) -> void:
	c.add_theme_stylebox_override("panel", panel())
	c.draw.connect(func() -> void: frame(c, Rect2(Vector2.ZERO, c.size)))
static func frame(c: CanvasItem, r: Rect2) -> void:
	if _line == null: _line = box(Color.TRANSPARENT, Color("8e6a2c"), 10, 1); _line.draw_center = false
	c.draw_style_box(_line, r.grow(-6.0))
	for e: Array in [[27.0, DEEP], [21.0, CLAY], [13.0, FILL]]:
		for p: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]: RoundBtn.icon(c, "dia", p, e[0], e[1])

## أرضية صفحة كاملة
static func page(c: CanvasItem, s: Vector2, strips := true) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, s), PAGE)
	if strips: pattern(c, Vector2.ZERO, s.x); pattern(c, Vector2(0, s.y - 14.0), s.x)

static func style(b: Button, primary: bool, kind := "") -> void:
	b.set_meta("kind", "gold" if primary else kind)
	_wear(b)

## أيقونة جنب الكلام (يمين زي الكتابة)، d = مقاسها
static func icon(b: Button, n: String, d := 28) -> Button:
	if not b.has_meta("ic"): b.draw.connect(_draw_icon.bind(b))
	b.set_meta("ic", n); b.set_meta("icd", d)
	_wear(b)
	return b
static func _draw_icon(b: Button) -> void:
	var x := b.size.x * 0.5
	var d := float(b.get_meta("icd"))
	if b.text != "": x += (b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + _gap(b)) * 0.5
	var down := b.button_pressed or b.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
	RoundBtn.icon(b, b.get_meta("ic"), Vector2(x, b.size.y * 0.5 + (3.0 if down else 0.0)), d, MUTE if b.disabled else KINDS[b.get_meta("kind")][3])

## زرار مايل زي زراير القائمة، والكلام فيهو عديل
static func lean(b: Button) -> Button:
	b.set_meta("lean", LEAN)
	return tight(b)
## زرار رفيع بياخد المقاس المطلوب بالظبط
static func tight(b: Button) -> Button:
	b.set_meta("tight", true)
	_wear(b)
	return b
## كلام جديد لزرار فيهو أيقونة (مكانها بيتحسب من الكلام)
static func say(b: Button, t: String) -> void:
	b.text = t
	_wear(b); b.queue_redraw()
static func _gap(b: Button) -> int: return 20 if b.has_meta("lean") else 10

## زرار بسطرين: عنوان وتحتو كلام صغير، والأيقونة على اليمين. الكلام الطويل بيصغر لحدي ما يدخل
static func lines(b: Button, title: String, sub: String, ic: String, fs := 30, sfs := 17, d := 36) -> Button:
	b.set_meta("says", title)
	b.draw.connect(_draw_lines.bind(b, title, sub, ic, fs, sfs, d))
	return b
static func _draw_lines(b: Button, title: String, sub: String, ic: String, fs: int, sfs: int, d: int) -> void:
	var col: Color = MUTE if b.disabled else KINDS[b.get_meta("kind")][3]
	var y := b.size.y * 0.5 + (3.0 if b.button_pressed or b.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED] else 0.0)
	var room := b.size.x - d - _gap(b) - 36.0
	while sub != "" and sfs > 11 and font(700).get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x > room: sfs -= 1
	var tw := font(900).get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var sw := font(700).get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x if sub != "" else 0.0
	var x := (b.size.x + d + _gap(b) + maxf(tw, sw)) * 0.5            # طرف المجموعة اليمين
	RoundBtn.icon(b, ic, Vector2(x - d * 0.5, y), d, col)
	x -= d + _gap(b)
	b.draw_string(font(900), Vector2(x - tw, y + (fs * 0.34 if sub == "" else -2.0)), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	if sub != "": b.draw_string(font(700), Vector2(x - sw, y + 22.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, col)

## زرار أيقونتو فوق وكلامو تحت
static func stack(b: Button, text: String, ic: String, d := 27, fs := 17) -> Button:
	b.set_meta("says", text)
	b.draw.connect(func() -> void:
		var col: Color = MUTE if b.disabled else KINDS[b.get_meta("kind")][3]
		var y := 3.0 if b.button_pressed or b.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED] else 0.0
		RoundBtn.icon(b, ic, Vector2(b.size.x * 0.5, b.size.y * 0.33 + y), d, col)
		var n := fs
		while n > 11 and font(700).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > b.size.x - 8.0: n -= 1
		b.draw_string(font(700), Vector2(0, b.size.y - 13.0 + y), text, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, n, col))
	return b

static func _wear(b: Button) -> void:
	var kind: String = b.get_meta("kind")
	var room := int(b.get_meta("icd", 0)) + _gap(b) if b.has_meta("ic") and b.text != "" else 0
	var key := "%s/%d/%s/%s" % [kind, room, b.has_meta("lean"), b.has_meta("tight")]
	if b.get_meta("worn", "") == key: return
	b.set_meta("worn", key); b.set_meta("room", room)
	var s := plates(kind, room, b.get_meta("lean", 0.0))
	for k: Array in [["normal", 0], ["hover", 1], ["pressed", 2], ["hover_pressed", 2], ["disabled", 3]]: b.add_theme_stylebox_override(k[0], s[k[1]])
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, KINDS[kind][3])
	b.add_theme_color_override("font_disabled_color", MUTE)
	var fw := 800 if kind == "gold" else 700
	b.add_theme_font_override("font", tight_font(fw, roundi(b.get_theme_font_size("font_size") * 0.7)) if b.has_meta("tight") else font(fw))
	b.queue_redraw()

## زرار بيتلمس من غير Button (الخريطة): نفس شكل المضغوط
static func sink(b: Button, on: bool) -> void:
	b.add_theme_stylebox_override("normal", b.get_theme_stylebox("pressed") if on else plates(b.get_meta("kind"), int(b.get_meta("room")), b.get_meta("lean", 0.0))[0])

## شكل الزرار: [عادي، فوقو الماوس، مضغوط (بينزل تحت شوية)، مقفول]. محفوظ عشان كل الزراير تستعمل نفس الصناديق
static func plates(kind := "", room := 0, skew := 0.0) -> Array:
	var key := "%s/%d/%s" % [kind, room, skew]
	if _boxes.has(key): return _boxes[key]
	var k: Array = KINDS[kind]
	var flat: bool = (k[2] as Color).a == 0.0
	var out := []
	for i in 4:
		var s := box([k[0], k[4], k[5], OFF][i], k[1] if i < 3 else Color("8b8574"), 12, 3 if kind == "picked" else 2)
		s.content_margin_right += room
		s.skew.x = skew
		if not flat:
			var in_y := 3.0 if i == 2 else 0.0
			s.shadow_color = k[2] if i < 3 else Color("20242e"); s.shadow_size = 1; s.shadow_offset = Vector2(0, 5.0 - in_y)
			s.expand_margin_top = -in_y; s.expand_margin_bottom = in_y
			s.content_margin_top = 4.0 + in_y; s.content_margin_bottom = 4.0 - in_y
		out.append(s)
	_boxes[key] = out
	return out

static func button(text: String, primary := false, fs := 26, kind := "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	style(b, primary, kind)
	return b

static func label(text: String, fs: int, col := SAND, align := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## خط تقيل للعناوين
static func bold(l: Control, w := 800) -> Control:
	l.add_theme_font_override("font", font(w))
	return l

## كلام فوق الدنيا طوالي (من غير لوحة وراه): حد غامق مليان
static func outline(l: Label, w := 8) -> Label:
	l.add_theme_constant_override("outline_size", w); l.add_theme_color_override("font_outline_color", DEEP)
	return l

static func put(parent: Control, c: Control, r: Rect2) -> Control:
	if c.get_parent() != parent: parent.add_child(c)
	c.position = r.position; c.size = r.size
	return c

## زي put، لكن الكلام بيقع في نص المستطيل بالظبط (سطر الخط أطول من الحرف، فالصندوق بيكبر لتحت براهو)
static func seat(parent: Control, l: Label, r: Rect2) -> Label:
	put(parent, l, r)
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF: l.position.y -= maxf(0.0, l.get_minimum_size().y - r.size.y) * 0.5
	return l

## الكلام الطويل بيصغر لحدي ما يدخل في العرض، وبعد أصغر حجم بيتقصّ بنقط
static func fit(l: Label, w: float, least := 15) -> Label:
	var fs := l.get_theme_font_size("font_size")
	while fs > least and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w: fs -= 1
	l.add_theme_font_size_override("font_size", fs)
	l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l

## شريط زخرفة زي نقشة البروش والحوية (assets/ui/pattern.svg مكرّرة، كلها أمر رسم واحد)
static func pattern(c: CanvasItem, at: Vector2, w: float, h := 14.0) -> void:
	if _pat == null: _pat = load("res://assets/ui/pattern.svg")
	var n := maxi(1, roundi(w / (h * 3.0)))
	var s := w / n
	for i in n: c.draw_texture_rect(_pat, Rect2(at.x + i * s, at.y, s, h), false)

## شريط بيتملي من اليمين زي الكتابة
static func fill_bar(c: CanvasItem, r: Rect2, k: float, col: Color) -> void:
	RoundBtn.bar(c, r.grow(2.0), DUST); RoundBtn.bar(c, r, DARK)
	var n := r.size.x * clampf(k, 0.0, 1.0)
	if n > 0.0: RoundBtn.bar(c, Rect2(r.end.x - n, r.position.y, n, r.size.y), col)

## مستطيل بحد متقطّع وأركان مدوّرة (الخانة الفاضية). كل الشرطات أمر رسم واحد
static func dashes(c: CanvasItem, r: Rect2, rad: float, col: Color, on := 10.0, off := 8.0) -> void:
	var path := PackedVector2Array()
	for i in 4:
		var o: Vector2 = [Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad), r.position + Vector2(rad, rad)][i]
		for j in 5: path.append(o + Vector2.from_angle((i - 1) * PI * 0.5 + j * PI * 0.125) * rad)
	path.append(path[0])
	var out := PackedVector2Array()
	var at := 0.0
	for i in path.size() - 1:
		var n := path[i].distance_to(path[i + 1])
		var t := 0.0
		while t < n - 0.01:
			var m := fmod(at, on + off)
			var s := maxf(0.02, minf((on if m < on else on + off) - m, n - t))
			if m < on: out.append(path[i].lerp(path[i + 1], t / n)); out.append(path[i].lerp(path[i + 1], minf(1.0, (t + s) / n)))
			t += s; at += s
	c.draw_multiline(out, col, 2.0)

## دبوس الوجهة (راسو تحت عند at)
static func pin(c: CanvasItem, at: Vector2, k := 1.0, col := FILL) -> void:
	var o := at - Vector2(0, 21) * k
	c.draw_colored_polygon(PackedVector2Array([at, o + Vector2(-9.5, 6) * k, o + Vector2(9.5, 6) * k]), INK)
	c.draw_circle(o, 13 * k, INK)
	c.draw_colored_polygon(PackedVector2Array([at - Vector2(0, 4) * k, o + Vector2(-7, 6) * k, o + Vector2(7, 6) * k]), col)
	c.draw_circle(o, 10.5 * k, col)
	c.draw_circle(o, 4.5 * k, CLAY)

## 48600 ← 48,600
static func num(n: int) -> String:
	var t := str(absi(n))
	for i in range(t.length() - 3, 0, -3): t = t.insert(i, ",")
	return ("-" if n < 0 else "") + t

static func dist(m: float) -> String:
	return "%d م" % (roundi(m / 5.0) * 5) if m < 1000.0 else "%.1f كم" % (m / 1000.0)
