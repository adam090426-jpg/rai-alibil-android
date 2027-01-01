extends Node
## فحص شراء الجناين (groves.gd): godot --headless --path game res://scripts/core/grove_test.tscn -- --grovetest --mobile
## --write = يكتب data/groves.json من جديد. بصور (من غير headless): --out=بداية_الاسم
var _fails := 0
var main: Node
var life: Living
var G: Groves
var hud: Hud
var id := ""
var near := []
const YEAR := 288.0

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func put(p: Vector2) -> void: main.world.load_around(p); main.player.place_at(p.x, p.y); life.look()
func at(t: float) -> void: WorldClock.set_t(t); main.world.orchard.fruit.refresh(true)

func shot(n: String, wait := 25) -> void:
	if not DebugShot.args.has("out"): return
	for i in wait: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(DebugShot.args["out"]) + n + ".png")

func _ready() -> void:
	get_tree().create_timer(110.0).timeout.connect(func() -> void: print("GROVETEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	if DebugShot.args.has("write"):
		var f := FileAccess.open("res://data/groves.json", FileAccess.WRITE)
		var m := Groves.make_market()
		var rows: Array = m.keys().map(func(k: String) -> String: return "%s: %s" % [JSON.stringify(k), JSON.stringify(m[k])])
		f.store_string("{\n" + ",\n".join(rows) + "\n}\n"); f.close()
		print("WROTE ", m.size()); get_tree().quit(); return
	life = main.life; G = life.groves; hud = main.hud
	WorldClock.frozen = false; WorldClock.running = false; WorldClock.set_process(false); main.set_process(false)
	SaveGame.new_game(); hud.start_game()
	for n: Node in [main.player, main.traffic, main.walkers, main.crew, life]: n.set_process(false)
	plots()
	calendar()
	await buying()
	await harvest()
	await crop_only()
	await land_sale()
	ending()
	saving()
	more_land()
	print("GROVETEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)

func plots() -> void:
	var m := Groves.market()
	var t0 := Time.get_ticks_msec()
	var bad := 0; var sizes := []; var i := 0
	for k: String in m:
		sizes.append(Groves.price(k)); i += 1
		if i % 9 != 0: continue
		if Groves.trees(k).size() != int(m[k][0]) or Groves.gate(k).distance_to(Groves.board_at(k)) > 0.2: bad += 1; print("  ", k, m[k], Groves.trees(k).size(), Groves.gate(k))
	ok("the file of plots for sale matches the orchards", bad == 0 and m.size() > 40, "%d plots, %d checked, %.0f ms each" % [m.size(), i / 9, float(Time.get_ticks_msec() - t0) / (i / 9)])
	ok("prices", sizes.min() >= 20000 and sizes.max() <= 60000, "%d to %d" % [sizes.min(), sizes.max()])
	near = m.keys().filter(func(k: String) -> bool: return str(k).begins_with(str(OrchardOwners.at(-1700, 1650)["id"]).get_slice("/", 0)))
	ok("some are in the orchard beside the town", near.size() >= 3, str(near.size()))
	near.sort_custom(func(a: String, b: String) -> bool: return Groves.size_of(a) > Groves.size_of(b))
	id = near[0]
	put(Groves.board_at(id))
	var r: Rect2 = Groves.plot(id)["rect"]
	var real := {}
	for l: Array in main.world.orchard.mangoes.values(): for t: Array in l: if r.has_point(t[0]): real[Groves.key_of(r, t[0])] = t[0]
	var same := real.size() == Groves.trees(id).size()
	for k: int in real: if not Groves.trees(id).has(k) or Groves.trees(id)[k].distance_to(real[k]) > 0.01: same = false
	ok("the counted trees are the planted trees", same, "%d planted, %d counted" % [real.size(), Groves.trees(id).size()])

func calendar() -> void:
	var bad := 0; var on := [0, 0]; var ripe := [0, 0]
	for h in int(YEAR):
		at(h + 0.5)
		var s := Groves.season()
		var n: int = Groves.trees(id).values().filter(func(t: Vector2) -> bool: return Groves.ripe(t)).size()
		if s["on"]: on[1 if s["big"] else 0] += 1; ripe[1 if s["big"] else 0] = maxi(ripe[1 if s["big"] else 0], n)
		elif h > 8 and n > Groves.trees(id).size() * 0.3: bad += 1
		if s["on"] != (OrchardCrew.in_season(WorldClock.month) > 0.0 and s["u"] > Groves.OPEN) and absf(s["from"] - WorldClock.t) > 14.0 and absf(s["to"] - WorldClock.t) > 6.0: bad += 1; print("  ", h, s, " ", WorldClock.month, " ", n)
	ok("the picking season is when the fruit is ripe", bad == 0 and on[0] > 15 and on[1] > 40, "autumn %d h, summer %d h, most ripe trees %s, bad %d" % [on[0], on[1], ripe, bad])
	var cnt := {}
	for e: Dictionary in WorldData.planted: for k: String in Groves.market(): if k.begins_with(str(e["id"])): cnt[e["id"]] = cnt.get(e["id"], 0) + 1
	print("  ", cnt)
	at(YEAR * 2 + 10.0); var a := Groves.season(); at(YEAR * 3 + 10.0)
	ok("every season has its own number", Groves.season()["n"] == a["n"] + 2 and a["from"] > YEAR * 2, str(a))
	var c := float(Groves.crop(id, false)) / Groves.crop(id, true)
	ok("autumn gives about a fifth", c > 0.12 and c < 0.28, "%.2f, summer %d" % [c, Groves.crop(id, true)])
	ok("work hours", absf(Groves.work_hours(0.0, 24.0) - 8.3) < 0.01 and absf(Groves.work_hours(10.0, 16.0) - 2.7) < 0.01 and Groves.work_hours(19.0, 30.0) == 0.0)

func buying() -> void:
	at(104.0); put(Groves.board_at(id) + Vector2(1.5, 1.5))
	var tr := G.trade
	ok("at the board you talk to the owner", life.label == "كلّم صاحبها" and life.here["kind"] == "grove", life.label)
	ok("before the flowers only the land is sold", tr.can_buy(id, "crop") != "" and tr.can_buy(id, "land") == "", tr.can_buy(id, "crop"))
	life.d()["money"] = 50
	var cost := Groves.price(id)
	ok("not without the money, and no try is lost", not tr.bid(id, "land", cost)[0] and tr.talk(id, "land")["left"] == 3 and life.money() == 50, str(tr.bid(id, "land", cost)))
	life.d()["money"] = 100000
	life.act(); await shot("_sale")
	hud.life_panel._start(id, "land"); await shot("_land")
	var t := tr.talk(id, "land").duplicate()
	ok("the land costs its price", t["ask"] == cost and t["low"] < cost and t["low"] > cost * 0.8, str(t))
	var r := tr.bid(id, "land", int(cost * 0.3))
	ok("far too little is refused", not r[0] and tr.talk(id, "land")["ask"] == cost and tr.talk(id, "land")["left"] == 2, r[1])
	r = tr.bid(id, "land", t["low"] - 100)
	ok("a little less brings his price down", not r[0] and tr.talk(id, "land")["ask"] < cost and tr.talk(id, "land")["ask"] >= t["low"], r[1])
	hud.life_panel._say_n = t["low"]; hud.life_panel._offer(id); await shot("_own")
	ok("his lowest price is accepted", Groves.kind(id) == "land" and life.money() == 100000 - t["low"] and life.d()["log"][0]["n"] == -t["low"], hud.life_panel._note.text)
	ok("not twice", not tr.bid(id, "land", cost)[0] and life.money() == 100000 - t["low"])
	ok("the place has a new name", WorldData.place_name(main.player.pos.x, main.player.pos.z) == "جنينتك")
	ok("nothing to do before the season", tr.hire(id, 10) != "" and G.sell(id) != "" and G.pluck() == "", tr.hire(id, 10))
	hud.life_panel.show_tab("own"); hud.life_panel.page = 1; hud.life_panel.refresh(); await shot("_list")
	hud.life_panel.close()
	for i in 3: G._t = 0.0; G.tick()
	ok("the board changes", G._signs.has(id) and G._signs[id].get_meta("own") == "land", str(G._signs.size()))
	# آخر كلام
	var o: String = near[1]
	put(Groves.board_at(o)); life.d()["money"] = 100000
	for i in 3: tr.bid(o, "land", 1000)
	ok("after three tries only his price", not tr.bid(o, "land", tr.talk(o, "land")["low"])[0] and tr.talk(o, "land")["left"] == 0, tr.bid(o, "land", 1000)[1])
	at(WorldClock.t + 16.0); ok("at night he is at home", tr.can_buy(o, "land") != "", tr.can_buy(o, "land"))

func fruit_at(p: Vector2) -> int:
	var n := 0
	for mi: Node in get_tree().get_nodes_in_group(OrchardFruit.GROUP):
		if mi.get_meta("kind") != "hi": continue
		var b: PackedFloat32Array = mi.multimesh.buffer
		for i in b.size() / 20: if Vector2(b[i * 20 + 3] + mi.position.x, b[i * 20 + 11] + mi.position.z).distance_to(p) < 0.1 and absf(b[i * 20 + 5]) > 0.1: n += 1
	return n

func crews_mine() -> int: return main.crew.crews.filter(func(w: OrchardCrew.Crew) -> bool: return w.state != OrchardCrew.WATCH and G.at(w.tree) == id).size()

func harvest() -> void:
	var tr := G.trade
	at(150.0); var s := Groves.season(); at(floorf((s["from"] + 17.0) / 24.0) * 24.0 + 7.0); WorldClock.rain = 0.0
	s = Groves.season()
	ok("summer season is open", s["on"] and s["big"], str(s))
	life.d()["money"] = 5000
	main.crew.clear(); main.crew._plan()
	ok("no workers before you hire them", crews_mine() == 0)
	var k := -1
	for q: int in Groves.trees(id): if Groves.ripe(Groves.trees(id)[q]): k = q; break
	var tree: Vector2 = Groves.trees(id)[k]
	put(tree + Vector2(1.6, 0)); G._t = 0.0; G.tick(); life.look()
	ok("beside a ripe tree the button picks", life.label == "لقّط المانجو", life.label)
	while main.world.orchard.fruit._queue.size() > 0: await get_tree().process_frame
	var had := fruit_at(tree); var t := WorldClock.t; var rest := life.need("rest")
	life.act()
	var c := G.book(id); var one: int = c["hand"]
	ok("picked: 2 to 4 cartons, some time and rest", one >= 2 and one <= 4 and c["stock"] == one and WorldClock.t > t + 0.3 and life.need("rest") < rest, str(c))
	ok("the tree is bare now, others are not", had == 1 and fruit_at(tree) == 0 and Groves.bare(id, k) and G.ripe_near(life._here()) != k, "%d → %d" % [had, fruit_at(tree)])
	var v := G.value(id)
	ok("sold to the broker", G.sell(id) == "" and life.money() == 5000 + v and v >= one * 9 and v <= one * 11 and G.book(id)["stock"] == 0 and G.sell(id) != "", str(v))
	# ضل العمال
	ok("workers are hired only at their place", tr.hire(id, 10) != "", tr.hire(id, 10))
	put(MangoTrade.SHADE + Vector2(0, 6)); G.trade._place(); G.trade._place()
	ok("the workers' place", life.here["kind"] == "shade" and life.label == MangoTrade.SHADE_NAME and WorldData.place_name(main.player.pos.x, main.player.pos.z) == MangoTrade.SHADE_NAME and tr._folk_for == 3, "%s %d" % [life.label, tr._folk_for])
	var free := Collision.collide_wide(Vector3(MangoTrade.SHADE.x, 0, MangoTrade.SHADE.y), 6.0)
	ok("it stands on open ground", Vector2(free.x, free.z).distance_to(MangoTrade.SHADE) < 0.05 and WorldData.road_dist(MangoTrade.SHADE.x, MangoTrade.SHADE.y) > 9.0)
	await shot("_shade", 60)
	life.act(); await shot("_crew")
	ok("a bigger crew costs more and is faster", tr.wage(id, 15) > tr.wage(id, 10) and tr.reach(id, 5) <= tr.reach(id, 10), "%d %d %d" % [tr.wage(id, 5), tr.wage(id, 10), tr.wage(id, 15)])
	hud.life_panel.show_tab("broker"); await shot("_broker"); hud.life_panel.close()
	var cost := tr.wage(id, 10)
	ok("hired", tr.hire(id, 10) == "" and life.money() == 5000 + v - cost and tr.hire(id, 10) != "", "%d for %d cartons" % [cost, G.book(id)["left"]])
	put(Groves.plot(id)["rect"].get_center()); main.crew.clear(); main.crew._plan()
	ok("now a crew works there", crews_mine() > 0, str(crews_mine()))
	var mine: Array = main.traffic.haul.docks().filter(func(d: Array) -> bool: return MangoHaul._mine(d[0]))
	ok("no truck loads your cartons before a deal", mine.is_empty())
	at(WorldClock.t + 2.0); c = G.book(id)
	ok("they pick with the hours", c["men"] > 60 and c["men"] < 100 and c["busy"], str(c))
	hud.open_life(G.station(life._here())); await shot("_work"); hud.life_panel.close()
	while G.book(id)["busy"]: at(WorldClock.t + 2.0)
	at(floorf(WorldClock.t / 24.0) * 24.0 + 31.0); WorldClock.rain = 0.0; c = G.book(id)
	ok("the whole crop, never more", c["men"] + c["hand"] == c["crop"] and c["left"] == 0 and c["stock"] == c["crop"] - one, str(c))
	ok("the crop follows the luck of the season", c["crop"] == roundi(Groves.crop(id, true) * MangoTrade.luck(id, s["n"])), "%.2f" % MangoTrade.luck(id, s["n"]))
	main.crew.clear(); main.crew._plan()
	ok("the crew leaves when done", crews_mine() == 0)
	await trading(cost)

func trading(cost: int) -> void:
	var tr := G.trade
	ok("no call yet", MangoTrade.calls().is_empty())
	for i in 6: G._t = 0.0; G.tick(); at(WorldClock.t + 0.5); WorldClock.rain = 0.0
	ok("a merchant calls", MangoTrade.calls() == [[id, "offer"]] and hud._ring != null, str(Groves.mine()[id]["offer"]))
	hud._info_t = 0.0; hud._process(0.01)
	ok("the phone rings", hud.phone_btn.kind == "go" and hud.phone_btn.caption)
	hud.open_call(); await shot("_call")
	var o: Dictionary = Groves.mine()[id]["offer"]; var p0: float = o["p"]; var q := tr.offer_sum(id)
	ok("he pays more than the broker", p0 >= 13.0 and p0 <= 18.0 and q[1] > G.value(id) * q[0] / G.book(id)["stock"], "%s %.1f, %s, broker %d" % [MangoTrade.city(o), p0, str(q), G.value(id)])
	o["top"] = p0 + 1.0
	var a := tr.more(id); var b := tr.more(id)
	ok("asking for more once helps, then not", o["p"] == p0 + 1.0 and b.contains("آخر كلام"), a + " / " + b)
	tr.more(id)
	ok("the third time he hangs up", Groves.mine()[id]["offer"].is_empty() and G.book(id)["stock"] > 0)
	for i in 14: G._t = 0.0; G.tick(); if MangoTrade.calls().is_empty(): at(WorldClock.t + 0.5)
	ok("another one calls later", not MangoTrade.calls().is_empty())
	at(floorf(WorldClock.t / 24.0) * 24.0 + 15.1); WorldClock.rain = 0.0
	Groves.mine()[id]["offer"]["until"] = WorldClock.t + 3.0
	var m := life.money(); q = tr.offer_sum(id)
	put(Groves.plot(id)["rect"].get_center())
	ok("agreed: cartons go, money comes later", tr.accept(id) == "" and life.money() == m and Groves.mine()[id]["deal"]["sum"] == q[1] and tr.accept(id) != "", str(Groves.mine()[id]["deal"]))
	hud.life_panel.close(); hud.open_life(G.station(life._here())); await shot("_deal"); hud.life_panel.close()
	G._t = 0.0; G.tick(); ok("not paid before the truck", life.money() == m)
	at(Groves.mine()[id]["deal"]["t"] + 0.1); WorldClock.rain = 0.0
	main.crew.clear(); main.crew._plan()
	var mine: Array = main.traffic.haul.docks().filter(func(d: Array) -> bool: return MangoHaul._mine(d[0]))
	ok("now his truck may come to the porters", not mine.is_empty() and MangoTrade.waiting(id), "%d docks" % mine.size())
	if not mine.is_empty():
		var tk: Variant = null; var at_crew: OrchardCrew.Crew = null; var tries := 0
		while tk == null and tries < 12:
			tries += 1
			var steps := 0
			if main.traffic.haul.spawn(true, "truck"): while steps < 80 and not main.traffic._work(): steps += 1
			main.traffic._job = []
			for d: Array in mine: if is_instance_valid(d[0].truck) and not d[0].truck.is_queued_for_deletion(): tk = d[0].truck; at_crew = d[0]
		ok("the truck stands at your orchard", tk != null, "%d tries" % tries)
		if tk != null:
			G._t = 0.0; G.tick(); ok("not paid while it loads", life.money() == m)
			var side: Vector2 = tk.flat() + (at_crew.stack - tk.flat()).rotated(1.1).normalized() * 9.0
			main.player.place_at(side.x, side.y); await shot("_truck", 40)
			tk.load = 1.0
	else: at(WorldClock.t + 3.0)
	G._t = 0.0; G.tick()
	ok("loaded: the money is still in the agent's hand", life.money() == m and Groves.mine()[id]["deal"].get("full", false))
	put(tr.spot(id)); tr.act()
	ok("paid by hand, once", life.money() == m + q[1] and Groves.mine()[id]["deal"].is_empty(), str(q))
	tr.act(); G._t = 0.0; G.tick(); ok("once only", life.money() == m + q[1], "%d %s" % [life.money() - m - q[1], str(life.d()["log"].slice(0, 2))])
	var net: int = Groves.mine()[id]["got"] - Groves.mine()[id]["spent"]
	print("  season: got %d, workers %d, net %d, land %d" % [Groves.mine()[id]["got"], cost, net, Groves.price(id)])
	ok("the land pays back in some years, not one", net * 3 < Groves.price(id) and net * 14 > Groves.price(id), "%.1f years" % (float(Groves.price(id)) / net))
	# بعيد: ما في قروش بتجي براها
	Groves.mine()[id]["deal"] = {"who": 1, "n": 5, "sum": 70, "t": WorldClock.t + 1.0}
	put(Vector2(-900, 1500)); at(WorldClock.t + 1.1); m = life.money(); G._t = 0.0; G.tick()
	ok("far away no money comes by itself", life.money() == m and not Groves.mine()[id]["deal"].is_empty())
	Groves.mine()[id]["deal"] = {}

func tick_on() -> void: G._t = 0.0; G.tick()

func crop_only() -> void:
	var tr := G.trade
	var o: String = near[2]
	at(150.0 + YEAR); var s := Groves.season(); at(s["flower"] + 1.0); at(floorf(WorldClock.t / 24.0) * 24.0 + 32.0); s = Groves.season()
	put(Groves.board_at(o) + Vector2(1.0, 1.0)); life.d()["money"] = 20000
	var early := tr.talk(o, "crop").duplicate()
	ok("in flower the crop is for sale", tr.can_buy(o, "crop") == "" and not s["on"], str(early))
	life.act(); await shot("_offer")
	hud.life_panel._start(o, "crop"); await shot("_haggle"); hud.life_panel.close()
	at(floorf((s["from"] + 26.0) / 24.0) * 24.0 + 8.0); WorldClock.rain = 0.0
	var late := tr.talk(o, "crop").duplicate()
	print("  crop of %d trees: early %s, ripe %s, luck %.2f, %s" % [Groves.size_of(o), early, late, MangoTrade.luck(o, s["n"]), MangoTrade.look_of(o, Groves.season())])
	var m := life.money()
	ok("bought the crop at his price", tr.bid(o, "crop", late["ask"])[0] and Groves.kind(o) == "crop" and life.money() == m - late["ask"])
	ok("the land is still his", WorldData.place_name(main.player.pos.x, main.player.pos.z) != "جنينتك" and tr.sell_land(o, true) != "")
	put(MangoTrade.SHADE + Vector2(0, 5)); m = life.money(); var w := tr.wage(o, 15)
	ok("workers for the crop", tr.hire(o, 15) == "" and life.money() == m - w, str(w))
	at(Groves.season()["to"] - 0.6); tick_on(); m = life.money(); var st: int = G.book(o)["stock"]
	at(Groves.season()["to"] + 2.0); tick_on()
	ok("after the season it goes back, the cartons are sold", not Groves.owned(o) and life.money() == m and Stores.due() > 0 and st > 0, "%d cartons, %d" % [st, Stores.due()])
	tick_on(); ok("the land plot stays yours", Groves.kind(id) == "land")
	# ربح وخسارة: كل القطع، 6 مواسم، سعر صاحبها، 10 عمال، تاجر متوسط
	var win := 0; var all := 0; var best := -INF; var worst := INF
	for q: String in Groves.market():
		for y in 6:
			var est := float(Groves.crop(q, true)); var k := MangoTrade.luck(q, y * 2)
			var paid := est * MangoTrade.PRICE * 0.67 * lerpf(1.0, k, 0.3) * 1.05
			var net := (est * k * (MangoTrade.PRICE - 2.0) - paid) / (est * MangoTrade.PRICE)
			all += 1; win += 1 if net > 0 else 0; best = maxf(best, net); worst = minf(worst, net)
	var a := []; for y in 200: a.append(MangoTrade.luck(id, y))
	ok("luck changes from season to season", a.max() > 1.25 and a.min() < 0.7 and absf(a[0] - a[1]) + absf(a[1] - a[2]) + absf(a[2] - a[3]) > 0.1)
	ok("the crop may win or lose", win > all * 0.6 and win < all * 0.92 and worst < 0.0, "%d%% win, best %+.0f%%, worst %+.0f%% of the expected sale" % [100 * win / all, best * 100, worst * 100])

func land_sale() -> void:
	var tr := G.trade
	var g: Dictionary = Groves.mine()[id]
	g["since"] = 0.0
	var n := 0
	for i in 60:
		at(floorf(WorldClock.t / 24.0) * 24.0 + 34.0); tr._bids(id, g)
		if not g["bid"].is_empty(): n += 1; break
	ok("someone wants the land", n == 1 and g["bid"]["p"] >= Groves.price(id) * 0.84 and g["bid"]["p"] <= Groves.price(id) * 1.26, str(g["bid"]))
	hud.open_call(); await shot("_bid")
	ok("the call opens in the phone", hud.phone.visible and hud.phone.app == "call" and hud.phone._call == [id, "bid"], str(hud.phone._call)); hud.phone.close()
	var keep := g.duplicate(true)
	var m := life.money(); var p: int = g["bid"]["p"]
	ok("sold to him", tr.sell_land(id, false) == "" and life.money() >= m + p and not Groves.owned(id), "%d of %d" % [p, Groves.price(id)])
	keep["bid"] = {}; life.d()["groves"][id] = keep; m = life.money()
	ok("not without an offer; the broker always buys, for less", tr.sell_land(id, false) != "" and tr.sell_land(id, true) == "" and life.money() - m < Groves.price(id) * 0.87, str(life.money() - m))
	life.d()["groves"][id] = keep

func ending() -> void:
	at(150.0 + YEAR * 3); at(floorf((Groves.season()["from"] + 17.0) / 24.0) * 24.0 + 8.0); WorldClock.rain = 0.0
	tick_on(); tick_on()
	var c := G.book(id)
	ok("next year the trees are full again", c["left"] == c["crop"] and not Groves.bare(id, Groves.trees(id).keys()[0]) and c["stock"] == 0, str(c))
	put(MangoTrade.SHADE); life.d()["money"] = 5000; ok("hired again", G.trade.hire(id, 10) == "")
	var m := life.money()
	at(Groves.season()["to"] + 30.0)
	tick_on()
	var got := Stores.due(); tick_on()
	ok("what is left after the season is sold by the broker, once, and he keeps the money", got > 500 and Stores.due() == got and life.money() == m, "%d" % got)
	tick_on()
	put(MangoTrade.SHADE + Vector2(0, 3)); at(floorf(WorldClock.t / 24.0) * 24.0 + 33.0); G.trade.act(); G.trade.act()
	ok("he hands it over once", life.money() - m == got and Stores.due() == 0)
	var worst := 0
	put(Groves.board_at(id)); for i in 6: tick_on()
	for i in 8:
		var u := Time.get_ticks_usec(); G._seasons(); G.trade.tick(); var u1 := Time.get_ticks_usec(); G.dress(); var u2 := Time.get_ticks_usec(); G._boards(); var u3 := Time.get_ticks_usec(); worst = maxi(worst, u3 - u)
		if i in [0, 5]: print("  seasons+trade %d dress %d boards %d us" % [u1 - u, u2 - u1, u3 - u2])
	ok("cheap", worst < 6000, "%.1f ms" % (worst / 1000.0))

## 5 من كل نوع، وكل موسم بيخلص بيزيد 2
func more_land() -> void:
	var l: Dictionary = life.d()
	l["groves"] = {}; l["grove_done"] = 0; l["grove_last"] = -1
	at(150.0 + YEAR * 6); at(Groves.season()["from"] + 26.0)
	var ids: Array = Groves.market().keys()
	for i in 5: l["groves"].merge(Groves.fix({ids[i]: {"kind": "crop", "season": Groves.season()["n"], "paid": 100}}))
	ok("five at the start", Groves.limit() == 5 and Groves.have("crop") == 5 and Groves.have("land") == 0, Groves.limit_text())
	var land := Groves.fix({ids[5]: {"kind": "land"}}); l["groves"].merge(land)
	tick_on(); at(Groves.season()["to"] + 30.0); tick_on(); tick_on()
	ok("one season done: seven, once for all the orchards", Groves.limit() == 7 and l["grove_done"] == 1, "%d %d" % [Groves.limit(), l["grove_done"]])
	l["grove_done"] = 50
	ok("never more than fifteen", Groves.limit() == 15)
	l["grove_done"] = 2
	var many := {}
	for i in 9: many[ids[i]] = {"kind": "land", "season": -1}
	ok("nine orchards come back from a save", Groves.fix(many).size() == 9)

func saving() -> void:
	at(150.0 + YEAR * 4); at(Groves.season()["from"] + 26.0); tick_on()
	for q: int in Groves.trees(id):
		var tree: Vector2 = Groves.trees(id)[q]
		if Groves.ripe(tree): main.player.place_at(tree.x + 1.0, tree.y); G.pluck(); break
	Groves.mine()[id]["offer"] = {"who": 2, "p": 15.5, "top": 16.0, "tries": 1, "until": WorldClock.t + 2.0}
	Groves.mine()[id]["deal"] = {"who": 0, "n": 12, "sum": 160, "t": WorldClock.t + 2.0}
	var h: int = Groves.mine()[id]["hand"]
	SaveGame.path = "user://grove_test.json"
	var before := JSON.stringify(Groves.mine())
	var st := SaveGame.capture(main.player, hud.guide)
	ok("saved", SaveGame.write(st))
	SaveGame.new_game(); life.d()
	ok("a new journey owns no orchard", Groves.mine().is_empty() and not Groves.owned(id))
	ok("comes back", SaveGame.restore(main, SaveGame.read()) and Groves.owned(id) and h > 0 and G.book(id)["hand"] == h and Groves.mine()[id]["deal"]["sum"] == 160 and Groves.mine()[id]["offer"]["p"] == 15.5, "%s | %s" % [before, JSON.stringify(life.d()["groves"])])
	SaveGame.erase(1)
	var old := st.duplicate(true); old["life"].erase("groves")
	ok("an old save works", SaveGame.restore(main, old) and life.d()["groves"].is_empty())
	var f := Groves.fix({id: {"season": "x", "cut": [1e9, "a", null], "hand": -4, "hire": [], "sold": 3, "team": 99, "offer": {"who": 9, "p": 1, "top": 1, "tries": 0, "until": 1}, "deal": {"n": 3}, "bid": 7}, near[1]: {"kind": "crop", "season": -1}, "no/1/2": {}, 4: {}, "x": 3})
	ok("a broken save is repaired", f.keys() == [id] and f[id]["cut"] == [] and f[id]["hand"] == 0 and f[id]["hire"] == -1.0 and f[id]["team"] == 10 and f[id]["kind"] == "land" and f[id]["offer"].is_empty() and f[id]["deal"].is_empty() and f[id]["bid"].is_empty() and Groves.fix([1]).is_empty(), str(f))
