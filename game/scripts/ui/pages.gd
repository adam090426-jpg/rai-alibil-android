class_name Pages
extends Control
## البين التلفون (phone_panel.gd) وصفحة المكان (life_panel.gd): سطر القايمة، صورة الجمل، وأفعال المعيشة.
## الحساب كلو في core/living.gd وأخواتو. هنا كلام وزراير بس، وكل شاشة بترصّهم على مقاسها.

const CAMEL_AT := Vector2(400, 286)      # مقاس صورة الجمل الواحد في camels.png (4 × 2)
const CAMELS := ["White", "Yellow", "Sandy", "Red", "Brown", "Grey", "Black", "Pied"]
const GROUND := Color("8c5a2c")
const BLUE := Color("2f6f9e")
const NEED_COL := {"food": Color("f08a5a"), "water": Color("4b9ad0"), "rest": Color("e9b93a")}
const NEED_ICON := {"food": "food", "water": "drop", "rest": "moon"}
const BAG := {"zad": ["زاد", "كُل", "food", "f08a5a"], "jerry": ["موية", "اشرب", "drop", "4b9ad0"], "milk": ["لبن", "اشرب", "milk", "e9e2cf"]}

var hud: Hud
var life: Living
var station := {}                        # المكان الواقف فيهو، {} = التلفون
var pick := -1                           # الجمل المفتوح في الدفتر (uid)
var page := 0
var _naming := false
var _sure := -1                          # ضغط «بيع» مرة: بنسأل أول
var _seen := ""                          # الجنينة المفتوحة من بعيد
var _body := Control.new()
var _camels: Texture2D
# مقاسات السطر: [الطول، الدايرة، العنوان، التحتو، الزرار الجنبو]
var _m := [70.0, 46.0, 21, 16, 21]

func refresh() -> void: pass
func close() -> void: pass
func _say(_t: String, _good := false) -> void: pass
func _w() -> float: return _body.size.x

func clear_body() -> void:
	for c in _body.get_children(): _body.remove_child(c); c.queue_free()

# ------------------------------------------------------------------ الرسم
## كلام في صندوقو: بيصغر لحدي ما يدخل. y = نص السطر
static func word(c: CanvasItem, w: int, r: Rect2, y: float, t: String, fs: int, col: Color, align := HORIZONTAL_ALIGNMENT_RIGHT) -> void:
	while fs > 12 and UiKit.font(w).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x: fs -= 1
	c.draw_string(UiKit.font(w), Vector2(r.position.x, y + fs * 0.36), t, align, r.size.x, fs, col)

static func wide(w: int, t: String, fs: int) -> float: return UiKit.font(w).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

## سطر قايمة: دايرة بأيقونة على اليمين، عنوان وتحتو كلام، والمبلغ أو الزرار على الشمال. f فاضية = كلام بس
## o: x وw وh، ok (بينضغط)، on (مختار)، c وk (لون الدايرة والأيقونة)، sc وsk (لون الجنبو والكلام)
func item(y: float, ic: String, a: String, b: String, side: String, f: Callable, o := {}) -> Button:
	var n := UiKit.button("", false, 20, "picked" if o.get("on", false) else "card")
	n.disabled = not o.get("ok", true)
	n.set_meta("says", a)
	if f.is_valid(): n.pressed.connect(f)
	else: n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(_body, n, Rect2(o.get("x", 0.0), y, o.get("w", _w()), o.get("h", _m[0])))
	n.draw.connect(_draw_item.bind(n, ic, a, b, side, o))
	return n

func _draw_item(n: Button, ic: String, a: String, b: String, side: String, o: Dictionary) -> void:
	var s := n.size
	var off := n.disabled
	var d: float = _m[1]
	var y := s.y * 0.5
	var right := s.x - 12.0
	if ic != "":
		RoundBtn.dot(n, Vector2(right - d * 0.5, y), d * 0.5, Color("4a4f5c") if off else o.get("c", UiKit.FILL))
		RoundBtn.icon(n, ic, Vector2(right - d * 0.5, y), d * 0.62, Color("d8d2c0") if off else o.get("k", UiKit.INK))
		right -= d + 12.0
	var left := 14.0
	if side != "":
		var fs: int = _m[4]
		var h := d * 0.94
		var w := clampf(wide(800, side, fs) + 26.0, d * 2.2, s.x * 0.44)
		n.draw_style_box(_chip(o.get("sc", UiKit.DARK), o.get("sc", Color.BLACK) == UiKit.DARK or not o.has("sc")), Rect2(10.0, y - h * 0.5, w, h))
		word(n, 800, Rect2(16.0, 0, w - 12.0, h), y, side, fs, UiKit.MUTE if off else o.get("sk", UiKit.GOLD), HORIZONTAL_ALIGNMENT_CENTER)
		left = w + 20.0
	var r := Rect2(left, 0, right - left, s.y)
	var one := b == ""
	word(n, 700, r, y if one else y - _m[2] * 0.62, a, _m[2], UiKit.MUTE if off else UiKit.SAND)
	if not one: word(n, 600, r, y + _m[2] * 0.66, b, _m[3], Color("a9a392") if off else UiKit.DUST)

