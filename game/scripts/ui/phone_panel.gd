class_name PhonePanel
extends Pages
## التلفون: مكان زرار المحفظة (art/ui/design: ph_*). جسم تلفون عادي على اليمين والدنيا باينة جنبو، وفيهو 8 تطبيقات.
## ما فيهو حاجة من راسنا: كل رقم من core/living.gd وأخواتو، والرسايل هي حالتك هسه (ما مخزونة).

const SIZE := Vector2(424, 696)
const IN := Rect2(14, 14, 396, 668)      # الشاشة جوه الإطار
const LW := 372.0
const BAR := 34.0                        # شريط الساعة فوق
const HEAD := 58.0
const NAV := 56.0
## التطبيق ← [الاسم، الأيقونة، اللون، لون الأيقونة]
const APPS := {
	"wallet": ["المحفظة", "wallet", UiKit.FILL, UiKit.INK], "own": ["أملاكي", "home", UiKit.CLAY, UiKit.SAND], "herd": ["إبلي", "camel", Color("8c5a2c"), UiKit.SAND],
	"gear": ["حاجاتي", "robe", UiKit.LEAF, UiKit.SAND], "job": ["مشواري", "sack", UiKit.DUST, UiKit.INK], "map": ["الخريطة", "map", Color("2f6f9e"), UiKit.SAND],
	"calls": ["الاتصالات", "call", Color("3f7a34"), UiKit.SAND], "news": ["الرسائل", "talk", Color("22406e"), UiKit.SAND],
}
const TITLES := {"grove": "جنينتك", "store": "مخزنك", "call": "مكالمة"}

var app := ""                            # "" = الشاشة الأولى
var _seg := 0
var _call := []                          # [الجنينة، offer أو bid]
var _trail := []                         # للرجوع
var _shell := Control.new()
var _scroll := ScrollContainer.new()
var _note: Label
var _note_bg := Panel.new()
var _wall: Texture2D
var _was := {}                           # حاجات شاشة اللعب الاختفت ← كانت ظاهرة؟
var _nav: Array[Button] = []
var _round := StyleBoxFlat.new()

func _init(h: Hud) -> void:
	hud = h
	_m = [60.0, 40.0, 18, 14, 16]
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_shell.size = SIZE
	_shell.mouse_filter = Control.MOUSE_FILTER_STOP      # جسم التلفون ما بيقفل
	_shell.draw.connect(_draw_shell)
	add_child(_shell)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 10
	_scroll.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_shell.add_child(_scroll)
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_body)
	var bar := _scroll.get_v_scroll_bar()
	for k: String in ["scroll", "scroll_focus"]: bar.add_theme_stylebox_override(k, _bar_box(UiKit.DARK))
	for k: String in ["grabber", "grabber_highlight", "grabber_pressed"]: bar.add_theme_stylebox_override(k, _bar_box(UiKit.FILL))
	_note_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_bg.add_theme_stylebox_override("panel", UiKit.box(UiKit.DARK, UiKit.FILL, 10))
	_shell.add_child(_note_bg)
	_note = UiKit.label("", 17, UiKit.WARN, HORIZONTAL_ALIGNMENT_CENTER)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_bg.add_child(_note)
	for e: Array in [["x", 26.0, close], ["home", 162.0, home], ["gt", 298.0, back]]:      # زي أي تلفون: قفل، الأولى، رجوع
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.flat = true
		b.set_meta("says", "nav_" + str(e[0]))
		b.pressed.connect(e[2])
		b.draw.connect(func() -> void: RoundBtn.icon(b, e[0], b.size * 0.5, 30.0 if e[0] == "home" else 25.0, Color.WHITE if b.is_pressed() else (UiKit.GOLD if e[0] == "home" else UiKit.SAND)))
		UiKit.put(_shell, b, Rect2(e[1], IN.end.y - NAV + 2.0, 100, NAV - 4.0))
		_nav.append(b)

static func _bar_box(col: Color) -> StyleBoxFlat:
	var s := UiKit.box(col, Color.TRANSPARENT, 3)
	s.content_margin_left = 3; s.content_margin_right = 3; s.content_margin_top = 14; s.content_margin_bottom = 14
	return s

# ------------------------------------------------------------------ فتح وقفل وتنقّل
func open(at := "") -> void:
	_trail.clear()
	app = at; pick = -1; page = 0; _seg = 0; _sure = -1; _naming = false; station = {}
	if not visible: _cover(true)
	visible = true
	move_to_front()
	_place()
	_say("")
	_enter()

func close() -> void:
	if not visible: return
	visible = false
	DisplayServer.virtual_keyboard_hide()
	_cover(false)
	clear_body()
	_wall = null; drop_pics()

## أزرار اللعب والخريطة الصغيرة بيختفو والتلفون فاتح
func _cover(on: bool) -> void:
	if on:
		_was.clear()
		for c: Control in [hud.skin, hud.joy_draw, hud.minimap, hud.top.clock, hud.place_lbl]: _was[c] = c.visible; c.visible = false
	else:
		for c: Control in _was: c.visible = _was[c]
		_was.clear()

func go(to: String, seen := "", call := []) -> void:
	if to == "map": close(); hud.open_map(); return
	_trail.append([app, pick, _seen, _seg, _call])
	app = to; pick = -1; _seg = 0; _seen = seen; _call = call; _moving = false
	_enter()

