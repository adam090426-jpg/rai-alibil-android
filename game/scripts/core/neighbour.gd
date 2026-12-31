class_name Neighbour
extends RefCounted
## جمل الجيران الضايع: شغل من فريق أو قرية (أو من أهلك عن الجيران). تقص الأثر، تلقى الجمل، وتركبو أو تسوقو لأهلو، وتاخد أجرك.
## الأماكن كلها من world.json. الحالة في life.search ({} = ما في) و life.search_next (أقرب يوم للشغلة الجاية).
## الأثر بيتحسب من (x, z, k) زي core/stray.gd، ونفس الرسم world/foot_tracks.gd

const BASE_PAY := 60.0
const PER_KM := 60.0                   # لكل كيلو أثر، ومعاهو Living.PER_KM لكل كيلو للوصول
const REST := 2                        # أيام بين شغلة والتانية
const STAY := 4                        # بعدها أهلو بيلقوهو براهم
const UID := 10000                     # أرقام إبل الجيران: UID لـ UID+4999
const GUIDE := "أثر الجيران"
const HOME_R := 36.0

var life: Living
var tracks: FootTracks
var _key := ""
var _pts := PackedVector2Array()
var _offer := {}
var _offer_key := ""
var _left: Camel = null                # رجع لأهلو، وواقف لحدي ما نبعد

func _init(l: Living) -> void: life = l

func d() -> Dictionary: return life.d()["search"]
func herd() -> Herd: return life.main.herd
func active() -> bool: return not d().is_empty()
func found() -> bool: return active() and d()["found"]
func camel() -> Camel:
	for c in herd().camels: if c.owner_id == "lost": return c
	return null
func title(s := d()) -> String: return HerdBook.title(s["uid"], s["hide"], s["build"])
func female(s := d()) -> bool: return HerdBook.female(s["uid"], s["build"])

static func fix(s: Dictionary, raw: Dictionary) -> void:
	var r := SaveGame._dict(raw.get("search"))
	var good: bool = r.get("name") is String and r.get("hide") in BishariCamel.HIDES and BishariCamel.BUILDS.has(r.get("build")) and r.get("build") != "Calf"
	for k: String in ["px", "pz", "gx", "gz", "x", "z", "k", "uid", "pay", "day"]: good = good and SaveGame._is_num(r.get(k))
	if good:
		var o := {"name": r["name"], "hide": r["hide"], "build": r["build"], "found": r.get("found") is bool and r["found"]}
		for k: String in ["px", "pz", "gx", "gz", "x", "z"]: o[k] = clampf(float(r[k]), -20000.0, 20000.0)
		o["cx"] = clampf(SaveGame._num(r.get("cx"), o["x"]), -20000.0, 20000.0); o["cz"] = clampf(SaveGame._num(r.get("cz"), o["z"]), -20000.0, 20000.0)
		o["k"] = int(clampf(float(r["k"]), 0.0, 1e6)); o["uid"] = UID + posmod(int(clampf(float(r["uid"]), 0.0, 1e6)), 5000)
		o["pay"] = int(clampf(float(r["pay"]), 0.0, 400.0)); o["day"] = int(clampf(float(r["day"]), 0.0, 1e7))
		o["seen"] = int(clampf(SaveGame._num(r.get("seen"), 0.0), 0.0, 5000.0))
		s["search"] = o
	else: s["search"] = {}
	s["search_next"] = int(clampf(SaveGame._num(raw.get("search_next"), 0.0), 0.0, 1e7))

# ------------------------------------------------------------------ العرض
## كل الفرقان والقرى غير أهلك: {name, pos, r, pen}
static func places() -> Array:
	var out := []
	for c: Dictionary in WorldData.camps:
		if not c.get("home", false): out.append({"name": c["name"], "pos": Vector2(c["x"], c["z"]), "r": 24.0, "pen": Vector2(c["pen"]["x"], c["pen"]["z"]) if c.has("pen") else Vector2.INF})
	for v: Dictionary in WorldData.villages: out.append({"name": v["name"], "pos": Vector2(v["x"], v["z"]), "r": float(v["r"]), "pen": Vector2.INF})
	return out

