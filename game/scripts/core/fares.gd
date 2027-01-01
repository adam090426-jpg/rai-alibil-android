class_name Fares
extends RefCounted
## شغل سواق الركاب (life.fares): تقيف بعربيتك في السوق أو المستشفى أو أي قرية، تختار الركاب، توصّلهم وتاخد الأجرة.
## الأماكن كلها من world.json. المشوار نفسو بيتحفظ في life.errand (Errands.FARE)، فالدرب والتسليم والحفظ هم نفس المشاوير الكبيرة.
## الواقفين جنب الشارع شكل بس: 3 أوامر رسم بالكتير، وبيبانو لما تقرّب وانت فاضي.

const SEATS := {"cruiser": 3, "buffalo": 4}      # المقعد القدامي فاضي لبشير
const SEAT_PAY := 10.0                    # لكل راكب
const PER_KM := 12.0                      # لكل راكب في الكيلو
const OPEN := [5.5, 20.0]                 # بالليل ما في ركاب
const SEE := 130.0
const MIN_M := 1200.0
const CREW := ["manStand", "womanStand", "shirtStand", "manStand"]      # نفس ترتيب المقاعد في Loads.CREW

var life: Living
var _stops := []
var _key := ""
var _offers := []
var _group: Node3D
var _shown := ""                          # الواقفين ديل وين وكم ("" = ما في)
var _spots := {}                          # موقف ← مكان الواقفين (بيتحسب مرة)
var _scan := {}
var _left := 0.0                          # نازلين هسه جنب العربية: باقي كم ثانية

func _init(l: Living) -> void: life = l

# ------------------------------------------------------------------ المواقف
func stops() -> Array:
	if not _stops.is_empty(): return _stops
	var m: Dictionary = WorldData.market
	_stops.append({"id": "market", "name": m["name"], "pos": Vector2(m["x"], m["z"]), "rect": m, "town": true})
	for f: Dictionary in WorldData.facilities:
		if f["id"] in ["hospital", "livestock_market"]: _stops.append({"id": f["id"], "name": f["name"], "pos": Vector2(f["x"], f["z"]), "rect": f, "town": true})
	for s: Dictionary in WorldData.stations:                  # مواقف المدينة: اللواري والعربات، والباصات (نازلين من السفر)
		if s["use"] != "near": _stops.append({"id": s["id"], "name": s["name"], "pos": Vector2(s["x"], s["z"]), "rect": s, "town": true})
	for i in WorldData.villages.size(): _stops.append({"id": "village_%d" % i, "name": WorldData.villages[i]["name"], "pos": Vector2(WorldData.villages[i]["x"], WorldData.villages[i]["z"]), "r": 42.0})
	for i in WorldData.camps.size():
		var c: Dictionary = WorldData.camps[i]
		if not c.get("home", false): _stops.append({"id": "camp_%d" % i, "name": c["name"], "pos": Vector2(c["x"], c["z"]), "r": 36.0})
	return _stops

static func away(s: Dictionary, p: Vector2) -> float:
	return WorldData.rect_sd(p.x, p.y, s["rect"]) - 16.0 if s.has("rect") else p.distance_to(s["pos"]) - float(s["r"])

## الموقف الأقرب من m متر، أو {}
func near(p: Vector2, m := 0.0) -> Dictionary:
	var best := {}
	var bd := m
	for s: Dictionary in stops():
		var d := away(s, p)
		if d <= bd: bd = d; best = s
	return best

func idle() -> bool: return not life.errands.active() and life.job().is_empty() and WorldClock.hour >= OPEN[0] and WorldClock.hour <= OPEN[1]

func car() -> Car:
	var pl: Player = life.main.player
	return pl.veh as Car if pl.on_moto and pl.veh is Car else null

