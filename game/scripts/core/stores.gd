class_name Stores
extends RefCounted
## مخازن المحصول (كلام صاحب اللعبة 2026-12-31): بتتشرى أو بتتأجّر لمدة، بتخزّن فيها كراتين المانجو، والتاجر البعيد
## بيتصل ويرسل مندوب بعرباتو: بيتصل عليك من مكان في المدينة، تمشي ليهو، بيجي وراك المخزن، يشحن، ويسلمك القروش.
## الأماكن في world.json (facilities kind = store، من tools/warehouses.js)، وكلها تصميم لعبة، ما أماكن حقيقية.
## الحالة: SaveGame.session["life"]["stores"] = {own, offer, deal, moves, next} (إضافة بس، الحفظات القديمة بتشتغل).
## العربات الظاهرة في الشارع: actors/store_haul.gd. الشكل: world/store_builder.gd.
## كلامو 2026-12-31 (2): المندوب ما بعرف المخزن: بيمشي وراك انت بعرباتو (StoreHaul.follow)، والقروش بتستلمها من يدو.
## ما في قروش بتنزل براها: إيجار انتهى أو موسم خلص = السمسار بيمسكها ليك في «ضل العمال» (due).
## ⚠ كل الأرقام «حق اللعبة» مؤقتة، ما أسعار حقيقية.

const SIZES := {
	"house": {"what": "بيت كامل، أوضو مخازن", "cap": 500, "buy": 14000, "day": 120},
	"mid": {"what": "مخزن وسط", "cap": 900, "buy": 24000, "day": 200},
	"hall": {"what": "مبنى كبير", "cap": 2000, "buy": 40000, "day": 330}}
const RENT := {3: 1.0, 6: 0.92, 12: 0.83}      # أيام ← تخفيض (12 يوم = سنة اللعبة)
const RESALE := 0.85
const MAX_OWN := 3
const FRESH := 72.0                      # بتقعد زي ما هي 3 أيام
const OLD := 168.0                       # بعد 7 أيام بتتلف
const ALERTS := [96.0, 48.0, 24.0, 6.0]   # باقي كم ساعة لعب والتلفون بيدق ليك: بدت تلين، يومين، يوم، آخر ساعات
const KEEP := "المانجو بتقعد 7 أيام، وبعد 3 سعرها بينزل"
const SCARCE := 0.30                     # بعد الموسم المانجو بتشح: السعر بيزيد لحدي كدا في يومين
const WANT := [250, 450, 650, 900, 1300, 1950]
const CAPS := {"lorry": 650, "daffar": 260}
const NAMES := ["عوض", "الطيب", "حامد", "بابكر", "النور", "إدريس"]
## وين المندوب بيستناك: [رقم المكان في الخريطة، الاسم]
const MEETS := [["market", "طرف السوق الكبير"], ["station_far", "موقف اللواري"], ["market_shendi", "سوق شندي فوق"], ["market_abbasia", "سوق العباسية"], ["fuel_south", "طلمبة المدخل الجنوبي"], ["square_horria", "ميدان الحرية"], ["station_bus", "موقف الباصات"]]
enum {WAIT, COMING, MEET, FOLLOW, READY, LOADING, PAY}      # PAY = اتشحنو، والقروش في يد المندوب
const PATIENCE := 10.0                   # بيستنى كم ساعة لعب
const LOAD_S := 42.0                     # زمن الشحن (ثواني)
const HAUL_H := 1.5                      # الدفار من الجنينة للمخزن
const SEE := 120.0

var life: Living
var haul: StoreHaul                      # العربات في الشارع (بتتعمل مع أول مندوب)
var _t := 0.0
var _last := -1.0
var _man: Node3D                         # المندوب
var _man_at := Vector2.INF
var _signs := {}
var _piles := {}                         # رقم المخزن ← [MultiMesh، عدد الكراتين المرسوم]
static var _list: Array = []
static var _slots := {}

func _init(l: Living) -> void: life = l
func pl() -> Player: return life.main.player

# ------------------------------------------------------------------ الأماكن
static func list() -> Array:
	if _list.is_empty(): _list = WorldData.facilities.filter(func(f: Dictionary) -> bool: return f["kind"] == "store")
	return _list
static func of(id: String) -> Dictionary:
	for f: Dictionary in list(): if f["id"] == id: return f
	return {}
static func size_of(id: String) -> Dictionary: return SIZES[of(id)["size"]]
static func cap(id: String) -> int: return size_of(id)["cap"]
static func gate(f: Dictionary, out := 1.6) -> Vector2: return StoreBuilder.world(f, Vector2(float(f.get("gate", 0.0)), float(f["d"]) * 0.5 + out))
static func at(p: Vector2) -> String:
	for f: Dictionary in list(): if absf(f["x"] - p.x) < 40.0 and absf(f["z"] - p.y) < 40.0 and WorldData.rect_sd(p.x, p.y, f) < 3.5: return f["id"]
	return ""
static func slots(id: String) -> Array:
	if not _slots.has(id): _slots[id] = StoreBuilder.slots(of(id), ceili(cap(id) / float(StoreBuilder.PILE)))
	return _slots[id]

