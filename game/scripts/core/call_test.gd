extends Node
## فحص نداء الجمل باسمو، والولادة في الخريف، والحوار ورا أمو، والاهتزاز:
## godot --headless --path game res://scripts/core/call_test.tscn -- --calltest --mobile     (بصور: من غير headless و --out=بداية_الاسم)
var _fails := 0
var main: Node
var hud: Hud
var pl: Player
var life: Living
var bk: HerdBook
var herd: Herd
const DT := 1.0 / 30.0

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func shot(n: String, frames := 6) -> void:
	if not DebugShot.args.has("out"): return
	for i in frames: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(DebugShot.args["out"]) + n + ".png")
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func hour(h: float, day := 1) -> void: WorldClock.set_t(day * 24.0 + h); life._last = WorldClock.t
func at(p: Vector2) -> void: main.world.load_around(p); pl.place_at(p.x, p.y)
func xz(c: Camel) -> Vector2: return Vector2(c.position.x, c.position.z)
func sim(sec: float) -> void: for i in int(sec / DT): herd.update(DT, pl.pos.x, pl.pos.z)
func view(p: Vector3, side: float, d: float, h: float, up := 1.2) -> void:
	pl.cam.position = p + Vector3(sin(side) * d, h, cos(side) * d); pl.cam.look_at(p + Vector3(0, up, 0))

## يمشّي النداء لحدي ما يخلص، ويشوف لو الجمل دخل في حاجة. {t, how, bad, far, turn}
func run_call(c: Camel, limit := 100.0) -> Dictionary:
	var t := 0.0
	var bad := 0
	var len := 0.0
	var was := xz(c)
	var top := 0.0
	herd.ended.clear()
	while herd.calls.has(c) and t < limit:
		var cl: CamelCall = herd.calls[c]
		while cl.busy() and not WorkerThreadPool.is_task_completed(cl._task): OS.delay_msec(1)
		herd.update(DT, pl.pos.x, pl.pos.z)
		t += DT
		var p := xz(c)
		top = maxf(top, p.distance_to(was) / DT)
		len += p.distance_to(was); was = p
		var q := Collision.collide(c.position, 0.75)
		if Vector2(q.x - p.x, q.z - p.y).length() > 0.1: bad += 1
	return {"t": t, "how": herd.ended[-1][1] if not herd.ended.is_empty() else "?", "bad": bad, "len": len, "d": xz(c).distance_to(Vector2(pl.pos.x, pl.pos.z)), "top": top}

