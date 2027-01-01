class_name MangoTrade
extends RefCounted
## تجارة الجنينة (docs/MANGO_RESEARCH.md §6 البند 6): التفاوض مع صاحبها على المحصول أو الأرض، «ضل العمال»،
## التجار البيتصلو من الأبيض وكوستي والخرطوم وعرباتهم، وعروض شرا الأرض. الحالة كلها جوه life.groves (groves.gd).
## ⚠ الأرقام «حق اللعبة»، ما أسعار حقيقية. و«ضل العمال» مكان من اللعبة، ما مكان حقيقي في أبو جبيهة.

const SHADE := Vector2(-1415.0, 1615.0)      # خلا فاضي جنب شارع، بين المدينة والجنينة القريبة (اتفحص: ما فيهو بيت ولا خور ولا شجر)
const SHADE_NAME := "ضل العمال"
const SHADE_R := 9.0
const GATHER := Vector2(5.5, 12.0)           # العمال بيتلمّو الصباح لحدي الضهر
const BROKER_AT := Vector2(6.0, 18.5)
const OWNER_AT := Vector2(6.0, 19.0)         # صاحب الجنينة واقف عند اللوحة
const TEAMS := {5: 1.8, 10: 2.0, 12: 2.15, 15: 2.4}    # عدد العمال ← أجرة الكرتونة
const WITH_ME := [5, 10, 12]                 # الطواقم البتركب معاك
const ALONE := [5, 10, 15]                   # البيمشو براهم
const SEATS := 12                            # البوفالة: 10 في الضهرية و2 قدام (كلام آدم)
const RIDE_CUT := 0.8                        # بتوديهم بعربيتك: الأجرة أقل بالخُمس (الترحيل عليك)
const EACH := 4.5                            # كراتين العامل في ساعة شغل
const PRICE := 14.0                          # متوسط سعر التجار (لتقدير المحصول)
const CITIES := [{"name": "الأبيض", "base": 13.0, "least": 1}, {"name": "كوستي", "base": 14.0, "least": 120}, {"name": "الخرطوم", "base": 15.5, "least": 250}]
const LORRY := 700                           # أكتر شحنة في الاتفاق الواحد
const TRIES := 3
const LAND_BROKER := 0.85
const LAST_SALE := 14.0                      # قبل آخر الموسم بكم ساعة المحصول ما بيتباع

var G: Groves
var life: Living
var _talks := {}
var _shade: Node3D
var _folk: Node3D
var _folk_for := -1
var _paid_truck := 0                         # آخر عربية استلمنا حقها

func _init(g: Groves) -> void: G = g; life = g.life

## رقم ثابت 0..1 من الكلام. الخلط مهم: hash براها بتدّي أرقام لاصقة للأيام والمواسم الورا بعض
static func _h(s: String) -> float:
	var x := hash(s) & 0xffffffff
	x = ((x ^ (x >> 16)) * 0x45d9f3b) & 0xffffffff
	x = ((x ^ (x >> 16)) * 0x45d9f3b) & 0xffffffff
	return float((x ^ (x >> 16)) % 100003) / 100003.0
static func nice(v: float) -> int:
	var step := 10.0 if v < 1000.0 else (50.0 if v < 12000.0 else 100.0)
	return int(roundf(v / step) * step)

# ------------------------------------------------------------------ المحصول: كم بيسوى
## حظ الموسم: من -35% لـ +30%، ثابت للقطعة والموسم
static func luck(id: String, n: int) -> float: return 0.65 + 0.65 * _h("%s luck %d" % [id, n])

static func crop_open(s: Dictionary) -> bool: return WorldClock.t >= s["flower"] and s["to"] - WorldClock.t > LAST_SALE

