extends Node
## فحص شغل سواق الركاب: godot --headless --path game res://scripts/core/fare_test.tscn -- --faretest --mobile   (بصور من غير headless: --out=بداية_الاسم)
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

func to(p: Vector2) -> void:
	main.world.load_around(p)
	if pl.on_moto: pl.veh.place(p, 0.4); pl.veh.v = 0.0
	pl.place_at(p.x, p.y)
	life.fares.tick(); life.look()
func hour(h: float, day := 1) -> void: WorldClock.set_t(day * 24.0 + h); life._last = WorldClock.t
func mount(v: Motorbike) -> void: pl.near_moto = true; pl.veh = v; pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0
func off() -> void: pl.veh.v = 0.0; pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0; pl.near_moto = false
func seated(c: Car) -> int:
	if c._cargo == null: return 0
	return c._cargo.get_children().reduce(func(a: int, n: Node) -> int: return a + (n as MultiMeshInstance3D).multimesh.instance_count, 0)
func look_at_car(c: Car, from: Vector3) -> void: pl.cam.position = c.position + from; pl.cam.look_at(c.position + Vector3(0, 0.9, 0))

func _ready() -> void:
	get_tree().create_timer(160.0).timeout.connect(func() -> void: print("FARETEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud
	WorldClock.frozen = false; main.set_process(false); WorldClock.running = false
	SaveGame.new_game(); hud.start_game(); pl.set_process(false); life.set_process(false); hud.guide.set_process(false)
	hour(9.5)
	var fa := life.fares
	var er := life.errands
	pl.start_at(WorldData.start_places()[0])
	var car: Car = pl.car("cruiser")
	var mk := Vector2(WorldData.market["x"], WorldData.market["z"])
	ok("stops are real places", fa.stops().size() >= 12 and fa.stops().all(func(s: Dictionary) -> bool: return str(s["name"]) != ""), str(fa.stops().size()))
	# --- الواقفين: برّه الشارع والحيطان، في كل موقف
	var bad := ""; var none := ""; var worst := 0.0; var most := 0
	for s: Dictionary in fa.stops():
		to(s["pos"] + Vector2(0, 8))
		fa._spots.erase(s["id"]); fa._scan = {}
		var turns := 0
		while true:
			var t0 := Time.get_ticks_usec()
			var done := fa._search(s, 4)
			worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0); turns += 1
			if done: break
		most = maxi(most, turns)
		fa._shown = ""; fa.tick()
		var at := fa._spot(s)
		if at == Vector3.INF: none += s["name"] + " "; continue
		if WorldData.road_dist(at.x, at.y) < 5.4 or not Fares._free(Vector2(at.x, at.y)) or Fares.away(s, Vector2(at.x, at.y)) > 0.0: bad += s["name"] + " "
		if not fa._group.visible or fa._group.get_child_count() == 0: bad += "(ما بانو) " + s["name"]
	ok("people wait at every stop", none == "", none)
	ok("off the road and off the walls", bad == "", bad)
	print("spot search, worst %.1f ms, %d turns" % [worst, most])
	# --- ماشي أو بالموتر: ما في زرار
	to(mk + Vector2(0, 8)); ok("on foot: no riders button", life._act != "pick")
	mount(pl.moto); to(mk); ok("on the motorbike: no riders button", life._act != "pick"); off()
	mount(car)
	# --- كل المواقف: عرض، ركوب، تنزيل، قروش
	var texts := ""; var dear := 0
	for s: Dictionary in fa.stops():
		hour(10.0); to(s["pos"])
		if life._act != "pick" or life.label != "شوف الركاب": ok("button at " + s["name"], false, life.label); continue
		var list := fa.offers(fa.here())
		if list.size() < 2: ok("offers at " + s["name"], false, str(list.size()))
		if not s.has("town") and not list.any(func(o: Dictionary) -> bool: return o["id"] == "market"): ok("the market is offered from " + s["name"], false)
		for o: Dictionary in list:
			dear = maxi(dear, o["pay"])
			if o["n"] > 3 or o["n"] < 1 or o["pay"] != Fares.pay_for(o["n"], o["m"]): ok("offer numbers", false, str(o))
			if hud.font.get_string_size(Fares.about(o), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > LifePanel.W - 80 - 172: texts += Fares.about(o) + " | "
	ok("the text fits its row", texts == "", texts)
	print("dearest trip %d pounds" % dear)
	hour(10.0); to(mk)
	var st := fa.here()
	hud.open_life(st); await shot("_offers"); hud.life_panel.close()
	var o: Dictionary = fa.offers(st)[0]
	var before := life.money()
	fa.accept(st, o)
	ok("they get in, the way is set", er.is_fare() and seated(car) == o["n"] and hud.guide.has_dest and hud.guide.dest.distance_to(o["pos"]) < 1.0 and life.money() == before, "%s, %d pounds" % [Fares.about(o), o["pay"]])
	ok("no second job meanwhile", fa.offers(st).is_empty() and life.offers({"kind": "shop", "name": "x", "pos": mk}).is_empty() and er.offer({"kind": "shop", "name": "x", "pos": mk}).is_empty())
	ok("no quick travel with riders", life.journey.block(o["pos"]) != "")
	life.look(); ok("cannot drop them where they got in", life._act != "errand")
	look_at_car(car, Vector3(3.6, 2.4, -4.0)); await shot("_riders")
	look_at_car(car, Vector3(3.4, 1.6, 0.4)); await shot("_side")
	hud.open_life({}); await shot("_wallet"); hud.life_panel.close()
	var back := Living._fix(JSON.parse_string(JSON.stringify(life.d())))
	ok("saved and read back the same", JSON.stringify(back["errand"]) == JSON.stringify(er.d()), JSON.stringify(back["errand"]))
	life.homes  # البوفالة لو اتشرت
	to(o["pos"])
	ok("the drop button", life._act == "errand" and life.label == "نزّل الركاب", life.label)
	off(); life.look(); er.act(); ok("not on foot", er.is_fare() and er.block() == "تعال بالعربية")
	mount(car); life.look(); life.act()
	ok("paid once, seats empty", not er.active() and life.money() == before + o["pay"] and seated(car) == 0 and not hud.guide.has_dest)
	ok("they stand beside the car", fa._group.visible and Vector2(fa._group.position.x, fa._group.position.z).distance_to(life._here()) < 5.0)
	look_at_car(car, Vector3(5.0, 3.0, 6.0)); await shot("_dropped")
	fa._left = 0.25; fa.tick(); life.look()
	ok("others wait there for the way back", life._act == "pick" and fa.offers(fa.here()).size() >= 2)
	# --- نزّلهم هنا، والليل، والحفظة الخربانة
	st = fa.here(); o = fa.offers(st)[0]; before = life.money(); fa.accept(st, o); er.cancel()
	ok("leaving them costs nothing", not er.active() and life.money() == before and seated(car) == 0)
	hour(23.0); life.look(); fa.tick(); ok("nobody at night", life._act != "pick" and not fa._group.visible)
	hour(10.0)
	for b: Variant in [{"id": "fare"}, {"id": "fare", "i": 1, "by": 0, "pay": 5, "n": 2, "on": "bus", "steps": [{}, {}]}, {"id": "fare", "i": 1, "by": 0, "pay": 5, "on": "cruiser", "steps": [{"x": 0, "z": 0, "r": 5, "to": "a", "fid": "b"}, {"x": 0, "z": 0, "r": 5, "to": "a", "fid": "b"}]}]: ok("a broken save is dropped", Errands.fix(b).is_empty())
	# --- البوفالة: 4 ركاب، وفي عربيتهم بس
	off()
	var bf: Car = pl.give_car("buffalo", mk + Vector2(0, 90), 0.0)
	if bf:
		mount(bf); to(mk); st = fa.here()
		o = fa.offers(st)[0].duplicate(); o["n"] = 4
		fa.accept(st, o); ok("four in the Buffalo, none in the other car", seated(bf) == 4 and seated(car) == 0)
		to(Vector2(WorldData.villages[5]["x"], WorldData.villages[5]["z"]) + Vector2(0, 14)); look_at_car(bf, Vector3(3.2, 2.6, -5.2)); await shot("_buffalo")
		off(); mount(car); to(o["pos"]); ok("the other car is refused", er.block().begins_with("الركاب في"), er.block()); er.cancel()
	else: print("no buffalo in this test")
	off(); to(mk + Vector2(0, 60))
	var s0 := fa.near(life._here(), Fares.SEE); fa._shown = ""; fa._spot(s0); fa.tick()
	var g := fa._group.position
	pl.cam.position = g + Vector3(sin(fa._group.rotation.y), 0.42, cos(fa._group.rotation.y)) * 5.5; pl.cam.look_at(g + Vector3(0, 0.9, 0)); await shot("_waiting")
	print("FARETEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)
