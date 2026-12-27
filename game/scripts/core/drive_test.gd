extends Node
## فحص سوق القطيع، والجمل الضايع وأثرو، وحركة الصفارة:
## godot --headless --path game res://scripts/core/drive_test.tscn -- --drivetest --mobile --part=drive|stray     (بصور: من غير headless و --out=بداية_الاسم، و --char=young_man)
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
func xz(c: Node3D) -> Vector2: return Vector2(c.position.x, c.position.z)
func here() -> Vector2: return Vector2(pl.pos.x, pl.pos.z)
func view(p: Vector3, side: float, d: float, h: float, up := 1.2) -> void:
	pl.cam.position = p + Vector3(sin(side) * d, h, cos(side) * d); pl.cam.look_at(p + Vector3(0, up, 0))

func upd() -> void:
	herd.update(DT, pl.pos.x, pl.pos.z)
	var js: Array[CamelCall] = []
	for cl: CamelCall in herd.calls.values(): js.append(cl)
	if herd.drive: for m in herd.drive.members: if m.join: js.append(m.join)
	for cl in js: while cl.busy() and not WorkerThreadPool.is_task_completed(cl._task): OS.delay_msec(1)

## اللاعب راكب وماشي على الخط ده. بيرجّع القياسات
func ride(line: PackedVector2Array, speed: float, tail := 8.0) -> Dictionary:
	var inside := 0; var close := 99.0; var cnt := 0; var sum := 0.0; var top := 0.0; var over := 0
	var us := 0; var n := 0
	var was := {}
	var i := 1
	var p := line[0]
	var rest := tail
	while rest > 0.0:
		if i < line.size():
			var left := speed * DT
			while left > 0.0 and i < line.size():
				var d := p.distance_to(line[i])
				if d <= left: left -= d; p = line[i]; i += 1
				else: p = p.move_toward(line[i], left); left = 0.0
		else: rest -= DT
		var pc := Collision.collide(Vector3(p.x, 0, p.y), 1.1)          # زي اللاعب: ما بيدخل في حيطة
		pl.pos = pc
		if pl.ride: pl.ride.position = Vector3(pc.x, pl.ride.position.y, pc.z)
		if n % 45 == 0: main.world.load_around(p)
		var t0 := Time.get_ticks_usec()
		upd()
		us += Time.get_ticks_usec() - t0; n += 1
		if herd.drive == null: break
		for m in herd.drive.members:
			var q := Collision.collide(m.c.position, 0.7)
			if xz(m.c).distance_to(Vector2(q.x, q.z)) > 0.12: inside += 1
			if was.has(m.c): top = maxf(top, xz(m.c).distance_to(was[m.c]) / DT)
			was[m.c] = xz(m.c)
			sum += xz(m.c).distance_to(p); cnt += 1
			for o in herd.drive.members: if o != m and m.join == null and o.join == null:
				var gap := xz(m.c).distance_to(xz(o.c)); close = minf(close, gap)
				if gap < 1.3 and n > 300:
					over += 1
					if over % 60 == 1: print("  over t=%.0f %s: s %.1f/%.1f gap %.1f/%.1f v %.1f/%.1f off trail %.1f/%.1f" % [n * DT, str(xz(m.c).round()), m.s, o.s, m.gap, o.gap, m.v, o.v, xz(m.c).distance_to(herd.drive._at(m.s)), xz(o.c).distance_to(herd.drive._at(o.s))])
	return {"n": herd.drive.members.size() if herd.drive else 0, "mean": snappedf(sum / maxi(cnt, 1), 0.1), "inside": inside, "close": snappedf(close, 0.1), "over": over, "top": snappedf(top, 0.1), "ms": snappedf(us / 1000.0 / n, 0.01), "sec": roundi(n * DT)}

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("DRIVETEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud; bk = life.book; herd = main.herd
	WorldClock.frozen = false; main.set_process(false); WorldClock.running = false
	SaveGame.new_game(); hud.start_game(); hour(9.0)
	var part: String = DebugShot.args.get("part", "all")
	if part in ["all", "drive"]: await _drive()
	if part in ["all", "stray"]: await _stray()
	print("DRIVETEST %s DONE  fails=%d" % [part, _fails])
	get_tree().quit(1 if _fails else 0)

func _drive() -> void:
	var home := herd.home_pen()
	at(home + Vector2(-26, 6)); await frames(15); pl.set_process(false)
	var mine := bk.mine()
	var me: Camel = mine[0]
	me.position = pl.pos; pl.near_camel = me; pl.mount_t = 0.0; pl.toggle_mount()
	life.look()
	ok("no names: nothing to drive", bk.can_drive().is_empty() and life._act != "drive")
	var names := ["برق", "صقر", "نجمة", "ريشة", "سابق"]
	for i in 5: bk.set_name_of(mine[i + 1].uid, names[i])
	life.look()
	ok("riding near named camels: the button offers it", life._act == "drive" and hud.act_btn.visible and hud.act_btn.text == "سوقهم معاك", hud.act_btn.text)
	await shot("button", 30)
	life.act()
	ok("they start", herd.drive != null and herd.drive.members.size() == 5 and hud.place_lbl.text == "5 من إبلك ماشين وراك", hud.place_lbl.text)
	ok("the button now lets them stay", life._act == "stay" and hud.act_btn.text == "خلّيهم هنا")
	var a := here()
	# مشية سفر في الخلا، وبعدها عدو
	var open := PackedVector2Array([a, a + Vector2(-60, 25), a + Vector2(-140, -10), a + Vector2(-210, 40)])
	var r := ride(open, 4.0 * Pace.K)
	print("  open, trot: ", r)
	ok("they leave the pen and walk behind", r["n"] == 5 and r["inside"] == 0 and herd.drive.members.all(func(m: HerdDrive.Member) -> bool: return m.join == null and xz(m.c).distance_to(here()) < 24.0), str(herd.drive.members.map(func(m: HerdDrive.Member) -> int: return roundi(xz(m.c).distance_to(here())))))
	pl.set_process(false)
	view(Vector3(here().x, WorldData.get_height(here().x, here().y), here().y), 2.6, 17.0, 6.0); await shot("walk")
	var b := here()
	r = ride(PackedVector2Array([b, b + Vector2(-150, 90), b + Vector2(-330, 60)]), 11.8 * Pace.K)
	print("  open, gallop: ", r)
	ok("they keep up at a gallop", r["n"] == 5 and r["top"] < 16.0 * Pace.K and herd.drive.members.all(func(m: HerdDrive.Member) -> bool: return xz(m.c).distance_to(here()) < 24.0))
	ok("never inside each other", r["over"] == 0, str(r))
	# من أهلك لي سوق المواشي بالشوارع
	var f := HerdBook.market()
	var gate := pl._free_near(Vector2(f["x"], f["z"]), 1.2)
	var road := RoadGraph.shared().path(WorldData, here(), gate)
	# آخر 900 متر بس (الاختبار ما يطوّل): ننقلهم جنب بعض
	var len := RoadGraph.length(road)
	var cut := PackedVector2Array(); var gone := 0.0
	for i in range(road.size() - 2, 0, -1):                       # من غير آخر نقطة: دي جوه السور
		cut.append(road[i]); gone += road[i].distance_to(road[i - 1])
		if gone > 900.0: break
	cut.reverse()
	at(cut[2])
	me.position = pl.pos
	var list: Array[Camel] = []
	for i in 5: list.append(mine[i + 1]); var q := herd._clear(cut[0].lerp(cut[1], i * 0.25), 1.0); mine[i + 1].position = Vector3(q.x, 0, q.y); mine[i + 1].placed = true
	herd.start_drive(list, here())
	herd.ended.clear()
	r = ride(cut.slice(2), 6.0)
	for e: Array in herd.ended: print("  dropped: ", bk.name_of(e[0].uid), " ", xz(e[0]).distance_to(here()), " m, wall ", Collision.collide(e[0].position, 0.9).distance_to(e[0].position))
	print("  through the town (%.0f of %.0f m): " % [gone, len], r)
	ok("through the town streets to the market, all of them, no wall touched", r["n"] == 5 and r["inside"] == 0 and r["over"] == 0, str(r))
	ok("they stand by the market and get the better price", bk.mine().slice(1, 6).all(func(c: Camel) -> bool: return bk.beside(c)))
	print("  per frame: %.2f ms" % r["ms"])
	view(Vector3(here().x, WorldData.get_height(here().x, here().y), here().y), 0.8, 18.0, 8.0); await shot("market")
	# أمر الوقوف
	life.look(); life.act()
	ok("told to stay: they stay", herd.drive == null and mine[1].home == mine[1].position and hud.place_lbl.text == "إبلك واقفة هنا")
	# الحفظ والنوم في النص
	life.look(); life.act()
	ok("and start again", herd.drive != null)
	var js: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	SaveGame.restore(main, js); await frames(3); pl.set_process(false)
	ok("loading stops it cleanly", herd.drive == null)
	life.look(); if life._act == "drive": life.act()
	hour(20.0); upd(); ok("sleeping stops it", herd.drive == null)
	# بيع واحد منهم وهو ماشي
	hour(9.0); upd(); life.look(); if life._act == "drive": life.act()
	var gone_c: Camel = herd.drive.members[0].c if herd.drive else null
	if gone_c: herd.drop(gone_c); upd()
	ok("one leaves the herd: the rest go on", gone_c != null and herd.drive != null and not herd.drive.has(gone_c))
	# النزول جنب المراح
	bk._key = ""; bk.sync()
	at(home + Vector2(-30, 0)); pl.ride.position = pl.pos
	herd.start_drive([bk.mine()[2]] as Array[Camel], here())
	pl.mount_t = 0.0; pl.toggle_mount(); bk.tick()
	ok("getting off at home sends them to the pen", herd.drive == null and hud.place_lbl.text == "إبلك رجعت المراح", hud.place_lbl.text)
	# الصفارة: اليد على الخشم
	hour(9.0); pl.set_process(true); await frames(20)
	pl.human.whistle()
	var sk: Skeleton3D = pl.human.skel
	var best := 9.0
	var h := sk.find_bone("head"); var w := sk.find_bone("wrist.L")
	var low := (sk.get_bone_global_pose(w).origin - sk.get_bone_global_pose(h).origin).y
	var wp: WhistlePose = pl.human._whistle
	var pos := [Vector3.ZERO, Vector3.ZERO]
	wp.modification_processed.connect(func() -> void: pos[0] = sk.get_bone_global_pose(w).origin; pos[1] = sk.get_bone_global_pose(h).origin)
	for i in 400:
		await get_tree().process_frame
		if pos[0] != Vector3.ZERO: best = minf(best, (pos[0] as Vector3).distance_to(pos[1]))
		if wp.t > 0.6 and i > 3 and not DebugShot.args.has("_done") and DebugShot.args.has("out"):
			DebugShot.args["_done"] = true
			pl.set_process(false)
			var y := pl.human.rotation.y
			view(pl.human.position, y - 0.5, 1.9, 1.75, 1.5)
			await shot("whistle", 1)
			pl.set_process(true)
		if not wp.active: break
	ok("the hand goes to the mouth and comes back", best < 0.26 and low < -0.3 and not wp.active, "closest %.2f m, before %.2f" % [best, low])

func _stray() -> void:
	SaveGame.new_game(); hour(8.0); await frames(20); pl.set_process(false)
	var s := bk.stray
	var good := 0
	var t0 := Time.get_ticks_usec()
	var worst := 0
	var places := []
	for k in 300:
		var t1 := Time.get_ticks_usec()
		var p := s.place(k)
		worst = maxi(worst, Time.get_ticks_usec() - t1)
		if p != Vector2.INF: good += 1; places.append([p, k])
	ok("there are places to get lost in", good >= 20, "%d of 300, worst try %.1f ms" % [good, worst / 1000.0])
	ok("none in town, water or fields", places.all(func(e: Array) -> bool: return herd.free_ground(e[0])))
	at(herd.home_pen() + Vector2(-20, 0))
	hour(8.0, 5)
	for i in 8: bk.tick()
	ok("never before your eyes", s.d().is_empty())
	hour(1.0, 3); life.skipped(1.0, 1); hour(8.0, 3); s.slept = true; bk.tick()
	ok("not in the first days", s.d().is_empty())
	hour(8.0, 5)
	for i in 200: s.slept = true; bk.tick(); if not s.d().is_empty(): break
	ok("after a night one is missing", not s.d().is_empty(), hud.place_lbl.text)
	var c := s.camel()
	await shot("lost", 12)
	ok("the ledger says so and hides the place", bk.where(c).begins_with("ضايع") and bk.call_block(c) != "" and not bk.at_home(c))
	hud.open_life({}); hud.life_panel.show_tab("herd"); hud.life_panel._open_one(c.uid); await shot("ledger", 20); hud.life_panel.close()
	bk.tick()
	var line := s.trail()
	var end := Vector2(s.d()["x"], s.d()["z"])
	ok("the tracks run from the pen to the camel", line[0].distance_to(s.gate()) < 1.0 and line[-1].distance_to(end) < 1.5, "%.0f m" % RoadGraph.length(line))
	at(line[0] + Vector2(-2, 0)); s.tick()
	ok("tracks lie on the ground here", s.tracks.visible and s.tracks.multimesh.visible_instance_count > 25, str(s.tracks.multimesh.visible_instance_count))
	var hd := line[20] - line[0]
	view(Vector3(line[8].x, WorldData.get_height(line[8].x, line[8].y), line[8].y), atan2(-hd.x, -hd.y), 6.5, 3.0, 0.2); await shot("tracks")
	# حفظ في النص
	var js: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	SaveGame.new_game(); await frames(3); bk.tick()
	ok("a new journey has no lost camel and no tracks", s.d().is_empty() and not s.tracks.visible)
	SaveGame.restore(main, js); await frames(3); pl.set_process(false); bk.tick()
	c = s.camel()
	ok("saved and loaded: same tracks", c != null and s.trail() == line and xz(c).distance_to(end) < 0.1)
	# نتبع الأثر
	var shown := true; var hits := 0; var us := 0; var n := 0
	for i in range(0, line.size(), 5):
		pl.pos = Vector3(line[i].x, 0, line[i].y)
		if i % 60 == 0: main.world.load_around(line[i])
		t0 = Time.get_ticks_usec(); bk.tick(); us = maxi(us, Time.get_ticks_usec() - t0); n += 1
		upd()
		if s.d().is_empty(): hits = i; break
		shown = shown and s.tracks.multimesh.visible_instance_count > 12
	ok("following the tracks finds it", s.d().is_empty() and shown and xz(c).distance_to(here()) < 16.0 and hud.place_lbl.text.begins_with("لقيت"), "%s  (worst tick %.1f ms)" % [hud.place_lbl.text, us / 1000.0])
	ok("the tracks go away and the next is days off", not s.tracks.visible and bk.st()["stray_next"] >= 10, str(bk.st()["stray_next"]))
	view(c.position, 0.7, 9.0, 3.0); await shot("found")
	ok("it can be sent home", not bk.at_home(c)); bk.send_home(c); ok("home again", bk.at_home(c))
	# ما فتّشنا: بيرجع براهو
	s.lose(c, places[0][0], places[0][1]); at(herd.home_pen() + Vector2(-20, 0)); bk.tick()
	var d0 := Living.today()
	hour(8.0, d0 + 2); bk.tick(); ok("still missing after two days", s.is_lost(c))
	hour(8.0, d0 + 3); bk.tick(); ok("on the third it comes home alone", s.d().is_empty() and bk.at_home(c), hud.place_lbl.text)
	for bad: Variant in [{"stray": 5}, {"stray": {"uid": 1, "x": "a"}}, {"stray_next": "x"}, null]: ok("a broken ledger is repaired", HerdBook.fix(bad)["stray"] == {} and HerdBook.fix(bad)["stray_next"] == Stray.FIRST)
	SaveGame.new_game()
