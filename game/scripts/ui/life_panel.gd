class_name LifePanel
extends Control
## شاشة المعيشة: «الشغل» و«الشرا» (جوه دكان أو فريق أو قرية)، و«المعروض» (سوق المواشي)، و«إبلي» و«حاجاتي» و«المحفظة».
## الحساب كلو في core/living.gd، والشاشة دي بتعرض وبتنادي بس.

const W := 900.0
const H := 660.0
const TABS := {"lorry": ["اللواري", "car"], "trade": ["المعروض", "camel"], "work": ["الشغل", "sack"], "buy": ["الشرا", "food"], "gear": ["حاجاتي", "robe"], "herd": ["إبلي", "camel"], "own": ["أملاكي", "home"], "grove": ["الجنينة", "mango"], "crew": ["العمال", "hand"], "broker": ["السمسار", "mango"], "call": ["المكالمة", "bell"], "w_rickshaw": ["ركشة", "car"], "w_karo": ["كارو", "sack"], "w_lorry": ["لوري", "sack"], "w_car": ["عربية", "car"], "wallet": ["المحفظة", "wallet"]}
## التبويبات حسب المكان
const SHOWN := {"stop": ["work", "wallet"], "shop": ["work", "buy", "gear", "own", "wallet"], "house": ["own", "buy", "wallet"], "grove": ["grove", "own", "wallet"], "shade": ["crew", "broker", "lorry", "wallet"], "call": ["call", "own", "wallet"], "home": ["work", "buy", "herd", "wallet"], "camp": ["work", "buy", "wallet"], "cattle": ["trade", "herd", "work", "wallet"], "office": ["work", "wallet"], "yard_near": ["w_rickshaw", "w_karo", "wallet"], "yard_far": ["w_lorry", "w_car", "wallet"], "": ["wallet", "herd", "own", "gear"]}
const COL := {"food": Color("e8a04a"), "water": Color("6db3d6"), "rest": Color("8fd18a")}
const TOP := 216.0                       # بداية المحتوى

var hud: Hud
var life: Living
var station := {}                        # {} = فتحناها من زرار المحفظة
var tab := "wallet"
var busy := false
var _card := Panel.new()
var _body := Control.new()
var _title: Label
var _cash: Label
var _note: Label
var _bars := Control.new()
var _tabs := {}
var _dark := ColorRect.new()

