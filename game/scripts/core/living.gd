class_name Living
extends Node
## معيشة اللاعب: المحفظة، والشغل، والأكل والموية والراحة. الشاشات بتاعتها: ui/phone_panel.gd (التلفون) وui/life_panel.gd (المكان الواقف فيهو)
## الحالة كلها في SaveGame.session["life"]، فبتتحفظ وبترجع براها، ورحلة جديدة بتبدا من START_MONEY.
## القواعد (docs/GAME_DESIGN.md): ما في موت، والجوع والتعب بيمنعو اليومية بس. ما بيلمسو سرعة المشي ولا التحكم.
## أي مبلغ بيدخل أو يطلع لازم يعدّي من add() عشان ينكتب في الدفتر. الأسعار «حق اللعبة»، ما أسعار حقيقية.

signal changed

const START_MONEY := 10000            # طلب صاحب اللعبة 2026-12-30 (كانت 100)
const LOW := 25.0                        # تحت ده بننبّه مرة واحدة
const LOG_MAX := 30
## النقص في ساعة اللعب: [صاحي، نايم، شغال، نايم على سريرو]. الراحة بتزيد في النوم
const DRAIN := {"food": [4.0, 2.0, 5.0, 2.0], "water": [6.0, 3.0, 8.0, 3.0], "rest": [4.0, -12.5, 10.0, -Homes.REST]}
const NEEDS := {"food": "الأكل", "water": "الموية", "rest": "الراحة"}
const WARN_TEXT := {"food": "جعت. كُل من دكان، أو عند أهلك", "water": "عطشت. اشرب من زير أو من دكان", "rest": "تعبت. ارتاح شوية من زرار القمر"}
## البيتباع والبيتاكل. bag = بيتشال معاك، وأكتر عدد
const GOODS := {
	"ful": {"name": "فول وعيش", "price": 6, "food": 45.0},
	"tea": {"name": "شاي", "price": 2, "water": 8.0, "rest": 8.0},
	"zeer": {"name": "موية من الزير", "price": 0, "water": 60.0},
	"zad": {"name": "زاد للدرب", "price": 8, "bag": 4, "food": 45.0},
	"jerry": {"name": "موية للدرب", "price": 2, "bag": 3, "water": 50.0},
	"home_tea": {"name": "شاي من مطبخك", "price": 1, "water": 8.0, "rest": 8.0},
	"kisra": {"name": "كسرة وملاح من بيتك", "price": 3, "food": 65.0},
	"asida": {"name": "عصيدة مع أهلك", "price": 0, "food": 70.0},
	"guest_tea": {"name": "شاي ضيافة", "price": 0, "water": 8.0, "rest": 8.0},
	"mango": {"name": "مانجو من الشجرة", "price": 0, "food": 18.0, "water": 14.0},
	"milk": {"name": "لبن", "bag": 6, "food": 20.0, "water": 20.0},
}
const SELLS := {"shop": ["ful", "tea", "zeer", "zad", "jerry"], "home": ["asida", "guest_tea", "zeer"], "camp": ["guest_tea", "zeer"], "house": ["kisra", "home_tea", "zeer", "jerry"]}
const MILK_PRICE := 15
const MILK_WET := 2                      # حلبة الناقة الشاربة
## اليومية: مرة في اليوم. قريبة من مصاريف اليوم، عشان النوم والشغل ما يبقو ماكينة قروش
const WORK_PAY := 30
const WORK_HOURS := 3.0
const WORK_FROM := 7.0
const WORK_TO := 14.5
## التوصيل: BASE + PER_KM لكل كيلو بالدرب. من فريق أهلك للسوق (3.8 كم) ≈ 100
const BASE_PAY := 20.0
const PER_KM := 22.0
const CARGO := {
	"camp": ["شوال سكر", "شوال دقيق", "كرتونة شاي", "كرتونة صابون"], "village": ["شوال سكر", "شوال دقيق", "كرتونة شاي", "كرتونة صابون"],
	"مستشفى": ["كرتونة دوا", "كرتونة شاش"], "مدرسة": ["كرتونة كراسات", "كرتونة طباشير"], "مسجد": ["كرتونة موية"],
	"مؤسسة": ["كرتونة ورق"], "سوق مواشي": ["شوال علف", "لفّة حبال"], "ملعب": ["شبكة قون وكورة"],
	"سوق": ["شوال سمسم", "شوال صمغ", "شوال كركدي"], "السوق الكبير": ["شوال سمسم", "شوال صمغ", "شوال كركدي"],
}

