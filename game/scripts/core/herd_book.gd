class_name HerdBook
extends RefCounted
## دفتر القطيع: كل جمل ليهو رقم ثابت (uid)، ووصف، وسعر. والبيع والشرا في سوق المواشي.
## الحالة في SaveGame.session["life"]["herd"]:
##   calved: {year, ids} النوق الولدت السنة دي • وفي bought: price 0 و mother = مولود عندنا
##   names: رقم ← اسم من اللاعب • born: رقم الحوار ← يوم ميلادو
##   sold: أرقام الإتباعت من إبل البداية • bought: الإتشرت • sale_day: آخر يوم بعنا فيهو • taken: الاتشرى الليلة من المعروض
## الأسعار «حق اللعبة»، ما أسعار حقيقية.

const BASE := 1000.0
const BUILD_K := {"Normal": 1.0, "BigHump": 1.15, "LowHump": 0.88, "Fat": 1.2, "Lean": 0.75, "Bull": 1.35, "Cow": 1.3, "Calf": 0.45}
const AT_MARKET := 0.95                  # بيع والجمل واقف معاك في السوق
const BROKER := 0.85                     # السمسار بيمشي ياخدو من مكانو
const MIN_HERD := 5                      # أقل من كده ما بنبيع
const MAX_HERD := 16                     # عشان سرعة اللعبة
const MAX_MILK := 5                      # حلبات اليوم
const GROW_DAYS := 12.0                  # سنة لعب: الحوار بيبقى كبير وبيتركب
const NAME_MAX := 14
const MAX_BIRTHS := 2                    # في الخريف الواحد
const STOCK := 4                         # المعروض كل يوم
const OPEN := 7.0
const CLOSE := 17.5
const MARKET_ID := "livestock_market"
const HIDE := {"White": ["أبيض", "بيضا"], "Yellow": ["أصفر", "صفرا"], "Sandy": ["رملي", "رملية"], "Red": ["أحمر", "حمرا"],
	"Brown": ["بني", "بنية"], "Grey": ["رمادي", "رمادية"], "Black": ["أسود", "سودا"], "Pied": ["أبقع", "بقعا"]}
const LOOK := {"White": "ece6da", "Yellow": "dcbf86", "Sandy": "c9a277", "Red": "b8602c", "Brown": "4a2b19", "Grey": "a39e97", "Black": "1d1918", "Pied": "d8c8b0"}
const NOTE := {"BigHump": ["سنامو كبير", "سنامها كبير"], "LowHump": ["سنامو واطي", "سنامها واطي"], "Fat": ["مليان", "مليانة"], "Lean": ["ضعيف", "ضعيفة"], "Bull": ["قوي", ""], "Cow": ["", ""]}

var life: Living
var stray := Stray.new(self)             # الجمل الضايع
var _key := ""
var _stock_day := -1
var _stock_t := 0.0

func _init(l: Living) -> void: life = l

func st() -> Dictionary: return life.d()["herd"]
func herd() -> Herd: return life.main.herd

