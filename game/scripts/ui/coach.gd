class_name Coach
extends Control
## دليل أول مرة: 5 خطوات قصيرة في كرت فوق، ودايرة بتنبض حوالين الزرار المقصود، وزرار «تخطّي».
## ما بيوقّف اللعب وما بيمنع أي زرار. أي خطوة عملتها براك بتتحسب، حتى لو ما كان دورها.
## الحالة في life.coach = {on, done}. والعارفو مرة ما بيجيهو تاني (GraphicsSettings.coached)، إلا من الإعدادات.

const STEPS := ["walk", "ride", "name", "call", "job"]
const TITLE := {"walk": "امشي شوية", "ride": "اركب جملك", "name": "سمّي جملك", "call": "نادي جملك", "job": "شيل أمانة"}
const SIZE := Vector2(520, 146)

var hud: Hud
var skip: Button
var _ring := Control.new()
var _title: Label
var _text: Label
var count := ""                          # «1 من 5»، وفاضي في الكرت الأخير
var _t := 0.0
var _pulse := 0.0
var _walked := 0.0
var _from := Vector2.INF
var _shown := ""                         # الخطوة المعروضة
var _bye := 0.0                          # الكرت الأخير
var _r := 0.0

func _init(h: Hud) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	visible = false
	draw.connect(_paint)
	_title = UiKit.bold(UiKit.label("", 27, UiKit.GOLD), 900)
	_text = UiKit.label("", 19)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_text.add_theme_constant_override("line_spacing", -9)
	add_child(_title); add_child(_text)
	skip = UiKit.tight(UiKit.button("تخطّي", false, 19))
	skip.pressed.connect(stop)
	if h.touch: skip.mouse_filter = Control.MOUSE_FILTER_IGNORE          # hud._press
	add_child(skip)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(func() -> void:
		_ring.draw_arc(Vector2.ZERO, _r, 0, TAU, 56, UiKit.DEEP, 9.0, true)
		_ring.draw_arc(Vector2.ZERO, _r, 0, TAU, 56, UiKit.GOLD, 5.0, true))

func ring() -> Control: return _ring

func st() -> Dictionary: return hud.life.d()["coach"]
func on() -> bool: return hud.life != null and st()["on"]

static func fix(v: Variant) -> Dictionary:
	var r := SaveGame._dict(v)
	var done := []
	if r.get("done") is Array: for s: String in STEPS: if s in r["done"]: done.append(s)
	return {"on": r.get("on") is bool and r["on"] and done.size() < STEPS.size(), "done": done}

func start() -> void:
	hud.life.d()["coach"] = {"on": true, "done": []}
	_walked = 0.0; _from = Vector2.INF; _shown = ""; _bye = 0.0

func stop() -> void:
	st()["on"] = false
	_bye = 0.0
	GraphicsSettings.set_coached(true)
	_show(false)

## اللعبة بتقول: الخطوة دي حصلت
func did(id: String) -> void:
	if not on() or id in st()["done"]: return
	st()["done"].append(id)
	Haptic.tap()
	if st()["done"].size() < STEPS.size(): refresh(); return
	st()["on"] = false
	GraphicsSettings.set_coached(true)
	_bye = 6.0
	_put("كده عرفت الدرب!", "وصّل الأمانة واستلم قروشك. والدليل تلقاهو في الإعدادات لو احتجت ليهو")

# ------------------------------------------------------------------ أي خطوة هسه
func _next() -> String:
	var done: Array = st()["done"]
	var near := _camel_near()
	for s: String in STEPS:
		if s in done: continue
		if s in ["ride", "name", "call"] and not near and not "job" in done: continue      # الإبل بعيدة: الشغل أول
		return s
	return ""

func _camel_near() -> bool:
	if hud.player.ride: return true
	return hud.life.book.mine().any(func(c: Camel) -> bool: return c.rideable and hud.life.book._away(c) < 150.0)