## للشاشة ولزرار الفعل
static func station(p: Vector2) -> Dictionary:
	var id := at(p)
	return {} if id == "" else {"kind": "store", "id": id, "name": of(id)["name"], "own": owned(id), "pos": gate(of(id))}

# ------------------------------------------------------------------ الحالة
static func st() -> Dictionary:
	var l: Variant = SaveGame.session.get("life")
	return l["stores"] if l is Dictionary and l.get("stores") is Dictionary else blank()
static func blank() -> Dictionary: return {"own": {}, "offer": {}, "deal": {}, "moves": [], "next": -1.0, "due": 0}
static func mine() -> Dictionary: return st()["own"]
static func owned(id: String) -> bool: return mine().has(id)
static func deal() -> Dictionary: return st()["deal"]

static func fix(v: Variant) -> Dictionary:
	var out := blank()
	if not v is Dictionary: return out
	out["next"] = SaveGame._num(v.get("next"), -1.0)
	out["due"] = int(clampf(SaveGame._num(v.get("due"), 0.0), 0.0, 1e8))
	var o := SaveGame._dict(v.get("own"))
	for id: Variant in o:
		if not id is String or of(id).is_empty() or not o[id] is Dictionary or out["own"].size() >= MAX_OWN: continue
		var g: Dictionary = o[id]
		var rent: bool = g.get("kind") == "rent"
		if rent and not SaveGame._is_num(g.get("until")): continue
		out["own"][id] = {"kind": "rent" if rent else "own", "until": clampf(SaveGame._num(g.get("until"), 0.0), 0.0, 1e7), "n": int(clampf(SaveGame._num(g.get("n"), 0.0), 0.0, cap(id))),
			"age": clampf(SaveGame._num(g.get("age"), 0.0), 0.0, 1e7), "paid": int(clampf(SaveGame._num(g.get("paid"), 0.0), 0.0, 1e7)), "warn": g.get("warn") == true, "soft": int(clampf(SaveGame._num(g.get("soft"), 0.0), 0.0, ALERTS.size()))}
	out["offer"] = _good(v.get("offer"), ["who", "n", "p", "top", "tries", "until"], out["own"])
	out["deal"] = _good(v.get("deal"), ["who", "n", "sum", "t", "meet", "leg", "m", "name", "tries", "ans"], out["own"])
	var d: Dictionary = out["deal"]
	if not d.is_empty():
		d["meet"] = clampi(d["meet"], 0, MEETS.size() - 1); d["leg"] = clampi(d["leg"], WAIT, PAY); d["load"] = clampf(SaveGame._num(v["deal"].get("load"), 0.0), 0.0, 1.0); d["name"] = clampi(d["name"], 0, NAMES.size() - 1)
		if d["leg"] != PAY: d["n"] = mini(d["n"], out["own"][d["store"]]["n"])
		if d["n"] <= 0: out["deal"] = {}
	if v.get("moves") is Array:
		for e: Variant in v["moves"]:
			var q := SaveGame._dict(e)
			if not q.get("g") is String or not q.get("s") is String or of(q["s"]).is_empty() or out["moves"].size() >= 8: continue
			if not (SaveGame._is_num(q.get("n")) and SaveGame._is_num(q.get("t")) and SaveGame._is_num(q.get("at"))): continue
			out["moves"].append({"g": q["g"], "s": q["s"], "n": int(clampf(float(q["n"]), 0.0, 700.0)), "t": float(q["t"]), "at": float(q["at"]), "got": q.get("got") == true})
	return out

static func _good(v: Variant, keys: Array, own: Dictionary) -> Dictionary:
	var out := {}
	if not v is Dictionary or not v.get("store") is String or not own.has(v["store"]): return out
	for k: String in keys:
		if not SaveGame._is_num(v.get(k)): return {}
		out[k] = clampf(float(v[k]), 0.0, 1e7)
		if not k in ["p", "top", "until", "t", "m"]: out[k] = int(out[k])
	if out["who"] >= MangoTrade.CITIES.size(): return {}
	out["store"] = v["store"]
	return out

func _changed() -> void: Haptic.done(); refresh(); life.changed.emit()

# ------------------------------------------------------------------ شرا وإيجار
static func rent_price(id: String, days: int) -> int: return roundi(size_of(id)["day"] * days * RENT[days] / 10.0) * 10
static func days_left(id: String) -> float: return maxf(0.0, (float(mine()[id]["until"]) - WorldClock.t) / 24.0)

func _why(id: String, price: int) -> String:
	if life.money() < price: return "ناقصك %s جنيه" % UiKit.num(price - life.money())
	if not owned(id) and mine().size() >= MAX_OWN: return "عندك %d مخازن، كفاية عليك" % MAX_OWN
	return ""