func _init(h: Hud) -> void:
	hud = h
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_card.add_theme_stylebox_override("panel", UiKit.box(Color(0.11, 0.06, 0.03, 0.97), UiKit.GOLD, 24))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_card.size = Vector2(W, H)
	_title = UiKit.label("", 28, UiKit.GOLD)
	UiKit.put(_card, _title, Rect2(330, 14, W - 370, 48))
	_title.clip_text = true
	_cash = UiKit.label("", 32, UiKit.SAND, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.put(_card, _cash, Rect2(40, 12, 280, 52))
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.draw.connect(_draw_bars)
	UiKit.put(_card, _bars, Rect2(40, 70, W - 80, 48))
	for k: String in TABS:
		var b := UiKit.button(TABS[k][0], false, 23)
		b.pressed.connect(show_tab.bind(k))
		b.draw.connect(_draw_tab.bind(b, k))
		UiKit.put(_card, b, Rect2(40, 132, 200, 66))
		_tabs[k] = b
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(_card, _body, Rect2(0, TOP, W, H - TOP - 84))
	_note = UiKit.label("", 21, UiKit.WARN)
	UiKit.put(_card, _note, Rect2(250, H - 78, W - 290, 62))
	var no := UiKit.button("تمام", true, 26)
	no.pressed.connect(close)
	UiKit.put(_card, no, Rect2(40, H - 80, 190, 64))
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
	pick = -1; page = 0; _deal = ""; _for = ""
	show_tab(shown()[0])

func close() -> void:
	if not busy: visible = false

func shown() -> Array: return SHOWN[station.get("kind", "")] if station.get("own", true) or station["kind"] == "grove" else ["own", "wallet"]

func _draw_tab(b: Button, k: String) -> void:
	b.draw_texture_rect(RoundBtn.tex(TABS[k][1]), Rect2(b.size.x - 44, b.size.y * 0.5 - 14, 28, 28), false, UiKit.INK if k == tab else UiKit.GOLD)

func show_tab(t: String) -> void:
	tab = t; pick = -1; page = 0; _sure = -1; _naming = false
	_note.text = ""
	refresh()

func _say(t: String, good := false) -> void:
	_note.text = t
	_note.add_theme_color_override("font_color", UiKit.GREEN if good else UiKit.WARN)

# ------------------------------------------------------------------ المحتوى
func refresh() -> void:
	_title.text = "محفظتك" if station.is_empty() else str(station["name"])
	_cash.text = "%d جنيه" % life.money()
	_bars.queue_redraw()
	var list := shown()
	var tw := (W - 80.0 - (list.size() - 1) * 12.0) / list.size()
	for k: String in _tabs:
		var i := list.find(k)
		_tabs[k].visible = i >= 0
		if i < 0: continue
		UiKit.style(_tabs[k], k == tab)
		_tabs[k].position = Vector2(W - 40 - tw - i * (tw + 12.0), 132); _tabs[k].size = Vector2(tw, 66)
		_tabs[k].queue_redraw()
	for c in _body.get_children(): _body.remove_child(c); c.queue_free()
	match tab:
		"work": _work()
		"buy": _buy()
		"trade": _trade()
		"herd": _herd()
		"gear": _gear()
		"own": _own()
		"grove": _grove(station["id"])
		"crew": _crew()
		"broker": _broker()
		"lorry": _lorry()
		"call": _call()
		"w_rickshaw", "w_karo", "w_lorry", "w_car": _rides(tab.substr(2))
		_: _wallet()

## سطر: الكلام يمين، والمبلغ شمال، والكل زرار
func _row(y: float, text: String, side: String, f: Callable, on := true, x := 40.0, w := W - 80.0) -> Button:
	var b := UiKit.button("", false, 22)
	b.disabled = not on
	b.pressed.connect(f)
	UiKit.put(_body, b, Rect2(x, y, w, 60))
	var l := UiKit.label(text, 22, UiKit.SAND if on else Color(UiKit.SAND, 0.45))
	l.clip_text = true
	UiKit.put(b, l, Rect2(150, 0, w - 168, 60))
	UiKit.put(b, UiKit.label(side, 23, UiKit.GOLD if on else Color(UiKit.GOLD, 0.45), HORIZONTAL_ALIGNMENT_LEFT), Rect2(18, 0, 140, 60))
	return b

func _text(y: float, t: String, col := UiKit.SAND, fs := 21) -> void:
	UiKit.put(_body, UiKit.label(t, fs, col), Rect2(40, y, W - 80, 40))

func _work() -> void:
	if station["kind"] == "stop" and not life.errands.active(): _riders(); return
	var y := 0.0
	var er := {} if station["kind"] == "stop" else life.errands.offer(station)
	if life.errands.active(): y = _errand(y) + 12.0
	elif not life.job().is_empty(): _job(y); y += 142.0
	elif station["kind"] != "stop":
		if not er.is_empty():
			_row(y, life.errands.about(er), "%d جنيه" % er["pay"], _take_errand.bind(er)); y += 70.0
		var list := life.offers(station)
		if not er.is_empty() and (station["kind"] in ["home", "camp"]): list = list.slice(0, 2)          # المكان بيضيق مع جمل الجيران
		for o: Dictionary in list:
			_row(y, "وصّل %s إلى %s • %s" % [o["what"], o["to"], UiKit.dist(o["m"])], "%d جنيه" % o["pay"], _accept.bind(o))
			y += 70.0
		if y == 0.0 and not life.search.active(): _text(0, "ما في مشاوير هسه"); y = 48.0
	if station["kind"] == "stop": return
	y = _search(y)
	if station["kind"] == "shop":
		var why := life.work_block()
		_row(y, "يومية: تنزّل شوالات، 3 ساعات" if why == "" else "يومية: " + why, "%d جنيه" % Living.WORK_PAY, _day_work, why == "")
		y += 70.0
	if station["kind"] == "home":
		var n := life.milk_left()
		_text(y, "فضل ليك %d من النوق تحلبها الليلة. قرّب منها واضغط «احلب الناقة»" % n if n > 0 else "حلبت الليلة. اللبن بيتباع في الدكاكين، القرعة بـ %d" % Living.MILK_PRICE, Color(UiKit.SAND, 0.85))

## الركوب من الموقف (core/stations.gd)
func _rides(way: String) -> void:
	var ri := life.rides
	var list := ri.places(Stations.WAYS[way]["use"])
	var per := 5 if list.size() <= 5 else 4
	var y := 0.0
	for o: Dictionary in list.slice(page * per, page * per + per):
		_row(y, "%s • %s • %s" % [o["name"], UiKit.dist(o["m"]), Stations.time_text(Stations.hours(way, o["m"]))], "%d جنيه" % Stations.fare(way, o["m"]), _ride.bind(way, o)); y += 70.0
	if list.size() > per:
		var more := (page + 1) * per < list.size()
		_row(4 * 70.0, "أماكن تانية" if more else "ارجع للأول", "", func() -> void: page = page + 1 if more else 0; refresh())

func _ride(way: String, o: Dictionary) -> void:
	var why := life.rides.block(way, Stations.fare(way, o["m"]))
	if why != "": _say(why); return
	close(); life.rides.ride(way, o)

func _take_errand(o: Dictionary) -> void: life.errands.accept(o); close()

## الركاب المستنيين في الموقف ده
func _riders() -> void:
	var y := 0.0
	for o: Dictionary in life.fares.offers(station):
		_row(y, Fares.about(o), "%d جنيه" % o["pay"], func() -> void: life.fares.accept(station, o); close())
		y += 70.0
	_text(y + 6.0, "الأجرة بتستلمها لما ينزلو. وفي المكان البتوصلو بتلقى ركاب تانين" if y > 0.0 else "ما في ركاب هسه", Color(UiKit.SAND, 0.85))

## المشوار الكبير الماسكو. بيرجّع y الجاية
func _errand(y: float) -> float:
	var er := life.errands
	var e := er.d()
	var tt := er.time_text()
	if er.is_fare(): _text(y, "%s إلى %s • %d جنيه لما ينزلو" % [Fares.who(e["n"]), er.step()["to"], e["pay"]], UiKit.GOLD, 22)
	elif Errands.SPECIAL.has(e["id"]): _text(y, "%s • %s جنيه" % ["%s في البوفالة" % Groves.cartons(e["n"]) if e["id"] == "mango" else "لوري %s" % MangoRun.whose(e["who"]), UiKit.num(e["pay"])], UiKit.GOLD, 22)
	else: _text(y, "%s • خطوة %d من %d • %d جنيه%s" % [Errands.DEFS[e["id"]]["name"], e["i"] + 1, e["steps"].size(), e["pay"], " • " + tt if tt != "" else ""], UiKit.WARN if er.late() else UiKit.GOLD, 22)
	_row(y + 48, "%s: %s" % [er.step()["act"], er.step()["to"]], "الدرب", func() -> void: er.guide_me(); close(), true, 260, W - 300)
	var b := UiKit.button({"fare": "نزّلهم هنا", "mango": "رجّع الكراتين", "lorry": "خلّيت اللوري"}.get(e["id"], "خلّيت الشغلة"), false, 22)
	b.pressed.connect(func() -> void: er.cancel(); refresh())
	UiKit.put(_body, b, Rect2(40, y + 48, 208, 60))
	return y + 118.0

## جمل الجيران: العرض، أو الشغلة الماسكها. بيرجّع y الجاية
func _search(y: float) -> float:
	var se := life.search
	if se.active():
		var s := se.d()
		var fe := se.female()
		_text(y, ("لقيت %s بتاع%s %s. وصّل%s وليك %d جنيه" % [se.title(), "ة" if fe else "", s["name"], "ها" if fe else "و", s["pay"]]) if s["found"] else ("%s %s من %s • %d جنيه لو رجّعت%s" % [se.title(), "ضاعت" if fe else "ضاع", s["name"], s["pay"], "ها" if fe else "و"]), UiKit.GOLD, 22)
		_row(y + 48, "ورّيني الدرب" if s["found"] else "ورّيني الأثر", "", func() -> void: se.guide_me(); close(), true, W / 2 + 6, W / 2 - 46)
		_row(y + 48, "خلّيت الشغلة", "", _leave_search, true, 40, W / 2 - 46)
		return y + 118.0
	var o := se.offer(station)
	if o.is_empty(): return y
	var gone := "ضاعت" if se.female(o) else "ضاع"
	_row(y, "%s %s من %s، تقص الأثر؟" % [se.title(o), gone, o["name"] if station["kind"] == "home" else "الناس ديل"], "%d جنيه" % o["pay"], func() -> void: se.accept(o); close())
	return y + 70.0

func _leave_search() -> void:
	var why := life.search.cancel()
	refresh()
	if why != "": _say(why)

func _job(y: float) -> void:
	var j := life.job()
	_text(y, "معاك %s إلى %s • %d جنيه لما تسلّمها" % [j["what"], j["to"], j["pay"]], UiKit.GOLD, 22)
	_row(y + 48, "ورّيني الدرب", "", _guide, true, W / 2 + 6, W / 2 - 46)
	_row(y + 48, "رجّع الأمانة", "", _cancel, true, 40, W / 2 - 46)

func _buy() -> void:
	var i := 0
	var w := W / 2 - 46
	if station["kind"] == "shop" and life.bag("milk") > 0:
		_row(0, "بيع اللبن العندك (%d)" % life.bag("milk"), "%d جنيه" % (life.bag("milk") * Living.MILK_PRICE), _sell)
		i = 2
	for id: String in Living.SELLS[station["kind"]]:
		var g: Dictionary = Living.GOODS[id]
		var t := str(g["name"]) + (" (معاك %d)" % life.bag(id) if g.has("bag") else "")
		_row((i / 2) * 70.0, t, "%d جنيه" % g["price"] if g["price"] > 0 else "بلاش", _purchase.bind(id), true, 40.0 if i % 2 else W / 2 + 6, w)
		i += 1

func _wallet() -> void:
	var y := 0.0
	if life.errands.active(): y = _errand(y)
	elif not life.job().is_empty(): _job(y); y += 118.0
	if life.search.active(): y = _search(y)
	var w := (W - 80.0 - 24.0) / 3.0
	var i := 0
	for a: Array in [["zad", "كُل زاد"], ["jerry", "اشرب موية"], ["milk", "اشرب لبن"]]:
		_row(y, a[1], "معاك %d" % life.bag(a[0]), _use.bind(a[0]), life.bag(a[0]) > 0, W - 40 - w - i * (w + 12), w)
		i += 1
	y += 72.0
	if y > _body.size.y - 74.0: return
	_text(y, "آخر الداخل والطالع", UiKit.GOLD, 22)
	y += 40.0
	var lg: Array = life.d()["log"]
	if lg.is_empty(): _text(y, "لسه ما في حركة. بتلقى شغل في الدكاكين والفرقان والقرى", Color(UiKit.SAND, 0.8))
	for e: Dictionary in lg.slice(0, int((_body.size.y - y) / 34.0)):
		var in_c := UiKit.GREEN if e["n"] > 0 else UiKit.WARN
		UiKit.put(_body, UiKit.label(e["what"], 20), Rect2(300, y, W - 340, 34))
		UiKit.put(_body, UiKit.label("%s %d جنيه" % ["دخل" if e["n"] > 0 else "طلع", absi(e["n"])], 20, in_c, HORIZONTAL_ALIGNMENT_LEFT), Rect2(40, y, 250, 34))
		y += 34.0

# ------------------------------------------------------------------ الإبل
var pick := -1                           # الجمل المفتوح في الدفتر (uid)
var page := 0
var _naming := false
var _sure := -1                          # ضغط «بيعو» مرة: بنسأل أول
const PER_PAGE := 8

## صورة صغيرة: ظل الجمل بلون جلدو
func _camel_pic(at: Control, r: Rect2, hide: String, a := 1.0) -> void:
	var bg := Panel.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", UiKit.box(Color("705138"), Color.TRANSPARENT, 12))
	UiKit.put(at, bg, r)
	var t := TextureRect.new()
	t.texture = RoundBtn.tex("camel")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.modulate = Color(Color(HerdBook.LOOK[hide]), a)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(bg, t, Rect2(Vector2(5, 2), r.size - Vector2(10, 4)))

func _trade() -> void:
	var bk := life.book
	_text(0, "%s • عندك %d راس" % [HerdBook.day_text(Living.today()) if bk.market_open() else "السوق قافل. بيفتح من 7 الصباح لحدي 5 ونص", bk.mine().size()], UiKit.GOLD, 21)
	var i := 0
	var w := W / 2 - 46
	for o: Dictionary in bk.offers():
		var b := _row(46.0 + (i / 2) * 146.0, "", "", _buy_camel.bind(o), bk.market_open(), 40.0 if i % 2 else W / 2 + 6, w)
		b.size.y = 134
		_camel_pic(b, Rect2(w - 142, 12, 130, 110), o["hide"], 1.0 if not b.disabled else 0.5)
		UiKit.put(b, UiKit.label(HerdBook.title(o["id"], o["hide"], o["build"], o["k"]), 24), Rect2(12, 10, w - 164, 38))
		var n: Array = HerdBook.NOTE.get(o["build"], ["", ""])
		var t: String = "بيكبر ويتركب بعد %s" % HerdBook.count(int(HerdBook.GROW_DAYS) - HerdBook.calf_days(o["id"]), "يوم", "يومين", "أيام", "يوم") if o["build"] == "Calf" else ("فيها لبن كل يوم" if o["build"] == "Cow" else n[1 if HerdBook.female(o["id"], o["build"]) else 0])
		UiKit.put(b, UiKit.label(t, 18, Color(UiKit.SAND, 0.75)), Rect2(12, 48, w - 164, 30))
		UiKit.put(b, UiKit.label("%d جنيه" % o["price"], 26, UiKit.GOLD if life.money() >= o["price"] else UiKit.WARN), Rect2(12, 82, w - 164, 42))
		i += 1
	if i == 0: _text(60, "المعروض خلص الليلة. تعال بكرة")

func _herd() -> void:
	var bk := life.book
	var list := bk.mine()
	if pick >= 0 and bk.find(pick): _one(bk.find(pick)); return
	pick = -1
	page = clampi(page, 0, (list.size() - 1) / PER_PAGE)
	var w := W / 2 - 46
	for i in range(page * PER_PAGE, mini(list.size(), (page + 1) * PER_PAGE)):
		var c: BishariCamel = list[i]
		var k := i - page * PER_PAGE
		var b := _row((k / 2) * 72.0, "", "", _open_one.bind(c.uid), true, 40.0 if k % 2 else W / 2 + 6, w)
		b.size.y = 66
		_camel_pic(b, Rect2(w - 72, 6, 64, 54), c.hide_name)
		UiKit.put(b, UiKit.label(bk.called(c), 21), Rect2(130, 4, w - 212, 32))
		UiKit.put(b, UiKit.label((bk.looks(c) + " • " if bk.name_of(c.uid) != "" else "") + bk.where(c), 16, Color(UiKit.SAND, 0.7)), Rect2(130, 34, w - 212, 26))
		if bk.gives_milk(c): UiKit.put(b, UiKit.label("لبن", 18, Color("cfe3ff"), HORIZONTAL_ALIGNMENT_LEFT), Rect2(16, 0, 100, 66))
	var y := 4 * 72.0 + 4.0
	var bw := 150.0
	if list.size() > PER_PAGE:
		var n := UiKit.button("الباقي" if page == 0 else "الأوائل", false, 21)
		n.pressed.connect(func() -> void: page = 1 - page; refresh())
		UiKit.put(_body, n, Rect2(40, y, bw, 58))
	UiKit.put(_body, UiKit.label("إبلك %d راس. اضغط أي واحد عشان تشوف سعرو ومكانو" % list.size(), 20, Color(UiKit.SAND, 0.85)), Rect2(200, y, W - 240, 58))

func _open_one(uid: int) -> void: pick = uid; _sure = -1; _naming = false; _note.text = ""; refresh()

func _one(c: BishariCamel) -> void:
	var bk := life.book
	_camel_pic(_body, Rect2(W - 40 - 270, 0, 270, 232), c.hide_name)
	var w := W - 80.0 - 290.0
	if _naming: _name_it(c, w); return
	var o := "ها" if HerdBook.female(c.uid, c.build_name) else "و"          # بيعو / بيعها
	UiKit.put(_body, UiKit.label(bk.called(c), 32, UiKit.GOLD), Rect2(220, 0, w - 180, 50))
	var nb := UiKit.button("غيّر الاسم" if bk.name_of(c.uid) != "" else ("سمّيها" if HerdBook.female(c.uid, c.build_name) else "سمّيهو"), false, 21)
	nb.pressed.connect(func() -> void: _naming = true; _note.text = ""; refresh())
	UiKit.put(_body, nb, Rect2(40, 0, 164, 54))
	var about: Array = [bk.looks(c)] if bk.name_of(c.uid) != "" else []
	if bk.child_of(c) != "": about.append(bk.child_of(c))
	about.append(bk.age_text(c))
	if bk.note(c) != "" and c.build_name != "Calf": about.append(bk.note(c))
	UiKit.put(_body, UiKit.label(" • ".join(about), 21), Rect2(40, 56, w, 34))
	UiKit.put(_body, UiKit.label("مكان%s: %s" % [o, bk.where(c)], 21), Rect2(40, 92, w, 34))
	var here := bk.beside(c)
	UiKit.put(_body, UiKit.label("سعر%s الليلة %d جنيه%s" % [o, bk.sale_price(c), "" if here else " عن طريق السمسار"], 22, UiKit.GREEN), Rect2(40, 130, w, 36))
	if not here: UiKit.put(_body, UiKit.label("لو جبت%s معاك السوق: %d جنيه" % [o, bk.market_price(c)], 18, Color(UiKit.SAND, 0.75)), Rect2(40, 166, w, 30))
	var acts := [["رجوع", func() -> void: pick = -1; _note.text = ""; refresh(), false]]
	var lost := bk.stray.is_lost(c)
	if lost: acts.append(["ورّيني أثر" + o, func() -> void: hud.guide.set_dest(bk.stray.guide_point(), "أثر " + bk.called(c), true); close(), true])
	if not c.ridden and not lost and not bk.at_home(c):
		acts.append(["رسّل%s لأهلك" % o, func() -> void: bk.send_home(c); refresh(); _say("الولد ساق%s لأهلك" % o, true), false])
	if not c.ridden and not lost: acts.append(["ورّيني مكان" + o, func() -> void: hud.guide.set_dest(Vector2(c.position.x, c.position.z), bk.called(c), true); close(), false])
	if not c.ridden and bk._away(c) <= CamelCall.HEAR and bk._away(c) > 8.0:
		acts.append(["نادي" + ("ها" if o == "ها" else "هو"), _call_camel.bind(c), station.get("kind") != "cattle"])
	var why := bk.sale_block(c)
	if station.get("kind") == "cattle": acts.append([("أيوة، بيع" if _sure == c.uid else "بيع") + o, _sell_camel.bind(c), why == ""])
	var bw := (W - 80.0 - (acts.size() - 1) * 12.0) / acts.size()
	for i in acts.size():
		var b := UiKit.button(acts[i][0], acts[i][2], 23)
		b.pressed.connect(acts[i][1])
		b.disabled = str(acts[i][0]).contains("بيع") and why != ""
		UiKit.put(_body, b, Rect2(40 + i * (bw + 12.0), 250, bw, 66))
	if why != "" and station.get("kind") == "cattle" and _note.text == "": _say(why)

func _call_camel(c: BishariCamel) -> void:
	var why := life.book.call_camel(c)
	if why == "": close(); return
	if life.book.name_of(c.uid) == "": _naming = true
	refresh()
	_say(why)

## الاسم: من المقترحات بلمسة، أو كتابة
func _name_it(c: BishariCamel, w: float) -> void:
	var bk := life.book
	var done := func(t: String) -> void:
		if HerdBook.clean_name(t) == "" and bk.name_of(c.uid) == "": _say("اكتب اسم أو اختار واحد"); return
		bk.set_name_of(c.uid, t)
		_naming = false
		DisplayServer.virtual_keyboard_hide()
		refresh()
		_say("تاني اسمو %s" % bk.called(c) if not HerdBook.female(c.uid, c.build_name) else "تاني اسمها %s" % bk.called(c), true)
	var e := LineEdit.new()
	e.text = bk.name_of(c.uid)
	e.placeholder_text = "اكتب الاسم"
	e.max_length = HerdBook.NAME_MAX
	e.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	e.context_menu_enabled = false
	e.add_theme_font_size_override("font_size", 28)
	e.add_theme_color_override("font_color", UiKit.SAND)
	e.add_theme_stylebox_override("normal", UiKit.box(Color(0.05, 0.03, 0.02, 0.95), Color(UiKit.GOLD, 0.7), 14))
	e.add_theme_stylebox_override("focus", UiKit.box(Color(0.05, 0.03, 0.02, 0.95), UiKit.GOLD, 14, 3))
	e.text_submitted.connect(done)
	UiKit.put(_body, e, Rect2(200, 0, w - 160, 66))
	var ok := UiKit.button("احفظ", true, 24)
	ok.pressed.connect(func() -> void: done.call(e.text))
	UiKit.put(_body, ok, Rect2(40, 0, 146, 66))
	var list: Array = HerdBook.SUGGEST[1 if HerdBook.female(c.uid, c.build_name) else 0]
	var bw := (w - 20.0) / 3.0
	for i in list.size():
		var b := UiKit.button(list[i], false, 23)
		b.pressed.connect(done.bind(list[i]))
		UiKit.put(_body, b, Rect2(40 + w - bw - (i % 3) * (bw + 10.0), 86 + (i / 3) * 72.0, bw, 62))
	var back := UiKit.button("رجوع", false, 23)
	back.pressed.connect(func() -> void: _naming = false; _note.text = ""; DisplayServer.virtual_keyboard_hide(); refresh())
	UiKit.put(_body, back, Rect2(40, 250, 180, 66))

## كيبورد التلفون بيغطي نص الشاشة: نرفع اللوحة عشان الاسم يفضل باين
func _process(_dt: float) -> void:
	if not visible or _card == null: return
	var up := _naming and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and DisplayServer.virtual_keyboard_get_height() > 0
	var y := roundf((size.y - H) * 0.5) - (TOP - 14.0 if up else 0.0)
	if absf(_card.position.y - y) > 0.5: _card.position.y = y

func _buy_camel(o: Dictionary) -> void:
	var why := life.book.buy(o)
	refresh()
	_say(why if why != "" else "مبروك! %s بقى حقك. واقف جنبك، أو رسّلو لأهلك من «إبلي»" % HerdBook.title(o["id"], o["hide"], o["build"]), why == "")

func _sell_camel(c: BishariCamel) -> void:
	var n := life.book.sale_price(c)
	if _sure != c.uid:
		_sure = c.uid; refresh()
		_say("متأكد؟ بتستلم %d جنيه، وما بترجع فيها" % n)
		return
	_sure = -1
	var t := life.book.called(c)
	var why := life.book.sell(c)
	pick = -1
	refresh()
	_say(why if why != "" else "بعت %s بـ %d جنيه" % [t, n], why == "")

# ------------------------------------------------------------------ أملاكي: البيوت والعربيات
func _own() -> void:
	var pl: Player = hud.player
	var y := 0.0
	if station.get("kind") == "house" and not station["own"]:
		var h := Homes.get_home(station["id"])
		_text(0, h["note"], UiKit.SAND, 24)
		_text(42, "البيت بيبقى حقك طوالي: تنوم فيهو كم ساعة ما عايز، وتاكل وتشرب، وتقيف عربيتك جوه", Color(UiKit.SAND, 0.8), 20)
		var b := UiKit.button("اشتري البيت بـ %d جنيه" % h["price"], true, 28)
		b.pressed.connect(_buy_home.bind(h["id"]))
		UiKit.put(_body, b, Rect2(W / 2 - 230, 104, 460, 78))
		_text(206, "شوف جوه أول. الباب فاتح", Color(UiKit.SAND, 0.8), 20)
		return
	if page == 2 and Groves.owned(_seen): _my_grove(_seen); return
	if page > 0: _groves(); return
	for h: Dictionary in Homes.LIST:
		var own := Homes.owned(h["id"])
		_home_row(y, h["name"] + " • " + h["note"], "بيتك • ورّيني" if own else "%d جنيه" % h["price"], "home", _to_home.bind(h), own); y += 64.0
	var have := Groves.mine().size()
	_home_row(y, "جناين المانجو" + ("" if have else " • تشتري المحصول أو الأرض"), ("عندك %d" % have) if have else "شوف", "mango", func() -> void: page = 1; _note.text = ""; refresh(), have > 0); y += 64.0
	var w := W / 2 - 46
	for k: String in ["cruiser", "buffalo"]:
		var c := pl.car(k)
		var x := W / 2 + 6 if k == "cruiser" else 40.0
		if c: _home_row(y, c.label, "ورّيني", "car", _to_car.bind(c), true, x, w)
		elif k == "buffalo": _home_row(y, Car.SPECS[k]["name"], "%d جنيه" % Homes.BUFFALO, "car", _buy_buffalo, false, x, w, station.get("kind") == "shop")
	if station.get("kind") != "shop" and pl.car("buffalo") == null and _note.text == "":
		_note.text = "البوفالة بتتشرى من أي دكان، والبيت من مكانو"; _note.add_theme_color_override("font_color", Color(UiKit.SAND, 0.8))

## جناينو، والمعروضة الأقرب. for_broker = عند السمسار في ضل العمال: بيع أول
func _groves(for_broker := false) -> void:
	var y := 0.0
	for id: String in Groves.mine():
		if y > 250.0: break
		var c := life.groves.book(id)
		var t := "جاهزة: %s" % Groves.cartons(c["stock"]) if c["stock"] > 0 else ("العمال شغالين" if c["busy"] else _when_ripe())
		_home_row(y, "%s • %d شجرة • %s" % [Groves.title(id), Groves.size_of(id), t], "أرضك" if Groves.kind(id) == "land" else "محصولها", "mango", _look_at.bind(id), true); y += 64.0
	for id: String in life.groves.nearest(5):
		if y > 200.0: break
		var crop := MangoTrade.crop_open(Groves.season())
		_home_row(y, "%s • %d شجرة • %s" % [Groves.plot(id)["name"], Groves.size_of(id), UiKit.dist(Groves.board_at(id).distance_to(life._here()))], ("محصول %s" % UiKit.num(MangoTrade.fair_crop(id, Groves.season()))) if crop else UiKit.num(Groves.price(id)), "mango", _to_grove.bind(id), false); y += 64.0
	if not for_broker: _back(y + 6, func() -> void: page = 0)
	UiKit.put(_body, UiKit.label("اضغط على جنينة معروضة نورّيك الدرب، وصاحبها بتلقاهو عند اللوحة" if y < 300.0 else "", 20, Color(UiKit.SAND, 0.8)), Rect2(230, y + 6, W - 270, 58))

func _back(y: float, f: Callable, h := 54.0) -> void:
	var b := UiKit.button("رجوع", false, 22)
	b.pressed.connect(func() -> void: f.call(); _sure = -1; _note.text = ""; refresh())
	UiKit.put(_body, b, Rect2(40, y, 180, h))

var _seen := ""                          # الجنينة المفتوحة من بعيد (أملاكي أو السمسار)
func _look_at(id: String) -> void: _seen = id; page = 2; _sure = -1; _note.text = ""; refresh()

func _to_grove(id: String) -> void:
	hud.guide.set_dest(Groves.board_at(id), Groves.title(id) if Groves.owned(id) else str(Groves.plot(id)["name"])); close()
func _to_shade() -> void: hud.guide.set_dest(MangoTrade.SHADE, MangoTrade.SHADE_NAME); close()

static func _when_ripe() -> String:
	var s := Groves.season()
	if s["on"]: return "المانجو ناضجة"
	var h: float = s["from"] - WorldClock.t
	return "بتنضج " + ("الليلة" if h < 14.0 else "بعد %s" % HerdBook.count(ceili(h / 24.0), "يوم", "يومين", "أيام", "يوم"))

## القطعة الواقف فيها، أو المفتوحة من بعيد
var _deal := ""                          # بنتفاوض على: crop أو land
var _say_n := 0                          # السعر البتعرضو
func _grove(id: String) -> void:
	if Groves.owned(id): _my_grove(id); return
	var n := Groves.size_of(id)
	var s := Groves.season()
	if _deal != "": _haggle(id); return
	_text(0, "%d شجرة مانجو. صاحبها ساكن في %s" % [n, str(Groves.plot(id)["where"]).get_slice(" — ", 0)], UiKit.SAND, 24)
	var est := roundi(Groves.crop(id, s["big"]) / 10.0) * 10
	_text(38, "الموسم الجاي حوالي %d كرتونة%s • %s" % [est, "" if s["big"] else " (خريف، خفيف)", _when_ripe()], UiKit.GOLD, 21)
	var open := MangoTrade.crop_open(s)
	_home_row(88, "محصول الموسم ده بس" if open else "المحصول بيتباع لما الشجر يزهر", ("%s جنيه" % UiKit.num(life.groves.trade.talk(id, "crop")["ask"])) if open else "", "mango", _start.bind(id, "crop"), false, 40.0, W - 80.0, open)
	_text(150, "تجيب العمال وتبيع الكراتين. بتربح أو بتخسر حسب الشجر والسعر، والأرض بتفضل لصاحبها", Color(UiKit.SAND, 0.8), 19)
	_home_row(204, "الأرض كلها، بتدوم معاك", "%s جنيه" % UiKit.num(life.groves.trade.talk(id, "land")["ask"]), "home", _start.bind(id, "land"), false)
	_text(266, "محصولها حقك كل موسم، وممكن تبيعها بعدين", Color(UiKit.SAND, 0.8), 19)
	if not MangoTrade.owner_here(): _text(306, "صاحبها مشى بيتو. تعال ليهو النهار", UiKit.WARN, 20)

func _start(id: String, kind: String) -> void:
	_deal = kind
	_say_n = MangoTrade.nice(life.groves.trade.talk(id, kind)["ask"] * 0.9)
	_note.text = ""; refresh()

func _haggle(id: String) -> void:
	var t := life.groves.trade.talk(id, _deal)
	var ask: int = t["ask"]
	_say_n = mini(_say_n, ask)
	_text(0, "صاحبها داير %s جنيه في %s" % [UiKit.num(ask), "محصول الموسم" if _deal == "crop" else "الأرض كلها"], UiKit.GOLD, 25)
	_text(38, MangoTrade.look_of(id, Groves.season()) if _deal == "crop" else "%d شجرة، وبتدوم معاك كل السنين" % Groves.size_of(id), UiKit.SAND, 21)
	var step := 10 if ask < 1000 else (100 if ask < 12000 else 500)
	for q: Array in [["−", W / 2 - 230.0, -step], ["+", W / 2 + 140.0, step]]:
		var b := UiKit.button(q[0], false, 38)
		b.disabled = t["left"] <= 0
		b.pressed.connect(func() -> void: _say_n = clampi(_say_n + q[2], step, ask); refresh())
		UiKit.put(_body, b, Rect2(q[1], 92, 90, 72))
	UiKit.put(_body, UiKit.label("%s جنيه" % UiKit.num(_say_n), 32, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER), Rect2(W / 2 - 130, 92, 260, 72))
	var go := UiKit.button("اعرض عليهو", true, 26)
	go.disabled = t["left"] <= 0
	go.pressed.connect(_offer.bind(id))
	UiKit.put(_body, go, Rect2(W / 2 + 10, 184, 400, 70))
	var yes := UiKit.button("موافق بـ %s" % UiKit.num(ask), false, 26)
	yes.pressed.connect(func() -> void: _say_n = ask; _offer(id))
	UiKit.put(_body, yes, Rect2(40, 184, 400, 70))
	_text(268, "باقي ليك %s في الكلام" % HerdBook.count(t["left"], "محاولة", "محاولتين", "محاولات", "محاولة") if t["left"] > 0 else "قال آخر كلام الليلة", Color(UiKit.SAND, 0.8), 20)
	_back(288, func() -> void: _deal = "", 50.0)

func _offer(id: String) -> void:
	var r: Array = life.groves.trade.bid(id, _deal, _say_n)
	if r[0]: _deal = ""; station = life.groves.station(life._here())
	refresh()
	_say(r[1], r[0])

## جنينتي: العمال، والسمسار، والتاجر، وبيع الأرض
func _my_grove(id: String) -> void:
	var gr := life.groves
	var g: Dictionary = Groves.mine()[id]
	var c := gr.book(id)
	var s := Groves.season()
	var land: bool = g["kind"] == "land"
	_text(-4, "%s • %d شجرة • %s" % ["أرضك" if land else "محصول الموسم ده حقك", Groves.size_of(id), _when_ripe()], UiKit.GOLD, 22)
	if s["on"]: _text(28, "في الشجر %s • جاهزة للبيع %s%s" % [UiKit.num(c["left"]), UiKit.num(c["stock"]), "" if land else " • اشتريتو بـ %s" % UiKit.num(g["paid"])], UiKit.SAND, 21)
	else: _text(28, "المتوقع حوالي %d كرتونة%s" % [roundi(c["crop"] / 10.0) * 10, "" if s["big"] else " (موسم الخريف خفيف)"], UiKit.SAND, 21)
	var y := 70.0
	var hired: bool = s["on"] and g["hire"] >= 0.0
	var t := "العمال بيجو لما المانجو تنضج"
	if s["on"]: t = ("العمال شغالين: لقّطو %d كرتونة" % c["men"]) if c["busy"] else ("العمال خلّصو الشجر" if hired else ("الشجر كلو اتلقط" if c["left"] <= 0 else "جيب عمال من «ضل العمال»"))
	var want: bool = s["on"] and not hired and c["left"] > 0
	_row(y, t, "ورّيني الدرب" if want else "", _to_shade, want); y += 62.0
	if not g["deal"].is_empty(): _row(y, "عربية تاجر %s جاية تشيل %s" % [MangoTrade.city(g["deal"]), Groves.cartons(g["deal"]["n"])], "%s جنيه" % UiKit.num(g["deal"]["sum"]), refresh, false)
	elif not g["offer"].is_empty(): _row(y, "تاجر %s مستني ردك" % MangoTrade.city(g["offer"]), "رد عليهو", _answer.bind(id))
	else: _row(y, "التجار بيتصلو لما الكراتين تجهز", "", refresh, false)
	y += 62.0
	var bed: Array = gr.run.load_sum(id)
	if tab == "grove" and c["stock"] > 0:                # واقف في الجنينة: للسمسار كلها، أو تشحن براك
		var w := W / 2 - 45
		_row(y, "للسمسار: %s" % Groves.cartons(c["stock"]), "%s جنيه" % UiKit.num(gr.value(id)), _sell_mango.bind(id), true, 40.0, w)
		_row(y, "اشحن السوق: %s" % Groves.cartons(bed[0]), "%s جنيه" % UiKit.num(bed[1]), _load_up.bind(id), true, W / 2 + 5, w); y += 62.0
	else: _row(y, "بيع للسمسار هسه: %s" % Groves.cartons(c["stock"]) if c["stock"] > 0 else "السمسار: ما في كراتين جاهزة", "%s جنيه" % UiKit.num(gr.value(id)) if c["stock"] > 0 else "", _sell_mango.bind(id), c["stock"] > 0); y += 62.0
	if land: _row(y, "متأكد؟ اضغط تاني عشان تبيع الأرض" if _sure == 1 else "بيع الأرض للسمسار", "%s جنيه" % UiKit.num(gr.trade.land_broker(id)), _sell_land.bind(id, true)); y += 62.0
	if tab == "grove": return
	_back(320, func() -> void: page = 1 if tab == "own" else 0, 40.0)
	var b := UiKit.button("ورّيني الدرب", false, 21)
	b.pressed.connect(_to_grove.bind(id))
	UiKit.put(_body, b, Rect2(240, 320, 220, 40))

func _answer(id: String) -> void:
	station = {"kind": "call", "name": "التلفون", "id": id}
	show_tab("call")

func _sell_mango(id: String) -> void:
	var v := life.groves.value(id)
	var why := life.groves.sell(id)
	refresh()
	_say(why if why != "" else "السمسار اشترى المانجو. استلمت %s جنيه" % UiKit.num(v), why == "")

func _sell_land(id: String, broker: bool) -> void:
	if _sure != 1: _sure = 1; refresh(); return
	_sure = -1
	var why := life.groves.trade.sell_land(id, broker)
	if why == "":
		if page == 2: page = 1 if tab == "own" else 0
		if tab == "grove": close(); hud._say("بعت الأرض"); return
	refresh()
	_say(why if why != "" else "بعت الأرض", why == "")

# ------------------------------------------------------------------ التلفون (core/mango_trade.gd)
func _call() -> void:
	var all := MangoTrade.calls()
	if station.has("id"): all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] == station["id"] and b[0] != station["id"])
	if all.is_empty(): _text(20, "ما في مكالمات هسه", UiKit.SAND, 24); return
	var id: String = all[0][0]
	var g: Dictionary = Groves.mine()[id]
	var tr := life.groves.trade
	var offer: bool = all[0][1] == "offer"
	var left: float = g[all[0][1]]["until"] - WorldClock.t
	if offer:
		var q := tr.offer_sum(id)
		_text(0, "تاجر من %s: السلام عليكم، سمعت عندك مانجو" % MangoTrade.city(g["offer"]), UiKit.SAND, 24)
		_text(44, "بشتري %s، الكرتونة بـ %s جنيه" % [Groves.cartons(q[0]), String.num(g["offer"]["p"], 1)], UiKit.SAND, 24)
		_text(86, "يعني %s جنيه، وبرسل عربيتي تشيلها" % UiKit.num(q[1]), UiKit.GOLD, 27)
		_text(130, "السمسار بيدفع فيها %s جنيه" % UiKit.num(int(q[0] * Groves.carton_price(Groves.season()))), Color(UiKit.SAND, 0.8), 20)
	else:
		_text(0, "زول داير يشتري أرض %s" % Groves.plot(id)["name"], UiKit.SAND, 24)
		_text(44, "بيدفع %s جنيه" % UiKit.num(g["bid"]["p"]), UiKit.GOLD, 28)
		_text(90, "سعرها عند أصحاب الجناين %s جنيه" % UiKit.num(Groves.price(id)), Color(UiKit.SAND, 0.8), 21)
	var yes := UiKit.button("موافق" if offer else ("متأكد؟ اضغط تاني" if _sure == 1 else "بيع الأرض"), true, 28)
	yes.pressed.connect(_yes.bind(id) if offer else _sell_land.bind(id, false))
	UiKit.put(_body, yes, Rect2(W - 40 - 300, 184, 300, 78))
	if offer:
		var up := UiKit.button("زيدني شوية", false, 26)
		up.pressed.connect(func() -> void: var t := tr.more(id); refresh(); _say(t, t.begins_with("طيب")))
		UiKit.put(_body, up, Rect2(300, 184, 240, 78))
	var no := UiKit.button("لا، شكراً", false, 26)
	no.pressed.connect(func() -> void:
		if offer: tr.refuse(id)
		else: tr.no_bid(id)
		refresh())
	UiKit.put(_body, no, Rect2(40, 184, 240, 78))
	_text(278, "العرض بينتهي بعد %s" % HerdBook.count(maxi(1, ceili(left)), "ساعة", "ساعتين", "ساعات", "ساعة"), Color(UiKit.SAND, 0.8), 20)

