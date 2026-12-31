class_name Stations
extends RefCounted
## الركوب من المواقف التلاتة (life.rides). شكلها في world/station_yard.gd ومكانها في tools/stations.js.
##   near: ركشة أو كارو، للبيت وجوه المدينة والأرياف القريبة، ومعاك حاجاتك
##   far:  لوري أو عربية، للأرياف البعيدة
##   bus:  الباصات حركة عادية: بتطلع برّه الخريطة وبترجع (actors/bus_line.gd). اللاعب ما بيركبها، ركوبو جوه الخريطة بس
## الأجرة والزمن «حق اللعبة»، ما أسعار حقيقية. ما في حالة محفوظة.

const WAYS := {
	"rickshaw": {"use": "near", "name": "ركشة", "base": 8.0, "km": 9.0, "v": 11.0, "open": [5.5, 21.0]},
	"karo": {"use": "near", "name": "كارو", "base": 4.0, "km": 4.0, "v": 6.5, "open": [5.5, 19.0]},
	"lorry": {"use": "far", "name": "لوري", "base": 5.0, "km": 4.0, "v": 12.0, "open": [5.5, 17.0]},
	"car": {"use": "far", "name": "عربية", "base": 12.0, "km": 8.0, "v": 16.0, "open": [5.5, 19.0]}}
const NEAR := 5500.0                     # من السوق. أبعد من كده: من موقف اللواري
const PAY_TOWN := ["hospital", "livestock_market", "court", "bank_agri", "university"]

var life: Living
var busy := false
var _m := {}                             # طول الدرب من الموقف للمكان (بيتحسب مرة)

func _init(l: Living) -> void: life = l

## الموقف الواقف فيهو، بشكل محطة لشاشة المعيشة، أو {}
static func here(p: Vector2) -> Dictionary:
	var s := WorldData.station_at(p.x, p.y, 1.5)
	return {} if s.is_empty() or s["use"] == "bus" else {"kind": "yard_" + str(s["use"]), "id": s["id"], "name": s["name"], "pos": Vector2(s["x"], s["z"])}

static func yard(use: String) -> Dictionary:
	for s: Dictionary in WorldData.stations: if s["use"] == use: return s
	return {}

static func is_near(p: Vector2) -> bool: return p.distance_to(Vector2(WorldData.market["x"], WorldData.market["z"])) < NEAR

func _far(use: String, id: String, p: Vector2) -> float:
	var k := use + id
	if not _m.has(k):
		var s := yard(use)
		var from := Vector2(s["x"], s["z"])
		_m[k] = maxf(RoadGraph.length(RoadGraph.shared().path(WorldData, from, p)), from.distance_to(p))
	return _m[k]

## الأماكن من الموقف ده: [{id، name، pos، m}]. الأمانة الشايلها أول واحدة، وبعدها بيتك، وبعدها الأقرب
func places(use: String) -> Array:
	var out := []
	var y := yard(use)
	if y.is_empty(): return out
	var from := Vector2(y["x"], y["z"])
	var add := func(id: String, name_s: String, p: Vector2, first: int) -> void:
		if out.any(func(o: Dictionary) -> bool: return o["pos"].distance_to(p) < 30.0): return
		if p.distance_to(from) < 250.0: return
		if is_near(p) != (use == "near") and first > 0: return
		out.append({"id": id, "name": name_s, "pos": p, "m": _far(use, id, p), "first": first})
	var j := life.job()
	if not j.is_empty():
		var at := Vector2(j["x"], j["z"])
		if is_near(at) == (use == "near"): add.call(j["id"], "أمانتك • " + str(j["to"]), at, 0)
	for h: Dictionary in Homes.LIST: if Homes.owned(h["id"]): add.call(h["id"], h["name"], Homes.gate(h), 1)
	for s: Dictionary in WorldData.start_places():
		if s["id"] == "home": add.call("home", s["name"], s["pos"], 1)
		elif s["group"] in ["camp", "village"]: add.call(s["id"], s["name"], s["pos"], 2)
		elif s["id"] in PAY_TOWN or str(s["id"]).begins_with("station_"): add.call(s["id"], s["name"], s["pos"], 3)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["m"] < b["m"] if a["first"] == b["first"] else a["first"] < b["first"])
	return out

static func fare(way: String, m: float) -> int: return maxi(5, roundi((WAYS[way]["base"] + WAYS[way]["km"] * m / 1000.0) / 5.0) * 5)
static func hours(way: String, m: float) -> float: return m / WAYS[way]["v"] / Journey.HOUR_S
static func open(way: String) -> bool: return WorldClock.hour >= WAYS[way]["open"][0] and WorldClock.hour <= WAYS[way]["open"][1]

## «ساعة ونص» وكده، للشاشة
static func time_text(h: float) -> String:
	if h < 0.75: return "نص ساعة"
	if h < 1.25: return "ساعة"
	return HerdBook.count(maxi(2, roundi(h)), "ساعة", "ساعتين", "ساعات", "ساعة")

## "" = ممكن
func block(way: String, pay: int) -> String:
	var w: Dictionary = WAYS[way]
	var pl: Player = life.main.player
	if here(life._here()).get("kind", "") != "yard_" + str(w["use"]): return "تعال الموقف أول"
	if pl.on_moto or pl.ride: return "انزل أول"
	if life.main.herd.drive: return "سايق إبلك معاك. خلّيهم أول"
	if life.errands.active() and Errands.def(life.errands.d()["id"]).has("car"): return "الشغلة الماسكها محتاجة عربيتك"
	if not open(way): return "ال%s %s من %s لحدي %s" % [w["name"], "بتطلع" if way in ["rickshaw", "car"] else "بيطلع", WorldClock.text_at(w["open"][0]), WorldClock.text_at(w["open"][1])]
	if life.money() < pay: return "ناقصك %s جنيه" % UiKit.num(pay - life.money())
	return ""

## يركب ويصل. "" = ركب
func ride(way: String, o: Dictionary) -> String:
	if busy: return "انتظر شوية"
	var pay := fare(way, o["m"])
	var why := block(way, pay)
	if why != "": return why
	busy = true
	life.add(-pay, "أجرة " + str(WAYS[way]["name"]))
	await life.main.hud.rest.fade(func() -> void:
		life.journey._arrive(o["pos"], hours(way, o["m"]))
		if life.errands.active(): life.errands.guide_me()
		elif not life.job().is_empty(): life.guide_me()).finished
	busy = false
	life.main.hud._say("وصلت %s • %s" % [str(o["name"]).trim_prefix("أمانتك • "), WorldClock.clock_text()], "place")
	return ""