var main: Node
var book := HerdBook.new(self)           # دفتر الإبل، وبيعها وشراها
var arms := Arms.new(self)               # السلاح والدم
var gear := Gear.new(self)               # الحاجات البتتشرى بالتوفير، والأمانة الظاهرة
var homes := Homes.new(self)             # بيوتو والبوفالة
var groves := Groves.new(self)           # جناين المانجو البيشتريها
var search := Neighbour.new(self)        # جمل الجيران الضايع
var errands := Errands.new(self)         # المشاوير الكبيرة
var fares := Fares.new(self)             # شغل سواق الركاب
var journey := Journey.new(self)         # الوصول السريع
var stores := Stores.new(self)           # المخازن ومندوب التاجر
var rides := Stations.new(self)          # الركوب من المواقف
var talk := Talk.new(self)               # الحوار مع الشخصيات المعروفة
var buddy := Buddy.new(self)             # بشير لما يمشي معاك أو يحرس الإبل
var talker := ""                         # القدامك هسه
var here := {}                           # المكان الواقف فيهو: {kind, name, pos} أو {}
var label := ""                          # كلام زرار الفعل
var _act := ""
var _naga := -1
var _d := {}
var _last := -1.0
var _t := 0.0
var _hint_t := 8.0
var _offers := []
var _offers_key := ""

func setup(m: Node) -> void: main = m

# ------------------------------------------------------------------ الحالة
## القاموس الشغال هسه (الحفظ والرجوع بيبدّلو، فما تحتفظ بيهو برّه)
func d() -> Dictionary:
	var s: Variant = SaveGame.session.get("life")
	if s is Dictionary and not _d.is_empty() and is_same(s, _d): return _d
	_d = _fix(s if s is Dictionary else {})
	SaveGame.session["life"] = _d
	return _d

## أي حفظة (قديمة أو خربانة) بتبقى حالة سليمة. المفاتيح المابنعرفها بتفضل
static func _fix(raw: Dictionary) -> Dictionary:
	var s := raw.duplicate(true)
	s["money"] = int(clampf(SaveGame._num(raw.get("money"), START_MONEY), 0.0, 1e9))
	for k: String in NEEDS: s[k] = clampf(SaveGame._num(raw.get(k), 80.0), 0.0, 100.0)
	var bag := SaveGame._dict(raw.get("bag")).duplicate()
	for k: String in GOODS:
		if GOODS[k].has("bag"): bag[k] = int(clampf(SaveGame._num(bag.get(k), 0.0), 0.0, GOODS[k]["bag"]))
	s["bag"] = bag
	var lg := []
	if raw.get("log") is Array:
		for e: Variant in raw["log"]:
			if e is Dictionary and e.get("what") is String and SaveGame._is_num(e.get("n")): lg.append({"what": e["what"], "n": int(e["n"]), "t": SaveGame._num(e.get("t"), 0.0)})
	s["log"] = lg.slice(0, LOG_MAX)
	var j := SaveGame._dict(raw.get("job"))
	var ok := j.get("what") is String and j.get("to") is String and j.get("id") is String
	for k: String in ["x", "z", "pay", "m"]: ok = ok and SaveGame._is_num(j.get(k))
	if ok: j = j.duplicate(); j["pay"] = int(clampf(float(j["pay"]), 0.0, 1000.0))
	s["job"] = j if ok else {}
	for k: String in ["work_day", "milk_day"]: s[k] = int(clampf(SaveGame._num(raw.get(k), -1.0), -1.0, 1e7))
	s["jobs"] = int(clampf(SaveGame._num(raw.get("jobs"), 0.0), 0.0, 1e7))
	var done := []
	if raw.get("milked") is Array:
		for e: Variant in raw["milked"]: if SaveGame._is_num(e): done.append(int(e))
	s["milked"] = done
	s["herd"] = HerdBook.fix(raw.get("herd"))
	s["gear"] = Gear.fix(raw.get("gear"))
	s["arms"] = Arms.fix(raw.get("arms"))
	s["homes"] = Homes.fix(raw.get("homes"))
	s["groves"] = Groves.fix(raw.get("groves"))
	s["stores"] = Stores.fix(raw.get("stores"))
	s["grove_done"] = int(clampf(SaveGame._num(raw.get("grove_done"), 0.0), 0.0, 1e6))
	s["grove_last"] = int(clampf(SaveGame._num(raw.get("grove_last"), -1.0), -1.0, 1e6))
	s["coach"] = Coach.fix(raw.get("coach"))
	Neighbour.fix(s, raw)
	s["errand"] = Errands.fix(raw.get("errand"))
	s["errands"] = int(clampf(SaveGame._num(raw.get("errands"), 0.0), 0.0, 1e7))
	s["been"] = Journey.fix(raw.get("been"))
	s["talk"] = Talk.fix(raw.get("talk"))
	s["buddy"] = Buddy.fix(raw.get("buddy"))
	return s