func _yes(id: String) -> void:
	var why := life.groves.trade.accept(id)
	refresh()
	_say(why if why != "" else "اتفقتو. العربية جاية الجنينة، والقروش لما تشحن", why == "")

# ------------------------------------------------------------------ ضل العمال
var _for := ""                           # العمال لأي جنينة
func _crew() -> void:
	var tr := life.groves.trade
	if not MangoTrade.gathered():
		_text(0, "العمال بيتلمّو هنا في موسم المانجو، من الصباح بدري لحدي الضهر", UiKit.SAND, 23)
		_text(44, _when_ripe() if not Groves.season()["on"] else "المانجو ناضجة. تعال الصباح", UiKit.GOLD, 23)
		return
	var list := tr.need_men()
	if list.is_empty(): _text(0, "ما عندك جنينة محتاجة عمال. اشتري محصول أول", UiKit.SAND, 23); return
	if list.size() == 1: _for = list[0]
	if not _for in list:
		_text(0, "العمال لأي جنينة؟", UiKit.SAND, 23)
		for i in mini(5, list.size()):
			var id: String = list[i]
			_home_row(44 + i * 62.0, "%s • في الشجر %s" % [Groves.title(id), Groves.cartons(life.groves.book(id)["left"])], "ده", "mango", func() -> void: _for = id; refresh(), false)
		return
	var all: int = life.groves.book(_for)["left"]
	_text(0, "%s: في الشجر %s" % [Groves.title(_for), Groves.cartons(all)], UiKit.GOLD, 24)
	var y := 48.0
	for n: int in MangoTrade.TEAMS:
		var can := tr.reach(_for, n)
		var d: float = all / (n * MangoTrade.EACH) / 8.3
		var t := "بيلحقو %d كرتونة بس قبل آخر الموسم" % can if can < all else ("بيخلّصو في أقل من يوم" if d < 1.0 else "بيخلّصو في حوالي %s" % HerdBook.count(ceili(d), "يوم", "يومين", "أيام", "يوم"))
		_row(y, "%s • %s" % [HerdBook.count(n, "عامل", "عاملين", "عمال", "عامل"), t], "%s جنيه" % UiKit.num(tr.wage(_for, n)), _hire.bind(_for, n)); y += 66.0
	_text(y + 2, "الأجرة بتندفع هسه، وبيمشو الجنينة طوالي", Color(UiKit.SAND, 0.8), 20)
	if list.size() > 1: _back(300, func() -> void: _for = "")

