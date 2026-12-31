extends Node
## فحص مربوعات السوق (MarketBlocks): godot --headless --path game res://scripts/core/souk_test.tscn -- --souktest --mobile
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
	return Collision.collide(Vector3(p.x, 0, p.y), rad).distance_to(Vector3(p.x, 0, p.y)) < 0.01
func march(a: Vector2, b: Vector2) -> float:
	var p := Vector3(a.x, 0, a.y)
	for i in int(a.distance_to(b) / 0.1 * 1.6):
		var d := b - Vector2(p.x, p.z)
		if d.length() < 0.3: break
		var q := d.normalized() * 0.1
		p = Collision.collide(p + Vector3(q.x, 0, q.y), 0.4)
	return Vector2(p.x, p.z).distance_to(b)

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("SOUKTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	var pl: Player = main.player
	var life: Living = main.life
	SaveGame.path = "user://souktest.json"
	WorldClock.frozen = false; WorldClock.running = false
	SaveGame.new_game(); main.hud.start_game()
	WorldClock.set_t(24.0 + 11.0); life._last = WorldClock.t
	var W := WorldData
	var rows: Array = W.market_rows.filter(func(r: Dictionary) -> bool: return r["kind"] in ["rooms", "stores", "mixed", "cafe", "trees"])
	var ids := {}
	for r: Dictionary in rows: ids[r["part"]] = true
	ok("eleven blocks", ids.size() == 11, str(ids.size()))
	var left := 0
	for j: int in range(W.plot_count):
		if W.plots[j * 6 + 5] < -1.5: continue
		for r: Dictionary in rows: if W.rect_sd(W.plots[j * 6], W.plots[j * 6 + 1], r) < 3.0: left += 1
	ok("no house stands in the rows", left == 0, str(left))
	var shops := 0; var open := 0; var tight := ""; var way := ""; var cut := ""; var buy := 0; var tries := 0; var slope := 0.0; var names := ""
	for id: String in ids:
		var part: Dictionary = {}
		for p: Dictionary in W.market_parts: if p["id"] == id: part = p
		var c := Vector2(part["x"], part["z"])
		main.world.load_around(c); pl.place_at(c.x, c.y); await f(4)
		if W.place_name(c.x, c.y) != W.market["name"]: names += id + " "
		var mine: Array = rows.filter(func(r: Dictionary) -> bool: return r["part"] == id)
		var area: Walkers.Area = null
		for a: Walkers.Area in main.walkers.areas: if a.id == id: area = a
		while not area.ready: area.step(30)
		for r: Dictionary in mine:
			var hw: float = float(r["w"]) * 0.5
			var hd: float = float(r["d"]) * 0.5
			slope = maxf(slope, absf(W.get_height(at(r, -hw, 0).x, at(r, -hw, 0).y) - W.get_height(at(r, hw, 0).x, at(r, hw, 0).y)))
			if r["kind"] != "rooms": continue
			# قدام كل صف من الجهتين: من طرف لطرف على رجلينك، والناس بيعرفوا يصلوا
			for s: float in [-1.0, 1.0]:
				var a := at(r, -hw - 1.0, s * (hd + 1.5)); var b := at(r, hw + 1.0, s * (hd + 1.5))
				var d := march(a, b); if d > 0.5: way += "%s %+d %.1f; " % [r["id"], int(s), d]
				if area.path(at(r, 0.0, s * (hd + 1.5)), at(mine[0], -float(mine[0]["w"]) * 0.5 - 1.2, 0.0)).is_empty(): cut += "%s %+d; " % [r["id"], int(s)]
			for k: Vector2i in Walkers.shops:
				for e: Walkers.End in Walkers.shops[k]:
					if e.shop == Vector2.INF or W.rect_sd(e.shop.x, e.shop.y, r) > 0.4: continue
					shops += 1
					if Living.shop_open(e): open += 1
					if not empty(e.p, 0.35): tight += "%s %s; " % [r["id"], str(e.p.round())]
			for k: Vector2i in Walkers.shops:                          # أول محل فاتح في الصف: زر الشراء بيظهر
				var got := false
				for e: Walkers.End in Walkers.shops[k]:
					if e.shop == Vector2.INF or W.rect_sd(e.shop.x, e.shop.y, r) > 0.4 or not Living.shop_open(e): continue
					tries += 1; got = true
					pl.place_at(e.p.x, e.p.y); life.look()
					if life.here.get("kind") == "shop": buy += 1
					break
				if got: break
	ok("about a thousand small shops", shops > 1000 and shops < 1100, str(shops))
	ok("most are open in the morning", open > shops * 0.7 and open < shops, str(open))
	ok("a customer can stand before every shop", tight == "", tight.left(600))
	ok("every shop street can be walked from end to end", way == "", way.left(600))
	ok("people can reach every shop street", cut == "", cut.left(600))
	ok("you can buy at every row", buy == tries and tries == 68, "%d of %d" % [buy, tries])
	ok("the rows stand on level ground", slope < 0.6, "%.2f m" % slope)
	# --- الدليل بيوصلك لأي مربوع، وخطو ما بيعدي في دكان
	var g: NavGuide = main.hud.guide
	var lost := ""; var slow := 0.0
	var from := Vector2(-700.0, 1500.0); main.world.load_around(from); pl.place_at(from.x, from.y)
	for r: Dictionary in rows:
		if r["kind"] != "rooms": continue
		var goal := at(r, 0.0, float(r["d"]) * 0.5 + 1.6)
		var t := Time.get_ticks_usec()
		g.set_dest(goal, "دكان"); g.step(0.2); slow = maxf(slow, (Time.get_ticks_usec() - t) / 1000.0)
		if g.stop.distance_to(goal) > 6.0: lost += "%s %.0f; " % [r["id"], g.stop.distance_to(goal)]
		g.clear()
	ok("the guide leads to every row", lost == "", "%s slowest %.0f ms" % [lost.left(500), slow])
	ok("the market's name everywhere", names == "", names)
	for q in range(1, SaveGame.SLOTS + 1): SaveGame.erase(q)
	print("SOUKTEST DONE fails=%d" % _fails); get_tree().quit(1 if _fails else 0)