func money() -> int: return d()["money"]
func need(k: String) -> float: return d()[k]
func bag(k: String) -> int: return d()["bag"][k]
func job() -> Dictionary: return d()["job"]
static func today() -> int: return int(WorldClock.t / 24.0)

## الطريقة الوحيدة لتغيير القروش. false = ما كفّت، وما اتغيّر شي
func add(n: int, what: String) -> bool:
	var s := d()
	if s["money"] + n < 0: return false
	s["money"] += n
	if n != 0:
		s["log"].push_front({"what": what, "n": n, "t": snappedf(WorldClock.t, 0.01)})
		if s["log"].size() > LOG_MAX: s["log"].resize(LOG_MAX)
	changed.emit()
	return true

# ------------------------------------------------------------------ الوقت
## mode: 0 صاحي، 1 نايم، 2 شغال، 3 نايم على سريرو
func pass_time(h: float, mode := 0) -> void:
	var s := d()
	for k: String in NEEDS:
		var was: float = s[k]
		s[k] = clampf(was - DRAIN[k][mode] * h, 0.0, 100.0)
		if mode != 1 and mode != 3 and was > LOW and s[k] <= LOW and main: main.hud._say(WARN_TEXT[k], "warn", {"food": "food", "water": "drop", "rest": "moon"}[k])
	if h > 0.2: changed.emit()

## بعد قفزة في الساعة (نوم أو يومية)
func skipped(h: float, mode: int) -> void:
	_last = WorldClock.t
	book.stray.slept = true
	if mode == 1 or mode == 3: arms.heal(h * 14.0)
	pass_time(h, mode)

func _process(dt: float) -> void:
	if main == null or not main.hud.started: return
	var now: float = WorldClock.t
	var h := now - _last
	_last = now
	if h > 0.0 and WorldClock.flowed(h): pass_time(h / WorldClock.fast())              # أكبر من كده: حفظة رجعت أو قفزة محسوبة في skipped()
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	book.tick()
	search.tick()
	journey.tick(0.25)
	fares.tick()
	groves.tick()
	stores.tick()
	look()
	gear.tick()
	arms.tick(0.25)
	if d()["coach"]["on"]: pass                      # الدليل بيقول الكلام ده
	elif d().get("hint") != true:                       # مرة واحدة في الرحلة، بعد ما اسم المكان يختفي
		_hint_t -= 0.25
		if _hint_t <= 0.0: d()["hint"] = true; _hint_t = 8.0; main.hud._say("معاك %s جنيه. الشغل بتلقاهو في الدكاكين والقرى" % UiKit.num(money()), "", "coin")

	elif d().get("hint_quick") != true and main.hud.touch and _act == "open" and main.hud._place_hide <= 0.0 and not quick().is_empty():
		d()["hint_quick"] = true; main.hud._say("ضغطة طويلة على الزرار: تاكل وتشرب طوالي")