static var _chips := {}
static func _chip(bg: Color, line: bool) -> StyleBoxFlat:
	if not _chips.has(bg): _chips[bg] = UiKit.box(bg, UiKit.LINE if line else Color.TRANSPARENT, 8)
	return _chips[bg]

func text(y: float, t: String, col := UiKit.SAND, fs := 20, h := 32.0) -> Label:
	return UiKit.seat(_body, UiKit.fit(UiKit.label(t, fs, col), _w() - 6.0, 13), Rect2(3, y, _w() - 6.0, h))

func head(y: float, t: String) -> void: UiKit.bold(text(y, t, UiKit.GOLD, _m[2] - 1, 28.0))

func btn(t: String, r: Rect2, f: Callable, kind := "", ic := "", fs := 21, on := true) -> Button:
	var b := UiKit.tight(UiKit.button(t, false, fs, kind))
	while fs > 13 and wide(800, t, fs) + (44.0 if ic != "" else 20.0) > r.size.x: fs -= 1
	b.add_theme_font_size_override("font_size", fs)
	if ic != "": UiKit.icon(b, ic, mini(26, int(r.size.y * 0.5)))
	b.disabled = not on
	b.pressed.connect(f)
	UiKit.put(_body, b, r)
	return b

## كرت عليهو كلام وزراير جواهو (الزراير بتنضاف براها)
func plate(r: Rect2, on := false) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UiKit.card(on))
	UiKit.put(_body, p, r)
	return p

## صورة الجمل من مجسمات اللعبة (assets/ui/camels.png)، والأرض تحتو
func camel_pic(c: CanvasItem, r: Rect2, hide: String, dim := false, calf := false) -> void:
	if _camels == null: _camels = load("res://assets/ui/camels.png")
	c.draw_rect(r, UiKit.OFF if dim else GROUND)
	c.draw_rect(Rect2(r.position.x, r.end.y - r.size.y * 0.2, r.size.x, r.size.y * 0.2), Color("30343f") if dim else UiKit.CLAY)
	var k := minf(r.size.x * 0.94 / CAMEL_AT.x, r.size.y * 0.96 / CAMEL_AT.y)
	if calf: k *= 0.68                    # الحوار أصغر من أمو
	var s := CAMEL_AT * k
	var i := maxi(0, CAMELS.find(hide))
	c.draw_texture_rect_region(_camels, Rect2(Vector2(r.position.x + (r.size.x - s.x) * 0.5, r.end.y - s.y - r.size.y * 0.02), s), Rect2(Vector2(i % 4, i / 4) * CAMEL_AT, CAMEL_AT), Color(0.6, 0.6, 0.62) if dim else Color.WHITE)

func drop_pics() -> void: _camels = null

## كرت جمل في الشبكة
func camel_card(r: Rect2, c: BishariCamel, f: Callable, fs := 21) -> void:
	var bk := life.book
	var name_t := bk.called(c)
	var sub := (bk.looks(c) + " • " if bk.name_of(c.uid) != "" else "") + bk.where(c)
	var tag: Array = ["راكبو", UiKit.LEAF, UiKit.SAND] if c.ridden else (["ضايع", UiKit.RED, Color.WHITE] if bk.stray.is_lost(c) else (["عشرا", UiKit.CLAY, UiKit.SAND] if bk.pregnant(c) else (["لبن", Color("e9e2cf"), UiKit.INK] if bk.gives_milk(c) else [])))
	var b := UiKit.button("", false, 20, "card")
	b.set_meta("says", name_t)
	b.pressed.connect(f)
	UiKit.put(_body, b, r)
	b.draw.connect(func() -> void:
		var low := fs * 2.6
		camel_pic(b, Rect2(3, 3, r.size.x - 6, r.size.y - low - 6), c.hide_name, false, c.build_name == "Calf")
		if not tag.is_empty():
			var w := wide(800, tag[0], fs - 5) + 18.0
			b.draw_style_box(_chip(tag[1], false), Rect2(8, 8, w, fs + 6.0))
			word(b, 800, Rect2(8, 0, w, 10), 8 + (fs + 6.0) * 0.5, tag[0], fs - 5, tag[2], HORIZONTAL_ALIGNMENT_CENTER)
		word(b, 800, Rect2(10, 0, r.size.x - 20, 10), r.size.y - low + fs * 0.55, name_t, fs, UiKit.SAND)
		word(b, 600, Rect2(10, 0, r.size.x - 20, 10), r.size.y - fs * 0.72, sub, fs - 5, UiKit.DUST))