func _hire(id: String, n: int) -> void:
	var why := life.groves.trade.hire(id, n)
	_for = ""
	refresh()
	_say(why if why != "" else "اتفقتو. العمال ماشين جنينتك هسه", why == "")

func _broker() -> void:
	if page == 2 and Groves.owned(_seen): _my_grove(_seen); return
	if not MangoTrade.broker_here(): _text(0, "السمسار بيجي النهار", UiKit.SAND, 23); return
	_groves(true)

## سواقة لوري التاجر بأجرة (core/mango_run.gd)
func _lorry() -> void:
	var run := life.groves.run
	if life.errands.active(): _errand(0); return
	if not MangoRun.wanted(): _text(0, "اللواري بتشحن هنا في موسم المانجو، بالنهار. تعال نشوف ليك واحد تسوقو", UiKit.SAND, 23); return
	_text(0, "التاجر عندو لوري مليان ومحتاج سواق", UiKit.GOLD, 24)
	var y := 48.0
	for o: Dictionary in run.offers():
		_row(y, "لوري %s • %s • %s" % [MangoRun.whose(o["who"]), o["to"], UiKit.dist(o["m"])], "%d جنيه" % o["pay"], _drive.bind(o)); y += 70.0
	_text(y + 4, "الأجرة لما تسلّم، وبترجع هنا مع زول ماشي المدينة. عربيتك بتستناك" if y > 48.0 else "شايل أمانة. خلّصها أول وتعال", Color(UiKit.SAND, 0.85), 20)

