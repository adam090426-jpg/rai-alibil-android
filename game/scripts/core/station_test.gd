extends Node
## فحص المواقف التلاتة والركوب والسفر: godot --headless --path game res://scripts/core/station_test.tscn -- --stationtest --mobile   (بصور من غير headless: --out=بداية_الاسم)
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
	main.world.load_around(p); pl.place_at(p.x, p.y); life.look()
func hour(h: float, day := 1) -> void: WorldClock.set_t(day * 24.0 + h); life._last = WorldClock.t
func at(s: Dictionary, a: float, b: float) -> Vector2:
	var c := cos(float(s["ry"])); var n := sin(float(s["ry"]))
	return Vector2(s["x"] + a * c + b * n, s["z"] - a * n + b * c)
func fits(t: String) -> bool: return hud.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x <= 668.0

func _ready() -> void:
	get_tree().create_timer(160.0).timeout.connect(func() -> void: print("STATIONTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud
	WorldClock.frozen = false; main.set_process(false); WorldClock.running = false
	SaveGame.new_game(); hud.start_game(); pl.set_process(false); life.set_process(false); hud.guide.set_process(false)
	hour(9.0)
	var ri := life.rides
	ok("three stations", WorldData.stations.size() == 3)
	# --- الأرض: مستوية، نصها فاضي، والحاجات ما راكبة في بعض
	for s: Dictionary in WorldData.stations:
		to(at(s, 0, 0))
		var lo := 1e9; var hi := -1e9
		for i in 9: for j in 5:
			var p := at(s, (i / 8.0 - 0.5) * float(s["w"]), (j / 4.0 - 0.5) * float(s["d"]))
			var y := WorldData.get_height(p.x, p.y); lo = minf(lo, y); hi = maxf(hi, y)
		ok(s["id"] + ": level ground", hi - lo < 0.6, "%.2f m" % (hi - lo))
		var c := at(s, 0, 0)
		ok(s["id"] + ": the middle is free", Collision.collide(Vector3(c.x, 0, c.y), 0.9).distance_to(Vector3(c.x, 0, c.y)) < 0.01)
		ok(s["id"] + ": name", WorldData.place_name(c.x, c.y) == s["name"], WorldData.place_name(c.x, c.y))
		var bad := ""
		var list: Array = StationYard.PARK[s["use"]]
		for q: Array in list:
			var b: Array = StationYard.BODY[q[0]]
			if absf(q[1]) + b[0] > float(s["w"]) * 0.5 or absf(q[2]) + b[1] > float(s["d"]) * 0.5: bad += "%s out; " % q[0]
			var road := at(s, q[1], float(q[2]) + b[1])
			if WorldData.road_dist(road.x, road.y) < 3.0: bad += "%s near road; " % q[0]
			for o: Array in list: if o != q and absf(o[1] - q[1]) < b[0] + StationYard.BODY[o[0]][0] + 0.7 and absf(o[2] - q[2]) < 4.0: bad += "%s/%s; " % [q[0], o[0]]
			var in_it := at(s, q[1], q[2]); if Collision.collide(Vector3(in_it.x, 0, in_it.y), 0.3).distance_to(Vector3(in_it.x, 0, in_it.y)) < 0.05: bad += "%s not solid; " % q[0]
		ok(s["id"] + ": vehicles parked well", bad == "", bad)
		# من الشارع لنص الموقف على الرجلين
		var walk := at(s, 0.6, float(s["d"]) * 0.5 + 3.0); var v := (c - walk).normalized() * 0.2; var p3 := Vector3(walk.x, 0, walk.y)
		for i in 400:
			if Vector2(p3.x, p3.z).distance_to(c) < 0.5: break
			p3 = Collision.collide(p3 + Vector3(v.x, 0, v.y), 0.35); v = (c - Vector2(p3.x, p3.z)).normalized() * 0.2
		ok(s["id"] + ": you can walk in from the street", Vector2(p3.x, p3.z).distance_to(c) < 0.6)
		life.look()
		if s["use"] == "bus": ok("bus station: no ride for the player", life.label != "اركب" and Stations.here(c).is_empty(), life.label)
		else: ok(s["id"] + ": the button", life.label == "اركب" and life.here["kind"] == "yard_" + s["use"], life.label)
		ok(s["id"] + ": in the places list", WorldData.start_places().any(func(e: Dictionary) -> bool: return e["id"] == s["id"]))
	# --- الأماكن والأسعار
	for use: String in ["near", "far"]:
		var pls := ri.places(use)
		ok(use + ": places", pls.size() >= 4, ", ".join(pls.map(func(o: Dictionary) -> String: return "%s %.1f" % [o["name"], o["m"] / 1000.0])))
		var bad := ""
		for way: String in Stations.WAYS:
			if Stations.WAYS[way]["use"] != use: continue
			for o: Dictionary in pls:
				var t := "%s • %s • %s" % [o["name"], UiKit.dist(o["m"]), Stations.time_text(Stations.hours(way, o["m"]))]
				if not fits(t): bad += t + " | "
				if Stations.fare(way, o["m"]) >= Living.pay_for(o["m"]): bad += "%s costs more than a delivery pays; " % way
			print("    %s: %s" % [way, ", ".join(pls.map(func(o: Dictionary) -> String: return "%d (%s)" % [Stations.fare(way, o["m"]), Stations.time_text(Stations.hours(way, o["m"]))]))])
		ok(use + ": texts fit, a ride is cheaper than what a delivery pays", bad == "", bad)
	ok("the two lists do not repeat", ri.places("near").all(func(o: Dictionary) -> bool: return not ri.places("far").any(func(q: Dictionary) -> bool: return q["id"] == o["id"])))
	var all := ri.places("near") + ri.places("far")
	ok("every village and camp can be reached", WorldData.start_places().all(func(e: Dictionary) -> bool: return not e["group"] in ["village", "camp"] or all.any(func(o: Dictionary) -> bool: return o["pos"].distance_to(e["pos"]) < 31.0)))
	# --- الموانع
	var near := Stations.yard("near")
	to(at(near, 0, 0))
	var o: Dictionary = ri.places("near")[0]
	var m0 := life.money()
	life.d()["money"] = 1; ok("no money", ri.block("rickshaw", Stations.fare("rickshaw", o["m"])).begins_with("ناقصك")); life.d()["money"] = m0
	hour(23.0); ok("closed at night", ri.block("rickshaw", 5).contains("بتطلع"), ri.block("rickshaw", 5)); hour(9.0)
	ok("only from its own station", ri.block("lorry", 5) == "تعال الموقف أول" and ri.block("karo", 5) == "")
	# --- ركشة للبيت
	hud.open_life(life.here); await get_tree().process_frame
	ok("the panel opens on the rides", hud.life_panel.visible and hud.life_panel.tab == "w_rickshaw", hud.life_panel.tab)
	await shot("near")
	hud.life_panel.close()
	var t0: float = WorldClock.t; var food := life.need("food")
	await ri.ride("rickshaw", o)
	ok("rickshaw: you get there, you pay, the clock moves", life._here().distance_to(o["pos"]) < 40.0 and life.money() == m0 - Stations.fare("rickshaw", o["m"]) and absf(WorldClock.t - t0 - Stations.hours("rickshaw", o["m"])) < 0.05 and life.need("food") < food, "%s, %.1f h, %d" % [o["name"], WorldClock.t - t0, life.money()])
	ok("standing free", Collision.collide(pl.pos, 0.3).distance_to(pl.pos) < 0.05)
	# --- كارو بالأمانة
	hour(9.0, 2); to(at(near, 0, 0))
	var vil: Dictionary = ri.places("near").filter(func(q: Dictionary) -> bool: return str(q["id"]).begins_with("village_"))[0]
	life.accept({"what": "شوال سكر", "to": vil["name"], "id": vil["id"], "x": vil["pos"].x, "z": vil["pos"].y, "m": vil["m"], "pay": Living.pay_for(vil["m"])})
	var first: Dictionary = ri.places("near")[0]
	ok("what you carry comes first", first["id"] == vil["id"] and str(first["name"]).begins_with("أمانتك"), first["name"])
	m0 = life.money()
	await ri.ride("karo", first)
	life.look()
	ok("karo: the goods arrive with you", not life.job().is_empty() and life.at_goal() and life.label == "سلّم الأمانة", life.label)
	life.act(); ok("and pay more than the ride", life.job().is_empty() and life.money() > m0, "%d -> %d" % [m0, life.money()])
	# --- لوري وعربية
	var far := Stations.yard("far")
	hour(8.0, 3); to(at(far, 0, 0))
	hud.open_life(life.here); await get_tree().process_frame
	await shot("far")
	var rows := hud.life_panel._body.get_child_count()
	hud.life_panel.page = 1; hud.life_panel.refresh(); ok("the second page", hud.life_panel._body.get_child_count() >= 2, "%d then %d" % [rows, hud.life_panel._body.get_child_count()])
	hud.life_panel.close()
	var last: Dictionary = ri.places("far")[-1]
	await ri.ride("lorry", last)
	ok("lorry: the farthest place", life._here().distance_to(last["pos"]) < 45.0, "%s %.1f km, now %s" % [last["name"], last["m"] / 1000.0, WorldClock.clock_text()])
	hour(8.0, 4); to(at(far, 0, 0))
	pl.near_moto = true; pl.mount_t = 0.0; pl.veh = pl.fleet[0]; pl.toggle_mount(); pl.mount_t = 0.0
	ok("not while driving", pl.on_moto and ri.block("car", 5) == "انزل أول")
	pl.veh.v = 0.0; pl.toggle_mount(); pl.mount_t = 0.0; pl.near_moto = false
	await _buses()
	# --- الخريطة
	ok("map mark", MapMarks.LEGEND[7][0] == "bus" and RoundBtn.NAMES.has("bus"))
	if DebugShot.args.has("out"):
		hud.open_map(); hud.big.c = Vector2(-880, 1500); hud.big.ppm = 0.6; hud.big.refresh(); await shot("map")
	print("STATIONTEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)

# ------------------------------------------------------------------ الباصات (actors/bus_line.gd)
const DT := 1.0 / 30.0
func _buses() -> void:
	var tr: Traffic = main.traffic; var wk: Walkers = main.walkers; var B := tr.buses
	tr.set_process(false); wk.set_process(false)
	ok("bus roads", B._road.size() == 4 and B._road.values().all(func(l: Array) -> bool: return l.size() == 3 and RoadGraph.length(l[0]) > 9000.0))
	var bad := ""
	for bay in BusLine.DAY.size():                       # الجدول: طالع وراجع بنفس المخرج، والمحل ما فيهو بصين
		var day: Array = BusLine.DAY[bay]
		if day.size() % 2: bad += "%d odd; " % bay
		for i in range(1, day.size()):
			if day[i][0] - day[i - 1][0] < 1.0: bad += "%d/%d too soon; " % [bay, i]
			if i % 2 == 1 and day[i][1] != day[i - 1][1]: bad += "%d/%d comes back from another side; " % [bay, i]
	ok("timetable", bad == "", bad)
	ok("someone is always parked", range(4, 24).all(func(h: int) -> bool: return range(4).any(func(b: int) -> bool: return BusLine.past(b, h + 0.5) % 2 == 0)))
	bad = ""
	for bay in 4: for e in 2: for out: bool in [true, false]:      # الخط كلو برّه الحيطان والأعمدة
		var l := B.line(bay, e, out)
		var t := TrafficCar.new(1, "bus"); add_child(t); t.set_line(l[0], l[1], l[2], 3.0)
		to(at(Stations.yard("bus"), 0, 0))
		var s: float = 3.0 if out else l[4] - 110.0
		while s < (110.0 if out else l[4]):
			t.s = s; t._seg = t._find(s); s += 1.5
			var p := t.pose(t.s)
			for k: float in [-0.8, 0.0, 0.8]:
				var q: Vector2 = p[0] + p[1] * t.half_len * k; var w := Collision.collide(Vector3(q.x, 0, q.y), 1.25)
				if absf(w.x - q.x) + absf(w.z - q.y) > 0.05: bad += "%d/%d/%s %s; " % [bay, e, out, B.loc(q).round()]
		t.queue_free()
	ok("buses clear every wall and post", bad == "", bad.left(200))
	for a: Array in [["out", 9.5], ["in", 13.0], ["out", 14.0], ["in", 17.5]]:
		await _watch(a[0], a[1])
	tr.set_process(true); wk.set_process(true)

## دقيقتين تقريباً قبل الميعاد لحدي ما البص يطلع (أو يقيف وينزلو الناس). اللاعب واقف في نص الموقف
func _watch(what: String, h: float) -> void:
	var tr: Traffic = main.traffic; var wk: Walkers = main.walkers; var B := tr.buses
	hour(h - 0.84, 6); to(at(Stations.yard("bus"), 0, 0)); tr.clear(); wk.clear(); B.off = 0; B.on = 0
	var t := 0.0; var jump := 0.0; var touch := 0; var near := 1e9; var seen := {}; var most := 0; var got := 0; var last := {}; var done := false; var far := 0.0; var walked := 0; var mv := 0; var who := {}
	while t < 240.0 and not done:
		t += DT; WorldClock.t += DT / 60.0 * WorldClock.rate(WorldClock.hour); WorldClock.refresh(); life._last = WorldClock.t
		tr.tick(DT); wk.tick(DT)
		most = maxi(most, B.list.size()); mv = maxi(mv, B.moving())
		walked = maxi(walked, wk.list.filter(func(w: Walkers.Walker) -> bool: return w.why == "bus").size())
		for r: BusLine.Run in B.list:
			var id := r.b.get_instance_id()
			if last.has(id): jump = maxf(jump, r.b.flat().distance_to(last[id]))
			last[id] = r.b.flat()
			seen[r.b.state] = true
			near = minf(near, TrafficBike.apart(r.b.flat(), r.b.forward(), r.b.half_len, r.b.wide, TrafficBike.solids[0][0], r.b.forward(), 0.35, 0.35))
			for o in tr.bikes: if o != r.b and TrafficBike.apart(r.b.flat(), r.b.forward(), r.b.half_len, r.b.wide, o.flat(), o.forward(), o.half_len, o.wide) < 0.0: touch += 1; who["%s %s+%s %s half %.1f thru %.0f/%.0f wedged %.0f/%.0f jam %s/%s side %.1f/%.1f" % [r.b.flat().round(), r.b.state, o.kind, o.flat().round(), r.b.half_here(), r.b.thru, o.thru, r.b.wedged, o.wedged, r.b.jam.kind if is_instance_valid(r.b.jam) else "-", o.jam.kind if is_instance_valid(o.jam) else "-", r.b.side, o.side]] = true
			if what == "out" and r.b.state == "out" and r.i < 9: far = maxf(far, r.b.s)
		if int(t / DT) % 60 == 0: await get_tree().process_frame
		if what == "out": done = far > 90.0
		elif seen.has("in") and B.off > 0: got += 1; done = got > 40.0 / DT
	var n := "%s %.1f" % [what, h]
	if what == "out": ok(n + ": the bus leaves for the road", far > 90.0 and B.on > 0, "%.0f s, %.0f m, called %d, most walking %d" % [t, far, B.on, walked])
	else: ok(n + ": the bus comes back and people get off", seen.has("in") and B.off > 0 and walked > 0, "%.0f s, off %d, most walking %d" % [t, B.off, walked])
	ok(n + ": no jumps, no touching, never on the player", jump < 2.8 and touch == 0 and near > 0.0, "jump %.2f m, touch %d, nearest %.1f m, buses %d (%d moving) %s" % [jump, touch, near, most, mv, " ".join(who.keys().slice(0, 3))])