func _process(dt: float) -> void:
	if not hud.started or hud.life == null: _show(false); return
	_bye = maxf(0.0, _bye - dt)
	var open: bool = (on() or _bye > 0.0) and hud.map_mode == 0 and not hud.quick.visible and not hud.top.box.visible and not hud.phone.visible
	_show(open)
	if not open: return
	_pulse += dt
	_ring.modulate.a = 0.68 + 0.32 * sin(_pulse * 4.5)
	if not on(): _ring.visible = false; return
	var p := Vector2(hud.player.pos.x, hud.player.pos.z)
	if _from != Vector2.INF and hud.player.ride == null and not hud.player.on_moto: _walked += minf(p.distance_to(_from), 1.0)
	_from = p
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	if _walked > 6.0: did("walk")
	if hud.player.ride and hud.player.ride.owner_id == "player": did("ride")
	if on(): refresh()

func refresh() -> void:
	var s := _next()
	if s == "": return
	var a := _say_for(s)
	_put(TITLE[s], a[0], "%d من %d" % [st()["done"].size() + 1, STEPS.size()])
	_aim(a[1])

## [الكلام، الزرار المقصود أو null]
func _say_for(s: String) -> Array:
	var t := hud.touch
	var pl: Player = hud.player
	var bk := hud.life.book
	match s:
		"walk": return ["اسحب الدايرة بإصبعك والراعي بيمشي. واسحب باقي الشاشة عشان تتلفّت" if t else "امشي بـ W A S D، ولف الكاميرا بالماوس", hud.joy_draw if t else null]
		"ride":
			if hud.mount_btn.visible and pl.near_camel: return ["اضغط زرار الركوب", hud.mount_btn]
			return ["قرّب من واحد من إبلك، وزرار الركوب بيظهر براهو", null]
		"name": return ["افتح التلفون، وبعدها «إبلي»، واختار جمل، وسمّيهو", hud.phone_btn]
		"call":
			if pl.ride or pl.on_moto: return ["انزل أول، الجمل بيجيك وانت على رجليك", hud.mount_btn]
			if bk.near_call and pl.near_camel == null and not pl.near_moto: return ["اضغط الزرار وصفّر ليهو، بيجيك براهو", hud.mount_btn]
			return ["ابعد شوية من الجمل السمّيتو، وزرار النداء بيظهر", null]
	if hud.life._act == "open": return ["اضغط الزرار، ومن «المشاوير» اختار مشوار توصيل", hud.act_btn]
	return ["امشي لأهلك أو لأي دكان فاتح (الأخضر في الخريطة)، فيهو شغل توصيل", null]

# ------------------------------------------------------------------ الشكل
func _show(v: bool) -> void:
	if visible != v: visible = v
	if not v: _ring.visible = false

func _put(title: String, text: String, n := "") -> void:
	skip.visible = on()
	if _title.text == title and _text.text == text and count == n: return
	count = n
	_title.text = title; _text.text = text
	place()
	queue_redraw()

## تحت اسم المكان، في النص
func place() -> void:
	var vs := hud.root.get_viewport_rect().size
	var w := minf(SIZE.x, vs.x - 2.0 * hud.SAFE_X)
	size = Vector2(w, SIZE.y)
	position = Vector2((vs.x - w) * 0.5, hud.place_lbl.position.y + Toast.H + 10.0).round()
	UiKit.seat(self, _title, Rect2(136, 12, w - 136 - 104, 40))
	_text.custom_minimum_size.x = w - 26 - 104
	UiKit.put(self, _text, Rect2(26, 50, w - 26 - 104, size.y - 56.0))
	UiKit.put(self, skip, Rect2(22, 14, 108, 42))

func _paint() -> void:
	draw_style_box(_box, Rect2(Vector2.ZERO, size))
	var c := Vector2(size.x - 56.0, 54.0)
	RoundBtn.disc(self, c, 36.0, UiKit.FILL, UiKit.GOLD, 3.0, 0.0)
	if count == "": RoundBtn.icon(self, "check", c, 44, UiKit.INK)
	else: Pages.word(self, 900, Rect2(c.x - 32.0, 0, 64, 1), c.y, count, 19, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER)
var _box := UiKit.panel(14)

func _aim(b: Control) -> void:
	_ring.visible = b != null and b.is_visible_in_tree()
	if not _ring.visible: return
	var c := hud._joy_rest() if b == hud.joy_draw else b.get_global_rect().get_center()
	var r := Hud.JOY_R + 9.0 if b == hud.joy_draw else b.size.x * 0.5 + 9.0
	if _ring.position != c: _ring.position = c
	if r != _r: _r = r; _ring.queue_redraw()