## السعر العادل: بدري أرخص (ما معروف بيشيل كم)، وبعد النضج أغلى وبيتأثر شوية بشيل الشجر. الموسم الضعيف بيخسّر
static func fair_crop(id: String, s: Dictionary) -> int:
	var v := Groves.crop(id, s["big"]) * PRICE * (1.0 if s["big"] else 1.2)
	if not s["on"]: return nice(v * 0.57)
	return nice(v * 0.67 * lerpf(1.0, luck(id, s["n"]), 0.3) * clampf((s["to"] - WorldClock.t) / 40.0, 0.3, 1.0))

static func look_of(id: String, s: Dictionary) -> String:
	if not s["on"]: return "الشجر لسه ما نضج، وما معروف بيشيل قدر شنو"
	var k := luck(id, s["n"])
	return "الشجر شايل كويس السنة دي" if k > 1.1 else ("الشجر شايل خفيف السنة دي" if k < 0.85 else "الشجر شايل عادي السنة دي")

# ------------------------------------------------------------------ الكلام مع صاحب الجنينة
static func owner_here() -> bool: return WorldClock.hour >= OWNER_AT.x and WorldClock.hour <= OWNER_AT.y

## {"ask": سعرو هسه، "low": أقل حاجة بيرضى بيها، "left": باقي كم محاولة}. جديد كل يوم
func talk(id: String, kind: String) -> Dictionary:
	var s := Groves.season()
	var k := "%s|%s|%d|%d" % [id, kind, s["n"], Living.today()]
	if not _talks.has(k):
		if _talks.size() > 40: _talks.clear()
		var fair := float(Groves.price(id) if kind == "land" else fair_crop(id, s))
		_talks[k] = {"ask": nice(fair * (1.0 if kind == "land" else 1.08 + 0.08 * _h(k + "a"))), "low": nice(fair * (0.87 + 0.09 * _h(k + "b"))), "left": TRIES}
	return _talks[k]

func can_buy(id: String, kind: String) -> String:
	if Groves.owned(id): return "الجنينة دي معاك خلاص"
	if not Groves.for_sale(id): return "صاحبها ما بيبيعها"
	if Groves.have(kind) >= Groves.limit(): return "عندك %d، كفاية هسه%s" % [Groves.limit(), ". بعد الموسم ده بتقدر تزيد %d" % Groves.MORE if Groves.limit() < Groves.MOST else ""]
	if Groves.board_at(id).distance_to(life._here()) > Groves.NEAR + 8.0: return "لازم تكون عند اللوحة"
	if not owner_here(): return "صاحبها مشى بيتو. تعال ليهو النهار"
	if kind == "crop" and not crop_open(Groves.season()): return "المحصول بيتباع من ما الشجر يزهر لحدي قبل آخر الموسم"
	return ""

## تعرض سعر: [تم البيع؟، كلام صاحبها]
func bid(id: String, kind: String, n: int) -> Array:
	var why := can_buy(id, kind)
	if why != "": return [false, why]
	var t := talk(id, kind)
	n = mini(n, t["ask"])
	if n <= 0: return [false, "قول سعر"]
	if life.money() < n: return [false, "ناقصك %s جنيه" % UiKit.num(n - life.money())]
	if n >= t["ask"] or (n >= t["low"] and t["left"] > 0): _close(id, kind, n); return [true, "مبروك! اتفقتو على %s جنيه" % UiKit.num(n)]
	if t["left"] <= 0: return [false, "صاحبها: قلت ليك آخر كلام، %s" % UiKit.num(t["ask"])]
	t["left"] -= 1
	var last := " وده آخر كلام" if t["left"] == 0 else ""
	if n < t["low"] * 0.88: return [false, "صاحبها: ده قليل شديد! %s%s" % [UiKit.num(t["ask"]), last]]
	t["ask"] = maxi(t["low"], nice(lerpf(t["ask"], t["low"], 0.5)))
	return [false, "صاحبها: ما بتخارج معاي. بدّيك ليها بـ %s%s" % [UiKit.num(t["ask"]), last]]