# ------------------------------------------------------------------ أنا وين، وأقدر أعمل شنو؟
func _here() -> Vector2: return Vector2(main.player.pos.x, main.player.pos.z)

func look() -> void:
	var pl: Player = main.player
	here = {}; _act = ""; label = ""; _naga = -1; talker = ""
	var deal := stores.label()
	if deal == "": deal = groves.trade.label()
	if errands.there():
		if pl.cur_speed() < 2.6: _act = "errand"; label = errands.label()
	elif deal != "":
		if pl.cur_speed() < 2.6: _act = "agent"; label = deal
	elif at_goal():
		if pl.cur_speed() < 2.0: _act = "deliver"; label = "سلّم الأمانة"
	elif search.ready():
		if pl.cur_speed() < 2.6: _act = "return"; label = "سلّم الناقة" if search.female() else "سلّم الجمل"
	elif not pl.on_moto and pl.cur_speed() < 2.6 and not book.can_water().is_empty(): _act = "water"; label = "اسقي إبلك"
	elif pl.ride:                          # راكب: يسوق إبلو معاهو
		if main.herd.drive:
			if pl.cur_speed() < 2.6: _act = "stay"; label = "خلّيهم هنا"
		elif pl.cur_speed() < 5.0 and not book.can_drive().is_empty(): _act = "drive"; label = "سوقهم معاك"
	elif pl.on_moto:                       # سواق: ركاب مستنيين هنا؟
		if pl.cur_speed() < 2.6 and not fares.here().is_empty(): _act = "pick"; label = "شوف الركاب"
	elif pl.ride == null and not pl.on_moto:
		here = station(_here())
		_naga = _near_naga()
		var one: Folk.One = main.folk.near(_here()) if main.get("folk") else null
		var mate: Folk.One = null              # الماشي معاك: بعد كل شي، إلا لو قرّبت منو قاصد
		if one and one.free and buddy.mode() == "with" and one.at.distance_to(_here()) > 1.8: mate = one; one = null
		if one: _act = "talk"; talker = one.id; label = one.p["call"]
		elif here.get("kind") == "shop": _act = "open"; label = "خش الدكان"
		elif here.get("kind") == "arms": _act = "open"; label = "المتجر"
		elif here.get("kind") == "store": _act = "open"; label = "مخزنك" if here["own"] else "المخزن للإيجار"
		elif here.get("kind") == "cattle": _act = "open"; label = "سوق المواشي"
		elif _naga >= 0: _act = "milk"; label = "احلب الناقة"
		elif here.get("kind") == "house" and here["bed"]: _act = "sleep"; label = "نوم"
		elif here.get("kind") == "house": _act = "open"; label = "بيتك" if here["own"] else "البيت للبيع"
		elif str(here.get("kind", "")).begins_with("yard_"): _act = "open"; label = "اركب"
		elif here.get("kind") == "office": _act = "open"; label = "اسأل عن شغل"
		elif not here.is_empty(): _act = "open"; label = "أهلك" if here["kind"] == "home" else "سلّم عليهم"
		elif mate: _act = "talk"; talker = mate.id; label = mate.p["call"]
		else:
			here = groves.station(_here())
			if not here.is_empty():
				var tree: bool = here.get("own", false) and groves.ripe_near(_here()) >= 0
				_act = "pluck" if tree else "open"
				label = "لقّط المانجو" if tree else (MangoTrade.SHADE_NAME if here["kind"] == "shade" else ("جنينتك" if here["own"] else "كلّم صاحبها"))
			elif minf(need("food"), need("water")) < 85.0 and groves.can_eat(_here()): _act = "eat"; label = EAT
	var who: Folk.One = main.folk.find(talker) if talker != "" else null      # راسو يلف على الزول القدامو
	pl.human.gaze(Vector3(who.at.x, WorldData.get_height(who.at.x, who.at.y) + 1.5, who.at.y) if who and pl.ride == null else Vector3.INF)
	main.hud.set_act_label(label, ACT_ICON.get(here.get("kind", ""), "hand") if _act == "open" else {"deliver": "sack", "errand": "sack", "milk": "milk", "drive": "camel", "return": "camel", "water": "drop", "sleep": "bed", "pick": "car", "pluck": "mango", "eat": "mango"}.get(_act, "hand"))