# ------------------------------------------------------------------ الجمل الواحد
static func ha(c: BishariCamel) -> String: return "ها" if HerdBook.female(c.uid, c.build_name) else "و"

## [أيقونة، كلام]
func camel_facts(c: BishariCamel) -> Array:
	var bk := life.book
	var o := ha(c)
	var about: Array = [bk.looks(c)] if bk.name_of(c.uid) != "" else []
	about.append(bk.age_text(c))
	if bk.note(c) != "" and c.build_name != "Calf": about.append(bk.note(c))
	var out := [["clock", " • ".join(about)]]
	if bk.child_of(c) != "": out.append(["camel", bk.child_of(c)])
	out.append(["pin", "مكان%s: %s" % [o, bk.where(c)]])
	var here := bk.beside(c)
	out.append(["coin", "سعر%s الليلة %s جنيه%s" % [o, UiKit.num(bk.sale_price(c)), "" if here else " عن طريق السمسار"]])
	if not here: out.append(["shop", "لو جبت%s معاك السوق: %s جنيه" % [o, UiKit.num(bk.market_price(c))]])
	return out

## [الكلام، الفعل، النوع، الأيقونة، بينضغط]. البيع في سوق المواشي بس
func camel_acts(c: BishariCamel) -> Array:
	var bk := life.book
	var o := ha(c)
	var out := []
	var lost := bk.stray.is_lost(c)
	var free := not c.ridden and not lost
	if lost: out.append(["ورّيني أثر" + o, func() -> void: hud.guide.set_dest(bk.stray.guide_point(), "أثر " + bk.called(c), true); close(), "gold", "up", true])
	if free: out.append(["ورّيني مكان" + o, func() -> void: hud.guide.set_dest(Vector2(c.position.x, c.position.z), bk.called(c), true); close(), "" if station.get("kind") == "cattle" else "gold", "up", true])
	if not c.ridden and bk._away(c) <= CamelCall.HEAR and bk._away(c) > 8.0: out.append(["نادي" + ("ها" if o == "ها" else "هو"), _call_camel.bind(c), "", "horn", true])
	if free and not bk.at_home(c): out.append(["رسّل%s لأهلك" % o, func() -> void: bk.send_home(c); refresh(); _say("الولد ساق%s لأهلك" % o, true), "", "home", true])
	out.append(["غيّر الاسم" if bk.name_of(c.uid) != "" else ("سمّيها" if o == "ها" else "سمّيهو"), func() -> void: _naming = true; _say(""); refresh(), "", "pen", true])
	if station.get("kind") == "cattle": out.append([("أيوة، بيع" if _sure == c.uid else "بيع") + o, _sell_camel.bind(c), "gold", "coin", bk.sale_block(c) == ""])
	return out

func _open_one(uid: int) -> void: pick = uid; _sure = -1; _naming = false; _say(""); refresh()

func _call_camel(c: BishariCamel) -> void:
	var why := life.book.call_camel(c)
	if why == "": close(); return
	if life.book.name_of(c.uid) == "": _naming = true
	refresh()
	_say(why)

func _sell_camel(c: BishariCamel) -> void:
	var n := life.book.sale_price(c)
	if _sure != c.uid:
		_sure = c.uid; refresh()
		_say("متأكد؟ بتستلم %s جنيه، وما بترجع فيها" % UiKit.num(n))
		return
	_sure = -1
	var t := life.book.called(c)
	var why := life.book.sell(c)
	pick = -1
	refresh()
	_say(why if why != "" else "بعت %s بـ %s جنيه" % [t, UiKit.num(n)], why == "")

## الاسم: من المقترحات بلمسة، أو كتابة. x وw: مكان الكتابة، وfrom: المقترحات تحتها
func name_form(c: BishariCamel, x: float, y: float, w: float, cols := 3) -> float:
	var bk := life.book
	var fe := HerdBook.female(c.uid, c.build_name)
	var done := func(t: String) -> void:
		if HerdBook.clean_name(t) == "" and bk.name_of(c.uid) == "": _say("اكتب اسم أو اختار واحد"); return
		bk.set_name_of(c.uid, t)
		_naming = false
		DisplayServer.virtual_keyboard_hide()
		refresh()
		_say(("تاني اسمها %s" if fe else "تاني اسمو %s") % bk.called(c), true)
	var e := LineEdit.new()
	e.text = bk.name_of(c.uid)
	e.placeholder_text = "اكتب الاسم"
	e.max_length = HerdBook.NAME_MAX
	e.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	e.context_menu_enabled = false
	e.add_theme_font_size_override("font_size", 25)
	e.add_theme_color_override("font_color", UiKit.SAND)
	e.add_theme_color_override("font_placeholder_color", UiKit.MUTE)
	e.add_theme_stylebox_override("normal", UiKit.box(UiKit.DARK, UiKit.FILL, 12))
	e.add_theme_stylebox_override("focus", UiKit.box(UiKit.DARK, UiKit.GOLD, 12, 3))
	e.text_submitted.connect(done)
	UiKit.put(_body, e, Rect2(x + 124, y, w - 124, 58))
	btn("احفظ", Rect2(x, y + 2, 112, 54), func() -> void: done.call(e.text), "gold")
	var list: Array = HerdBook.SUGGEST[1 if fe else 0]
	var bw := (w - (cols - 1) * 10.0) / cols
	y += 76.0
	for i in list.size(): btn(list[i], Rect2(x + w - bw - (i % cols) * (bw + 10.0), y + (i / cols) * 64.0, bw, 54), done.bind(list[i]))
	return y + ceilf(list.size() / float(cols)) * 64.0