func _close(id: String, kind: String, n: int) -> void:
	var g := Groves.blank()
	g.merge({"kind": kind, "paid": n, "since": snappedf(WorldClock.t, 0.01), "bid": {}, "bid_day": Living.today()}, true)
	if kind == "crop": g["season"] = int(Groves.season()["n"])
	life.add(-n, ("شرا " if kind == "land" else "محصول ") + str(Groves.plot(id)["name"]))
	life.d()["groves"][id] = g
	G._after()

# ------------------------------------------------------------------ ضل العمال
static func at_shade(p: Vector2) -> bool: return p.distance_to(SHADE) < SHADE_R
static func gathered() -> bool: return Groves.season()["on"] and WorldClock.hour >= GATHER.x and WorldClock.hour <= GATHER.y and WorldClock.rain <= 0.3
static func broker_here() -> bool: return WorldClock.hour >= BROKER_AT.x and WorldClock.hour <= BROKER_AT.y

## جنايني الناضجة المحتاجة عمال
func need_men() -> Array:
	if not Groves.season()["on"]: return []
	return Groves.mine().keys().filter(func(id: String) -> bool: return Groves.mine()[id]["hire"] < 0.0 and G.book(id)["left"] > 0)

## الطاقم ده بيلحق كم كرتونة لحدي آخر الموسم
func reach(id: String, team: int) -> int: return mini(G.book(id)["left"], int(team * EACH * Groves.work_hours(WorldClock.t, Groves.season()["to"])))
func wage(id: String, team: int) -> int: return maxi(5, roundi(reach(id, team) * float(TEAMS[team]) / 5.0) * 5)

func hire(id: String, team: int) -> String:
	var why := can_hire(id, team)
	if why != "": return why
	var g := G._page(id)
	var n := wage(id, team)
	life.add(-n, "أجرة %d عمال" % team if team < 11 else "أجرة %d عامل" % team)
	g["hire"] = snappedf(WorldClock.t, 0.01); g["team"] = team; g["spent"] += n
	G._after()
	return ""

## "" = ممكن. غير كده السبب. less = خصم الترحيل
func can_hire(id: String, team: int, less := 0) -> String:
	if not Groves.owned(id): return "الجنينة ما حقتك"
	if not TEAMS.has(team): return "ما في طاقم بالعدد ده"
	if not Groves.season()["on"]: return "المانجو لسه ما نضجت"
	if not at_shade(life._here()): return "العمال بتلقاهم في «ضل العمال»"
	if not gathered(): return "العمال بيتلمّو الصباح لحدي الضهر"
	var g := G._page(id)
	if g["hire"] >= 0.0: return "العمال شغالين خلاص" if G.book(id)["busy"] else "العمال خلّصو الشجر"
	if G.book(id)["left"] <= 0: return "الشجر كلو اتلقط"
	var n := wage(id, team) - less
	if life.money() < n: return "ناقصك %s جنيه" % UiKit.num(n - life.money())
	return ""

# ------------------------------------------------------------------ العمال معاك في البوفالة
func ride_wage(id: String, team: int) -> int: return maxi(5, roundi(wage(id, team) * RIDE_CUT / 5.0) * 5)
## بشير راكب قدام: مقعد ناقص
func seats() -> int: return SEATS - (1 if life.buddy.mode() == "with" else 0)

## العربية جاهزة تشيلهم؟
func no_ride() -> String:
	if not life.groves.run.idle(): return "شايل أمانة. خلّصها أول"
	var b: Car = life.main.player.car("buffalo")
	if b == null: return "محتاج البوفالة عشان توديهم. بتتشرى من أي دكان"
	if Vector2(b.position.x, b.position.z).distance_to(SHADE) > MangoRun.REACH: return "جيب البوفالة قريب من «ضل العمال»"
	return ""