const ACT_ICON := {"arms": "gun", "shop": "shop", "home": "home", "house": "home", "cattle": "camel", "camp": "hand", "office": "hand", "grove": "mango", "yard_near": "car", "yard_far": "car", "store": "box"}

static func station(p: Vector2) -> Dictionary:
	var h := Homes.at(p)
	if not h.is_empty():
		var own := Homes.owned(h["id"])
		return {"kind": "house", "name": h["name"], "pos": Vector2(h["x"], h["z"]), "id": h["id"], "own": own, "bed": own and Homes.bed(h).distance_to(p) < 2.3}
	var shop := _shop(p)
	if shop != Vector2.INF and Arms.shop_at(shop): return {"kind": "arms", "name": Arms.SHOP_NAME + " • " + WorldData.place_name(shop.x, shop.y), "pos": shop}
	if shop != Vector2.INF: return {"kind": "shop", "name": "دكان • " + WorldData.place_name(shop.x, shop.y), "pos": shop}
	var store := Stores.station(p)
	if not store.is_empty(): return store
	var cattle := HerdBook.market()
	if not cattle.is_empty() and WorldData.rect_sd(p.x, p.y, cattle) < 2.0: return {"kind": "cattle", "name": cattle["name"], "pos": Vector2(cattle["x"], cattle["z"])}
	var yard := Stations.here(p)
	if not yard.is_empty(): return yard
	for c: Dictionary in WorldData.camps:
		var home: bool = c.get("home", false)
		if p.distance_to(Vector2(c["x"], c["z"])) < (24.0 if home else 30.0): return {"kind": "home" if home else "camp", "name": c["name"], "pos": Vector2(c["x"], c["z"])}
	for v: Dictionary in WorldData.villages:
		if p.distance_to(Vector2(v["x"], v["z"])) < 40.0: return {"kind": "camp", "name": v["name"], "pos": Vector2(v["x"], v["z"])}
	return Errands.office(p)