static func fix(v: Variant) -> Dictionary:
	var raw := SaveGame._dict(v)
	var s := raw.duplicate(true)
	var sold := []
	if raw.get("sold") is Array: for e: Variant in raw["sold"]: if SaveGame._is_num(e) and not sold.has(int(e)): sold.append(int(e))
	s["sold"] = sold
	var got := []
	var ids := {}
	if raw.get("bought") is Array:
		for e: Variant in raw["bought"]:
			if not e is Dictionary or not SaveGame._is_num(e.get("id")) or not e.get("hide") in BishariCamel.HIDES or not BishariCamel.BUILDS.has(e.get("build")): continue
			if ids.has(int(e["id"])) or got.size() >= MAX_HERD: continue
			ids[int(e["id"])] = true
			got.append({"id": int(e["id"]), "hide": e["hide"], "build": e["build"], "price": int(clampf(SaveGame._num(e.get("price"), 0.0), 0.0, 1e6))})
			if SaveGame._is_num(e.get("mother")): got[-1]["mother"] = int(e["mother"])
	s["bought"] = got
	s["sale_day"] = int(clampf(SaveGame._num(raw.get("sale_day"), -1.0), -1.0, 1e7))
	var t := SaveGame._dict(raw.get("taken"))
	var l := []
	if t.get("ids") is Array: for e: Variant in t["ids"]: if SaveGame._is_num(e): l.append(int(e))
	s["taken"] = {"day": int(clampf(SaveGame._num(t.get("day"), -1.0), -1.0, 1e7)), "ids": l}
	# في الـ JSON المفاتيح كلام، فبنخلّيها كلام من هنا
	var nm := {}
	var raw_n := SaveGame._dict(raw.get("names"))
	for k: Variant in raw_n: if str(k).is_valid_int() and raw_n[k] is String and clean_name(raw_n[k]) != "": nm[str(k)] = clean_name(raw_n[k])
	s["names"] = nm
	var bd := {}
	var raw_b := SaveGame._dict(raw.get("born"))
	for k: Variant in raw_b: if str(k).is_valid_int() and SaveGame._is_num(raw_b[k]): bd[str(k)] = int(clampf(float(raw_b[k]), -1000.0, 1e7))
	s["born"] = bd
	var cv := SaveGame._dict(raw.get("calved"))
	var ci := []
	if cv.get("ids") is Array: for e: Variant in cv["ids"]: if SaveGame._is_num(e) and not ci.has(int(e)): ci.append(int(e))
	Stray.fix(s, raw)
	var dk := {}
	var raw_d := SaveGame._dict(raw.get("drank"))
	for k: Variant in raw_d: if str(k).is_valid_int() and SaveGame._is_num(raw_d[k]): dk[str(k)] = clampf(float(raw_d[k]), 0.0, 1e9)
	s["drank"] = dk
	s["calved"] = {"year": int(clampf(SaveGame._num(cv.get("year"), -1.0), -1.0, 1e6)), "ids": ci}
	return s

static func clean_name(t: String) -> String:
	var out := ""
	for ch in t: if ch.unicode_at(0) >= 32 and ch.unicode_at(0) != 127: out += ch
	return out.strip_edges().left(NAME_MAX).strip_edges()

# ------------------------------------------------------------------ العالم زي الدفتر
## لازم تتنادى بعد أي رجوع من حفظة وقبل ما نختّ الإبل في أماكنها
func sync() -> void:
	var s := st()
	_key = _sig()
	herd().set_player_camels(s["sold"], s["bought"])
	for e: Dictionary in s["bought"]: if e.has("mother") and find(e["id"]): find(e["id"]).mother = find(e["mother"])
	_ages(false)

func _sig() -> String: return str(st()["sold"]) + "|" + str(st()["bought"].map(func(e: Dictionary) -> int: return e["id"]))

## 4 مرات في الثانية من Living
func tick() -> void:
	if _key != _sig(): sync()
	_ages(true)
	_births()
	stray.tick()
	if herd().drive and life.main.player.ride == null and not life.main.player.on_moto and herd().home_pen().distance_to(life._here()) < 48.0:
		herd().end_drive()
		life.main.hud._say("إبلك رجعت المراح", "", "camel")
	_watered()
	_calls()
	_market(0.25)

static func market() -> Dictionary:
	for f: Dictionary in WorldData.facilities: if f["id"] == MARKET_ID: return f
	return {}

