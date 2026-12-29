class_name LifePanel
extends Control
## شاشة المعيشة: «الشغل» و«الشرا» (جوه دكان أو فريق أو قرية)، و«المعروض» (سوق المواشي)، و«إبلي» و«حاجاتي» و«المحفظة».
## الحساب كلو في core/living.gd، والشاشة دي بتعرض وبتنادي بس.

const W := 900.0
const H := 660.0
const TABS := {"trade": ["المعروض", "camel"], "work": ["الشغل", "sack"], "buy": ["الشرا", "food"], "gear": ["حاجاتي", "robe"], "herd": ["إبلي", "camel"], "own": ["أملاكي", "home"], "wallet": ["المحفظة", "wallet"]}
## التبويبات حسب المكان
const SHOWN := {"shop": ["work", "buy", "gear", "own", "wallet"], "house": ["own", "buy", "wallet"], "home": ["work", "buy", "herd", "wallet"], "camp": ["work", "buy", "wallet"], "cattle": ["trade", "herd", "work", "wallet"], "office": ["work", "wallet"], "": ["wallet", "herd", "own", "gear"]}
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
	pick = -1; page = 0
	show_tab(shown()[0])

func close() -> void:
	if not busy: visible = false

func shown() -> Array: return SHOWN[station.get("kind", "")] if station.get("own", true) else ["own", "wallet"]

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
	var y := 0.0
	var er := life.errands.offer(station)
	if life.errands.active(): y = _errand(y) + 12.0
	elif not life.job().is_empty(): _job(y); y += 142.0
	else:
		if not er.is_empty():
			_row(y, life.errands.about(er), "%d جنيه" % er["pay"], _take_errand.bind(er)); y += 70.0
		var list := life.offers(station)
		if not er.is_empty() and (station["kind"] in ["home", "camp"]): list = list.slice(0, 2)          # المكان بيضيق مع جمل الجيران
		for o: Dictionary in list:
			_row(y, "وصّل %s إلى %s • %s" % [o["what"], o["to"], UiKit.dist(o["m"])], "%d جنيه" % o["pay"], _accept.bind(o))
			y += 70.0
		if y == 0.0 and not life.search.active(): _text(0, "ما في مشاوير هسه"); y = 48.0
	y = _search(y)
	if station["kind"] == "shop":
		var why := life.work_block()
		_row(y, "يومية: تنزّل شوالات، 3 ساعات" if why == "" else "يومية: " + why, "%d جنيه" % Living.WORK_PAY, _day_work, why == "")
		y += 70.0
	if station["kind"] == "home":
		var n := life.milk_left()
		_text(y, "فضل ليك %d من النوق تحلبها الليلة. قرّب منها واضغط «احلب الناقة»" % n if n > 0 else "حلبت الليلة. اللبن بيتباع في الدكاكين، القرعة بـ %d" % Living.MILK_PRICE, Color(UiKit.SAND, 0.85))

func _take_errand(o: Dictionary) -> void: life.errands.accept(o); close()

## المشوار الكبير الماسكو. بيرجّع y الجاية
func _errand(y: float) -> float:
	var er := life.errands
	var e := er.d()
	var tt := er.time_text()
	_text(y, "%s • خطوة %d من %d • %d جنيه%s" % [Errands.DEFS[e["id"]]["name"], e["i"] + 1, e["steps"].size(), e["pay"], " • " + tt if tt != "" else ""], UiKit.WARN if er.late() else UiKit.GOLD, 22)
	_row(y + 48, "%s: %s" % [er.step()["act"], er.step()["to"]], "الدرب", func() -> void: er.guide_me(); close(), true, 260, W - 300)
	var b := UiKit.button("خلّيت الشغلة", false, 22)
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
	_text(y, "البيوت", UiKit.GOLD, 20); y += 36.0
	for h: Dictionary in Homes.LIST:
		var own := Homes.owned(h["id"])
		_home_row(y, h["name"] + " • " + h["note"], "بيتك • ورّيني" if own else "%d جنيه" % h["price"], "home", _to_home.bind(h), own); y += 64.0
	_text(y, "العربيات", UiKit.GOLD, 20); y += 36.0
	var w := W / 2 - 46
	for k: String in ["cruiser", "buffalo"]:
		var c := pl.car(k)
		var x := W / 2 + 6 if k == "cruiser" else 40.0
		if c: _home_row(y, c.label, "ورّيني", "car", _to_car.bind(c), true, x, w)
		elif k == "buffalo": _home_row(y, Car.SPECS[k]["name"], "%d جنيه" % Homes.BUFFALO, "car", _buy_buffalo, false, x, w, station.get("kind") == "shop")
	if station.get("kind") != "shop" and pl.car("buffalo") == null and _note.text == "":
		_note.text = "البوفالة بتتشرى من أي دكان، والبيت من مكانو"; _note.add_theme_color_override("font_color", Color(UiKit.SAND, 0.8))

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
