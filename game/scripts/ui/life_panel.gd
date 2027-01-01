class_name LifePanel
extends Pages
## صفحة المكان الواقف فيهو (دكان، فريق، بيت، سوق، موقف، جنينة): كاملة زي الرسمة art/ui/design (work، own، gear).
## فوق القروش والأكل والموية والراحة، والأقسام عمود على الشمال (شاشة ضيقة: صف فوق). المحفظة ذاتها بقت في التلفون.

const TABS := {"guns": ["السلاح", "gun"], "fight": ["التجربة", "aim"], "work": ["المشاوير", "sack"], "buy": ["الشرا", "food"], "trade": ["المعروض", "camel"], "gear": ["حاجاتي", "robe"], "herd": ["إبلي", "camel"], "own": ["أملاكي", "home"], "store": ["المخزن", "box"], "grove": ["الجنينة", "mango"], "crew": ["العمال", "hand"], "broker": ["السمسار", "mango"], "lorry": ["اللواري", "car"], "w_rickshaw": ["ركشة", "car"], "w_karo": ["كارو", "sack"], "w_lorry": ["لوري", "sack"], "w_car": ["عربية", "car"]}
## الأقسام حسب المكان
const SHOWN := {"arms": ["guns", "fight"], "stop": ["work"], "shop": ["work", "buy", "gear", "own"], "house": ["own", "buy"], "grove": ["grove", "own"], "store": ["store", "own"], "shade": ["crew", "broker", "lorry"], "home": ["work", "buy", "herd"], "camp": ["work", "buy"], "cattle": ["trade", "herd", "work"], "office": ["work"], "yard_near": ["w_rickshaw", "w_karo"], "yard_far": ["w_lorry", "w_car"]}
const ICON := {"arms": "gun", "home": "home", "house": "home", "cattle": "camel", "camp": "hand", "office": "flag", "grove": "mango", "store": "box", "shade": "mango", "stop": "car", "yard_near": "car", "yard_far": "car"}
const COL := NEED_COL
const SIDE := 232.0                      # عرض عمود الأقسام

var tab := "work"
var busy := false
var _card := Control.new()               # الصفحة كلها
var _sheet: Sheet
var _note: Label
var _top := Control.new()                # القروش والأرقام
var _tabs := {}
var _line := Rect2()
var _dark := ColorRect.new()

func _init(h: Hud) -> void:
	hud = h
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	for c: Control in [_card, _top, _body]: c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_top.draw.connect(_draw_top)
	_card.add_child(_top)
	for k: String in TABS:
		var b := UiKit.icon(UiKit.button(TABS[k][0], false, 23, "card"), TABS[k][1], 32)
		b.pressed.connect(show_tab.bind(k))
		_card.add_child(b)
		_tabs[k] = b
	_card.add_child(_body)
	_note = UiKit.label("", 21, UiKit.WARN)
	_card.add_child(_note)
	_dark.color = Color(0.02, 0.015, 0.03, 0.0)
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dark)

func open(st: Dictionary) -> void:
	station = st
	visible = true
	_card.visible = true
	move_to_front()
	_place()
	_deal = ""; _for = ""
	show_tab(shown()[0])

func close() -> void:
	if busy: return
	visible = false
	clear_body(); drop_pics()

## الصفحة مغطية الدنيا كلها (main.gd ما بيرسم وراها)
func covers() -> bool: return visible and _card.visible

func shown() -> Array: return SHOWN[station["kind"]] if station.get("own", true) or station["kind"] in ["grove", "store"] else ["own"]

func show_tab(t: String) -> void:
	tab = t; pick = -1; page = 0; _sure = -1; _naming = false; _moving = false
	_say("")
	refresh()

func _say(t: String, good := false) -> void:
	_note.text = t
	_note.add_theme_color_override("font_color", UiKit.GREEN if good else UiKit.WARN)
	_note.add_theme_font_size_override("font_size", 21)
	if _note.size.x > 0.0: UiKit.fit(_note, _line.size.x); UiKit.seat(_card, _note, _line)

## المقاسات حسب الشاشة
func _place() -> void:
	var vs := hud.root.get_viewport_rect().size
	if _sheet: _card.remove_child(_sheet); _sheet.queue_free()
	_sheet = Sheet.new(vs, Vector2(hud.SAFE_X, hud.SAFE_Y), str(station.get("name", "")), ICON.get(station.get("kind", ""), "shop"))
	_sheet.closed.connect(close)
	_card.add_child(_sheet); _card.move_child(_sheet, 0)
	_card.size = vs
	var r := _sheet.r
	_top.position = r.position; _top.size = Vector2(r.size.x - 130.0, 80)
	UiKit.fit(_sheet.title, _title_w(), 20)
	var wide := vs.x >= 1250.0
	var list := shown()
	var y := r.position.y + 110.0
	var x := r.position.x + 34.0
	var bw := r.size.x - 68.0
	for k: String in _tabs:
		var i := list.find(k)
		_tabs[k].visible = i >= 0
		if i < 0: continue
		var tw := (bw - (list.size() - 1) * 10.0) / list.size()
		var at := Rect2(x, y + i * 80.0, SIDE, 70) if wide else Rect2(x + bw - tw - i * (tw + 10.0), y, tw, 54)
		_tabs[k].position = at.position; _tabs[k].size = at.size
	if wide: x += SIDE + 26.0; bw -= SIDE + 26.0
	else: y += 66.0
	_line = Rect2(x, r.end.y - 58.0, bw, 44)
	_note.position = _line.position; _note.size = _line.size
	_body.position = Vector2(x, y); _body.size = Vector2(bw, r.end.y - 62.0 - y)
	_rule = Rect2(x - 14.0, y - 4.0, 2, r.end.y - y - 14.0) if wide else Rect2()
	_m = [70.0, 46.0, 21, 16, 21] if bw > 900.0 else [62.0, 42.0, 19, 15, 18]