func ride(id: String, team: int) -> String:
	var why := can_hire(id, team, wage(id, team) - ride_wage(id, team))
	if why == "": why = no_ride()
	if why == "" and team > seats(): why = "بشير راكب معاك، فالبوفالة بتشيل %d بس" % seats()
	if why != "": return why
	var n := ride_wage(id, team)
	life.add(-n, "أجرة %d عمال" % team if team < 11 else "أجرة %d عامل" % team)
	G._page(id)["spent"] += n
	life.errands.start("crew", [SHADE, 30.0, SHADE_NAME, "shade"], [Groves.board_at(id), 40.0, Groves.title(id), id], {"n": team, "pay": 0, "on": "buffalo", "plot": id, "fee": n})
	G._after()
	return ""

## نزلو في الجنينة: الشغل بيبدا من هسه. false = ما بقى في شغل، والقروش رجعت
func landed(e: Dictionary) -> bool:
	var id := str(e["plot"])
	if not Groves.owned(id) or not Groves.season()["on"] or G._page(id)["hire"] >= 0.0 or G.book(id)["left"] <= 0: send_back(e); return false
	var g := G._page(id)
	g["hire"] = snappedf(WorldClock.t, 0.01); g["team"] = int(e["n"]) if TEAMS.has(int(e["n"])) else 10
	G._after()
	return true

## خلّيت المشوار: الأجرة بترجع كلها
func send_back(e: Dictionary) -> void:
	var g: Dictionary = Groves.mine().get(str(e["plot"]), {})
	if not g.is_empty(): g["spent"] = maxi(0, int(g["spent"]) - int(e["fee"]))
	life.add(int(e["fee"]), "العمال رجّعو أجرتهم")
	G._after()

# ------------------------------------------------------------------ التجار
static func waiting(id: String) -> bool:     # عربية التاجر (أو دفار الترحيل للمخزن) مفروض تكون هنا هسه
	if Stores.hauling(id): return true
	var g: Dictionary = Groves.mine().get(id, {})
	return not g.is_empty() and not g["deal"].is_empty() and WorldClock.t >= g["deal"]["t"] and not g["deal"].get("full", false)

static func city(o: Dictionary) -> String: return CITIES[int(o["who"])]["name"]

## المكالمات المفتوحة: [[رقم القطعة، "offer" أو "bid"]…]، وبعدها مكالمات المخازن
static func calls() -> Array:
	var out := []
	for id: String in Groves.mine():
		var g: Dictionary = Groves.mine()[id]
		if not g["offer"].is_empty(): out.append([id, "offer"])
		if not g["bid"].is_empty(): out.append([id, "bid"])
	return out + Stores.calls()

func _next(id: String, a: float, b: float) -> float: return snappedf(WorldClock.t + a + (b - a) * _h("%s %.1f" % [id, WorldClock.t]), 0.01)

func _call(id: String, g: Dictionary, c: Dictionary, s: Dictionary) -> void:
	var key := "%s call %.1f" % [id, WorldClock.t]
	var can := range(CITIES.size()).filter(func(i: int) -> bool: return c["stock"] >= CITIES[i]["least"])
	var who: int = can[int(_h(key) * can.size())]
	var p := snappedf((CITIES[who]["base"] + _h(key + "p") + 1.5 * Groves.edge(s)) * (1.0 if s["big"] else 1.2), 0.5)
	g["offer"] = {"who": who, "p": p, "top": p + 0.5 * int(_h(key + "t") * 5.0), "tries": 0, "until": snappedf(WorldClock.calm() + 5.0, 0.01)}
	life.main.hud.ring("تاجر من %s بيتصل عليك" % city(g["offer"]))

func offer_sum(id: String) -> Array:         # [كم كرتونة، بكم]
	var n := mini(G.book(id)["stock"], LORRY)
	return [n, int(n * float(Groves.mine()[id]["offer"]["p"]))]