## أقرب دكان فاتح قدامك (نفس أبواب ومواعيد الناس الماشين)
static func _shop(p: Vector2) -> Vector2:
	var best := Vector2.INF
	var bd := 3.2
	var o := Vector2i((p / Walkers.CELL).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for e: Walkers.End in Walkers.shops.get(o + Vector2i(x, y), []):
				var q := e.p.distance_to(p)
				if q < bd and (Arms.open_now() if Arms.shop_at(e.p) else shop_open(e)): bd = q; best = e.p
	return best

static func shop_open(e: Walkers.End) -> bool:
	var h: float = WorldClock.hour
	return People.shop_open(People.seed_of(e.shop.x, e.shop.y), h) if e.shop != Vector2.INF else h > 7.0 and h < 18.5

# ------------------------------------------------------------------ الاختيار السريع (ui/quick_pick.gd)
const QUICK_ICON := {"ful": "food", "asida": "food", "kisra": "food", "home_tea": "tea", "zad": "food", "tea": "tea", "guest_tea": "tea", "zeer": "drop", "jerry": "drop", "milk": "milk"}
const EAT := "كُل مانجو"
## الممكن تاكلو أو تشربو هسه: من الشايلو، وبعدو من المكان. [{id, label, side, icon, ok}]
func quick() -> Array:
	look()
	var out := []
	if main.herd.drive and main.player.ride == null: out.append({"id": "stay", "label": "خلّي إبلك هنا", "side": "%d راس" % main.herd.drive.members.size(), "icon": "camel", "ok": true})
	if buddy.can_talk() and buddy.at.distance_to(_here()) < 12.0 and main.player.ride == null and not main.player.on_moto: out.append({"id": "buddy", "label": "كلّم بشير", "side": "معاك" if buddy.mode() == "with" else "حارس", "icon": "hand", "ok": true})
	for c: Camel in book.callable_now().slice(0, 2):
		out.append({"id": "call:%d" % c.uid, "label": "نادي " + book.name_of(c.uid), "side": UiKit.dist(book._away(c)), "icon": "camel", "ok": true})
	for id: String in ["zad", "jerry", "milk"]:
		if bag(id) > 0: out.append({"id": "use:" + id, "label": {"zad": "كُل من الزاد", "jerry": "اشرب من مويتك", "milk": "اشرب لبن"}[id], "side": "معاك %d" % bag(id), "icon": QUICK_ICON[id], "ok": not _useless(GOODS[id])})
	for id: String in SELLS.get(here.get("kind", ""), []):
		var g: Dictionary = GOODS[id]
		if here["kind"] == "house" and not here["own"]: break
		if g.has("bag"): continue
		out.append({"id": "buy:" + id, "label": g["name"], "side": "بلاش" if g["price"] == 0 else "%d جنيه" % g["price"], "icon": QUICK_ICON[id], "ok": not _useless(g) and money() >= g["price"]})
	if groves.can_eat(_here()): out.append({"id": "eat", "label": EAT, "side": "بلاش", "icon": "mango", "ok": not _useless(GOODS["mango"])})
	if here.get("kind") == "shop" and bag("milk") > 0: out.append({"id": "sell", "label": "بيع اللبن", "side": "%d جنيه" % (bag("milk") * MILK_PRICE), "icon": "wallet", "ok": true})
	return out

func pick(id: String) -> void:
	if not quick().any(func(i: Dictionary) -> bool: return i["id"] == id): main.hud._say("بعدت من المكان", "warn"); return
	var why := ""
	if id == "stay": book.stop_drive(); return
	if id == "buddy": main.hud.open_talk(Buddy.ID); return
	if id.begins_with("call:"):
		var c := book.find(int(id.substr(5)))
		if c: book.call_camel(c)
		return
	if id == "sell": main.hud._say("بعت اللبن بـ %d جنيه" % sell_milk(), "good"); return
	elif id == "eat": why = groves.eat()
	elif id.begins_with("use:"): why = use(id.substr(4))
	else: why = buy(id.substr(4))
	main.hud._say(why if why != "" else "بالعافية", "warn" if why != "" else "", "" if why != "" else "food")

func act() -> void:
	look()                                 # الزرار ممكن يكون قديم بربع ثانية
	match _act:
		"deliver": deliver()
		"errand": errands.act(); look()
		"agent":
			if stores.label() != "": stores.act()
			else: groves.trade.act()
			look()
		"milk": milk()
		"drive": book.start_drive(); look()
		"water": book.water(); look()
		"return": search.hand_over(); look()
		"stay": book.stop_drive(); look()
		"sleep": main.hud.open_rest(Homes.get_home(here["id"]))
		"pluck":
			var t := groves.pluck()
			if t != "": main.hud._say(t)
			look()
		"eat":
			var t := groves.eat()
			main.hud._say(t if t != "" else "بالعافية", "", "" if t != "" else "food")
			look()
		"pick": main.hud.open_life(fares.here())
		"open": main.hud.open_life(here)
		"talk": main.hud.open_talk(talker)

## صفارة النداء (tools/build_whistle_sound.js)
var _whistle: AudioStreamPlayer
func whistle() -> void:
	if _whistle == null:
		_whistle = AudioStreamPlayer.new()
		_whistle.stream = load("res://assets/sounds/whistle.wav")
		_whistle.volume_db = -11.0
		add_child(_whistle)
	main.player.human.whistle()
	_whistle.pitch_scale = randf_range(0.96, 1.05)
	_whistle.play()

# ------------------------------------------------------------------ أكل وشراب
## "" = تم، غير كده السبب
func buy(id: String) -> String:
	var g: Dictionary = GOODS[id]
	var s := d()
	if g.has("bag") and s["bag"][id] >= g["bag"]: return "شايل كفايتك منها"
	if not g.has("bag") and _useless(g): return "ما محتاج ليها هسه"
	if not add(-int(g["price"]), g["name"]): return "قروشك ما كفّت"
	if g.has("bag"): s["bag"][id] += 1
	else: _take(g)
	changed.emit()
	return ""

func use(id: String) -> String:
	if bag(id) <= 0: return "ما عندك منها"
	if _useless(GOODS[id]): return "ما محتاج ليها هسه"
	d()["bag"][id] -= 1
	_take(GOODS[id])
	changed.emit()
	return ""

func _useless(g: Dictionary) -> bool:
	for k: String in NEEDS: if g.has(k) and need(k) < 97.0: return false
	return true

func _take(g: Dictionary) -> void:
	for k: String in NEEDS: if g.has(k): d()[k] = minf(100.0, need(k) + g[k])
	if g.has("food"): arms.heal(float(g["food"]) * 0.6)

# ------------------------------------------------------------------ اللبن
func milkers() -> Array[Camel]:
	var out: Array[Camel] = []
	for c in book.mine(): if book.gives_milk(c): out.append(c)
	return out

func milk_left() -> int:
	var s := d()
	var list := milkers()
	if s["milk_day"] != today(): return mini(list.size(), HerdBook.MAX_MILK)
	return clampi(list.filter(func(c: Camel) -> bool: return not s["milked"].has(c.uid)).size(), 0, maxi(0, HerdBook.MAX_MILK - s["milked"].size()))

func _near_naga() -> int:
	var s := d()
	if milk_left() <= 0 or s["bag"]["milk"] >= GOODS["milk"]["bag"]: return -1
	var list := milkers()
	for i in list.size():
		if s["milk_day"] == today() and s["milked"].has(list[i].uid): continue
		if Vector2(list[i].position.x, list[i].position.z).distance_to(_here()) < 3.4: return i
	return -1

func milk() -> void:
	if _naga < 0: return
	var s := d()
	if s["milk_day"] != today(): s["milk_day"] = today(); s["milked"] = []
	s["milked"].append(milkers()[_naga].uid)
	var c := milkers()[_naga]
	var n := mini(MILK_WET if book.fresh(c.uid) else 1, GOODS["milk"]["bag"] - s["bag"]["milk"])      # الشاربة لبنها أكتر
	s["bag"]["milk"] += n
	c.target = null; c.wait = maxf(c.wait, 5.0)
	main.hud._say(("حلبت الناقة. " if n < 2 else "الناقة شاربة ولبنها كتير. ") + "معاك %d من اللبن، بيعو في دكان" % bag("milk"), "", "milk")
	changed.emit()
	look()

func sell_milk() -> int:
	var n := bag("milk")
	if n <= 0: return 0
	d()["bag"]["milk"] = 0
	add(n * MILK_PRICE, "بيع لبن")
	return n * MILK_PRICE

# ------------------------------------------------------------------ اليومية
## "" = ممكن
func work_block() -> String:
	if d()["work_day"] == today(): return "اشتغلت الليلة، تعال بكرة"
	if WorldClock.hour < WORK_FROM or WorldClock.hour > WORK_TO: return "الشغل من 7 الصباح لحدي 2 ونص"
	if need("food") < LOW: return "كُل أول، الشغل تقيل"
	if need("rest") < 35.0: return "ارتاح أول، الشغل تقيل"
	return ""

func work() -> void:
	if work_block() != "": return
	d()["work_day"] = today()
	WorldClock.set_t(WorldClock.t + WORK_HOURS)
	skipped(WORK_HOURS, 2)
	add(WORK_PAY, "يومية عتالة")

# ------------------------------------------------------------------ التوصيل
static func pay_for(m: float) -> int: return roundi((BASE_PAY + PER_KM * m / 1000.0) / 5.0) * 5

## 3 مشاوير بالكتير (قريب، وسط، بعيد) لأماكن حقيقية من الخريطة. بتتغيّر كل 4 ساعات، وبعد كل مشوار
func offers(st: Dictionary) -> Array:
	if errands.active(): return []
	var p: Vector2 = st["pos"]
	var key := "%d %d %d %d" % [int(WorldClock.calm() / 4.0), int(d()["jobs"]), roundi(p.x / 40.0), roundi(p.y / 40.0)]
	if key == _offers_key: return _offers
	_offers_key = key; _offers = []
	var rng := RandomNumberGenerator.new(); rng.seed = hash(key)
	var far := [[], [], []]
	for pl: Dictionary in WorldData.start_places():
		if not CARGO.has(_cargo_kind(pl)): continue
		var m: float = p.distance_to(pl["pos"])
		if m > 250.0 and m < 9000.0: far[0 if m < 1500.0 else (1 if m < 4000.0 else 2)].append(pl)
	for list: Array in far:
		if list.is_empty(): continue
		var pl: Dictionary = list[rng.randi() % list.size()]
		var things: Array = CARGO[_cargo_kind(pl)]
		var m := RoadGraph.length(RoadGraph.shared().path(WorldData, p, pl["pos"]))
		_offers.append({"what": things[rng.randi() % things.size()], "to": pl["name"], "id": pl["id"], "x": pl["pos"].x, "z": pl["pos"].y, "m": snappedf(m, 0.1), "pay": pay_for(m)})
	return _offers

static func _cargo_kind(pl: Dictionary) -> String:
	if pl["group"] in ["camp", "village"]: return pl["group"]
	return str(pl["sub"]).get_slice(" •", 0)

func accept(o: Dictionary) -> void:
	d()["job"] = o.duplicate()
	main.hud.coach.did("job")
	guide_me()
	main.hud._say("شلت %s. وصّلها: %s" % [o["what"], o["to"]], "", "sack")
	changed.emit()

func guide_me() -> void:
	var j := job()
	if not j.is_empty(): main.hud.guide.set_dest(Vector2(j["x"], j["z"]), j["to"])

## وصلنا المكان؟ جوه حدود المرفق، أو قريب من نص القرية
func at_goal() -> bool:
	var j := job()
	if j.is_empty(): return false
	var p := _here()
	if p.distance_to(Vector2(j["x"], j["z"])) < 32.0: return true
	for f: Dictionary in WorldData.facilities + WorldData.sports_fields:
		if f["id"] == j["id"]: return WorldData.rect_sd(p.x, p.y, f) < 12.0
	return j["id"] == "market" and WorldData.rect_sd(p.x, p.y, WorldData.market) < 6.0

func deliver() -> void:
	var j := job()
	if j.is_empty() or not at_goal(): return
	_drop()
	d()["jobs"] += 1
	Haptic.done()
	add(int(j["pay"]), "توصيل " + j["what"])
	main.hud._say("سلّمت الأمانة. استلمت %s جنيه" % UiKit.num(int(j["pay"])), "good")
	look()

## رجّعت الأمانة: ما في غرامة
func cancel() -> void: _drop(); changed.emit()

func _drop() -> void:
	var j := job()
	var g: NavGuide = main.hud.guide
	if g.has_dest and not j.is_empty() and g.dest.distance_to(Vector2(j["x"], j["z"])) < 1.0: g.clear()
	d()["job"] = {}