func _name_back() -> void: _naming = false; _say(""); DisplayServer.virtual_keyboard_hide(); refresh()

# ------------------------------------------------------------------ الشغل الماسكو
## كرت لكل شغلة ماسكها: {ic، a العنوان، b التفاصيل، bad اتأخر، go_t وgo، no_t وno}
func jobs_now() -> Array:
	var out := []
	var er := life.errands
	var far := func(p: Vector2) -> String: return "باقي %s" % UiKit.dist(life._here().distance_to(p))
	if er.active():
		var e := er.d()
		var st: Dictionary = er.step()
		var o := {"ic": "sack", "a": "%s: %s" % [st["act"], st["to"]], "bad": er.late(), "go_t": "ورّيني الدرب", "go": func() -> void: er.guide_me(); close(),
			"no_t": {"fare": "نزّلهم هنا", "mango": "رجّع الكراتين", "stock": "رجّع الكراتين", "lorry": "خلّيت اللوري"}.get(e["id"], "خلّيت الشغلة"), "no": func() -> void: er.cancel(); refresh()}
		var pay := "الأجر %s جنيه" % UiKit.num(e["pay"])
		var left: String = far.call(Vector2(st["x"], st["z"]))
		var tt := er.time_text()
		if er.is_fare(): o["ic"] = "car"; o["a"] = "%s إلى %s" % [Fares.who(e["n"]), st["to"]]; o["b"] = "%s • %s لما ينزلو" % [left, pay]
		elif Errands.SPECIAL.has(e["id"]): o["ic"] = "mango"; o["b"] = "%s • %s • %s" % [left, "لوري %s" % MangoRun.whose(e["who"]) if e["id"] == "lorry" else "%s في البوفالة" % Groves.cartons(e["n"]), "بتتخزّن عندك" if e["id"] == "stock" else pay]
		else: o["b"] = "%s • خطوة %d من %d • %s%s" % [Errands.DEFS[e["id"]]["name"], e["i"] + 1, e["steps"].size(), pay, " • " + tt if tt != "" else ""]
		out.append(o)
	elif not life.job().is_empty():
		var j := life.job()
		out.append({"ic": "sack", "a": "وصّل %s إلى %s" % [j["what"], j["to"]], "b": "%s • الأجر %s جنيه لما تسلّمها" % [far.call(Vector2(j["x"], j["z"])), UiKit.num(j["pay"])], "bad": false,
			"go_t": "ورّيني الدرب", "go": func() -> void: life.guide_me(); close(), "no_t": "رجّع الأمانة", "no": func() -> void: life.cancel(); refresh(); _say("رجّعت الأمانة", true)})
	var deal := Stores.deal()
	if not deal.is_empty():                       # مندوب التاجر (core/stores.gd)
		var tx := life.stores.text()
		var on_way := life.stores.goal().is_empty()
		out.append({"ic": "box", "a": tx[0], "b": tx[1], "bad": false, "go_t": "ورّيني المخزن" if on_way else "ورّيني الدرب", "go": _to_store.bind(deal["store"]) if on_way else func() -> void: life.stores.guide_me(); close(),
			"no_t": "خلّيت البيعة", "no": func() -> void:
				if Stores.deal().get("leg") == Stores.LOADING: _say("العربات بتتشحن خلاص"); return
				life.stores.cancel(); refresh(); _say("خلّيت البيعة. كراتينك في المخزن", true)})
	var se := life.search
	if se.active():
		var s := se.d()
		var fe := se.female()
		var o := "ها" if fe else "و"
		out.append({"ic": "camel", "bad": false, "a": ("لقيت %s بتاع%s %s" % [se.title(), "ة" if fe else "", s["name"]]) if s["found"] else ("%s %s من %s" % [se.title(), "ضاعت" if fe else "ضاع", s["name"]]),
			"b": ("وصّل%s وليك %s جنيه" if s["found"] else "لو رجّعت%s ليك %s جنيه") % [o, UiKit.num(s["pay"])],
			"go_t": "ورّيني الدرب" if s["found"] else "ورّيني الأثر", "go": func() -> void: se.guide_me(); close(), "no_t": "خلّيت الشغلة", "no": func() -> void:
				var why := se.cancel()
				refresh()
				if why != "": _say(why)})
	return out