var _rule := Rect2()
func _title_w() -> float: return minf(456.0, _sheet.r.size.x * (0.37 if _sheet.r.size.x > 1100.0 else 0.33))

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and hud and visible and _card.visible: _place(); refresh()

func _draw_top() -> void:
	var s := _top.size
	var room := _sheet.r.size.x - 216.0 - _title_w()
	var mw := clampf(room * 0.27, 166.0, 220.0)
	_top.draw_style_box(UiKit.strip(10), Rect2(34, 17, mw, 46))
	RoundBtn.icon(_top, "coin", Vector2(34 + mw - 26, 40), 26, UiKit.GOLD)
	word(_top, 800, Rect2(46, 0, mw - 66, 1), 40, UiKit.num(life.money()) + " جنيه", 25, UiKit.GOLD)
	var w := (room - mw - 20.0) / 3.0
	var i := 0
	for k: String in Living.NEEDS:
		var x := 34.0 + room - w * (i + 1)
		var v := life.need(k)
		var low := v <= Living.LOW
		if w < 128.0:                    # شاشة ضيقة: أيقونة ورقم
			RoundBtn.icon(_top, NEED_ICON[k], Vector2(x + w - 13.0, 40), 24, UiKit.RED if low else NEED_COL[k])
			word(_top, 800, Rect2(x, 0, w - 28.0, 1), 40, str(roundi(v)), 18, UiKit.WARN if low else UiKit.SAND)
			i += 1; continue
		RoundBtn.icon(_top, NEED_ICON[k], Vector2(x + w - 16.0, 40), 27, UiKit.RED if low else NEED_COL[k])
		var bar := Rect2(x + 14.0, 45, w - 52.0, 13)
		word(_top, 700, bar, 29, Living.NEEDS[k], 16, UiKit.SAND)
		word(_top, 700, bar, 29, str(roundi(v)), 16, UiKit.WARN if low else UiKit.SAND, HORIZONTAL_ALIGNMENT_LEFT)
		UiKit.fill_bar(_top, bar, v / 100.0, UiKit.RED if low else NEED_COL[k])
		i += 1
	if _rule.has_area(): _top.draw_rect(Rect2(_rule.position - _top.position, _rule.size), UiKit.LINE)

# ------------------------------------------------------------------ المحتوى
func refresh() -> void:
	_top.queue_redraw()
	for k: String in _tabs: if _tabs[k].visible: UiKit.style(_tabs[k], k == tab, "card")
	clear_body()
	match tab:
		"work": _work()
		"buy": _buy()
		"trade": _trade()
		"herd": _herd()
		"gear": _gear()
		"guns": _guns()
		"fight": _fight()
		"own": _own()
		"grove": _grove(station["id"])
		"store": _store(station["id"])
		"crew": _crew()
		"broker": _broker()
		"lorry": _lorry()
		_: _rides(tab.substr(2))

## السطور فوق بعض، والمسافة بتضيق لو كتيرة: [أيقونة، عنوان، تحتو، الجنبو، فعل، بينضغط، ألوان]. بيرجّع y الجاية
func fill(y: float, list: Array, cols := 1, low := 0.0) -> float:
	var n := ceili(list.size() / float(cols))
	if n == 0: return y
	var p := clampf((_body.size.y - low - y) / n, 50.0, _m[0] + 8.0)
	var w := (_w() - (cols - 1) * 12.0) / cols
	for i in list.size():
		var e: Array = list[i]
		var o: Dictionary = (e[6] if e.size() > 6 else {}).duplicate()
		o.merge({"ok": e[5] if e.size() > 5 else true, "h": p - 8.0, "w": w, "x": _w() - w - (i % cols) * (w + 12.0)})
		item(y + (i / cols) * p, e[0], e[1], e[2], e[3], e[4], o)
	return y + n * p

func _back(f: Callable) -> void:
	btn("رجوع", Rect2(0, _body.size.y - 52.0, 170, 50), func() -> void: f.call(); _sure = -1; _say(""); refresh(), "", "gt")

# ------------------------------------------------------------------ المشاوير
func _work() -> void:
	var stop: bool = station["kind"] == "stop"
	if stop and not life.errands.active(): _riders(); return
	var y := _cards(0.0)
	if stop: return
	var list := []
	var free := not life.errands.active() and life.job().is_empty()
	if free:
		var er := life.errands.offer(station)
		if not er.is_empty(): list.append(["book", life.errands.about(er), "مشوار بمراحل", "%s جنيه" % UiKit.num(er["pay"]), _take_errand.bind(er)])
		var some := life.offers(station)
		if not er.is_empty() and (station["kind"] in ["home", "camp"]): some = some.slice(0, 2)          # المكان بيضيق مع جمل الجيران
		for o: Dictionary in some: list.append(["sack", "وصّل %s إلى %s" % [o["what"], o["to"]], "%s • %s" % ["قريب" if o["m"] < 700.0 else ("بعيد" if o["m"] > 4000.0 else "متوسط"), UiKit.dist(o["m"])], "%s جنيه" % UiKit.num(o["pay"]), _accept.bind(o)])
	if not life.search.active():
		var se := life.search
		var o := se.offer(station)
		if not o.is_empty(): list.append(["camel", "%s %s من %s، تقص الأثر؟" % [se.title(o), "ضاعت" if se.female(o) else "ضاع", o["name"] if station["kind"] == "home" else "الناس ديل"], "شغلة جمل الجيران", "%s جنيه" % UiKit.num(o["pay"]), func() -> void: se.accept(o); close()])
	if station["kind"] == "shop":
		var why := life.work_block()
		list.append(["clock", "يومية في الدكان", "تنزّل شوالات، 3 ساعات" if why == "" else why, "%d جنيه" % Living.WORK_PAY, _day_work, why == ""])
	if list.is_empty() and y == 0.0: text(6, "ما في مشاوير هسه. جرّب مكان تاني أو تعال بعدين", UiKit.SAND, 23)
	elif free and not list.is_empty() and _body.size.y - y > list.size() * 66.0 + 34.0: head(y, "الشغل هنا"); y += 34.0
	var milk: bool = station["kind"] == "home"
	y = fill(y, list, 1, 36.0 if milk else 0.0)
	if milk:
		var n := life.milk_left()
		text(y + 2.0, "فضل ليك %d من النوق تحلبها الليلة. قرّب منها واضغط «احلب الناقة»" % n if n > 0 else "حلبت الليلة. اللبن بيتباع في الدكاكين، القرعة بـ %d" % Living.MILK_PRICE, UiKit.DUST, 18)