func _drive(o: Dictionary) -> void:
	var why := life.groves.run.drive(o)
	if why == "": close()
	else: _say(why)

func _load_up(id: String) -> void:
	var why := life.groves.run.load_up(id)
	if why == "": close()
	else: _say(why)

func _home_row(y: float, text: String, side: String, ic: String, f: Callable, own: bool, x := 40.0, w := W - 80.0, on := true) -> void:
	var b := _row(y, text, side, f, on, x, w)
	b.size.y = 58
	b.draw.connect(func() -> void: b.draw_texture_rect(RoundBtn.tex(ic), Rect2(w - 46, 13, 32, 32), false, UiKit.GREEN if own else UiKit.GOLD))
	(b.get_child(0) as Label).size.x -= 42
	if own: (b.get_child(1) as Label).add_theme_color_override("font_color", UiKit.GREEN)

func _to_home(h: Dictionary) -> void:
	if station.get("id", "") == h["id"]: _say("أنت في بيتك. السرير جوه الأوضة", true); return
	hud.guide.set_dest(Homes.gate(h), h["name"]); close()

func _to_car(c: Motorbike) -> void:
	hud.guide.set_dest(Vector2(c.position.x, c.position.z), c.label, true); close()

func _buy_home(id: String) -> void:
	var why := life.homes.buy(id)
	if why == "": station = Living.station(life._here())
	refresh()
	_say(why if why != "" else "مبروك البيت! السرير جوه الأوضة: قرّب منو واضغط «نوم»", why == "")

