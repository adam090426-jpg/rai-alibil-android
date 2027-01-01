class_name Groves
extends RefCounted
## جناينك (life.groves): تشتري قطعة مانجو من صاحبها، وفي الموسم تلقّط براك أو تأجّر عمال، وتبيع الكراتين للتاجر في الجنينة.
## القطع هي نفس قطع OrchardOwners. المعروض منها جزو ثابت (SALE)، وعندو لوحة جنب الدرب.
## الحالة: SaveGame.session["life"]["groves"] = {رقم القطعة: blank() + kind وغيرو} (إضافة بس، الحفظات القديمة بتشتغل).
## الباقي كلو حساب من الساعة: شغل العمال والسعر والموسم. ما في غرامة ولا خسارة: الفاضل آخر الموسم السمسار بيبيعو ليك.
## ⚠ كل الأرقام «حق اللعبة» مؤقتة، ما أسعار حقيقية.

const SALE := 0.42                       # نسبة القطع المعروضة
const SALE_SMALL := 0.8                  # الجنينة الصغيرة اللاصقة في المدينة: عشان تلقى قريب
const MIN_TREES := 40
const MAX_OWN := 5                       # من كل نوع (محصول، أرض) في البداية
const MORE := 2                          # وكل موسم بتخلّصو بيزيد كدا
const MOST := 15                         # آخر حد
const LAND := Vector2(12000.0, 185.0)    # سعر الأرض = ده + الشجر × ده (20,000 لـ 60,000: كلام صاحب اللعبة)
const PER_TREE := 3.0                    # كراتين الشجرة في موسم الصيف (قطعة كاملة ≈ شحنة عربية واحدة: 600-700)
const PLUCK_H := 1.0 / 3.0               # شجرة براك = 20 دقيقة من ساعة اللعبة
const OPEN := 0.66                       # عمر الموسم البيبدا فيهو اللقيط (زي OrchardFruit: النضج من 0.70 ناقص فرق الشجر)
const REACH := 3.0
const NEAR := 15.0                       # من اللوحة
const SEE := 170.0

var life: Living
var trade: MangoTrade                    # التفاوض والعمال والتجار وبيع الأرض
var run: MangoRun                        # تنقل المانجو براك
var _signs := {}                         # رقم القطعة ← Node3D
var _t := 0.0
var _hello := {}
static var _trees := {}                  # رقم القطعة ← {رقم الشجرة: مكان}
static var _gates := {}
static var _all := {}

func _init(l: Living) -> void: life = l; trade = MangoTrade.new(self); run = MangoRun.new(l)

# ------------------------------------------------------------------ القطعة
static func plot(id: String) -> Dictionary:
	var a := id.split("/")
	if a.size() != 3 or not a[1].is_valid_int() or not a[2].is_valid_int(): return {}
	if not WorldData.planted.any(func(e: Dictionary) -> bool: return str(e["id"]) == a[0]): return {}
	return OrchardOwners.of(a[0], int(a[1]), int(a[2]))

static func _entry(id: String) -> Dictionary:
	for e: Dictionary in WorldData.planted: if str(e["id"]) == id.get_slice("/", 0): return e
	return {}

## شجر المانجو في القطعة: رقم ثابت ← مكان. بيتحسب مرة، من نفس حساب الزراعة
static func trees(id: String) -> Dictionary:
	if _trees.has(id): return _trees[id]
	var out := {}
	var e := _entry(id)
	var r: Rect2 = plot(id)["rect"]
	var o := _corner(r)
	var walls: Array = (e["plan"]["walls"] as Array).filter(func(w: Array) -> bool: return r.grow(12.0).intersects(Rect2(w[0], w[1], 0, 0).expand(Vector2(w[2], w[3])).grow(0.1)))
	for i in 20:
		for j in 20:
			var p := OrchardBuilder.mango_at(e, o.x + i, o.y + j, walls)
			if p != Vector2.INF and r.has_point(p): out[i * 64 + j] = p
	_trees[id] = out
	return out