func _take_errand(o: Dictionary) -> void: life.errands.accept(o); close()
func _accept(o: Dictionary) -> void: life.accept(o); close()

func _day_work() -> void:
	if busy or life.work_block() != "": return
	busy = true
	_card.visible = false
	var tw := create_tween()
	tw.tween_property(_dark, "color:a", 1.0, 0.7)
	tw.tween_callback(life.work)
	tw.tween_interval(0.5)
	tw.tween_property(_dark, "color:a", 0.0, 0.9)
	await tw.finished
	busy = false
	visible = false
	hud._say("خلّصت اليومية. استلمت %d جنيه" % Living.WORK_PAY)

## كروت الشغل الماسكو. بيرجّع y الجاية
func _cards(y: float) -> float:
	for j: Dictionary in jobs_now():
		var h := 112.0 if _w() > 900.0 else 100.0
		var p := plate(Rect2(0, y, _w(), h), true)
		var bw := 180.0 if _w() > 900.0 else 150.0
		p.draw.connect(func() -> void:
			var r := Rect2(bw * 2.0 + 34.0, 0, _w() - bw * 2.0 - 130.0, 1)
			RoundBtn.dot(p, Vector2(_w() - 48.0, h * 0.5), 33, UiKit.FILL); RoundBtn.icon(p, j["ic"], Vector2(_w() - 48.0, h * 0.5), 40, UiKit.INK)
			word(p, 800, r, h * 0.2, "المشوار الماسكو هسه", 17, UiKit.GOLD)
			word(p, 800, r, h * 0.5, j["a"], 25, UiKit.SAND)
			word(p, 600, r, h * 0.8, j["b"], 17, UiKit.WARN if j["bad"] else UiKit.DUST))
		btn(j["go_t"], Rect2(14 + bw + 10, y + h * 0.5 - 28, bw, 56), j["go"], "gold", "up")
		btn(j["no_t"], Rect2(14, y + h * 0.5 - 28, bw, 56), j["no"], "stop", "", 20)
		y += h + 12.0
	return y

## الركاب المستنيين في الموقف ده
func _riders() -> void:
	var list := []
	for o: Dictionary in life.fares.offers(station): list.append(["car", "%s إلى %s" % [Fares.who(o["n"]), o["to"]], UiKit.dist(o["m"]), "%s جنيه" % UiKit.num(o["pay"]), func() -> void: life.fares.accept(station, o); close()])
	var y := fill(0.0, list, 1, 40.0)
	text(y + 6.0, "الأجرة بتستلمها لما ينزلو. وفي المكان البتوصلو بتلقى ركاب تانين" if y > 0.0 else "ما في ركاب هسه", UiKit.DUST)

## الركوب من الموقف (core/stations.gd)
func _rides(way: String) -> void:
	var all := life.rides.places(Stations.WAYS[way]["use"])
	var per := 5 if all.size() <= 5 else 4
	var list := []
	for o: Dictionary in all.slice(page * per, page * per + per):
		list.append(["pin", o["name"], "%s • %s" % [UiKit.dist(o["m"]), Stations.time_text(Stations.hours(way, o["m"]))], "%s جنيه" % UiKit.num(Stations.fare(way, o["m"])), _ride.bind(way, o)])
	var y := fill(0.0, list, 1, 62.0 if all.size() > per else 0.0)
	if all.size() <= per: return
	var more := (page + 1) * per < all.size()
	btn("أماكن تانية" if more else "ارجع للأول", Rect2(_w() * 0.5 - 130, y + 4.0, 260, 50), func() -> void: page = page + 1 if more else 0; refresh())

func _ride(way: String, o: Dictionary) -> void:
	var why := life.rides.block(way, Stations.fare(way, o["m"]))
	if why != "": _say(why); return
	close(); life.rides.ride(way, o)

# ------------------------------------------------------------------ الشرا
func _buy() -> void:
	var list := []
	if station["kind"] == "shop" and life.bag("milk") > 0: list.append(["milk", "بيع اللبن العندك", "معاك %d قرعة" % life.bag("milk"), "+%d جنيه" % (life.bag("milk") * Living.MILK_PRICE), _sell, true, {"c": Color("e9e2cf"), "sc": UiKit.LEAF, "sk": UiKit.SAND}])
	for id: String in Living.SELLS[station["kind"]]:
		var g: Dictionary = Living.GOODS[id]
		var gives := []
		for k: String in Living.NEEDS: if g.has(k): gives.append("%s +%d" % [Living.NEEDS[k], g[k]])
		if g.has("bag"): gives.append("معاك %d من %d" % [life.bag(id), g["bag"]])
		var ic: String = Living.QUICK_ICON[id]
		list.append([ic, g["name"], " • ".join(gives), "%d جنيه" % g["price"] if g["price"] > 0 else "بلاش", _purchase.bind(id), true, {"c": Color({"food": "f08a5a", "drop": "4b9ad0", "tea": "b5652c"}.get(ic, "d9a441")), "k": UiKit.SAND}])
	var y := fill(0.0, list, 2, 40.0)
	text(y + 6.0, "الزاد والموية للدرب بتلقاهم في التلفون، «حاجاتي»", UiKit.DUST, 18)

