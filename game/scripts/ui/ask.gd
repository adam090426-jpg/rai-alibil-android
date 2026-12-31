class_name Ask
extends Control
## سؤال قبل حاجة ما بترجع (art/ui/design: confirm): صفحة بنية مليانة، وفي نصها لوحة كحلية براسو دايرة طوبية بأيقونة.
## «لا» هو الدهبي دايماً عشان الغلطة ما تكلّف. الشاشة الوراها ما بتنضغط.

const W := 720.0
const H := 380.0

signal yes

var sub: Label
var yes_btn: Button
var no_btn: Button
var _r: Rect2
var _ic: String

func _init(vs: Vector2, ic: String, text: String, warn: String, no_t: String, yes_t: String) -> void:
	size = vs; _ic = ic
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_r = Rect2((vs.x - W) * 0.5, (vs.y - H) * 0.5, W, H)
	var o := _r.position
	UiKit.seat(self, UiKit.bold(UiKit.label(text, 36, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER), 900), Rect2(o.x + 30, o.y + 64, W - 60, 60))
	sub = UiKit.label("", 22, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.seat(self, sub, Rect2(o.x + 30, o.y + 124, W - 60, 36))
	var l := UiKit.label(warn, 20, UiKit.WARN, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_stylebox_override("normal", UiKit.strip(9, UiKit.CLAY))
	UiKit.put(self, l, Rect2(o.x + 180, o.y + 176, 360, 44))
	l.draw.connect(func() -> void:
		var w := UiKit.font().get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		RoundBtn.icon(l, "bang", Vector2(180.0 + w * 0.5 + 22.0, 22), 24, UiKit.WARN))
	no_btn = UiKit.button(no_t, true, 27)
	no_btn.pressed.connect(func() -> void: visible = false)
	UiKit.put(self, no_btn, Rect2(o.x + 376, o.y + 260, 310, 76))
	yes_btn = UiKit.icon(UiKit.button(yes_t, false, 25, "stop"), ic, 32)
	yes_btn.pressed.connect(func() -> void: visible = false; yes.emit())
	UiKit.put(self, yes_btn, Rect2(o.x + 34, o.y + 260, 310, 76))

func open(line: String) -> void: sub.text = line; visible = true

func _draw() -> void:
	UiKit.page(self, size)
	draw_style_box(UiKit.panel(), _r)
	UiKit.frame(self, _r)
	var c := Vector2(_r.get_center().x, _r.position.y + 6.0)
	RoundBtn.disc(self, c, 48, UiKit.CLAY, UiKit.RIM)
	RoundBtn.icon(self, _ic, c, 52, Color.WHITE)
