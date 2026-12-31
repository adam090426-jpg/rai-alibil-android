class_name MangoRun
extends RefCounted
## تنقل المانجو براك (docs/MANGO_RESEARCH.md §6):
##   load_up: كراتين جنينتك في صندوق البوفالة، وتتباع في سوق المدينة بسعر أحسن من السمسار.
##   drive: سواقة لوري تاجر مليان من «ضل العمال» لطرف الخريطة بأجرة، وبترجع مع زول ماشي المدينة.
## المشوار نفسو في life.errand (Errands.MANGO و LORRY)، فالدرب والتسليم والحفظ هم نفس المشاوير الكبيرة.
## اللوري عربية زي عربيات اللاعب (Car.SPECS["lorry"])، موجود وقت المشوار بس. عربات المرور ما اتلمست.
## ⚠ الأرقام «حق اللعبة»، ما أسعار حقيقية.

const BED := 70                          # كراتين في صندوق البوفالة
const REACH := 45.0                      # البوفالة قريبة كدا من الكراتين
const LOAD_H := 0.5                      # زمن الشحن، ساعة لعب
const MARKET := 14.0                     # سعر الكرتونة في السوق (السمسار 9-11)
const LORRY_BASE := 60.0
const LORRY_KM := 45.0
const CARGO_N := 650
## أطراف الخريطة على الشوارع الكبيرة (من بيانات الشوارع نفسها)، والتاجر بيستلم قبل الطرف بشوية
const EXITS := [{"cities": true, "to": "الطريق الغربي، طرف الخريطة", "at": Vector2(-9300.0, -8199.6)}, {"cities": false, "to": "الطريق الجنوبي، طرف الخريطة", "at": Vector2(-5425.2, 9300.0)}]
const EDGE := 70.0

var life: Living
var _ways := {}                          # رقم الطرف ← [المكان، الدرب بالمتر]
var _spot := []

func _init(l: Living) -> void: life = l
func pl() -> Player: return life.main.player
func idle() -> bool: return not life.errands.active() and life.job().is_empty()

# ------------------------------------------------------------------ البوفالة: من جنينتك للسوق
## سعر الكرتونة في السوق الليلة: بيتغيّر كل يوم، وأول الموسم وآخرو أغلى
static func market_price() -> float:
	var s := Groves.season()
	return snappedf((MARKET + 2.0 * MangoTrade._h("market %d" % Living.today()) + 1.5 * Groves.edge(s)) * (1.0 if s["big"] else 1.2), 0.5)

func can_load(id: String) -> String:
	if not Groves.owned(id): return "الجنينة ما حقتك"
	if life.groves.at(life._here()) != id: return "لازم تكون في الجنينة"
	if life.groves.book(id)["stock"] <= 0: return "ما في كراتين جاهزة"
	if not idle(): return "شايل أمانة. خلّصها أول"
	var b := pl().car("buffalo")
	if b == null: return "محتاج البوفالة. بتتشرى من أي دكان"
	if Vector2(b.position.x, b.position.z).distance_to(life._here()) > REACH: return "جيب البوفالة قريب من هنا"
	return ""

## [كم كرتونة، بكم]
func load_sum(id: String) -> Array:
	var n := mini(BED, life.groves.book(id)["stock"])
	return [n, int(n * market_price())]

func load_up(id: String) -> String:
	var why := can_load(id)
	if why != "": return why
	var q := load_sum(id)
	var m: Dictionary = WorldData.market
	life.groves._page(id)["sold"] += q[0]
	life.errands.start("mango", [life._here(), 30.0, Groves.title(id), id], [Vector2(m["x"], m["z"]), 40.0, m["name"], "market"], {"n": q[0], "pay": q[1], "on": "buffalo", "plot": id})
	if not WorldClock.frozen: WorldClock.set_t(WorldClock.t + LOAD_H)
	life.skipped(LOAD_H, 2)
	life.main.hud._say("شحنت %s في البوفالة. السوق بيدّيك %s جنيه" % [Groves.cartons(q[0]), UiKit.num(q[1])], "", "mango")
	return ""

## خلّى المشوار: الكراتين بترجع الجنينة، ولو الموسم خلص السمسار بيشيلها
func give_back(e: Dictionary) -> void:
	var n := int(e["n"])
	var id := str(e["plot"])
	var s := Groves.season()
	if not Stores.of(id).is_empty(): life.stores.put(id, n); return      # من مخزن: بترجع ليهو
	var g: Dictionary = Groves.mine().get(id, {})
	if not g.is_empty() and s["on"] and int(g["season"]) == int(s["n"]): g["sold"] = maxi(0, int(g["sold"]) - n)
	else: life.add(int(n * 9.0), "السمسار شال %d كرتونة" % n)

