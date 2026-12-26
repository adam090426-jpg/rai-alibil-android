class_name QuickPick
extends Control
## الاختيار السريع: ضغطة طويلة على زرار المكان (أو على خطوط الأكل والموية)، اسحب الإصبع على الحاجة وارفعو.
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

## r = الزرار المضغوط، up = القائمة فوقو ولا تحتو
func open(list: Array, r: Rect2, up: bool, finger: Vector2) -> void:
	items = list; _on = -1; _moved = false; _from = finger
	var h := list.size() * (ROW.y + GAP) - GAP
	var vs := size
	var x := r.end.x - ROW.x if r.get_center().x > vs.x * 0.5 else r.position.x
	var y := r.position.y - 12.0 - h if up else r.end.y + 12.0
	x = clampf(x, hud.SAFE_X, vs.x - hud.SAFE_X - ROW.x)
	y = clampf(y, hud.SAFE_Y, vs.y - hud.SAFE_Y - h)
	_rects.clear()
	for i in list.size(): _rects.append(Rect2(Vector2(x, y + i * (ROW.y + GAP)), ROW))
	visible = true
	queue_redraw()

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
		RoundBtn.pill(self, r, Color(UiKit.GOLD, 0.97) if on else Color(0.09, 0.055, 0.035, 0.88))
		RoundBtn.icon(self, it["icon"], Vector2(r.end.x - 34, r.get_center().y), 32.0, UiKit.INK if on else Color(UiKit.GOLD, 1.0 if it["ok"] else 0.45))
	for i in items.size():
		var it: Dictionary = items[i]
		var r := _rects[i]
		var col := UiKit.INK if i == _on else Color(UiKit.SAND, 1.0 if it["ok"] else 0.45)
		draw_string(hud.font, Vector2(r.position.x + 92, r.position.y + 37), it["label"], HORIZONTAL_ALIGNMENT_RIGHT, ROW.x - 92 - 60, 21, col)
		draw_string(hud.font, Vector2(r.position.x + 22, r.position.y + 36), it["side"], HORIZONTAL_ALIGNMENT_LEFT, 74, 16, col)