# ------------------------------------------------------------------ الأملاك
## العندو: بيوت، مركبات، جناين. [أيقونة، عنوان، تحتو، الجنبو، فعل، نوع]
func owned_rows() -> Array:
	var out := []
	for h: Dictionary in Homes.LIST:
		if Homes.owned(h["id"]): out.append(["home", h["name"], h["note"], "ورّيني", _to_home.bind(h), "home"])
	for v: Motorbike in hud.player.fleet:
		var at := Vector2(v.position.x, v.position.z)
		var there := WorldData.place_name(at.x, at.y).get_slice(" — ", 0)
		var here: bool = hud.player.on_moto and hud.player.veh == v
		out.append(["moto" if v.kind == "moto" else "car", v.label, "راكبها هسه" if here and v.kind != "moto" else ("راكبو هسه" if here else ("واقف%s في %s" % ["" if v.kind == "moto" else "ة", there] if there != "" else "بعيد منك %s" % UiKit.dist(at.distance_to(life._here())))), "ورّيني", _to_car.bind(v), "ride"])
	for id: String in Groves.mine():
		var c := life.groves.book(id)
		var land := Groves.kind(id) == "land"
		out.append(["mango", Groves.title(id), ("الأرض حقك • " if land else "المحصول حقك • ") + ("جاهزة: %s" % Groves.cartons(c["stock"]) if c["stock"] > 0 else ("العمال شغالين" if c["busy"] else when_ripe())), "افتح", _look_at.bind(id), "grove"])
	for id: String in Stores.mine(): out.append(["box", Stores.of(id)["name"], store_line(id), "افتح", _look_store.bind(id), "store"])
	return out

func store_line(id: String) -> String:
	var g: Dictionary = Stores.mine()[id]
	return ("حقك • " if g["kind"] == "own" else "مؤجّر، باقي %s • " % days(Stores.days_left(id))) + ("فيهو %s، %s" % [Groves.cartons(g["n"]), Stores.life_text(id)] if g["n"] > 0 else "فاضي")
static func days(d: float) -> String: return "أقل من يوم" if d < 1.0 else HerdBook.count(ceili(d - 0.05), "يوم", "يومين", "أيام", "يوم")

## المعروضة، الأقرب أول
func store_sale_rows(n: int) -> Array:
	var l := Stores.list().filter(func(f: Dictionary) -> bool: return not Stores.owned(f["id"]))
	var p := life._here()
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Stores.gate(a).distance_to(p) < Stores.gate(b).distance_to(p))
	return l.slice(0, n).map(func(f: Dictionary) -> Array: return ["box", f["name"], "%s • بيشيل %s كرتونة • بعيد %s" % [Stores.SIZES[f["size"]]["what"], UiKit.num(Stores.cap(f["id"])), UiKit.dist(Stores.gate(f).distance_to(p))], "%s أو %s في اليوم" % [UiKit.num(Stores.SIZES[f["size"]]["buy"]), Stores.SIZES[f["size"]]["day"]], _to_store.bind(f["id"]), "store"])

## المعروض للبيع. البوفالة من الدكان بس
func sale_rows() -> Array:
	var out := []
	var shop: bool = station.get("kind") == "shop"
	for h: Dictionary in Homes.LIST:
		if not Homes.owned(h["id"]): out.append(["home", h["name"], h["note"], "%s جنيه" % UiKit.num(h["price"]), _to_home.bind(h), "home"])
	if hud.player.car("buffalo") == null: out.append(["car", Car.SPECS["buffalo"]["name"], "بتشيل ركاب وبضاعة" + ("" if shop else " • من أي دكان"), "%s جنيه" % UiKit.num(Homes.BUFFALO), _buy_buffalo if shop else func() -> void: _say("البوفالة بتتشرى من أي دكان فاتح"), "ride"])
	return out

func grove_sale_rows(n: int) -> Array:
	var out := []
	var crop := MangoTrade.crop_open(Groves.season())
	for id: String in life.groves.nearest(n):
		out.append(["mango", Groves.plot(id)["name"], "%d شجرة • بعيدة %s" % [Groves.size_of(id), UiKit.dist(Groves.board_at(id).distance_to(life._here()))], ("محصول %s" % UiKit.num(MangoTrade.fair_crop(id, Groves.season()))) if crop else UiKit.num(Groves.price(id)), _to_grove.bind(id), "grove"])
	return out

func _look_at(id: String) -> void: _seen = id; page = 2; _sure = -1; _say(""); refresh()
func _to_home(h: Dictionary) -> void:
	if station.get("id", "") == h["id"]: _say("أنت في بيتك. السرير جوه الأوضة", true); return
	hud.guide.set_dest(Homes.gate(h), h["name"]); close()