## إبل المعروض: بتظهر واحد واحد لما تقرّب من السوق، وبتتبدّل كل يوم (وانت بعيد)
func _market(dt: float) -> void:
	var f := market()
	if f.is_empty() or not BishariCamel.available(): return
	var here := herd().stock()
	var d := Vector2(f["x"], f["z"]).distance_to(life._here())
	var day := Living.today()
	if d > 320.0:
		if not here.is_empty(): herd().drop(here[0])
		_stock_day = -1
		return
	if d > 240.0: return
	if _stock_day != day and not here.is_empty() and d > 90.0: herd().drop(here[0]); return
	if here.is_empty(): _stock_day = day
	if _stock_day != day: return
	_stock_t -= dt
	if _stock_t > 0.0: return
	for o: Dictionary in offers():
		if here.any(func(c: Camel) -> bool: return c.uid == o["id"]): continue
		_stock_t = 0.5
		var pen := WorldData.livestock_pens()[int(o["i"]) % 2]
		var a := int(o["i"]) * 2.1 + 0.6
		var c := herd().make(o["id"], o["hide"], o["build"], "market", Vector3(pen.x + cos(a) * pen.z * 0.5, 0, pen.y + sin(a) * pen.z * 0.5))
		if o["build"] == "Calf": c.set_build("Calf", o["k"])
		c.home = Vector3(pen.x, 0, pen.y); c.range_r = pen.z * 0.55; c.rideable = false; c.num = int(o["i"])
		return

# ------------------------------------------------------------------ العمر: الحوار بيكبر
func _base(uid: int) -> String:
	for e: Dictionary in st()["bought"]: if e["id"] == uid: return e["build"]
	return herd().first_build(uid)

## عمر الحوار بالأيام أول ما نشوفو
static func calf_days(uid: int) -> int: return 1 + int(LifeClock.h01(uid, 12) * 4.0)

## حيبقى شنو لما يكبر
static func adult_build(uid: int) -> String:
	var l := ["Normal", "BigHump", "LowHump", "Fat", "Cow"] if female(uid, "Calf") else ["Normal", "BigHump", "Fat", "Bull"]
	return l[int(LifeClock.h01(uid, 11) * l.size())]

func _ages(tell: bool) -> void:
	var born: Dictionary = st()["born"]
	for c: Camel in mine():
		if not c is BishariCamel or _base(c.uid) != "Calf": continue
		var id := str(c.uid)
		if not born.has(id): born[id] = Living.today() - calf_days(c.uid)
		var k := clampf((Living.today() - int(born[id])) / GROW_DAYS, 0.0, 1.0)
		var b := c as BishariCamel
		if k < 1.0:
			if not c.ridden: b.set_build("Calf", k)
		elif b.build_name == "Calf":
			b.set_build(adult_build(c.uid))
			var n := name_of(c.uid)
			if tell: life.main.hud._say("%s كبرت وبقت بتتركب" % n if n != "" and female(c.uid, "Calf") else "%s كبر وبقى بيتركب" % (n if n != "" else "حوارك"), "", "camel")

func days_left(c: BishariCamel) -> int: return maxi(1, roundi(GROW_DAYS * (1.0 - c.grown))) if c.build_name == "Calf" else 0

static func count(n: int, one: String, two: String, few: String, many: String) -> String:
	return one if n == 1 else (two if n == 2 else ("%d %s" % [n, few if n <= 10 else many]))

func age_text(c: BishariCamel) -> String:
	var fe := female(c.uid, c.build_name)
	if c.build_name == "Calf": return "بعد %s %s" % [count(days_left(c), "يوم", "يومين", "أيام", "يوم"), "تكبر وتتركب" if fe else "يكبر ويتركب"]
	var y := 4 + int(LifeClock.h01(c.uid, 13) * 9.0) + Living.today() / WorldClock.YEAR_DAYS
	if st()["born"].has(str(c.uid)): y = 4 + int((Living.today() - int(st()["born"][str(c.uid)]) - GROW_DAYS) / WorldClock.YEAR_DAYS)
	return "%s %s" % ["عمرها" if fe else "عمرو", count(y, "سنة", "سنتين", "سنين", "سنة")]

# ------------------------------------------------------------------ الولادة: في الخريف (صاحب اللعبة أكّد الموسم 2026-12-26)
static func year() -> int: return Living.today() / WorldClock.YEAR_DAYS

