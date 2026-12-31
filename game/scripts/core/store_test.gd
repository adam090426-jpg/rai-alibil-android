extends Node
## فحص المخازن ومندوب التاجر (stores.gd، store_haul.gd):
## godot --headless --path game res://scripts/core/store_test.tscn -- --storetest --mobile --part=rules|ways|agent|crew [--store=id]
var _fails := 0
var main: Node
var life: Living
var S: Stores
var hud: Hud
var ripe := 0.0

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])
func put(p: Vector2) -> void: main.world.load_around(p); main.player.place_at(p.x, p.y); life.look()
func ticks(n := 6) -> void: for i in n: S.tick(0.25)
func pass_h(h: float) -> void:            # زمن بيمشي عادي (ما نوم)
	var end: float = WorldClock.t + h
	while WorldClock.t < end - 0.001: WorldClock.set_t(minf(end, WorldClock.t + 0.1)); S.tick(1.01)

func _ready() -> void:
	get_tree().create_timer(110.0).timeout.connect(func() -> void: print("STORETEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	life = main.life; S = life.stores; hud = main.hud
	WorldClock.frozen = false; WorldClock.running = false; WorldClock.set_process(false); main.set_process(false)
	SaveGame.new_game(); hud.start_game()
	for n: Node in [main.player, main.traffic, main.walkers, main.crew, life]: n.set_process(false)
	var t := 0.0
	while not Groves.season_at(t)["on"]: t += 2.0
	ripe = ceilf(t / 24.0) * 24.0 + 9.0
	match str(DebugShot.args.get("part", "rules")):
		"rules": places(); owning(); storing(); calling(); saving()
		"ways": ways()
		"agent": await agent()
		"crew": await crew()
	print("STORETEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)

# ------------------------------------------------------------------ العمال معاك في البوفالة
func crew() -> void:
	var tr := life.groves.trade
	WorldClock.set_t(ripe); WorldClock.rain = 0.0; life.d()["money"] = 50000
	var id := _grove()
	life.d()["groves"][id] = Groves.fix({id: {"kind": "land", "paid": 0, "since": 0.0, "bid": {}, "bid_day": 0}})[id]
	put(MangoTrade.SHADE + Vector2(0, 5))
	ok("no pickup, no ride", tr.ride(id, 10) != "", tr.ride(id, 10))
	if main.player.car("buffalo") == null: main.player.give_car("buffalo", Vector2.ZERO, 0.0)
	var c: Car = main.player.car("buffalo")
	c.position = Vector3(MangoTrade.SHADE.x + 300.0, 0, MangoTrade.SHADE.y); ok("the pickup must be near", tr.ride(id, 10) != "")
	c.position = Vector3(MangoTrade.SHADE.x + 12.0, 0, MangoTrade.SHADE.y + 10.0)
	ok("riding with you is cheaper", tr.ride_wage(id, 12) < tr.wage(id, 12) and tr.ride_wage(id, 12) > tr.ride_wage(id, 5), "%d, %d" % [tr.wage(id, 12), tr.ride_wage(id, 12)])
	life.buddy._save("with"); ok("with Bashir in front one seat less", tr.seats() == 11 and tr.ride(id, 12) != "", tr.ride(id, 12)); life.buddy._save("home")
	hud.open_life({"kind": "shade", "name": MangoTrade.SHADE_NAME, "pos": MangoTrade.SHADE}); hud.life_panel.show_tab("crew"); ok("the workers' page opens", hud.life_panel.visible); hud.life_panel.close()
	var m := life.money()
	ok("twelve get in", tr.ride(id, 12) == "" and life.errands.d()["id"] == "crew" and life.money() == m - tr.ride_wage(id, 12), str(life.errands.d().get("n")))
	life.gear.tick()
	var seen: int = c._cargo.get_children().reduce(func(a: int, n: Node) -> int: return a + (n as MultiMeshInstance3D).multimesh.instance_count, 0)
	ok("all twelve are seen in the pickup", seen == 12, str(seen))
	ok("they do not work yet", life.groves._page(id)["hire"] < 0.0)
	ok("no second crew meanwhile", tr.ride(id, 5) != "")
	var back := Errands.fix(JSON.parse_string(JSON.stringify(life.errands.d())))
	ok("saved and read back", back.get("n") == 12 and back["fee"] == life.errands.d()["fee"] and back["steps"][0]["cargo"] == "عمال 12", str(back.get("n")))
	ok("broken numbers are repaired", Errands.fix({"id": "crew", "i": 1, "by": 0, "pay": 0, "n": 99, "fee": -5, "steps": back["steps"]}).get("n") == 12)
	life.errands.cancel(); ok("left it: the whole wage comes back", life.money() == m and life.groves._page(id)["spent"] == 0 and not life.errands.active(), "%d %s" % [life.money() - m, str(life.d()["log"].slice(0, 3))])
	tr.ride(id, 10)
	put(Groves.board_at(id)); ok("on foot they do not get out", life.errands.there() and life.errands.block() != "", life.errands.block())
	c.position = main.player.pos; main.player.near_moto = true; main.player.veh = c; main.player.mount_t = 0.0; main.player.toggle_mount()
	WorldClock.set_t(WorldClock.t + 1.0); life.look(); life.errands.act()
	ok("they get out and start", not life.errands.active() and absf(life.groves._page(id)["hire"] - WorldClock.t) < 0.02 and life.groves._page(id)["team"] == 10)
	WorldClock.set_t(WorldClock.t + 3.0); ok("cartons are filling", life.groves.book(id)["stock"] > 60, str(life.groves.book(id)["stock"]))
	ok("the pickup takes 70 cartons", life.groves.run.load_sum(id)[0] == 70 or life.groves.book(id)["stock"] < 70, str(life.groves.run.load_sum(id)))

func places() -> void:
	var l := Stores.list()
	ok("eight warehouses of three sizes", l.size() == 8 and Stores.SIZES.keys().all(func(k: String) -> bool: return l.any(func(f: Dictionary) -> bool: return f["size"] == k)), str(l.size()))
	var bad := []; var small := []
	for f: Dictionary in l:
		var id: String = f["id"]
		if Stores.at(Stores.gate(f)) != id: bad.append(id)
		if Stores.slots(id).size() * StoreBuilder.PILE < Stores.cap(id): small.append([id, Stores.slots(id).size() * StoreBuilder.PILE, Stores.cap(id)])
		put(Stores.gate(f))
		for b: Array in f["blocks"]: _walk(f, b, bad)
	ok("the player can walk from the gate into every room", bad.is_empty(), str(bad))
	ok("the rooms hold what they say", small.is_empty(), str(small))

func _walk(f: Dictionary, b: Array, bad: Array) -> void:
		var p := Vector3(Stores.gate(f).x, 0, Stores.gate(f).y)     # بيمشي من الباب لجوه الأوضة
		var q := StoreBuilder.frame(b)
		var u: float = q[0] * (0.5 / StoreBuilder._doors(q[0]) - 0.5)
		var turn: float = q[2]
		var door := StoreBuilder.world(f, Vector2(float(b[0]) + u * cos(turn) + (q[1] * 0.5 + 0.8) * sin(turn), float(b[1]) - u * sin(turn) + (q[1] * 0.5 + 0.8) * cos(turn)))
		var inn := StoreBuilder.world(f, Vector2(float(b[0]) + u * cos(turn) + (q[1] * 0.5 - 1.0) * sin(turn), float(b[1]) - u * sin(turn) + (q[1] * 0.5 - 1.0) * cos(turn)))
		for to: Vector2 in [StoreBuilder.world(f, Vector2(float(f["gate"]), float(f["d"]) * 0.5 - 1.2)), door, inn]:
			for i in 400:
				var d := to - Vector2(p.x, p.z)
				if d.length() < 0.15: break
				d = d.limit_length(0.12)
				p = Collision.collide(p + Vector3(d.x, 0, d.y), 0.3)
			if Vector2(p.x, p.z).distance_to(to) > 0.5: bad.append("%s blocked at %s, wants %s" % [f["id"], Vector2(p.x, p.z), to]); break

func owning() -> void:
	var a: String = "store_market"; var b := "store_lorry"; var c := "store_orchard"; var e := "store_west"
	WorldClock.set_t(ripe)
	life.d()["money"] = 100000
	ok("not from far away", S.rent(a, 3) != "" and S.buy(a) != "")
	put(Stores.gate(Stores.of(a)))
	ok("the place opens its page", life.here.get("kind") == "store" and not life.here["own"], str(life.here))
	var m := life.money()
	ok("rent for three days", S.rent(a, 3) == "" and life.money() == m - Stores.rent_price(a, 3) and absf(Stores.days_left(a) - 3.0) < 0.01, str(Stores.mine()))
	ok("longer from far away", (func() -> bool: put(Vector2(-900, 900)); return S.rent(a, 6) == "").call() and absf(Stores.days_left(a) - 9.0) < 0.01)
	ok("a year is cheaper per day", Stores.rent_price(a, 12) < Stores.rent_price(a, 3) * 4)
	put(Stores.gate(Stores.of(b)))
	life.d()["money"] = 100
	ok("no money, no store", S.buy(b).begins_with("ناقصك") and not Stores.owned(b))
	life.d()["money"] = 200000
	ok("buying", S.buy(b) == "" and Stores.mine()[b]["kind"] == "own")
	ok("a rented one can be bought", (func() -> bool: put(Stores.gate(Stores.of(a))); return S.buy(a) == "").call() and Stores.mine()[a]["kind"] == "own")
	put(Stores.gate(Stores.of(c))); S.rent(c, 3)
	put(Stores.gate(Stores.of(e)))
	ok("three at most", S.rent(e, 3) != "" and Stores.mine().size() == 3)
	m = life.money()
	ok("selling gives less than the price", S.leave(a) == "" and life.money() - m == S.resale(a) and S.resale(a) < Stores.SIZES["house"]["buy"])
	S.put(c, 100)
	ok("not with cartons inside", S.leave(c) != "")
	pass_h(66.0); hud.guide.clear()
	ok("a warning before the rent ends", Stores.mine()[c]["warn"])
	m = life.money(); var n: int = Stores.mine()[c]["n"]
	life.d()["stores"]["offer"] = {}; life.d()["stores"]["deal"] = {}
	pass_h(8.0)
	ok("the rent ends, the broker pays for the rest", not Stores.owned(c) and n == 100 and life.money() > m, "%d" % (life.money() - m))
	life.d()["stores"] = Stores.blank()

func _grove() -> String:
	var l: Array = Groves.market().keys().filter(func(k: String) -> bool: return Groves.board_at(k).distance_to(Vector2(-1500, 1550)) < 900.0)
	l.sort_custom(func(x: String, y: String) -> bool: return Groves.size_of(x) > Groves.size_of(y))
	return l[0]

func storing() -> void:
	var a := "store_orchard"
	var big := ripe                          # موسم الصيف الكبير
	while not (Groves.season_at(big)["on"] and Groves.season_at(big)["big"]): big += 2.0
	big = ceilf(big / 24.0) * 24.0 + 9.0
	WorldClock.set_t(big); life.d()["money"] = 200000
	put(Stores.gate(Stores.of(a))); S.rent(a, 12)
	var g := _grove()
	life.d()["groves"][g] = Groves.fix({g: {"kind": "land", "paid": 0, "since": 0.0, "bid": {}, "bid_day": 0}})[g]
	var own: Dictionary = life.groves._page(g)
	own["hire"] = WorldClock.t - 30.0; own["team"] = 5; own["next"] = 1e6
	var stock: int = life.groves.book(g)["stock"]
	ok("a grove with cartons", stock > 100, "%s %d" % [g, stock])
	var q := S.hire_sum(g, a)
	var m := life.money()
	ok("a truck for hire", S.hire(g, a) == "" and life.money() == m - q[1] and life.groves.book(g)["stock"] == stock - q[0], str(q))
	ok("one at a time", S.hire(g, a) != "")
	ok("the store keeps room for it", S.coming(a) == q[0] and S.room(a) == Stores.cap(a) - q[0])
	var mv: Dictionary = Stores.st()["moves"][0]
	WorldClock.set_t(mv["t"] + 0.05)
	ok("the truck stands at the grove", MangoTrade.waiting(g))
	WorldClock.set_t(mv["at"] + 0.05); ticks()
	ok("the cartons arrive", Stores.mine()[a]["n"] == q[0] and Stores.st()["moves"].is_empty() and not MangoTrade.waiting(g), str(Stores.mine()))
	# بالبوفالة
	life.homes.buy_buffalo() if main.player.car("buffalo") == null else null
	var c: Car = main.player.car("buffalo")
	if c == null: main.player.give_car("buffalo", Vector2.ZERO, 0.0); c = main.player.car("buffalo")
	own["team"] = 20
	var gp := Groves.board_at(g)
	put(gp); c.position = Vector3(gp.x + 3, 0, gp.y)
	if life.groves.at(gp) != g: gp = Groves.trees(g).values()[0]; put(gp + Vector2(1.5, 0)); c.position = Vector3(gp.x + 3, 0, gp.y)
	var before: int = life.groves.book(g)["stock"]
	var why := S.load_up(g, a)
	ok("load the buffalo", why == "" and life.errands.d()["id"] == "stock" and life.groves.book(g)["stock"] <= before, "%s %d" % [why, before])
	if why == "":
		ok("saved and read back", Errands.fix(JSON.parse_string(JSON.stringify(life.errands.d())))["id"] == "stock")
		hud._to_phone(); hud.phone.open("job"); ok("the job page", true); hud.phone.close()
		var have: int = Stores.mine()[a]["n"]; var k: int = life.errands.d()["n"]
		put(Stores.gate(Stores.of(a)))
		main.player.veh = c; main.player.on_moto = true
		life.look()
		ok("unload at the store", life.errands.there() and life.errands.block() == "", life.errands.label())
		life.errands.act()
		ok("they are in the store", Stores.mine()[a]["n"] == have + k and not life.errands.active(), "%d + %d" % [have, k])
		main.player.on_moto = false
		c.position = Vector3(Stores.gate(Stores.of(a)).x + 3, 0, Stores.gate(Stores.of(a)).y)
		have = Stores.mine()[a]["n"]
		ok("load for the market", S.to_market(a) == "" and Stores.mine()[a]["n"] == have - 70 and life.errands.d()["id"] == "mango", str(life.errands.d().get("pay")))
		life.errands.cancel()
		ok("given back to the store", Stores.mine()[a]["n"] == have)
	WorldClock.set_t(big)
	var p0 := Stores.broker_price(a)
	var e := big
	while Groves.season_at(e)["on"]: e += 1.0
	WorldClock.set_t(e + 40.0); Stores.mine()[a]["age"] = WorldClock.t - 10.0
	var p1 := Stores.broker_price(a)
	Stores.mine()[a]["age"] = WorldClock.t - 160.0
	ok("dearer after the season, cheaper when old", p1 > p0 * 1.1 and Stores.broker_price(a) < p1 * 0.7, "%.1f %.1f %.1f" % [p0, p1, Stores.broker_price(a)])
	m = life.money(); Stores.mine()[a]["age"] = WorldClock.t - 170.0; Stores.mine()[a]["until"] = WorldClock.t + 100.0; ticks()
	ok("too old: the broker takes them", Stores.mine()[a]["n"] == 0 and life.money() > m)
	life.d()["stores"] = Stores.blank(); life.d()["groves"] = {}

func calling() -> void:
	var a := "store_lorry"
	WorldClock.set_t(ripe); life.d()["money"] = 200000
	put(Stores.gate(Stores.of(a))); S.buy(a); S.put(a, 1700)
	ok("trucks by cartons", Stores.trucks(200) == [["daffar", 200]] and Stores.trucks(900) == [["lorry", 650], ["daffar", 250]] and Stores.trucks(1950).size() == 3, "%s | %s | %s" % [Stores.trucks_text(200), Stores.trucks_text(900), Stores.trucks_text(1950)])
	pass_h(3.0)
	ok("a merchant calls", MangoTrade.calls() == [[a, "store"]], str(Stores.st()["offer"]))
	hud.open_call(a); ok("the call page", hud.phone.visible and hud.phone.app == "call"); hud.phone.close()
	var p: float = Stores.st()["offer"]["p"]
	S.more()
	ok("bargaining never goes down", Stores.st()["offer"]["p"] >= p)
	var o: Dictionary = Stores.st()["offer"].duplicate()
	ok("agreed", S.accept() == "" and Stores.deal()["n"] == o["n"] and Stores.deal()["sum"] == int(o["n"] * o["p"]), str(Stores.deal()))
	ok("those cartons are kept for them", Stores.stock(a) == 1700 - o["n"])
	ok("the store cannot be left", S.leave(a) != "")
	hud.phone.open("news"); hud.phone.go("job"); hud.phone.go("store", a); hud.phone.close()
	put(Vector2(-3500, -1500))
	var d := Stores.deal()
	_arrive(d)
	ok("they arrive and phone", d["leg"] == Stores.MEET and MangoTrade.calls() == [[a, "agent"]], str(d))
	hud.open_call(a); hud.phone.close()
	S.answer(false)
	ok("tomorrow", d["leg"] == Stores.WAIT and d["t"] > WorldClock.t and MangoTrade.calls().is_empty())
	_arrive(d)
	S.answer(true)
	ok("the way there is shown", hud.guide.has_dest)
	pass_h(10.5)
	ok("they wait, then try the next day", d["leg"] == Stores.WAIT and d["tries"] == 1, str(d))
	_arrive(d); pass_h(10.5)
	ok("then they go home and nothing is lost", Stores.deal().is_empty() and Stores.mine()[a]["n"] == 1700, str(Stores.mine()[a]))
	life.d()["stores"] = Stores.blank()

func _arrive(d: Dictionary) -> void: WorldClock.set_t(d["t"] + 0.05); ticks(400)

func saving() -> void:
	ok("an old save has none", Stores.fix(null) == Stores.blank())
	var s := Stores.blank()
	s["own"]["store_west"] = {"kind": "rent", "until": 500.0, "n": 99999, "age": 3.0, "paid": 5, "warn": false}
	s["own"]["store_fake"] = {"kind": "own"}
	s["deal"] = {"store": "store_west", "who": 1, "n": 300, "sum": 4000, "t": 9.0, "meet": 2, "leg": 5, "m": 40.5, "name": 1, "tries": 0, "ans": 1}
	s["moves"] = [{"g": "x", "s": "store_west", "n": 40, "t": 1.0, "at": 2.0, "got": false}, {"g": 5}]
	var f := Stores.fix(JSON.parse_string(JSON.stringify(s)))
	ok("clean after reading", f["own"].size() == 1 and f["own"]["store_west"]["n"] == 500 and f["deal"]["leg"] == Stores.READY and f["moves"].size() == 1, str(f["deal"]))
	ok("the same twice", JSON.stringify(Stores.fix(JSON.parse_string(JSON.stringify(f)))) == JSON.stringify(f))
	s["deal"]["store"] = "store_market"
	ok("a deal without its store goes", Stores.fix(JSON.parse_string(JSON.stringify(s)))["deal"].is_empty())

# ------------------------------------------------------------------ الدروب
func ways() -> void:
	var h := StoreHaul.new(main.traffic)
	var worst := 0; var bad := []
	for f: Dictionary in Stores.list():
		for k in 3:
			var d := {"store": f["id"], "who": k % 3, "n": [200, 900, 1950][k], "meet": Stores._pick_meet(f["id"], k / 3.0 + 0.01), "name": 0}
			h.plan(d)
			worst = maxi(worst, h.ms)
			var n := Stores.trucks(d["n"]).size()
			var g := Stores.gate(f)
			var at: Array = h.at(h.s_store - (n - 1) * StoreHaul.GAP * 0.5)
			var side: float = Vector2(-at[1].y, at[1].x).dot(g - at[0])
			var sharp := 0.0
			var q := h.start
			while q < h.s_store: sharp = maxf(sharp, absf((h.at(q)[1] as Vector2).angle_to(h.at(q + 3.0)[1]))); q += 3.0
			var on: float = WorldData.road_dist(h.meet_at.x, h.meet_at.y)
			print("  %s from %s: %d m to meet, %d m to store, %d m out | gate %.1f m %s | agent %.1f from the road | sharpest %.0f deg | %d ms" % [f["id"], Stores.MEETS[d["meet"]][0], h.s_meet - h.start, h.s_store - h.s_meet, h.cum[-1] - h.s_store, at[0].distance_to(g), "right" if side > 0 else "LEFT", on, rad_to_deg(sharp), h.ms])
			if at[0].distance_to(g) > 9.0 or h.s_store - h.s_meet < 60.0 or sharp > 2.4 or h.cum[-1] - h.s_store < 80.0: bad.append(f["id"] + "/" + Stores.MEETS[d["meet"]][0])
	ok("every store can be reached", bad.is_empty(), str(bad))
	ok("found quickly", worst < 400, "%d ms" % worst)

# ------------------------------------------------------------------ يوم كامل مع المندوب، واللاعب جنبهم
func agent() -> void:
	var a := str(DebugShot.args.get("store", "store_lorry"))
	WorldClock.set_t(ripe); life.d()["money"] = 200000
	put(Stores.gate(Stores.of(a))); S.buy(a); S.put(a, 1950 if Stores.cap(a) > 1950 else Stores.cap(a) - 20)
	var n := mini(int(DebugShot.args.get("n", 900)), Stores.mine()[a]["n"])
	life.d()["stores"]["deal"] = {"store": a, "who": 0, "n": n, "sum": n * 14, "t": WorldClock.t, "meet": Stores._pick_meet(a, float(DebugShot.args.get("h", 0.1))), "leg": 0, "m": 0.0, "name": 1, "tries": 0, "ans": 0}
	var d := Stores.deal()
	S.tick()
	var h := S.haul
	print("  meet at %s, %d m to the store" % [Stores.meet_name(d), h.s_store - h.s_meet])
	put(h.meet_at + (h.at(h.s_meet)[1] as Vector2) * -4.0)
	main.traffic._manage(main.traffic._at_player(), 0.4)
	var need := Stores.trucks(n).size()
	var sec := await _run(func() -> bool: return d["leg"] == Stores.MEET and h.cars.size() == need and h.cars.all(func(t: StoreHaul.Truck) -> bool: return t.b.v < 0.1), 150.0)
	ok("the trucks came and stopped", sec < 150.0, "%.0f s, %d trucks" % [sec, h.cars.size()])
	ok("the agent stands there", S._man != null and S._man_at.distance_to(h.meet_at) < 0.1, "%.1f m from the lead truck" % (h.lead().flat().distance_to(h.meet_at) if h.lead() else -1.0))
	var over := 0
	for t in h.cars: if t.b.flat().distance_to(h.at(h.s_meet - t.k * StoreHaul.GAP)[0]) > 13.0: over += 1
	ok("in a line at the side", over == 0, str(h.cars.map(func(t: StoreHaul.Truck) -> String: return "%s %.1f" % [t.b.kind, t.b.s - h.s_meet])))
	ok("the button", S.label().begins_with("كلّم"), S.label())
	life.look(); life.act()
	ok("they follow", d["leg"] == Stores.FOLLOW and hud.guide.has_dest)
	sec = await _run(func() -> bool: return d["leg"] == Stores.READY and h.cars.size() == need and h.cars.all(func(t: StoreHaul.Truck) -> bool: return t.b.v < 0.1), 420.0, true)
	print("  waited: ", _slow)
	ok("they reach the store", sec < 420.0, "%.0f s for %d m" % [sec, h.s_store - h.s_meet])
	put(Stores.gate(Stores.of(a), 3.0)); S.tick()
	ok("the button at the store", S.label().begins_with("افتح"), S.label())
	life.look(); life.act()
	var m := life.money()
	await _run(func() -> bool: return false, 12.0)
	var hands := 0
	for w in main.crew.guests: hands += w.hands.size()
	ok("porters at the gate", hands == need * 2 and main.crew._mm.values().size() > 0, "%d, truck %.2f full" % [hands, h.cars[0].b.load if not h.cars.is_empty() else -1.0])
	sec = await _run(func() -> bool: return Stores.deal().is_empty(), 90.0)
	ok("loaded and paid", sec < 90.0 and life.money() == m + n * 14 and Stores.mine()[a]["n"] == (1950 if Stores.cap(a) > 1950 else Stores.cap(a) - 20) - n, "%.0f s, %d" % [sec, life.money() - m])
	ok("no porters left", main.crew.guests.is_empty())
	sec = await _run(func() -> bool: return h.gone.is_empty(), 120.0)
	ok("they drive away", h.count() == 0 or h.gone.all(func(b: TrafficCar) -> bool: return b.flat().distance_to(main.traffic._at_player()) > 60.0), "%.0f s" % sec)

var _slow := {}                          # متر ← كم ثانية وقفو فيهو
## follow = اللاعب ماشي قدامهم في الدرب
func _run(done: Callable, most: float, follow := false) -> float:
	var t := 0.0; var k := 0
	while t < most:
		if done.call(): return t
		t += 1.0 / 20.0; k += 1
		main.traffic.tick(1.0 / 20.0)
		main.crew.tick(1.0 / 20.0) if main.crew.has_method("tick") else main.crew._process(1.0 / 20.0)
		if k % 5 == 0:
			S.tick(0.25)
			var h := S.haul
			if follow and h.lead() and h.lead().v < 0.5: var w := int(h.lead().s / 25.0) * 25; _slow[w] = _slow.get(w, 0.0) + 0.25
			if follow and k % 20 == 0 and h.lead():
				var p: Vector2 = h.at(minf(h.lead().s + 45.0, h.s_store))[0]
				if p.distance_to(life._here()) > 15.0: main.player.pos = Vector3(p.x + 3.0, WorldData.get_height(p.x, p.y), p.y)
		if k % 200 == 0: await get_tree().process_frame
	return most