func _sell() -> void:
	var n := life.sell_milk()
	refresh(); _say("بعت اللبن بـ %d جنيه" % n, true)

func _purchase(id: String) -> void:
	var why := life.buy(id)
	refresh()
	_say(why if why != "" else ("شلت معاك " if Living.GOODS[id].has("bag") else "بالهنا: ") + str(Living.GOODS[id]["name"]), why == "")

# ------------------------------------------------------------------ الإبل
func _trade() -> void:
	var bk := life.book
	text(0, "%s • عندك %d راس" % [HerdBook.day_text(Living.today()) if bk.market_open() else "السوق قافل. بيفتح من 7 الصباح لحدي 5 ونص", bk.mine().size()], UiKit.GOLD, 21)
	var w := (_w() - 12.0) * 0.5
	var h := minf(204.0, (_body.size.y - 50.0) * 0.5)
	var i := 0
	for o: Dictionary in bk.offers():
		var b := UiKit.button("", false, 20, "card")
		b.disabled = not bk.market_open()
		b.set_meta("says", HerdBook.title(o["id"], o["hide"], o["build"], o["k"]))
		b.pressed.connect(_buy_camel.bind(o))
		UiKit.put(_body, b, Rect2(_w() - w - (i % 2) * (w + 12.0), 40.0 + (i / 2) * (h + 10.0), w, h))
		b.draw.connect(_draw_offer.bind(b, o))
		i += 1
	if i == 0: text(60, "المعروض خلص الليلة. تعال بكرة")

func _draw_offer(b: Button, o: Dictionary) -> void:
	var s := b.size
	var pw := minf(s.x * 0.44, s.y * 1.35)
	camel_pic(b, Rect2(s.x - pw - 4.0, 4, pw, s.y - 8.0), o["hide"], b.disabled, o["build"] == "Calf")
	var r := Rect2(14, 0, s.x - pw - 32.0, 1)
	var n: Array = HerdBook.NOTE.get(o["build"], ["", ""])
	var t: String = "بيكبر ويتركب بعد %s" % HerdBook.count(int(HerdBook.GROW_DAYS) - HerdBook.calf_days(o["id"]), "يوم", "يومين", "أيام", "يوم") if o["build"] == "Calf" else ("فيها لبن كل يوم" if o["build"] == "Cow" else n[1 if HerdBook.female(o["id"], o["build"]) else 0])
	word(b, 800, r, s.y * 0.2, b.get_meta("says"), 24, UiKit.MUTE if b.disabled else UiKit.SAND)
	word(b, 600, r, s.y * 0.43, t, 17, UiKit.DUST)
	word(b, 900, r, s.y * 0.75, "%s جنيه" % UiKit.num(o["price"]), 27, UiKit.MUTE if b.disabled else (UiKit.GOLD if life.money() >= o["price"] else UiKit.WARN))

func _buy_camel(o: Dictionary) -> void:
	var why := life.book.buy(o)
	refresh()
	_say(why if why != "" else "مبروك! %s بقى حقك. واقف جنبك، أو رسّلو لأهلك من «إبلي»" % HerdBook.title(o["id"], o["hide"], o["build"]), why == "")

const PER_PAGE := 8
func _herd() -> void:
	var bk := life.book
	var list := bk.mine()
	if pick >= 0 and bk.find(pick): _one(bk.find(pick)); return
	pick = -1
	var pages := maxi(1, ceili(list.size() / float(PER_PAGE)))
	page = clampi(page, 0, pages - 1)
	var w := (_w() - 36.0) / 4.0
	var h := (_body.size.y - 66.0) * 0.5
	for i in range(page * PER_PAGE, mini(list.size(), (page + 1) * PER_PAGE)):
		var k := i - page * PER_PAGE
		camel_card(Rect2(_w() - w - (k % 4) * (w + 12.0), (k / 4) * (h + 10.0), w, h), list[i], _open_one.bind(list[i].uid), 21 if w > 220.0 else 18)
	var y := _body.size.y - 46.0
	if pages > 1:
		btn("", Rect2(0, y, 60, 46), func() -> void: page = posmod(page + 1, pages); refresh(), "", "lt")
		UiKit.seat(_body, UiKit.label("%d من %d" % [page + 1, pages], 20, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER), Rect2(64, y, 90, 46))
		btn("", Rect2(158, y, 60, 46), func() -> void: page = posmod(page - 1, pages); refresh(), "", "gt")
	UiKit.seat(_body, UiKit.fit(UiKit.label("إبلك %d راس • اضغط أي واحد تشوف سعرو ومكانو" % list.size(), 20, UiKit.DUST), _w() - 240.0), Rect2(236, y, _w() - 240.0, 46))