func buy(id: String) -> String:
	if owned(id) and mine()[id]["kind"] == "own": return "المخزن ده حقك خلاص"
	if at(life._here()) != id: return "لازم تكون عند المخزن"
	var p: int = size_of(id)["buy"]
	var why := _why(id, p)
	if why != "": return why
	life.add(-p, "شرا " + str(of(id)["name"]))
	var g: Dictionary = mine().get(id, {"n": 0, "age": 0.0})
	life.d()["stores"]["own"][id] = {"kind": "own", "until": 0.0, "n": g["n"], "age": g["age"], "paid": p, "warn": false}
	_changed()
	return ""

## أول مرة لازم تكون هناك. التجديد من أي مكان
func rent(id: String, days: int) -> String:
	if not RENT.has(days): return "ما في إيجار بالمدة دي"
	if owned(id) and mine()[id]["kind"] == "own": return "المخزن ده حقك"
	if not owned(id) and at(life._here()) != id: return "لازم تكون عند المخزن"
	var p := rent_price(id, days)
	var why := _why(id, p)
	if why != "": return why
	life.add(-p, "إيجار " + str(of(id)["name"]))
	var o: Dictionary = life.d()["stores"]["own"]
	if not o.has(id): o[id] = {"kind": "rent", "until": WorldClock.t, "n": 0, "age": 0.0, "paid": 0, "warn": false}
	o[id]["until"] = snappedf(maxf(o[id]["until"], WorldClock.t) + days * 24.0, 0.01); o[id]["paid"] += p; o[id]["warn"] = false
	_changed()
	return ""

func resale(id: String) -> int: return MangoTrade.nice(size_of(id)["buy"] * RESALE)
## بيع المخزن (حقك)، أو تسليم المؤجّر
func leave(id: String) -> String:
	if not owned(id): return "المخزن ما حقك"
	if deal().get("store", "") == id: return "المندوب جاي يشحن منو. خلّص معاهو أول"
	if mine()[id]["n"] > 0: return "فضّي الكراتين أول"
	if coming(id) > 0: return "في كراتين جاية عليهو"
	if mine()[id]["kind"] == "own": life.add(resale(id), "بيع " + str(of(id)["name"]))
	life.d()["stores"]["own"].erase(id)
	_changed()
	return ""

# ------------------------------------------------------------------ الكراتين
## في الدرب عليهو: دفارات مؤجّرة، أو بوفالتك
func coming(id: String) -> int:
	var n := 0
	for m: Dictionary in st()["moves"]: if m["s"] == id: n += int(m["n"])
	var e := life.errands.d()
	if e.get("id") == "stock" and e["steps"][1]["fid"] == id: n += int(e["n"])
	return n
func room(id: String) -> int: return maxi(0, cap(id) - int(mine()[id]["n"]) - coming(id)) if owned(id) else 0
## الممكن تتصرف فيهو (من غير المتفق عليهو مع تاجر)
static func stock(id: String) -> int: return maxi(0, int(mine()[id]["n"]) - (int(deal()["n"]) if deal().get("store", "") == id and deal()["leg"] != PAY else 0)) if owned(id) else 0

func put(id: String, n: int) -> void:
	var g: Dictionary = mine().get(id, {})
	var k := mini(n, cap(id) - int(g["n"])) if not g.is_empty() else 0
	if k > 0:
		g["age"] = snappedf((float(g["age"]) * int(g["n"]) + WorldClock.t * k) / (int(g["n"]) + k), 0.01)
		g["n"] += k
	if n > k: owe(int((n - k) * 9.0))
	refresh()
## قروش عند السمسار، بتستلمها منو في «ضل العمال» (MangoTrade.act)
func owe(n: int) -> void: life.d()["stores"]["due"] += maxi(0, n)
static func due() -> int: return st()["due"]
func _take(id: String, n: int) -> void: mine()[id]["n"] = maxi(0, int(mine()[id]["n"]) - n); refresh()

## 1 طازة … 0.6 لينة
static func fresh(id: String) -> float:
	if not owned(id) or mine()[id]["n"] <= 0: return 1.0
	return lerpf(1.0, 0.6, clampf((WorldClock.t - float(mine()[id]["age"]) - FRESH) / (OLD - FRESH), 0.0, 1.0))
static func look_of(id: String) -> String:
	var k := fresh(id)
	return "طازة" if k >= 1.0 else ("بدت تلين" if k > 0.8 else "لينة، بيعها قريب")
## كم ساعة لعب باقية ليها قبل ما تتلف
static func life_left(id: String) -> float: return maxf(0.0, float(mine()[id]["age"]) + OLD - WorldClock.t)
static func life_text(id: String) -> String:
	var h := life_left(id)
	return "بتتلف بعد %s" % (HerdBook.count(ceili(h / 24.0), "يوم", "يومين", "أيام", "يوم") if h >= 24.0 else HerdBook.count(maxi(1, ceili(h)), "ساعة", "ساعتين", "ساعات", "ساعة"))

## كم ساعة من آخر موسم. 0 = الموسم فاتح
static func since_season() -> float:
	if Groves.season()["on"]: return 0.0
	for i in range(1, 25):
		var s := Groves.season_at(WorldClock.t - i * 8.0)
		if s["on"]: return WorldClock.t - float(s["to"])
	return 96.0
