class_name SettingsPanel
extends Control
## شاشة إعدادات الرسوميات (المستوى والفريمات). بتطبّق طوالي وبتحفظ براها (GraphicsSettings).
## الاستعمال:  var s := SettingsPanel.new(); parent.add_child(s); s.open()   … s.closed لما تتقفل.
## الأب لازم يكون بمقاس الشاشة وتحت hud.root (عشان الخط). وقت اللعب باللمس: hud ينادي s.pointer_tap(نقطة بمقاس الواجهة).

signal closed
signal teach                             # «دليل اللعب» من الأول
signal lab                               # «ساحة السواقة»: من شاشة البداية بس (core/drive_yard.gd)
signal arrange                           # «رتّب الأزرار»: hud بيفتح ui/pad_editor.gd

const MODE_NAMES := ["تلقائي", "خفيف", "متوسط", "عالي", "أعلى حاجة"]
const W := 920.0
const H := 700.0

var _card: Panel
var _mode_btns: Array[Button] = []
var _fps_btns: Array[Button] = []
var _moto_btns: Array[Button] = []
var _all: Array[Button] = []
var _info: Label
var _buzz: Button
var _note: Label
var teach_btn: Button
var lab_btn: Button
var _t := 0.0

func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP            # ما في لمسة تمر للوراها
	visible = false
	_card = Panel.new()
	_card.add_theme_stylebox_override("panel", UiKit.box(Color(0.11, 0.06, 0.03, 0.97), UiKit.GOLD, 24))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_card.size = Vector2(W, H)
	UiKit.put(_card, UiKit.label("الإعدادات", 36, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER), Rect2(0, 14, W, 58))
	_card.draw.connect(func() -> void: UiKit.pattern(_card, Vector2(W / 2 - 170, 78), 340, 12, 0.8))

	UiKit.put(_card, UiKit.label("شكل اللعبة", 24), Rect2(40, 100, W - 80, 40))
	_row(MODE_NAMES, 144, _mode_btns, func(i: int) -> void: GraphicsSettings.set_mode(GraphicsSettings.MODES[i]))
	UiKit.put(_card, UiKit.label("الفريمات في الثانية", 24), Rect2(40, 226, W - 80, 40))
	var opts := GraphicsSettings.fps_options()
	var names: Array = opts.map(func(f: int) -> String: return "تلقائي" if f == 0 else str(f))
	_row(names, 270, _fps_btns, func(i: int) -> void: GraphicsSettings.set_fps(int(opts[i])))
	UiKit.put(_card, UiKit.label("30 فريم بتخلي التلفون بارد والبطارية تطوّل", 20, Color(UiKit.SAND, 0.8)), Rect2(40, 340, W - 80, 36))
	UiKit.put(_card, UiKit.label("تحكم الموتر والعربية", 24), Rect2(40, 384, W - 80, 40))
	_row(["أسهم", "دركسون", "ميزان", "جويستيك وبنزين", "جويستيك لوحدو"], 428, _moto_btns, func(i: int) -> void: GraphicsSettings.set_moto_ctl(GraphicsSettings.CTLS[i]), 20)
	_info = UiKit.label("", 21, UiKit.GREEN)
	UiKit.put(_card, _info, Rect2(40, 508, W - 80, 38))
	_note = UiKit.label("", 19, UiKit.WARN)
	UiKit.put(_card, _note, Rect2(40, 546, W - 80, 36))
	var ok := UiKit.button("تمام", true, 28)
	ok.pressed.connect(close)
	_all.append(ok)
	if Quality.mobile():
		UiKit.put(_card, ok, Rect2(40, H - 96, 240, 70))
		var pad := UiKit.button("رتّب الأزرار على يدك", false, 25)
		pad.pressed.connect(func() -> void: arrange.emit())
		UiKit.put(_card, pad, Rect2(W - 40 - 322, H - 96, 322, 70))
		_all.append(pad)
		_buzz = UiKit.button("", false, 25)
		_buzz.pressed.connect(func() -> void: GraphicsSettings.set_buzz(not GraphicsSettings.buzz); _refresh())
		UiKit.put(_card, _buzz, Rect2(296, H - 96, 246, 70))
		_all.append(_buzz)
	else: UiKit.put(_card, ok, Rect2(W / 2 - 120, H - 96, 240, 70))
	var tb := UiKit.button("دليل اللعب", false, 21)
	tb.pressed.connect(func() -> void: teach.emit())
	UiKit.put(_card, tb, Rect2(40, 18, 180, 58))
	_all.append(tb)
	teach_btn = tb
	lab_btn = UiKit.button("ساحة السواقة", false, 21)
	lab_btn.pressed.connect(func() -> void: lab.emit())
	lab_btn.visible = false
	UiKit.put(_card, lab_btn, Rect2(W - 40 - 190, 18, 190, 58))
	_all.append(lab_btn)
	_refresh()

## صف زراير من اليمين للشمال
func _row(names: Array, y: float, out: Array[Button], pick: Callable, font := 25) -> void:
	var gap := 12.0
	var w := (W - 80.0 - gap * (names.size() - 1)) / names.size()
	for i in names.size():
		var b := UiKit.button(str(names[i]), false, font)
		b.pressed.connect(func() -> void: pick.call(i); _refresh())
		UiKit.put(_card, b, Rect2(W - 40.0 - w - i * (w + gap), y, w, 66))
		out.append(b); _all.append(b)

func open() -> void:
	visible = true
	_refresh()
	_place()
	move_to_front()

func close() -> void:
	if not visible: return
	visible = false
	closed.emit()

## لمسة من hud وقت اللعب. p بمقاس الواجهة (ارتفاع 720). بترجّع true لو ضغطت زرار.
func pointer_tap(p: Vector2) -> bool:
	if not is_visible_in_tree(): return false
	for b in _all:
		if b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(p):
			b.pressed.emit()
			return true
	return false

func _refresh() -> void:
	var m := GraphicsSettings.MODES.find(GraphicsSettings.mode)
	for i in _mode_btns.size(): UiKit.style(_mode_btns[i], i == m)
	var opts := GraphicsSettings.fps_options()
	for i in _fps_btns.size(): UiKit.style(_fps_btns[i], int(opts[i]) == GraphicsSettings.fps)
	for i in _moto_btns.size(): UiKit.style(_moto_btns[i], GraphicsSettings.CTLS[i] == GraphicsSettings.moto_ctl)
	if _buzz: _buzz.text = "الاهتزاز: شغال" if GraphicsSettings.buzz else "الاهتزاز: مقفول"
	_info.text = GraphicsSettings.describe()
	_note.text = "كثافة الشجر وتفاصيل الراعي بتتغيّر لما تقفل اللعبة وتفتحها تاني" if GraphicsSettings.needs_restart() else ""

func _process(dt: float) -> void:
	if not visible: return
	_t += dt
	if _t > 1.0: _t = 0.0; _info.text = GraphicsSettings.describe()        # التلقائي ممكن ينزل وإنت فاتحها

func _place() -> void:
	_card.position = ((size - _card.size) * 0.5).round()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _card: _place(); queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.02, 0.01, 0.6))