static func _corner(r: Rect2) -> Vector2i: return Vector2i(floori(r.position.x / OrchardBuilder.CELL) - 1, floori(r.position.y / OrchardBuilder.CELL) - 1)

## رقم الشجرة الفي المكان ده
static func key_of(r: Rect2, p: Vector2) -> int:
	var o := _corner(r)
	return (floori(p.x / OrchardBuilder.CELL) - o.x) * 64 + floori(p.y / OrchardBuilder.CELL) - o.y

static func price(id: String) -> int: return roundi((LAND.x + size_of(id) * LAND.y) / 100.0) * 100

## مكان اللوحة: جنب الدرب، وأبعد مكان من الشجر. INF = القطعة ما فيها درب
static func gate(id: String) -> Vector2:
	if _gates.has(id): return _gates[id]
	var e := _entry(id)
	var r: Rect2 = plot(id)["rect"]
	var best := Vector2.INF; var bs := 1.6
	for i in range(2, 49):
		for j in range(2, 49):
			var p := r.position + Vector2(i, j) * 4.0
			var d := WorldData.orchard_track(e, p.x, p.y)
			if d < 3.7 or d > 6.2 or not is_same(WorldData.orchard_at(p.x, p.y), e): continue
			var s := 9.0 - r.get_center().distance_to(p) * 0.03 - absf(d - 4.4)
			for t: Vector2 in trees(id).values(): s = minf(s, p.distance_to(t) - r.get_center().distance_to(p) * 0.004)
			for h: Array in e["plan"]["houses"]: if p.distance_to(Vector2(h[0], h[1])) < maxf(h[2], h[3]) * 0.6 + 5.0: s = -1.0
			for w: Array in e["plan"]["walls"]: if s > bs and WorldData.seg_dist(p, Vector2(w[0], w[1]), Vector2(w[2], w[3])) < 1.6: s = -1.0
			if s > bs: bs = s; best = p
	_gates[id] = best
	return best

## كل القطع البيبيعوها أصحابها: رقم القطعة ← [عدد الشجر، مكان اللوحة x، z]. جاهزة في ملف عشان الخريطة والقوائم ما تحسب شجر.
## لو الجناين أو SALE اتغيّرو: grove_test.tscn -- --grovetest --mobile --write
const FILE := "res://data/groves.json"
static func market() -> Dictionary:
	if _all.is_empty(): _all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _all
static func size_of(id: String) -> int: return int(market()[id][0]) if market().has(id) else trees(id).size()
static func board_at(id: String) -> Vector2: return Vector2(market()[id][1], market()[id][2]) if market().has(id) else gate(id)

static func make_market() -> Dictionary:
	var out := {}
	for e: Dictionary in WorldData.planted:
		var bb: Rect2 = e["bb"]
		var part := SALE if bb.get_area() > 2.5e6 else SALE_SMALL
		for i in range(floori(bb.position.x / OrchardOwners.PLOT), floori(bb.end.x / OrchardOwners.PLOT) + 1):
			for j in range(floori(bb.position.y / OrchardOwners.PLOT), floori(bb.end.y / OrchardOwners.PLOT) + 1):
				if WorldData._hash(i * 61 + 7, j * 43 - 19) < part:
					var id := "%s/%d/%d" % [e["id"], i, j]
					if trees(id).size() >= MIN_TREES and gate(id) != Vector2.INF: out[id] = [trees(id).size(), snappedf(gate(id).x, 0.1), snappedf(gate(id).y, 0.1)]
	return out

static func for_sale(id: String) -> bool: return market().has(id) and not owned(id)

## المعروضة الأقرب ليك
func nearest(n: int) -> Array:
	var p := life._here()
	var l := market().keys().filter(for_sale)
	l.sort_custom(func(a: String, b: String) -> bool: return board_at(a).distance_squared_to(p) < board_at(b).distance_squared_to(p))
	return l.slice(0, n)

# ------------------------------------------------------------------ حقتي
static func mine() -> Dictionary:
	var l: Variant = SaveGame.session.get("life")
	return l["groves"] if l is Dictionary and l.get("groves") is Dictionary else {}