func home() -> void:
	_trail.clear(); app = ""; pick = -1; _naming = false
	_enter()

func back() -> void:
	if _naming: _name_back(); return
	if _moving: _moving = false; _enter(); return
	if _trail.is_empty(): 
		if app == "": close()
		else: home()
		return
	var t: Array = _trail.pop_back()
	app = t[0]; pick = t[1]; _seen = t[2]; _seg = t[3]; _call = t[4]
	_enter()

func _enter() -> void:
	_sure = -1
	_say("")
	refresh()
	_scroll.scroll_vertical = 0

func _open_one(uid: int) -> void:
	_trail.append([app, pick, _seen, _seg, _call])
	pick = uid; _naming = false
	_enter()
func _look_at(id: String) -> void: go("grove", id)
func _look_store(id: String) -> void: go("store", id)
func _left_store() -> void: back()
func _sold_land(_id: String) -> void: back()

## مكالمة: id فاضي = الأولى المستنية
func ring_up(id := "") -> void:
	var all := MangoTrade.calls()
	if all.is_empty(): open("calls"); return
	if not visible: open("calls")
	var at: Array = all[0]
	for c: Array in all: if c[0] == id: at = c; break
	go("call", "", at)

func _say(t: String, good := false) -> void:
	_note.text = t
	_note.add_theme_color_override("font_color", UiKit.GREEN if good else UiKit.WARN)
	_note_bg.visible = t != ""
	_seat()

func _place() -> void:
	var vs := hud.root.get_viewport_rect().size
	_shell.position = Vector2(vs.x - hud.SAFE_X - 20.0 - SIZE.x, (vs.y - SIZE.y) * 0.5).round()
func _notification(what: int) -> void: if what == NOTIFICATION_RESIZED and hud and visible: _place()

## جوه الشاشة: الأولى والمكالمة من غير عنوان. رسالة تحت: القايمة بتقصر عشان ما تتغطى
func _seat() -> void:
	var top := IN.position.y + BAR + (HEAD if _titled() else 0.0)
	var low := IN.end.y - NAV
	if _note_bg.visible:
		var two := wide(600, _note.text, 17) > LW - 30.0
		_note_bg.position = Vector2(IN.position.x + 12.0, low - (66.0 if two else 44.0)); _note_bg.size = Vector2(LW, 60 if two else 38)
		_note.position = Vector2(8, -4 if two else 0); _note.size = Vector2(LW - 16.0, 66 if two else 38)
		low = _note_bg.position.y - 4.0
	_scroll.position = Vector2(IN.position.x + 12.0, top); _scroll.size = Vector2(LW + 11.0, low - top)
func _titled() -> bool: return app != "" and app != "call"

## الضغط برّه التلفون بيقفلو
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: accept_event(); close()

# ------------------------------------------------------------------ الجسم
func _draw_shell() -> void:
	var c := _shell
	var s := _round
	s.set_corner_radius_all(44); s.bg_color = Color("0a0d14"); s.border_color = Color("c9a15a"); s.set_border_width_all(3); s.shadow_color = UiKit.DEEP; s.shadow_size = 4
	c.draw_style_box(s, Rect2(Vector2.ZERO, SIZE))
	c.draw_style_box(_part(UiKit.NAVY, 32, 32), IN)
	if app == "":
		if _wall == null: _wall = load("res://assets/ui/phone_wall.jpg")
		c.draw_texture_rect(_wall, Rect2(IN.position.x, IN.position.y + BAR, IN.size.x, IN.size.y - BAR - NAV), false)
	c.draw_style_box(_part(UiKit.DARK, 32, 0), Rect2(IN.position, Vector2(IN.size.x, BAR)))
	c.draw_style_box(_part(UiKit.DARK, 0, 32), Rect2(IN.position.x, IN.end.y - NAV, IN.size.x, NAV))
	c.draw_rect(Rect2(IN.position.x, IN.end.y - NAV, IN.size.x, 2), UiKit.LINE)
	RoundBtn.pill(c, Rect2(SIZE.x * 0.5 - 34.0, IN.position.y + 8.0, 68, 18), Color.BLACK)
	word(c, 800, Rect2(IN.position.x + 24.0, 0, 110, 1), IN.position.y + 17.0, WorldClock.clock_text().get_slice(" ", 0), 17, UiKit.SAND, HORIZONTAL_ALIGNMENT_LEFT)
	word(c, 600, Rect2(IN.end.x - 164.0, 0, 142, 1), IN.position.y + 17.0, WorldClock.date_text(), 15, UiKit.SAND)
	if not _titled(): return
	c.draw_rect(Rect2(IN.position.x, IN.position.y + BAR, IN.size.x, HEAD), UiKit.CARD)
	c.draw_rect(Rect2(IN.position.x, IN.position.y + BAR + HEAD - 2.0, IN.size.x, 2), UiKit.FILL)
	var y := IN.position.y + BAR + HEAD * 0.5 - 1.0
	RoundBtn.icon(c, _icon(), Vector2(IN.end.x - 34.0, y), 30, UiKit.GOLD)
	word(c, 900, Rect2(IN.position.x + 18.0, 0, IN.size.x - 80.0, 1), y, _title(), 25, UiKit.GOLD)

