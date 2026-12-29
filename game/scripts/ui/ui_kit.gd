class_name UiKit
extends RefCounted
## شكل الواجهة الموحّد: ألوان، زراير، كروت، وشريط الزخرفة. أي شاشة جديدة تستعمل ده.

const GOLD := Color("f2c46a")
const SAND := Color("f6e7c8")
const INK := Color("2a160b")
const NIGHT := Color("1d0f08")
const CLAY := Color("a9502a")
const GREEN := Color("8fd18a")
const WARN := Color("ff9a5a")

static func box(bg: Color, border := Color.TRANSPARENT, r := 16, bw := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(r)
	if border.a > 0.0: s.border_color = border; s.set_border_width_all(bw)
	s.content_margin_left = 16; s.content_margin_right = 16
	return s

static func style(b: Button, primary: bool) -> void:
	var n := box(GOLD if primary else Color(0.13, 0.07, 0.04, 0.78), Color("ffe9b8") if primary else Color(1, 0.9, 0.7, 0.45))
	var h: StyleBoxFlat = n.duplicate(); h.bg_color = Color("ffd98a") if primary else Color(0.26, 0.14, 0.07, 0.9)
	var p: StyleBoxFlat = n.duplicate(); p.bg_color = Color("d99f3e") if primary else Color(0.45, 0.24, 0.1, 0.95)
	var d: StyleBoxFlat = n.duplicate(); d.bg_color = Color(0.13, 0.07, 0.04, 0.5); d.border_color.a = 0.2
	for k in [["normal", n], ["hover", h], ["pressed", p], ["hover_pressed", p], ["disabled", d]]: b.add_theme_stylebox_override(k[0], k[1])
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, INK if primary else SAND)

static func button(text: String, primary := false, fs := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	style(b, primary)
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
static func bold(l: Control, f: Font, k := 0.8) -> Control:
	var v := FontVariation.new()
	v.base_font = f; v.variation_embolden = k
	l.add_theme_font_override("font", v)
	return l

static func put(parent: Control, c: Control, r: Rect2) -> Control:
	parent.add_child(c)
	c.position = r.position; c.size = r.size
	return c

## شريط زخرفة زي نقشة البروش والحوية: مثلثات ومعيّنات
static func pattern(c: CanvasItem, at: Vector2, w: float, h := 14.0, a := 1.0) -> void:
	var n := maxi(1, int(w / (h * 1.6)))
	var s := w / n
	c.draw_line(at, at + Vector2(w, 0), Color(GOLD, 0.8 * a), 2)
	c.draw_line(at + Vector2(0, h), at + Vector2(w, h), Color(GOLD, 0.8 * a), 2)
	for i in n:
		var x := at.x + i * s
		var m := at.y + h * 0.5
		c.draw_colored_polygon(PackedVector2Array([Vector2(x + s * 0.5, at.y + 2), Vector2(x + s * 0.86, m), Vector2(x + s * 0.5, at.y + h - 2), Vector2(x + s * 0.14, m)]), Color(CLAY if i % 2 else GOLD, a))

## دبوس الوجهة (راسو تحت عند at)
static func pin(c: CanvasItem, at: Vector2, k := 1.0, col := GOLD) -> void:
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