func _to_car(c: Motorbike) -> void:
	if hud.player.on_moto and hud.player.veh == c: _say("أنت راكب فيها هسه" if c.kind != "moto" else "أنت راكبو هسه", true); return
	hud.guide.set_dest(Vector2(c.position.x, c.position.z), c.label, true); close()
func _to_grove(id: String) -> void:
	hud.guide.set_dest(Groves.board_at(id), Groves.title(id) if Groves.owned(id) else str(Groves.plot(id)["name"])); close()
func _look_store(id: String) -> void: _seen = id; page = 5; _sure = -1; _say(""); refresh()
func _to_store(id: String) -> void: hud.guide.set_dest(Stores.gate(Stores.of(id)), Stores.of(id)["name"]); close()
func _to_shade() -> void: hud.guide.set_dest(MangoTrade.SHADE, MangoTrade.SHADE_NAME); close()
func _buy_buffalo() -> void:
	var why := life.homes.buy_buffalo()
	refresh()
	_say(why if why != "" else "مبروك البوفالة! واقفة قريب منك برّه الدكان", why == "")

static func when_ripe() -> String:
	var s := Groves.season()
	if s["on"]: return "المانجو ناضجة"
	var h: float = s["from"] - WorldClock.t
	return "بتنضج " + ("الليلة" if h < 14.0 else "بعد %s" % HerdBook.count(ceili(h / 24.0), "يوم", "يومين", "أيام", "يوم"))

# ------------------------------------------------------------------ جنينتو: العمال، والتاجر، والسمسار، وبيع الأرض
func grove_head(id: String) -> Array:
	var g: Dictionary = Groves.mine()[id]
	var c := life.groves.book(id)
	var s := Groves.season()
	var land: bool = g["kind"] == "land"
	return ["%s • %d شجرة • %s" % ["أرضك" if land else "محصول الموسم ده حقك", Groves.size_of(id), when_ripe()],
		"في الشجر %s • جاهزة للبيع %s%s" % [UiKit.num(c["left"]), UiKit.num(c["stock"]), "" if land else " • اشتريتو بـ %s" % UiKit.num(g["paid"])] if s["on"]
		else "المتوقع حوالي %d كرتونة%s" % [roundi(c["crop"] / 10.0) * 10, "" if s["big"] else " (موسم الخريف خفيف)"]]

## [أيقونة، عنوان، تحتو، الجنبو، فعل، بينضغط]. inside = واقف في الجنينة ذاتها
func grove_rows(id: String, inside: bool) -> Array:
	var gr := life.groves
	var g: Dictionary = Groves.mine()[id]
	var c := gr.book(id)
	var s := Groves.season()
	var out := []
	var hired: bool = s["on"] and g["hire"] >= 0.0
	var t := "العمال بيجو لما المانجو تنضج"
	if s["on"]: t = ("العمال شغالين: لقّطو %d كرتونة" % c["men"]) if c["busy"] else ("العمال خلّصو الشجر" if hired else ("الشجر كلو اتلقط" if c["left"] <= 0 else "جيب عمال من «ضل العمال»"))
	var want: bool = s["on"] and not hired and c["left"] > 0
	out.append(["hand", t, "", "ورّيني" if want else "", _to_shade, want])
	if not g["deal"].is_empty():
		var came: bool = g["deal"].get("full", false) or g["deal"].get("at", -1.0) >= 0.0
		out.append(["coin" if g["deal"].get("full", false) else "car", "المندوب مستنيك بالقروش عند اللوحة" if g["deal"].get("full", false) else ("مندوب تاجر %s مستنيك في الجنينة" if came else "عربية تاجر %s جاية") % MangoTrade.city(g["deal"]), "%s • %s جنيه" % [Groves.cartons(g["deal"]["n"]), UiKit.num(g["deal"]["sum"])], "ورّيني" if came else "", func() -> void: hud.guide.set_dest(gr.trade.spot(id), Groves.title(id)); close(), came])
	elif not g["offer"].is_empty(): out.append(["call", "تاجر %s مستني ردك" % MangoTrade.city(g["offer"]), "", "ردّ", _answer.bind(id), true])
	else: out.append(["call", "التجار بيتصلو لما الكراتين تجهز", "", "", refresh, false])
	if inside and c["stock"] > 0:                # للسمسار كلها، أو يشحن براهو
		var bed: Array = gr.run.load_sum(id)
		out.append(["sack", "اشحن السوق براك: %s" % Groves.cartons(bed[0]), "", "%s جنيه" % UiKit.num(bed[1]), _load_up.bind(id), true])
	if c["stock"] > 0 and not Stores.hauling_any(id): out.append(["box", "انقلها لمخزنك" if not Stores.mine().is_empty() else "ما داير تبيع هسه؟ أجّر مخزن", "", "شوف", _pick_store.bind(true), true])
	elif Stores.hauling_any(id): out.append(["car", "دفار الترحيل للمخزن في الدرب", "", "", refresh, false])
	out.append(["mango", "بيع للسمسار: %s" % Groves.cartons(c["stock"]) if c["stock"] > 0 else "السمسار: ما في كراتين جاهزة", "", "%s جنيه" % UiKit.num(gr.value(id)) if c["stock"] > 0 else "", _sell_mango.bind(id), c["stock"] > 0 and gr.meets_broker(id)])
	if g["kind"] == "land": out.append(["coin", "متأكد؟ اضغط تاني عشان تبيع الأرض" if _sure == 1 else "بيع الأرض للسمسار", "", "%s جنيه" % UiKit.num(gr.trade.land_broker(id)), _sell_land.bind(id, true), true])
	return out