func more(id: String) -> String:
	var g: Dictionary = Groves.mine().get(id, {})
	if g.is_empty() or g["offer"].is_empty(): return "المكالمة انتهت"
	var o: Dictionary = g["offer"]
	o["tries"] += 1
	if o["tries"] > 2: refuse(id); return "التاجر زهج وقفل الخط"
	if o["p"] < o["top"]: o["p"] = minf(o["top"], o["p"] + 1.0); return "طيب، عشانك بـ %s للكرتونة" % String.num(o["p"], 1)
	return "التاجر: ده آخر كلام عندي"

func refuse(id: String) -> void:
	var g: Dictionary = Groves.mine().get(id, {})
	if g.is_empty(): return
	g["offer"] = {}; g["next"] = _next(id, 2.0, 5.0)
	life.changed.emit()

func accept(id: String) -> String:
	var g: Dictionary = Groves.mine().get(id, {})
	if g.is_empty() or g["offer"].is_empty(): return "المكالمة انتهت"
	var q := offer_sum(id)
	if q[0] <= 0: return "ما في كراتين جاهزة"
	g["sold"] += q[0]
	g["deal"] = {"who": g["offer"]["who"], "n": q[0], "sum": q[1], "t": minf(_arrive(WorldClock.t + 1.0), Groves.season()["to"] - 0.5), "at": -1.0, "full": false}
	g["offer"] = {}; g["next"] = -1.0
	G._after()
	return ""

## العربية بتجي في ساعات شغل العتّالة
static func _arrive(t: float) -> float:
	var d := floorf(t / 24.0) * 24.0
	var h := t - d
	if h < 6.6: h = 6.6
	elif h > 11.0 and h < 15.0: h = 15.0
	elif h > 16.5: h = 30.6
	return snappedf(d + h, 0.01)

func _pay(id: String, g: Dictionary) -> void:
	var o: Dictionary = g["deal"]
	g["deal"] = {}; g["got"] += o["sum"]
	life.add(o["sum"], "تاجر %s: %d كرتونة" % [city(o), o["n"]])
	life.main.hud._say("استلمت من مندوب تاجر %s %s جنيه" % [city(o), UiKit.num(o["sum"])], "good", "coin")
	G._after()

## المندوب وصل الجنينة: بيتصل، وبيستناك. العربية بتتملي وانت هناك، والقروش بتستلمها من يدو. ما جيت؟ بيرجع فاضي
const PATIENCE := 10.0
const HERE := 320.0
var _near := {}                          # القطعة ← متين وصلت ليهو (calm)
func _loading(id: String, g: Dictionary) -> void:
	var o: Dictionary = g["deal"]
	if o.get("full", false) or WorldClock.t < o["t"]: return
	if o.get("at", -1.0) < 0.0:
		o["at"] = snappedf(WorldClock.calm(), 0.01)
		life.main.hud.ring("مندوب تاجر %s وصل %s ومستنيك" % [city(o), Groves.title(id)])
		life.changed.emit()
	var near: bool = Groves.plot(id)["rect"].get_center().distance_to(life._here()) < HERE
	if not near: _near.erase(id)
	elif not _near.has(id): _near[id] = WorldClock.calm()
	for w: OrchardCrew.Crew in life.main.crew.crews:
		if not is_instance_valid(w.truck) or w.truck.is_queued_for_deletion() or w.truck.get_instance_id() == _paid_truck or G.at(w.tree) != id: continue
		if w.truck.load >= 1.0: _paid_truck = w.truck.get_instance_id(); _filled(id, o); return
	if near and WorldClock.calm() - float(_near[id]) > 2.5: _filled(id, o)
	elif not near and WorldClock.calm() - float(o["at"]) > PATIENCE:
		_undo(g)
		life.main.hud._say("مندوب تاجر %s استناك ورجع. كراتينك لسه في الجنينة" % city(o), "warn")
		G._after()

func _filled(id: String, o: Dictionary) -> void:
	o["full"] = true
	life.main.hud._say("العربية شالت %s. المندوب مستنيك بالقروش عند لوحة %s" % [Groves.cartons(o["n"]), Groves.title(id)], "good", "coin")
	G._after()

