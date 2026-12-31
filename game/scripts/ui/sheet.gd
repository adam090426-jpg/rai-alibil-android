class_name Sheet
extends Control
## إطار الصفحات الكاملة (art/ui/design: page): أرضية بنية بشريطين زخرفة، لوحة كحلية بحد دهبي ومعيّنات، العنوان بأيقونتو
## فوق على اليمين، وزرار القفل الطوبي في الركن. كل صفحة كبيرة بتتركّب جوّه body.
## window = شباك مفتوح على الدنيا: الصفحة بتترسم حواليهو بس (من غير شادر).

const HEAD := 80.0                     # من راس اللوحة لخط الزخرفة

signal closed

var r: Rect2                           # اللوحة
var body: Rect2                        # المكان الفاضي للمحتوى
var x_btn: Button
var back_btn: Button
var title: Label
var window := Rect2():
	set(v): window = v; queue_redraw()
var _ic: String
var _mid := false

func _init(vs: Vector2, safe: Vector2, text: String, ic: String, mid := false) -> void:
	size = vs
	_ic = ic; _mid = mid
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	r = Rect2(safe.x, safe.y + 14.0, vs.x - safe.x * 2.0, vs.y - (safe.y + 14.0) * 2.0)
	body = Rect2(r.position.x + 34.0, r.position.y + 112.0, r.size.x - 78.0, r.size.y - 128.0)
	title = UiKit.bold(UiKit.label(text, 35, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER if mid else HORIZONTAL_ALIGNMENT_RIGHT))
	UiKit.seat(self, title, Rect2(r.position.x + 170.0, r.position.y + 8.0, r.size.x - 340.0 if mid else r.size.x - 338.0, 62))
	x_btn = UiKit.icon(UiKit.button("", false, 20, "stop"), "x", 26)
	x_btn.pressed.connect(closed.emit)
	UiKit.put(self, x_btn, Rect2(r.end.x - 82.0, r.position.y + 16.0, 58, 50))

func with_back(f: Callable) -> Sheet:
	back_btn = UiKit.tight(UiKit.button("رجوع", false, 23))
	back_btn.pressed.connect(f)
	UiKit.put(self, back_btn, Rect2(r.position.x + 34.0, r.position.y + 16.0, 150, 50))
	return self

## جملة على الشمال في سطر العنوان
func note(text: String, col := UiKit.DUST) -> Label:
	var l := UiKit.label(text, 19, col, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.seat(self, l, Rect2(r.position.x + 36.0, r.position.y + 22.0, r.size.x * 0.5, 34))
	return l

func _draw() -> void:
	_around(Rect2(Vector2.ZERO, size), UiKit.PAGE)
	UiKit.pattern(self, Vector2.ZERO, size.x); UiKit.pattern(self, Vector2(0, size.y - 14.0), size.x)
	if window.has_area():
		var s := UiKit.panel(); s.draw_center = false
		_around(r.grow(-1.0), UiKit.NAVY)
		draw_style_box(s, r)
	else: draw_style_box(UiKit.panel(), r)
	UiKit.frame(self, r)
	UiKit.pattern(self, Vector2(r.position.x + 20.0, r.position.y + HEAD), r.size.x - 40.0)
	var f := UiKit.font(800)
	var w := f.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 35).x
	var x := size.x * 0.5 + w * 0.5 + 34.0 if _mid else r.end.x - 130.0
	RoundBtn.icon(self, _ic, Vector2(x, r.position.y + 40.0), 44, UiKit.GOLD)

## المستطيل كلو ما عدا الشباك
func _around(a: Rect2, col: Color) -> void:
	if not window.has_area(): draw_rect(a, col); return
	draw_rect(Rect2(a.position, Vector2(a.size.x, window.position.y - a.position.y)), col)
	draw_rect(Rect2(a.position.x, window.end.y, a.size.x, a.end.y - window.end.y), col)
	draw_rect(Rect2(a.position.x, window.position.y, window.position.x - a.position.x, window.size.y), col)
	draw_rect(Rect2(window.end.x, window.position.y, a.end.x - window.end.x, window.size.y), col)