static func owned(id: String) -> bool: return mine().has(id)          # الأرض أو محصول الموسم
static func kind(id: String) -> String: return mine()[id]["kind"] if owned(id) else ""

## صفحة الموسم. وفوقها الثابت: kind (land / crop)، paid، since، bid (عرض شرا الأرض)، bid_day
static func blank() -> Dictionary: return {"season": -1, "cut": [], "hand": 0, "hire": -1.0, "team": 10, "sold": 0, "told": false, "ripe": false, "offer": {}, "deal": {}, "next": -1.0, "spent": 0, "got": 0}

static func fix(v: Variant) -> Dictionary:
	var out := {}
	if not v is Dictionary: return out
	var have := {"land": 0, "crop": 0}
	for id: Variant in v:
		if not id is String or not v[id] is Dictionary or not market().has(id): continue
		var g: Dictionary = v[id].duplicate(true)
		if g.get("kind") != "crop": g["kind"] = "land"
		have[g["kind"]] += 1
		if have[g["kind"]] > MOST: continue
		g["season"] = int(clampf(SaveGame._num(g.get("season"), -1.0), -1.0, 1e6))
		if g["kind"] == "crop" and g["season"] < 0: continue
		for k: String in ["hand", "sold", "spent", "got", "paid", "bid_day"]: g[k] = int(clampf(SaveGame._num(g.get(k), 0.0), 0.0, 1e7))
		for k: String in ["hire", "next"]: g[k] = SaveGame._num(g.get(k), -1.0)
		g["since"] = SaveGame._num(g.get("since"), 0.0)
		g["team"] = int(SaveGame._num(g.get("team"), 10.0))
		if not MangoTrade.TEAMS.has(g["team"]): g["team"] = 10
		for k: String in ["told", "ripe"]: g[k] = g.get(k) == true
		g["offer"] = _nums(g.get("offer"), ["who", "p", "top", "tries", "until"])
		g["deal"] = _nums(g.get("deal"), ["who", "n", "sum", "t"])
		if not g["deal"].is_empty():
			var o := SaveGame._dict(v[id].get("deal"))
			g["deal"]["at"] = SaveGame._num(o.get("at"), -1.0); g["deal"]["full"] = o.get("full") == true
		g["bid"] = _nums(g.get("bid"), ["p", "until"])
		var cut := []
		if g.get("cut") is Array: for e: Variant in g["cut"]: if SaveGame._is_num(e) and trees(id).has(int(e)) and not cut.has(int(e)): cut.append(int(e))
		g["cut"] = cut
		out[id] = g
	return out

## قاموس أرقام كامل، أو {} لو ناقص أو خربان
static func _nums(v: Variant, keys: Array) -> Dictionary:
	var out := {}
	if not v is Dictionary: return out
	for k: String in keys:
		if not SaveGame._is_num(v.get(k)): return {}
		out[k] = clampf(float(v[k]), 0.0, 1e7)
		if k in ["who", "n", "sum", "tries"] or (k == "p" and not keys.has("who")): out[k] = int(out[k])
	if out.has("who") and out["who"] >= MangoTrade.CITIES.size(): return {}
	return out

## كم جنينة ممكن تشتري هسه من كل نوع. بيزيد مع المواسم الخلّصتها (life["grove_done"])
static func limit() -> int:
	var l: Variant = SaveGame.session.get("life")
	return mini(MOST, MAX_OWN + MORE * int(SaveGame._num(l.get("grove_done"), 0.0) if l is Dictionary else 0.0))
static func have(k: String) -> int: return mine().values().filter(func(g: Dictionary) -> bool: return g["kind"] == k).size()
static func limit_text() -> String:
	return "عندك %d محصول و%d أرض. بتقدر لغاية %d من كل نوع%s" % [have("crop"), have("land"), limit(), "، وكل موسم بيزيد %d" % MORE if limit() < MOST else ""]