## الاتفاق اتلغى: الكراتين رجعت للبيع
func _undo(g: Dictionary) -> void:
	g["sold"] = maxi(0, int(g["sold"]) - int(g["deal"]["n"])); g["deal"] = {}

## قروش مستنياك: مندوب واقف عند لوحة الجنينة، أو السمسار في «ضل العمال»
var _spots := {}
func spot(id: String) -> Vector2:
	if not _spots.has(id): _spots[id] = life.main.player._free_near(Groves.board_at(id) + Vector2(1.8, 0), 0.5)
	return _spots[id]
func owing() -> Array: return Groves.mine().keys().filter(func(id: String) -> bool: return Groves.mine()[id]["deal"].get("full", false))
func _payer() -> String:
	var p := life._here()
	for id: String in owing(): if spot(id).distance_to(p) < (13.0 if life.main.player.on_moto or life.main.player.ride else 5.0): return id
	return "shade" if Stores.due() > 0 and at_shade(p) and broker_here() else ""
func label() -> String:
	var who := _payer()
	return "" if who == "" else ("استلم من السمسار" if who == "shade" else "استلم القروش")
func act() -> void:
	var who := _payer()
	if who == "": return
	if who != "shade": _pay(who, Groves.mine()[who]); return
	var n := Stores.due()
	life.d()["stores"]["due"] = 0
	life.add(n, "قروشك من السمسار")
	Haptic.done()
	life.main.hud._say("استلمت من السمسار %s جنيه" % UiKit.num(n), "good", "coin")

var _man: Node3D
var _man_for := ""
func _payman() -> void:
	var who := ""
	for id: String in owing(): if spot(id).distance_to(life._here()) < Groves.SEE * 0.6: who = id
	if who == _man_for: return
	_man_for = who
	if _man: _man.queue_free(); _man = null
	if who == "": return
	var p := spot(who); var to := life._here() - p
	_man = Loads.crew(["manStand"], [Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)), Vector3(p.x, WorldData.get_height(p.x, p.y), p.y))])
	life.main.world.add_child(_man)

# ------------------------------------------------------------------ بيع الأرض
func land_broker(id: String) -> int: return nice(Groves.price(id) * LAND_BROKER)

func _bids(id: String, g: Dictionary) -> void:
	if not g["bid"].is_empty():
		if WorldClock.t > g["bid"]["until"]: g["bid"] = {}
		return
	var d := Living.today()
	if int(g["bid_day"]) == d or WorldClock.hour < 8.0 or WorldClock.hour > 20.0: return
	g["bid_day"] = d
	var key := "%s bid %d" % [id, d]
	if WorldClock.t - g["since"] < 120.0 or _h(key) > 0.22: return
	g["bid"] = {"p": nice(Groves.price(id) * (0.85 + 0.40 * _h(key + "p"))), "until": snappedf(WorldClock.t + 24.0, 0.01)}
	life.main.hud.ring("زول داير يشتري أرض جنينتك")

func no_bid(id: String) -> void:
	if Groves.owned(id): Groves.mine()[id]["bid"] = {}; life.changed.emit()

func sell_land(id: String, broker: bool) -> String:
	var g: Dictionary = Groves.mine().get(id, {})
	if g.is_empty() or g["kind"] != "land": return "الأرض ما حقتك"
	if not broker and g["bid"].is_empty(): return "العرض انتهى"
	var n: int = land_broker(id) if broker else int(g["bid"]["p"])
	if not g["deal"].is_empty(): return "مندوب التاجر لسه ما خلّص معاك. استلم منو أول" if g["deal"].get("full", false) else "في عربية تاجر جاية الجنينة. استناها أول"
	G._sell(id)                                   # الكراتين الجاهزة للسمسار أول
	life.d()["groves"].erase(id)
	life.add(n, "بيع أرض " + str(Groves.plot(id)["name"]))
	G._after()
	return ""