func _one(c: BishariCamel) -> void:
	var bk := life.book
	var H := _body.size.y
	var pw := minf(494.0, _w() * 0.4)
	var ph := minf(H - 90.0, pw * 0.74)
	var pic := plate(Rect2(_w() - pw, 0, pw, ph), true)
	pic.draw.connect(func() -> void: camel_pic(pic, Rect2(4, 4, pw - 8, ph - 8), c.hide_name, false, c.build_name == "Calf"))
	var w := _w() - pw - 24.0
	if _naming:
		name_form(c, 0.0, 0.0, w)
		btn("رجوع", Rect2(0, H - 64.0, 200, 58), _name_back, "", "gt")
		return
	var t := UiKit.bold(UiKit.label(bk.called(c), 36, UiKit.GOLD), 900)
	UiKit.seat(_body, UiKit.fit(t, w), Rect2(0, 0, w, 54))
	var facts := camel_facts(c)
	var step := minf(66.0, (H - 90.0 - 60.0) / facts.size())
	var y := 60.0
	for f: Array in facts:
		var r := plate(Rect2(0, y, w, step - 8.0))
		r.draw.connect(func() -> void:
			RoundBtn.icon(r, f[0], Vector2(w - 28, r.size.y * 0.5), 28, UiKit.GOLD)
			word(r, 700, Rect2(12, 0, w - 66, 1), r.size.y * 0.5, f[1], 21, UiKit.SAND))
		y += step
	var acts := [["رجوع", func() -> void: pick = -1; _say(""); refresh(), "", "gt", true]] + camel_acts(c)
	var bw := (_w() - (acts.size() - 1) * 12.0) / acts.size()
	for i in acts.size(): btn(acts[i][0], Rect2(i * (bw + 12.0), H - 72.0, bw, 64), acts[i][1], acts[i][2], acts[i][3], 23, acts[i][4])
	var why := bk.sale_block(c)
	if why != "" and station.get("kind") == "cattle" and _note.text == "": _say(why)

# ------------------------------------------------------------------ أملاكي
const GROUP := {"home": {"c": UiKit.CLAY, "k": UiKit.SAND}, "ride": {"c": BLUE, "k": UiKit.SAND}, "grove": {"c": UiKit.LEAF, "k": UiKit.SAND}, "store": {"c": UiKit.BROWN, "k": UiKit.SAND}}
static func _paint(list: Array) -> Array: return list.map(func(e: Array) -> Array: return [e[0], e[1], e[2], e[3], e[4], true, GROUP[e[5]]])

func _own() -> void:
	if station.get("kind") == "house" and not station["own"]: _this_house(); return
	if page == 2 and Groves.owned(_seen): _my_grove(_seen); return
	if page == 5 and Stores.owned(_seen): _store(_seen); return
	if page == 4: _stores(); return
	if page > 0: _groves(); return
	var all := owned_rows()
	var gr := all.filter(func(e: Array) -> bool: return e[5] == "grove")
	if gr.size() > 4:                              # جناين كتيرة: سطر واحد بيفتح قايمتها
		all = all.filter(func(e: Array) -> bool: return e[5] != "grove")
		all.append(["mango", "جناينك", "عندك %d" % gr.size(), "شوف", func() -> void: page = 1; _say(""); refresh(), "grove"])
	var have := _paint(all)
	var sale := _paint(sale_rows())
	sale.append(["mango", "جناين المانجو", "تشتري المحصول أو الأرض", "شوف", func() -> void: page = 1; _say(""); refresh(), true, GROUP["grove"]])
	sale.append(["box", "المخازن", "تشتري أو تأجّر، وتخزّن المانجو", "شوف", func() -> void: page = 4; _say(""); refresh(), true, GROUP["store"]])
	var n := ceili(have.size() / 2.0) + ceili(sale.size() / 2.0)
	var room := (_body.size.y - 72.0) / n
	head(0, "عندك")
	var y := fill(32.0, have, 2, maxf(0.0, _body.size.y - 32.0 - minf(room, 78.0) * ceili(have.size() / 2.0)))
	head(y + 4.0, "للبيع")
	fill(y + 38.0, sale, 2)

## المخازن المعروضة
func _stores() -> void:
	fill(0.0, _paint(store_sale_rows(8)), 1, 60.0)
	_back(func() -> void: page = 0)
	UiKit.seat(_body, UiKit.fit(UiKit.label("اضغط على مخزن نورّيك الدرب. الاتفاق عند المخزن", 19, UiKit.DUST), _w() - 190.0), Rect2(190, _body.size.y - 50.0, _w() - 190.0, 46))

## المخزن: الواقف فيهو، أو من «أملاكي»
func _store(id: String) -> void:
	var here := tab == "store"
	var h := store_head(id)
	UiKit.bold(text(0, h[0], UiKit.GOLD, 23)); text(36, h[1], UiKit.SAND, 20)
	fill(76.0, store_rows(id, here).map(func(e: Array) -> Array: return e + [GROUP["store"] if e[0] in ["box", "coin"] else {}]), 1, 0.0 if here else 62.0)
	if here: return
	_back(func() -> void: page = 0)
	btn("ورّيني الدرب", Rect2(184, _body.size.y - 52.0, 240, 50), _to_store.bind(id), "gold", "up")

## بيت معروض، وهو واقف فيهو
func _this_house() -> void:
	var h := Homes.get_home(station["id"])
	var p := plate(Rect2(0, 0, _w(), 170), true)
	p.draw.connect(func() -> void:
		var r := Rect2(16, 0, _w() - 150.0, 1)
		RoundBtn.dot(p, Vector2(_w() - 72.0, 85), 52, UiKit.CLAY); RoundBtn.icon(p, "home", Vector2(_w() - 72.0, 85), 62, UiKit.SAND)
		word(p, 900, r, 38, h["name"], 30, UiKit.GOLD)
		word(p, 700, r, 84, h["note"], 23, UiKit.SAND)
		word(p, 600, r, 126, "بيبقى حقك طوالي: تنوم فيهو، تاكل وتشرب، وتقيف عربيتك جوه", 19, UiKit.DUST))
	btn("اشتري البيت بـ %s جنيه" % UiKit.num(h["price"]), Rect2(_w() * 0.5 - 230, 196, 460, 76), _buy_home.bind(h["id"]), "gold", "coin", 27)
	UiKit.seat(_body, UiKit.label("شوف جوه أول. الباب فاتح", 20, UiKit.DUST, HORIZONTAL_ALIGNMENT_CENTER), Rect2(0, 288, _w(), 36))

