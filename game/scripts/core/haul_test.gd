extends Node
## فحص شحن المانجو (mango_haul.gd): godot --headless --path game res://scripts/core/haul_test.tscn -- --haultest --mobile --seed=12
var _fails := 0
var main: Node
var T: Traffic
var H: MangoHaul
func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func at(month: float, hour: float, day := 1) -> void:
	WorldClock.month = month; WorldClock.hour = hour; WorldClock.day = day; WorldClock.rain = 0.0

func go(p: Vector2, off := Vector2.ZERO) -> void:
	main.world.load_around(p)
	main.player.pos = Vector3(p.x, WorldData.get_height(p.x, p.y), p.y)
	main.crew.clear(); main.crew._plan(); T.clear(); T._scan(p)
	main.player.pos += Vector3(off.x, 0, off.y)
	main.player.cam.global_position = main.player.pos + Vector3(0, 3, 6)

func mango() -> Array: return T.bikes.filter(func(b: TrafficBike) -> bool: return b is TrafficCar and b.load >= 0.0)
func sum(d: Dictionary) -> int:
	var n := 0
	for k: String in d: n += d[k]
	return n

func _ready() -> void:
	get_tree().create_timer(110.0).timeout.connect(func() -> void: print("HAULTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	SaveGame.new_game(); main.hud.start_game()
	T = main.traffic; H = T.haul
	for n: Node in [main, main.player, T, main.walkers, main.crew, main.life]: n.set_process(false)
	WorldClock.running = false; WorldClock.set_process(false)
	roads()
	await season()
	await loading()
	print("HAULTEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)

func roads() -> void:
	var out := 0; var market := 0; var bad := 0
	for t: Array in H._trips:
		var a := H.G.get_point_position(t[0][0]); var b := H.G.get_point_position(t[0][-1])
		market += 1 if t[1] else 0
		out += 0 if t[1] else 1
		if t[1] and b.distance_to(Vector2(WorldData.market["x"], WorldData.market["z"])) > 200.0: bad += 1
		if not t[1] and WorldData.in_play(b.x, b.y): bad += 1
		if not H.all.any(func(o: MangoHaul.Orchard) -> bool: return MangoHaul.GATES[o.id][0][1].distance_to(a) < 20.0): bad += 1
	ok("every trip: orchard gate to the edge of the map, or to the market", bad == 0 and out >= 10 and market == 2, "%d out, %d market" % [out, market])
	var gap := 0.0; var wet := 0
	for id: String in MangoHaul.GATES:
		for g: Array in MangoHaul.GATES[id]:
			gap = maxf(gap, g[0].distance_to(g[1]))
			for i in 20:
				var p: Vector2 = g[0].lerp(g[1], i / 19.0)
				if WorldData.khor_dist(p.x, p.y) < 12.0 or OrchardCrew._blocked(p, 1.3): wet += 1
	ok("the way from the orchard to the road is short and dry", gap < 260.0 and wet == 0, "%.0f m, bad %d" % [gap, wet])
	ok("quick to prepare", H.ms < 350, "%d ms" % H.ms)

func season() -> void:
	var tier := Quality.tier
	var here := Vector2(-1700, 1650)
	at(4.0, 9.0); go(here); await get_tree().process_frame
	ok("summer: a lorry is wanted beside the crews", H.docks().size() > 0 and T.wanted().get("truck", 0) >= 1, str(T.wanted()))
	var over := 0
	for q in 4:
		Quality.tier = q
		for p: Vector2 in [here, Vector2(-1560, 2950), Vector2(WorldData.market["x"], WorldData.market["z"])]:
			T._scan(p)
			for h in range(6, 20): WorldClock.hour = h; if sum(T.wanted()) > roundi(Traffic.MAX[q] * GraphicsSettings.crowd_k()): over += 1
	Quality.tier = tier
	ok("never more vehicles than the level allows", over == 0, str(over))
	var none := 0
	for q: Array in [[0.5, 9.0, 0.0], [6.5, 9.0, 0.0], [10.5, 9.0, 0.0], [4.0, 9.0, 0.8]]:
		at(q[0], q[1]); WorldClock.rain = q[2]; go(here)
		var w := {"car": 2}; H.tweak(w, 12)
		if w != {"car": 2} or H.spawn(true, "truck"): none += 1
	ok("no mango vehicles out of season or in the rain", none == 0)
	at(4.0, 22.0); go(here)
	ok("nobody loads at night", H.docks().is_empty()); at(4.0, 13.0); go(here); ok("nor during the noon rest", H.docks().is_empty())
	var n := [0, 0]
	for i in 2:
		for d in 40:
			for h in range(7, 18): at([4.0, 8.5][i], h, d); if MangoHaul._luck(0): n[i] += 1
	ok("September has about a fifth of the vehicles", n[1] > n[0] * 0.13 and n[1] < n[0] * 0.27, str(n))

func loading() -> void:
	var seen := {}; var hit := 0; var steps := 0; var full := 0; var early := 0; var left := 0; var carried := 0; var worst := 0; var far := 0.0; var bent := 0
	for q: Array in [[Vector2(-1700, 1650), 9.0], [Vector2(-3500, 440), 8.0], [Vector2(-7540, -5820), 10.0]]:
		at(4.0, q[1]); go(q[0], Vector2(9, 13)); await get_tree().process_frame
		var mine := {}
		for i in 3600:
			var u := Time.get_ticks_usec(); T.tick(0.05); main.crew.tick(0.05); worst = maxi(worst, Time.get_ticks_usec() - u)
			if i % 60 == 0: await get_tree().process_frame
			for b: TrafficCar in mango():
				if not mine.has(b): mine[b] = [b.load, false, b.kind]; seen[b.kind] = seen.get(b.kind, 0) + 1
				if b.busy: mine[b][1] = true
				if b.busy and b.v > 0.3: early += 1
				if b.load < 1.0 and b.load > 0.0 and not b.busy and b.v > 0.6: early += 1
				if mine[b][1] and b.load >= 1.0 and b.v > 1.0 and mine[b].size() < 4: mine[b].append(1); full += 1
				if i % 10 == 0:
					steps += 1
					var at2 := Collision.collide(Vector3(b.position.x, 0, b.position.z), 0.9)
					if Vector2(at2.x - b.position.x, at2.z - b.position.z).length() > 0.25: hit += 1
			for w: OrchardCrew.Crew in main.crew.crews:
				for h: OrchardCrew.Hand in w.hands: if h.key == "porter" and h.load == 4: carried += 1; if h.p.distance_to(w.stack) > 40.0: far += 1.0
		for b: Variant in mine: if not is_instance_valid(b): left += 1
	ok("lorries and small carts come, load and drive off full", full >= 5 and left >= 3, "%s, full %d, gone %d" % [seen, full, left])
	ok("both kinds: big ones and karo/tuktuk", (seen.has("lorry") or seen.has("daffar")) and (seen.has("karo") or seen.has("trike") or seen.has("rickshaw")), str(seen))
	ok("they stand still while loading and leave only when full", early == 0, str(early))
	ok("they do not drive through trees", hit < steps * 0.01, "%d of %d" % [hit, steps])
	ok("the porters carry the cartons", carried > 200 and far == 0.0, str(carried))
	ok("cheap", worst < 40000, "worst tick %.1f ms" % (worst / 1000.0))
	# المليانة في الشارع والفاضية، والكارو ماشي السوق بس
	var on_way: PackedInt64Array = H._trips.filter(func(t: Array) -> bool: return t[1])[1][0]
	at(4.0, 9.0); go(H.G.get_point_position(on_way[24])); var a := {}; var wrong := 0
	for i in 300:
		T._job = []
		var c: String = ["truck", "karo", "trike"][i % 3]
		if H._road_trip(false, c, "lorry" if c == "truck" else c):
			var m: float = T._job[6]["load"]
			a["%s %.0f" % [c, m]] = a.get("%s %.0f" % [c, m], 0) + 1
			if c != "truck" and m < 1.0: wrong += 1
	T._job = []
	ok("on the road: full ones leaving, empty ones coming, small ones only full to the market", wrong == 0 and a.has("truck 1") and a.has("truck 0") and (a.has("karo 1") or a.has("trike 1")), str(a))
