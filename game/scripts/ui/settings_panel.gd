class_name SettingsPanel
extends Control
## شاشة الإعدادات زي الرسمات art/ui/design (settings، sound، ctl، camtab، gametab): خمسة أقسام في عمود على الشمال، وكل
## إعداد سطر كامل باسمو. بتطبّق طوالي وبتحفظ براها (GraphicsSettings).
## الاستعمال:  hud.open_settings()   … closed لما تتقفل. وقت اللعب باللمس: pointer_tap(نقطة بمقاس الواجهة).

signal closed
signal teach                             # «دليل اللعب» من الأول
signal lab                               # «ساحة السواقة»: من شاشة البداية بس (core/drive_yard.gd)
signal arrange                           # «رتّب الأزرار»: hud بيفتح ui/pad_editor.gd
signal pad_set                           # الحجم أو اليد اتغيّرو من صفحة التحكم: hud بيحفظ ويرتّب
signal measure                           # «قيس التلفون»: دقيقة لعب ورقم واحد (core/phone_meter.gd)
signal leave                             # «شاشة البداية»: main.gd بيحفظ ويرجع

enum {LOOK, SOUND, CONTROL, CAMERA, GAME}
const PAGES := [["الجرافيك", "screen"], ["الصوت", "horn"], ["التحكم", "pad"], ["الكاميرا", "cam"], ["اللعبة", "camel"]]
const MODE_NAMES := ["تلقائي", "خفيف", "متوسط", "عالي", "أعلى حاجة"]
const LEVELS := ["مقفول", "واطي", "عادي", "عالي"]
## بترتيب GraphicsSettings.CTLS. joy = صورة العصاية (بتترسم)
const CTL_NAMES := ["أسهم", "دركسون", "ميزان", "جويستيك وبنزين", "جويستيك لوحدو"]
const CTL_ICONS := [["al", "ar"], ["wheel"], ["phone"], ["joy", "gas"], ["joy"]]
const SIDE := 232.0
const BLUE := Color("4b9ad0")

var hud: Hud
var in_game := false                     # الرحلة شغالة (hud.open_settings)
var lab_ok := false                      # ساحة السواقة مسموحة هسه
var guide_ok := true                     # دليل اللعب للمشي والإبل، ما للساحة (yard_panel.gd)
var rows := {}                           # اسم ← {show: دالة بترجّع الكلام، next، prev} أو {on: دالة، sw: الزرار}
var last_measure := ""
var measure_btn: Button
var leave_btn: Button
var reset_btns: Array[Button] = []
var teach_btn: Button
var lab_btn: Button
var result: Label
var ask: Ask
var about: Sheet
var _sheet: Sheet
var _pages: Array[Control] = []
var _tabs: Array[Button] = []
var _moto_btns: Array[Button] = []
var _all: Array[Button] = []
var _on: Control                         # الصفحة البنختّ فيها هسه
var _info: Label
var _note: Label
var _at: Rect2                           # مكان المحتوى
var _h := 74.0                           # طول السطر، والخطوة بين سطرين
var _step := 86.0
var _page := 0
var _sure := 0.0                         # ضغطة تانية للتأكيد
var _t := 0.0
var _seen := []                          # [مقاس الشاشة، في رحلة؟، ساحة؟]: لو اتغيّر بنبني من جديد

func _init(h: Hud) -> void:
	hud = h
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP            # ما في لمسة تمر للوراها
	visible = false

func open() -> void:
	visible = true
	_build()
	show_page(0)
	move_to_front()

func close() -> void:
	if not visible: return
	visible = false
	if ask: ask.visible = false
	_shut_about()
	closed.emit()

## زرار الرجوع: السؤال أو «حول اللعبة» أول، وبعدهم الصفحة كلها
func back() -> void:
	if ask and ask.visible: ask.visible = false
	elif about: _shut_about()
	else: close()

func _shut_about() -> void:
	if about: about.visible = false; about.queue_free(); about = null
	if _sheet: _sheet.visible = true