## جناينو، والمعروضة الأقرب. for_broker = عند السمسار في ضل العمال: بيع أول
func _groves(for_broker := false) -> void:
	var list := []
	for e: Array in owned_rows(): if e[5] == "grove" and list.size() < 10: list.append(e)
	var two := list.size() > 4                     # كتيرة: عمودين
	list.append_array(grove_sale_rows((12 if two else 6) - list.size()))
	fill(0.0, _paint(list), 2 if two else 1, 60.0)
	if not for_broker: _back(func() -> void: page = 0)
	var x := 190.0 if not for_broker else 0.0
	UiKit.seat(_body, UiKit.fit(UiKit.label(Groves.limit_text(), 19, UiKit.DUST), _w() - x), Rect2(x, _body.size.y - 50.0, _w() - x, 46))

func _my_grove(id: String) -> void:
	var h := grove_head(id)
	UiKit.bold(text(0, h[0], UiKit.GOLD, 23)); text(36, h[1], UiKit.SAND, 20)
	var inside := tab == "grove"
	if _moving:
		fill(76.0, move_rows(id, inside).map(func(e: Array) -> Array: return e + [GROUP["store"]]), 1, 62.0)
		_back(func() -> void: _moving = false)
		return
	fill(76.0, grove_rows(id, inside).map(func(e: Array) -> Array: return e + [GROUP["grove"] if e[0] == "mango" else {}]), 1, 0.0 if inside else 62.0)
	if inside: return
	_back(func() -> void: page = 1 if tab == "own" else 0)
	btn("ورّيني الدرب", Rect2(184, _body.size.y - 52.0, 240, 50), _to_grove.bind(id), "gold", "up")

func _sold_land(_id: String) -> void:
	if page == 2: page = 1 if tab == "own" else 0
	if tab == "grove": close(); hud._say("بعت الأرض")

# ------------------------------------------------------------------ الجنينة الواقف فيها
var _deal := ""                          # بنتفاوض على: crop أو land
var _say_n := 0                          # السعر البتعرضو
func _grove(id: String) -> void:
	if Groves.owned(id): _my_grove(id); return
	if _deal != "": _haggle(id); return
	var s := Groves.season()
	UiKit.bold(text(0, "%d شجرة مانجو. صاحبها ساكن في %s" % [Groves.size_of(id), str(Groves.plot(id)["where"]).get_slice(" — ", 0)], UiKit.GOLD, 24))
	var est := roundi(Groves.crop(id, s["big"]) / 10.0) * 10
	text(38, "الموسم الجاي حوالي %d كرتونة%s • %s" % [est, "" if s["big"] else " (خريف، خفيف)", when_ripe()], UiKit.SAND, 21)
	var open_now := MangoTrade.crop_open(s)
	var y := fill(86.0, [
		["mango", "محصول الموسم ده بس" if open_now else "المحصول بيتباع لما الشجر يزهر", "تجيب العمال وتبيع الكراتين، والأرض بتفضل لصاحبها", ("%s جنيه" % UiKit.num(life.groves.trade.talk(id, "crop")["ask"])) if open_now else "", _start.bind(id, "crop"), open_now, GROUP["grove"]],
		["home", "الأرض كلها، بتدوم معاك", "محصولها حقك كل موسم، وممكن تبيعها بعدين", "%s جنيه" % UiKit.num(life.groves.trade.talk(id, "land")["ask"]), _start.bind(id, "land"), true, GROUP["home"]]])
	text(y + 6.0, "المحصول: بتربح أو بتخسر حسب الشجر والسعر", UiKit.DUST, 19)
	if not MangoTrade.owner_here(): text(y + 44.0, "صاحبها مشى بيتو. تعال ليهو النهار", UiKit.WARN, 21)

func _start(id: String, kind: String) -> void:
	_deal = kind
	_say_n = MangoTrade.nice(life.groves.trade.talk(id, kind)["ask"] * 0.9)
	_say(""); refresh()

func _haggle(id: String) -> void:
	var t := life.groves.trade.talk(id, _deal)
	var ask: int = t["ask"]
	var W := _w()
	_say_n = mini(_say_n, ask)
	UiKit.bold(text(0, "صاحبها داير %s جنيه في %s" % [UiKit.num(ask), "محصول الموسم" if _deal == "crop" else "الأرض كلها"], UiKit.GOLD, 26))
	text(42, MangoTrade.look_of(id, Groves.season()) if _deal == "crop" else "%d شجرة، وبتدوم معاك كل السنين" % Groves.size_of(id), UiKit.SAND, 21)
	var step := 10 if ask < 1000 else (100 if ask < 12000 else 500)
	plate(Rect2(W * 0.5 - 250, 92, 500, 96), true)
	for q: Array in [["minus", W * 0.5 - 236.0, -step], ["plus", W * 0.5 + 146.0, step]]:
		btn("", Rect2(q[1], 104, 90, 70), func() -> void: _say_n = clampi(_say_n + q[2], step, ask); refresh(), "", q[0], 21, t["left"] > 0)
	UiKit.seat(_body, UiKit.bold(UiKit.label("%s جنيه" % UiKit.num(_say_n), 34, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)), Rect2(W * 0.5 - 140, 104, 280, 72))
	btn("اعرض عليهو", Rect2(W * 0.5 + 8, 212, 340 if W > 700.0 else W * 0.5 - 8, 70), _offer.bind(id), "gold", "hand", 26, t["left"] > 0)
	btn("موافق بـ %s" % UiKit.num(ask), Rect2(W * 0.5 - 348, 212, 340, 70), func() -> void: _say_n = ask; _offer(id), "go", "check", 25)
	UiKit.seat(_body, UiKit.label("باقي ليك %s في الكلام" % HerdBook.count(t["left"], "محاولة", "محاولتين", "محاولات", "محاولة") if t["left"] > 0 else "قال آخر كلام الليلة", 20, UiKit.DUST, HORIZONTAL_ALIGNMENT_CENTER), Rect2(0, 296, W, 34))
	_back(func() -> void: _deal = "")

