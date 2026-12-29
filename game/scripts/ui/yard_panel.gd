class_name YardPanel
extends Control
## لوحة ساحة السواقة (core/drive_yard.gd): المؤشرات فوق شمال، والأزرار فوق.
## في التلفون الأزرار بتتلمس من _input عشان تشتغل حتى لو في إصبع تاني ماسك البنزين.

const BOX_W := 306.0
const ROW := 23.0
var yard                          # core/drive_yard.gd
var list: Panel                   # قائمة الأماكن
var car_btn: Button
var ref_btn: Button
var hide_btn: Button
var bar_btns: Array[Button] = []
var spot_btns: Array[Button] = []
var full := true
var _mine := {}                   # أصابع بدت على زرار من بتاعنا
var _t := 0.0
var _vs := Vector2.ZERO

func _init(y) -> void:
	yard = y
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	_add("رجوع", yard.leave)
	_add("المكان", func() -> void: list.visible = not list.visible)
	car_btn = _add("", func() -> void: yard.next_car())
	ref_btn = _add("", func() -> void: yard.next_model())
	_add("من الأول", func() -> void: yard.meter.clear(); yard.go(yard.spot))
	hide_btn = _add("", func() -> void: full = not full)
	list = Panel.new()
	list.add_theme_stylebox_override("panel", UiKit.box(Color(0.11, 0.06, 0.03, 0.95), UiKit.GOLD, 20))
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.visible = false
	add_child(list)
	for i in yard.SPOTS.size():
		var b := _button(str(yard.SPOTS[i][0]), func() -> void: list.visible = false; yard.go(i))
		UiKit.put(list, b, Rect2(14 + (i + 1) % 2 * 206.0, 14 + i / 2 * 64.0, 198, 56))
		spot_btns.append(b)
	yard.hud.settings.teach_btn.visible = false                # دليل اللعب للمشي والإبل، ما للساحة
	refresh()

func _button(t: String, f: Callable) -> Button:
	var b := UiKit.button(t, false, 20)
	b.focus_mode = Control.FOCUS_NONE
	if yard.hud.touch: b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.pressed.connect(func() -> void: f.call(); refresh())
	return b

func _add(t: String, f: Callable) -> Button:
	var b := _button(t, f)
	add_child(b); bar_btns.append(b)
	return b

func refresh() -> void:
	if not is_inside_tree() or hide_btn == null: return
	car_btn.text = {"cruiser": "لاندكروزر", "buffalo": "بوفالة", "moto": "موتر"}[yard.kind]
	ref_btn.text = str(yard.MODELS[yard.model if yard.kind != "moto" else 1])
	ref_btn.disabled = yard.kind == "moto"        # الموتر ما اتغيّر فيهو شي
	hide_btn.text = "إخفاء القياس" if full else "القياس"
	UiKit.style(ref_btn, yard.model == 0 and yard.kind != "moto")
	for i in spot_btns.size(): UiKit.style(spot_btns[i], i == yard.spot)
	queue_redraw()

func _place() -> void:
	var x0: float = yard.hud.SAFE_X + BOX_W + 14.0
	var w: float = (_vs.x - yard.hud.SAFE_X - x0 - 5 * 8.0) / 6.0
	var two := w < 130.0                         # شاشة ضيقة (تابلت): صفين
	if two: w = w * 2.0 + 8.0
	for i in bar_btns.size():
		var r := Rect2(_vs.x - yard.hud.SAFE_X - w - (i % 3 if two else i) * (w + 8.0), yard.hud.SAFE_Y + (i / 3 * 57.0 if two else 0.0), w, 53 if two else 58)
		bar_btns[i].position = r.position; bar_btns[i].size = r.size
	list.size = Vector2(432, 28 + ceili(yard.SPOTS.size() / 2.0) * 64.0 - 8.0)
	list.position = Vector2(_vs.x * 0.5 - 100.0, yard.hud.SAFE_Y + (118.0 if two else 70.0))

func _process(dt: float) -> void:
	var vs := get_viewport_rect().size
	if vs != _vs: _vs = vs; _place()
	_t -= dt
	if _t <= 0.0: _t = 0.08; queue_redraw()

func _button_at(p: Vector2) -> Button:
	for b: Button in (spot_btns if list.visible else []) + bar_btns:
		if not b.disabled and b.get_global_rect().has_point(p): return b
	return null