## النوق البتلد في سنة y: كل ناقة سنة وسنة، وأكترهم MAX_BIRTHS. بالترتيب
func expecting(y: int) -> Array[Camel]:
	var cv: Dictionary = st()["calved"]
	var done: Array = cv["ids"] if cv["year"] == y else []
	var out: Array[Camel] = []
	for c: Camel in mine():
		if not c is BishariCamel or c.build_name == "Calf" or not female(c.uid, c.build_name) or done.has(c.uid): continue
		if (int(LifeClock.h01(c.uid, 21) * 2.0) + y) % 2 != 0: continue
		if c.uid >= Herd.STOCK_ID and Living.today() - (c.uid - Herd.STOCK_ID) / 10 < 2: continue              # اتشرت هسه
		if st()["born"].has(str(c.uid)) and Living.today() - int(st()["born"][str(c.uid)]) < 2 * WorldClock.YEAR_DAYS: continue      # لسه صغيرة
		out.append(c)
	out.sort_custom(func(a: Camel, b: Camel) -> bool: return LifeClock.h01(a.uid, 22 + y) < LifeClock.h01(b.uid, 22 + y))
	return out.slice(0, maxi(0, MAX_BIRTHS - done.size()))

## ساعة الولادة: يوم من أيام الخريف التلاتة الأخيرة (والرحلة الجديدة بتبدا يوم 1، فأول ولادة من يوم 2)
static func due(uid: int, y: int) -> float:
	var from := 2 if y == 0 else 1
	return (y * WorldClock.YEAR_DAYS + from) * 24.0 + 5.0 + LifeClock.h01(uid, 23 + y) * ((WorldClock.SEASON_DAYS - from) * 24.0 - 6.0)

func calved(uid: int) -> bool: return st()["calved"]["year"] == year() and st()["calved"]["ids"].has(uid)

func pregnant(c: Camel) -> bool:
	var d := Living.today() % WorldClock.YEAR_DAYS
	if d >= 2 * WorldClock.SEASON_DAYS: return expecting(year() + 1).has(c)
	return d < WorldClock.SEASON_DAYS and expecting(year()).has(c)

func _births() -> void:
	if Living.today() % WorldClock.YEAR_DAYS >= WorldClock.SEASON_DAYS or mine().size() >= MAX_HERD: return
	for m in expecting(year()): if WorldClock.t >= due(m.uid, year()): _birth(m); return

func _birth(m: BishariCamel) -> void:
	var s := st()
	var id := Herd.STOCK_ID + Living.today() * 10 + 5          # المعروض بياخد 0 لـ 3
	while s["bought"].any(func(e: Dictionary) -> bool: return e["id"] == id): id += 1
	if s["calved"]["year"] != year(): s["calved"] = {"year": year(), "ids": []}
	s["calved"]["ids"].append(m.uid)
	var hide: String = m.hide_name if LifeClock.h01(id, 24) < 0.6 else BishariCamel.HIDES[int(LifeClock.h01(id, 25) * BishariCamel.HIDES.size())]
	s["bought"].append({"id": id, "hide": hide, "build": "Calf", "price": 0, "mother": m.uid})
	s["born"][str(id)] = Living.today()
	sync()
	var c := find(id)
	c.home = m.home; c.range_r = m.range_r
	var q := herd()._clear(herd()._beside(m), 0.7)
	c.position = Vector3(q.x, m.position.y, q.y)
	c.placed = false
	life.main.hud._say("%s ولدت %s" % [called(m), looks(c)], "good", "camel")
	life.changed.emit()

## «ود غزالة» أو «بت غزالة»
func child_of(c: Camel) -> String:
	if c.mother == null or not is_instance_valid(c.mother) or c.mother.owner_id != "player": return ""
	return ("بت " if female(c.uid, c.build_name) else "ود ") + called(c.mother)

# ------------------------------------------------------------------ النداء بالاسم
var near_call: Camel = null              # أقرب جمل ليهو اسم وبيسمعك هسه (زرار الركوب بيعرضو)