func _build() -> void:
	var vs := hud.root.get_viewport_rect().size
	var now := [vs, hud.SAFE_X, hud.SAFE_Y, in_game, lab_ok, guide_ok]
	if _seen == now: return
	_seen = now
	for c in get_children(): remove_child(c); c.queue_free()
	_pages.clear(); _tabs.clear(); _moto_btns.clear(); _all.clear(); rows.clear(); reset_btns.clear()
	about = null
	_sheet = Sheet.new(vs, Vector2(hud.SAFE_X, hud.SAFE_Y), "الإعدادات", "gear", true)
	_sheet.closed.connect(close)
	add_child(_sheet); _all.append(_sheet.x_btn)
	var r := _sheet.r
	var x := r.position.x + 34.0
	var y := r.position.y + 108.0
	var w := r.size.x - 68.0
	var side := vs.x >= 1250.0
	var tw := (w - 40.0) / 5.0
	for i in PAGES.size():
		var b := UiKit.button(PAGES[i][0], false, 23 if side else (20 if tw >= 140.0 else 17), "card")
		if side or tw >= 140.0: UiKit.icon(b, PAGES[i][1], 32 if side else 26)      # نافذة كمبيوتر ضيقة: الكلام بس
		b.pressed.connect(show_page.bind(i))
		UiKit.put(_sheet, b, Rect2(x, y + i * 88.0, SIDE, 76) if side else Rect2(x + w - tw - i * (tw + 10.0), y, tw, 54))
		_tabs.append(b); _all.append(b)
	if side:
		_sheet.draw.connect(func() -> void: _sheet.draw_rect(Rect2(x + SIDE + 12.0, y - 4.0, 2, r.end.y - y - 10.0), UiKit.LINE))
		x += SIDE + 26.0; w -= SIDE + 26.0
	else: y += 66.0
	_at = Rect2(x, y, w, r.end.y - 16.0 - y)
	_h = 74.0 if side else 66.0
	_step = _h + (12.0 if side else 8.0)
	for i in PAGES.size():
		var pg := Control.new()
		pg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiKit.put(_sheet, pg, _at)
		_pages.append(pg)
	_look(); _sound(); _control(); _camera(); _game()
	ask = Ask.new(vs, "reset", "ترجّع الإعدادات زي الأول؟", "ترتيب أزرارك برضو بيرجع", "لا، خليها", "أيوه، رجّعها")
	ask.yes.connect(func() -> void: GraphicsSettings.reset(); pad_set.emit(); _refresh())
	add_child(ask)
	_all.append_array([ask.no_btn, ask.yes_btn])

# ------------------------------------------------------------------ الأقسام
func _look() -> void:
	_on = _pages[LOOK]
	var G := GraphicsSettings
	var opts := G.fps_options()
	_pick(0, "mode", "screen", "شكل اللعبة", "«تلقائي» بيختار الأنسب لتلفونك", MODE_NAMES, func(i: int) -> void: G.set_mode(G.MODES[i]), func() -> int: return G.MODES.find(G.mode))
	_pick(1, "fps", "clock", "الفريمات في الثانية", "30 بتخلي التلفون بارد والبطارية تطوّل", opts.map(func(f: int) -> String: return "تلقائي" if f == 0 else str(f)), func(i: int) -> void: G.set_fps(int(opts[i])), func() -> int: return opts.find(G.fps))
	_pick(2, "night", "moon", "الليل", "«منوّر» لو الشاشة بتجيك ضلمة", ["عادي", "منوّر"], func(i: int) -> void: G.set_bright_night(i == 1), func() -> int: return int(G.bright_night))
	_pick(3, "crowd", "car", "حركة الشوارع", "«خفيفة» أحسن للتلفون الضعيف", ["خفيفة", "عادية", "زحمة"], func(i: int) -> void: G.set_crowd(i), func() -> int: return G.crowd)
	var y := _step * 4.0 + 6.0
	var bar := Control.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(_on, bar, Rect2(0, y, _at.size.x, 50))
	bar.draw.connect(func() -> void:
		bar.draw_style_box(UiKit.strip(10), Rect2(Vector2.ZERO, bar.size))
		RoundBtn.icon(bar, "phone", Vector2(bar.size.x - 28.0, 25), 28, UiKit.GREEN))
	_info = UiKit.label("", 19, UiKit.GREEN)
	UiKit.seat(bar, _info, Rect2(14, 0, _at.size.x - 66.0, 50))
	_note = UiKit.label("", 16, UiKit.WARN)
	UiKit.seat(_on, _note, Rect2(6, y + 50.0, _at.size.x - 12.0, 26))
	_foot([[_measure_btn(), in_game], [_reset_btn(), true]])

func _measure_btn() -> Button:
	measure_btn = UiKit.icon(UiKit.button("قيس التلفون (دقيقة لعب)", false, 23), "clock", 28)
	measure_btn.pressed.connect(measure.emit)
	return measure_btn

