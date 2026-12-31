extends Node
## فحص نقل المانجو (mango_run.gd): godot --headless --path game res://scripts/core/cargo_test.tscn -- --cargotest --mobile [--way=0|1]
## --way = يسوق اللوري الدرب كلو براهو لحدي الطرف. بصور (من غير headless): --out=بداية_الاسم
var _fails := 0
var main: Node
var life: Living
var G: Groves
var R: MangoRun
var pl: Player
var er: Errands
const ID := "osm_way_314025883/-9/8"

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func put(p: Vector2) -> void: main.world.load_around(p); pl.place_at(p.x, p.y); life.look()
func ride(c: Motorbike) -> void:
	pl.place_at(c.position.x + 1.5, c.position.z); pl.veh = c; pl.near_moto = true; pl.toggle_mount(); pl.mount_t = 0.0; pl.ride_k = 1.0
func shot(n: String, wait := 30) -> void:
	if not DebugShot.args.has("out"): return
	for i in wait: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(DebugShot.args["out"]) + n + ".png")

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("CARGOTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	life = main.life; G = life.groves; R = G.run; pl = main.player; er = life.errands
	WorldClock.frozen = false; WorldClock.running = false; WorldClock.set_process(false)
	SaveGame.new_game(); main.hud.start_game()
	if not DebugShot.args.has("out"): for n: Node in [main, pl, main.traffic, main.walkers, main.crew, life]: n.set_process(false)
	WorldClock.set_t(150.0); WorldClock.set_t(floorf((Groves.season()["from"] + 26.0) / 24.0) * 24.0 + 8.0); WorldClock.rain = 0.0
	life.d()["money"] = 50000
	if DebugShot.args.has("way"): _all_way(int(DebugShot.args["way"]))
	else:
		await own()
		await lorry()
		saving()
	print("CARGOTEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)

func own() -> void:
	put(Groves.board_at(ID))
	ok("bought", G.trade.bid(ID, "crop", G.trade.talk(ID, "crop")["ask"])[0])
	ok("nothing to load yet", R.can_load(ID) == "ما في كراتين جاهزة")
	G._page(ID)["hand"] = 100
	ok("needs the pickup", R.can_load(ID).contains("البوفالة"), R.can_load(ID))
	var at := life._here()
	var car := pl.give_car("buffalo", at + Vector2(300, 0), 0.0)
	ok("not from far away", R.can_load(ID).contains("قريب"))
	car.place(at + Vector2(4, 0), 0.4)
	main.hud.open_life(G.station(at)); await shot("_panel")
	var q := R.load_sum(ID)
	var broker := Groves.carton_price(Groves.season())
	ok("the market pays more than the broker", MangoRun.market_price() > broker + 1.5 and MangoRun.market_price() < 20.0, "%.1f and %.1f" % [MangoRun.market_price(), broker])
	main.hud.life_panel._load_up(ID)
	ok("loaded", er.active() and er.d()["id"] == "mango" and G.book(ID)["stock"] == 30 and q[0] == 70 and car._cargo_kind == "mango" and car._cargo.visible, str(q))
	ok("only on the pickup", pl.car("cruiser") == null or (pl.car("cruiser") as Car)._cargo_kind == "")
	ok("not on his back or the motorbike", pl.moto._cargo_kind == "" and pl.human._cargo_kind == "")
	ok("the way is set, one job at a time", main.hud.guide.has_dest and R.can_load(ID).contains("أمانة") and R.offers().is_empty())
	await shot("_bed")
	main.hud.open_phone("job"); await shot("_wallet")
	ok("the phone shows the job", main.hud.phone.jobs_now().size() == 1 and main.hud.phone.jobs_now()[0]["no_t"] == "رجّع الكراتين", str(main.hud.phone.jobs_now()))
	main.hud.phone.close()
	er.cancel()
	ok("given back", G.book(ID)["stock"] == 100 and car._cargo_kind == "" and not er.active())
	R.load_up(ID)
	var m := life.money(); var pay: int = roundi(er.d()["pay"] / 5.0) * 5
	put(Vector2(WorldData.market["x"], WorldData.market["z"]))
	ok("on foot: come with the car", er.there() and er.block() != "")
	pl.moto.place(life._here(), 0.0); ride(pl.moto); ok("the motorbike is not enough", er.block() != ""); pl._leave_moto()
	car.place(life._here(), 0.0); ride(car)
	ok("ready", er.block() == "", er.block())
	er.act()
	ok("sold once, and counted", life.money() == m + pay and Groves.mine()[ID]["got"] == pay and not er.active() and car._cargo_kind == "", "%d, money %d, %s, there %s" % [pay, life.money() - m, er.d(), er.there()])
	pl._leave_moto()
	put(Groves.board_at(ID)); car.place(life._here() + Vector2(4, 0), 0.0)
	var why := R.load_up(ID)
	ok("the rest", why == "" and er.d()["n"] == 30 and G.book(ID)["stock"] == 0, why)
	er.cancel()

func lorry() -> void:
	ok("not from the orchard", R.offers().size() == MangoRun.EXITS.size() and R.drive(R.offers()[0]) != "")
	put(MangoTrade.SHADE)
	for o: Dictionary in R.offers(): print("  ", o)
	ok("sane pay and way", R.offers().all(func(o: Dictionary) -> bool: return o["m"] > 5000.0 and o["m"] < 16000.0 and o["pay"] > 300 and o["pay"] < 900))
	for i in MangoRun.EXITS.size(): var p: Vector2 = R.way(i)[0]; ok("the end is on a road, inside the map", WorldData.in_play(p.x, p.y) and WorldData.road_dist(p.x, p.y) < 2.5, "%s %.1f" % [p, WorldData.road_dist(p.x, p.y)])
	main.hud.open_life(G.station(MangoTrade.SHADE)); main.hud.life_panel.show_tab("lorry"); await shot("_lorries"); main.hud.life_panel.close()
	var o: Dictionary = R.offers()[1]
	var said := R.drive(o)
	ok("taken", said == "" and er.d()["on"] == "lorry" and pl.car("lorry") != null, "%s %s" % [said, pl.pos])
	var c := pl.car("lorry") as Car
	ok("it stands on the road by the shade", WorldData.road_dist(c.position.x, c.position.z) < 1.0 and Vector2(c.position.x, c.position.z).distance_to(MangoTrade.SHADE) < 40.0, "%.0f m" % Vector2(c.position.x, c.position.z).distance_to(MangoTrade.SHADE))
	ok("no seat view, wide, slow", not c.has_inside() and c.rad > 1.1 and c.cap(Motorbike.ROAD) < Motorbike.ROAD * 0.6)
	await shot("_park")
	ride(c); await shot("_drive")
	ok("cannot hand it over here", not er.there())
	var m := life.money()
	er.cancel()
	ok("left it: no lorry, on his feet, no fine", pl.car("lorry") == null and not pl.on_moto and pl.veh != null and is_instance_valid(pl.veh) and life.money() == m)
	put(MangoTrade.SHADE); o = R.offers()[1]; R.drive(o); c = pl.car("lorry") as Car; ride(c)
	var e: Vector2 = R.way(1)[0]
	main.world.load_around(e); c.place(e, 0.0); pl.place_at(e.x, e.y)
	ok("there", er.there() and er.block() == "", er.block())
	var t := WorldClock.t
	er.act()
	for i in 260: await get_tree().process_frame; if not life.journey.busy: break
	ok("paid, back at the shade, the lorry is gone", life.money() == m + int(o["pay"]) and life._here().distance_to(MangoTrade.SHADE) < 25.0 and pl.car("lorry") == null and not pl.on_moto and WorldClock.t > t + 0.5, "%.1f h" % (WorldClock.t - t))
	WorldClock.set_t(floorf(WorldClock.t / 24.0) * 24.0 + 22.0); ok("not at night", R.offers().is_empty())
	WorldClock.set_t(floorf(WorldClock.t / 24.0) * 24.0 + 9.0)

func saving() -> void:
	SaveGame.path = "user://cargo_test.json"
	put(MangoTrade.SHADE); R.drive(R.offers()[0])
	var c := pl.car("lorry"); c.place(MangoTrade.SHADE + Vector2(60, 40), 1.0); ride(c)
	var st := SaveGame.capture(pl, main.hud.guide)
	ok("saved", SaveGame.write(st))
	SaveGame.new_game(); R.tick()
	ok("back from the save, still driving", SaveGame.restore(main, SaveGame.read()) and er.active() and er.d()["on"] == "lorry" and pl.car("lorry") != null and pl.on_moto and pl.veh.kind == "lorry" and er.d()["n"] == MangoRun.CARGO_N)
	var lost := st.duplicate(true); lost["cars"].erase("lorry")
	SaveGame.restore(main, lost); R.tick()
	ok("lorry missing in the save: it waits by the shade", pl.car("lorry") != null)
	var none := st.duplicate(true); none["life"].erase("errand")
	SaveGame.restore(main, none); R.tick()
	ok("no job: no lorry", pl.car("lorry") == null and not pl.on_moto)
	var bad := {"id": "mango", "i": 5, "by": 0, "pay": 1e9, "n": -3, "plot": 7, "on": "x", "steps": [{"x": 1, "z": 1, "r": 9, "to": "a", "fid": "b"}, {"x": 1, "z": 1, "r": 9, "to": "a", "fid": "b"}]}
	ok("a broken one is thrown away or repaired", Errands.fix(bad).is_empty())
	bad["i"] = 1; var f := Errands.fix(bad)
	ok("repaired", f["on"] == "buffalo" and f["n"] == 1 and f["pay"] == 2000 and f["plot"] == "")
	life.d()["errand"] = f; er.cancel()
	ok("and can be left", not er.active())
	SaveGame.erase(1)

## يسوق اللوري براهو ورا الدرب: بيمرّ؟ كم خبطة؟ وكم دقيقة؟
func _all_way(i: int) -> void:
	put(MangoTrade.SHADE); R.drive(R.offers()[i])
	var c := pl.car("lorry") as Car
	var w := RoadGraph.shared().path(WorldData, Vector2(c.position.x, c.position.z), R.way(i)[0])
	ride(c)
	var k := 0; var t := 0.0; var stuck := 0.0; var worst := 0.0; var last := c.position; var far := 0.0; var bad := []
	while t < 1500.0:
		var p := Vector2(c.position.x, c.position.z)
		if p.distance_to(R.way(i)[0]) < 40.0: break
		var look := 9.0 + absf(c.v) * 0.55
		while k < w.size() - 1 and w[k].distance_to(p) < look: k += 1
		var a := angle_difference(c.heading(), atan2(w[k].x - p.x, w[k].y - p.y))
		var gas := 1.0 if absf(a) < 0.25 else 0.45
		c.drive(1.0 / 30.0, gas if stuck < 1.5 else 0.0, 0.0 if stuck < 1.5 else 1.0, clampf(-a * 2.2, -1.0, 1.0) * (1.0 if stuck < 1.5 else -1.0))
		t += 1.0 / 30.0
		stuck = stuck + 1.0 / 30.0 if absf(c.v) < 0.8 or stuck > 1.5 else 0.0
		if stuck > 3.5: stuck = 0.0
		if stuck > 1.5 and stuck < 1.55: bad.append(p.round())
		worst = maxf(worst, WorldData.road_dist(p.x, p.y))
		far += c.position.distance_to(last)
		if int(far / 90.0) != int((far - c.position.distance_to(last)) / 90.0): main.world.load_around(p)
		last = c.position
	ok("the lorry drives all the way", Vector2(c.position.x, c.position.z).distance_to(R.way(i)[0]) < 41.0, "%.1f min, %.1f km, %.0f km/h, %d hard hits, off the road by %.0f m, stuck at %s" % [t / 60.0, far / 1000.0, far / t * 3.6, c.hits, worst, bad.slice(0, 8)])
	ok("not stuck", bad.size() < 4)
	pl.pos = c.position; ok("can hand it over", er.there() and er.block() == "")