func _away(c: Camel) -> float: return Vector2(c.position.x, c.position.z).distance_to(life._here())

## "" = ممكن
func call_block(c: Camel) -> String:
	if name_of(c.uid) == "": return "سمّي%s أول، عشان %s" % [("ها" if female(c.uid, c.build_name) else "هو"), "تعرف اسمها" if female(c.uid, c.build_name) else "يعرف اسمو"]
	if life.main.player.ride or life.main.player.on_moto: return "انزل أول"
	if herd().water and herd().water.has(c): return "بتشرب هسه" if female(c.uid, c.build_name) else "بيشرب هسه"
	if herd().busy(c): return "في الدرب عليك"
	if stray.is_lost(c) and _away(c) > CamelCall.HEAR: return "ضايعة. قص أثرها أول" if female(c.uid, c.build_name) else "ضايع. قص أثرو أول"
	if _away(c) > CamelCall.HEAR: return "بعيد منك. بيسمعك لو قرّبت لـ %d متر" % int(CamelCall.HEAR)
	if _away(c) < 8.0: return "واقف جنبك"
	return ""

## الممكن تناديهم هسه، الأقرب أول
func callable_now() -> Array[Camel]:
	var out: Array[Camel] = []
	for c in mine(): if call_block(c) == "": out.append(c)
	out.sort_custom(func(a: Camel, b: Camel) -> bool: return _away(a) < _away(b))
	return out

func call_label() -> String:
	if near_call == null or not is_instance_valid(near_call): return ""
	var n := name_of(near_call.uid)
	return "" if n == "" else ("نادي " + n if n.length() < 9 else "نادي جملك")

func call_camel(c: Camel) -> String:
	var why := call_block(c)
	if why != "": return why
	herd().call_camel(c)
	near_call = null
	life.main.hud.coach.did("call")
	life.whistle()
	life.main.hud._say("%s %s" % [name_of(c.uid), "سمعتك وجاية عليك" if female(c.uid, c.build_name) else "سمعك وجاي عليك"], "", "camel")
	return ""

func _calls() -> void:
	var list := callable_now()
	near_call = null if list.is_empty() else list[0]
	for e: Array in herd().ended:
		if not is_instance_valid(e[0]) or e[0].owner_id != "player" or e[1] == "here": continue       # الوصل بنشوفو بعيونا
		var n := name_of(e[0].uid)
		life.main.hud._say(("%s ما لقى درب لحدّك، وواقف قريب" if e[1] == "near" else "%s وقف في الدرب. قرّب ونادي تاني") % n, "warn", "camel")
	herd().ended.clear()

# ------------------------------------------------------------------ سوق القطيع: البيعرفو أساميهم، ومعاهم حيرانهم
func can_drive() -> Array[Camel]:
	var out: Array[Camel] = []
	for c in mine(): if name_of(c.uid) != "" and not c.ridden and _away(c) < 70.0 and not stray.is_lost(c): out.append(c)
	out.sort_custom(func(a: Camel, b: Camel) -> bool: return _away(a) < _away(b))
	out = out.slice(0, HerdDrive.MAX)
	var guest := life.search.camel() if life.search.found() else null                    # جمل الجيران
	if guest and not guest.ridden and _away(guest) < 70.0: out.push_front(guest)
	for c in mine(): if out.size() < HerdDrive.MAX + 2 and not out.has(c) and out.has(c.mother) and herd()._nurses(c): out.append(c)
	return out

func start_drive() -> void:
	var list := can_drive()
	if list.is_empty(): return
	herd().start_drive(list, life._here())
	life.whistle()
	life.main.hud._say("%s ماشي وراك" % called(list[0]) if list.size() == 1 else "%d من إبلك ماشين وراك" % list.size(), "", "camel")

func stop_drive() -> void:
	if herd().drive == null: return
	herd().end_drive()
	life.main.hud._say("إبلك واقفة هنا", "", "camel")