# ------------------------------------------------------------------ المخزن
var _moving := false                     # صفحة الجنينة بتوري: لأي مخزن؟
func _pick_store(on: bool) -> void: _moving = on; _say(""); refresh()

## من الجنينة: لأي مخزن، وبشنو
func move_rows(gid: String, inside: bool) -> Array:
	var out := []
	for sid: String in Stores.mine():
		var q := life.stores.hire_sum(gid, sid)
		var nm: String = Stores.of(sid)["name"]
		if q[0] <= 0: out.append(["box", "%s مليان" % nm, "", "", refresh, false]); continue
		out.append(["car", "%s: دفار بالأجرة" % nm, "بيشيل %s وبيوصّلها براهو" % Groves.cartons(q[0]), "%s جنيه" % UiKit.num(q[1]), _hire_haul.bind(gid, sid), true])
		if inside: out.append(["box", "%s: في بوفالتك" % nm, "%s في المشوار، من غير أجرة" % Groves.cartons(mini(MangoRun.BED, q[0])), "اشحن", _haul_self.bind(gid, sid), true])
	return out if not out.is_empty() else store_sale_rows(3).map(func(e: Array) -> Array: return e.slice(0, 5) + [true])

func _hire_haul(gid: String, sid: String) -> void:
	var why := life.stores.hire(gid, sid)
	_moving = false
	refresh()
	_say(why if why != "" else "الدفار جاي الجنينة، وبيوصّل الكراتين المخزن", why == "")
func _haul_self(gid: String, sid: String) -> void:
	var why := life.stores.load_up(gid, sid)
	if why == "": _moving = false; close()
	else: _say(why)

func store_head(id: String) -> Array:
	var f := Stores.of(id)
	if not Stores.owned(id): return ["%s • بيشيل %s كرتونة" % [Stores.SIZES[f["size"]]["what"], UiKit.num(Stores.cap(id))], Stores.KEEP]
	var g: Dictionary = Stores.mine()[id]
	var on_way := life.stores.coming(id)
	return [("المخزن حقك" if g["kind"] == "own" else "مؤجّر، باقي %s" % days(Stores.days_left(id))) + " • %s من %s كرتونة" % [UiKit.num(g["n"]), UiKit.num(Stores.cap(id))],
		(Stores.KEEP if g["n"] > 0 else "فاضي. انقل ليهو من صفحة جنينتك") + (" • جاية %s" % Groves.cartons(on_way) if on_way > 0 else "")]