func _reset_btn() -> Button:
	var b := UiKit.icon(UiKit.button("إعادة تعيين الإعدادات", false, 23, "stop"), "reset", 28)
	b.pressed.connect(func() -> void: ask.open("الشكل والصوت والتحكم والكاميرا. رحلاتك ما بيحصل ليها حاجة"))
	reset_btns.append(b)
	return b

func _sound() -> void:
	_on = _pages[SOUND]
	var G := GraphicsSettings
	_switch(0, "sound", "horn", "الصوت كلو", "", func(on: bool) -> void: G.set_mute(not on), func() -> bool: return not G.mute)
	_pick(1, "people", "hand", "أصوات الناس والأماكن", "السوق والقرى والبهايم", LEVELS, func(i: int) -> void: G.set_people_vol(i), func() -> int: return G.people_vol)
	_pick(2, "cars", "car", "أصوات المركبات", "موترك وعربيتك وحركة الشوارع", LEVELS, func(i: int) -> void: G.set_vehicle_vol(i), func() -> int: return G.vehicle_vol)
	if Quality.mobile(): _switch(3, "buzz", "phone", "اهتزاز التلفون", "", func(on: bool) -> void: G.set_buzz(on), func() -> bool: return G.buzz)

## كرت بصورة لكل طريقة سواقة، وتحتها الأسطر
func _control() -> void:
	_on = _pages[CONTROL]
	var G := GraphicsSettings
	var tight := _at.size.y < 500.0
	var up := 26.0 if tight else 30.0
	var ch := 112.0 if tight else 150.0
	UiKit.seat(_on, UiKit.bold(UiKit.label("تحكم الموتر والعربية", 21, UiKit.GOLD)), Rect2(3, -6, _at.size.x - 6.0, up))
	var w := (_at.size.x - 4 * 14.0) / 5.0
	for i in CTL_NAMES.size():
		var b := UiKit.button("", false, 20, "card")
		b.pressed.connect(func() -> void: G.set_moto_ctl(G.CTLS[i]); _refresh())
		b.draw.connect(_draw_ctl.bind(b, i))
		UiKit.put(_on, b, Rect2(_at.size.x - w - i * (w + 14.0), up, w, ch))
		_moto_btns.append(b); _all.append(b)
	var was := [_h, _step]
	var y := up + ch + (10.0 if tight else 18.0)
	_h = 60.0 if tight else 66.0; _step = _h + (7.0 if tight else 10.0)
	_pick(0, "steer", "wheel", "سرعة الدركسون", "", ["هادي", "عادي", "سريع"], func(i: int) -> void: G.set_steer(i), func() -> int: return G.steer, y)
	if Quality.mobile():
		_pick(1, "side", "hand", "عصاية المشي", "اليد البتمشي بيها", ["شمال", "يمين"], func(i: int) -> void: PadLayout.left = i == 1; pad_set.emit(), func() -> int: return int(PadLayout.left), y)
		_pick(2, "size", "plus", "حجم الأزرار", "", ["صغيرة", "وسط", "كبيرة"], func(i: int) -> void: PadLayout.size = PadLayout.SIZES.keys()[i]; pad_set.emit(), func() -> int: return PadLayout.SIZES.keys().find(PadLayout.size), y)
	_h = was[0]; _step = was[1]
	var pad := UiKit.icon(UiKit.button("رتّب الأزرار على يدك", true, 24), "hand", 28)
	pad.pressed.connect(arrange.emit)
	lab_btn = UiKit.icon(UiKit.button("ساحة السواقة", false, 23), "car", 30)
	lab_btn.pressed.connect(lab.emit)
	_foot([[pad, Quality.mobile()], [lab_btn, lab_ok]])

func _camera() -> void:
	_on = _pages[CAMERA]
	var G := GraphicsSettings
	_pick(0, "inside", "view", "منظور العربية", "وانت سايق تقدر تبدّلو بزرار «جوه / برّه»", ["من برّه", "من جوّه"], func(i: int) -> void: G.set_inside(i == 1), func() -> int: return int(G.inside))
	_pick(1, "north", "map", "الخريطة الصغيرة", "«الشمال فوق» لو بتلخبطك وهي بتلف", ["بتلف معاك", "الشمال فوق"], func(i: int) -> void: G.set_north_up(i == 1), func() -> int: return int(G.north_up))