# ------------------------------------------------------------------ السقي: بيشربو من الحفير، والناقة الشاربة لبنها ضعف
const WET_HOURS := 30.0                  # بعدها بتعطش تاني
var _pool := {}
var _pool_n := 0

func fresh(uid: int) -> bool: return WorldClock.calm() - float(st()["drank"].get(str(uid), -1000.0)) < WET_HOURS

## الحفير القريب مني وفيهو موية: {o, r} أو {}
func pool() -> Dictionary:
	var me := life._here()
	for h: Dictionary in WorldData.hafirs:
		var o := Vector2(h["x"], h["z"])
		if o.distance_to(me) > float(h["r"]) + 40.0: continue
		var r := WorldBuilder.shore(h)
		return {"o": o, "r": r} if r > 2.0 and o.distance_to(me) < r + 30.0 else {}
	return {}

func can_water() -> Array[Camel]:
	var out: Array[Camel] = []
	var p := pool()
	if p.is_empty() or herd().water: return out
	for c in mine():
		if c.ridden or fresh(c.uid) or stray.is_lost(c) or herd().calls.has(c) or herd()._nurses(c): continue
		if Vector2(c.position.x, c.position.z).distance_to(p["o"]) < float(p["r"]) + 45.0 and _away(c) < 70.0: out.append(c)
	return out.slice(0, 8)

func water() -> void:
	var list := can_water()
	var p := pool()
	if list.is_empty(): return
	_pool_n = 0
	herd().start_water(list, p["o"], p["r"])
	life.main.hud._say("%s ماشي يشرب" % called(list[0]) if list.size() == 1 else "إبلك نازلة تشرب", "", "drop")

func _watered() -> void:
	for c in herd().drank:
		if not is_instance_valid(c) or c.owner_id != "player": continue
		st()["drank"][str(c.uid)] = snappedf(WorldClock.calm(), 0.01)
		_pool_n += 1
		for k in mine(): if k.mother == c and k.build_name == "Calf" and _away(k) < 120.0: st()["drank"][str(k.uid)] = snappedf(WorldClock.calm(), 0.01)
	herd().drank.clear()
	if _pool_n > 0 and herd().water == null:
		life.main.hud._say("%s من إبلك. الناقة الشاربة لبنها أكتر" % ("شرب واحد" if _pool_n == 1 else "شربو %d" % _pool_n), "", "drop")
		_pool_n = 0

# ------------------------------------------------------------------ الاسم
const SUGGEST := [["برق", "الهميم", "صقر", "سابق", "فارس", "ود الريح"], ["غزالة", "نجمة", "ريشة", "وضحى", "عزيزة", "بت الريح"]]
func name_of(uid: int) -> String: return st()["names"].get(str(uid), "")

func set_name_of(uid: int, t: String) -> void:
	var n := clean_name(t)
	if n == "": st()["names"].erase(str(uid))
	else:
		st()["names"][str(uid)] = n
		life.main.hud.coach.did("name")
	life.changed.emit()

## الاسم لو عندو، وإلا الوصف
func called(c: BishariCamel) -> String:
	var n := name_of(c.uid)
	return n if n != "" else looks(c)

func looks(c: BishariCamel) -> String: return title(c.uid, c.hide_name, c.build_name, c.grown)

## كلام زرار الركوب
func ride_label(c: Camel) -> String:
	var n := name_of(c.uid) if c.owner_id == "player" else ""
	return "اركب الجمل" if n == "" else ("اركب " + n if n.length() < 9 else n)

# ------------------------------------------------------------------ الوصف والسعر
static func female(uid: int, build: String) -> bool:
	return build == "Cow" or (build != "Bull" and LifeClock.h01(uid, 9) < 0.5)

