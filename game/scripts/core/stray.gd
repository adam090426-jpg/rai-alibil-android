class_name Stray
extends RefCounted
## جمل يضيع: كل كم يوم واحد من إبل أهلك بيبعد بالليل، وبيخلي أثر من فتحة السور لحدي مكانو. ما في خسارة: لو ما لقيتو بيرجع براهو بعد STAY يوم.
## الحالة في life.herd: stray = {uid, x, z, k, day, seen} أو {} • stray_next = أقرب يوم للمرة الجاية
## الأثر ما بيتحفظ: بيتحسب من (x, z, k) كل مرة زي ما هو. رسمو: world/foot_tracks.gd

const STAY := 3
const FIRST := 4                       # أول يوم ممكن
const EVERY := [5, 9]
const GAP := 0.8                       # بين الأثر والأثر
const FOUND := 14.0
const AWAY := 160.0                    # ما بيختفي ولا بيرجع قدام عيونك

var book: HerdBook
var slept := false
var _spot := []                        # مكان جاهز للمرة الجاية: [نقطة، k]. بنفتّش محاولة واحدة كل مرة عشان ما نرجّ اللعبة
var _key := ""
var _pts := PackedVector2Array()       # الأثر كلو
var tracks: FootTracks

func _init(b: HerdBook) -> void: book = b

func d() -> Dictionary: return book.st()["stray"]
func camel() -> Camel: return book.find(d()["uid"]) if not d().is_empty() else null
func is_lost(c: Camel) -> bool: return not d().is_empty() and d()["uid"] == c.uid

static func fix(s: Dictionary, raw: Dictionary) -> void:
	var r := SaveGame._dict(raw.get("stray"))
	var good := true
	for k: String in ["uid", "x", "z", "k", "day"]: good = good and SaveGame._is_num(r.get(k))
	s["stray"] = {"uid": int(r["uid"]), "x": float(r["x"]), "z": float(r["z"]), "k": int(clampf(float(r["k"]), 0.0, 1e6)), "day": int(clampf(float(r["day"]), 0.0, 1e7)), "seen": int(clampf(SaveGame._num(r.get("seen"), 0.0), 0.0, 5000.0))} if good else {}
	s["stray_next"] = int(clampf(SaveGame._num(raw.get("stray_next"), FIRST), 0.0, 1e7))

## 4 مرات في الثانية
func tick() -> void:
	var me: Vector2 = book.life._here()
	if d().is_empty():
		if tracks: tracks.clear()
		_key = ""
		_maybe(me)
		slept = false
		return
	slept = false
	var c := camel()
	if c == null: _done(); return
	var at := Vector2(c.position.x, c.position.z)
	if c.ridden or at.distance_to(me) < FOUND:
		_done()
		book.life.main.hud._say("لقيت %s! %s" % [book.called(c), "سوقها لأهلك" if HerdBook.female(c.uid, c.build_name) else "سوقو لأهلك"], "good", "camel")
		return
	if Living.today() - int(d()["day"]) >= STAY and at.distance_to(me) > AWAY and book.herd().home_pen().distance_to(me) > 0.0:
		_done()
		book.herd().to_home(c)
		var fe := HerdBook.female(c.uid, c.build_name)
		book.life.main.hud._say("%s %s لأهلك" % [book.called(c), "رجعت براها" if fe else "رجع براهو"], "good", "camel")
		return
	var p := trail()
	if tracks == null:
		tracks = FootTracks.new()
		book.life.main.add_child(tracks)
	tracks.show_near(p, me)
	# آخر أثر وصلتو (للدليل)
	var seen: int = d()["seen"]
	for i in range(seen, mini(seen + 120, p.size()), 4): if p[i].distance_to(me) < 9.0: d()["seen"] = i

func _done() -> void:
	var g: NavGuide = book.life.main.hud.guide
	if g.has_dest and g.dest_name.begins_with("أثر "): g.clear()
	book.st()["stray"] = {}
	book.st()["stray_next"] = Living.today() + EVERY[0] + randi() % (EVERY[1] - EVERY[0] + 1)
	if tracks: tracks.clear()