func _offer(id: String) -> void:
	var r: Array = life.groves.trade.bid(id, _deal, _say_n)
	if r[0]: _deal = ""; station = life.groves.station(life._here())
	refresh()
	_say(r[1], r[0])

# ------------------------------------------------------------------ ضل العمال
var _for := ""                           # العمال لأي جنينة
var _with := true                        # بيركبو معاك، ولا بيمشو براهم
func _crew() -> void:
	var tr := life.groves.trade
	if not MangoTrade.gathered():
		text(4, "العمال بيتلمّو هنا في موسم المانجو، من الصباح بدري لحدي الضهر", UiKit.SAND, 23)
		text(48, when_ripe() if not Groves.season()["on"] else "المانجو ناضجة. تعال الصباح", UiKit.GOLD, 23)
		return
	var list := tr.need_men()
	if list.is_empty(): text(4, "ما عندك جنينة محتاجة عمال. اشتري محصول أول", UiKit.SAND, 23); return
	if list.size() == 1: _for = list[0]
	if not _for in list:
		head(0, "العمال لأي جنينة؟")
		fill(36.0, list.slice(0, 12).map(func(id: String) -> Array: return ["mango", Groves.title(id), "في الشجر %s" % Groves.cartons(life.groves.book(id)["left"]), "دي", func() -> void: _for = id; refresh(), true, GROUP["grove"]]), 2 if list.size() > 5 else 1)
		return
	var all: int = life.groves.book(_for)["left"]
	UiKit.bold(text(0, "%s: في الشجر %s" % [Groves.title(_for), Groves.cartons(all)], UiKit.GOLD, 23))
	var no := tr.no_ride()
	var half: float = _body.size.x * 0.5 - 5.0
	btn("معاي في البوفالة", Rect2(half + 10.0, 36, half, 58), func() -> void: _with = true; refresh(), "gold" if _with else "", "car", 22)
	btn("يمشو براهم", Rect2(0, 36, half, 58), func() -> void: _with = false; refresh(), "" if _with else "gold", "hand", 22)
	var rows := []
	for n: int in MangoTrade.WITH_ME if _with else MangoTrade.ALONE:
		var can := tr.reach(_for, n)
		var d: float = all / (n * MangoTrade.EACH) / 8.3
		var t := "بيلحقو %d كرتونة بس قبل آخر الموسم" % can if can < all else ("بيخلّصو في أقل من يوم" if d < 1.0 else "بيخلّصو في حوالي %s" % HerdBook.count(ceili(d), "يوم", "يومين", "أيام", "يوم"))
		rows.append(["hand", HerdBook.count(n, "عامل", "عاملين", "عمال", "عامل"), t, "%s جنيه" % UiKit.num(tr.ride_wage(_for, n) if _with else tr.wage(_for, n)), _hire.bind(_for, n)] + ([no == "" and n <= tr.seats()] if _with else []))
	var y := fill(102.0, rows, 1, 60.0)
	text(y + 2.0, "الأجرة بتندفع هسه، وبيمشو الجنينة طوالي" if not _with else (no if no != "" else "10 في الضهرية و2 قدام. الترحيل عليك، فالأجرة أقل. الشغل بيبدا لما ينزلو"), UiKit.DUST if not _with or no == "" else UiKit.GOLD, 19)
	if list.size() > 1: _back(func() -> void: _for = "")

func _hire(id: String, n: int) -> void:
	var why := life.groves.trade.ride(id, n) if _with else life.groves.trade.hire(id, n)
	_for = ""
	if why == "" and _with:
		close()
		life.main.hud._say("%d عمال ركبو البوفالة. ودّيهم %s" % [n, Groves.title(id)] if n < 11 else "%d عامل ركبو البوفالة. ودّيهم %s" % [n, Groves.title(id)], "", "car")
		return
	refresh()
	_say(why if why != "" else "اتفقتو. العمال ماشين جنينتك هسه", why == "")

func _broker() -> void:
	if page == 2 and Groves.owned(_seen): _my_grove(_seen); return
	if not MangoTrade.broker_here(): text(4, "السمسار بيجي النهار", UiKit.SAND, 23); return
	_groves(true)

## سواقة لوري التاجر بأجرة (core/mango_run.gd)
func _lorry() -> void:
	var run := life.groves.run
	if life.errands.active(): _cards(0.0); return
	if not MangoRun.wanted(): text(4, "اللواري بتشحن هنا في موسم المانجو، بالنهار. تعال نشوف ليك واحد تسوقو", UiKit.SAND, 23); return
	UiKit.bold(text(0, "التاجر عندو لوري مليان ومحتاج سواق", UiKit.GOLD, 24))
	var rows := []
	for o: Dictionary in run.offers(): rows.append(["car", "لوري %s إلى %s" % [MangoRun.whose(o["who"]), o["to"]], UiKit.dist(o["m"]), "%s جنيه" % UiKit.num(o["pay"]), _drive.bind(o)])
	var y := fill(44.0, rows, 1, 40.0)
	text(y + 6.0, "الأجرة لما تسلّم، وبترجع هنا مع زول ماشي المدينة. عربيتك بتستناك" if y > 44.0 else "شايل أمانة. خلّصها أول وتعال", UiKit.DUST, 19)