## موسم وانت عندك جنينة خلص: الحد بيزيد مرة واحدة
func _season_done(n: int) -> void:
	var l := life.d()
	if n <= int(l.get("grove_last", -1)): return
	var was := limit()
	l["grove_last"] = n; l["grove_done"] = int(l.get("grove_done", 0)) + 1
	if limit() > was: life.main.hud._say("خلّصت موسم، والناس عرفوك! هسه بتقدر تشتري لغاية %d جنينة" % limit() if limit() > 10 else "خلّصت موسم، والناس عرفوك! هسه بتقدر تشتري لغاية %d جناين" % limit(), "good", "mango")

func at(p: Vector2) -> String: return str(OrchardOwners.at(p.x, p.y).get("id", ""))

## القطعة القدامك: حقتك (أي مكان فيها)، أو المعروضة (جنب اللوحة). للشاشة ولزرار الفعل
func station(p: Vector2) -> Dictionary:
	if MangoTrade.at_shade(p): return {"kind": "shade", "name": MangoTrade.SHADE_NAME, "pos": MangoTrade.SHADE}
	var id := at(p)
	if id == "" : return {}
	if owned(id): return {"kind": "grove", "name": title(id), "id": id, "own": true, "pos": plot(id)["rect"].get_center()}
	if not for_sale(id) or board_at(id).distance_to(p) > NEAR: return {}
	return {"kind": "grove", "name": plot(id)["name"], "id": id, "own": false, "pos": board_at(id)}

static func title(id: String) -> String: return "جنينتك" if kind(id) == "land" else str(plot(id)["name"])

# ------------------------------------------------------------------ الموسم والحساب
## {"n": رقم الموسم (زوجي صيف، فردي خريف)، "on": اللقيط فاتح، "flower": ساعة الزهر، "u": عمرو 0..1، "big"، "from"، "to": ساعات من بداية الرحلة}
static func season() -> Dictionary: return season_at(WorldClock.t)
static func season_at(t: float) -> Dictionary:
	var year := WorldClock.YEAR_DAYS * 24.0
	var best := {}
	for y in range(maxi(0, int(t / year)) - 1, int(t / year) + 2):
		for big: bool in [false, true]:
			var c := OrchardFruit.MAIN if big else OrchardFruit.LIGHT
			var a := _when(c.x + OPEN * c.y) + y * year
			var b := _when(c.x + c.y - 0.02) + y * year
			if b <= t: continue
			if best.is_empty() or a < best["from"]: best = {"n": y * 2 + (0 if big else 1), "on": t >= a, "big": big, "from": a, "to": b, "flower": minf(a, _when(c.x + 0.1 * c.y) + y * year), "u": lerpf(OPEN, 1.0, clampf((t - a) / (b - a), 0.0, 1.0))}
	return best

## الشهر (5 يونيو … 17 آخر مايو) ← ساعة من بداية السنة
static func _when(m: float) -> float:
	var x := clampf(m, WorldClock.MONTH_FROM[0], WorldClock.MONTH_FROM[3])
	for s in 3:
		if x <= WorldClock.MONTH_FROM[s + 1]: return (s + (x - WorldClock.MONTH_FROM[s]) / (WorldClock.MONTH_FROM[s + 1] - WorldClock.MONTH_FROM[s])) * WorldClock.SEASON_DAYS * 24.0
	return 0.0

## المتوقع من القطعة في الموسم (كراتين)، قبل حظ الموسم (MangoTrade.luck)
static func crop(id: String, big: bool) -> int:
	if big: return roundi(trees(id).size() * PER_TREE)
	var n := 0.0
	for p: Vector2 in trees(id).values(): n += OrchardFruit.of(p).g * PER_TREE
	return roundi(n)
static func crop_real(id: String, big: bool, n: int) -> int: return roundi(crop(id, big) * MangoTrade.luck(id, n))

## ساعات شغل العمال بين لحظتين (نفس دوام OrchardCrew: الصباح والعصر)
static func work_hours(a: float, b: float) -> float:
	var n := 0.0
	for d in range(int(a / 24.0), int(b / 24.0) + 1):
		for w: Vector2 in [Vector2(6.4, 11.6), Vector2(14.9, 18.0)]: n += maxf(0.0, minf(b, d * 24.0 + w.y) - maxf(a, d * 24.0 + w.x))
	return n