## المانجو الفي المخزن من أي موسم؟ (الخريف أغلى)
static func _k(id: String) -> float:
	var s := Groves.season()
	var big: bool = s["big"] == s["on"]      # الموسم الجاي خريف يعني الفات صيف
	return (1.0 if big else 1.2) * fresh(id) * (1.0 + SCARCE * minf(1.0, since_season() / 48.0))
static func broker_price(id: String) -> float: return 9.5 * _k(id)
static func market_price(id: String) -> float: return snappedf((MangoRun.MARKET + 2.0 * MangoTrade._h("market %d" % Living.today())) * _k(id), 0.5)

func sell(id: String) -> String:
	var n := stock(id)
	if n <= 0: return "ما في كراتين فاضية للبيع"
	if at(life._here()) != id: return "السمسار بيلاقيك في المخزن. تعال هناك"
	var v := int(n * broker_price(id))
	_take(id, n)
	life.add(v, "بيع %d كرتونة من المخزن" % n)
	_changed()
	return ""

# ------------------------------------------------------------------ النقل: من الجنينة للمخزن، ومن المخزن للسوق
func load_up(gid: String, sid: String) -> String:      # بوفالتك
	var run := life.groves.run
	var why := run.can_load(gid)
	if why != "": return why
	var n := mini(run.load_sum(gid)[0], room(sid))
	if n <= 0: return "المخزن ده مليان"
	var f := of(sid)
	life.groves._page(gid)["sold"] += n
	life.errands.start("stock", [life._here(), 30.0, Groves.title(gid), gid], [gate(f), 20.0, f["name"], sid], {"n": n, "pay": 0, "on": "buffalo", "plot": gid})
	_spend(MangoRun.LOAD_H)
	life.main.hud._say("شحنت %s في البوفالة. ودّيها %s" % [Groves.cartons(n), f["name"]], "", "mango")
	return ""

func bed_sum(id: String) -> Array:
	var n := mini(MangoRun.BED, stock(id))
	return [n, int(n * market_price(id))]
func to_market(id: String) -> String:
	if at(life._here()) != id: return "لازم تكون في المخزن"
	var q := bed_sum(id)
	if q[0] <= 0: return "ما في كراتين فاضية"
	if not life.groves.run.idle(): return "شايل أمانة. خلّصها أول"
	var b := pl().car("buffalo")
	if b == null: return "محتاج البوفالة. بتتشرى من أي دكان"
	if Vector2(b.position.x, b.position.z).distance_to(life._here()) > MangoRun.REACH: return "جيب البوفالة قريب من هنا"
	_take(id, q[0])
	var m: Dictionary = WorldData.market
	life.errands.start("mango", [life._here(), 30.0, of(id)["name"], id], [Vector2(m["x"], m["z"]), 40.0, m["name"], "market"], {"n": q[0], "pay": q[1], "on": "buffalo", "plot": id})
	_spend(MangoRun.LOAD_H)
	life.main.hud._say("شحنت %s. السوق بيدّيك %s جنيه" % [Groves.cartons(q[0]), UiKit.num(q[1])], "", "mango")
	return ""

func _spend(h: float) -> void:
	if not WorldClock.frozen: WorldClock.set_t(WorldClock.t + h)
	life.skipped(h, 2)

## دفار بالأجرة، ينقل الجاهز كلو: [كم كرتونة، الأجرة]
func hire_sum(gid: String, sid: String) -> Array:
	var n := mini(mini(life.groves.book(gid)["stock"], room(sid)), MangoTrade.LORRY)
	var km := Groves.board_at(gid).distance_to(gate(of(sid))) * 1.3 / 1000.0
	return [n, roundi((20.0 + n * 0.5 + km * 12.0) / 5.0) * 5]
func hire(gid: String, sid: String) -> String:
	if not Groves.owned(gid): return "الجنينة ما حقتك"
	if not owned(sid): return "المخزن ما حقك"
	if hauling_any(gid): return "في عربية جاية الجنينة دي خلاص"
	var q := hire_sum(gid, sid)
	if q[0] <= 0: return "المخزن ده مليان" if room(sid) <= 0 else "ما في كراتين جاهزة"
	if life.money() < q[1]: return "ناقصك %s جنيه" % UiKit.num(q[1] - life.money())
	life.add(-q[1], "ترحيل %d كرتونة للمخزن" % q[0])
	life.groves._page(gid)["sold"] += q[0]
	Groves.mine()[gid]["spent"] += q[1]
	var t := MangoTrade._arrive(WorldClock.t + 0.4)
	life.d()["stores"]["moves"].append({"g": gid, "s": sid, "n": q[0], "t": t, "at": snappedf(t + HAUL_H, 0.01), "got": false})
	life.groves._after()
	return ""
static func hauling_any(gid: String) -> bool: return st()["moves"].any(func(m: Dictionary) -> bool: return m["g"] == gid)
## عربية الترحيل مفروض تكون في الجنينة هسه (MangoTrade.waiting)
static func hauling(gid: String) -> bool: return st()["moves"].any(func(m: Dictionary) -> bool: return m["g"] == gid and not m["got"] and WorldClock.t >= m["t"] and WorldClock.t < m["at"])

