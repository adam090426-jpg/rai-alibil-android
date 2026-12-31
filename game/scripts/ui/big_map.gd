class_name BigMap
extends Control
## الخريطة الكبيرة: سحب، تقريب بإصبعين (أو عجلة الماوس)، لمسة = وجهة جديدة. الرسم نفسه في Hud._draw_map.
## كل اللمس بيجي من Hud._input → pointer() (نفس الطريق للإصبع والماوس).
## الشكل (art/ui/design: map): شريط العنوان فوق، دليل العلامات يمين، الأزرار والوجهة تحت، والخريطة في الشباك الباقي (win).

const TAP := 14.0                    # أقل من كده = لمسة، أكتر = سحب
const MAX_PPM := 1.1
const HEAD := 94.0                   # شريط العنوان بزخرفتو
const FOOT := 108.0

var hud
var win := Rect2(0, HEAD, 1296, 518) # مكان الخريطة ذاتها
var c := Vector2.ZERO                # مركز الرؤية (متر)
var ppm := 0.16
var _down := {}                      # id → [بداية، آخر مكان، على زرار؟]
var _moved := false
var _buttons: Array[Button] = []
var close_btn: Button
var shut_btn: Button                 # «إغلاق» تحت، جنب الإبهام
var plus_btn: Button
var minus_btn: Button
var me_btn: Button
var clear_btn: Button
var fast_btn: Button                  # الوصول السريع (core/journey.gd)
var go_btn: Button
var card_name: Label
var card_info: Label
var tip: Label
var title: Label
var cash: Label
var _why := 0                         # لحدي متين سبب «ما بينفع» يفضل ظاهر (مللي)
var _leg := Rect2()                   # لوحة الدليل