## {"crop", "hand", "men", "left": في الشجر، "stock": جاهزة للبيع، "busy": العمال شغالين}
func book(id: String) -> Dictionary: return count(id, season())
static func count(id: String, s: Dictionary) -> Dictionary:
	var g: Dictionary = mine().get(id, blank())
	var all := crop_real(id, s["big"], s["n"]) if s["on"] else crop(id, s["big"])
	if int(g["season"]) != int(s["n"]) or not s["on"]: return {"crop": all, "hand": 0, "men": 0, "left": all if s["on"] else 0, "stock": 0, "busy": false}
	var hand := mini(int(g["hand"]), all)
	var men := 0
	if g["hire"] >= 0.0: men = clampi(int(int(g["team"]) * MangoTrade.EACH * work_hours(g["hire"], minf(WorldClock.t, s["to"]))), 0, all - hand)
	return {"crop": all, "hand": hand, "men": men, "left": all - hand - men, "stock": maxi(0, hand + men - int(g["sold"])), "busy": g["hire"] >= 0.0 and all - hand - men > 0}

## 0 في عزّ الموسم (رخيص)، 1 في أولو وآخرو (غالي)
static func edge(s: Dictionary) -> float: return minf(1.0, absf((float(s["u"]) - 0.83) / 0.17))
## سعر الكرتونة عند السمسار. التجار أحسن منو (MangoTrade)
static func carton_price(s: Dictionary) -> float: return (9.0 + 2.0 * edge(s)) * (1.0 if s["big"] else 1.2)
func value(id: String) -> int: return int(book(id)["stock"] * carton_price(season()))

## أول ما نلمس قطعة في موسم جديد: نفتح ليها صفحة جديدة
func _page(id: String) -> Dictionary:
	var g: Dictionary = life.d()["groves"][id]
	var s := season()
	if s["on"] and int(g["season"]) != int(s["n"]): g.merge(blank(), true); g["season"] = int(s["n"])
	return g

# ------------------------------------------------------------------ الأفعال ("" = تم)
## للسمسار: وشك في وشو، في الجنينة أو في «ضل العمال»
func meets_broker(id: String) -> bool: return at(life._here()) == id or (MangoTrade.at_shade(life._here()) and MangoTrade.broker_here())
func sell(id: String) -> String:
	if not owned(id): return "الجنينة ما حقتك"
	if not meets_broker(id): return "السمسار بيلاقيك في الجنينة أو في «ضل العمال»"
	return _sell(id)
func _sell(id: String) -> String:
	var n: int = book(id)["stock"]
	if n <= 0: return "ما في كراتين جاهزة"
	var v := value(id)
	var g := _page(id)
	g["sold"] += n; g["got"] += v
	life.add(v, "بيع %d كرتونة مانجو" % n)
	Haptic.done()
	return ""

func _after() -> void:
	Haptic.done()
	if life.main.get("crew"): life.main.crew.replan()
	_t = 0.0
	life.changed.emit()

## شجرة من جنينتك ناضجة وقدامك، أو -1
func ripe_near(p: Vector2) -> int:
	var id := at(p)
	if id == "" or not owned(id) or not season()["on"]: return -1
	var best := -1; var bd := REACH
	var got := _picked(id)
	for k: int in trees(id):
		var t: Vector2 = trees(id)[k]
		if t.distance_to(p) < bd and ripe(t) and not _bare(k, got): bd = t.distance_to(p); best = k
	return best if book(id)["left"] > 0 else -1

static func ripe(t: Vector2) -> bool:
	var st := OrchardFruit.state(t, WorldClock.month)
	return st["much"] > 0.12 and st["stage"] in ["ripe", "falling"]

