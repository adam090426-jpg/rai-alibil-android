extends Node
## فحص المعيشة: godot --headless --path game res://scripts/core/living_test.tscn -- --livingtest
## بصور (من غير headless): زيد --out=بداية_اسم_الصورة
var _fails := 0
var main: Node
var life: Living
var pl: Player
var hud: Hud

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func shot(n: String) -> void:
	if not DebugShot.args.has("out"): return
	for i in 40: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(DebugShot.args["out"]) + n + ".png")

func put(p: Vector2) -> void: main.world.load_around(p); pl.place_at(p.x, p.y); life.look()
func hour(h: float, day := 1) -> void: WorldClock.set_t(day * 24.0 + h); life._last = WorldClock.t

func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void: print("LIVINGTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud
	WorldClock.frozen = false; main.set_process(false); WorldClock.running = false
	SaveGame.new_game(); hud.start_game(); pl.set_process(false)
	hour(9.0)
	# --- الحالة والمحفظة
	ok("a new journey starts with 10,000", life.money() == 10000 and Living.START_MONEY == 10000 and life.job().is_empty() and life.d()["log"].is_empty())
	ok("cannot spend more than you have", not life.add(-10001, "x") and life.money() == 10000)
	life.d()["money"] = 100
	ok("a payment is written down", life.add(-6, "فول") and life.money() == 94 and life.d()["log"][0]["n"] == -6)
	for bad: Variant in [{"money": -5, "food": 900, "bag": 3, "job": {"what": 1}, "log": "x"}, {"money": "a", "water": null, "bag": {"milk": 99}, "log": [{"n": 1}, 4], "milked": 7}, {}]:
		var f := Living._fix(bad)
		ok("broken save is repaired", f["money"] >= 0 and f["food"] <= 100.0 and f["bag"]["milk"] <= 6 and f["job"].is_empty() and f["log"].is_empty())
	ok("unknown keys are kept", Living._fix({"dog": 3})["dog"] == 3)
	# --- الوقت والاحتياجات
	var s := life.d()
	s["food"] = 80.0; s["water"] = 80.0; s["rest"] = 80.0
	life.pass_time(10.0)
	ok("ten hours awake", absf(s["food"] - 40.0) < 0.1 and absf(s["water"] - 20.0) < 0.1 and absf(s["rest"] - 40.0) < 0.1)
	life.pass_time(500.0); ok("never below zero, no death", s["food"] == 0.0 and s["water"] == 0.0)
	life.pass_time(8.0, 1); ok("a night's sleep fills the rest", s["rest"] == 100.0)
	life.pass_time(40.0)
	WorldClock.set_t(WorldClock.t + 0.05); life._process(0.0); var w0: float = s["food"]
	WorldClock.set_t(WorldClock.t + 30.0); life._process(0.0); ok("a loaded clock costs nothing", s["food"] == w0)
	# --- أهلك: بلاش، فاللاعب ما بيعلق
	hour(9.0)
	var home := WorldData.start_pos()
	put(home)
	ok("home is recognised", life.here.get("kind") in ["home"] or life.label == "احلب الناقة", life.label)
	var st := {"kind": "home", "name": "فريق أهلك", "pos": home}
	s["money"] = 0; s["food"] = 0.0; s["water"] = 0.0
	ok("a broke hungry player eats at home", life.buy("asida") == "" and life.buy("zeer") == "" and life.need("food") == 70.0 and life.money() == 0)
	ok("but not from a shop", life.buy("ful") == "قروشك ما كفّت" and life.need("food") == 70.0)
	# --- اللبن
	var n := 0
	for c in life.milkers():
		put(Vector2(c.position.x + 1.5, c.position.z)); 
		if life._act == "milk": life.act(); n += 1
	ok("three milkers a day", n == 3 and life.bag("milk") == 3 and life.milk_left() == 0, "%d %d" % [n, life.bag("milk")])
	life.look(); ok("then no more today", life._naga == -1)
	hour(9.0, 2); ok("again tomorrow", life.milk_left() == 3)
	# --- المشاوير
	hour(9.0)
	for q: Array in [["home", home], ["market", Vector2(WorldData.market["x"], WorldData.market["z"])]] + WorldData.villages.map(func(v: Dictionary) -> Array: return ["camp", Vector2(v["x"], v["z"])]):
		var t0 := Time.get_ticks_usec()
		var of := life.offers({"kind": q[0], "pos": q[1]})
		var us := Time.get_ticks_usec() - t0
		ok("offers from " + str(q[1].round()), of.size() >= 1 and of.all(func(o: Dictionary) -> bool: return o["pay"] >= 25 and o["pay"] <= 320 and o["m"] >= 240.0), "%s  %.1f ms" % [of.map(func(o: Dictionary) -> String: return "%s>%s %dm %d" % [o["what"], o["to"], o["m"], o["pay"]]), us / 1000.0])
	var reach := 0
	for p: Dictionary in WorldData.start_places():
		if Living.CARGO.has(Living._cargo_kind(p)): reach += 1
		elif p["group"] != "town": print("  no cargo for ", p["name"], " ", p["sub"])
	ok("most real places can get a delivery", reach >= 15, str(reach))
	put(home)
	var o: Dictionary = life.offers(st)[0]
	life.d()["food"] = 62.0; life.d()["water"] = 71.0; life.d()["rest"] = 84.0
	hud.open_life(st); await shot("home")
	hud.life_panel.close(); life.accept(o)
	ok("the job sets the guide", hud.guide.has_dest and hud.guide.dest_name == o["to"] and not life.at_goal())
	hud.open_phone("job"); await shot("job"); hud.phone.close()
	life.deliver(); ok("no pay before arriving", life.money() == 0)
	var j: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	SaveGame.new_game(); ok("new journey forgets it", life.job().is_empty() and life.money() == Living.START_MONEY)
	SaveGame.restore(main, j); pl.set_process(false)
	ok("job, bag and money come back from the save", life.job()["to"] == o["to"] and life.bag("milk") == 3 and life.money() == 0 and life.job()["pay"] is int)
	put(Vector2(o["x"], o["z"]))
	ok("deliver button at the place", life.label == "سلّم الأمانة", life.label)
	life.act(); ok("paid once", life.money() == o["pay"] and life.job().is_empty() and not hud.guide.has_dest)
	life.act(); ok("not twice", life.money() == o["pay"])
	# --- كل وجهة بتتوصل من برّه حيطانها
	var miss := []
	for p: Dictionary in WorldData.start_places():
		if not Living.CARGO.has(Living._cargo_kind(p)) or p["pos"].distance_to(home) > 6000.0: continue
		var from := Vector2(WorldData.market["x"], WorldData.market["z"]) if p["id"] == "home" else home
		life.d()["job"] = {"what": "x", "to": p["name"], "id": p["id"], "x": p["pos"].x, "z": p["pos"].y, "m": 1.0, "pay": 0}
		main.world.load_around(p["pos"])
		var route := RoadGraph.shared().path(WorldData, from, p["pos"])
		var got := false
		for i in range(maxi(0, route.size() - 12), route.size() - 1):
			for k in ceili(route[i].distance_to(route[i + 1]) / 2.0):
				var r := route[i].move_toward(route[i + 1], k * 2.0)
				pl.pos = Vector3(r.x, 0, r.y)
				if not got and life.at_goal() and Collision.collide(pl.pos, 0.4).distance_to(pl.pos) < 0.05: got = true
		if not got: miss.append(p["name"])
	ok("every goal is reached from its road, outside the walls", miss.is_empty(), str(miss))
	life.cancel()
	# --- الدكان
	var m := Vector2(WorldData.market["x"], WorldData.market["z"])
	hour(9.5); put(m)
	for i in 30: await get_tree().process_frame
	var shop: Walkers.End = null
	for k: Vector2i in Walkers.shops:
		for e: Walkers.End in Walkers.shops[k]:
			if e.shop != Vector2.INF and Living.shop_open(e) and (shop == null or e.p.distance_to(m) < shop.p.distance_to(m)): shop = e
	ok("there is an open shop in the market", shop != null)
	put(shop.p)
	ok("the shop button", life.label == "خش الدكان", life.label)
	hour(2.0); life.look(); ok("closed at night", life.label != "خش الدكان", life.label)
	hour(9.5); life.look()
	pl.on_moto = true; life.look(); ok("not from the motorbike", life.label == ""); pl.on_moto = false; life.look()
	var m0 := life.money()
	ok("milk is sold", life.sell_milk() == 45 and life.money() == m0 + 45 and life.sell_milk() == 0)
	life.d()["food"] = 50.0; life.d()["rest"] = 90.0
	life.act(); ok("the shop opens", hud.life_panel.visible and hud.life_panel.tab == "work")
	await shot("work")
	hud.life_panel.show_tab("buy"); await shot("buy")
	hud.life_panel._purchase("zad"); hud.life_panel._purchase("ful")
	ok("buying from the screen", life.bag("zad") == 1 and life.need("food") > 90.0)
	hud.open_phone("wallet"); await shot("wallet"); hud.phone.close(); life.act()
	var scr := Rect2(Vector2.ZERO, hud.root.get_viewport_rect().size)
	var out := 0
	for t: String in ["work", "buy", "gear", "own"]:
		hud.life_panel.show_tab(t)
		for b: Button in hud.life_panel.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not scr.encloses(b.get_global_rect()): out += 1; print("  look: outside ", t, " ", b.text, b.get_global_rect(), scr)
	ok("every button is inside the screen", out == 0 or scr.size.x < 900.0)      # من غير نافذة الشاشة مربعة، ودي ما بتحصل في التلفون
	hud.life_panel.show_tab("work")
	var before := life.money(); var t1: float = WorldClock.t
	hud.life_panel._day_work()
	await get_tree().create_timer(3.0).timeout
	ok("a day's work", life.money() == before + 30 and absf(WorldClock.t - t1 - 3.0) < 0.1 and not hud.life_panel.visible and life.need("rest") < 65.0, "%.0f" % life.need("rest"))
	ok("once a day", life.work_block() != "")
	await shot("hud")
	# --- التكلفة
	var t2 := Time.get_ticks_usec()
	for i in 200: life.look()
	print("look %.3f ms, 4 times a second" % ((Time.get_ticks_usec() - t2) / 200000.0))
	# --- اليوم بيكفي نفسو؟
	print("LIVINGTEST DONE  fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)