static func title(uid: int, hide: String, build: String, k := 0.0) -> String:
	var fe := female(uid, build)
	var kind := ("مفرود" if k >= 0.5 else "حوار") if build == "Calf" else ("فحل" if build == "Bull" else ("ناقة" if fe else "جمل"))
	return "%s %s" % [kind, HIDE[hide][1 if fe and build != "Calf" else 0]]

## السوق غالي ولا رخيص الليلة
static func day_k(day: int) -> float: return 0.87 + 0.26 * LifeClock.h01(day, 77)
static func day_text(day: int) -> String:
	var k := day_k(day)
	return "السوق الليلة غالي" if k > 1.05 else ("السوق الليلة رخيص" if k < 0.95 else "السوق الليلة عادي")

## k: الحوار كبر قدر شنو (سعرو بيزيد مع الأيام)
static func value(uid: int, build: String, day: int, k := 0.0) -> float:
	var b: float = BUILD_K[build] if build != "Calf" else lerpf(BUILD_K["Calf"], float(BUILD_K[adult_build(uid)]) * 0.85, k)
	return BASE * b * (0.94 + 0.12 * LifeClock.h01(uid, 5)) * day_k(day)

static func _round(v: float) -> int: return roundi(v / 10.0) * 10

func note(c: BishariCamel) -> String:
	var a: Array = NOTE.get(c.build_name, ["", ""])
	var t: String = a[1 if female(c.uid, c.build_name) else 0]
	if gives_milk(c): t += ("، " if t != "" else "") + ("فيها لبن كتير" if fresh(c.uid) else "فيها لبن")
	if fresh(c.uid): t += ("، " if t != "" else "") + ("شربت" if female(c.uid, c.build_name) else "شرب")
	if pregnant(c): t += ("، " if t != "" else "") + "عشرا بتلد في الخريف"
	if c.build_name == "Calf": t = "لسه صغير، ما بيتركب"
	return t

func mine() -> Array[Camel]: return SaveGame._owned(herd(), "player")

## أول 3 نوق من إبل أهلك، وأي ناقة لبن اشتريتها
func gives_milk(c: Camel) -> bool:
	if not c is BishariCamel or c.build_name == "Calf": return false
	if calved(c.uid): return true                                  # ولدت السنة دي
	if c.uid >= Herd.STOCK_ID or st()["born"].has(str(c.uid)): return c.build_name == "Cow"
	return herd().first_milkers().has(c.uid)

# ------------------------------------------------------------------ الشرا
func market_open() -> bool: return WorldClock.hour >= OPEN and WorldClock.hour <= CLOSE

## المعروض الليلة: [{i, id, hide, build, price}]
func offers() -> Array:
	var day := Living.today()
	var taken: Array = st()["taken"]["ids"] if st()["taken"]["day"] == day else []
	var out := []
	var builds: Array = BishariCamel.BUILDS.keys()
	for i in STOCK:
		var id := Herd.STOCK_ID + day * 10 + i
		var build: String = "Calf" if i == 3 else builds[int(LifeClock.h01(id, 1) * 7.0)]          # الحوار آخر واحد في BUILDS
		if i == 0 and day % 2 == 0: build = "Cow"
		var hide: String = BishariCamel.HIDES[int(LifeClock.h01(id, 2) * BishariCamel.HIDES.size())]
		if taken.has(id): continue
		var k := calf_days(id) / GROW_DAYS if build == "Calf" else 0.0
		out.append({"i": i, "id": id, "hide": hide, "build": build, "k": k, "price": _round(value(id, build, day, k) * (0.97 + 0.18 * LifeClock.h01(id, 3)))})
	return out

func buy_block(o: Dictionary) -> String:
	if not market_open(): return "سوق المواشي بيفتح من 7 الصباح لحدي 5 ونص"
	if mine().size() >= MAX_HERD: return "مراحك مليان، %d راس كفاية" % MAX_HERD
	if life.money() < o["price"]: return "ناقصك %d جنيه" % (o["price"] - life.money())
	return ""