func _moves() -> void:
	var l: Array = st()["moves"]
	for m: Dictionary in l.duplicate():
		if not m["got"] and WorldClock.t >= m["t"]:
			for w: OrchardCrew.Crew in life.main.crew.crews:
				if is_instance_valid(w.truck) and w.truck.load >= 1.0 and life.groves.at(w.tree) == m["g"]: m["got"] = true
		if WorldClock.t < m["at"]: continue
		l.erase(m)
		put(m["s"], m["n"])
		if owned(m["s"]): life.main.hud._say("الدفار وصل %s ونزّل %s. %s" % [of(m["s"])["name"], Groves.cartons(m["n"]), life_text(m["s"])], "good")
		life.changed.emit()

# ------------------------------------------------------------------ التاجر البعيد بيتصل
static func trucks(n: int) -> Array:         # [[نوع، كم كرتونة]…]
	var out := []
	while n > 0:
		var k := "daffar" if n <= CAPS["daffar"] else "lorry"
		out.append([k, mini(n, CAPS[k])]); n -= CAPS[k]
	return out
static func trucks_text(n: int) -> String:
	var a := trucks(n)
	var l := a.filter(func(q: Array) -> bool: return q[0] == "lorry").size()
	var t: String = ["", "لوري", "لوريين", "3 لواري"][l]
	return t if l == a.size() else ("دفار" if l == 0 else t + " ودفار")
static func city(o: Dictionary) -> String: return MangoTrade.CITIES[int(o["who"])]["name"]
static func agent(o: Dictionary) -> String: return NAMES[int(o["name"])]
static func meet_name(o: Dictionary) -> String: return MEETS[int(o["meet"])][1]

## [[id، "store" أو "agent"]…] زي MangoTrade.calls
static func calls() -> Array:
	var s := st()
	if not s["offer"].is_empty(): return [[s["offer"]["store"], "store"]]
	return [[s["deal"]["store"], "agent"]] if s["deal"].get("leg") == MEET and s["deal"]["ans"] == 0 else []

func _call() -> void:
	var s: Dictionary = life.d()["stores"]
	var id := ""
	for k: String in mine(): if stock(k) >= 40 and (id == "" or stock(k) > stock(id)): id = k
	if id == "": s["next"] = -1.0; return
	var key := "store %s %.1f" % [id, WorldClock.t]
	var can := range(MangoTrade.CITIES.size()).filter(func(i: int) -> bool: return stock(id) >= MangoTrade.CITIES[i]["least"])
	var who: int = can[int(MangoTrade._h(key) * can.size())]
	var p := snappedf((MangoTrade.CITIES[who]["base"] + 0.5 + MangoTrade._h(key + "p")) * _k(id), 0.5)
	var want: int = WANT[int(MangoTrade._h(key + "n") * WANT.size())]
	s["offer"] = {"store": id, "who": who, "n": mini(want, stock(id)), "p": p, "top": p + 0.5 * int(MangoTrade._h(key + "t") * 5.0), "tries": 0, "until": snappedf(WorldClock.calm() + 5.0, 0.01)}
	life.main.hud.ring("تاجر من %s بيتصل عليك" % city(s["offer"]))

static func offer_sum() -> Array: return [int(st()["offer"]["n"]), int(int(st()["offer"]["n"]) * float(st()["offer"]["p"]))]
func more() -> String:
	var o: Dictionary = st()["offer"]
	if o.is_empty(): return "المكالمة انتهت"
	o["tries"] += 1
	if o["tries"] > 2: refuse(); return "التاجر زهج وقفل الخط"
	if o["p"] < o["top"]: o["p"] = minf(o["top"], o["p"] + 1.0); return "طيب، عشانك بـ %s للكرتونة" % String.num(o["p"], 1)
	return "التاجر: ده آخر كلام عندي"
func refuse() -> void:
	var s: Dictionary = life.d()["stores"]
	s["offer"] = {}; s["next"] = snappedf(WorldClock.t + 3.0 + 4.0 * MangoTrade._h("next %.1f" % WorldClock.t), 0.01)
	life.changed.emit()

func accept() -> String:
	var s: Dictionary = life.d()["stores"]
	var o: Dictionary = s["offer"]
	if o.is_empty(): return "المكالمة انتهت"
	var n := mini(o["n"], stock(o["store"]))
	if n <= 0: return "ما في كراتين كفاية"
	var h := MangoTrade._h("deal %.1f" % WorldClock.t)
	s["deal"] = {"store": o["store"], "who": o["who"], "n": n, "sum": int(n * float(o["p"])), "t": _day(WorldClock.t + 2.0 + 3.0 * h), "meet": _pick_meet(o["store"], h), "leg": WAIT, "m": 0.0, "name": int(h * 997.0) % NAMES.size(), "tries": 0, "ans": 0}
	s["offer"] = {}; s["next"] = -1.0
	_changed()
	return ""