static var _parts := {}
static func _part(col: Color, top: int, low: int) -> StyleBoxFlat:
	var k := "%s/%d/%d" % [col, top, low]
	if not _parts.has(k):
		var s := UiKit.box(col)
		s.corner_radius_top_left = top; s.corner_radius_top_right = top; s.corner_radius_bottom_left = low; s.corner_radius_bottom_right = low
		_parts[k] = s
	return _parts[k]

func _icon() -> String: return "mango" if app == "grove" else "box" if app == "store" else str(APPS[app][1])
func _title() -> String:
	if app == "herd":
		var c := life.book.find(pick) if pick >= 0 else null
		return life.book.called(c) if c else "إبلي • %d راس" % life.book.mine().size()
	if app == "grove" and Groves.owned(_seen): return Groves.title(_seen)
	if app == "store" and _seen != "": return Stores.of(_seen)["name"]
	return TITLES[app] if TITLES.has(app) else str(APPS[app][0])

# ------------------------------------------------------------------ الصفحات
var _end := 0.0                          # آخر حاجة في الصفحة
func refresh() -> void:
	clear_body()
	_body.size.x = LW
	_seat()
	_end = 0.0
	match app:
		"": _home()
		"wallet": _wallet()
		"own": _own()
		"herd": _herd()
		"gear": _gear()
		"job": _job()
		"calls": _calls()
		"news": _news()
		"grove": _grove()
		"store": _store()
		"call": _ring()
	for c: Control in _body.find_children("*", "Button", true, false): if c.mouse_filter == Control.MOUSE_FILTER_STOP: c.mouse_filter = Control.MOUSE_FILTER_PASS      # السحب فوق الزراير بيحرّك القايمة
	_body.custom_minimum_size = Vector2(LW, _end + (12.0 if _titled() else 0.0))
	_body.size = _body.custom_minimum_size
	_scroll.queue_sort()
	_shell.queue_redraw()

func item(y: float, ic: String, a: String, b: String, side: String, f: Callable, o := {}) -> Button:
	var n := super(y, ic, a, b, side, f, o)
	_end = maxf(_end, y + n.size.y)
	return n
func _rows(y: float, list: Array) -> float:
	for e: Array in list:
		var col: Array = {"home": [UiKit.CLAY, UiKit.SAND], "ride": [BLUE, UiKit.SAND], "grove": [UiKit.LEAF, UiKit.SAND], "store": [UiKit.BROWN, UiKit.SAND]}.get(e[5], [UiKit.FILL, UiKit.INK])
		item(y, e[0], e[1], e[2], e[3], e[4], {"c": col[0], "k": col[1]}); y += 66.0
	return y
func _segs(list: Array) -> void:
	var w := (LW - (list.size() - 1) * 8.0) / list.size()
	for i in list.size(): btn(list[i], Rect2(LW - w - i * (w + 8.0), 12, w, 40), func() -> void: _seg = i; _enter(), "gold" if i == _seg else "card", "", 18)