## {} = ما في. من أهلك: أقرب جيران. من فريق أو قرية: جملهم هم
func offer(st: Dictionary) -> Dictionary:
	var day := Living.today()
	if active() or day < int(life.d()["search_next"]) or not st.get("kind") in ["home", "camp"]: return {}
	var key := "%s %d %d" % [st["name"], day, int(life.d()["search_next"])]
	if key == _offer_key: return _offer
	_offer_key = key; _offer = {}
	var from: Vector2 = st["pos"]
	var list := places().filter(func(p: Dictionary) -> bool: return st["kind"] == "home" or p["pos"].distance_to(from) < 5.0)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["pos"].distance_to(from) < b["pos"].distance_to(from))
	if st["kind"] == "home": list = list.slice(0, 3)
	if list.is_empty(): return {}
	for i in 12:
		var p: Dictionary = list[(day + i / 6) % list.size()]
		var k := absi(hash("%s %d %d" % [p["name"], day, i])) % 100000
		var line := _line(p, k)
		if line.is_empty(): continue
		var builds: Array = BishariCamel.BUILDS.keys().filter(func(b: String) -> bool: return b != "Calf")
		var m: float = line[0].distance_to(line[1])
		var pay := roundi((BASE_PAY + PER_KM * m / 1000.0 + Living.PER_KM * p["pos"].distance_to(from) / 1000.0) / 5.0) * 5
		_offer = {"name": p["name"], "px": p["pos"].x, "pz": p["pos"].y, "gx": line[0].x, "gz": line[0].y, "x": snappedf(line[1].x, 0.01), "z": snappedf(line[1].y, 0.01),
			"k": k, "uid": UID + k % 5000, "hide": BishariCamel.HIDES[int(LifeClock.h01(k, 46) * BishariCamel.HIDES.size())], "build": builds[int(LifeClock.h01(k, 47) * builds.size())],
			"pay": pay, "day": day, "seen": 0, "found": false}
		_offer["cx"] = _offer["x"]; _offer["cz"] = _offer["z"]
		break
	return _offer

## [أول الأثر، آخرو] أو []
func _line(p: Dictionary, k: int) -> Array:
	var pen: Vector2 = p["pen"]
	var a := LifeClock.h01(k, 44) * TAU
	var g: Vector2 = p["pos"] + Vector2.from_angle(a) * (float(p["r"]) + 9.0)
	while WorldData.village_at(g.x, g.y) != null and WorldData.plot_at(g.x, g.y).z < 12.0: g += Vector2.from_angle(a) * 9.0      # أول الأثر برّه البيوت
	if pen != Vector2.INF:
		a = PI + lerpf(-1.7, 1.7, LifeClock.h01(k, 44))
		g = pen + Vector2(-Herd.THORN - 2.4, 0)
	var to := g + Vector2.from_angle(a) * lerpf(330.0, 720.0, LifeClock.h01(k, 45))
	return [g, to] if Stray.good_line(herd(), g, to, k, pen) else []

func accept(o: Dictionary) -> void:
	if active() or o.is_empty(): return
	var s := o.duplicate()
	s["day"] = Living.today()
	life.d()["search"] = s
	_offer_key = ""
	sync()
	guide_me()
	life.main.hud._say("%s %s من %s. ابدا من أول الأثر" % [title(), "ضاعت" if female() else "ضاع", s["name"]], "warn", "camel")
	life.changed.emit()

func guide_me() -> void:
	if not active(): return
	var s := d()
	if s["found"]: life.main.hud.guide.set_dest(Vector2(s["px"], s["pz"]), s["name"], true)
	else:
		var p := trail()
		life.main.hud.guide.set_dest(p[clampi(int(s["seen"]), 0, p.size() - 1)], GUIDE, true)

func trail() -> PackedVector2Array:
	var s := d()
	var k := "%s %s %s" % [s["x"], s["z"], s["k"]]
	if k != _key: _key = k; _pts = Stray.walk_line(Vector2(s["gx"], s["gz"]), Vector2(s["x"], s["z"]), s["k"])
	return _pts