func _game() -> void:
	_on = _pages[GAME]
	var k := 0
	teach_btn = null
	if guide_ok: teach_btn = _go(k, "flag", "دليل اللعب", "بيوريك الخطوات الأولى من جديد", "ابدا من الأول", teach.emit); k += 1
	if in_game: _go(k, "clock", "قيس التلفون", "دقيقة لعب، وبيكتب ليك سطر واحد ترسلو", "ابدا القياس", measure.emit); k += 1
	_go(k, "info", "حول اللعبة", "النسخة، وحقوق الخريطة والمجسمات والأصوات", "افتح", _open_about); k += 1
	result = UiKit.label("", 18, UiKit.GREEN)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.custom_minimum_size.x = _at.size.x - 12.0
	UiKit.put(_on, result, Rect2(6, k * _step + 2.0, _at.size.x - 12.0, 70))
	leave_btn = UiKit.icon(UiKit.button("احفظ وارجع لشاشة البداية", true, 24), "home", 30)
	leave_btn.pressed.connect(func() -> void:
		if _sure > 0.0: leave.emit(); return
		_sure = 4.0; _refresh())
	_foot([[leave_btn, in_game and not leave.get_connections().is_empty()], [_reset_btn(), true]])

func _open_about() -> void:
	about = hud.menu.about_sheet()
	about.closed.connect(_shut_about)
	add_child(about); move_child(ask, -1)
	_sheet.visible = false

# ------------------------------------------------------------------ الأسطر
## كرت السطر: أيقونة، اسم، وتحتو كلام صغير. اللي على الشمال بيركّبو _pick و_switch و_go
func _row(k: int, ic: String, title: String, sub: String, room: float, top: float) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(_on, c, Rect2(0, top + k * _step, _at.size.x, _h))
	c.draw.connect(func() -> void:
		var s := c.size
		c.draw_style_box(UiKit.card(), Rect2(Vector2.ZERO, s))
		RoundBtn.icon(c, ic, Vector2(s.x - 34.0, s.y * 0.5), 34, UiKit.GOLD)
		var r := Rect2(room + 24.0, 0, s.x - room - 24.0 - 64.0, s.y)
		Pages.word(c, 700, r, s.y * 0.5 if sub == "" else s.y * 0.5 - 13.0, title, 23, UiKit.SAND)
		if sub != "": Pages.word(c, 600, r, s.y * 0.5 + 16.0, sub, 16, UiKit.DUST))
	return c

## سهمين والاختيار بيناتهم. السهم الشمال = الجاي، زي القراية
func _pick(k: int, key: String, ic: String, title: String, sub: String, names: Array, pick: Callable, now: Callable, top := 0.0) -> void:
	var vw := clampf(_at.size.x * 0.19, 150.0, 232.0)
	var c := _row(k, ic, title, sub, 14.0 + 58.0 * 2.0 + vw, top)
	var y := (_h - 52.0) * 0.5
	var show := func() -> String: return names[maxi(int(now.call()), 0)]
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(14.0 + 56.0, y, vw + 4.0, 52), UiKit.FILL)
		c.draw_rect(Rect2(14.0 + 56.0, y + 3.0, vw + 4.0, 46), UiKit.DARK)
		Pages.word(c, 800, Rect2(14.0 + 62.0, 0, vw - 8.0, 1), c.size.y * 0.5, show.call(), 22, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER))
	var out := {"show": show}
	for s: int in [1, -1]:
		var b := UiKit.icon(UiKit.button("", false, 22, "card"), "lt" if s > 0 else "gt", 24)
		b.pressed.connect(func() -> void: pick.call(posmod(int(now.call()) + s, names.size())); _refresh())
		UiKit.put(c, b, Rect2(14.0 if s > 0 else 14.0 + 58.0 + vw, y, 58, 52))
		_all.append(b); out["next" if s > 0 else "prev"] = b
	rows[key] = out

## مفتاح: أزرق = شغال
func _switch(k: int, key: String, ic: String, title: String, sub: String, pick: Callable, now: Callable) -> void:
	var c := _row(k, ic, title, sub, 120.0, 0.0)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: pick.call(not now.call()); _refresh())
	UiKit.put(c, b, Rect2(4, 4, 116, _h - 8.0))
	b.draw.connect(func() -> void:
		var on: bool = now.call()
		var m := b.size * 0.5
		RoundBtn.pill(b, Rect2(m.x - 46.0, m.y - 21.0, 92, 42), UiKit.FILL)
		RoundBtn.pill(b, Rect2(m.x - 43.0, m.y - 18.0, 86, 36), BLUE if on else UiKit.DARK)
		RoundBtn.dot(b, m + Vector2(25.0 if on else -25.0, 0), 15.0, Color("fff8e8") if on else UiKit.DUST))
	_all.append(b)
	rows[key] = {"on": now, "sw": b}

