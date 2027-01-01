extends "res://scripts/core/buddy_test.gd"
## فحص إضافات 2026-12-29: الدليل والخريطة، الإعدادات، السواقة، والناس والأصوات
## godot --headless --path game res://scripts/core/extras_test.tscn -- --extrastest --mobile [--part=guide|settings|driving|people|corner|heat]
const S := "user://extras_test.json"
var W := WorldData

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("EXTRASTEST TIMEOUT"); get_tree().quit(2))
	if DebugShot.args.is_empty(): DebugShot.args["extrastest"] = "1"
	SaveGame.path = S
	for n in range(1, SaveGame.SLOTS + 1): SaveGame.erase(n)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud; herd = main.herd
	SaveGame.new_game(); hud.start_game()
	for n: Node in [pl, life, main, main.folk]: n.set_process(false)
	WorldClock.frozen = false; WorldClock.running = false; WorldClock.set_t(24.0 * 5 + 10.0)      # الشتا، الصباح
	var part := str(DebugShot.args.get("part", "all"))
	for p: String in ["guide", "settings", "driving", "stuck", "stuckcar", "people", "corner", "heat"]:
		if part == "all" or part == p: await call(p)
	for n in range(1, SaveGame.SLOTS + 1): SaveGame.erase(n)
	print("EXTRASTEST DONE  fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)

func fac(id: String) -> Vector2:
	for f: Dictionary in W.facilities: if f["id"] == id or f["kind"] == id: return Vector2(f["x"], f["z"])
	return Vector2.INF

# ------------------------------------------------------------------ الدليل والخريطة
func guide() -> void:
	var g: NavGuide = hud.guide
	WayFinder.shared(true)
	var a := Vector2(W.market["x"], W.market["z"]) + Vector2(-260, 40)
	var to := fac("hospital")
	# في الخلا: بالرجل قصّ، وبالعربية الشارع لو ما بيطوّل كتير
	var vil: Array = W.villages.map(func(v: Dictionary) -> Vector2: return Vector2(v["x"], v["z"]))
	var more := 0
	var road := [0.0, 0.0]
	var long := [0.0, 0.0]
	for i in vil.size() - 1:
		for m in 2:
			var r: PackedVector2Array = WayFinder.shared(true).find(vil[i], vil[i + 1], false, m == 1)
			for k in range(1, r.size()):
				var l := r[k].distance_to(r[k - 1])
				long[m] += l
				var q := (r[k] + r[k - 1]) * 0.5
				if W.road_query(q.x, q.y).x < W.STREET_HW + 2.0: road[m] += l
		more += 1
	ok("by car the way keeps to the roads more than on foot", road[1] / long[1] > road[0] / long[0] + 0.03, "%d ways: road part %.0f%% on foot, %.0f%% by car" % [more, 100 * road[0] / long[0], 100 * road[1] / long[1]])
	ok("and it is never a silly detour", long[1] < long[0] * 1.6, "%.0f m on foot, %.0f m by car" % [long[0], long[1]])
	# الهزّة قبل اللفّة
	put(a); drive(pl.moto)
	g.set_dest(to, "المستشفى")
	ok("the guide knows you ride", g.wheels)
	var turns := {}
	var near := []
	var before := Haptic.count
	var s := 0.0
	while s < g.total() - 20.0:
		var q := g.point_at(s)
		pl.pos = Vector3(q.x, 0, q.y); s += 0.4
		var d := g.point_at(s + 1.0) - q
		pl.heading = atan2(d.x, d.y); pl.speed = 12.0; pl.veh.v = 12.0
		g._track(); g._find_turn()
		var c := Haptic.count
		g._warn(12.0)
		if Haptic.count > c: near.append(g.turn_m); turns[roundi(g.at + g.turn_m)] = 1
	ok("one buzz before every turn", Haptic.count - before == near.size() and near.size() > 0, "%d turns in %.0f m" % [near.size(), g.total()])
	ok("about 30 m before it", near.all(func(m: float) -> bool: return m <= 30.0 and m > 12.0), str(near.map(func(m: float) -> int: return roundi(m))))
	var off := Haptic.count
	GraphicsSettings.buzz = false; g._buzzed = -INF; g.turn = 1; g.turn_m = 20.0; g._warn(12.0)
	ok("no buzz when it is switched off", Haptic.count == off); GraphicsSettings.buzz = true
	down(); g.clear()
	# الخريطة الصغيرة
	pl.yaw = 1.0; put(herd.home_pen() + Vector2(12, 0))
	for i in 5: herd.update(DT, pl.pos.x, pl.pos.z)
	pl.set_process(true)
	for i in 12: await get_tree().process_frame
	ok("the small map turns with you", absf(hud.map_turn) > 0.2, "%.2f" % hud.map_turn)
	GraphicsSettings.set_north_up(true)
	for i in 4: await get_tree().process_frame
	ok("north stays up when you choose it", absf(hud.map_turn) < 0.01, "%.2f" % hud.map_turn)
	GraphicsSettings.set_north_up(false)
	ok("your camels are dots on the map", hud._herd_dots().size() == herd.player_camels(), "%d of %d" % [hud._herd_dots().size(), herd.player_camels()])
	ok("no camp arrow inside the camp", not hud.map_camp.visible)
	put(a)
	for i in 90:                                         # الخريطة بتتحدّث كل كم فريم
		await get_tree().process_frame
		if hud.map_camp.visible: break
	ok("an arrow points to the camp from the town", hud.map_camp.visible)
	pl.set_process(false)

# ------------------------------------------------------------------ الإعدادات
func settings() -> void:
	var G := GraphicsSettings
	var st: SettingsPanel = hud.settings
	hud.open_settings()
	ok("page one first", st._pages[0].visible and not st._pages[1].visible)
	var press := func(c: Control) -> void: st.pointer_tap(c.get_global_rect().get_center())
	for pg: int in [0, 2, 3, 4, 1]:                      # آخر واحدة صفحة الصوت: باقي الفحوص فيها
		press.call(st._tabs[pg])
		ok("page %d opens with a finger, alone" % pg, range(5).all(func(i: int) -> bool: return st._pages[i].visible == (i == pg)))
		var lost := 0
		for e: Control in st._all:
			if e.is_visible_in_tree() and not st._sheet.r.grow(1.0).encloses(e.get_global_rect()): lost += 1
		ok("everything fits in the frame", lost == 0, str(lost))
		var clash := 0
		var seen: Array = st._all.filter(func(c: Control) -> bool: return c.is_visible_in_tree())
		for i in seen.size(): for j in i: if (seen[i] as Control).get_global_rect().grow(-1.0).intersects((seen[j] as Control).get_global_rect().grow(-1.0)): clash += 1
		ok("no button sits on another", clash == 0, "%d buttons" % seen.size())
	# صفحة التحكم: الكروت، والأسطر بالسهمين
	press.call(st._tabs[2])
	var ctl0: String = G.moto_ctl
	var got := []
	for i in 5: press.call(st._moto_btns[i]); got.append(G.moto_ctl)
	ok("five cards, five ways to steer", got == G.CTLS, str(got))
	G.set_moto_ctl(ctl0)
	got = []
	var steer: Dictionary = st.rows["steer"]
	var side_row: Dictionary = st.rows["side"]
	var size_row: Dictionary = st.rows["size"]
	for i in 3: press.call(steer["next"]); got.append([G.steer, steer["show"].call()])
	ok("the arrow walks through the steering speeds and comes round", got == [[2, "سريع"], [0, "هادي"], [1, "عادي"]], str(got))
	press.call(steer["prev"]); ok("the other arrow goes back", G.steer == 0); G.set_steer(1)
	var side := func() -> bool: return hud.run_btn.get_global_rect().get_center().x < hud.root.size.x * 0.5
	var wide: float = hud.run_btn.size.x
	press.call(side_row["next"]); ok("the stick moves to the right hand, the buttons to the left", PadLayout.left and side.call() and side_row["show"].call() == "يمين")
	press.call(side_row["next"]); ok("and back", not PadLayout.left and not side.call())
	press.call(size_row["next"]); ok("larger buttons at once", PadLayout.size == "large" and hud.run_btn.size.x > wide * 1.1 and size_row["show"].call() == "كبيرة")
	press.call(size_row["prev"]); ok("and the normal size again", PadLayout.size == "medium" and is_equal_approx(hud.run_btn.size.x, wide))
	press.call(st._tabs[1])
	var places := AudioServer.get_bus_index(Sounds.PLACES)
	var cars := AudioServer.get_bus_index(Sounds.VEHICLES)
	ok("two sound groups", places > 0 and cars > 0 and main.places.bray.bus == Sounds.PLACES and pl.moto.sound._p["horn"].bus == Sounds.VEHICLES)
	G.set_people_vol(1); var low := AudioServer.get_bus_volume_db(places)
	G.set_people_vol(3); var loud := AudioServer.get_bus_volume_db(places)
	ok("people louder and quieter, cars stay", loud > low + 6.0 and absf(AudioServer.get_bus_volume_db(cars)) < 0.1, "%.1f to %.1f dB" % [low, loud])
	G.set_vehicle_vol(0); ok("cars off", AudioServer.is_bus_mute(cars) and not AudioServer.is_bus_mute(places))
	G.set_vehicle_vol(2); G.set_people_vol(2)
	press.call(st.rows["sound"]["sw"]); ok("the switch mutes everything", G.mute and AudioServer.is_bus_mute(0))
	press.call(st.rows["sound"]["sw"]); ok("and back", not G.mute and not AudioServer.is_bus_mute(0))
	# الكاميرا
	press.call(st._tabs[3])
	press.call(st.rows["inside"]["next"]); ok("the driver's seat is chosen here too", G.inside); press.call(st.rows["inside"]["next"])
	press.call(st.rows["north"]["next"]); ok("north on top", G.north_up)
	# إعادة التعيين: بتسأل، و«لا» ما بتغيّر حاجة
	press.call(st._tabs[2]); press.call(size_row["next"]); G.set_crowd(2); G.set_steer(2); G.set_people_vol(0); G.set_bright_night(true)
	var seen0 := G.coached
	press.call(st._tabs[4]); press.call(st.reset_btns[-1]); ok("reset asks first", st.ask.visible and G.north_up)
	press.call(st._tabs[0]); ok("nothing behind the question can be pressed", st._pages[4].visible)
	press.call(st.ask.no_btn); ok("no: nothing changes", not st.ask.visible and G.north_up and PadLayout.size == "large")
	press.call(st.reset_btns[-1]); press.call(st.ask.yes_btn)
	ok("yes: everything as the first day", not st.ask.visible and not G.north_up and not G.bright_night and G.crowd == 1 and G.steer == 1 and G.people_vol == 2 and G.mode == "auto" and G.fps == 0 and G.moto_ctl == "arrows" and PadLayout.size == "medium" and is_equal_approx(hud.run_btn.size.x, wide))
	ok("the guide does not come back by itself", G.coached == seen0)
	# حول اللعبة وسط الرحلة
	st._open_about(); ok("about the game opens over the settings", st.about != null and st.about.is_visible_in_tree() and not st._sheet.visible)
	hud.go_back(); ok("back returns to the settings", st.about == null and st._sheet.visible and st.visible)
	press.call(st._tabs[1])
	# الليل المنوّر
	WorldClock.set_t(24.0 * 5 + 23.0)
	var e0 := _light(); G.set_bright_night(true); var e1 := _light()
	ok("a brighter night", e1.x > e0.x * 1.6, "%.3f to %.3f" % [e0.x, e1.x])
	WorldClock.set_t(24.0 * 5 + 12.0); var d1 := _light(); G.set_bright_night(false); var d0 := _light()
	ok("the day is the same", d1.is_equal_approx(d0))
	# الزحمة
	WorldClock.set_t(24.0 * 5 + 10.0); put(Vector2(W.market["x"], W.market["z"]) + Vector2(70, -50)); main.walkers.clear()
	for i in 40: await get_tree().process_frame
	var n: Array = []
	for i in 3: G.set_crowd(i); n.append([_sum(main.traffic.wanted()), main.walkers.wanted()])
	G.set_crowd(1)
	ok("quiet, normal, busy streets", n[0][0] < n[1][0] and n[1][0] < n[2][0] and n[0][1] < n[1][1] and n[1][1] < n[2][1], str(n))
	ok("never more people than the drawing holds", n[2][1] <= 48)
	# القياس
	var pm: PhoneMeter = main.meter_1m
	hud.open_settings(); st.show_page(4); pm.start()
	ok("measuring closes the page", pm.on and not st.visible)
	WorldClock.running = true
	for i in 1800: pm.feed(1.0 / 30.0 if i % 600 != 599 else 0.25)
	ok("still counting before a minute", pm.on or pm.t >= 60.0)
	for i in 60: pm.feed(1.0 / 30.0)
	WorldClock.running = false
	var r := PhoneMeter.stats(PackedFloat32Array([0.02, 0.02, 0.02, 0.14]))
	ok("one minute, one line", not pm.on and pm.line.contains("فريم") and pm.line.contains("الوقفات 2"), pm.line)
	ok("average, slowest and stops", absf(r["avg"] - 20.0) < 0.1 and r["hitches"] == 1 and absf(r["low"] - 7.14) < 0.1, str(r))
	hud.open_settings(); st.show_page(4); ok("the line stays on the page", st.result.text == pm.line)
	# شاشة البداية: ضغطتين
	var left := [0]
	st.leave.disconnect(main._to_start); st.leave.connect(func() -> void: left[0] += 1)
	st.pointer_tap(st.leave_btn.get_global_rect().get_center()); ok("one press only asks", left[0] == 0 and st._sure > 0.0)
	st.pointer_tap(st.leave_btn.get_global_rect().get_center()); ok("the second goes", left[0] == 1)
	st.close()

func _sum(v: Variant) -> int:
	if v is Dictionary: return (v as Dictionary).values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	return int(v)

func _light() -> Vector2:
	main.day_sky.apply()
	return Vector2(main.day_sky.env.ambient_light_energy, main.day_sky.sun.light_energy)

# ------------------------------------------------------------------ السواقة
func drive_step(m: Motorbike, sec: float, gas := 0.0, brake := 0.0, turn := 0.0, pull := 0.0) -> void:
	for i in int(sec / DT):
		m.drive(DT, gas, brake, turn, pull)
		pl.pos = m.position

func _straight() -> Array:
	var best := []
	var bl := 0.0
	for i in W.rs_a.size():
		if W.roads[W.rs_road[i]]["kind"] != "arterial": continue
		var l: float = W.rs_a[i].distance_to(W.rs_b[i])
		if l > bl: bl = l; best = [W.rs_a[i], W.rs_b[i]]
	return best


# ------------------------------------------------------------------ الناس والحاجات الواقفة والأصوات
func people() -> void:
	WorldClock.set_t(24.0 * 5 + 10.0)
	var pk: Parked = main.parked
	pk.set_process(false); main.walkers.set_process(false); main.traffic.set_process(false); main.ball.set_process(false)
	# المواتر الواقفة
	var tot := 0
	var bad := 0
	var bikes := 0
	var places := [fac("hospital"), Vector2(W.market["x"], W.market["z"]) + Vector2(-60, 30), Vector2(W.market["x"], W.market["z"]) + Vector2(70, -50)]
	for at: Vector2 in places:
		put(at); pk._force = true; pk.tick()
		for s in pk.spots:
			if s.donkey or not s.on: continue
			bikes += 1
			if W.road_query(s.p.x, s.p.y).x < W.STREET_HW + 0.4: bad += 1; print("   bike in a street ", s.p)
			var q := Collision.collide(Vector3(s.p.x, 0, s.p.y), 0.45)
			if Vector2(q.x, q.z).distance_to(s.p) > 0.05: bad += 1; print("   bike in a wall ", s.p)
			for o in pk.spots: if o != s and o.on and o.p.distance_to(s.p) < 0.9: bad += 1; print("   two bikes together ", s.p)
	ok("motorbikes parked at the market and the hospital", bikes >= 9 and bad == 0, "%d bikes, %d bad" % [bikes, bad])
	var day := pk.spots.filter(func(s: Parked.Spot) -> bool: return s.on and not s.donkey).size()
	var hit := pk.spots.filter(func(s: Parked.Spot) -> bool: return s.on and not s.donkey)[0] as Parked.Spot
	var pp: Vector3 = main.traffic.push(Vector3(hit.p.x + 0.1, 0, hit.p.y), 0.35)
	ok("you cannot walk through one", Vector2(pp.x, pp.z).distance_to(hit.p) > 0.6)
	WorldClock.set_t(24.0 * 5 + 23.5); pk._force = true; pk.tick()
	ok("gone at night", pk.spots.filter(func(s: Parked.Spot) -> bool: return s.on and not s.donkey).size() < day * 0.35, "%d by day, %d at night" % [day, pk.spots.filter(func(s: Parked.Spot) -> bool: return s.on and not s.donkey).size()])
	WorldClock.set_t(24.0 * 5 + 10.0)
	# الحمير
	var where: Array = []
	bad = 0
	for f: Dictionary in W.facilities: if f["kind"] == "livestock": where.append([f["name"], Vector2(f["x"], f["z"])])
	for v: Dictionary in W.villages: where.append([v["name"], Vector2(v["x"], v["z"])])
	var none := 0
	for e: Array in where:
		put(e[1]); pk._force = true; pk.tick()
		var d := pk.spots.filter(func(s: Parked.Spot) -> bool: return s.on and s.donkey)
		tot += d.size()
		if d.is_empty(): none += 1; print("   no donkey at ", e[0])
		for s: Parked.Spot in d:
			if W.road_query(s.p.x, s.p.y).x < W.STREET_HW + 1.5: bad += 1
			var q := Collision.collide(Vector3(s.p.x, 0, s.p.y), 1.0)
			if Vector2(q.x, q.z).distance_to(s.p) > 0.05: bad += 1; print("   donkey in a wall ", s.p)
	ok("donkeys tied at the livestock market and in the villages", none == 0 and bad == 0, "%d donkeys in %d places, %d bad" % [tot, where.size(), bad])
	var u := Time.get_ticks_usec(); pk._scan(pl_xz()); u = Time.get_ticks_usec() - u
	ok("looking for them is cheap", u < 6000, "%d us" % u)
	# السلام
	var wk: Walkers = main.walkers
	put(places[1]); wk.clear()
	for i in 120: wk.tick(DT); if i % 10 == 0: await get_tree().process_frame
	# الماشي ما يعدّي من جوه حاجة واقفة
	pk._force = true; pk.tick()
	var steps := 0
	var into := 0
	var who := {}
	pl.place_at(pl.pos.x, pl.pos.z)
	for i in 1500:
		wk.tick(DT)
		if i % 5: continue
		for w in wk.list:
			steps += 1
			var o := pk.push(Vector3(w.pos.x, 0, w.pos.y), 0.12)
			if Vector2(o.x, o.z).distance_to(w.pos) > 0.05: into += 1; who[w] = w.pos
	ok("people walk round the parked things", into * 200 <= steps, "%d of %d steps, %d people %s" % [into, steps, who.size(), str(who.values().slice(0, 3))])
	var g0 := wk.greets
	var got: Walkers.Walker = null
	for i in 60:
		for w in wk.list:
			if w.greeted > 0.0 or w.lead or w.s < 3.0 or w.left() < 4.0 or w.pace > 1.5: continue
			got = w; break
		if got: break
		for k in 20: wk.tick(DT)
	ok("someone is walking about", got != null, "%d people" % wk.list.size())
	if got:
		var f := Vector2(sin(got.h), cos(got.h))
		var at := got.pos + f * 3.2
		pl.place_at(at.x, at.y); pl.speed = 0.0; wk._greet_free = 0.0
		for w in wk.list: if w != got: w.greeted = wk._clock      # الباقين سلّموا خلاص: الدور عليهو هو (كان ممكن زول تاني قريب يسبقو)
		main.traffic.bikes.filter(func(b: TrafficBike) -> bool: b.position.y = -500.0; b.position.x = 1e5; return true)      # الشارع فاضي
		var top := 0.0
		var face := 9.0
		for i in 60:
			wk.tick(DT)
			if got.wave > top: top = got.wave
			if got.wave > 0.9: face = minf(face, absf(angle_difference(got.h, atan2(pl.pos.x - got.pos.x, pl.pos.z - got.pos.y))))
		if top < 0.9: print("   ", got.why, " s ", got.s, " left ", got.left(), " greet ", got.greet, " at ", got.pos, " me ", pl_xz(), " d ", got.pos.distance_to(pl_xz()), " in ", wk.list.has(got), " free ", wk._greet_free, " clock ", wk._clock)
		ok("he stops, turns and raises his hand", top > 0.95 and face < 0.5 and wk.greets > g0, "hand %.2f, turned to %.2f" % [top, face])
		var from := got.pos
		pl.place_at(at.x + 30.0, at.y + 30.0)
		for i in 150: wk.tick(DT)
		ok("then he goes on his way", got.wave < 0.05 and (got.pos.distance_to(from) > 1.0 or not wk.list.has(got)), "%.1f m" % got.pos.distance_to(from))
		var g1 := wk.greets
		if wk.list.has(got):
			pl.place_at(got.pos.x + sin(got.h) * 3.0, got.pos.y + cos(got.h) * 3.0)
			for i in 60: wk.tick(DT)
			ok("not again at once", got.greet <= 0.0)
		pl.speed = 6.0; wk._greet_free = 0.0; g1 = wk.greets
		for i in 60: wk.tick(DT)
		ok("nobody greets a runner", wk.greets == g1); pl.speed = 0.0
	# الكورة
	var b: Ball = main.ball
	put(Vector2(float(b.f["x"]), float(b.f["z"])) + Vector2(0, -12)); b._on = true; b.reset()
	var half: float = float(b.f["pitch"]["d"]) * 0.5
	var ry: float = b.f["ry"]
	var wl := func(x: float, z: float) -> Vector3: return Vector3(float(b.f["x"]) + x * cos(ry) + z * sin(ry), 0, float(b.f["z"]) - x * sin(ry) + z * cos(ry))
	var rest := b.pos
	for i in 90: b.step(DT)
	ok("the ball waits in the middle", b.pos.distance_to(rest) < 0.05)
	pl.pos = b.pos - Vector3(sin(ry), 0, cos(ry)) * 0.5; pl.pos.y = b.pos.y - Ball.R; pl.heading = ry; pl.speed = 1.6
	b.step(DT); var soft := b.v.length()
	for i in 240: b.step(DT)
	var walked := b.pos.distance_to(rest)
	b.reset(); b._cool = 0.0; pl.speed = 5.5; b.step(DT)
	var hard := b.v.length()
	pl.speed = 0.0; pl.pos += Vector3(0, 0, -40)
	var high := 0.0
	for i in 300: b.step(DT); high = maxf(high, b.pos.y - W.get_height(b.pos.x, b.pos.z))
	ok("a walk taps it, a run shoots it", soft > 2.0 and hard > soft * 2.2 and walked > 1.5 and walked < 12.0 and high > 0.5, "%.1f and %.1f m/s, rolled %.1f m, %.1f m high" % [soft, hard, walked, high])
	# قون في الطرفين، وبرّه القايم ما قون
	for sg: float in [1.0, -1.0]:
		b.reset(); var c0 := b.goals
		b.pos = wl.call(1.5, sg * (half - 6.0)); b.pos.y = W.get_height(b.pos.x, b.pos.z) + 0.6
		b.v = Vector3(sin(ry), 0.1, cos(ry)) * sg * 14.0
		for i in 45: b.step(DT)
		ok("a goal at end %d" % int(sg), b.goals == c0 + 1 and absf(b._local(b.pos).y) < half + 2.5)
		for i in 150: b.step(DT)
		ok("and back to the middle", absf(b._local(b.pos).y) < 0.1)
		b.pos = wl.call(5.5, sg * (half - 6.0)); b.pos.y = W.get_height(b.pos.x, b.pos.z) + 0.6
		b.v = Vector3(sin(ry), 0.1, cos(ry)) * sg * 14.0
		for i in 45: b.step(DT)
		ok("wide is not a goal", b.goals == c0 + 1)
	var R := RandomNumberGenerator.new(); R.seed = 3
	bad = 0
	for i in 12:
		b.reset()
		var a := R.randf() * TAU
		b.v = Vector3(sin(a) * 26.0, 5.0, cos(a) * 26.0)
		for k in 240:
			b.step(DT)
			var l := b._local(b.pos).abs()
			if l.x > float(b.f["w"]) * 0.5 + 0.5 or l.y > float(b.f["d"]) * 0.5 + 0.5: bad += 1; break
	ok("hard shots stay inside the stadium", bad <= 1, "%d of 12 out" % bad)
	b.v = Vector3(3, 0, 1); b.reset(); u = Time.get_ticks_usec(); b.v = Vector3(9, 2, 5)
	for i in 60: b.step(DT)
	ok("the ball is cheap", (Time.get_ticks_usec() - u) / 60.0 < 400.0, "%.0f us" % ((Time.get_ticks_usec() - u) / 60.0))
	# أصوات الخلا
	var ps: PlaceSounds = main.places
	var bush := herd.home_pen() + Vector2(200, -300)
	var town: Vector2 = places[1]
	var at_h := func(h: float, p: Vector2) -> Dictionary:
		WorldClock.set_t(24.0 * 5 + h); WorldClock.rain = 0.0; ps.listen(p); return ps.want.duplicate()
	var n1: Dictionary = at_h.call(22.0, bush); var n2: Dictionary = at_h.call(22.0, town)
	var d1: Dictionary = at_h.call(7.0, bush); var d2: Dictionary = at_h.call(13.0, bush)
	ok("crickets at night, more in the open land", n1["crickets"] > n2["crickets"] * 1.6 and n1["crickets"] > 0.3 and d1["crickets"] < 0.01, "%.2f bush, %.2f town" % [n1["crickets"], n2["crickets"]])
	ok("birds in the morning, few at noon, none at night", d1["birds"] > 0.8 and d2["birds"] < d1["birds"] * 0.5 and d2["birds"] > 0.05 and n1["birds"] < 0.01, "%.2f, %.2f" % [d1["birds"], d2["birds"]])
	ok("a breeze outside the town", d1["wind"] > d2["wind"] * 0.5 and d1["wind"] > 0.4 and n2["wind"] < 0.15)
	WorldClock.rain = 0.8; ps.nature(22.0, 1.0); ok("the rain silences them", ps.want["crickets"] < 0.01); WorldClock.rain = 0.0

func pl_xz() -> Vector2: return Vector2(pl.pos.x, pl.pos.z)
func driving() -> void:
	main.traffic.set_process(false)
	var car := pl.give_car("cruiser", Vector2(W.market["x"], W.market["z"]), 0.0)
	var seg := _straight()
	var a: Vector2 = seg[0]
	var dir: Vector2 = (seg[1] - a).normalized()
	var h := atan2(dir.x, dir.y)
	for m: Motorbike in [pl.moto, car]:
		var n: String = m.kind
		put(a + dir * 5.0); m.place(a + dir * 5.0, h); drive(m)
		# سرعة الدركسون
		var got := []
		for i in 3:
			GraphicsSettings.set_steer(i); m.steer = 0.0; m.v = 20.0
			m.drive(DT, 0.0, 0.0, 1.0); got.append(m.steer)
		GraphicsSettings.set_steer(1)
		ok(n + ": calm, normal and quick steering", got[0] < got[1] * 0.75 and got[2] > got[1] * 1.3, str(got.map(func(x: float) -> float: return snappedf(x, 0.01))))
		# الهوا والزحلقة
		var snd := m.sound
		m.place(a + dir * 5.0, h); m.v = 30.0; drive_step(m, 0.4, 0.6)
		ok(n + ": no wind sound at 108", not snd._p["wind"].playing and absf(m.v) < 33.3, "%.0f km/h" % m.kmh())
		m.place(a + dir * 5.0, h); m.limit = Motorbike.ROAD; m.v = 48.0; m._road_t = 0.0
		m._effects(DT); var w1: float = snd._p["wind"].volume_db; var on: bool = snd._p["wind"].playing
		m.v = 55.0; m._effects(DT)
		ok(n + ": the wind grows above 120", on and snd._p["wind"].volume_db > w1 + 1.0, "%.1f then %.1f dB" % [w1, snd._p["wind"].volume_db])
		ok(n + ": driving straight leaves no marks", m.skid() < 0.12)
		m.place(a + dir * 5.0, h); m.limit = Motorbike.ROAD; m.v = 40.0
		drive_step(m, 0.8, 0.0, 1.0)
		ok(n + ": hard braking marks the road and squeals", m.marks != null and m.marks.count > 4 and m.marks.visible and snd._p["skid"].playing, "%d marks" % (m.marks.count if m.marks else 0))
		var c0 := m.marks.count
		drive_step(m, 3.0, 0.0, 1.0); var c1 := m.marks.count
		drive_step(m, 2.0, 0.4)
		ok(n + ": quiet again when it stops", not snd._p["skid"].playing and m.marks.count == c1, "%d, %d" % [c0, c1])
		m.v = 14.0; var c2 := m.marks.count
		drive_step(m, 0.8, 0.0, 0.0, 1.0, 1.0)
		ok(n + ": the hand brake slides and marks", m.marks.count > c2, str(m.marks.count - c2))
		var u := Time.get_ticks_usec()
		for i in 300: m._effects(DT)
		u = Time.get_ticks_usec() - u
		ok(n + ": the effects stay cheap", u / 300.0 < 400.0, "%.0f us" % (u / 300.0))
		down()

func stuckcar() -> void: _escape(pl.give_car("cruiser", Vector2(W.market["x"], W.market["z"]), 0.0))

func _escape(m: Motorbike) -> void:
	main.traffic.set_process(false)
	# الزنقة: ندخّلها في حيشان وأركان ونشوف بيرجّعها وين
	var R := RandomNumberGenerator.new(); R.seed = 11
	var bad := 0
	var far := 0.0
	var tries := 0
	for once in 9:                                          # 9 حتات، في كل واحدة 3 حيشان جنب بعض (بناية الحتة هي البطيئة)
		var o := R.randi() % (W.plots.size() / 6)
		var c := Vector2(W.plots[o * 6], W.plots[o * 6 + 1])
		main.world.load_around(c)
		var by := range(W.plots.size() / 6).filter(func(j: int) -> bool: return Vector2(W.plots[j * 6], W.plots[j * 6 + 1]).distance_to(c) < 70.0)
		for i in 3:
			var j: int = by[R.randi() % by.size()]
			var p := Vector2(W.plots[j * 6], W.plots[j * 6 + 1])
			m.place(p, R.randf() * TAU)
			var s := StuckHelp.spot(m)
			tries += 1
			if s.is_empty(): bad += 1; print("   no way out at ", p); continue
			var q: Vector2 = s["p"]
			far = maxf(far, q.distance_to(p))
			m.place(q, s["h"])
			if W.road_query(q.x, q.y).x > W.STREET_HW or not m._free_at(m.position, m.heading()): bad += 1; print("   bad place ", q); continue
			m.ridden = true
			for k in 45: m.drive(DT, 0.8, 0.0, 0.0)
			m.ridden = false
			if Vector2(m.position.x, m.position.z).distance_to(q) < 4.0: bad += 1; print("   %s cannot leave %s" % [m.kind, q])
	ok(m.kind + ": stuck, it always gets to a free street", bad == 0, "%d of %d bad, farthest %.0f m" % [bad, tries, far])

func stuck() -> void:
	_escape(pl.moto)
	# الزرار ذاتو
	var pt := Vector2(W.plots[60], W.plots[61])
	put(pt); pl.moto.place(pt, 0.0); drive(pl.moto)
	hud.set_moto(true, pl.moto)
	hud.gas_on = true
	for i in 60: hud.stuck.step(DT, pl.moto)
	ok("no button after two seconds", not hud.stuck.on)
	for i in 60: hud.stuck.step(DT, pl.moto)
	ok("the button comes when it cannot move", hud.stuck.on and hud.stuck.btn.visible)
	ok("and it is alone in its place", _alone(hud.stuck.btn))
	hud._press(hud.stuck.btn, true); hud._press(hud.stuck.btn, false)
	while hud.rest.busy: await get_tree().process_frame
	ok("it takes you to the street", W.road_query(pl.moto.position.x, pl.moto.position.z).x <= W.STREET_HW and pl.pos.distance_to(pl.moto.position) < 0.5 and not hud.stuck.on)
	for i in 30: pl.moto.position.x += 0.5; hud.gas_on = true; hud.stuck.step(0.2, pl.moto)
	ok("no button while it moves", not hud.stuck.on)
	hud.gas_on = false; down(); hud.set_moto(false, null)

func _alone(b: Control) -> bool:
	for c: Control in hud.moto_hud.buttons + [hud.mount_btn, hud.act_btn, hud.set_btn, hud.time_btn, hud.phone_btn, hud.minimap, hud.moto_hud.dial]:
		if c.is_visible_in_tree() and c.get_global_rect().intersects(b.get_global_rect()): print("   touches ", c.name, " ", c.get_global_rect(), " mine ", b.get_global_rect(), " idx ", hud.moto_hud.buttons.find(c)); return false
	return true

# ------------------------------------------------------------------ لفّة العربية في السرعة
class FlatCar extends Car:
	var lim := 55.0
	func _limit() -> float: return lim
	func _solve(_h: Array) -> bool: return true
	func _settle(_dt: float) -> void: pass
	func _effects(_dt: float) -> void: pass

## [عرض القوس بالمتر لحدي 90 درجة، السرعة بعدها]
func _quarter(c: FlatCar, k: float, gas: float, dt := 1.0 / 30.0) -> Array:
	c.lim = k / 3.6; c.place(Vector2.ZERO, 0.0); c.limit = c.lim; c.v = c.lim
	var t := 0.0
	while absf(c.heading()) < PI / 2 and t < 12.0: c.drive(dt, gas, 0.0, 1.0); t += dt
	return [absf(c.position.x), c.v * 3.6]

func corner() -> void:
	for kind: String in ["cruiser", "buffalo"]:
		var c := FlatCar.new(herd, kind); main.stage.add_child(c)
		for q: Array in [[70.0, 11.0], [90.0, 13.0], [120.0, 21.0]]:
			var w := _quarter(c, q[0], 1.0)
			var old_w: Array
			c.mend = false; old_w = _quarter(c, q[0], 1.0); c.mend = true
			ok("%s: a corner at %d km/h is tight" % [kind, q[0]], w[0] < q[1] and w[0] < old_w[0] * 0.55, "%.0f m, was %.0f m, leaves at %.0f km/h" % [w[0], old_w[0], w[1]])
		var a := _quarter(c, 90.0, 1.0); var b := _quarter(c, 90.0, 1.0, 1.0 / 60.0)
		ok(kind + ": the same at 30 and 60 frames", absf(a[0] - b[0]) < 1.5, "%.1f and %.1f m" % [a[0], b[0]])
		c.mend = false; var s0 := _quarter(c, 30.0, 1.0); c.mend = true; var s1 := _quarter(c, 30.0, 1.0)
		ok(kind + ": slow driving did not change", absf(s0[0] - s1[0]) < 0.3 and absf(s0[1] - s1[1]) < 1.0, "%.1f and %.1f m" % [s0[0], s1[0]])
		c.lim = 25.0; c.place(Vector2.ZERO, 0.0); c.limit = 25.0; c.v = 25.0
		for i in 90: c.drive(1.0 / 30.0, 1.0, 0.0, 0.35 if i % 30 < 8 else 0.0)
		ok(kind + ": a light touch does not brake", c.v > 24.0, "%.0f km/h" % (c.v * 3.6))
		c.queue_free()
	ok("the motorbike is as before", not pl.moto.mend)

# ------------------------------------------------------------------ حرارة التلفون
func heat() -> void:
	var G := GraphicsSettings
	var c := G.Cool.new()
	ok("a cool phone changes nothing", not c.feed(0, 5000.0, 15.0) and c.level == 0)
	ok("warm, then hot", c.feed(1, 60.0, 15.0) and c.level == 1 and c.feed(2, 90.0, 15.0) and c.level == 2 and c.feed(5, 100.0, 15.0) and c.level == 3)
	var n := 0
	while c.level > 1 and n < 100: c.feed(0, 200.0, 15.0); n += 1
	ok("back step by step, 3 minutes each, never to the full load", n == 24 and c.level == 1 and not c.feed(0, 9000.0, 900.0), "%d checks" % n)
	c = G.Cool.new(); c.feed(-1, 400.0, 15.0); var early := c.level; c.feed(-1, 500.0, 15.0)
	ok("no thermometer: calmer after 8 minutes", early == 0 and c.level == 1)
	ok("frame rates that fit the screen", [G.soft_fps(60.0), G.soft_fps(90.0), G.soft_fps(120.0), G.soft_fps(144.0)] == [30, 45, 40, 48])
	# التعرّف على التلفون
	var said := []
	for p: Array in [[3.9, "PowerVR Rogue GE8320"], [2.8, "Adreno 610"], [3.9, "Adreno 618"], [7.7, "Adreno 642L"], [0.0, ""], [3.8, "Apple A13 GPU"]]: said.append([G.guess(p[0], p[1]), G.weak(p[0], p[1])])
	ok("weak phones are known: A12 and 3 GB phones, not the others", said == [[0, true], [0, true], [0, false], [2, false], [1, false], [1, false]], str(said))
	var was := [G.frail, Quality.tier, G.learned_lean, G.mode]
	Quality.tier = 0; G.frail = false; var usual := [Quality.town_far(), Quality.people_range(), Quality.load_radius(), Quality.key(), G.crowd_k()]
	G.frail = true; var small := [Quality.town_far(), Quality.people_range(), Quality.load_radius(), Quality.key(), G.crowd_k()]
	ok("the extra light level draws less, and the tiles know", range(5).all(func(i: int) -> bool: return small[i] != usual[i]) and small[0] < usual[0] and Quality.load_radius() > Quality.fog_end() and Quality.lines(0)[0] == 360.0, "%s %s" % [usual, small])
	Quality.tier = 1; ok("only inside the light level", not Quality.lean())
	Quality.tier = 0; G.frail = false; G.mode = "low"; G.fps = 30
	ok("light is still too slow: extra light, once", G.step_down(false) and Quality.lean() and not G.step_down(false))
	G.fps = 0; G.learned_lean = was[2]; G.mode = was[3]; G.frail = was[0]; Quality.tier = was[1]; main.apply_graphics()
	# الدقة
	var a := G.Adapt.new()
	for t in 3:
		a.setup(t, 1080.0); var first := a.lines()
		for i in 60: a.feed(60.0, 60)
		ok("tier %d: the picture never climbs past its start" % t, a.lines() == first and first == Quality.LINES[t][Quality.LINES_START[t]], "%d" % int(first))
	a.setup(1, 1080.0, 2); var two := a.lines(); a.setup(1, 1080.0, 3)
	ok("hotter = fewer lines", two == 640.0 and a.lines() == 540.0)
	# على اللعبة نفسها
	var keep := [G.fps, G.ram_gb, G.gpu, G.refresh, G.mode, Quality.tier]
	DebugShot.args["ram"] = "8"; G.ram_gb = 8.0; G.gpu = "Adreno 642L"; G.refresh = 90.0; G.fps = 0; G.mode = "auto"; Quality.tier = G.wanted_tier()
	main.apply_graphics()
	var out := []
	for l in 4:
		G.cool.level = l; main._cooler(); out.append([G.target_fps(), int(main.lines), Quality.shadows()])
	ok("60, then 45, then 30", out.map(func(o: Array) -> int: return o[0]) == [60, 45, 30, 30], str(out))
	ok("shadows go only when very hot", out.map(func(o: Array) -> bool: return o[2]) == [true, true, true, false] and out[3][1] <= out[1][1], str(out))
	G.fps = 60; G.cool.level = 2; var own := G.target_fps(); G.cool.level = 3
	ok("your own choice stays unless it is very hot", own == 60 and G.target_fps() == 30)
	G.cool.level = 0; G.fps = keep[0]; G.ram_gb = keep[1]; G.gpu = keep[2]; G.refresh = keep[3]; G.mode = keep[4]; Quality.tier = keep[5]; DebugShot.args.erase("ram")
	main.apply_graphics()
	# الخريطة
	hud.open_map(); main._process(0.02); var off: bool = main.stage.disable_3d
	hud.close_map(); main._process(0.02)
	ok("no world is drawn behind the big map", off and not main.stage.disable_3d)