# ------------------------------------------------------------------ الجمل في العالم
## الجمل موجود لو في شغلة، وبس. بتتنادى بعد أي رجوع من حفظة كمان
func sync() -> void:
	var c := camel()
	if c and (not active() or c.uid != d()["uid"]):
		if c.ridden: return
		herd().drop(c); c = null
	if not active() or c or not BishariCamel.available(): return
	var s := d()
	c = herd().make(s["uid"], s["hide"], s["build"], "lost", Vector3(s["cx"], 0, s["cz"]))
	c.home = c.position; c.range_r = 1.5 if s["found"] else 5.0; c.rideable = s["found"]

## 4 مرات في الثانية
func tick() -> void:
	var me := life._here()
	if _left and (not is_instance_valid(_left) or _left.position.distance_to(life.main.player.pos) > 230.0):
		if is_instance_valid(_left): herd().drop(_left)
		_left = null
	sync()
	if not active():
		if tracks: tracks.clear()
		return
	var s := d()
	var c := camel()
	if c == null: return
	var at := Vector2(c.position.x, c.position.z)
	var hud: Hud = life.main.hud
	if s["found"]:
		s["cx"] = snappedf(at.x, 0.01); s["cz"] = snappedf(at.y, 0.01)
		if c.ridden: s["day"] = Living.today()
	elif at.distance_to(me) < Stray.FOUND:
		s["found"] = true; s["day"] = Living.today()
		c.rideable = true
		if tracks: tracks.clear()
		var o := "ها" if female() else "و"
		hud._say("لقيت%s! اركب%s، أو سوق%s لناس %s" % ["ها" if female() else "هو", o, o, s["name"]], "good", "camel")
		guide_me()
		life.changed.emit()
		return
	if Living.today() - int(s["day"]) >= STAY and at.distance_to(me) > Stray.AWAY:
		hud._say("ناس %s لقو %s براهم" % [s["name"], "ناقتهم" if female() else "جملهم"])
		_end()
		return
	if s["found"]: return
	var p := trail()
	if tracks == null:
		tracks = FootTracks.new()
		life.main.add_child(tracks)
	tracks.show_near(p, me)
	for i in range(int(s["seen"]), mini(int(s["seen"]) + 120, p.size()), 4): if p[i].distance_to(me) < 9.0: s["seen"] = i

## الجمل وصل أهلو، وانت معاهو
func ready() -> bool:
	if not found(): return false
	var c := camel()
	if c == null: return false
	var p := Vector2(d()["px"], d()["pz"])
	return Vector2(c.position.x, c.position.z).distance_to(p) < HOME_R + 24.0 and life._here().distance_to(p) < HOME_R + 24.0 and life._here().distance_to(Vector2(c.position.x, c.position.z)) < 30.0

func hand_over() -> void:
	if not ready(): return
	var c := camel()
	var pl: Player = life.main.player
	if pl.ride == c: pl.mount_t = 0.0; pl.toggle_mount()
	var pay: int = d()["pay"]
	Haptic.done()
	life.add(pay, ("أجر ناقة " if female() else "أجر جمل ") + d()["name"])
	life.main.hud._say(("سلّمت الناقة لأهلها. ادّوك %d جنيه" if female() else "سلّمت الجمل لأهلو. ادّوك %d جنيه") % pay, "good")
	_end()

## "" = تم. ما في غرامة
func cancel() -> String:
	var c := camel()
	if c and c.ridden: return "انزل منو أول"
	_end()
	return ""

func _end() -> void:
	var g: NavGuide = life.main.hud.guide
	if g.has_dest and (g.dest_name == GUIDE or g.dest_name == d()["name"]): g.clear()
	var c := camel()
	if c:
		herd().end_call(c)
		if herd().drive: herd().drive.remove(c)
		if herd().water: herd().water.remove(c)
		c.owner_id = "camp"; c.rideable = false
		c.home = c.position; c.range_r = 5.0; c.target = null; c.path.clear()
		if _left and is_instance_valid(_left): herd().drop(_left)
		_left = c
	life.d()["search"] = {}
	life.d()["search_next"] = Living.today() + REST
	_offer_key = ""
	if tracks: tracks.clear()
	life.changed.emit()