func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void: print("CALLTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud; bk = life.book; herd = main.herd
	WorldClock.frozen = false; main.set_process(false); WorldClock.running = false
	SaveGame.new_game(); hud.start_game(); hour(9.0)
	var part: String = DebugShot.args.get("part", "all")
	if part in ["all", "call"]: await _call()
	if part in ["all", "birth"]: await _birth()
	print("CALLTEST %s DONE  fails=%d" % [part, _fails])
	get_tree().quit(1 if _fails else 0)

func _call() -> void:
	var home := herd.home_pen()
	at(home + Vector2(60, 40)); await frames(15)
	pl.set_process(false)
	var c: BishariCamel = bk.mine()[1]
	var b: BishariCamel = bk.mine()[2]
	ok("a camel without a name cannot be called", bk.call_block(c).begins_with("سمّي") and bk.callable_now().is_empty() and bk.call_label() == "", bk.call_block(c))
	bk.set_name_of(c.uid, "برق")
	life.look(); bk.tick()
	ok("with a name it is offered: button and quick list", bk.near_call == c and bk.call_label() == "نادي برق" and life.quick()[0]["id"] == "call:%d" % c.uid, bk.call_label())
	pl.set_process(true); await frames(3)
	ok("the ride button calls when nothing is near to ride", hud.mount_btn.visible and hud.mount_btn.text == "نادي برق", hud.mount_btn.text)
	await shot("button", 30)
	hud.mount_pressed = true; await frames(3)
	ok("pressed: it hears and comes", herd.calls.has(c) and pl.ride == null and hud.place_lbl.text.contains("برق"), hud.place_lbl.text)
	ok("the button goes away while it walks", bk.callable_now().is_empty())
	await shot("coming", 60)
	pl.set_process(false)
	var r := await run_call(c)
	ok("it arrives", r["how"] == "here" and r["d"] < 4.1 and r["bad"] == 0 and r["top"] < 7.0 * Pace.K, str(r))
	herd.update(DT, pl.pos.x, pl.pos.z)
	var p0 := xz(c); sim(20.0)
	ok("and waits beside you", xz(c).distance_to(p0) < 4.0, "%.1f" % xz(c).distance_to(p0))
	view(c.position, 1.0, 9.0, 2.6); await shot("here")
	# --- راقد بالليل، واللاعب بيمشي وهو جاي
	hour(1.0, 2); herd.update(DT, pl.pos.x, pl.pos.z)
	bk.set_name_of(b.uid, "صقر")
	at(xz(b) + Vector2(70, 10)); hour(1.0, 2); herd.update(DT, pl.pos.x, pl.pos.z)
	ok("asleep at night", b.lie >= 1.0)
	ok("called", bk.call_camel(b) == "")
	sim(8.0)
	var j := Vector2(pl.pos.x, pl.pos.z) + Vector2(25, 30)
	pl.place_at(j.x, j.y)
	r = await run_call(b)
	ok("it gets up and follows you to the new place", r["how"] == "here" and b.lie == 0.0 and r["bad"] == 0, str(r))
	# --- بعيد، راكب، واقف جنبك
	hour(9.0)
	at(home + Vector2(400, 0))
	ok("too far to hear", bk.call_block(c).begins_with("بعيد"))
	at(xz(c) + Vector2(3, 0)); ok("already beside you", bk.call_block(c) == "واقف جنبك")
	# --- الحفظ والنوم في نص النداء
	at(xz(c) + Vector2(90, 0)); herd.update(DT, pl.pos.x, pl.pos.z)
	bk.call_camel(c); sim(3.0)
	var js: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	SaveGame.restore(main, js); await frames(2); pl.set_process(false)
	ok("loading in the middle stops the call cleanly", herd.calls.is_empty() and bk.name_of(bk.mine()[1].uid) == "برق")
	c = bk.mine()[1]
	bk.call_camel(c); sim(1.0); hour(20.0); herd.update(DT, pl.pos.x, pl.pos.z)
	ok("sleeping stops it too", herd.calls.is_empty())
	hour(9.0); herd.update(DT, pl.pos.x, pl.pos.z)
	# --- في المدينة: من شارع لشارع، والبيوت في النص
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var came := 0; var near := 0; var lost := 0; var touched := 0; var worst := 0; var most := 0.0
	var roads: Array = WorldData.roads.filter(func(q: Dictionary) -> bool: return q["kind"] in ["lane", "town_street"])
	var n := 0; var blocked := 0
	while n < 14:
		var rd: PackedVector2Array = roads[rng.randi() % roads.size()]["pts"]
		var me := rd[rng.randi() % rd.size()]
		if not WorldData.in_town(me.x, me.y): continue
		var from := Vector2.INF
		for t in 60:
			var o: PackedVector2Array = roads[rng.randi() % roads.size()]["pts"]
			var q := o[rng.randi() % o.size()]
			if q.distance_to(me) > 60.0 and q.distance_to(me) < 165.0: from = q; break
		if from == Vector2.INF: continue
		n += 1
		at(me)
		for k in 90: await get_tree().process_frame; if main.world.has_method("busy") and not main.world.busy(): break
		from = herd._clear(from, 1.0)
		c.position = Vector3(from.x, 0, from.y); c.home = c.position; c.range_r = 1.5; c.placed = true; c.lie = 0.0; c.want_lie = false; c.graze = 0.0
		var t0 := Time.get_ticks_usec()
		if bk.call_block(c) != "": print("  skip: ", bk.call_block(c)); continue
		if CamelCall._walled(from, me): blocked += 1
		t0 = Time.get_ticks_usec()
		bk.call_camel(c)
		herd.update(DT, me.x, me.y)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		var cl: CamelCall = herd.calls.get(c)
		var t1 := Time.get_ticks_usec()
		while cl and cl.busy() and not WorkerThreadPool.is_task_completed(cl._task): OS.delay_msec(1)
		most = maxf(most, (Time.get_ticks_usec() - t1) / 1000.0)
		r = await run_call(c)
		print("  town %d: %.0f m apart, walked %.0f m in %.0f s, %s, %.1f m away, inside walls %d frames" % [n, from.distance_to(me), r["len"], r["t"], r["how"], r["d"], r["bad"]])
		if r["how"] == "here": came += 1
		elif r["how"] == "near": near += 1
		else: lost += 1
		touched += r["bad"]
		if n == 3: view(c.position, 0.6, 14.0, 6.0); await shot("town")
	print("  planning: main thread %.2f ms, worker %.0f ms" % [worst / 1000.0, most])
	ok("in the town it finds the way round the houses", came >= 12 and lost == 0 and blocked >= 8, "%d came, %d near, %d lost; walls in the way of %d" % [came, near, lost, blocked])
	ok("and never through a wall", touched == 0, str(touched))
	# --- الاهتزاز
	var h0 := Haptic.count
	life.d()["job"] = {"what": "شوال سمسم", "to": "x", "id": "x", "x": pl.pos.x, "z": pl.pos.z, "m": 100.0, "pay": 30}
	life.deliver()
	ok("the phone buzzes when a parcel is delivered", Haptic.count == h0 + 1)
	GraphicsSettings.set_buzz(false); h0 = Haptic.count
	Haptic.tap(); Haptic.done()
	ok("and stays quiet when switched off", Haptic.count == h0)
	hud.open_settings(); hud.settings.show_page(SettingsPanel.SOUND)
	var sw: Dictionary = hud.settings.rows["buzz"]
	ok("the settings say so", not sw["on"].call() and sw["sw"].is_visible_in_tree())
	sw["sw"].pressed.emit(); ok("and the switch turns it on", GraphicsSettings.buzz); hud.settings.close()
	GraphicsSettings.set_buzz(true)
	hud.open_settings(); await shot("settings", 20); hud.settings.close()

func _birth() -> void:
	SaveGame.new_game(); hour(9.0); await frames(20); pl.set_process(false)
	var ids0: Array = bk.mine().map(func(m: Camel) -> int: return m.uid)
	for y in 4: print("  year %d: %s" % [y, bk.expecting(y).map(func(m: BishariCamel) -> String: return "%s day %.1f" % [bk.looks(m), HerdBook.due(m.uid, y) / 24.0])])
	ok("every kharif has a birth, and never more than two", range(6).all(func(y: int) -> bool: return bk.expecting(y).size() in [1, 2]))
	ok("always inside kharif", range(6).all(func(y: int) -> bool: return bk.expecting(y).all(func(m: Camel) -> bool: var q := HerdBook.due(m.uid, y) / 24.0; return q >= y * 12 and q < y * 12 + 4)))
	var mom: BishariCamel = bk.expecting(0)[0]
	ok("she is shown as pregnant", bk.pregnant(mom) and bk.note(mom).contains("عشرا"), bk.note(mom))
	bk.set_name_of(mom.uid, "غزالة")
	var milk0 := bk.gives_milk(mom)
	var all := bk.expecting(0).size()
	at(herd.home_pen() + Vector2(26, 0))
	hour(fmod(HerdBook.due(mom.uid, 0), 24.0) - 0.1, int(HerdBook.due(mom.uid, 0) / 24.0))
	herd.update(DT, pl.pos.x, pl.pos.z)
	var before := bk.mine().size()
	bk.tick()
	var n1 := bk.mine().size()
	WorldClock.set_t(HerdBook.due(mom.uid, 0) + 0.02); life._last = WorldClock.t
	for i in 3: bk.tick()
	ok("at her hour she gives birth", bk.mine().size() >= n1 + 1 and bk.calved(mom.uid), "%d -> %d  %s" % [before, bk.mine().size(), hud.place_lbl.text])
	var baby: BishariCamel = null
	for m: BishariCamel in bk.mine(): if m.mother == mom: baby = m
	ok("the newborn is hers", baby != null and baby.build_name == "Calf" and baby.grown < 0.01 and bk.child_of(baby) in ["ود غزالة", "بت غزالة"] and bk.days_left(baby) == 12, bk.child_of(baby))
	ok("and she has milk now", bk.gives_milk(mom) and not bk.pregnant(mom), "before: %s" % milk0)
	hour(9.5, 3); herd.update(DT, pl.pos.x, pl.pos.z)
	view(mom.position, 1.1, 8.0, 2.4); await shot("newborn")
	# --- يوم كامل: الحوار ورا أمو
	var far := 0.0; var sum := 0.0; var cnt := 0; var inside := 0; var moved := 0.0; var last := xz(mom)
	for m in 11 * 60:
		WorldClock.set_t(3 * 24.0 + 8.0 + m / 60.0); life._last = WorldClock.t
		for i in 15: herd.update(DT * 2.0, pl.pos.x, pl.pos.z)
		var d := xz(baby).distance_to(xz(mom))
		moved += xz(mom).distance_to(last); last = xz(mom)
		far = maxf(far, d); sum += d; cnt += 1
		var q := Collision.collide(baby.position, 0.55)
		if Vector2(q.x - baby.position.x, q.z - baby.position.z).length() > 0.1: inside += 1
	ok("a whole day behind its mother", sum / cnt < 6.0 and far < 30.0 and inside == 0 and moved > 60.0, "mean %.1f m, most %.1f m, mother walked %.0f m" % [sum / cnt, far, moved])
	ok("they lie down together at night", baby.lie > 0.9 and mom.lie > 0.9 and xz(baby).distance_to(xz(mom)) < 5.5, "%.1f m" % xz(baby).distance_to(xz(mom)))
	view(mom.position, 1.1, 8.0, 2.4); hour(10.0, 3); herd.update(DT, pl.pos.x, pl.pos.z); view(mom.position, 1.1, 8.0, 2.4); await shot("grazing")
	hud.open_phone("herd"); hud.phone._open_one(baby.uid); await shot("baby", 20)
	hud.phone.back(); hud.phone._open_one(mom.uid); await shot("mother", 20); hud.phone.close()
	# --- الحفظ
	var order: Array = bk.mine().map(func(m: Camel) -> int: return m.uid)
	var js: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	SaveGame.new_game(); hour(9.0); await frames(20)
	ok("a new journey has the first herd", bk.mine().map(func(m: Camel) -> int: return m.uid) == ids0)
	SaveGame.restore(main, js); await frames(5); pl.set_process(false)
	baby = bk.find(order[-1])
	ok("saved with its mother and its age", bk.mine().map(func(m: Camel) -> int: return m.uid) == order and baby.mother != null and bk.calved(baby.mother.uid))
	for i in 40: bk.tick()
	ok("no second birth from the same mother", bk.mine().size() <= ids0.size() + all)
	# --- يتفرد ويكبر، والسنة الجاية
	hour(9.0, 3 + 7); bk.tick(); herd.update(DT, pl.pos.x, pl.pos.z)
	ok("half grown it leaves her side", not herd._nurses(baby) and bk.looks(baby).begins_with("مفرود"), bk.looks(baby))
	hour(9.0, 3 + 13); bk.tick()
	ok("then it grows up", baby.rideable, bk.looks(baby) + " / " + bk.age_text(baby))
	# --- المراح مليان، ودفتر خربان
	SaveGame.new_game(); hour(9.0); await frames(10)
	for i in 5: life.d()["herd"]["bought"].append({"id": Herd.STOCK_ID + 900 + i, "hide": "Red", "build": "Bull", "price": 1})
	hour(22.0, 3); for i in 5: bk.tick()
	ok("no births past the herd's limit", bk.mine().size() == HerdBook.MAX_HERD, str(bk.mine().size()))
	var f := HerdBook.fix({"calved": {"year": "x", "ids": [1, "2", 1]}, "bought": [{"id": 20015, "hide": "Red", "build": "Calf", "mother": "x"}]})
	ok("a broken ledger is repaired", f["calved"]["year"] == -1 and f["calved"]["ids"] == [1] and not f["bought"][0].has("mother"))
	SaveGame.new_game()
