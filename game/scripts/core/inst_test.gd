extends Node
## فحص مؤسسات المدينة (tools/institutions.js) وبيوت الطابقين: godot --headless --path game res://scripts/core/inst_test.tscn -- --insttest --mobile
var _fails := 0
var main: Node

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])
func f(n: int) -> void:
	for i in n: await get_tree().process_frame
func at(r: Dictionary, a: float, b: float) -> Vector2:
	var c := cos(float(r["ry"])); var n := sin(float(r["ry"]))
	return Vector2(r["x"] + a * c + b * n, r["z"] - a * n + b * c)
func empty(p: Vector2, rad: float) -> bool:
	return Collision.collide(Vector3(p.x, 0, p.y), rad).distance_to(Vector3(p.x, 0, p.y)) < 0.02
func march(a: Vector2, b: Vector2) -> float:
	var p := Vector3(a.x, 0, a.y)
	for i in int(a.distance_to(b) / 0.1 * 1.6):
		var d := b - Vector2(p.x, p.z)
		if d.length() < 0.3: break
		var q := d.normalized() * 0.1
		p = Collision.collide(p + Vector3(q.x, 0, q.y), 0.4)
	return Vector2(p.x, p.z).distance_to(b)

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("INSTTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	var pl: Player = main.player
	SaveGame.path = "user://insttest%s.json" % str(DebugShot.args.get("half", ""))
	WorldClock.frozen = false; WorldClock.running = false
	SaveGame.new_game(); main.hud.start_game()
	WorldClock.set_t(24.0 + 10.0); main.life._last = WorldClock.t
	var W := WorldData
	var list: Array = W.facilities.filter(func(q: Dictionary) -> bool: return q["source"] == "map_seen")
	var n := {}
	for q: Dictionary in list: n[q["kind"]] = int(n.get(q["kind"], 0)) + 1
	ok("47 places seen on the map", list.size() == 47, str(n))
	ok("they come after the old ones, so old numbers stay", W.facilities.find(list[0]) == W.facilities.size() - 47 - Stores.list().size())
	ok("none of them is a start place", not W.start_places().any(func(d: Dictionary) -> bool: return list.any(func(q: Dictionary) -> bool: return q["id"] == d["id"])))
	var left := ""
	for j: int in (range(W.plot_count) if int(DebugShot.args.get("half", 0)) < 2 else []):
		if W.plots[j * 6 + 5] < -1.5: continue
		for q: Dictionary in list: if W.rect_sd(W.plots[j * 6], W.plots[j * 6 + 1], q) < 1.0: left += "%s %d; " % [q["id"], j]
	ok("no house stands in them", left == "", left)
	var g: NavGuide = main.hud.guide
	var shut := ""; var narrow := ""; var names := ""; var lost := ""; var tilt := ""; var stuck := ""; var slow := 0.0
	var half := int(DebugShot.args.get("half", 0))            # --half=1 أو 2: نص الأماكن، عشان الاتنين يشتغلو مع بعض
	for i: int in list.size():
		if half > 0 and i % 2 != half - 1: continue
		var q: Dictionary = list[i]
		var c := Vector2(q["x"], q["z"]); var hd: float = float(q["d"]) * 0.5; var hw: float = float(q["w"]) * 0.5
		main.world.load_around(c); await f(2)
		if W.place_name(c.x, c.y) != q["name"]: names += "%s=%s; " % [q["id"], W.place_name(c.x, c.y)]
		if march(at(q, q["gate"], hd + 1.8), at(q, q["gate"], hd - 3.2)) > 0.5: shut += q["id"] + " "
		if q["wall"] and not empty(at(q, q["gate"], hd), 1.5): narrow += q["id"] + " "
		var a := W.get_height(at(q, -hw + 1, 0).x, at(q, -hw + 1, 0).y); var b := W.get_height(at(q, hw - 1, 0).x, at(q, hw - 1, 0).y)
		if absf(a - b) > 0.15: tilt += "%s %.2f; " % [q["id"], a - b]
		var from := at(q, 60.0, hd + 90.0); pl.place_at(from.x, from.y)
		var goal := at(q, q["gate"], hd + 2.0)
		var t := Time.get_ticks_usec(); g.set_dest(goal, q["name"]); g.step(0.2); slow = maxf(slow, (Time.get_ticks_usec() - t) / 1000.0)
		if g.stop.distance_to(goal) > 6.0: lost += "%s %.0f; " % [q["id"], g.stop.distance_to(goal)]
		g.clear()
		if march(at(q, q["gate"], hd - 3.2), at(q, q["gate"], hd + 1.8)) > 0.5: stuck += q["id"] + " "
	ok("every gate can be walked in", shut == "", shut)
	ok("and out", stuck == "", stuck)
	ok("a car or a camel fits every gate", narrow == "", narrow)
	ok("each has its name", names == "", names.left(600))
	ok("level ground inside", tilt == "", tilt)
	ok("the guide leads to every gate", lost == "", "%s slowest %.0f ms" % [lost.left(500), slow])
	# --- بيوت الطابقين
	ok("twelve two-storey houses", W.tall_plots.size() == 12, str(W.tall_plots.size()))
	var low := ""
	for j: int in W.tall_plots:
		if half > 0 and j % 2 != half - 1: continue
		var c := Vector2(W.plots[j * 6], W.plots[j * 6 + 1])
		main.world.load_around(c); await f(1)
		if W.plots[j * 6 + 5] < 0.0 or _top(c, 22.0) < TwoStorey.TOP: low += "%d %.1f; " % [j, _top(c, 22.0)]
	ok("each stands two storeys high", low == "", low)
	for id: String in ["bank_agri", "ministry", "guest_house"]:
		var q: Dictionary = W.facilities.filter(func(e: Dictionary) -> bool: return e["id"] == id)[0]
		main.world.load_around(Vector2(q["x"], q["z"])); await f(1)
		ok(id + " has two storeys", _top(Vector2(q["x"], q["z"]), Vector2(q["w"], q["d"]).length() * 0.5) >= TwoStorey.TOP)
	for k in range(1, SaveGame.SLOTS + 1): SaveGame.erase(k)
	print("INSTTEST DONE fails=%d" % _fails); get_tree().quit(1 if _fails else 0)

## أعلى صندوق تصادم حوالين النقطة (من غير المآذن)
func _top(c: Vector2, r: float) -> float:
	var best := 0.0
	var n := ceili(r / Collision.CG) + 1
	var o := Vector2i((c / Collision.CG).floor())
	for i in range(-n, n + 1): for j in range(-n, n + 1):
		for e: Collision.Col in Collision.grid.get(o + Vector2i(i, j), []):
			if e.box and e.hx * e.hz > 6.0 and Vector2(e.x, e.z).distance_to(c) < r: best = maxf(best, e.top)
	return best
