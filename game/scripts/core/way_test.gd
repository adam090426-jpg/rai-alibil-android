extends "res://scripts/core/buddy_test.gd"
## الدرب والبوابات والخريطة، ورجوع بشير من أي مكان:
## godot --headless --path game res://scripts/core/way_test.tscn -- --waytest --mobile [--part=roads|gates|home]
## مع --shots=مجلد ومن غير --headless بيصوّر الخريطة الصغيرة.
var W := WorldData
var w: WayFinder

func _ready() -> void:
	if DebugShot.args.is_empty(): DebugShot.args["waytest"] = "1"
	get_tree().create_timer(150.0).timeout.connect(func() -> void: print("WAYTEST TIMEOUT"); get_tree().quit(2))
	SaveGame.path = "user://way_test.json"
	for n in range(1, SaveGame.SLOTS + 1): SaveGame.erase(n)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud; herd = main.herd; b = life.buddy; o = main.folk.find("bashir")
	SaveGame.new_game(); hud.start_game()
	for n: Node in [pl, life, main, main.folk, hud.guide]: n.set_process(false)
	WorldClock.running = false; WorldClock.set_t(34.0)
	var part: String = DebugShot.args.get("part", "")
	w = WayFinder.shared(true)
	print("ways: %d points, %d ms" % [w.road_of.size(), w.ms])
	if part in ["", "roads"]: await roads()
	if part in ["", "gates"]: await gates()
	if part in ["", "map"]: await map()
	if part in ["", "home"]: await home()
	print("WAYTEST DONE  fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)

func _along(p: PackedVector2Array, s: float) -> Vector2:
	for i in range(1, p.size()):
		var d := p[i].distance_to(p[i - 1])
		if s <= d: return p[i - 1].lerp(p[i], s / maxf(d, 0.001))
		s -= d
	return p[-1]

func plot(j: int) -> Vector2: return Vector2(W.plots[j * 6], W.plots[j * 6 + 1])

# ------------------------------------------------------------------ الدروب
func roads() -> void:
	var g: NavGuide = hud.guide
	var R := RandomNumberGenerator.new(); R.seed = int(DebugShot.args.get("seed", "9"))
	var P := []
	for s: Dictionary in W.start_places(): P.append(s["pos"])
	for h: Dictionary in Homes.LIST: P.append(Vector2(h["x"], h["z"]))
	for i in 60: P.append(plot(R.randi() % W.plot_count))
	var cut := 0; var n := 0; var ends := 0; var turns := 0; var wrong := 0; var us := 0; var top := 0; var more := 0.0; var less := 0.0
	for i in 160:
		var a: Vector2 = P[R.randi() % P.size()]; var z: Vector2 = P[R.randi() % P.size()]
		if a == z: continue
		n += 1
		pl.pos = Vector3(a.x, 0, a.y)
		g.set_dest(z, "x")
		var t := Time.get_ticks_usec(); w.find(a, g.goal); t = Time.get_ticks_usec() - t; us += t; top = maxi(top, t)
		var ya := WayFinder.yard(a)
		var len := g.total()
		var s := 0.0
		var bad := 0
		while s < len:
			var y := WayFinder.yard(g.point_at(s))
			if y >= 0 and y != ya and y != WayFinder.MARKET:
				var r := WayFinder.rect(y); var l := WayFinder._local(r, g.point_at(s))
				if minf(r[2] - absf(l.x), r[3] - absf(l.y)) > 0.2: bad += 1                # جوه فعلاً، ما ماشي جنب الحيطة
			s += 1.5
		if bad > 1: cut += 1; print("   through yards: %s > %s" % [a, z])
		var gate := WayFinder.yard(z)
		if g.at_gate() and not WayFinder.gates(gate).any(func(e: Array) -> bool: return (e[0] as Vector2).distance_to(g.stop) < 0.1): ends += 1
		s = 0.0
		while s < len - 40.0:
			g.at = s; g._find_turn()
			if g.turn != 0 and g.turn_m <= 16.0:
				turns += 1
				var c := s + g.turn_m
				var an := (g.point_at(c - 6.0) - g.point_at(c - 26.0)).angle_to(g.point_at(c + 26.0) - g.point_at(c + 6.0))
				if s > 12.0 and (absf(an) < 0.3 or signf(an) != g.turn): wrong += 1
				s += 40.0
			else: s += 4.0
		var out: Vector2 = a if ya < 0 or gate == ya else g.route[2]      # القديم كان بيطلع من الحيطة: بنقارن من قدام الباب
		len -= 0.0 if out == a else g.cum[2]
		var old := RoadGraph.shared().path(W, out, g.stop)
		less += maxf(0.0, RoadGraph.length(old) - len)
		# القديم أقصر؟ مسموح بس لو كان بيقطع حيشان
		var through := 0
		for k in int(RoadGraph.length(old) / 3.0):
			var y := WayFinder.yard(_along(old, k * 3.0))
			if y >= 0 and y != ya and y != gate and y != WayFinder.MARKET: through += 1
		if through < 2 and len > RoadGraph.length(old) * 1.05 + 40.0: more += 1.0; print("   long way: %s > %s, %.0f m, the old one %.0f m" % [a, z, len, RoadGraph.length(old)])
	ok("no route goes through anyone's yard", cut == 0, "%d of %d" % [cut, n])
	ok("a walled place ends at its gate", ends == 0)
	ok("right and left are told correctly", wrong == 0, "%d of %d turns" % [wrong, turns])
	ok("the short way, across the open bush too", more == 0.0, "%.1f km shorter than before" % (less / 1000.0))
	ok("worked out quickly", us / 1000.0 / n < 40.0, "%.1f ms a route, top %.1f ms" % [us / 1000.0 / n, top / 1000.0])
	# يمين ولا شمال من وشّك: درب معروف بيلف شرق وانت ماشي جنوب = شمالك
	g.route = PackedVector2Array([Vector2(0, 0), Vector2(0, 60), Vector2(80, 60)]); g.cum = PackedFloat32Array([0, 60, 140]); g.at = 20.0
	g._find_turn(); ok("walking south, a road to the east is on your left", g.turn == -1)
	g.clear()

# ------------------------------------------------------------------ البوابات
func gates() -> void:
	var g: NavGuide = hud.guide
	var list := [WayFinder.MARKET]
	for i in W.facilities.size(): list.append(WayFinder.FACILITY + i)
	for i in W.sports_fields.size(): list.append(WayFinder.FIELD + i)
	for h: Dictionary in Homes.LIST: list.append(Homes.plot_of(h["id"]))
	var R := RandomNumberGenerator.new(); R.seed = 3
	for i in 24: list.append(R.randi() % W.plot_count)
	var shut := 0
	if DebugShot.args.has("half"): list = range(int(DebugShot.args["half"]) - 1, list.size(), 2).map(func(i: int) -> int: return list[i])      # نصين: كل واحد في تشغيلة
	for id: int in list:
		var r := WayFinder.rect(id)
		for e: Array in WayFinder.gates(id):
			main.world.load_around(e[0])
			if int(W.plots[id * 6 + 5]) == 4 if id < WayFinder.MARKET else false: continue       # صف دكاكين: ما عندو باب
			var f := FootWay.new(); f.plan(e[0], e[1])
			while not f.take(): await get_tree().process_frame
			var len := RoadGraph.length(PackedVector2Array([e[0]] + f.path))
			if not f.whole or len > 9.0: shut += 1; print("   gate shut: %d %s local %s, whole %s, %.1f m" % [id, "" if id < WayFinder.FACILITY or id >= WayFinder.FIELD else W.facilities[id - WayFinder.FACILITY]["name"], WayFinder._local(r, e[0]), f.whole, len])
	ok("every gate the guide points at is really open", shut == 0, "%d places" % list.size())
	# الوصول: قدام البوابة، ما ورا الحيطة
	var hosp: Dictionary = W.facilities.filter(func(f: Dictionary) -> bool: return f["id"] == "hospital")[0]
	var c := Vector2(hosp["x"], hosp["z"])
	var got := [""]
	g.arrived.connect(func(n: String) -> void: got[0] = n)
	put(Vector2(-916, 1560)); g.set_dest(c, hosp["name"])
	ok("the hospital: to its gate", g.title() == "بوابة " + hosp["name"] and g.stop.distance_to(WayFinder.gates(WayFinder.yard(c))[0][0]) < 0.1)
	var back := WayFinder._world(WayFinder.rect(WayFinder.yard(c)), Vector2(0, -float(hosp["d"]) * 0.5 - 4.0))
	pl.pos = Vector3(back.x, 0, back.y); g.step(0.2); ok("behind its wall is not arriving", got[0] == "")
	pl.pos = Vector3(g.stop.x, 0, g.stop.y); g.step(0.2); ok("at the gate is", got[0] == hosp["name"] and not g.has_dest)
	# جمل جوه حوش: الدرب بيدخل من الباب
	var j := Homes.plot_of("west")
	g.set_dest(plot(j) + Vector2(1, 1), "جمل", true)
	ok("something inside a yard: in through the gate", g.stop.distance_to(g.dest) < 0.1 and WayFinder.clear(g.route[-3], g.route[-4], -1) and g.route[-3].distance_to(WayFinder.gates(j)[0][0]) < 0.1)
	# مكان قرية: ما باب بيت زول
	for s: Dictionary in W.start_places(): if s["group"] == "village": g.set_dest(s["pos"], s["name"]); if g.at_gate(): ok("a village is not someone's door", false, s["name"])
	g.clear()

# ------------------------------------------------------------------ الخريطة الصغيرة
func map() -> void:
	put(Vector2(-1000, 300)); hud.close_map()
	var worst := 0.0
	var arrow := 0.0
	var mid := Vector2.ONE * Hud.MAP_S * 0.5
	for i in 16:
		pl.yaw = i * TAU / 16.0 + 0.1; pl.heading = pl.yaw + PI
		pl.pos += Vector3(7, 0, 5)
		hud._update_map()
		var ahead := Vector2(pl.pos.x, pl.pos.z) + Vector2(sin(pl.heading), cos(pl.heading)) * 100.0
		# نفس حساب الرسم: من متر لبكسل في طبقة الشوارع، وبعدها لفّة الطبقة
		var q: Vector2 = hud.map_world.get_transform() * (hud.map_world.size * 0.5 + (ahead - hud._map_c) * hud._map_drawn) - mid
		worst = maxf(worst, absf(q.angle_to(Vector2.UP))); arrow = maxf(arrow, absf(wrapf(hud.map_arrow.rotation, -PI, PI)))
		ok("where you face is up, %d" % i, q.length() > 40.0, "") if q.length() <= 40.0 else null
	ok("what is ahead of you is always up on the small map", worst < 0.02 and arrow < 0.02, "%.3f, arrow %.3f" % [worst, arrow])
	hud.toggle_map(); hud._update_map(); ok("the big map keeps north up", hud.map_world.rotation == 0.0 and not hud.map_north.visible); hud.close_map()
	if DebugShot.args.has("shots"):
		WorldClock.set_t(24.0 + 10.0)
		pl.set_process(true); hud.guide.set_process(true)
		var hosp: Dictionary = W.facilities.filter(func(f: Dictionary) -> bool: return f["id"] == "hospital")[0]
		for q: Array in [["market", Vector2(-1000, 1640), 0.4], ["market2", Vector2(-1000, 1640), 2.0], ["market3", Vector2(-1000, 1640), 3.6], ["gate", Vector2.INF, 0.0]]:
			hud.guide.set_dest(Vector2(hosp["x"], hosp["z"]), hosp["name"])
			var at: Vector2 = q[1] if q[1] != Vector2.INF else hud.guide.point_at(hud.guide.total() - 30.0)
			main.world.load_around(at); pl.place_at(at.x, at.y); pl.yaw = q[2]
			if q[1] == Vector2.INF: var to: Vector2 = hud.guide.stop - at; pl.yaw = atan2(to.x, to.y) + PI
			pl.heading = pl.yaw + PI; hud.guide.set_dest(Vector2(hosp["x"], hosp["z"]), hosp["name"])
			await get_tree().create_timer(1.2).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/way_%s.png" % [DebugShot.args["shots"], q[0]])
		hud.toggle_map(); await get_tree().create_timer(0.6).timeout; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/way_big.png" % DebugShot.args["shots"])
		hud.close_map(); hud.guide.clear(); pl.set_process(false)

# ------------------------------------------------------------------ بشير راجع البيت
func home() -> void:
	var spots := {"camp": o.spot + Vector2(20, 14), "market": Vector2(W.market["x"], W.market["z"])}
	for h: Dictionary in Homes.LIST: spots["bedroom " + h["id"]] = Homes.bedside(h)
	for f: Dictionary in W.facilities: if f["id"] in ["hospital", "gin", "mosque_grand", "livestock_market"]: spots[f["id"]] = Vector2(f["x"], f["z"])
	var R := RandomNumberGenerator.new(); R.seed = int(DebugShot.args.get("seed", "5"))
	for i in 8: var j := R.randi() % 1500; spots["yard %d" % j] = plot(j)
	var bad := 0
	for k: String in spots:
		b._reset(); put(spots[k])
		var p: Vector2 = spots[k] if k.begins_with("bed") else pl._free_near(spots[k], 0.5, 1.0)
		put(p); b.at = b._beside(p); b._save("with"); b.order("home")
		var from := b.at; var last := b.at; var still := 0.0; var inside := 0; var walked := 0.0; var home_m := from.distance_to(o.spot)
		for i in 20 * 30:
			if i % 9 == 0: main.folk.tick(true)
			pl.cam.position = Vector3(b.at.x, W.get_height(b.at.x, b.at.y) + 14.0, b.at.y + 14.0); pl.cam.look_at(Vector3(b.at.x, W.get_height(b.at.x, b.at.y), b.at.y))
			b.step(DT if i % 40 else 0.1)                    # ومرة مرة فريم بطيء زي التلفون
			if i % 4 == 0: await get_tree().process_frame
			if b.mode() != "going": break
			var m := b.at.distance_to(last); last = b.at; walked += m
			if m < 0.3 * DT and b.v > 0.5: still += DT
			var c := Collision.collide_wide(Vector3(b.at.x, 0, b.at.y), 0.3)
			if Vector2(c.x, c.z).distance_to(b.at) > 0.02: inside += 1
		var good := inside == 0 and still < 0.7 and (b.mode() == "home" if home_m < 45.0 else b.at.distance_to(from) > 15.0)
		if not good: bad += 1
		if not good or DebugShot.args.has("why"): print("   %-20s %s: walked %.0f m, %.0f m away, on the spot %.1f s, in a wall %d frames" % [k, b.mode(), walked, b.at.distance_to(from), still, inside])
	ok("sent home from anywhere, he finds the door and walks off", bad == 0, "%d of %d" % [bad, spots.size()])
	b._reset()