func _go(k: int, ic: String, title: String, sub: String, text: String, f: Callable) -> Button:
	var c := _row(k, ic, title, sub, 230.0, 0.0)
	var b := UiKit.button(text, false, 21)
	b.pressed.connect(f)
	UiKit.put(c, b, Rect2(14, (_h - 52.0) * 0.5, 216, 50))
	_all.append(b)
	return b

## زراير القاع: نص نص، [الزرار، ظاهر؟]. المخفي بيخلّي مكانو للبعدو
func _foot(list: Array) -> void:
	var w := (_at.size.x - 12.0) * 0.5
	var i := 0
	for e: Array in list:
		if w < 340.0: e[0].add_theme_font_size_override("font_size", 17)
		UiKit.put(_on, e[0], Rect2(_at.size.x - w - i * (w + 12.0), _at.size.y - 80.0, w, 68))
		e[0].visible = e[1]
		_all.append(e[0]); i += int(e[1])

func _draw_ctl(b: Button, i: int) -> void:
	var look: Array = UiKit.KINDS[b.get_meta("kind")]
	var icons: Array = CTL_ICONS[i]
	var y := b.size.y * 0.41
	var gap := minf(66.0, b.size.x * 0.4)
	var d := minf(56.0, gap * 0.92) if icons.size() > 1 else 56.0
	var x := b.size.x * 0.5 - (icons.size() - 1) * gap * 0.5
	for ic: String in icons:
		if ic == "joy": RoundBtn.disc(b, Vector2(x, y), d * 0.5, look[0], look[3], 5.0, 0.0); RoundBtn.dot(b, Vector2(x, y), d * 0.21, look[3])
		else: RoundBtn.icon(b, ic, Vector2(x, y), d, look[3])
		x += gap
	Pages.word(b, 800, Rect2(6, 0, b.size.x - 12.0, 1), b.size.y - 24.0, CTL_NAMES[i], 20, look[3], HORIZONTAL_ALIGNMENT_CENTER)

# ------------------------------------------------------------------ الحركة
func show_page(i: int) -> void:
	_page = i
	for k in _pages.size():
		_pages[k].visible = k == i
		UiKit.style(_tabs[k], k == i, "card")
	_sure = 0.0
	_refresh()

## لمسة من hud وقت اللعب. p بمقاس الواجهة (ارتفاع 720). بترجّع true لو ضغطت زرار.
func pointer_tap(p: Vector2) -> bool:
	if not is_visible_in_tree(): return false
	for b: Button in ([ask.no_btn, ask.yes_btn] if ask.visible else ([about.x_btn] if about else _all)):
		if b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(p):
			b.pressed.emit()
			return true
	return false

func _refresh() -> void:
	if _pages.is_empty(): return
	for i in _moto_btns.size(): UiKit.style(_moto_btns[i], GraphicsSettings.CTLS[i] == GraphicsSettings.moto_ctl, "card"); _moto_btns[i].queue_redraw()
	for k: String in rows:
		var e: Dictionary = rows[k]
		if e.has("sw"): e["sw"].queue_redraw()
		else: (e["next"].get_parent() as Control).queue_redraw()
	UiKit.say(leave_btn, "أكيد؟ اضغط تاني" if _sure > 0.0 else "احفظ وارجع لشاشة البداية")
	UiKit.style(leave_btn, _sure <= 0.0, "stop")
	result.text = last_measure
	_tell()

func _tell() -> void:
	_info.text = GraphicsSettings.describe()
	UiKit.fit(_info, _at.size.x - 66.0, 13)
	_note.text = "كثافة الشجر وتفاصيل الراعي بتتغيّر لما تقفل اللعبة وتفتحها تاني" if GraphicsSettings.needs_restart() else ""

func _process(dt: float) -> void:
	if not visible: return
	if _sure > 0.0:
		_sure -= dt
		if _sure <= 0.0: _refresh()
	_t += dt
	if _t > 1.0: _t = 0.0; _tell()        # التلقائي ممكن ينزل وإنت فاتحها

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and hud and visible:
		_build(); show_page(_page)