func _init(h) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	title = UiKit.bold(UiKit.label("الخريطة", 35, UiKit.GOLD))
	tip = UiKit.bold(UiKit.label("المس أي مكان عشان تحدد وجهتك", 21, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER), 700)
	cash = UiKit.bold(UiKit.label("", 25, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	card_name = UiKit.bold(UiKit.label("", 25, UiKit.GOLD))
	card_info = UiKit.label("", 19)
	close_btn = UiKit.icon(_btn("", 20, "stop"), "x", 26)
	shut_btn = UiKit.stack(_btn("", 17, "stop"), "إغلاق", "x")
	minus_btn = UiKit.stack(_btn("", 17), "تصغير", "minus")
	plus_btn = UiKit.stack(_btn("", 17), "تكبير", "plus")
	me_btn = UiKit.stack(_btn("", 17), "مكاني", "up")
	go_btn = _btn("يلا نمشي", 25, "gold")
	fast_btn = UiKit.icon(_btn("وصول سريع", 21), "fast", 26)
	clear_btn = UiKit.icon(_btn("امسح", 21), "x", 24)

func _btn(t: String, fs: int, kind := "") -> Button:
	var b := UiKit.button(t, false, fs, kind)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b)
	_buttons.append(b)
	return b

func layout() -> void:
	var vs: Vector2 = hud.root.get_viewport_rect().size
	size = vs
	var x: float = hud.SAFE_X
	var wide := vs.x > 1500.0                       # الشاشة الأقصر: الشريط التحت بياخد العرض كلو والدليل بيقصر
	var slim := vs.x < 1150.0                       # تابلت
	var lw := (240.0 if slim else 304.0) + x - 44.0
	win = Rect2(0, HEAD, vs.x - lw, vs.y - HEAD - FOOT)
	_leg = Rect2(win.end.x + 14, HEAD + 12, lw - 28 - (x - 44.0), vs.y - HEAD - 26 - (0.0 if wide else FOOT - 6.0))
	close_btn.position = Vector2(vs.x - x - 72, 15); close_btn.size = Vector2(60, 48)
	UiKit.seat(self, title, Rect2(vs.x - x - 400, 6, 252, 62))
	var from := x + 240.0                            # بين القروش والعنوان
	var room := vs.x - x - 330.0 - from
	var w := clampf(room, 280.0, 498.0)
	tip.add_theme_font_size_override("font_size", 21 if w > 440.0 else 16)
	UiKit.seat(self, tip, Rect2(clampf(vs.x * 0.5 - w * 0.5, from, maxf(from, from + room - w)) + 24.0, 17, w - 72.0, 46))
	UiKit.seat(self, cash, Rect2(x + 4, 16, 180, 48))
	# تحت: القفل والتقريب شمال، وبعدهم الوجهة
	var y := vs.y - 90.0
	var nw := 86.0 if not slim else 66.0
	var at := x
	for b: Button in [shut_btn, minus_btn, plus_btn, me_btn]: b.position = Vector2(at, y); b.size = Vector2(nw, 72); at += nw + 10.0
	at += 26.0 if not slim else 10.0
	_bar_x = at - (13.0 if not slim else 6.0)
	UiKit.say(clear_btn, "امسح" if not slim else "")
	for e: Array in [[go_btn, 160.0 if not slim else 120.0], [fast_btn, 172.0 if not slim else 156.0], [clear_btn, 118.0 if not slim else 58.0]]:
		var b: Button = UiKit.tight(e[0])
		b.position = Vector2(at, y + 5.0); b.size = Vector2(e[1], 58); at += e[1] + 13.0 - (3.0 if slim else 0.0)
		b.add_theme_font_size_override("font_size", (25 if b == go_btn else 21) if not slim else (21 if b == go_btn else 17))
	var end := win.end.x - 20.0 if wide else vs.x - x
	_word = Rect2(at + 4.0, y - 6.0, end - at - 4.0, 80)
	queue_redraw()
	refresh()

var _bar_x := 0.0
var _word := Rect2()                  # مكان اسم الوجهة

## الإطار حوالين شباك الخريطة، ودليل العلامات
func _draw() -> void:
	var edge := UiKit.FILL
	draw_rect(Rect2(0, 0, size.x, HEAD - 14), UiKit.NAVY)
	draw_rect(Rect2(0, HEAD - 17, size.x, 3), edge)
	UiKit.pattern(self, Vector2(0, HEAD - 14), size.x)
	draw_rect(Rect2(win.end.x, HEAD, size.x - win.end.x, size.y - HEAD), UiKit.NAVY)
	draw_rect(Rect2(win.end.x, HEAD, 2, win.size.y), edge)
	var fw := win.end.x if _leg.end.y > win.end.y else size.x
	draw_rect(Rect2(0, win.end.y, fw, FOOT), UiKit.DARK)
	draw_rect(Rect2(0, win.end.y, fw, 2), edge)
	if go_btn.visible: draw_rect(Rect2(_bar_x, win.end.y + 14, 2, FOOT - 28), UiKit.LINE)
	for r: Rect2 in [Rect2(tip.position.x - 24.0, 17, tip.size.x + 72.0, 46), Rect2(hud.SAFE_X, 16, 224, 48)]: draw_style_box(UiKit.box(UiKit.DARK, UiKit.FILL, 10), r)
	RoundBtn.icon(self, "hand", Vector2(tip.position.x + tip.size.x + 22.0, 40), 26, UiKit.GOLD)
	RoundBtn.icon(self, "coin", Vector2(hud.SAFE_X + 200.0, 40), 27, UiKit.GOLD)
	RoundBtn.icon(self, "map", Vector2(title.position.x + title.size.x + 32.0, 40), 40, UiKit.GOLD)
	# الدليل
	draw_style_box(UiKit.panel(12), _leg)
	var small := _leg.size.x < 230.0
	draw_string(UiKit.font(800), _leg.position + Vector2(16, 34), "دليل العلامات", HORIZONTAL_ALIGNMENT_RIGHT, _leg.size.x - 36.0, 21, UiKit.GOLD)
	UiKit.pattern(self, _leg.position + Vector2(14, 46), _leg.size.x - 28.0)
	var list := [["up", "موقعك", MapMarks.ME_COL], ["pin", "وجهتك", UiKit.FILL]] + MapMarks.LEGEND
	var step := (_leg.size.y - 76.0) / list.size()
	for i in list.size():
		var e: Array = list[i]
		var p := Vector2(_leg.end.x - 40.0, _leg.position.y + 68.0 + step * (i + 0.5))
		MapMarks.mark(self, p, e[0], e[2], minf(18.5, step * 0.46))
		draw_string(UiKit.font(700), Vector2(_leg.position.x + 8.0, p.y + 7.0), e[1], HORIZONTAL_ALIGNMENT_RIGHT, _leg.size.x - 78.0, 21 if not small else 18, UiKit.SAND)

func open() -> void:
	WayFinder.shared()                    # شبكة الدرب بتجهز في الخلف لحدي ما تختار
	_down.clear(); _moved = false; _why = 0
	layout()
	c = Vector2(hud.player.pos.x, hud.player.pos.z)
	ppm = 0.16
	if hud.guide.has_dest:                # نوري الدرب كلو
		var r := Rect2(c, Vector2.ZERO)
		for p in hud.guide.route: r = r.expand(p)
		c = r.get_center()
		ppm = clampf(minf(win.size.x * 0.76 / maxf(r.size.x, 1.0), win.size.y * 0.76 / maxf(r.size.y, 1.0)), _min_ppm(), 0.5)
	visible = true
	_clamp()

func shut() -> void:
	visible = false
	_down.clear()

func refresh() -> void:
	var g: NavGuide = hud.guide
	cash.text = UiKit.num(hud.life.money()) + " جنيه"
	UiKit.fit(cash, cash.size.x)
	if go_btn.visible != g.has_dest: queue_redraw()
	for n: Control in [go_btn, clear_btn, fast_btn]: n.visible = g.has_dest
	if not g.has_dest: _say("لسه ما اخترت وجهة", "الدرب بيبان ليك أول ما تختار"); return
	var j: Journey = hud.life.journey
	fast_btn.disabled = j.block(g.dest) != ""       # الشكل بس: اللمس من pointer()، والضغطة بتقول السبب
	if Time.get_ticks_msec() < _why: return
	var mins := maxi(1, roundi(g.left_m / Player.CAMEL_TROT / 60.0))
	_say(g.title(), "%s  •  بالجمل %d دقيقة" % [UiKit.dist(g.left_m), mins])

func _say(a: String, b: String, warn := false) -> void:
	card_name.text = a; card_info.text = b
	card_info.add_theme_color_override("font_color", UiKit.WARN if warn else UiKit.SAND)
	card_name.add_theme_font_size_override("font_size", 25); card_info.add_theme_font_size_override("font_size", 19)
	UiKit.fit(card_name, _word.size.x); UiKit.fit(card_info, _word.size.x, 13)
	UiKit.seat(self, card_name, Rect2(_word.position, Vector2(_word.size.x, 40)))
	UiKit.seat(self, card_info, Rect2(_word.position + Vector2(0, 42), Vector2(_word.size.x, 30)))

func _min_ppm() -> float: return win.size.y / (WorldData.max_z - WorldData.min_z)

func _clamp() -> void:
	ppm = clampf(ppm, _min_ppm(), MAX_PPM)
	c = c.clamp(Vector2(WorldData.min_x, WorldData.min_z), Vector2(WorldData.max_x, WorldData.max_z))

func to_world(p: Vector2) -> Vector2: return c + (p - win.get_center()) / ppm
func to_screen(w: Vector2) -> Vector2: return win.get_center() + (w - c) * ppm

func zoom(k: float, at: Vector2) -> void:
	var w := to_world(at)
	ppm *= k; _clamp()
	c += w - to_world(at)                 # النقطة تحت الإصبع بتفضل مكانها
	_clamp()

func _hit(p: Vector2) -> Button:
	for b in _buttons:
		if b.visible and Rect2(b.position, b.size).grow(5).has_point(p): return b
	return null

## what: 1 نزل، 0 اتحرّك، −1 اترفع
func pointer(id: int, p: Vector2, what: int) -> void:
	if what == 1:
		if _down.is_empty(): _moved = false
		var b := _hit(p)
		_down[id] = [p, p, b]
		if b: UiKit.sink(b, true)
		elif not win.has_point(p): _down.erase(id); return            # الإطار ما بيسحب الخريطة
		if _down.size() > 1: _moved = true
	elif not _down.has(id):
		return
	elif what == 0:
		var d: Array = _down[id]
		if d[2]: return
		if not _moved and p.distance_to(d[0]) < TAP: return
		_moved = true
		if _down.size() == 1:
			c -= (p - d[1]) / ppm; _clamp()
		else:
			for o in _down:
				if o == id or _down[o][2]: continue
				var q: Vector2 = _down[o][1]
				var before := maxf(20.0, q.distance_to(d[1]))
				zoom(clampf(q.distance_to(p) / before, 0.7, 1.4), (q + p) / 2)
				c -= (p - d[1]) * 0.5 / ppm; _clamp()
				break
		d[1] = p
	else:
		var d: Array = _down[id]
		_down.erase(id)
		if d[2]:
			UiKit.sink(d[2], false)
			if _hit(p) == d[2]: _press(d[2])
		elif not _moved and win.has_point(p):
			pick(p)

func _press(b: Button) -> void:
	var mid := win.get_center()
	if b in [close_btn, shut_btn, go_btn]: hud.close_map()
	elif b == plus_btn: zoom(1.6, mid)
	elif b == minus_btn: zoom(1.0 / 1.6, mid)
	elif b == me_btn: c = Vector2(hud.player.pos.x, hud.player.pos.z); ppm = maxf(ppm, 0.16)
	elif b == clear_btn: hud.guide.clear()
	elif b == fast_btn:
		var why: String = hud.life.journey.block(hud.guide.dest)
		if why != "": _why = Time.get_ticks_msec() + 3000; _say(card_name.text, why, true); return
		hud.close_map(); hud.life.journey.go(hud.guide.dest)

## لمسة على الخريطة: لو قريبة من مكان معروف بتمسك فيهو، غير كده النقطة ذاتها
func pick(p: Vector2) -> void:
	var w := to_world(p)
	if not WorldData.in_play(w.x, w.y): return
	var best := {}
	var bd := 34.0
	for s in WorldData.start_places():
		var d := to_screen(s["pos"]).distance_to(p)
		if d < bd: bd = d; best = s
	var all: Dictionary = hud.map_marks._parked()
	var hit := ""
	for k: String in all: if to_screen(all[k]).distance_to(p) < minf(bd, 24.0): hit = k; bd = to_screen(all[k]).distance_to(p)
	if hit != "": hud.guide.set_dest(all[hit], "موترك" if hit == "moto" else "بشير" if hit == "bashir" else hud.player.car(hit).label, true)
	elif best.is_empty(): hud.guide.set_dest(w, WorldData.place_name(w.x, w.y))
	else: hud.guide.set_dest(best["pos"], best["name"])