func _empty(y: float, ic: String, a: String, b := "") -> void:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(_body, box, Rect2(0, y, LW, 190))
	box.draw.connect(func() -> void:
		RoundBtn.disc(box, Vector2(LW * 0.5, 58), 44, UiKit.CARD, UiKit.LINE, 2.0, 0.0)
		RoundBtn.icon(box, ic, Vector2(LW * 0.5, 58), 48, UiKit.DUST)
		word(box, 800, Rect2(6, 0, LW - 12, 1), 128, a, 20, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
		word(box, 600, Rect2(6, 0, LW - 12, 1), 160, b, 16, UiKit.DUST, HORIZONTAL_ALIGNMENT_CENTER))
	_end = maxf(_end, y + 190.0)

func _home() -> void:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(_body, c, Rect2(0, 0, LW, 578))
	var lg: Array = life.d()["log"]
	c.draw.connect(func() -> void:
		c.draw_style_box(_chip(UiKit.DARK, true), Rect2(0, 18, LW, 112))
		word(c, 700, Rect2(16, 0, LW - 32, 1), 40, "رصيدك", 17, UiKit.DUST)
		word(c, 900, Rect2(16, 0, LW - 32, 1), 72, UiKit.num(life.money()) + " جنيه", 35, UiKit.GOLD)
		word(c, 600, Rect2(16, 0, LW - 32, 1), 109, "آخر حركة: %s %s • %s" % ["دخل" if lg[0]["n"] > 0 else "طلع", UiKit.num(absi(lg[0]["n"])), lg[0]["what"]] if not lg.is_empty() else "لسه ما في حركة", 15, UiKit.SAND)
		c.draw_style_box(_chip(UiKit.DARK, true), Rect2(0, 454, LW, 114)))
	var urgent := news().filter(func(n: Array) -> bool: return n[4]).size()
	var badge := {"calls": MangoTrade.calls().size(), "news": urgent}
	var i := 0
	for k: String in APPS:
		var r := Rect2(LW - (i % 3 + 1) * 124.0 + 18.0, 158.0 + (i / 3) * 146.0, 88, 88) if i < 6 else Rect2(LW * 0.5 + (50.0 if i == 6 else -120.0), 464, 70, 70)
		_app(k, r, badge.get(k, 0)); i += 1
	_end = 570.0

func _app(k: String, r: Rect2, n: int) -> void:
	var a: Array = APPS[k]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE; b.flat = true
	b.set_meta("says", a[0])
	b.pressed.connect(go.bind(k))
	UiKit.put(_body, b, Rect2(r.position - Vector2(16, 4), r.size + Vector2(32, 40)))
	b.draw.connect(func() -> void:
		var at := Rect2(Vector2(16, 4), r.size)
		var on := b.is_pressed()
		if on: at = at.grow(-4.0)
		var q := r.size.x * 0.24
		RoundBtn.plate(b, at.grow(4.0), q + 4.0, UiKit.DEEP)
		RoundBtn.plate(b, at.grow(2.0), q + 2.0, Color("f3e3bc"))
		RoundBtn.plate(b, at, q, a[2])
		RoundBtn.icon(b, a[1], at.get_center(), r.size.x * 0.58, a[3])
		var fs := 18 if r.size.x > 80.0 else 17
		var x := (b.size.x - wide(800, a[0], fs)) * 0.5
		var y := at.end.y + 25.0
		if r.size.x > 80.0: b.draw_string_outline(UiKit.font(800), Vector2(x, y), a[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, UiKit.DARK)
		b.draw_string(UiKit.font(800), Vector2(x, y), a[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		if n <= 0: return
		RoundBtn.disc(b, Vector2(at.end.x - 3.0, at.position.y + 6.0), 14, UiKit.RED, UiKit.SAND, 2.0, 0.0)
		word(b, 900, Rect2(at.end.x - 17.0, 0, 28, 1), at.position.y + 6.0, str(n), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))

func _wallet() -> void:
	var p := Control.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(_body, p, Rect2(0, 12, LW, 88))
	p.draw.connect(func() -> void:
		RoundBtn.plate(p, Rect2(Vector2.ZERO, p.size), 14, UiKit.FILL)
		RoundBtn.icon(p, "coin", Vector2(44, 44), 48, Color("7a5218"))
		word(p, 800, Rect2(16, 0, LW - 32, 1), 22, "رصيدك", 18, UiKit.INK)
		word(p, 900, Rect2(80, 0, LW - 96, 1), 58, UiKit.num(life.money()) + " جنيه", 36, UiKit.INK))
	var w := (LW - 16.0) / 3.0
	for i in 3: btn(["الكل", "دخل", "طلع"][i], Rect2(LW - w - i * (w + 8.0), 112, w, 40), func() -> void: _seg = i; _enter(), "gold" if i == _seg else "card", "", 18)
	var y := 164.0
	for e: Dictionary in life.d()["log"]:
		var inc: bool = e["n"] > 0
		if _seg > 0 and inc != (_seg == 1): continue
		item(y, _log_icon(e["what"]), e["what"], _ago(e["t"]), ("+" if inc else "−") + UiKit.num(absi(e["n"])), Callable(), {"sc": UiKit.LEAF if inc else UiKit.CLAY, "sk": UiKit.SAND}); y += 66.0
	if y < 170.0: _empty(y, "coin", "لسه ما في حركة", "بتلقى شغل في الدكاكين والفرقان والقرى")

static func _ago(t: float) -> String:
	var n := Living.today() - int(t / 24.0)
	return "%s • الساعة %s" % ["الليلة" if n <= 0 else ("أمس" if n == 1 else "قبل " + HerdBook.count(n, "يوم", "يومين", "أيام", "يوم")), WorldClock.text_at(t)]

static func _log_icon(t: String) -> String:
	for e: Array in [["توصيل", "sack"], ["أمانة", "sack"], ["كرتونة", "mango"], ["مانجو", "mango"], ["كراتين", "mango"], ["عمال", "hand"], ["عامل", "hand"], ["محصول", "mango"], ["أرض", "mango"], ["جنينة", "mango"], ["ناقة", "camel"], ["جمل", "camel"], ["حوار", "camel"], ["لبن", "milk"], ["شاي", "tea"], ["موية", "drop"], ["فول", "food"], ["كسرة", "food"], ["زاد", "food"], ["بيت", "home"], ["بوفالة", "car"], ["ركاب", "car"], ["أجرة", "car"], ["لوري", "car"], ["لبس", "robe"], ["موتر", "moto"], ["جرس", "bell"], ["زينة", "star"]]: if t.contains(e[0]): return e[1]
	return "sack"

func _own() -> void:
	_segs(["عندك", "للبيع"])
	var y := 62.0
	var list := owned_rows() if _seg == 0 else sale_rows() + grove_sale_rows(4) + store_sale_rows(8)
	for g: Array in [["home", "البيوت"], ["ride", "العربات والمواتر"], ["grove", "الجناين"], ["store", "المخازن"]]:
		var some := list.filter(func(e: Array) -> bool: return e[5] == g[0])
		if some.is_empty(): continue
		head(y, g[1]); y = _rows(y + 30.0, some) + 4.0
	text(y, "اضغط «ورّيني» والخريطة بتوريك الدرب" if _seg == 0 else "اضغط على أي واحد نورّيك الدرب ليهو", UiKit.DUST, 16)
	_end = y + 32.0

func _herd() -> void:
	var c := life.book.find(pick) if pick >= 0 else null
	if c: _one(c); return
	pick = -1
	var w := (LW - 10.0) * 0.5
	var i := 0
	for m: BishariCamel in life.book.mine():
		camel_card(Rect2(w + 10.0 if i % 2 == 0 else 0.0, 12.0 + (i / 2) * 158.0, w, 150), m, _open_one.bind(m.uid), 18); i += 1
	_end = 12.0 + ceilf(i / 2.0) * 158.0
	if i == 0: _empty(12, "camel", "ما عندك إبل هسه", "تلقاها في سوق المواشي")

func _one(c: BishariCamel) -> void:
	if _naming:
		var y1 := name_form(c, 0.0, 14.0, LW, 2)
		btn("رجوع", Rect2(0, y1 + 6.0, LW, 50), _name_back); _end = y1 + 60.0
		return
	var pic := plate(Rect2(0, 12, LW, 196), true)
	pic.draw.connect(func() -> void: camel_pic(pic, Rect2(4, 4, LW - 8, 188), c.hide_name, false, c.build_name == "Calf"))
	var y := 216.0
	for f: Array in camel_facts(c):
		var r := Control.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiKit.put(_body, r, Rect2(0, y, LW, 40))
		r.draw.connect(func() -> void:
			RoundBtn.plate(r, Rect2(0, 0, LW, 40), 9, UiKit.CARD)
			RoundBtn.icon(r, f[0], Vector2(LW - 24, 20), 23, UiKit.GOLD)
			word(r, 700, Rect2(10, 0, LW - 56, 1), 20, f[1], 17, UiKit.SAND))
		y += 45.0
	y += 4.0
	var acts := camel_acts(c)
	var w := (LW - 10.0) * 0.5
	var i := 0
	for a: Array in acts:
		if i == 0: btn(a[0], Rect2(0, y, LW, 52), a[1], a[2], a[3], 21, a[4]); y += 60.0
		else:
			var last := i == acts.size() - 1 and i % 2 == 1
			btn(a[0], Rect2(0.0 if last or i % 2 == 0 else w + 10.0, y, LW if last else w, 50), a[1], a[2], a[3], 18, a[4])
			if last or i % 2 == 0: y += 58.0
		i += 1
	text(y, "البيع في سوق المواشي", UiKit.DUST, 15, 26.0)
	_end = y + 26.0

func _gear() -> void:
	head(10, "الزاد المعاك")
	var w := (LW - 16.0) / 3.0
	var i := 0
	for id: String in BAG:
		var n := life.bag(id)
		var r := Rect2(LW - w - i * (w + 8.0), 40, w, 132)
		var p := plate(r)
		var g: Array = BAG[id]
		p.draw.connect(func() -> void:
			RoundBtn.dot(p, Vector2(w * 0.5, 34), 25, Color(g[3]) if n > 0 else UiKit.OFF)
			RoundBtn.icon(p, g[2], Vector2(w * 0.5, 34), 31, UiKit.INK if id == "milk" and n > 0 else UiKit.SAND)
			word(p, 800, Rect2(4, 0, w - 8, 1), 72, "%s • %d" % [g[0], n], 17, UiKit.SAND if n > 0 else UiKit.MUTE, HORIZONTAL_ALIGNMENT_CENTER))
		btn(g[1], Rect2(r.position.x + 8, 40 + 88, w - 16, 36), _use.bind(id), "gold", "", 17, n > 0); i += 1
	head(182, "زينة الجمل (بتبان لما تركبو)")
	for k in 2:
		var it: Dictionary = Gear.ITEMS[k]
		item(212.0 + k * 66.0, it["icon"], it["name"], "", gear_side(it), _gear_tap.bind(it))
	var y := _colors(348, "لون التيشيرت" if hud.player.hero == "young_man" else "لون الجلابية", "robe")
	y = _colors(y, "لون الموتر", "moto")
	text(y, "الشرا من أي دكان، وعندك بتبدّلو من هنا", UiKit.DUST, 16, 26.0)
	_end = y + 26.0

func _colors(y: float, t: String, slot: String) -> float:
	var g := life.gear
	var list := gear_colors(slot)
	var now: String = g.st()[slot]
	for it: Dictionary in list: if it["id"] == now: t += ": " + it["name"]
	head(y, t)
	var i := 0
	for it: Dictionary in list:
		var own: bool = it["id"] == "" or g.has(it["id"])
		var on: bool = now == it["id"]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE; b.flat = true
		b.set_meta("says", it["name"])
		b.pressed.connect(_gear_tap.bind(it))
		UiKit.put(_body, b, Rect2(LW - 70.0 - i * 75.0, y + 30.0, 70, 84))
		b.draw.connect(func() -> void:
			RoundBtn.disc(b, Vector2(35, 30), 27, Color(it["col"]), UiKit.GOLD if on else (UiKit.LINE if own else UiKit.OFF), 5.0 if on else 2.5, 0.0)
			if on: RoundBtn.icon(b, "check", Vector2(35, 30), 26, UiKit.INK if Color(it["col"]).get_luminance() > 0.45 else Color.WHITE)
			word(b, 700, Rect2(0, 0, 70, 1), 70, "لابسو" if on and slot == "robe" else ("شغّال" if on else ("عندك" if own else "%s جنيه" % UiKit.num(it["price"]))), 14, UiKit.GREEN if on else (UiKit.SAND if own else UiKit.DUST), HORIZONTAL_ALIGNMENT_CENTER))
		i += 1
	return y + 120.0

func _job() -> void:
	var y := 12.0
	for j: Dictionary in jobs_now():
		var p := plate(Rect2(0, y, LW, 196), true)
		p.draw.connect(func() -> void:
			RoundBtn.dot(p, Vector2(LW - 38, 40), 24, UiKit.FILL); RoundBtn.icon(p, j["ic"], Vector2(LW - 38, 40), 30, UiKit.INK)
			word(p, 800, Rect2(14, 0, LW - 90, 1), 24, "الماسكو هسه", 16, UiKit.GOLD)
			word(p, 900, Rect2(14, 0, LW - 90, 1), 56, j["a"], 23, UiKit.SAND)
			word(p, 700, Rect2(14, 0, LW - 28, 1), 98, j["b"], 17, UiKit.WARN if j["bad"] else UiKit.DUST))
		var w := (LW - 34.0) * 0.55
		btn(j["go_t"], Rect2(LW - 12 - w, y + 130, w, 50), j["go"], "gold", "up", 19)
		btn(j["no_t"], Rect2(12, y + 130, LW - 34 - w, 50), j["no"], "stop", "", 18)
		y += 208.0
	if y < 20.0: _empty(y, "sack", "ما ماسك مشوار هسه", "المشاوير في الدكاكين والمواقف والفرقان والقرى")
	else: text(y, "المشاوير الجديدة في الدكاكين والمواقف والفرقان", UiKit.DUST, 16, 28.0); _end = y + 28.0

func _calls() -> void:
	var y := 12.0
	for c: Array in MangoTrade.calls():
		if c[1] in ["store", "agent"]:
			var o: Dictionary = Stores.st()["offer" if c[1] == "store" else "deal"]
			item(y, "call", "تاجر من %s" % Stores.city(o) if c[1] == "store" else "%s، مندوب التاجر" % Stores.agent(o), "داير مانجو %s" % Stores.of(c[0])["name"] if c[1] == "store" else "وصل: %s" % Stores.meet_name(o), "ردّ", go.bind("call", "", c), {"c": UiKit.LEAF, "k": UiKit.SAND}); y += 66.0
			continue
		var g: Dictionary = Groves.mine()[c[0]]
		var offer: bool = c[1] == "offer"
		item(y, "call", "تاجر من %s" % MangoTrade.city(g["offer"]) if offer else "زول داير يشتري أرضك", ("داير مانجو %s" % Groves.title(c[0])) if offer else "بيدفع %s جنيه" % UiKit.num(g["bid"]["p"]), "ردّ", func() -> void: go("call", "", c), {"c": UiKit.LEAF, "k": UiKit.SAND, "sc": UiKit.LEAF, "sk": UiKit.SAND, "on": true}); y += 68.0
	if y < 20.0: _empty(y, "call", "ما في مكالمات هسه", "التجار بيتصلو لما مانجوك تجهز")

## المكالمة: تاجر داير مانجو، أو زول داير الأرض
func _ring() -> void:
	if _call.is_empty() or not MangoTrade.calls().has(_call):
		_empty(60, "call", "المكالمة انتهت"); return
	if _call[1] in ["store", "agent"]: _ring_store(_call[1] == "agent"); return
	var id: String = _call[0]
	var g: Dictionary = Groves.mine()[id]
	var tr := life.groves.trade
	var offer: bool = _call[1] == "offer"
	var q: Array = tr.offer_sum(id) if offer else []
	var says: Array = ["السلام عليكم، سمعت عندك مانجو", "بشتري %s" % Groves.cartons(q[0]), "الكرتونة بـ %s جنيه، وبرسل عربيتي" % String.num(g["offer"]["p"], 1)] if offer else ["السلام عليكم", "داير أشتري أرض %s" % Groves.plot(id)["name"], "سعرها عند أصحاب الجناين %s جنيه" % UiKit.num(Groves.price(id))]
	var sum: int = q[1] if offer else int(g["bid"]["p"])
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(_body, c, Rect2(0, 0, LW, 410))
	c.draw.connect(func() -> void:
		word(c, 700, Rect2(0, 0, LW, 1), 30, "مكالمة", 18, UiKit.DUST, HORIZONTAL_ALIGNMENT_CENTER)
		word(c, 900, Rect2(0, 0, LW, 1), 66, "تاجر من %s" % MangoTrade.city(g["offer"]) if offer else "زول داير الأرض", 31, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		RoundBtn.disc(c, Vector2(LW * 0.5, 158), 58, UiKit.BROWN, UiKit.FILL, 4.0, 2.0)
		RoundBtn.icon(c, "mango", Vector2(LW * 0.5, 158), 70, UiKit.GOLD)
		c.draw_style_box(UiKit.card(), Rect2(0, 236, LW, 172))
		for i in 3: word(c, 700, Rect2(14, 0, LW - 28, 1), 260.0 + i * 31.0, says[i], 18, UiKit.SAND)
		word(c, 900, Rect2(14, 0, LW - 28, 1), 358, "يعني %s جنيه" % UiKit.num(sum) if offer else "بدفع %s جنيه" % UiKit.num(sum), 25, UiKit.GOLD)
		if offer: word(c, 600, Rect2(14, 0, LW - 28, 1), 390, "السمسار بيدفع فيها %s جنيه" % UiKit.num(int(q[0] * Groves.carton_price(Groves.season()))), 15, UiKit.DUST))
	if offer:
		btn("موافق", Rect2(0, 420, LW, 54), func() -> void:
			var why := tr.accept(id)
			_done("اتفقتو. العربية جاية الجنينة، والقروش لما تشحن" if why == "" else why, why == ""), "go", "check", 23)
		btn("زيدني شوية", Rect2(LW * 0.5 + 5, 482, LW * 0.5 - 5, 48), func() -> void: var t := tr.more(id); refresh(); _say(t, t.begins_with("طيب")), "", "", 19)
	else: btn("متأكد؟ اضغط تاني" if _sure == 1 else "بيع الأرض", Rect2(0, 420, LW, 54), _sell_land.bind(id, false), "go", "check", 23)
	btn("لا، شكراً", Rect2(0, 482, LW * 0.5 - 5 if offer else LW, 48), func() -> void:
		if offer: tr.refuse(id)
		else: tr.no_bid(id)
		_done("", true), "stop", "", 19)
	var left: float = g[_call[1]]["until"] - (WorldClock.calm() if offer else WorldClock.t)
	UiKit.seat(_body, UiKit.label("العرض بينتهي بعد %s" % HerdBook.count(maxi(1, ceili(left)), "ساعة", "ساعتين", "ساعات", "ساعة"), 15, UiKit.DUST, HORIZONTAL_ALIGNMENT_CENTER), Rect2(0, 536, LW, 28))
	_end = 566.0

## تاجر داير من المخزن، أو مندوبو وصل المدينة (core/stores.gd)
func _ring_store(agent: bool) -> void:
	var st := life.stores
	var o: Dictionary = Stores.st()["deal" if agent else "offer"]
	var n: int = o["n"]
	var carts := Stores.trucks(n).size()
	var says: Array = ["السلام عليكم، أنا %s مندوب تاجر %s" % [Stores.agent(o), Stores.city(o)], "أنا في %s، وما بعرف مخزنك. تعال سوقني" % Stores.meet_name(o), "معاي %s لـ %s" % [Stores.trucks_text(n), Groves.cartons(n)]] if agent else ["السلام عليكم، سمعت عندك مانجو في المخزن", "داير %s، الكرتونة بـ %s" % [Groves.cartons(n), String.num(o["p"], 1)], "برسل ليك مندوبي ومعاهو %s" % Stores.trucks_text(n)]
	var sum: int = o["sum"] if agent else Stores.offer_sum()[1]
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(_body, c, Rect2(0, 0, LW, 410))
	c.draw.connect(func() -> void:
		word(c, 700, Rect2(0, 0, LW, 1), 30, "مكالمة", 18, UiKit.DUST, HORIZONTAL_ALIGNMENT_CENTER)
		word(c, 900, Rect2(0, 0, LW, 1), 66, "%s، مندوب التاجر" % Stores.agent(o) if agent else "تاجر من %s" % Stores.city(o), 29, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		RoundBtn.disc(c, Vector2(LW * 0.5, 158), 58, UiKit.BROWN, UiKit.FILL, 4.0, 2.0)
		RoundBtn.icon(c, "car" if agent else "box", Vector2(LW * 0.5, 158), 70, UiKit.GOLD)
		c.draw_style_box(UiKit.card(), Rect2(0, 236, LW, 172))
		for i in 3: word(c, 700, Rect2(14, 0, LW - 28, 1), 260.0 + i * 31.0, says[i], 18, UiKit.SAND)
		word(c, 900, Rect2(14, 0, LW - 28, 1), 358, "%s %s جنيه" % ["بسلّمك" if agent else "يعني", UiKit.num(sum)], 25, UiKit.GOLD)
		word(c, 600, Rect2(14, 0, LW - 28, 1), 390, "بيشحن من %s" % Stores.of(o["store"])["name"] if agent else "السمسار بيدفع فيها %s جنيه" % UiKit.num(int(n * Stores.broker_price(o["store"]))), 15, UiKit.DUST))
	if agent:
		btn("جايك هسه", Rect2(0, 420, LW, 54), func() -> void: st.answer(true); close(), "go", "check", 23)
		btn("بكرة الصباح", Rect2(0, 482, LW, 48), func() -> void: st.answer(false); _done("قال تمام، بيتصل بكرة الصباح", true), "", "", 19)
	else:
		btn("موافق", Rect2(0, 420, LW, 54), func() -> void:
			var why := st.accept()
			_done("اتفقتو. المندوب في الدرب، وبيتصل عليك لما يصل" if why == "" else why, why == ""), "go", "check", 23)
		btn("زيدني شوية", Rect2(LW * 0.5 + 5, 482, LW * 0.5 - 5, 48), func() -> void: var t := st.more(); refresh(); _say(t, t.begins_with("طيب")), "", "", 19)
		btn("لا، شكراً", Rect2(0, 482, LW * 0.5 - 5, 48), func() -> void: st.refuse(); _done("", true), "stop", "", 19)
	_end = 536.0

## المكالمة انتهت: للقايمة، والكلام تحت
func _done(t: String, good: bool) -> void: back(); _say(t, good)

func _grove() -> void:
	if not Groves.owned(_seen): _empty(12, "mango", "ما عندك الجنينة دي"); return
	var h := grove_head(_seen)
	text(12, h[0], UiKit.GOLD, 18); text(42, h[1], UiKit.SAND, 17)
	var y := 82.0
	for e: Array in move_rows(_seen, false) if _moving else grove_rows(_seen, false):
		item(y, e[0], e[1], e[2], e[3], e[4], {"ok": e[5], "c": UiKit.LEAF if e[0] == "mango" else UiKit.FILL, "k": UiKit.SAND if e[0] == "mango" else UiKit.INK}); y += 66.0
	btn("ورّيني الدرب", Rect2(0, y + 6, LW, 52), _to_grove.bind(_seen), "gold", "up", 21)
	_end = y + 62.0

func _store() -> void:
	var h := store_head(_seen)
	text(12, h[0], UiKit.GOLD, 18); text(42, h[1], UiKit.SAND, 17)
	var y := 82.0
	for e: Array in store_rows(_seen, false) if Stores.owned(_seen) else []:
		item(y, e[0], e[1], e[2], e[3], e[4], {"ok": e[5], "c": UiKit.LEAF if e[0] == "mango" else UiKit.FILL, "k": UiKit.SAND if e[0] == "mango" else UiKit.INK}); y += 66.0
	btn("ورّيني الدرب", Rect2(0, y + 6, LW, 52), _to_store.bind(_seen), "gold", "up", 21)
	_end = y + 62.0

# ------------------------------------------------------------------ الرسايل: حالتك هسه
## [أيقونة، منو، الكلام، فعل، مهمة؟]
func news() -> Array:
	var out := []
	for k: String in Living.NEEDS: if life.need(k) <= Living.LOW: out.append([NEED_ICON[k], "صحتك", Living.WARN_TEXT[k], go.bind("gear"), true])
	var bk := life.book
	var lost := bk.stray.camel()
	if lost: out.append(["camel", "إبلك", "%s %s. قص أثر%s" % [bk.called(lost), "ضاعت" if ha(lost) == "ها" else "ضاع", ha(lost)], func() -> void: go("herd"); _open_one(lost.uid), true])
	for id: String in Groves.mine():
		var g: Dictionary = Groves.mine()[id]
		var c := life.groves.book(id)
		if not g["offer"].is_empty(): out.append(["mango", Groves.title(id), "تاجر %s مستني ردك" % MangoTrade.city(g["offer"]), go.bind("call", "", [id, "offer"]), true])
		if not g["bid"].is_empty(): out.append(["mango", Groves.title(id), "زول داير يشتري الأرض", go.bind("call", "", [id, "bid"]), true])
		if c["stock"] > 0: out.append(["mango", Groves.title(id), "جاهزة للبيع: %s" % Groves.cartons(c["stock"]), _look_at.bind(id), false])
		elif Groves.season()["on"] and g["hire"] < 0.0 and c["left"] > 0: out.append(["mango", Groves.title(id), "المانجو نجضت، شوف ليها عمال", _look_at.bind(id), true])
	for id: String in Stores.mine():
		var g: Dictionary = Stores.mine()[id]
		if g["kind"] == "rent" and Stores.days_left(id) < 1.0: out.append(["box", Stores.of(id)["name"], "الإيجار باقي ليهو أقل من يوم", _look_store.bind(id), true])
		if g["n"] > 0 and Stores.life_left(id) <= Stores.ALERTS[0]: out.append(["box", Stores.of(id)["name"], "المانجو %s" % Stores.life_text(id), _look_store.bind(id), true])
	if Stores.due() > 0: out.append(["coin", "السمسار", "قروشك عندو في «ضل العمال»: %s جنيه" % UiKit.num(Stores.due()), _to_shade, true])
	for id: String in life.groves.trade.owing(): out.append(["coin", Groves.title(id), "المندوب مستنيك بالقروش", _look_at.bind(id), true])
	if Stores.deal().get("leg") == Stores.PAY: out.append(["coin", "مندوب التاجر", life.stores.text()[0], func() -> void: life.stores.guide_me(); close(), true])
	if not Stores.st()["offer"].is_empty(): out.append(["box", Stores.of(Stores.st()["offer"]["store"])["name"], "تاجر %s مستني ردك" % Stores.city(Stores.st()["offer"]), go.bind("call", "", [Stores.st()["offer"]["store"], "store"]), true])
	for j: Dictionary in jobs_now(): out.append([j["ic"], "اتأخرت في المشوار" if j["bad"] else "مشوارك", j["a"], go.bind("job"), j["bad"]])
	for m: BishariCamel in bk.mine(): if bk.pregnant(m): out.append(["camel", bk.called(m), "عشرا، بتلد في الخريف", func() -> void: go("herd"); _open_one(m.uid), false])
	return out

func _news() -> void:
	var y := 12.0
	for n: Array in news():
		item(y, n[0], n[1], n[2], "هسه" if n[4] else "", n[3], {"h": 66.0, "on": n[4], "sc": UiKit.RED, "sk": Color.WHITE, "c": UiKit.FILL if n[4] else UiKit.CARD.lightened(0.12), "k": UiKit.INK if n[4] else UiKit.GOLD}); y += 74.0
	if y < 20.0: _empty(y, "talk", "ما في رسايل هسه", "كل شي تمام")