## الموقف اللاعب فيهو بعربيتو وفاضي، أو {}. ده البيطلّع زرار «شوف الركاب»
func here() -> Dictionary:
	if car() == null or not idle(): return {}
	var s := near(life._here())
	return {} if s.is_empty() else {"kind": "stop", "id": s["id"], "name": "ركاب • " + str(s["name"]), "pos": s["pos"]}

# ------------------------------------------------------------------ العرض
func _seed(id: String) -> String: return "%d %d %s" % [int(WorldClock.calm() / 4.0), int(life.d()["errands"]), id]

## كم واحد واقف في الموقف ده هسه
func waiting(id: String) -> int: return 2 + absi(hash(_seed(id) + "n")) % 3

static func pay_for(n: int, m: float) -> int: return roundi(n * (SEAT_PAY + PER_KM * m / 1000.0) / 5.0) * 5

## 3 مجموعات بالكتير: قريب ووسط وبعيد. من برّه المدينة، السوق دايماً واحد منهم
func offers(st: Dictionary) -> Array:
	if not idle() or car() == null: return []
	var seats: int = SEATS[car().kind]
	var key := _seed(st["id"]) + car().kind
	if key == _key: return _offers
	_key = key; _offers = []
	var rng := RandomNumberGenerator.new(); rng.seed = hash(key)
	var at: Vector2 = st["pos"]
	var town := false
	for s: Dictionary in stops(): if s["id"] == st["id"]: town = s.has("town")
	var to := stops().filter(func(s: Dictionary) -> bool: return s["id"] != st["id"] and at.distance_to(s["pos"]) > MIN_M and not (town and s.has("town")))
	to.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at.distance_to(a["pos"]) < at.distance_to(b["pos"]))
	var picks := []
	if not town: for s: Dictionary in to: if s["id"] == "market": picks.append(s)
	for s in picks: to.erase(s)
	var parts := 3 - picks.size()
	for i in parts:
		var a := i * to.size() / parts
		var b := (i + 1) * to.size() / parts
		if b > a: picks.append(to[rng.randi_range(a, b - 1)])
	for i in picks.size():
		var s: Dictionary = picks[i]
		var m := RoadGraph.length(RoadGraph.shared().path(WorldData, at, s["pos"]))
		var n := mini(waiting(st["id"]), seats) if i == 0 else rng.randi_range(1, seats)
		if m < 500.0 or m > 26000.0: continue
		_offers.append({"n": n, "to": s["name"], "id": s["id"], "pos": s["pos"], "r": 46.0 if s.has("rect") else float(s["r"]), "m": m, "pay": pay_for(n, m)})
	return _offers

static func who(n: int) -> String: return ["", "راكب واحد", "راكبين", "3 ركاب", "4 ركاب"][clampi(n, 0, 4)]
static func about(o: Dictionary) -> String: return "%s إلى %s • %s" % [who(o["n"]), o["to"], UiKit.dist(o["m"])]

func accept(st: Dictionary, o: Dictionary) -> void:
	var c := car()
	if c == null or not idle() or int(o["n"]) > SEATS[c.kind]: return
	_hide()
	_key = ""
	life.errands.start_fare(st, o, c.kind)

# ------------------------------------------------------------------ الواقفين
## 4 مرات في الثانية
func tick() -> void:
	if car() and idle() and life.d().get("hint_fare") != true and not life.d()["coach"]["on"] and life.d().get("hint") == true:
		life.d()["hint_fare"] = true; life.main.hud._say("بعربيتك ممكن تشيل ركاب: قيف في السوق أو في أي قرية", "", "car")
	if _left > 0.0:
		_left -= 0.25
		if _left > 0.0 and Vector2(_group.position.x, _group.position.z).distance_to(life._here()) < 70.0: return
		_left = 0.0; _hide()
	var s := near(life._here(), SEE) if idle() and Errands.has_car(life.main.player) else {}
	var k: String = "" if s.is_empty() else "%s %d" % [_seed(s["id"]), waiting(s["id"])]
	if k == _shown: return
	if _shown != "": _hide()
	if s.is_empty() or not life.main.world.ready_at(s["pos"]) or not _search(s, 2): return
	_shown = k
	var at: Vector3 = _spots[s["id"]]
	if at != Vector3.INF: _put(at, waiting(s["id"]))

