extends Node
## فحص أصحاب الجناين وعمال الموسم: godot --headless --path game res://scripts/core/crew_test.tscn -- --crewtest --mobile
var _fails := 0
var main: Node
func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func at(month: float, hour: float, day := 0) -> void:
	WorldClock.month = month; WorldClock.hour = hour; WorldClock.day = day; WorldClock.rain = 0.0

## طواقم جديدة حوالين النقطة دي (زي نقل مفاجئ)
func fresh(p: Vector2) -> Array:
	main.player.pos = Vector3(p.x, WorldData.get_height(p.x, p.y), p.y)
	main.crew.clear(); main.crew._plan()
	return main.crew.crews

func _ready() -> void:
	get_tree().create_timer(100.0).timeout.connect(func() -> void: print("CREWTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	SaveGame.new_game(); main.hud.start_game()
	for n: Node in [main, main.player, main.traffic, main.walkers, main.crew, main.life]: n.set_process(false)
	WorldClock.running = false; WorldClock.set_process(false)
	owners()
	var here := Vector2(-1945, 1500)
	main.world.load_around(here)
	await get_tree().process_frame
	times(here)
	await people(here)
	print("CREWTEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)

func owners() -> void:
	var W := WorldData
	var seen := {}; var fams := {}; var bad := 0; var sale := 0; var far := 0; var same := 0; var two := 0; var houses := {}
	for e: Dictionary in W.planted:
		var bb: Rect2 = e["bb"]
		for i in range(floori(bb.position.x / OrchardOwners.PLOT), floori(bb.end.x / OrchardOwners.PLOT) + 1):
			for j in range(floori(bb.position.y / OrchardOwners.PLOT), floori(bb.end.y / OrchardOwners.PLOT) + 1):
				var mid := (Vector2(i, j) + Vector2.ONE * 0.5) * OrchardOwners.PLOT
				var o := OrchardOwners.at(mid.x, mid.y)
				if o.is_empty() or not str(o["id"]).begins_with(e["id"]): continue      # المستطيلات متداخلة: كل جنينة بتعد قطعها
				if houses.get(o["family"], o["yard"]) != o["yard"]: two += 1
				houses[o["family"]] = o["yard"]
				if seen.has(o["id"]): bad += 1
				seen[o["id"]] = o; fams[o["family"]] = fams.get(o["family"], 0) + 1
				var next := str(OrchardOwners.at(mid.x + 9.0, mid.y - 7.0).get("id", o["id"]))
				if next != o["id"] and next.begins_with(e["id"]): bad += 1
				if not Homes.of_plot(o["yard"]).is_empty() or W.plots[o["yard"] * 6 + 5] < 0.0: sale += 1
				if not W.districts.any(func(d: Dictionary) -> bool: return W.rect_sd(o["home"].x, o["home"].y, d["rect"]) < 25.0): far += 1
				if OrchardOwners.of(e["id"], i + 1, j)["family"] == o["family"]: same += 1
	ok("every plot has one owner", seen.size() > 250 and bad == 0, "%d plots, %d families" % [seen.size(), fams.size()])
	ok("owners live in real yards of the town", far == 0 and sale == 0, "outside %d, for sale %d" % [far, sale])
	ok("one family, one house", two == 0, str(two))
	ok("neighbours are different families", same < seen.size() * 0.03, str(same))
	ok("no orchard, no owner", OrchardOwners.at(W.market["x"], W.market["z"]).is_empty())

func times(p: Vector2) -> void:
	var C: OrchardCrew = main.crew
	var n := {}
	for q: Array in [["april", 4.0, 9.0], ["noon", 4.0, 13.0], ["night", 4.0, 21.0], ["winter", 0.5, 9.0], ["autumn", 8.4, 9.0]]:
		at(q[1], q[2])
		var work := 0; var watch := 0
		for d in 6:
			WorldClock.day = d
			for w: OrchardCrew.Crew in fresh(p + Vector2(d * 25.0, d * 15.0)): if w.state == OrchardCrew.WATCH: watch += 1
			else: work += 1
			if q[0] == "noon" and C.crews.any(func(w: OrchardCrew.Crew) -> bool: return w.state == OrchardCrew.WORK): work = -99
		n[q[0]] = [work, watch]
	ok("crews in April", n["april"][0] >= 9, str(n))
	ok("rest at noon, nobody at night", n["noon"][0] >= 9 and n["night"] == [0, 0])
	ok("winter: only a keeper here and there", n["winter"][0] == 0 and n["winter"][1] > 0 and n["winter"][1] <= 12)
	ok("autumn: some, fewer than April", n["autumn"][0] > 0 and n["autumn"][0] <= n["april"][0] * 0.75)
	at(4.0, 9.0); WorldClock.rain = 0.8
	ok("rain: nobody", fresh(p).is_empty()); WorldClock.rain = 0.0
	var a := fresh(p).map(func(w: OrchardCrew.Crew) -> Vector2: return w.c); var b := fresh(p).map(func(w: OrchardCrew.Crew) -> Vector2: return w.c)
	WorldClock.day = 1
	ok("same day same place, next day another tree", a == b and a != fresh(p).map(func(w: OrchardCrew.Crew) -> Vector2: return w.c))

func people(p: Vector2) -> void:
	var C: OrchardCrew = main.crew
	var tier := Quality.tier
	var stuck := 0; var trunk := 0; var close := 0; var all := 0; var unripe := 0; var over := 0
	for d in 10:
		at(4.0, 9.0, d)
		for w: OrchardCrew.Crew in fresh(p + Vector2(d * 31.0 - 150.0, d * 17.0 - 60.0)):
			if w.state != OrchardCrew.WORK: continue
			if not (OrchardFruit.state(w.tree, 4.0)["stage"] in ["ripe", "falling"]): unripe += 1
			for i in w.hands.size():
				var h := w.hands[i]
				all += 1
				if h.lift < 1.0 and OrchardCrew._blocked(h.p, 0.2): stuck += 1
				if not h.way.is_empty():
					for s in 8: if OrchardCrew._blocked((h.way[0] as Vector2).lerp(h.way[1], s / 7.0), 0.15): trunk += 1; break
				for j in i: if h.p.distance_to(w.hands[j].p) < 0.45 and h.lift < 1.0: close += 1
		if C.crews.size() > OrchardCrew.MAX[tier]: over += 1
	ok("they work under ripe trees", unripe == 0)
	ok("nobody inside a trunk or a wall", stuck == 0 and trunk == 0, "%d people, stuck %d, paths %d" % [all, stuck, trunk])
	ok("nobody stands in another", close <= 1, str(close)); ok("not more crews than the level allows", over == 0)
	at(4.0, 9.0, 0)
	var w: OrchardCrew.Crew = fresh(p)[0]
	var g: OrchardCrew.Hand = w.hands.filter(func(h: OrchardCrew.Hand) -> bool: return not h.way.is_empty())[0]
	var trips := 0; var was := g.to_heap; var wrong := 0
	main.player.pos = Vector3(w.c.x + 14.0, 0, w.c.y)
	var t0 := Time.get_ticks_usec()
	for i in 1800:
		C._t = 1.0; C.tick(1.0 / 30.0)
		if g.to_heap != was: was = g.to_heap; trips += 1
		if (g.load == 3) != g.to_heap: wrong += 1
	var us := (Time.get_ticks_usec() - t0) / 1800.0
	ok("she carries full baskets to the heap and comes back empty", trips >= 3 and wrong == 0, "%d trips in a minute" % trips)
	ok("cheap", us < 900.0, "%.0f us a frame, %d crews" % [us, C.crews.size()])
	# ما بيختفو قدام عينك
	main.player.cam.global_position = Vector3(w.c.x + 12.0, WorldData.get_height(w.c.x, w.c.y) + 2.0, w.c.y); main.player.cam.look_at(Vector3(w.c.x, WorldData.get_height(w.c.x, w.c.y) + 1.0, w.c.y))
	await get_tree().process_frame
	C._last = Vector2(main.player.pos.x, main.player.pos.z)
	WorldClock.hour = 13.0; C._plan()
	ok("nothing changes before your eyes", C.crews.has(w) and w.state == OrchardCrew.WORK)
	main.player.cam.look_at(Vector3(w.c.x + 40.0, main.player.cam.global_position.y, w.c.y)); main.player.pos.x = w.c.x + 20.0; main.player.cam.global_position.x = w.c.x + 20.0
	C._plan()
	ok("behind your back they go to rest", not C.crews.has(w))
	at(4.0, 9.0, 0); w = fresh(p)[0]
	var q := C.push(Vector3(w.c.x + 0.1, 0, w.c.y), 0.35); var h0: OrchardCrew.Hand = w.hands[0]; var q2 := C.push(Vector3(h0.p.x + 0.05, 0, h0.p.y), 0.35)
	ok("you do not walk through the heap or a person", Vector2(q.x, q.z).distance_to(w.c) > 1.0 and Vector2(q2.x, q2.z).distance_to(h0.p) > 0.55)
	main.player.pos = Vector3(w.c.x + 4.0, 0, w.c.y); C._hello(Vector2(w.c.x + 4.0, w.c.y))
	ok("they tell you whose orchard it is, once", C.told.size() == 1)