# ------------------------------------------------------------------ مرة في الثانية
func tick() -> void:
	_place()
	_payman()
	if Groves.mine().is_empty(): return
	var s := Groves.season()
	for id: String in Groves.mine().keys():
		var g: Dictionary = Groves.mine()[id]
		if g["kind"] == "land": _bids(id, g)
		if not g["deal"].is_empty(): _loading(id, g); continue
		var c := G.book(id)
		if not g["offer"].is_empty():
			if WorldClock.calm() > g["offer"]["until"] or c["stock"] <= 0: refuse(id)
			continue
		if c["busy"] and c["stock"] < 250 and s["to"] - WorldClock.t > 16.0: continue
		if c["stock"] < 20 and (c["stock"] <= 0 or c["left"] > 0): continue
		if g["next"] < 0.0: g["next"] = _next(id, 0.4, 1.2)
		elif WorldClock.t >= g["next"] and WorldClock.hour > 7.0 and WorldClock.hour < 21.0: _call(id, g, c, s)

## الراكوبة والناس: قريب بس
func _place() -> void:
	var far := life._here().distance_to(SHADE)
	if far > Groves.SEE:
		if _shade: _shade.queue_free(); _shade = null; _folk = null; _folk_for = -1
		return
	if _shade == null: _shade = _build(); life.main.world.add_child(_shade); return
	var want := (1 if broker_here() else 0) + (2 if gathered() else 0)
	if want == _folk_for or (_folk_for >= 0 and far < 25.0): return
	_folk_for = want
	if _folk: _folk.queue_free()
	_folk = null
	if want == 0: return
	var keys := []; var at := []
	if want & 1: keys.append("manSit"); at.append(_spot(-2.4, 0.4, 0.2))
	if want & 2:
		for q: Array in [["shirtSit", 1.4, 0.7, 0.5], ["manSit", 3.1, 0.2, -0.4], ["shirtSit", 2.3, -0.9, 0.1], ["shirtStand", 0.2, 2.7, 0.3], ["manStand", 1.2, 3.2, -0.5], ["shirtStand", 4.4, 2.5, -0.8], ["shirtSit", 0.4, -0.8, 0.9]]:
			keys.append(q[0]); at.append(_spot(q[1], q[2], q[3]))
	_folk = Loads.crew(keys, at)
	_shade.add_child(_folk)

## x يمين وشمال، z ناحية الشارع. بالنسبة للراكوبة
func _spot(x: float, z: float, ry := 0.0) -> Transform3D:
	var p := SHADE + Vector2(x, z).rotated(-_shade.rotation.y)
	return Transform3D(Basis(Vector3.UP, ry), Vector3(x, WorldData.get_height(p.x, p.y) - _shade.position.y, z))

func _build() -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(SHADE.x, WorldData.get_height(SHADE.x, SHADE.y), SHADE.y)
	root.rotation.y = Fares._face(SHADE)
	_shade = root
	for q: Array in [["rakuba", -2.35, 0.0, 0.0], ["rakuba", 2.35, 0.1, 0.05], ["bench", -2.4, 0.3, 0.0], ["zir_stand", 4.9, -0.6, 0.0], ["angareb", 0.0, -1.2, 0.0]]:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh(q[0]); mi.material_override = Looks.straw(false) if q[0] == "rakuba" else Looks.surface()
		mi.transform = _spot(q[1], q[2], q[3]); mi.visibility_range_end = 160.0 if q[0] == "rakuba" else 80.0
		root.add_child(mi)
	var b := HomeBuilder.board(SHADE_NAME, "عمال الجناين والسمسار", true)
	b.transform = _spot(-5.6, 2.6); b.position.y += 1.45
	root.add_child(b)
	return root

static var _meshes := {}
static func _mesh(k: String) -> ArrayMesh:
	if not _meshes.has(k): _meshes[k] = ({"rakuba": Props.rakuba, "bench": Props.bench, "zir_stand": Props.zir_stand, "angareb": Props.angareb}[k] as Callable).call()
	return _meshes[k]