func pluck() -> String:
	var p := life._here()
	var k := ripe_near(p)
	if k < 0: return ""
	if life.need("rest") < 12.0 or life.need("food") < 8.0: return "تعبت. ارتاح وكُل حاجة أول"
	var id := at(p)
	var g := _page(id)
	var n := mini(maxi(1, roundi(PER_TREE * MangoTrade.luck(id, season()["n"]) * (1.0 if season()["big"] else OrchardFruit.of(trees(id)[k]).g))), book(id)["left"])
	g["cut"].append(k); g["hand"] += n
	if not WorldClock.frozen: WorldClock.set_t(WorldClock.t + PLUCK_H)
	life.skipped(PLUCK_H, 2)
	dress(true)
	life.changed.emit()
	return "لقطت %s. جاهزة للبيع: %d" % [cartons(n), book(id)["stock"]]

## تاكل من الشجرة، في أي جنينة (الناس بيقولو ليك بالعافية). الشبع: EAT_MAX في اليوم. ما بيتحفظ، وما بينقّص من المحصول
const EAT_MAX := 4
var _ate := Vector2i(-1, 0)              # اليوم، كم مرة
func can_eat(p: Vector2) -> bool:
	if not season()["on"] or at(p) == "" or life.main.player.ride != null or life.main.player.on_moto: return false
	if owned(at(p)): return ripe_near(p) >= 0
	var k := WorldData.tile_key(p.x, p.y)
	for i in range(k.x - 1, k.x + 2):
		for j in range(k.y - 1, k.y + 2):
			for t: Array in life.main.world.orchard.mangoes.get(Vector2i(i, j), []): if p.distance_to(t[0]) < REACH and ripe(t[0]): return true
	return false

func eat() -> String:
	if not can_eat(life._here()): return "ما في مانجو ناضجة قدامك"
	var day := floori(WorldClock.t / 24.0)
	if _ate.x != day: _ate = Vector2i(day, 0)
	if _ate.y >= EAT_MAX: return "شبعت مانجو الليلة"
	var why := life.buy("mango")
	if why == "": _ate.y += 1
	return why

static func cartons(n: int) -> String: return HerdBook.count(n, "كرتونة", "كرتونتين", "كراتين", "كرتونة")

# ------------------------------------------------------------------ الشجر الاتلقط: من غير ثمر
static func bare(id: String, k: int) -> bool: return _bare(k, _picked(id))
## [الشجر اللقطو بيدو، كم من الباقي لقطو العمال 0..1]
static func _picked(id: String) -> Array:
	var g: Dictionary = mine().get(id, {})
	var s := season()
	if g.is_empty() or not s["on"] or int(g["season"]) != int(s["n"]): return [{}, 0.0]
	var cut := {}
	for k: int in g["cut"]: cut[k] = true
	if g["hire"] < 0.0: return [cut, 0.0]
	var c := count(id, s)
	return [cut, float(c["men"]) / maxf(1.0, c["men"] + c["left"])]
static func _bare(k: int, q: Array) -> bool: return q[0].has(k) or WorldData._hash(k * 7 + 3, k * 13 - 5) * 0.9999 < q[1]

## نظبط ثمار القطع القريبة، حبة حبة (1 مللي في المرة). now = الشجرة القدامك هسه؛ غير كده الشجرة بتتغيّر وانت ما شايفها بس
func dress(now := false) -> void:
	var pos := life._here()
	if now:
		for mi: MultiMeshInstance3D in _cells(at(pos), Rect2(pos, Vector2.ZERO).grow(REACH + 1.0)): _dress(at(pos), mi, pos, true)
		return
	if _todo.is_empty():
		for id: String in _touched.keys() + mine().keys():
			if owned(id) and _touched.has(id): continue
			var r: Rect2 = plot(id)["rect"]
			if not owned(id): _touched.erase(id)            # حفظة تانية: نرجّع الثمر
			if r.grow(120.0).has_point(pos): for mi: MultiMeshInstance3D in _cells(id, r): _todo.append([id, mi])
	var t0 := Time.get_ticks_usec()
	while not _todo.is_empty() and Time.get_ticks_usec() - t0 < 1000:
		var e: Array = _todo.pop_back()
		if is_instance_valid(e[1]) and e[1].is_inside_tree(): _dress(e[0], e[1], pos, false)