func _drive(o: Dictionary) -> void:
	var why := life.groves.run.drive(o)
	if why == "": close()
	else: _say(why)

# ------------------------------------------------------------------ متجر السلاح (core/arms.gd)
const GUN_SAYS := {"pistol": "خفيف، للقريب والوسط", "shotgun": "قوي من قريب بس", "rifle": "سريع وبيضرب بعيد"}
func _guns() -> void:
	var a := life.arms
	var rows := []
	head(0, "السلاح")
	for id: String in Arms.IDS:
		var g: Dictionary = Arms.GUNS[id]
		var own := a.own(id)
		rows.append(["check" if own else "gun", g["name"], GUN_SAYS[id] + " • %d طلقة في الخزنة" % g["mag"], "عندك" if own else "%s جنيه" % UiKit.num(g["price"]), _gun_tap.bind(id), not own])
	var y := fill(32.0, rows, 1, 32.0 + 3.0 * (_m[0] + 2.0))
	head(y + 4.0, "الرصاص")
	rows = []
	for id: String in Arms.IDS:
		var g: Dictionary = Arms.GUNS[id]
		var own := a.own(id)
		rows.append(["ammo", "%d طلقة %s" % [g["box"], g["short"]], "معاك %d من %d" % [a.ammo(id) + a.mag(id), g["most"] + g["mag"]] if own else "اشتري السلاح أول", "%d جنيه" % g["box_price"], _ammo_tap.bind(id), own])
	fill(y + 36.0, rows)

func _gun_tap(id: String) -> void:
	var why := life.arms.buy(id)
	refresh()
	_say(why if why != "" else "مبروك. زرار «السلاح» بيطلّعو، واشتري ليهو رصاص", why == "")
func _ammo_tap(id: String) -> void:
	var why := life.arms.buy_ammo(id)
	refresh()
	_say(why if why != "" else "الرصاص معاك", why == "")

func _fight() -> void:
	var f: Gunfight = hud.player.fight
	var ok: bool = not life.arms.list().is_empty()
	head(0, "جرّب سلاحك")
	var rows := [["aim", "حرامية في الخلا", "%d ملثّمين شرق المدينة. بيضربوك كمان" % Gunfight.GANG if ok else "اشتري سلاح أول", "ورّيني الدرب", func() -> void: f.start_trial(); close(), ok]]
	if f.trial != "": rows.append(["x", "خلّي التجربة", "الحرامية بيمشو", "خلاص", func() -> void: f.end_trial(); hud.guide.clear(); refresh()])
	var y := fill(32.0, rows)
	text(y + 8.0, "دمك هو الشريط الدايري حوالين صورتك. لو خلص بتصحى في أقرب مكان علاج، والعلاج بـ %d جنيه." % Arms.CARE, UiKit.SAND, 20)
	text(y + 46.0, "الأكل والنوم بيرجّعو الدم. الأطفال وأهلك والبهايم ما بيتصابو.", UiKit.DUST, 19)

# ------------------------------------------------------------------ حاجاتي: الشرا في الدكان
func _gear() -> void:
	head(0, "زينة الجمل (بتبان لما تركبو)")
	var rows := []
	for i in 2: rows.append([Gear.ITEMS[i]["icon"], Gear.ITEMS[i]["name"], "", gear_side(Gear.ITEMS[i]), _gear_tap.bind(Gear.ITEMS[i])])
	var y := fill(32.0, rows, 2, _body.size.y - 32.0 - _m[0] - 8.0)
	var h := minf(128.0, (_body.size.y - y - 84.0) * 0.5)
	for s: Array in [["لون التيشيرت" if hud.player.hero == "young_man" else "لون الجلابية", "robe"], ["لون الموتر", "moto"]]:
		head(y + 6.0, s[0])
		_swatches(y + 40.0, h, s[1]); y += h + 44.0

func _swatches(y: float, h: float, slot: String) -> void:
	var g := life.gear
	var list := gear_colors(slot)
	var w := (_w() - 4 * 12.0) / 5.0
	for i in list.size():
		var it: Dictionary = list[i]
		var own: bool = it["id"] == "" or g.has(it["id"])
		var on: bool = g.st()[slot] == it["id"]
		var b := UiKit.button("", false, 18, "picked" if on else "card")
		b.set_meta("says", it["name"])
		b.pressed.connect(_gear_tap.bind(it))
		UiKit.put(_body, b, Rect2(_w() - w - i * (w + 12.0), y, w, h))
		b.draw.connect(func() -> void:
			var r := minf(h * 0.34, w * 0.18)
			RoundBtn.disc(b, Vector2(w - r - 16.0, h * 0.5), r, Color(it["col"]), UiKit.GOLD if on else UiKit.DUST, 4.0 if on else 2.0, 1.5)
			word(b, 700, Rect2(10, 0, w - r * 2.0 - 36.0, 1), h * 0.32, it["name"], 20, UiKit.SAND)
			word(b, 700, Rect2(10, 0, w - r * 2.0 - 36.0, 1), h * 0.68, ("لابسو" if slot == "robe" else "شغّال") if on else ("عندك" if own else "%s جنيه" % UiKit.num(it["price"])), 17, UiKit.GREEN if on else UiKit.GOLD))