func buy(o: Dictionary) -> String:
	var why := buy_block(o)
	if why != "": return why
	if not offers().any(func(e: Dictionary) -> bool: return e["id"] == o["id"]): return "اتباع خلاص"
	life.add(-int(o["price"]), "شرا " + title(o["id"], o["hide"], o["build"]))
	var s := st()
	s["bought"].append({"id": o["id"], "hide": o["hide"], "build": o["build"], "price": o["price"]})
	if s["taken"]["day"] != Living.today(): s["taken"] = {"day": Living.today(), "ids": []}
	s["taken"]["ids"].append(o["id"])
	for c in herd().stock(): if c.uid == o["id"]: herd().drop(c)
	sync()
	var c := find(o["id"])                         # بيجيبوهو ليك
	if c:
		var q: Vector2 = life.main.player._free_near(life._here(), 1.2, 2.6)
		c.position = Vector3(q.x, WorldData.get_height(q.x, q.y), q.y)
		c.home = c.position; c.range_r = 1.5; c.wait = 40.0; c.target = null; c.placed = true
	life.changed.emit()
	return ""

func find(uid: int) -> Camel:
	for c in mine(): if c.uid == uid: return c
	return null

# ------------------------------------------------------------------ البيع
func beside(c: Camel) -> bool:
	var f := market()
	return not f.is_empty() and WorldData.rect_sd(c.position.x, c.position.z, f) < 40.0

func sale_price(c: BishariCamel) -> int:
	return market_price(c) if beside(c) else _round(_worth(c) * BROKER)

func _worth(c: BishariCamel) -> float: return value(c.uid, c.build_name, Living.today(), c.grown)
func market_price(c: BishariCamel) -> int: return _round(_worth(c) * AT_MARKET)

func sale_block(c: Camel) -> String:
	if life.here.get("kind") != "cattle": return "البيع في سوق المواشي"
	if stray.is_lost(c): return "ضايعة، ألقاها أول" if female(c.uid, c.build_name) else "ضايع، ألقاهو أول"
	if not market_open(): return "سوق المواشي بيفتح من 7 الصباح لحدي 5 ونص"
	if c.ridden: return "انزل منو أول"
	if st()["sale_day"] == Living.today(): return "بعت واحد الليلة، تعال بكرة"
	var big := mine().filter(func(m: Camel) -> bool: return m.rideable).size()
	if mine().size() <= MIN_HERD or (c.rideable and big <= 2): return "أهلك محتاجين الفضل، ما تبيع أقل من %d" % MIN_HERD
	return ""

func sell(c: BishariCamel) -> String:
	var why := sale_block(c)
	if why != "": return why
	var n := sale_price(c)
	var s := st()
	var uid := c.uid
	if uid >= Herd.STOCK_ID: s["bought"] = s["bought"].filter(func(e: Dictionary) -> bool: return e["id"] != uid)
	else: s["sold"].append(uid)
	s["sale_day"] = Living.today()
	life.add(n, "بيع " + called(c))
	s["names"].erase(str(uid)); s["born"].erase(str(uid)); s["drank"].erase(str(uid))
	sync()
	return ""

# ------------------------------------------------------------------ وين هو؟
func at_home(c: Camel) -> bool:
	var p := herd().home_pen()
	return Vector2(c.home.x, c.home.z).distance_to(p) < 45.0

func where(c: Camel) -> String:
	if c.ridden: return "راكبو"
	if stray.is_lost(c): return "ضايعة" if female(c.uid, c.build_name) else "ضايع"
	if herd().drive and herd().drive.has(c): return "ماشي وراك"
	if at_home(c): return "مع أهلك"
	var d := Vector2(c.position.x, c.position.z).distance_to(life._here())
	return "معاك هنا" if d < 60.0 else "بعيد منك %s" % UiKit.dist(d)

## الولد بيسوقو لأهلك
func send_home(c: Camel) -> void:
	if c.ridden or at_home(c): return
	herd().to_home(c)
	life.changed.emit()