var _touched := {}                       # قطع اتعرّت فيها شجرة
var _todo := []

func _cells(id: String, box: Rect2) -> Array:
	return life.get_tree().get_nodes_in_group(OrchardFruit.GROUP).filter(func(mi: Node3D) -> bool:
		var ch: float = OrchardFruit.CH[mi.get_meta("kind")]
		return id != "" and mi.get_meta("kind") in ["hi", "lo"] and box.intersects(Rect2(mi.position.x - ch * 0.5, mi.position.z - ch * 0.5, ch, ch)))

func _dress(id: String, mi: MultiMeshInstance3D, pos: Vector2, now: bool) -> void:
	var got := _picked(id)
	var tag := "keys_%d" % hash(id)
	var is_new := not mi.has_meta(tag)
	if is_new and got[0].is_empty() and got[1] <= 0.0: return
	var o := Vector2(mi.position.x, mi.position.z)
	if is_new:                                             # أول مرة: كل نسخة ياتا شجرة
		if not mi.has_meta("buf"): mi.set_meta("buf", mi.multimesh.buffer)
		var src: PackedFloat32Array = mi.get_meta("buf")
		var r: Rect2 = plot(id)["rect"]
		var ks := PackedInt32Array()
		for i in src.size() / 20:
			var p := Vector2(src[i * 20 + 3], src[i * 20 + 11]) + o
			ks.append(key_of(r, p) if r.has_point(p) else -1)
		mi.set_meta(tag, ks)
	var keys: PackedInt32Array = mi.get_meta(tag)
	var full: PackedFloat32Array = mi.get_meta("buf")
	var off: Dictionary = mi.get_meta("off", {})
	var cam: Transform3D = life.main.cam.global_transform
	var eye := Vector2(cam.origin.x, cam.origin.z)
	var look := -Vector2(cam.basis.z.x, cam.basis.z.z).normalized()
	var change := false
	for i in keys.size():
		if keys[i] < 0: continue
		var w := _bare(keys[i], got)
		if w == off.has(i): continue
		var p := Vector2(full[i * 20 + 3], full[i * 20 + 11]) + o
		var far := p.distance_to(pos)
		if not (is_new or far > 60.0 or (now and far < REACH + 1.0) or (far > 12.0 and (p - eye).normalized().dot(look) < 0.1)): continue
		if w: off[i] = true
		else: off.erase(i)
		change = true
	if not change: return
	_touched[id] = true
	mi.set_meta("off", off)
	var b := full.duplicate()
	for i: int in off: for q in [0, 1, 2, 4, 5, 6, 8, 9, 10]: b[i * 20 + q] = 0.0
	mi.multimesh.buffer = b

# ------------------------------------------------------------------ 4 مرات في الثانية
func tick() -> void:
	if not mine().is_empty() or not _touched.is_empty(): dress()
	_t -= 0.25
	if _t > 0.0: return
	_t = 1.0
	_seasons()
	trade.tick()
	run.tick()
	_boards()

