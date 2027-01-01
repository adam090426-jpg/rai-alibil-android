class_name Errands
extends RefCounted
## مشاوير كبيرة: شغلة فيها كذا خطوة وحكاية صغيرة (دوا مستعجل، أولاد المدرسة، موية للقرية، زول عيان، عرس…).
## الأماكن كلها من world.json. ما في غرامة ولا خسارة: لو اتأخرت بتاخد نص الأجر، ولو خلّيتها ما بتخسر شي.
## الحالة في life.errand ({} = ما في): {id, name, i, from, by, pay, steps: [{x, z, r, to, fid, act, say, cargo, open?, car?}]}

const BASE := 40.0
const PER_KM := 32.0
const CAR_MORE := 1.25                 # المشوار المحتاج عربية
const HOUR_S := 120.0                  # ساعة اللعبة بالثواني
const OFFICE := ["health", "school", "public", "hq", "police", "prison", "base"]
## from = وين بتتلقى (نوع المكان، أو id المرفق). at = [مكان الخطوة، الزرار، كلام بعدها، الشايلو بعدها]
## مكان الخطوة: id مرفق، أو village / camp / hafir / school / from (المكان الأداك المشوار)
const DEFS := {
	"medicine": {"name": "دوا مستعجل", "from": ["health", "camp", "shop"], "fast": true, "steps": [
		["hospital", "استلم الدوا", "استلمت الدوا. الزول راجيك، أمش سريع", "كرتونة دوا"], ["village", "سلّم الدوا", "الدوا وصل", ""]]},
	"kids": {"name": "وصّل الأولاد المدرسة", "from": ["camp", "home", "shop", "school"], "car": true, "hours": [5.0, 11.0], "steps": [
		["village", "ركّب الأولاد", "الأولاد ركبو. سوق بالراحة", "أولاد"], ["school", "نزّل الأولاد", "الأولاد وصلو المدرسة", ""]]},
	"water": {"name": "موية للقرية", "from": ["camp", "home", "shop", "hq"], "car": true, "steps": [
		["hafir", "املا البراميل", "البراميل اتملت", "برميل موية"], ["village", "نزّل الموية", "الموية وصلت الناس", ""]]},
	"patient": {"name": "ودّي العيان المستشفى", "from": ["camp", "home", "shop"], "car": true, "fast": true, "steps": [
		["village", "ركّب العيان", "العيان ركب ومعاهو أخوهو", "عيان"], ["hospital", "نزّلو في المستشفى", "الدكتور استلمو. ربنا يشفيهو", ""]]},
	"paper": {"name": "ورق المحلية", "from": ["school", "health", "public", "shop"], "steps": [
		["fic_locality", "اختم الورق", "الورق اتختم. رجّعو", "كرتونة ورق", [8.0, 14.5]], ["from", "سلّم الورق", "الورق وصل مختوم", ""]]},
	"wedding": {"name": "حاجات العرس", "from": ["camp", "home", "shop"], "steps": [
		["market", "شيل السكر", "شلت السكر. باقي البلح", "شوال سكر", [7.0, 18.5]], ["market_takilat", "شيل البلح", "كلو جاهز. الناس راجين", "شوال بلح", [7.0, 18.5]], ["village", "سلّم حاجات العرس", "البيت كلو فرحان. مبروك", ""]]},
	"visit": {"name": "أكل للمسجون", "from": ["home", "camp", "shop", "police"], "steps": [
		["market", "شيل الأكل", "شلت الأكل. الزيارة من 9 لحدي 1", "كرتونة أكل", [7.0, 18.5]], ["fic_prison", "سلّم الأكل", "العسكري وصّلو ليهو", "", [9.0, 13.0]]]},
	"letter": {"name": "جواب للعمدة", "from": ["police", "hq", "public"], "steps": [
		["village", "سلّم الجواب", "العمدة قرا الجواب وكتب الرد", "كرتونة ورق"], ["from", "سلّم الرد", "الرد وصل", ""]]},
	"bread": {"name": "عيش لمطبخ القاعدة", "from": ["shop", "base"], "steps": [
		["market", "شيل العيش", "شلت العيش", "شوال عيش", [6.0, 18.5]], ["fic_base", "نزّل العيش", "المطبخ استلم العيش", "", [6.0, 19.0]]]},
	"vet": {"name": "دوا الإبل للفريق", "from": ["home", "camp", "health", "cattle"], "steps": [
		["livestock_market", "استلم دوا الإبل", "استلمت الدوا. الفريق راجيهو", "كرتونة دوا"], ["camp", "سلّم دوا الإبل", "الإبل كلها أخدت دواها", ""]]},
}
## مشوار الركاب (core/fares.gd): نفس الحالة، وأول خطوة بتكون خلصت لما يركبو. زيادة عليها n = عددهم، on = العربية الراكبين فيها
const FARE := {"name": "أجرة ركاب", "from": [], "car": true, "steps": [["from", "ركّب الركاب", "", ""], ["to", "نزّل الركاب", "الركاب نزلو بالسلامة", ""]]}

