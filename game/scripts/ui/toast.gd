class_name Toast
extends Control
## الرسالة في نص الشاشة فوق (art/ui/design: toasts): صندوق لونو ثابت بحد دهبي وأيقونة، واللون بيقول نوعها:
## بني = مكان، أخضر = دخل ليك، طوبي = انتبه، كحلي = كلام عادي. واحدة بس في المرة، زي ما كانت.
## الكلام الطويل بيوسّع الصندوق، وبعدين بيتلف على سطرين.

const LOOKS := {"": [UiKit.NAVY, "info"], "place": [UiKit.BROWN, "pin"], "good": [UiKit.LEAF, "coin"], "warn": [UiKit.CLAY, "bang"]}
const W := 500.0
const H := 58.0
const SIDE := 62.0                       # مكان الأيقونة

var text := ""
var kind := ""
var on := false
var _ic := ""
var _rows: PackedStringArray = []
var _fs := 22
var _room := W                           # أعرض حاجة مسموحة
var _mid := 0.0
var _y := 0.0
var _drop := 0.0                         # نازلة من فوق
static var _boxes := {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR

## mid = نص الشاشة، y = راس الصندوق، room = العرض الفاضي
func seat(mid: float, y: float, room: float) -> void:
	if _mid == mid and _y == y and _room == room: return
	_mid = mid; _y = y; _room = room
	_fit()

func say(t: String, k := "", ic := "") -> void:
	text = t; kind = k; _ic = ic if ic != "" else str(LOOKS[k][1])
	if not on: _drop = 1.0
	on = true
	_fit()

func hush() -> void:
	if on: on = false; queue_redraw()

func get_line_count() -> int: return _rows.size()

func tick(dt: float) -> void:
	if _drop > 0.0: _drop = maxf(0.0, _drop - dt * 7.0); queue_redraw()

func _wide(t: String) -> float: return UiKit.font(700).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs).x

func _fit() -> void:
	var room := _room - SIDE - 22.0
	_fs = 22
	while _fs > 19 and _wide(text) > room: _fs -= 1
	_rows = [text]
	if _wide(text) > room: _rows = _split(room)
	var w := 0.0
	for r in _rows: w = maxf(w, _wide(r))
	size = Vector2(clampf(w + SIDE + 22.0, minf(W, _room), _room), H + (_rows.size() - 1) * 28.0)
	position = Vector2(_mid - size.x * 0.5, _y).round()
	queue_redraw()

func _split(room: float) -> PackedStringArray:
	var out: PackedStringArray = []
	var line := ""
	for w: String in text.split(" "):
		var next := w if line == "" else line + " " + w
		if line != "" and _wide(next) > room: out.append(line); line = w
		else: line = next
	if line != "": out.append(line)
	return out

func _draw() -> void:
	if not on: return
	draw_set_transform(Vector2(0, -16.0 * _drop * _drop))
	if not _boxes.has(kind):
		var b := UiKit.box(LOOKS[kind][0], UiKit.FILL, 12, 3)
		b.shadow_color = UiKit.DEEP; b.shadow_size = 3
		_boxes[kind] = b
	draw_style_box(_boxes[kind], Rect2(Vector2.ZERO, size))
	var w := 0.0
	for r in _rows: w = maxf(w, _wide(r))
	var x := minf((size.x + w + 44.0) * 0.5, size.x - 16.0)        # طرف المجموعة اليمين
	RoundBtn.icon(self, _ic, Vector2(x - 15.0, size.y * 0.5), 30, UiKit.GOLD)
	for i in _rows.size():
		draw_string(UiKit.font(700), Vector2(x - 44.0 - w, size.y * 0.5 + (i - (_rows.size() - 1) * 0.5) * 28.0 + _fs * 0.36), _rows[i], HORIZONTAL_ALIGNMENT_CENTER, w, _fs, Color("fff8e8"))