## موسم جديد نضج، أو موسم خلص وفضل كراتين، أو العمال خلّصو
func _seasons() -> void:
	var s := season()
	for id: String in mine().keys():
		var g: Dictionary = mine()[id]
		if g["season"] >= 0 and int(g["season"]) != int(s["n"]):
			_season_done(int(g["season"]))
			if g["deal"].get("full", false):               # المندوب ما بيستنى موسم كامل: خلّاها عند السمسار
				g["got"] += g["deal"]["sum"]; life.stores.owe(g["deal"]["sum"]); g["deal"] = {}
				life.main.hud._say("المندوب خلّى قروشك عند السمسار في «ضل العمال»")
			elif not g["deal"].is_empty(): trade._undo(g)
			var n := _left_over(id, g)
			var got: int = int(g["got"]) + n[1] - int(g["spent"])
			if n[0] > 0:
				life.stores.owe(n[1])
				life.main.hud._say("الموسم انتهى. السمسار باع %s، وقروشك عندو في «ضل العمال»: %s جنيه" % [cartons(n[0]), UiKit.num(n[1])], "good")
			if g["kind"] == "crop":                        # الأرض رجعت لصاحبها
				got -= int(g["paid"])
				life.d()["groves"].erase(id)
				life.main.hud._say("موسم %s خلص. %s %s جنيه" % [plot(id)["name"], "ربحت" if got >= 0 else "خسرت", UiKit.num(absi(got))], "good" if got >= 0 else "warn")
				_after()
				continue
			g.merge(blank(), true)
		if s["on"]: _page(id)
		if s["on"] and not g["ripe"]:
			g["ripe"] = true
			life.main.hud._say("المانجو نضجت! جيب عمال من «ضل العمال»", "", "mango")
		if g["hire"] >= 0.0 and g.get("told") != true and not book(id)["busy"]:
			g["told"] = true; life.main.hud._say("العمال خلّصو جنينتك: %s جاهزة للبيع" % cartons(book(id)["stock"]), "", "mango")

## الموسم الفات: كم كرتونة فضلت، وبكم السمسار باعها
func _left_over(id: String, g: Dictionary) -> Array:
	var y := int(floor(int(g["season"]) / 2.0)); var big := int(g["season"]) % 2 == 0
	var c := OrchardFruit.MAIN if big else OrchardFruit.LIGHT
	var end := _when(c.x + c.y - 0.02) + y * WorldClock.YEAR_DAYS * 24.0
	var all := crop_real(id, big, int(g["season"]))
	var hand := mini(int(g["hand"]), all)
	var men := clampi(int(int(g["team"]) * MangoTrade.EACH * work_hours(g["hire"], end)), 0, all - hand) if g["hire"] >= 0.0 and g["hire"] < end else 0
	var n := maxi(0, hand + men - int(g["sold"]))
	return [n, int(n * carton_price({"u": 1.0, "big": big}) * HerdBook.BROKER)]

## اللوحات: المعروضة وحقتك، القريبة بس. لوحة جديدة واحدة في المرة
func _boards() -> void:
	var pos := life._here()
	var fresh := false
	for id: String in market():
		var own := kind(id)
		var near := board_at(id).distance_squared_to(pos) < SEE * SEE
		if _signs.has(id):
			var s: Node3D = _signs[id]
			if near and s.get_meta("own") == own:
				var man: Node3D = s.get_node_or_null("man")
				if man and man.visible != MangoTrade.owner_here() and board_at(id).distance_to(pos) > 22.0: man.visible = not man.visible
				continue
			s.queue_free(); _signs.erase(id)
		if not near or fresh: continue
		fresh = true
		_signs[id] = _board(id, own)

func _board(id: String, own: String) -> Node3D:
	var e := _entry(id)
	var g := board_at(id)
	var f := func(x: float, y: float) -> float: return WorldData.orchard_track(e, g.x + x, g.y + y)
	var out := Vector2(f.call(0.5, 0.0) - f.call(-0.5, 0.0), f.call(0.0, 0.5) - f.call(0.0, -0.5))
	var s := HomeBuilder.board({"land": "جنينتك", "crop": "محصولها حقك"}.get(own, "جنينة للبيع"), str(plot(id)["name"]) if own == "" else "%d شجرة مانجو" % size_of(id), true)
	s.set_meta("own", own)
	s.position = Vector3(g.x, WorldData.get_height(g.x, g.y) + 1.45, g.y)
	s.rotation.y = atan2(-out.x, -out.y)          # وشها على الدرب
	if own == "":                                  # صاحبها واقف جنب اللوحة
		var p := Vector2(g.x, g.y) + Vector2(1.75, 0.35).rotated(-s.rotation.y)
		var man := Loads.crew(["manStand"], [Transform3D(Basis(), Vector3(1.75, WorldData.get_height(p.x, p.y) - s.position.y, 0.35))])
		man.name = "man"; man.visible = MangoTrade.owner_here()
		s.add_child(man)
	life.main.world.add_child(s)
	return s