## بيجي بالنهار
static func _day(t: float) -> float:
	var d := floorf(t / 24.0) * 24.0
	return snappedf(d + 7.0 if t - d < 7.0 else (d + 31.0 if t - d > 15.5 else t), 0.01)

## مكان ما قريب شديد من المخزن ولا بعيد شديد منو
static func meet_pos(i: int) -> Vector2:
	if MEETS[i][0] == "market": return Vector2(WorldData.market["x"], WorldData.market["z"])
	for f: Dictionary in WorldData.facilities + WorldData.stations: if f["id"] == MEETS[i][0]: return Vector2(f["x"], f["z"])
	return Vector2.INF
static func _pick_meet(id: String, h: float) -> int:
	var p := gate(of(id))
	var l := range(MEETS.size()).filter(func(i: int) -> bool: return meet_pos(i) != Vector2.INF)
	l.sort_custom(func(a: int, b: int) -> bool: return _far(meet_pos(a), p) < _far(meet_pos(b), p))
	return l[int(h * minf(3.0, l.size()) * 0.999)]
static func _far(a: Vector2, b: Vector2) -> float: return absf(a.distance_to(b) - 900.0)

# ------------------------------------------------------------------ المندوب
func answer(come: bool) -> void:
	var d := deal()
	if d.get("leg") != MEET: return
	d["ans"] = 1
	if come: guide_me()
	else: _tomorrow(d, false)
	life.changed.emit()

func _tomorrow(d: Dictionary, count: bool) -> void:
	if count: d["tries"] += 1
	if d["tries"] >= 2: cancel(); life.main.hud._say("مندوب التاجر استناك ورجع. كراتينك لسه في المخزن", "warn"); return
	d["leg"] = WAIT; d["m"] = 0.0; d["ans"] = 0
	d["t"] = snappedf((floorf(WorldClock.t / 24.0) + 1.0) * 24.0 + 7.3, 0.01)
	if haul: haul.drop()
	life.main.hud._say("المندوب بيبيت الليلة، وبيتصل عليك الصباح")

func cancel() -> void:
	life.d()["stores"]["deal"] = {}; life.d()["stores"]["next"] = -1.0
	if haul: haul.drop()
	life.changed.emit()

## وين أمشي هسه؟
func goal() -> Array:
	var d := deal()
	if d.is_empty() or d["leg"] in [WAIT, COMING]: return []
	return [_way().meet_at, "%s، %s" % [agent(d), meet_name(d)]] if d["leg"] == MEET else [gate(of(d["store"])), of(d["store"])["name"]]
func guide_me() -> void:
	var g := goal()
	if not g.is_empty(): life.main.hud.guide.set_dest(g[0], g[1])

func text() -> Array:                        # [عنوان، تحتو]
	var d := deal()
	var who := "%s، مندوب تاجر %s" % [agent(d), city(d)]
	var what := "%s • %s • %s جنيه" % [Groves.cartons(d["n"]), trucks_text(d["n"]), UiKit.num(d["sum"])]
	match int(d["leg"]):
		WAIT, COMING: return [who + " في الدرب", what + " • بيتصل عليك لما يصل"]
		MEET: return ["لاقي %s في %s" % [agent(d), meet_name(d)], what]
		FOLLOW: return ["سوق %s وعرباتو للمخزن" % agent(d), what]
		LOADING: return ["العربات بتتشحن", what]
		PAY: return ["%s مستنيك بالقروش" % agent(d), "في %s • %s جنيه" % [of(d["store"])["name"], UiKit.num(d["sum"])]]
	return ["%s مستنيك في المخزن" % agent(d), what]

func _way() -> StoreHaul:
	if haul == null: haul = StoreHaul.new(life.main.traffic)
	haul.plan(deal())
	return haul

## الزرار: "" = ما في شي
func label() -> String:
	var d := deal()
	if d.is_empty(): return ""
	var p := life._here()
	if d["leg"] == MEET and p.distance_to(_way().meet_at) < (13.0 if pl().on_moto or pl().ride else 5.0): return "كلّم %s" % agent(d)
	if d["leg"] == PAY and p.distance_to(_door(d)) < (13.0 if pl().on_moto or pl().ride else 5.0): return "استلم القروش"
	if d["leg"] == READY and WorldData.rect_sd(p.x, p.y, of(d["store"])) < 9.0: return "افتح المخزن واشحن"
	return ""

func act() -> void:
	var d := deal()
	if label() == "": return
	Haptic.done()
	if d["leg"] == MEET:
		d["leg"] = FOLLOW; d["ans"] = 1; d["t"] = snappedf(WorldClock.calm(), 0.01); _nag = 20.0
		guide_me()
		life.main.hud._say("%s: السلام عليكم. ما بعرف مخزنك، امش قدّام ونحن وراك" % agent(d), "", "hand")
	elif d["leg"] == PAY: _pay(d); return
	else:
		d["leg"] = LOADING; d["t"] = snappedf(WorldClock.t, 0.01); d["load"] = 0.0
		life.main.hud._say("العتّالة بدو يشحنو %s" % Groves.cartons(d["n"]), "", "mango")
	life.changed.emit()