## الأثر من فتحة السور لحدي الجمل
func trail() -> PackedVector2Array:
	var s := d()
	var k := "%s %s %s" % [s["x"], s["z"], s["k"]]
	if k != _key: _key = k; _pts = walk_line(gate(), Vector2(s["x"], s["z"]), s["k"])
	return _pts

func gate() -> Vector2: return book.herd().home_pen() + Vector2(-Herd.THORN - 2.4, 0)

## خط ملولو من a لـ b، نقطة كل GAP متر
static func walk_line(a: Vector2, b: Vector2, k: int) -> PackedVector2Array:
	var n := maxi(2, int(a.distance_to(b) / 6.0))
	var side := (b - a).normalized().orthogonal()
	var w := minf(a.distance_to(b) * 0.10, 48.0)
	var p1 := LifeClock.h01(k, 41) * TAU
	var p2 := LifeClock.h01(k, 42) * TAU
	var f1 := 1.0 + LifeClock.h01(k, 43)
	var rough := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		rough.append(a.lerp(b, t) + side * sin(t * PI) * w * (sin(t * TAU * f1 + p1) + 0.45 * sin(t * TAU * f1 * 2.7 + p2)))
	return WorldData.densify(rough, GAP)

# ------------------------------------------------------------------ منو ووين
func _maybe(me: Vector2) -> void:
	if _spot.is_empty():
		var k := randi() % 100000
		var to := place(k)
		if to == Vector2.INF: return
		_spot = [to, k]
	if Living.today() < int(book.st()["stray_next"]) or WorldClock.hour < 5.5 or WorldClock.hour > 10.0: return
	if not slept and me.distance_to(book.herd().home_pen()) < AWAY: return
	var list := book.mine().filter(func(c: Camel) -> bool: return c.rideable and not c.ridden and book.at_home(c) and not book.herd().busy(c) and not book.pregnant(c) and not book.calved(c.uid))
	if list.size() < 3: return
	lose(list[randi() % list.size()], _spot[0], _spot[1])
	_spot = []

## مكان بينفع: خلا، والدرب ليهو ما بيعدّي ببيوت ولا حفير
func place(k: int) -> Vector2:
	var g := gate()
	var to := g + Vector2.from_angle(PI + lerpf(-1.7, 1.7, LifeClock.h01(k, 44))) * lerpf(330.0, 720.0, LifeClock.h01(k, 45))
	return to if good_line(book.herd(), g, to, k, book.herd().home_pen()) else Vector2.INF

static func good_line(herd: Herd, g: Vector2, to: Vector2, k: int, pen: Vector2) -> bool:
	if not herd.free_ground(to): return false
	var W = WorldData
	var line := walk_line(g, to, k)
	for i in range(0, line.size(), 12):
		var p := line[i]
		if not W.in_play(p.x, p.y) or W.in_town(p.x, p.y, 6.0) or W.in_hafir(p.x, p.y, 3.0): return false
		if i > 0 and pen != Vector2.INF and p.distance_to(pen) < Herd.THORN + 1.5: return false
		if i > 60 and W.near_settlement(p.x, p.y, 6.0) != null: return false
	return true

func lose(c: Camel, to: Vector2, k: int) -> void:
	book.st()["stray"] = {"uid": c.uid, "x": snappedf(to.x, 0.01), "z": snappedf(to.y, 0.01), "k": k, "day": Living.today(), "seen": 0}
	c.path.clear(); c.target = null
	c.position = Vector3(to.x, c.position.y, to.y)
	c.home = c.position; c.range_r = 5.0; c.placed = false
	var fe := HerdBook.female(c.uid, c.build_name)
	book.life.main.hud._say("%s %s من المراح. %s" % [book.called(c), "ضاعت" if fe else "ضاع", "قص أثرها" if fe else "قص أثرو"], "warn", "camel")
	book.life.changed.emit()

## للدليل: آخر أثر شفتو
func guide_point() -> Vector2:
	var p := trail()
	return p[clampi(int(d()["seen"]), 0, p.size() - 1)]