func _input(e: InputEvent) -> void:
	var hud: Hud = yard.hud
	if not yard.ready_now or hud.settings.visible or hud.pad.visible: return
	if e is InputEventKey and e.physical_keycode in [KEY_E, KEY_F, KEY_M]: get_viewport().set_input_as_handled(); return      # نزول ومكان وخريطة: ما في هنا
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_R: yard.go(yard.spot); refresh()
		elif e.physical_keycode == KEY_ESCAPE: get_viewport().set_input_as_handled(); yard._back.call_deferred()
		return
	if not hud.touch: return
	if e is InputEventScreenTouch:
		if e.pressed:
			var b := _button_at(e.position)
			if b == null: list.visible = false; return
			_mine[e.index] = b
			get_viewport().set_input_as_handled()
		elif _mine.has(e.index):
			var b: Button = _mine[e.index]
			_mine.erase(e.index)
			get_viewport().set_input_as_handled()
			if b.get_global_rect().grow(12).has_point(e.position): b.pressed.emit()      # لما الإصبع يترفع
	elif e is InputEventScreenDrag and _mine.has(e.index): get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ الرسم
func _row(i: int, name_s: String, val: String, col := Color.WHITE) -> void:
	var o := Vector2(yard.hud.SAFE_X, yard.hud.SAFE_Y)
	var y := o.y + 26.0 + i * ROW
	draw_string(yard.hud.font, Vector2(o.x + 130, y), name_s, HORIZONTAL_ALIGNMENT_RIGHT, BOX_W - 142, 16, Color(UiKit.SAND, 0.9))
	draw_string(yard.hud.font, Vector2(o.x + 12, y), val, HORIZONTAL_ALIGNMENT_LEFT, 170, 17, col)

## شريط: من النص لو two، ومن الشمال لو لا
func _bar(i: int, name_s: String, v: float, two := false, col := UiKit.GOLD) -> void:
	_row(i, name_s, "")
	var r := Rect2(yard.hud.SAFE_X + 12, yard.hud.SAFE_Y + 15.0 + i * ROW, 150, 11)
	draw_rect(r, Color(1, 1, 1, 0.16))
	if two:
		var c := r.position.x + r.size.x * 0.5
		var w := r.size.x * 0.5 * clampf(v, -1.0, 1.0)
		draw_rect(Rect2(minf(c, c + w), r.position.y, absf(w), r.size.y), col)
		draw_rect(Rect2(c - 1, r.position.y - 2, 2, r.size.y + 4), Color.WHITE)
	else: draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0.0, 1.0), r.size.y)), col)

func _draw() -> void:
	if not yard.ready_now: return
	var m: DriveMeter = yard.meter
	var v: Motorbike = yard.player.veh
	var rows := 17 if full else 3
	draw_style_box(UiKit.box(Color(0.07, 0.045, 0.03, 0.72), Color(1, 0.96, 0.86, 0.25), 12, 1), Rect2(yard.hud.SAFE_X, yard.hud.SAFE_Y, BOX_W, rows * ROW + 16))
	var red := Color("ff8a6a")
	_row(0, "السرعة", "%d km/h" % roundi(m.kmh), UiKit.GOLD)
	_row(1, "الحالة", m.state, red if m.state in ["لامس حاجة", "بيزحلق"] else UiKit.GREEN)
	_row(2, "الأرض", m.ground)
	if not full: return
	_bar(3, "الدركسون", m.steer, true)
	_bar(4, "البنزين", m.gas, false, UiKit.GREEN)
	_bar(5, "الفرامل", m.brake, false, red)
	_bar(6, "فرامل اليد", m.hand, false, red)
	_row(7, "زاوية العجل", "%d°" % roundi(absf(m.wheel)))
	_row(8, "سرعة اللفّة", "%d°/s" % roundi(absf(m.yaw)))
	_row(9, "قوة اللفّة", "%.2f g" % absf(m.side))
	_row(10, "زيادة / فرملة", "%+.2f g" % m.push)
	_row(11, "زحف العجل الورا", "%d°" % roundi(m.rear), red if m.rear > 5.0 else Color.WHITE)
	_row(12, "الغيار واللفات", "%d  •  %d" % [v.gear + 1, roundi(v.rpm * v.tone / 100.0) * 100])
	_row(13, "0 لـ 100", "%.1f s" % m.run if m.run > 0.0 else "—")
	_row(14, "آخر فرملة", "%d km/h: %d m" % [roundi(m.stop[0]), roundi(m.stop[1])] if not m.stop.is_empty() else "—")
	_row(15, "آخر خبطة", "%d > %d km/h" % [roundi(m.crash[0]), roundi(m.crash[1])] if not m.crash.is_empty() else "—")
	_row(16, "الفريمات", "%d fps" % Engine.get_frames_per_second())