func _buy_buffalo() -> void:
	var why := life.homes.buy_buffalo()
	refresh()
	_say(why if why != "" else "مبروك البوفالة! واقفة قريب منك برّه الدكان", why == "")

# ------------------------------------------------------------------ حاجاتي: الشرا في الدكان، واللبس والقلع من أي مكان
func _gear() -> void:
	var g := life.gear
	var shop: bool = station.get("kind") == "shop"
	var man: bool = hud.player.hero == "young_man"
	_text(0, "زينة الجمل (بتبان لما تركبو)", UiKit.GOLD, 20)
	var w := W / 2 - 46
	for i in 2:
		var it: Dictionary = Gear.ITEMS[i]
		var b := _row(40, it["name"], _gear_side(it), _gear_tap.bind(it), shop or g.has(it["id"]), W / 2 + 6 if i == 0 else 40.0, w)
		b.draw.connect(func() -> void: b.draw_texture_rect(RoundBtn.tex(it["icon"]), Rect2(w - 46, 14, 32, 32), false, UiKit.GOLD))
		(b.get_child(0) as Label).size.x -= 42
	_swatches(112, "لون التيشيرت" if man else "لون الجلابية", "robe", Color("f4efe4"), "الأبيض")
	_swatches(238, "لون الموتر", "moto", Color("b3282c"), "الأحمر")
	if not shop: _note.text = "الشرا من أي دكان"; _note.add_theme_color_override("font_color", Color(UiKit.SAND, 0.8))