## مكان المندوب عند باب المخزن
func _door(d: Dictionary) -> Vector2: return gate(of(d["store"]), 0.9) + StoreBuilder.dir(of(d["store"]), Vector2(2.9, 0))

## العربات اتملت: القروش لسه في يدو
func _full(d: Dictionary) -> void:
	d["leg"] = PAY
	_take(d["store"], d["n"])
	life.main.hud._say("العربات اتملت. تعال استلم قروشك من %s" % agent(d), "good", "coin")
	_changed()

func _pay(d: Dictionary) -> void:
	life.d()["stores"]["deal"] = {}; life.d()["stores"]["next"] = -1.0
	life.add(d["sum"], "تاجر %s: %d كرتونة" % [city(d), d["n"]])
	if haul: haul.leave()
	var g: NavGuide = life.main.hud.guide
	if g.has_dest and g.dest.distance_to(gate(of(d["store"]))) < 1.0: g.clear()
	life.main.hud._say("استلمت من %s %s جنيه. في أمان الله" % [agent(d), UiKit.num(d["sum"])], "good")
	_changed()

func _agent(dt: float) -> void:
	var d := deal()
	if d.is_empty():
		if haul and not haul.cars.is_empty(): haul.drop()      # حفظة تانية اتفتحت
		_stand(Vector2.INF); return
	var t: float = WorldClock.t
	var jump := _last >= 0.0 and not WorldClock.flowed(absf(t - _last))          # نوم أو سفر
	match int(d["leg"]):
		WAIT:
			if t >= d["t"]: d["leg"] = COMING; d["m"] = _way().start; d["t"] = snappedf(t, 0.01)
		COMING, FOLLOW:
			var w := _way()
			var goal_m: float = w.s_meet if d["leg"] == COMING else w.s_store
			if d["leg"] == FOLLOW:                     # ورا اللاعب، ما براهم
				d["m"] = maxf(d["m"], w.s_meet)
				d["m"] = w.move(d, dt, w.follow(d, life._here(), dt))
				goal_m = w.s_store
				if WorldClock.calm() - float(d["t"]) > PATIENCE: _tomorrow(d, true); return
				_wait_up(d, w, dt)
			else: d["m"] = goal_m if jump else w.move(d, dt, goal_m)
			if d["m"] >= goal_m - 0.8:
				d["leg"] += 1; d["m"] = goal_m; d["t"] = snappedf(WorldClock.calm(), 0.01)
				if d["leg"] == MEET: d["ans"] = 0; life.main.hud.ring("%s، مندوب تاجر %s، بيتصل عليك" % [agent(d), city(d)])
				elif life._here().distance_to(gate(of(d["store"]))) > 40.0: life.main.hud._say("عربات %s وصلت المخزن ومستنياك" % agent(d))
				life.changed.emit()
		MEET, READY: if WorldClock.calm() - float(d["t"]) > PATIENCE or (WorldClock.pace() <= 1.0 and WorldClock.hour > 20.0 and WorldClock.calm() - float(d["t"]) > 2.0): _tomorrow(d, true); return
		LOADING:
			# كم خلص محفوظ في الاتفاق نفسو: الحفظ التلقائي (كل 30 ثانية) ما بيرجّع الشحن للأول
			d["load"] = 1.0 if jump else _way().loaded(minf(1.0, float(d.get("load", 0.0)) + dt / LOAD_S))
			if d["load"] >= 1.0: _full(d)
	if d.is_empty(): return
	_way().show(d, dt)
	_stand(haul.meet_at if d["leg"] == MEET else (_door(d) if d["leg"] in [READY, LOADING, PAY] else Vector2.INF))

## سبقتهم بعيد: بينادوك
var _nag := 0.0
func _wait_up(d: Dictionary, w: StoreHaul, dt: float) -> void:
	_nag -= dt
	if _nag > 0.0 or (w.at(d["m"])[0] as Vector2).distance_to(life._here()) < 140.0: return
	_nag = 25.0
	life.main.hud._say("%s: استنانا! بعدت من العربات" % agent(d), "warn", "hand")

## المندوب واقف: قريب بس
func _stand(p: Vector2) -> void:
	if p != Vector2.INF and p.distance_to(life._here()) > SEE: p = Vector2.INF
	if p == _man_at: return
	_man_at = p
	if _man: _man.queue_free(); _man = null
	if p == Vector2.INF: return
	var to := life._here() - p
	_man = Loads.crew(["manStand"], [Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)), Vector3(p.x, WorldData.get_height(p.x, p.y), p.y))])
	life.main.world.add_child(_man)