## [أيقونة، عنوان، تحتو، الجنبو، فعل، بينضغط]. inside = واقف في المخزن
func store_rows(id: String, inside: bool) -> Array:
	var st := life.stores
	var out := []
	var z := Stores.size_of(id)
	if not Stores.owned(id):
		out.append(["coin", "اشتريهو، بيبقى حقك", "", "%s جنيه" % UiKit.num(z["buy"]), _store_do.bind("buy", id, 0), true])
		for n: int in Stores.RENT: out.append(["clock", "أجّرو %s" % ("سنة كاملة (12 يوم)" if n == 12 else days(n)), "", "%s جنيه" % UiKit.num(Stores.rent_price(id, n)), _store_do.bind("rent", id, n), true])
		return out
	var g: Dictionary = Stores.mine()[id]
	var d := Stores.deal()
	var o: Dictionary = Stores.st()["offer"]
	var n := Stores.stock(id)
	if g["n"] > 0: out.append(["clock", "المانجو %s، و%s" % [Stores.look_of(id), Stores.life_text(id)], "", "", refresh, false])
	if d.get("store", "") == id:
		var tx := st.text()
		out.append(["call", tx[0], tx[1], "" if st.goal().is_empty() else "ورّيني", func() -> void: st.guide_me(); close(), not st.goal().is_empty()])
	elif o.get("store", "") == id: out.append(["call", "تاجر من %s مستني ردك" % Stores.city(o), "", "ردّ", _answer.bind(id), true])
	else: out.append(["call", "التجار بيتصلو لما يكون عندك 40 كرتونة وفوق" if n < 40 else "التجار عرفو بكراتينك. بيتصلو قريب", "", "", refresh, false])
	if n > 0:
		if inside:
			var q := st.bed_sum(id)
			out.append(["sack", "اشحن السوق براك: %s" % Groves.cartons(q[0]), "", "%s جنيه" % UiKit.num(q[1]), _store_do.bind("market", id, 0), true])
		out.append(["mango", "بيع للسمسار: %s" % Groves.cartons(n), "" if inside else "بيلاقيك في المخزن", "%s جنيه" % UiKit.num(int(n * Stores.broker_price(id))), _store_do.bind("sell", id, 0), inside])
	if g["kind"] == "rent":
		out.append(["clock", "زيد الإيجار 3 أيام", "", "%s جنيه" % UiKit.num(Stores.rent_price(id, 3)), _store_do.bind("rent", id, 3), true])
		if inside: out.append(["coin", "اشتريهو، بيبقى حقك", "", "%s جنيه" % UiKit.num(z["buy"]), _store_do.bind("buy", id, 0), true])
	if g["n"] <= 0: out.append(["x", ("متأكد؟ اضغط تاني" if _sure == 1 else ("بيع المخزن" if g["kind"] == "own" else "سلّم المخزن لصاحبو")), "", "%s جنيه" % UiKit.num(st.resale(id)) if g["kind"] == "own" else "", _store_do.bind("leave", id, 0), true])
	return out

func _store_do(what: String, id: String, n: int) -> void:
	var st := life.stores
	if what == "leave" and _sure != 1: _sure = 1; refresh(); return
	_sure = -1
	var had := Stores.owned(id)
	var why := ""
	match what:
		"buy": why = st.buy(id)
		"rent": why = st.rent(id, n)
		"sell": why = st.sell(id)
		"leave": why = st.leave(id)
		"market":
			why = st.to_market(id)
			if why == "": close(); return
	if why == "" and station.get("kind") == "store": station["own"] = Stores.owned(id)
	if what == "leave" and why == "": _left_store()
	refresh()
	_say(why if why != "" else {"buy": "مبروك المخزن!", "rent": "زدت الإيجار" if had else "اتفقتو. المخزن معاك", "sell": "السمسار شال الكراتين", "leave": "المخزن رجع لصاحبو" if what == "leave" else ""}[what], why == "")
func _left_store() -> void: if page == 5: page = 0

func _answer(id: String) -> void: hud.open_call(id)

func _sell_mango(id: String) -> void:
	var v := life.groves.value(id)
	var why := life.groves.sell(id)
	refresh()
	_say(why if why != "" else "السمسار اشترى المانجو. استلمت %s جنيه" % UiKit.num(v), why == "")

func _sell_land(id: String, broker: bool) -> void:
	if _sure != 1: _sure = 1; refresh(); return
	_sure = -1
	var why := life.groves.trade.sell_land(id, broker)
	if why == "": _sold_land(id)
	refresh()
	_say(why if why != "" else "بعت الأرض", why == "")
func _sold_land(_id: String) -> void: if page == 2: page = 0

func _load_up(id: String) -> void:
	var why := life.groves.run.load_up(id)
	if why == "": close()
	else: _say(why)

# ------------------------------------------------------------------ اللبس والزينة
func gear_side(it: Dictionary) -> String:
	var g := life.gear
	return "%s جنيه" % UiKit.num(it["price"]) if not g.has(it["id"]) else ("مركّب • شيلو" if g.on(it["id"]) else "ركّبو")

func _gear_tap(it: Dictionary) -> void:
	var g := life.gear
	var id: String = it["id"]
	if id == "" or g.has(id):
		var off := id != "" and g.on(id)
		g.wear(it["slot"], "" if off else id)
		refresh()
		_say("تمام", true)
		return
	if station.get("kind") != "shop": _say("بتتشرى من أي دكان فاتح"); return
	var why := g.buy(id)
	refresh()
	_say(why if why != "" else "مبروك عليك", why == "")

func gear_colors(slot: String) -> Array:
	var base: Array = ["الأبيض", "f4efe4"] if slot == "robe" else ["الأحمر", "b3282c"]
	return [{"id": "", "slot": slot, "name": base[0], "col": base[1]}] + Gear.ITEMS.filter(func(i: Dictionary) -> bool: return i["slot"] == slot)

func _use(id: String) -> void:
	var why := life.use(id)
	refresh()
	_say(why if why != "" else "بالهنا", why == "")

func _buy_home(id: String) -> void:
	var why := life.homes.buy(id)
	if why == "": station = Living.station(life._here())
	refresh()
	_say(why if why != "" else "مبروك البيت! السرير جوه الأوضة: قرّب منو واضغط «نوم»", why == "")
