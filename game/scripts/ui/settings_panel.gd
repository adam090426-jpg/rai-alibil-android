class_name SettingsPanel
extends Control
## شاشة إعدادات الرسوميات (المستوى والفريمات). بتطبّق طوالي وبتحفظ براها (GraphicsSettings).
## الاستعمال:  var s := SettingsPanel.new(); parent.add_child(s); s.open()   … s.closed لما تتقفل.
## الأب لازم يكون بمقاس الشاشة وتحت hud.root (عشان الخط). وقت اللعب باللمس: hud ينادي s.pointer_tap(نقطة بمقاس الواجهة).

signal closed
signal teach                             # «دليل اللعب» من الأول
signal lab                               # «ساحة السواقة»: من شاشة البداية بس (core/drive_yard.gd)
signal arrange                           # «رتّب الأزرار»: hud بيفتح ui/pad_editor.gd
signal measure                           # «قيس التلفون»: دقيقة لعب ورقم واحد (core/phone_meter.gd)
signal leave                             # «شاشة البداية»: main.gd بيحفظ ويرجع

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
## صفحتين: الرسوميات والتحكم، والصوت والراحة
var _pages: Array[Control] = []
var _tabs: Array[Button] = []
var _on: Control                         # الصفحة البنختّ فيها هسه
var _page := 0
var _opts: Array = []                    # [الأزرار، دالة بترجّع رقم المختار]
var mute_btn: Button
var measure_btn: Button
var leave_btn: Button
var result: Label
var last_measure := ""
var _sure := 0.0                         # ضغطة تانية للتأكيد
var in_game := false                     # الرحلة شغالة (hud.open_settings)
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
	for i in 2:
		var pg := Control.new()
		pg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiKit.put(_card, pg, Rect2(0, 0, W, H))
		_pages.append(pg)
		var tab := UiKit.button(["الشكل والتحكم", "الصوت والراحة"][i], false, 22)
		tab.pressed.connect(show_page.bind(i))
		UiKit.put(_card, tab, Rect2(W / 2 + 6 - i * 226, 18, 214, 58))
		_tabs.append(tab); _all.append(tab)
	_on = _pages[0]
	_card.draw.connect(func() -> void: UiKit.pattern(_card, Vector2(W / 2 - 170, 84), 340, 10, 0.8))

	UiKit.put(_on, UiKit.label("شكل اللعبة", 24), Rect2(40, 100, W - 80, 40))
	_row(MODE_NAMES, 144, _mode_btns, func(i: int) -> void: GraphicsSettings.set_mode(GraphicsSettings.MODES[i]))
	UiKit.put(_on, UiKit.label("الفريمات في الثانية", 24), Rect2(40, 226, W - 80, 40))
	var opts := GraphicsSettings.fps_options()
	var names: Array = opts.map(func(f: int) -> String: return "تلقائي" if f == 0 else str(f))
	_row(names, 270, _fps_btns, func(i: int) -> void: GraphicsSettings.set_fps(int(opts[i])))
	UiKit.put(_on, UiKit.label("30 فريم بتخلي التلفون بارد والبطارية تطوّل", 20, Color(UiKit.SAND, 0.8)), Rect2(40, 340, W - 80, 36))
	UiKit.put(_on, UiKit.label("تحكم الموتر والعربية", 24), Rect2(40, 384, W - 80, 40))
	_row(["أسهم", "دركسون", "ميزان", "جويستيك وبنزين", "جويستيك لوحدو"], 428, _moto_btns, func(i: int) -> void: GraphicsSettings.set_moto_ctl(GraphicsSettings.CTLS[i]), 20)
	_info = UiKit.label("", 21, UiKit.GREEN)
	UiKit.put(_on, _info, Rect2(40, 508, W - 80, 38))
	_note = UiKit.label("", 19, UiKit.WARN)
	UiKit.put(_on, _note, Rect2(40, 546, W - 80, 36))
	var ok := UiKit.button("تمام", true, 28)
	ok.pressed.connect(close)
	_all.append(ok)
	if Quality.mobile():
		UiKit.put(_card, ok, Rect2(40, H - 96, 200, 70))
		var pad := UiKit.button("رتّب الأزرار على يدك", false, 25)
		pad.pressed.connect(func() -> void: arrange.emit())
		UiKit.put(_on, pad, Rect2(W - 40 - 340, H - 96, 340, 70))
		_all.append(pad)
		_buzz = UiKit.button("", false, 25)
		_buzz.pressed.connect(func() -> void: GraphicsSettings.set_buzz(not GraphicsSettings.buzz); _refresh())
		UiKit.put(_on, _buzz, Rect2(256, H - 96, 268, 70))
		_all.append(_buzz)
	else: UiKit.put(_card, ok, Rect2(40, H - 96, 200, 70))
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
	_second()
	show_page(0)

func show_page(i: int) -> void:
	_page = i
	for k in 2:
		_pages[k].visible = k == i
		UiKit.style(_tabs[k], k == i)
	_sure = 0.0
	_refresh()