# ------------------------------------------------------------------ 4 مرات في الثانية
func tick(dt := 0.25) -> void:
	_agent(dt)
	_last = WorldClock.t
	_t -= dt
	if _t > 0.0: return
	_t = 1.0
	refresh()
	_moves()
	if mine().is_empty(): return
	_rents()
	var s: Dictionary = life.d()["stores"]
	if not s["deal"].is_empty(): return
	if not s["offer"].is_empty():
		if WorldClock.calm() > s["offer"]["until"] or not owned(s["offer"]["store"]) or stock(s["offer"]["store"]) < s["offer"]["n"]: refuse()
		return
	if not mine().keys().any(func(id: String) -> bool: return stock(id) >= 40): return
	if s["next"] < 0.0: s["next"] = snappedf(WorldClock.t + 0.8 + 1.4 * MangoTrade._h("first %.1f" % WorldClock.t), 0.01)
	elif WorldClock.t >= s["next"] and WorldClock.hour > 7.0 and WorldClock.hour < 21.0: _call()

func _rents() -> void:
	for id: String in mine().keys():
		var g: Dictionary = mine()[id]
		_spoil(id, g)
		if g["kind"] != "rent": continue
		var left: float = float(g["until"]) - WorldClock.t
		if left < 10.0 and not g["warn"]: g["warn"] = true; life.main.hud.ring("إيجار %s باقي ليهو نص يوم" % of(id)["name"])
		if left > 0.0 or deal().get("store", "") == id: continue
		_broker(id, "الإيجار انتهى. ")
		life.d()["stores"]["own"].erase(id)
		life.main.hud._say("إيجار %s انتهى" % of(id)["name"], "warn")
		_changed()

## المانجو ليها مدة (ALERTS): المخزن بينبّهك، وبعدها بتتلف. المتفق عليها مع مندوب محسوبة
func _spoil(id: String, g: Dictionary) -> void:
	var n := stock(id)
	var left := life_left(id)
	var soft := 0 if n <= 0 else ALERTS.filter(func(h: float) -> bool: return left <= h).size()
	if soft > int(g.get("soft", 0)) and left > 0.0:
		life.main.hud.ring(("مانجوك في %s بدت تلين وسعرها نازل. %s" if soft == 1 else "الحق مانجوك في %s! %s، بيعها") % [of(id)["name"], life_text(id)])
	g["soft"] = soft
	if n <= 0 or left > 0.0: return
	_take(id, n)
	life.main.hud._say("%s في %s اتلفت، طوّلت من غير بيع" % [Groves.cartons(n), of(id)["name"]], "warn", "box")
	_changed()

func _broker(id: String, why: String) -> void:
	var n := stock(id)
	if n <= 0: return
	var v := int(n * broker_price(id))
	_take(id, n)
	owe(v)
	life.main.hud._say("%sالسمسار شال %s. قروشك عندو في «ضل العمال»: %s جنيه" % [why, Groves.cartons(n), UiKit.num(v)], "warn")

# ------------------------------------------------------------------ الكراتين الباينة واللوحة
func refresh() -> void:
	if life.main == null or life.main.get("world") == null: return
	var c := life._here()
	for f: Dictionary in list():
		var id: String = f["id"]
		var near := Vector2(f["x"], f["z"]).distance_to(c) < SEE
		var sig := "" if not near else ("%s %s %s" % ["own" if owned(id) else "sale", mine().get(id, {}).get("kind", ""), life_text(id) if owned(id) and mine()[id]["n"] > 0 else ""])
		if _signs.get(id, ["", null])[0] != sig:
			if _signs.has(id) and is_instance_valid(_signs[id][1]): _signs[id][1].queue_free()
			_signs[id] = [sig, _board(f) if near else null]
		var n: int = mine()[id]["n"] if near and owned(id) else 0
		if n > 0 and deal().get("leg") == LOADING and deal()["store"] == id: n = maxi(0, n - int(float(deal().get("load", 0.0)) * int(deal()["n"])))      # بتنقص مع الشحن
		if _piles.get(id, [null, 0])[1] == n: continue
		if not _piles.has(id): _piles[id] = [StoreBuilder.pile_node(slots(id).size()), 0]; life.main.world.add_child(_piles[id][0])
		_piles[id][1] = n
		StoreBuilder.fill(_piles[id][0], of(id), slots(id), n)

func _board(f: Dictionary) -> Node3D:
	var own := owned(f["id"])
	var b := HomeBuilder.board("مخزنك" if own else "مخزن للإيجار", ("المانجو " + life_text(f["id"]) if mine()[f["id"]]["n"] > 0 else str(f["name"])) if own else "أو للبيع • " + str(SIZES[f["size"]]["what"]))
	var p := StoreBuilder.world(f, Vector2(float(f.get("gate", 0.0)) - 4.2, float(f["d"]) * 0.5 + 0.2))
	b.position = Vector3(p.x, WorldData.get_height(f["x"], f["z"]) + 1.5, p.y); b.rotation.y = f["ry"]
	life.main.world.add_child(b)
	return b

## اللاعب ما بيدخل في الكراتين
func push(p: Vector3, r: float) -> Vector3:
	for id: String in mine():
		var n: int = _piles.get(id, [null, 0])[1]
		var f := of(id)
		if n <= 0 or absf(p.x - f["x"]) > 26.0 or absf(p.z - f["z"]) > 26.0: continue
		p = StoreBuilder.push(f, slots(id), ceili(n / float(StoreBuilder.PILE)), p, r)
	return p