func _gear_side(it: Dictionary) -> String:
	var g := life.gear
	return "%d جنيه" % it["price"] if not g.has(it["id"]) else ("مركّب • شيلو" if g.on(it["id"]) else "ركّبو")

func _swatches(y: float, title: String, slot: String, base: Color, base_name: String) -> void:
	var g := life.gear
	var shop: bool = station.get("kind") == "shop"
	_text(y, title, UiKit.GOLD, 20)
	var list: Array = [{"id": "", "slot": slot, "name": base_name, "col": base.to_html(false)}] + Gear.ITEMS.filter(func(i: Dictionary) -> bool: return i["slot"] == slot)
	var w := (W - 80.0 - 4 * 10.0) / 5.0
	for i in list.size():
		var it: Dictionary = list[i]
		var own: bool = it["id"] == "" or g.has(it["id"])
		var is_on: bool = g.st()[slot] == it["id"]
		var b := UiKit.button("", false, 18)
		b.disabled = not own and not shop
		b.pressed.connect(_gear_tap.bind(it))
		UiKit.put(_body, b, Rect2(W - 40 - w - i * (w + 10.0), y + 38, w, 80))
		b.draw.connect(func() -> void:
			b.draw_circle(Vector2(w - 34, 40), 22, Color(it["col"]) if not b.disabled else Color(Color(it["col"]), 0.5), true, -1.0, true)
			b.draw_arc(Vector2(w - 34, 40), 22, 0, TAU, 32, UiKit.GOLD if is_on else Color(1, 1, 1, 0.35), 4.0 if is_on else 1.5, true))
		var a := 1.0 if not b.disabled else 0.5
		UiKit.put(b, UiKit.label(it["name"], 19, Color(UiKit.SAND, a)), Rect2(6, 8, w - 70, 32))
		UiKit.put(b, UiKit.label("لابسو" if is_on else ("عندك" if own else "%d جنيه" % it["price"]), 16, Color(UiKit.GREEN if is_on else UiKit.GOLD, a)), Rect2(6, 40, w - 70, 28))