## المانجو (core/mango_run.gd): بنفس طريقة الركاب. n = كراتين، on = العربية، plot = الجنينة، who = التاجر
const MANGO := {"name": "مانجو للسوق", "from": [], "car": true, "steps": [["from", "اشحن المانجو", "", "مانجو"], ["to", "بيع المانجو", "بعت المانجو في السوق", ""]]}
const LORRY := {"name": "سواقة لوري مانجو", "from": [], "car": true, "steps": [["from", "استلم اللوري", "", ""], ["to", "سلّم اللوري", "سلّمت اللوري لصاحبو", ""]]}
## من جنينتك لمخزنك (core/stores.gd): بالبوفالة، ومن غير أجر
const STOCK := {"name": "مانجو للمخزن", "from": [], "car": true, "steps": [["from", "اشحن المانجو", "", "مانجو"], ["to", "نزّل الكراتين", "الكراتين في المخزن", ""]]}
## عمال الجنينة معاك في البوفالة (core/mango_trade.gd: ride). n = عددهم، fee = أجرتهم المدفوعة، plot = الجنينة
const CREW := {"name": "عمال للجنينة", "from": [], "car": true, "steps": [["from", "ركّب العمال", "", "عمال"], ["to", "نزّل العمال", "العمال نزلو وبدو الشغل", ""]]}
const SPECIAL := {"fare": FARE, "mango": MANGO, "lorry": LORRY, "stock": STOCK, "crew": CREW}

var life: Living
var _key := ""
var _offer := {}

func _init(l: Living) -> void: life = l
static func def(id: String) -> Dictionary: return SPECIAL[id] if SPECIAL.has(id) else DEFS[id]
func is_fare() -> bool: return active() and d()["id"] == "fare"
func d() -> Dictionary: return life.d()["errand"]
func active() -> bool: return not d().is_empty()
func step() -> Dictionary: return d()["steps"][d()["i"]]
## الشايلو هسه ("" = ما شايل)
func cargo() -> String: return "" if not active() or d()["i"] == 0 else str(d()["steps"][d()["i"] - 1]["cargo"])
func late() -> bool: return active() and float(d()["by"]) > 0.0 and WorldClock.calm() > float(d()["by"])

static func fix(v: Variant) -> Dictionary:
	var r := SaveGame._dict(v)
	if not (DEFS.has(SaveGame._str(r.get("id"))) or SPECIAL.has(SaveGame._str(r.get("id")))) or not r.get("steps") is Array: return {}
	for k: String in ["i", "by", "pay"]: if not SaveGame._is_num(r.get(k)): return {}
	var steps: Array = def(r["id"])["steps"]
	if r["steps"].size() != steps.size() or int(r["i"]) < 0 or int(r["i"]) >= steps.size(): return {}
	var out := {"id": r["id"], "i": int(r["i"]), "by": clampf(float(r["by"]), 0.0, 1e9), "pay": int(clampf(float(r["pay"]), 0.0, 2000.0)), "steps": []}
	for i in steps.size():
		var s := SaveGame._dict(r["steps"][i])
		if not s.get("to") is String or not s.get("fid") is String: return {}
		for k: String in ["x", "z", "r"]: if not SaveGame._is_num(s.get(k)): return {}
		out["steps"].append(_step(steps[i], Vector2(clampf(float(s["x"]), -20000.0, 20000.0), clampf(float(s["z"]), -20000.0, 20000.0)), clampf(float(s["r"]), 5.0, 80.0), s["to"], s["fid"]))
	if r["id"] == "fare":
		if not Fares.SEATS.has(SaveGame._str(r.get("on"))) or not SaveGame._is_num(r.get("n")): return {}
		out["on"] = r["on"]; out["n"] = int(clampf(float(r["n"]), 1.0, Fares.SEATS[r["on"]])); out["i"] = 1
		out["steps"][0]["cargo"] = "ركاب %d" % out["n"]
	elif SPECIAL.has(r["id"]):
		if not SaveGame._is_num(r.get("n")): return {}
		out["on"] = "lorry" if r["id"] == "lorry" else "buffalo"; out["i"] = 1
		out["n"] = int(clampf(float(r["n"]), 1.0, 700.0))
		if r["id"] == "crew":
			out["n"] = mini(out["n"], MangoTrade.SEATS); out["fee"] = int(clampf(SaveGame._num(r.get("fee"), 0.0), 0.0, 20000.0)); out["steps"][0]["cargo"] = "عمال %d" % out["n"]
		out["plot"] = SaveGame._str(r.get("plot")); out["who"] = int(clampf(SaveGame._num(r.get("who"), 0.0), 0.0, MangoTrade.CITIES.size()))
	return out