## صفحة «الصوت والراحة»: كل سطر فيهو اسمو على اليمين وخياراتو على شمالو
func _second() -> void:
	_on = _pages[1]
	var G := GraphicsSettings
	var lv := ["مقفول", "واطي", "عادي", "عالي"]
	_line(0, "أصوات الناس والأماكن", lv, func(i: int) -> void: G.set_people_vol(i), func() -> int: return G.people_vol)
	_line(1, "أصوات المركبات", lv, func(i: int) -> void: G.set_vehicle_vol(i), func() -> int: return G.vehicle_vol)
	_line(2, "الليل", ["عادي", "منوّر"], func(i: int) -> void: G.set_bright_night(i == 1), func() -> int: return int(G.bright_night))
	_line(3, "حركة الشوارع", ["خفيفة", "عادية", "زحمة"], func(i: int) -> void: G.set_crowd(i), func() -> int: return G.crowd)
	_line(4, "الخريطة الصغيرة", ["بتلف معاك", "الشمال فوق"], func(i: int) -> void: G.set_north_up(i == 1), func() -> int: return int(G.north_up))
	_line(5, "سرعة الدركسون", ["هادي", "عادي", "سريع"], func(i: int) -> void: G.set_steer(i), func() -> int: return G.steer)
	result = UiKit.label("", 19, UiKit.GREEN)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.put(_on, result, Rect2(40, 528, W - 80, 70))
	mute_btn = UiKit.button("", false, 22)
	mute_btn.pressed.connect(func() -> void: G.set_mute(not G.mute); _refresh())
	UiKit.put(_on, mute_btn, Rect2(W - 40 - 200, H - 96, 200, 70))
	measure_btn = UiKit.button("قيس التلفون", false, 22)
	measure_btn.pressed.connect(func() -> void: measure.emit())
	UiKit.put(_on, measure_btn, Rect2(W - 40 - 200 * 2 - 11, H - 96, 200, 70))
	leave_btn = UiKit.button("", false, 22)
	leave_btn.pressed.connect(func() -> void:
		if _sure > 0.0: leave.emit(); return
		_sure = 4.0; _refresh())
	UiKit.put(_on, leave_btn, Rect2(W - 40 - 200 * 3 - 22, H - 96, 200, 70))
	_all.append_array([mute_btn, measure_btn, leave_btn])

func _line(row: int, title: String, names: Array, pick: Callable, now: Callable) -> void:
	var y := 104.0 + row * 70.0
	UiKit.put(_on, UiKit.label(title, 23), Rect2(W - 40 - 250, y, 250, 60))
	var out: Array[Button] = []
	var w := (W - 80.0 - 262.0 - 10.0 * (names.size() - 1)) / names.size()
	for i in names.size():
		var b := UiKit.button(str(names[i]), false, 22)
		b.pressed.connect(func() -> void: pick.call(i); _refresh())
		UiKit.put(_on, b, Rect2(W - 40.0 - 262.0 - w - i * (w + 10.0), y, w, 60))
		out.append(b); _all.append(b)
	_opts.append([out, now])

## صف زراير من اليمين للشمال
func _row(names: Array, y: float, out: Array[Button], pick: Callable, font := 25) -> void:
	var gap := 12.0
	var w := (W - 80.0 - gap * (names.size() - 1)) / names.size()
	for i in names.size():
		var b := UiKit.button(str(names[i]), false, font)
		b.pressed.connect(func() -> void: pick.call(i); _refresh())
		UiKit.put(_on, b, Rect2(W - 40.0 - w - i * (w + gap), y, w, 66))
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
	for e: Array in _opts: for i in e[0].size(): UiKit.style(e[0][i], i == (e[1] as Callable).call())
	mute_btn.text = "الصوت: مقفول" if GraphicsSettings.mute else "الصوت: شغال"
	UiKit.style(mute_btn, GraphicsSettings.mute)
	leave_btn.text = "أكيد؟ اضغط تاني" if _sure > 0.0 else "شاشة البداية"
	leave_btn.visible = in_game and not leave.get_connections().is_empty()
	measure_btn.visible = in_game and not measure.get_connections().is_empty()
	result.text = last_measure if last_measure != "" else ("«قيس التلفون» بيقيس دقيقة لعب، وبيكتب ليك سطر واحد ترسلو. و«شاشة البداية» بتحفظ رحلتك أول." if leave_btn.visible else "")
	_info.text = GraphicsSettings.describe()
	_note.text = "كثافة الشجر وتفاصيل الراعي بتتغيّر لما تقفل اللعبة وتفتحها تاني" if GraphicsSettings.needs_restart() else ""

func _process(dt: float) -> void:
	if not visible: return
	if _sure > 0.0:
		_sure -= dt
		if _sure <= 0.0: _refresh()
	_t += dt
	if _t > 1.0: _t = 0.0; _info.text = GraphicsSettings.describe()        # التلقائي ممكن ينزل وإنت فاتحها

func _place() -> void:
	_card.position = ((size - _card.size) * 0.5).round()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _card: _place(); queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.02, 0.01, 0.6))