## اتباعت: بتدخل في حساب الموسم (ربح ولا خسارة)
func sold(e: Dictionary, pay: int) -> void:
	var g: Dictionary = Groves.mine().get(str(e["plot"]), {})
	if not g.is_empty(): g["got"] += pay

# ------------------------------------------------------------------ لوري التاجر
static func wanted() -> bool: return Groves.season()["on"] and WorldClock.hour >= 6.0 and WorldClock.hour <= 18.5

func way(i: int) -> Array:
	if not _ways.has(i):
		var at: Vector2 = EXITS[i]["at"]
		var p := Vector2(clampf(at.x, WorldData.min_x + EDGE, WorldData.max_x - EDGE), clampf(at.y, WorldData.min_z + EDGE, WorldData.max_z - EDGE))
		var l := RoadGraph.shared().path(WorldData, MangoTrade.SHADE, p)
		if l.size() > 3: p = l[-2] if l[-1].distance_to(l[-2]) > 0.1 and WorldData.road_dist(l[-1].x, l[-1].y) > 2.0 else l[-1]
		_ways[i] = [p, RoadGraph.length(l)]
	return _ways[i]

## [{"i", "who", "to", "m", "pay"}]
func offers() -> Array:
	if not wanted() or not idle(): return []
	var out := []
	for i in EXITS.size():
		var m: float = way(i)[1]
		out.append({"i": i, "who": (Living.today() + int(WorldClock.hour / 6.0)) % MangoTrade.CITIES.size() if EXITS[i]["cities"] else MangoTrade.CITIES.size(), "to": EXITS[i]["to"], "m": m, "pay": roundi((LORRY_BASE + LORRY_KM * m / 1000.0) / 5.0) * 5})
	return out

static func whose(w: int) -> String: return "تاجر " + (str(MangoTrade.CITIES[w]["name"]) if w < MangoTrade.CITIES.size() else "الجنوب")

func drive(o: Dictionary) -> String:
	if not idle(): return "شايل أمانة. خلّصها أول"
	if not MangoTrade.at_shade(life._here()): return "اللوري في «ضل العمال»"
	if not wanted(): return "اللواري بتشحن في موسم المانجو، بالنهار"
	var w := way(int(o["i"]))
	life.errands.start("lorry", [MangoTrade.SHADE, 30.0, MangoTrade.SHADE_NAME, "shade"], [w[0], 60.0, o["to"], "edge_%d" % int(o["i"])], {"n": CARGO_N, "pay": int(o["pay"]), "on": "lorry", "who": int(o["who"])})
	_park()
	life.main.hud._say("لوري %s واقف في الشارع قدامك. سوقو بالراحة" % whose(int(o["who"])), "", "car")
	return ""

## مكان اللوري: في أقرب شارع للضل، على طول الشارع. [مكان، اتجاه]
func spot() -> Array:
	if not _spot.is_empty(): return _spot
	var g := RoadGraph.shared()
	var a := g.star.get_closest_point(MangoTrade.SHADE)
	var p := g.star.get_point_position(a)
	var h := 0.0
	for b in g.star.get_point_connections(a):
		if g.road_of[b] == g.road_of[a]: h = atan2(g.star.get_point_position(b).x - p.x, g.star.get_point_position(b).y - p.y)
	_spot = [p, h]
	return _spot

func _park() -> void: pl().give_car("lorry", spot()[0], spot()[1])

func _drop() -> void:
	var c := pl().car("lorry")
	if c == null: return
	if pl().on_moto and pl().veh == c: pl()._leave_moto()
	pl().drop_car("lorry")

## سلّمو: نزلت منو، والتاجر رجّعك «ضل العمال» (عربيتك أو موترك واقفين هناك)
func arrived() -> void:
	var m := life._here().distance_to(MangoTrade.SHADE)
	var j := life.journey
	if j.busy: _drop(); return
	j.busy = true
	var tw: Tween = life.main.hud.rest.fade(func() -> void: _drop(); j._arrive(MangoTrade.SHADE + Vector2(3.0, 5.0), m * 1.25 / Journey.SPEED["wheels"] / Journey.HOUR_S))
	await tw.finished
	j.busy = false
	life.main.hud._say("رجعت «ضل العمال» مع زول ماشي المدينة • %s" % WorldClock.clock_text())

## مرة في الثانية: اللوري موجود وقت مشوارو بس (بعد رجوع من حفظة برضو)
func tick() -> void:
	var on: bool = life.errands.active() and life.errands.d()["id"] == "lorry"
	var c := pl().car("lorry")
	if on and c == null: _park()
	elif not on and c and not life.journey.busy: _drop()