static func _step(a: Array, p: Vector2, r: float, to: String, fid: String) -> Dictionary:
	var s := {"x": snappedf(p.x, 0.01), "z": snappedf(p.y, 0.01), "r": r, "to": to, "fid": fid, "act": a[1], "say": a[2], "cargo": a[3]}
	if a.size() > 4: s["open"] = a[4]
	return s

# ------------------------------------------------------------------ العرض
## المكاتب والمدارس والمستشفى: بتسأل فيها عن شغل وقت الدوام
static func office(p: Vector2) -> Dictionary:
	for f: Dictionary in WorldData.flats_near(p.x, p.y):
		if not f.get("kind") in OFFICE or WorldData.rect_sd(p.x, p.y, f) > -1.0: continue
		var h: float = WorldClock.hour
		if f["kind"] in ["health", "police", "base"] or (h > 7.0 and h < 15.0): return {"kind": "office", "name": f["name"], "pos": Vector2(f["x"], f["z"]), "id": f["id"], "fkind": f["kind"]}
	return {}

static func has_car(pl: Player) -> bool: return pl.fleet.any(func(v: Motorbike) -> bool: return v is Car)

## شغلة واحدة لكل مكان، وبتتغيّر كل 6 ساعات وبعد كل شغلة
func offer(st: Dictionary) -> Dictionary:
	if active() or not life.job().is_empty() or not st.has("pos"): return {}
	var p: Vector2 = st["pos"]
	var key := "%d %d %d %d" % [int(WorldClock.calm() / 6.0), int(life.d()["errands"]), roundi(p.x / 40.0), roundi(p.y / 40.0)]
	if key == _key: return _offer
	_key = key; _offer = {}
	var rng := RandomNumberGenerator.new(); rng.seed = hash(key)
	var ids: Array = DEFS.keys()
	for t in 14:
		var id: String = ids[rng.randi() % ids.size()]
		var df: Dictionary = DEFS[id]
		if not st.get("fkind", st["kind"]) in df["from"] or (df.has("car") and not has_car(life.main.player)): continue
		if df.has("hours") and (WorldClock.hour < df["hours"][0] or WorldClock.hour > df["hours"][1]): continue
		_offer = _make(id, st, rng)
		if not _offer.is_empty(): break
	return _offer