func _hide() -> void:
	_shown = ""
	if _group: _group.visible = false

## جنب الشارع، برّه الدرب، وما في حيطة ولا شجرة. الأقرب لنص الموقف. z = الاتجاه (ناحية الشارع)
func _spot(s: Dictionary) -> Vector3:
	while not _search(s, 99): pass
	return _spots[s["id"]]

## البحث على دفعات (rows صفوف في المرة) عشان التلفون ما يقيف. true = خلص، والنتيجة في _spots
func _search(s: Dictionary, rows: int) -> bool:
	if _spots.has(s["id"]): return true
	var c: Vector2 = s["pos"]
	var far: float = maxf(s["rect"]["w"], s["rect"]["d"]) * 0.5 + 24.0 if s.has("rect") else float(s["r"])
	var n := ceili(far / 5.0)
	if _scan.get("id") != s["id"]: _scan = {"id": s["id"], "i": -n, "bs": 1e9, "best": Vector3.INF}
	for k in rows:
		var i: int = _scan["i"]
		if i > n:
			var best: Vector3 = _scan["best"]
			if best != Vector3.INF: best.z = _face(Vector2(best.x, best.y))
			_spots[s["id"]] = best
			_scan = {}
			return true
		_scan["i"] = i + 1
		for j in range(-n, n + 1):
			var p := c + Vector2(i, j) * 5.0
			var d := away(s, p)
			if d > -1.0 or (s.has("rect") and d < -14.0): continue          # جوه الموقف، وبرّه سور المكان
			var road := WorldData.road_dist(p.x, p.y)
			if road < 5.5: continue
			var score := minf(absf(road - 7.0), 30.0) * 3.0 + p.distance_to(c) * 0.15
			if score >= _scan["bs"] or not _free(p): continue
			_scan["bs"] = score; _scan["best"] = Vector3(p.x, p.y, 0.0)
	return false

static func _free(p: Vector2) -> bool:
	if WorldData.khor_dist(p.x, p.y) < 6.0: return false
	var a := Vector3(p.x, 0, p.y)
	return Collision.collide_wide(a, 1.7).distance_squared_to(a) < 0.0001

## الاتجاه البيقرّب من الشارع
static func _face(p: Vector2) -> float:
	var best := 0.0
	var bd := 1e9
	for i in 12:
		var a := TAU * i / 12.0
		var d := WorldData.road_dist(p.x + sin(a) * 4.0, p.y + cos(a) * 4.0)
		if d < bd: bd = d; best = a
	return best

func _put(at: Vector3, n: int) -> void:
	if _group: _group.queue_free()
	_group = Loads.crew(CREW.slice(0, n), range(n).map(func(i: int) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, [0.25, -0.15, 0.5, -0.6][i]), Vector3([-0.75, 0.15, 1.0, -0.3][i], 0.0, [0.0, 0.25, -0.1, -0.85][i]))))
	life.main.stage.add_child(_group)
	_group.position = Vector3(at.x, WorldData.get_height(at.x, at.y), at.y)
	_group.rotation.y = at.z

## وصلو: بينزلو جنب العربية، وبيقيفو شوية لحدي ما تمشي
func drop(n: int) -> void:
	var c := car()
	if c == null: return
	_hide()
	var h := c.heading()
	for side: float in [-1.0, 1.0]:
		for back: float in [0.0, -2.0, 2.0]:
			var p := Vector2(c.position.x, c.position.z) + Vector2(cos(h), -sin(h)) * side * 3.1 + Vector2(sin(h), cos(h)) * back
			if not _free(p): continue
			_put(Vector3(p.x, p.y, h - side * PI / 2), n)
			_left = 40.0
			return
