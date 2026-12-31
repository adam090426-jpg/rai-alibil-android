class_name QuickPick
extends Control
## الاختيار السريع: ضغطة طويلة على زرار المكان (أو على الركن الفوق: الصورة والأكل والموية)، اسحب الإصبع على الحاجة وارفعو.
## ولو رفعت الإصبع من غير ما تسحب، القائمة بتفضل فاتحة وتضغط براحتك. الاختيارات من Living.quick().

const ROW := Vector2(326, 58)
const GAP := 8.0
var hud: Hud
var items: Array = []
var _rects: Array[Rect2] = []
var _on := -1
var _moved := false
var _from := Vector2.ZERO

func _init(h: Hud) -> void:
	hud = h
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

static func tall(list: Array) -> float: return list.size() * (ROW.y + GAP) - GAP

## at = ركن القائمة الفوق شمال، r = الزرار المضغوط: القائمة ما بتقعد فوقو (الإصبع لسه عليهو)
func open(list: Array, at_: Vector2, r: Rect2, finger: Vector2) -> void:
	items = list; _on = -1; _moved = false; _from = finger
	var safe := Vector2(hud.SAFE_X, hud.SAFE_Y)
	var sz := Vector2(ROW.x, tall(list))
	var o := at_.clamp(safe, size - safe - sz)
	if Rect2(o, sz).grow(4.0).intersects(r):
		o.y = r.position.y - 12.0 - sz.y
		if o.y < safe.y: o.y = minf(r.end.y + 12.0, size.y - safe.y - sz.y)
	_rects.clear()
	for i in list.size(): _rects.append(Rect2(o + Vector2(0, i * (ROW.y + GAP)), ROW))
	visible = true
	queue_redraw()

## حجم خط الكلمة: اسم طويل بيصغر شوية عشان ما يدخل في السعر
static func big(label: String, side: String) -> int:
	var room := ROW.x - 94.0 - UiKit.font(700).get_string_size(side, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var fs := 21
	while fs > 12 and UiKit.font(700).get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room: fs -= 1
	return fs

func close() -> void: visible = false; items = []; _rects.clear()

func at(p: Vector2) -> int:
	for i in _rects.size(): if _rects[i].grow(4.0).has_point(p): return i
	return -1

func move(p: Vector2) -> void:
	if p.distance_to(_from) > 24.0: _moved = true
	var i := at(p)
	if i != _on: _on = i; queue_redraw()

## إصبع جديد والقائمة فاتحة. false = برّه القائمة
func press(p: Vector2) -> bool:
	if at(p) < 0: close(); return false
	_from = p; _moved = true
	move(p)
	return true

func release(p: Vector2) -> void:
	if not visible: return
	move(p)
	if _on >= 0: hud.life.pick(items[_on]["id"]); close()
	elif _moved: close()

func _draw() -> void:
	for i in items.size():
		var it: Dictionary = items[i]
		var r := _rects[i]
		var on := i == _on
		draw_style_box(UiKit.plates("gold" if on else "")[0 if on or it["ok"] else 3], r)
	for i in items.size():
		RoundBtn.icon(self, items[i]["icon"], Vector2(_rects[i].end.x - 34, _rects[i].get_center().y), 32.0, UiKit.INK if i == _on else (UiKit.GOLD if items[i]["ok"] else UiKit.MUTE))
	for i in items.size():
		var it: Dictionary = items[i]
		var r := _rects[i]
		var col := UiKit.INK if i == _on else (UiKit.SAND if it["ok"] else UiKit.MUTE)
		draw_string(UiKit.font(700), Vector2(r.position.x, r.position.y + 37), it["label"], HORIZONTAL_ALIGNMENT_RIGHT, ROW.x - 60, big(it["label"], it["side"]), col)
		draw_string(UiKit.font(700), Vector2(r.position.x + 22, r.position.y + 36), it["side"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.GOLD if i != _on and it["ok"] else col)