func _make(id: String, st: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var df: Dictionary = DEFS[id]
	var at: Vector2 = st["pos"]
	var steps := []
	var used := []
	var m := 0.0
	for a: Array in df["steps"]:
		var e := _place(a[0], st, at, used, rng)
		if e.is_empty(): return {}
		used.append(e[3])
		m += RoadGraph.length(RoadGraph.shared().path(WorldData, at, e[0]))
		at = e[0]
		steps.append(_step(a, e[0], e[1], e[2], e[3]))
	if m < 500.0 or m > 26000.0: return {}
	var hours := snappedf(m / (6.0 if df.has("car") else 5.0) / HOUR_S + 1.0, 0.5) if df.has("fast") else 0.0
	return {"id": id, "i": 0, "by": hours, "pay": roundi((BASE + PER_KM * m / 1000.0) * (CAR_MORE if df.has("car") else 1.0) / 5.0) * 5, "m": m, "steps": steps}

## [المكان، نصف القطر، الاسم، id] أو []
func _place(what: String, st: Dictionary, at: Vector2, used: Array, rng: RandomNumberGenerator) -> Array:
	if what == "from": return [st["pos"], 34.0, st["name"], st.get("id", "")]
	if what == "market": return [Vector2(WorldData.market["x"], WorldData.market["z"]), 40.0, WorldData.market["name"], "market"]
	var list := []
	match what:
		"village":
			for i in WorldData.villages.size(): list.append([Vector2(WorldData.villages[i]["x"], WorldData.villages[i]["z"]), 34.0, WorldData.villages[i]["name"], "village_%d" % i])
		"camp":
			for i in WorldData.camps.size(): if not WorldData.camps[i].get("home", false): list.append([Vector2(WorldData.camps[i]["x"], WorldData.camps[i]["z"]), 34.0, WorldData.camps[i]["name"], "camp_%d" % i])
		"hafir":
			for h: Dictionary in WorldData.hafirs: list.append([Vector2(h["x"], h["z"]), float(h["r"]) + 16.0, h["name"], h["id"]])
		"school":
			for f: Dictionary in WorldData.facilities: if f["kind"] == "school": list.append([Vector2(f["x"], f["z"]), 30.0, f["name"], f["id"]])
		_:
			for f: Dictionary in WorldData.facilities: if f["id"] == what: return [Vector2(f["x"], f["z"]), 30.0, f["name"], f["id"]]
	list = list.filter(func(e: Array) -> bool: return not e[3] in used and (e[0] as Vector2).distance_to(at) > 120.0)
	list.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).distance_to(at) < (b[0] as Vector2).distance_to(at))
	return [] if list.is_empty() else list[rng.randi() % mini(list.size(), 1 if what in ["hafir", "school"] else (2 if what == "camp" else 4))]

func about(o: Dictionary) -> String:
	var t: Array = o["steps"].map(func(s: Dictionary) -> String: return s["to"])
	return "%s: %s" % [DEFS[o["id"]]["name"], " ← ".join(t)]

func accept(o: Dictionary) -> void:
	if active() or o.is_empty(): return
	var e := o.duplicate(true)
	e.erase("m")
	if float(e["by"]) > 0.0: e["by"] = snappedf(WorldClock.calm() + float(e["by"]), 0.01)
	life.d()["errand"] = e
	_key = ""
	guide_me()
	life.main.hud._say("%s. أول حاجة: %s" % [DEFS[e["id"]]["name"], step()["to"]] + (". محتاج عربية" if DEFS[e["id"]].has("car") else ""), "", "sack")
	life.changed.emit()

## الركاب ركبو: من فاضل غير التنزيل
func start_fare(st: Dictionary, o: Dictionary, on: String) -> void:
	if active() or not life.job().is_empty(): return
	var p: Vector2 = o["pos"]
	life.d()["errand"] = {"id": "fare", "i": 1, "by": 0.0, "pay": int(o["pay"]), "n": int(o["n"]), "on": on, "steps": [
		_step(FARE["steps"][0], st["pos"], 30.0, str(st["name"]), str(st["id"])), _step(FARE["steps"][1], p, float(o["r"]), o["to"], o["id"])]}
	life.d()["errand"]["steps"][0]["cargo"] = "ركاب %d" % int(o["n"])
	_key = ""
	guide_me()
	Haptic.done()
	life.main.hud._say("%s إلى %s. الأجرة %s جنيه" % [Fares.who(o["n"]), o["to"], UiKit.num(o["pay"])], "", "car")
	life.gear.tick()
	life.changed.emit()

## المانجو اتشحنت أو اللوري اتسلّم: من فاضل غير التوصيل. from و to = [مكان، نصف القطر، الاسم، id]
func start(id: String, from: Array, to: Array, more: Dictionary) -> void:
	if active() or not life.job().is_empty(): return
	var a: Array = def(id)["steps"]
	var e := {"id": id, "i": 1, "by": 0.0, "steps": [_step(a[0], from[0], from[1], from[2], from[3]), _step(a[1], to[0], to[1], to[2], to[3])]}
	e.merge(more)
	if id == "crew": e["steps"][0]["cargo"] = "عمال %d" % int(e["n"])
	life.d()["errand"] = e
	_key = ""
	guide_me()
	Haptic.done()
	life.gear.tick()
	life.changed.emit()