func _gear_tap(it: Dictionary) -> void:
	var g := life.gear
	var id: String = it["id"]
	if id == "" or g.has(id):
		var off := id != "" and g.on(id)
		g.wear(it["slot"], "" if off else id)
		refresh()
		_say("تمام", true)
		return
	var why := g.buy(id)
	refresh()
	_say(why if why != "" else "مبروك عليك", why == "")

## 3 خطوط: الأكل والموية والراحة
func _draw_bars() -> void:
	var w := (_bars.size.x - 40.0) / 3.0
	var i := 0
	for k: String in Living.NEEDS:
		var x := _bars.size.x - w - i * (w + 20.0)
		var v := life.need(k)
		_bars.draw_string(hud.font, Vector2(x, 20), Living.NEEDS[k], HORIZONTAL_ALIGNMENT_RIGHT, w, 19, UiKit.SAND)
		_bars.draw_string(hud.font, Vector2(x, 20), "%d" % roundi(v), HORIZONTAL_ALIGNMENT_LEFT, w, 19, UiKit.WARN if v <= Living.LOW else UiKit.SAND)
		bar(_bars, Rect2(x, 29, w, 13), v, COL[k])
		i += 1

static func bar(c: CanvasItem, r: Rect2, v: float, col: Color) -> void:
	c.draw_rect(r, Color(0, 0, 0, 0.55))
	var n := r.size.x * v / 100.0
	c.draw_rect(Rect2(r.end.x - n, r.position.y, n, r.size.y), UiKit.WARN if v <= Living.LOW else col)      # من اليمين زي الكلام

# ------------------------------------------------------------------ الأزرار
func _accept(o: Dictionary) -> void:
	life.accept(o)
	close()

func _guide() -> void: life.guide_me(); close()
func _cancel() -> void: life.cancel(); refresh(); _say("رجّعت الأمانة", true)
func _sell() -> void:
	var n := life.sell_milk()
	refresh(); _say("بعت اللبن بـ %d جنيه" % n, true)

func _purchase(id: String) -> void:
	var why := life.buy(id)
	refresh()
	_say(why if why != "" else ("شلت معاك " if Living.GOODS[id].has("bag") else "بالهنا: ") + str(Living.GOODS[id]["name"]), why == "")

func _use(id: String) -> void:
	var why := life.use(id)
	refresh()
	_say(why if why != "" else "بالهنا", why == "")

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

func _place() -> void:
	_card.position = ((size - _card.size) * 0.5).round()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _card: _place(); queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.02, 0.01, 0.5))