## الشايلو بيبان في العربية دي؟ الركاب والمانجو في عربيتهم بس
func rides_in(kind: String) -> bool: return not active() or not d().has("on") or d()["on"] == kind

func guide_me() -> void:
	if active(): life.main.hud.guide.set_dest(Vector2(step()["x"], step()["z"]), step()["to"])

# ------------------------------------------------------------------ الخطوات
func there() -> bool:
	if not active(): return false
	var s := step()
	var p := life._here()
	for f: Dictionary in WorldData.flats_near(p.x, p.y): if f.get("id") == s["fid"]: return WorldData.rect_sd(p.x, p.y, f) < 12.0
	if s["fid"] == "market" and d().has("on"): return WorldData.rect_sd(p.x, p.y, WorldData.market) < 16.0
	return p.distance_to(Vector2(s["x"], s["z"])) < float(s["r"])

## "" = ممكن. غير كده السبب
func block() -> String:
	var s := step()
	var pl: Player = life.main.player
	if def(d()["id"]).has("car") and not (pl.on_moto and pl.veh is Car): return "تعال بالعربية"
	if d().has("on") and pl.veh.kind != d()["on"]: return "%s في %s" % ["الركاب" if is_fare() else ("العمال" if d()["id"] == "crew" else "المانجو"), Car.SPECS[d()["on"]]["name"]]
	if s.has("open") and (WorldClock.hour < s["open"][0] or WorldClock.hour > s["open"][1]): return "قافل هسه. بيفتح %s" % WorldClock.text_at(s["open"][0])
	return ""

func label() -> String: return str(step()["act"]) if block() == "" else block()

func act() -> void:
	if not there(): return
	var why := block()
	var hud: Hud = life.main.hud
	if why != "": hud._say(why, "warn"); return
	var e := d()
	var s := step()
	Haptic.done()
	if e["i"] < e["steps"].size() - 1:
		e["i"] += 1
		guide_me()
		hud._say("%s. %s" % [s["say"], step()["to"]], "", "sack")
	else:
		var was_late := late()
		var fare := is_fare()
		var pay := roundi(int(e["pay"]) * (0.5 if was_late else 1.0) / 5.0) * 5
		_end()
		life.d()["errands"] += 1
		life.add(pay, def(e["id"])["name"])
		if fare: life.fares.drop(e["n"])
		elif e["id"] == "mango": life.groves.run.sold(e, pay)
		elif e["id"] == "lorry": life.groves.run.arrived()
		elif e["id"] == "stock": life.stores.put(s["fid"], e["n"])
		if e["id"] == "crew":
			life.fares.drop(mini(e["n"], 4))
			hud._say(s["say"] if life.groves.trade.landed(e) else "الموسم خلص. العمال رجعو وأخدت قروشك", "good")
		elif e["id"] == "stock": hud._say("%s: %s. %s" % [s["say"], Groves.cartons(e["n"]), Stores.life_text(s["fid"]) if Stores.owned(s["fid"]) else ""], "good")
		else: hud._say("%s. استلمت %s جنيه%s" % [s["say"], UiKit.num(pay), "، نص الأجر عشان اتأخرت" if was_late else ""], "good")
	life.gear.tick()
	life.changed.emit()

func cancel() -> void:
	var e := d()
	_end()
	if e.get("id") in ["mango", "stock"]: life.groves.run.give_back(e)
	elif e.get("id") == "lorry": life.groves.run._drop()
	elif e.get("id") == "crew": life.groves.trade.send_back(e)
	life.gear.tick(); life.changed.emit()

func _end() -> void:
	var g: NavGuide = life.main.hud.guide
	if g.has_dest and g.dest.distance_to(Vector2(step()["x"], step()["z"])) < 1.0: g.clear()
	life.d()["errand"] = {}
	_key = ""

## باقي كم، للشاشة
func time_text() -> String:
	if not active() or float(d()["by"]) <= 0.0: return ""
	if late(): return "اتأخرت: نص الأجر"
	if WorldClock.lag > 0.0: return "باقي ليك %s" % HerdBook.count(maxi(1, ceili((float(d()["by"]) - WorldClock.calm()) / 24.0 * maxf(WorldClock.DAY_USUAL, WorldClock.day_len))), "دقيقة", "دقيقتين", "دقايق", "دقيقة")      # سرّع الوقت: الساعة ما بتفيد
	return "قبل الساعة %s" % WorldClock.text_at(float(d()["by"]))
