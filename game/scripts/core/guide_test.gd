extends Node
## فحص سقي القطيع، وجمل الجيران الضايع، ودليل أول مرة:
## godot --headless --path game res://scripts/core/guide_test.tscn -- --guidetest --mobile --part=water|search|coach --cfg=user://guide_test.cfg     (coach بشاشة، وصور بـ --out=بداية_الاسم)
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
func gy(p: Vector2) -> Vector3: return Vector3(p.x, WorldData.get_height(p.x, p.y), p.y)
func view(p: Vector3, side: float, d: float, h: float, up := 1.2) -> void:
	pl.cam.position = p + Vector3(sin(side) * d, h, cos(side) * d); pl.cam.look_at(p + Vector3(0, up, 0))
func upd(n := 1) -> void: for i in n: herd.update(DT, pl.pos.x, pl.pos.z)
func said() -> String: return hud.place_lbl.text

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("GUIDETEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud; bk = life.book; herd = main.herd
	WorldClock.frozen = false; main.set_process(false); WorldClock.running = false
	SaveGame.new_game(); hud.start_game(); hour(9.0)
	var part: String = DebugShot.args.get("part", "all")
	if part in ["all", "water"]: await _water()
	if part in ["all", "search"]: await _search()
	if part in ["all", "coach"]: await _coach()
	print("GUIDETEST %s DONE  fails=%d" % [part, _fails])
	get_tree().quit(1 if _fails else 0)

# ------------------------------------------------------------------ السقي
func _water() -> void:
	var h: Dictionary = WorldBuilder._big_hafir()
	var o := Vector2(h["x"], h["z"])
	ok("the home pond is the one that keeps water", h["serves"] == "camp_1", str(h["name"]))
	var r := WorldBuilder.shore(h)
	ok("there is water today", r > 10.0, "%.1f m" % r)
	# الحافة المحسوبة = الأرض لاقت الموية فعلاً
	main.world.load_around(o); main.world.set_water(WorldClock.water)
	var pond: MeshInstance3D = main.world.ponds[WorldData.hafirs.find(h)]
	var gap := 0.0
	for i in 12: gap = maxf(gap, absf(WorldData.compute_height(o.x + cos(i * 0.52) * r, o.y + sin(i * 0.52) * r) - pond.position.y))
	ok("the shore is where ground meets water", gap < 0.35, "worst %.2f m" % gap)
	at(o + Vector2(r + 12, 0)); await frames(15); pl.set_process(false)
	for i in 12: hud._process(0.3); life.look()
	ok("nobody near: no button", bk.can_water().is_empty() and life._act != "water")
	var mine := bk.mine()
	var n0: Camel = life.milkers()[0]
	var list: Array[Camel] = [mine[1], mine[2], mine[3], n0]
	for c in mine: if c.build_name == "Calf": list.append(c); break
	var uniq: Array[Camel] = []
	for c in list: if not uniq.has(c): uniq.append(c)
	for i in uniq.size():
		var q := herd._clear(o + Vector2(r + 20.0 + 2.0 * (i % 2), -8.0 + 4.0 * i), 1.0)
		uniq[i].position = gy(q); uniq[i].placed = true; uniq[i].day_phase = LifeClock.herd_phase(uniq[i].day_k)
	life.look()
	ok("camels by the pond: the button offers water", life._act == "water" and hud.act_btn.visible and hud.act_btn.text == "اسقي إبلك" and hud.act_btn.icon_name == "drop", hud.act_btn.text)
	await shot("offer", 20)
	life.act()
	ok("they set off", herd.water != null and herd.water.members.size() == uniq.size(), said())
	var close := 99.0; var deep := 0; var most := 0; var us := 0; var n := 0
	var snap := false
	while herd.water and n < 2400:
		var t0 := Time.get_ticks_usec(); upd(); us += Time.get_ticks_usec() - t0; n += 1
		if n % 8 == 0: bk.tick()
		if herd.water == null: break
		var down := herd.water.members.filter(func(m: HerdWater.Member) -> bool: return m.at_water)
		most = maxi(most, down.size())
		for a: HerdWater.Member in down:
			for b: HerdWater.Member in down: if a != b: close = minf(close, xz(a.c).distance_to(xz(b.c)))
			if xz(a.c).distance_to(o) < r - 0.6: deep += 1
		if not snap and down.size() == herd.water.members.size() and down.all(func(m: HerdWater.Member) -> bool: return m.t > 4.0):
			snap = true
			var c: Camel = down[down.size() / 2].c
			var side := atan2(xz(c).x - o.x, xz(c).y - o.y)
			view(c.position, side - 1.15, 9.0, 3.2, 0.8); await shot("drink", 3)
			view(c.position, side + 1.45, 5.0, 1.6, 0.6); await shot("drink_close", 3)
	for i in 3: bk.tick()
	ok("all drink side by side, feet at the edge", most == uniq.size() and close > 2.0 and deep == 0, "%d at once, closest %.1f m, %d s, %.2f ms a frame" % [most, close, n / 30, us / 1000.0 / n])
	ok("written down", uniq.all(func(c: Camel) -> bool: return bk.fresh(c.uid)) and said().begins_with("شربو"), said())
	ok("not offered twice", not bk.can_water().any(func(c: Camel) -> bool: return uniq.has(c)))
	upd(2400)
	ok("and go home by themselves", uniq.all(func(c: Camel) -> bool: return xz(c).distance_to(herd.home_pen()) < 60.0), str(uniq.map(func(c: Camel) -> int: return roundi(xz(c).distance_to(herd.home_pen())))))
	# اللبن: الشاربة ضعف
	at(xz(n0) + Vector2(1.5, 0)); life.look()
	life._naga = life.milkers().find(n0)
	life.milk()
	ok("a camel that drank gives more milk", life.bag("milk") == Living.MILK_WET, said())
	ok("the note says so", bk.note(n0).contains("لبن كتير") and bk.note(n0).contains("شربت"), bk.note(n0))
	var dry: Camel = life.milkers()[1]
	life._naga = 1; dry.position = n0.position
	st_erase(dry.uid); life._naga = life.milkers().find(dry); life.milk()
	ok("a thirsty one gives what it always gave", life.bag("milk") == Living.MILK_WET + 1)
	# الحفظ
	var js: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	hour(18.0, 3); ok("thirsty again after a day and some", not bk.fresh(n0.uid))
	SaveGame.restore(main, js); await frames(3); pl.set_process(false)
	ok("saved and loaded", bk.fresh(n0.uid) and not bk.fresh(dry.uid))
	for bad: Variant in [{"drank": 4}, {"drank": {"x": 1, "7": "a"}}, {}]: ok("a broken ledger is repaired", HerdBook.fix(bad)["drank"] == {})
	# وسط السقي: نوم، وركوب، وتحميل
	var again := func() -> void:
		bk.st()["drank"] = {}
		at(o + Vector2(r + 12, 0))
		for i in 3: mine[i + 1].position = gy(o + Vector2(r + 20.0, -4.0 + 4.0 * i)); mine[i + 1].placed = true
		life.look(); life.act(); upd(20)
	mine = bk.mine()
	hour(9.0); upd(); again.call(); ok("again", herd.water != null)
	hour(20.0); upd(); ok("sleeping stops it", herd.water == null)
	hour(9.0, 2); upd(); again.call()
	js = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide))); SaveGame.restore(main, js); await frames(2); pl.set_process(false)
	ok("loading stops it", herd.water == null)
	mine = bk.mine(); again.call()
	mine[1].ridden = true; upd(); ok("the ridden one leaves, the rest go on", herd.water != null and not herd.water.has(mine[1])); mine[1].ridden = false
	herd.end_water()
	# من السوقة: الواصلين بيشربو
	bk.st()["drank"] = {}; at(o + Vector2(r + 14, 0))
	pl.near_camel = mine[0]; mine[0].position = pl.pos; pl.mount_t = 0.0; pl.toggle_mount()
	bk.set_name_of(mine[1].uid, "برق"); bk.set_name_of(mine[2].uid, "صقر")
	for i in 2: mine[i + 1].position = gy(o + Vector2(r + 22.0, -3.0 + 6.0 * i))
	bk.start_drive(); life.look()
	ok("driving them to the pond: water comes first", herd.drive != null and life._act == "water", life.label)
	life.act(); ok("the drive turns into drinking", herd.drive == null and herd.water != null and herd.water.has(mine[1]))
	# حفير ناشف في آخر الصيف
	herd.end_water(); WorldClock.water = 0.1
	var small: Dictionary = WorldData.hafirs.filter(func(e: Dictionary) -> bool: return e["id"] != h["id"])[0]
	ok("a dry pond offers nothing", WorldBuilder.shore(small) == 0.0 and WorldBuilder.shore(h) > 2.0, "home pond %.1f m" % WorldBuilder.shore(h))
	SaveGame.new_game()

func st_erase(uid: int) -> void: bk.st()["drank"].erase(str(uid))

# ------------------------------------------------------------------ جمل الجيران
func _search() -> void:
	await frames(10); pl.set_process(false)
	var se := life.search
	var home := {}
	for c: Dictionary in WorldData.camps: if c.get("home", false): home = Living.station(Vector2(c["x"], c["z"]))
	var worst := 0; var got := 0; var pays := []; var names := {}
	for day in range(1, 25):
		hour(9.0, day)
		var t0 := Time.get_ticks_usec(); var o := se.offer(home); worst = maxi(worst, Time.get_ticks_usec() - t0)
		if o.is_empty(): continue
		got += 1; pays.append(o["pay"]); names[o["name"]] = true
		if not herd.free_ground(Vector2(o["x"], o["z"])) or not Neighbour.places().any(func(p: Dictionary) -> bool: return p["name"] == o["name"]): ok("a real place and open ground", false, str(o))
	ok("the family hears of one on most days", got >= 14, "%d of 24 days, pay %s to %s, %s, worst %.0f ms" % [got, pays.min(), pays.max(), names.keys(), worst / 1000.0])
	var all := 0
	for p: Dictionary in Neighbour.places():
		var any := false
		for day in range(1, 7): hour(9.0, day); any = any or not se.offer({"kind": "camp", "name": p["name"], "pos": p["pos"]}).is_empty()
		if any: all += 1
	ok("camps and villages offer their own", all >= Neighbour.places().size() / 2, "%d of %d places in 6 days" % [all, Neighbour.places().size()])
	ok("a shop does not", se.offer({"kind": "shop", "name": "x", "pos": here()}).is_empty())
	var day := 1
	while true:
		hour(9.0, day)
		if not se.offer(home).is_empty(): break
		day += 1
	var o := se.offer(home)
	at(home["pos"] + Vector2(3, 3)); await frames(3); life.look()
	hud.open_life(home); await shot("work", 20)
	var money := life.money()
	se.accept(o); hud.life_panel.close()
	ok("taken: the guide points at the first track", se.active() and hud.guide.has_dest and hud.guide.dest.distance_to(Vector2(o["gx"], o["gz"])) < 2.0, said())
	hud.open_life({}); await shot("wallet", 20); hud.life_panel.close()
	var c := se.camel()
	ok("one stranger's camel stands there, not to be ridden yet", c != null and not c.rideable and xz(c).distance_to(Vector2(o["x"], o["z"])) < 1.0 and bk.mine().size() == herd.player_camels())
	ok("no second offer meanwhile", se.offer(home).is_empty())
	var line := se.trail()
	at(line[0]); se.tick()
	ok("its tracks lie here", se.tracks.visible and se.tracks.multimesh.visible_instance_count > 25, str(se.tracks.multimesh.visible_instance_count))
	var hd := line[20] - line[0]
	view(gy(line[8]), atan2(-hd.x, -hd.y), 6.5, 3.0, 0.2); await shot("tracks")
	# حفظ في نص الأثر
	at(line[line.size() / 2]); for i in 40: se.d()["seen"] = mini(int(se.d()["seen"]) + 120, line.size() / 2)
	var js: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	SaveGame.new_game(); await frames(3); se.tick()
	ok("a new journey has none", not se.active() and se.camel() == null and not se.tracks.visible)
	SaveGame.restore(main, js); await frames(3); pl.set_process(false); se.tick()
	c = se.camel()
	ok("saved and loaded in the middle", se.active() and c != null and se.trail() == line and int(se.d()["seen"]) > 0)
	var shown := true
	for i in range(line.size() / 2, line.size(), 5):
		pl.pos = Vector3(line[i].x, 0, line[i].y)
		if i % 60 < 5: main.world.load_around(line[i])
		se.tick(); upd()
		if se.found(): break
		shown = shown and se.tracks.multimesh.visible_instance_count > 12
	ok("following the tracks finds it", se.found() and shown and c.rideable and not se.tracks.visible, said())
	ok("now the guide points at its people", hud.guide.has_dest and hud.guide.dest.distance_to(Vector2(o["px"], o["pz"])) < 2.0)
	at(xz(c) + Vector2(5, 0)); view(c.position, 0.7, 9.0, 3.0); await shot("found")
	# راكبو، وحفظ وهو راكبو
	at(xz(c) + Vector2(2, 0)); pl.near_camel = c; pl.mount_t = 0.0; pl.toggle_mount()
	ok("you can ride it", pl.ride == c)
	js = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	SaveGame.restore(main, js); await frames(3); pl.set_process(false)
	c = se.camel()
	ok("saved and loaded on its back", pl.ride != null and pl.ride == c and se.found())
	ok("it cannot be dropped while ridden", se.cancel() != "" and se.active())
	life.look(); ok("not there yet", life._act != "return")
	var to := Vector2(o["px"], o["pz"])
	main.world.load_around(to)
	pl.pos = gy(to + Vector2(30, 0)); c.position = pl.pos
	se.tick(); life.look()
	ok("at its people: hand it over", life._act == "return" and hud.act_btn.text.begins_with("سلّم ال"), life.label)
	money = life.money()
	life.act()
	ok("paid, on your feet, and it stays with them", life.money() == money + int(o["pay"]) and pl.ride == null and not se.active() and c.owner_id == "camp" and not c.rideable, said())
	pl.set_process(true); await frames(12); pl.set_process(false); view(c.position, 0.9, 11.0, 4.0); await shot("home")
	ok("nothing new for two days", se.offer(home).is_empty() and life.d()["search_next"] == Living.today() + Neighbour.REST and not hud.guide.has_dest)
	var before := herd.camels.size()
	at(home["pos"]); se.tick()
	ok("gone from the world once we are far", herd.camels.size() == before - 1 and se._left == null)
	# سوقو مع إبلك
	day = Living.today() + 2
	while true:
		hour(9.0, day)
		if not se.offer(home).is_empty(): break
		day += 1
	se.accept(se.offer(home)); c = se.camel()
	var spot := herd._clear(home["pos"] + Vector2(-40, 0), 1.2)
	at(spot + Vector2(6, 0)); c.position = gy(spot); c.home = c.position; se.tick()
	pl.near_camel = bk.mine()[0]; bk.mine()[0].position = pl.pos; pl.mount_t = 0.0; pl.toggle_mount(); life.look()
	ok("or drive it beside your own", bk.can_drive().has(c) and life._act == "drive", life.label)
	bk.start_drive(); ok("it follows", herd.drive != null and herd.drive.has(c)); herd.end_drive()
	pl.mount_t = 0.0; pl.toggle_mount()
	# خلّيناهو
	ok("leaving the job costs nothing", se.cancel() == "" and not se.active() and life.d()["money"] >= 0)
	for bad: Variant in [{"search": 5}, {"search": {"name": "x"}}, {"search_next": "a"}]:
		var fx := Living._fix(bad); ok("a broken save is repaired", fx["search"] == {} and fx["search_next"] == 0)
	# أهلو لقوهو
	day = Living.today() + 2
	while true:
		hour(9.0, day)
		if not se.offer(home).is_empty(): break
		day += 1
	se.accept(se.offer(home)); hour(9.0, Living.today() + Neighbour.STAY); at(home["pos"]); se.tick()
	ok("too late: its people found it", not se.active() and said().contains("براهم"), said())
	SaveGame.new_game()

# ------------------------------------------------------------------ دليل أول مرة
func tick_coach() -> void: hud.coach._t = 0.0; hud._process(0.05); hud.coach._process(0.05)
func aimed(b: Control) -> bool: return hud.coach._ring.visible and hud.coach._ring.position.distance_to(b.get_global_rect().get_center()) < 2.0
func fits(n: String) -> void:
	var vs := hud.root.get_viewport_rect()
	var r := hud.coach.get_global_rect()
	var bad := []
	for c: Control in [hud.minimap, hud.needs, hud.stats, hud.set_btn, hud.time_btn, hud.wallet_btn, hud.mount_btn, hud.act_btn, hud.jump_btn, hud.run_btn, hud.place_lbl, hud.guide_bar]:
		var q := c.get_global_rect()
		if c == hud.place_lbl: q.size.y = hud.place_lbl.get_line_count() * 46.0
		if c.is_visible_in_tree() and q.intersects(r): bad.append(c.text if "text" in c else str(c.get_global_rect()))
	var tx := hud.coach._text
	ok("the card is clear of everything: " + n, vs.encloses(r) and bad.is_empty() and tx.position.y + tx.get_minimum_size().y <= hud.coach.size.y, "%s lines %d %s" % [r, tx.get_line_count(), str(bad) + " text ends %.0f" % (tx.position.y + tx.get_minimum_size().y)])

func _coach() -> void:
	pl.start_at(WorldData.start_places().filter(func(p: Dictionary) -> bool: return p["id"] == "home")[0])
	await frames(20)
	ok("tests and old saves do not start it", not hud.coach.on() and not hud.coach.visible)
	hud.coach.start(); tick_coach(); await frames(3)
	ok("step one: walk", hud.coach.visible and hud.coach._title.text.begins_with("1 من 5"), hud.coach._title.text)
	ok("the ring is on the stick", hud.coach._ring.visible and hud.coach._ring.position.distance_to(hud._joy_rest()) < 1.0)
	hud._place_hide = 0.0; fits("walk"); await shot("walk", 15)
	pl.set_process(false)
	for i in 12: pl.pos.x += 0.8; tick_coach()
	ok("walking does it", "walk" in hud.coach.st()["done"], hud.coach._title.text)
	pl.near_camel = null; tick_coach(); fits("ride")
	var cam: Camel = bk.mine()[1]
	pl.set_process(true); cam.position = pl.pos + Vector3(2.4, 0, 0); cam.placed = true; cam.wait = 60.0; cam.target = null
	await frames(4); tick_coach()
	ok("the ring moves to the mount button", hud.mount_btn.visible and aimed(hud.mount_btn), hud.coach._text.text); await shot("ride", 15)
	pl.mount_t = 0.0; pl.toggle_mount(); await frames(2); tick_coach()
	ok("riding does it, naming is next", hud.coach._title.text.contains("سمّي") and aimed(hud.wallet_btn), hud.coach._title.text)
	fits("name"); await shot("name", 15)
	bk.set_name_of(cam.uid, "برق"); tick_coach()
	ok("then calling, but off the camel first", hud.coach._title.text.contains("نادي") and aimed(hud.mount_btn), hud.coach._text.text); fits("call")
	pl.set_process(false); pl.mount_t = 0.0; pl.toggle_mount(); pl.near_camel = null
	var far := pl._free_near(here() + Vector2(24, 0), 0.6); pl.pos = gy(far); pl.set_process(true); await frames(3)
	pl.moto.position = pl.pos + Vector3(60, 0, 0); bk.tick(); await frames(3); tick_coach()
	ok("the call button is shown", hud.coach._text.text.contains("صفّر") and aimed(hud.mount_btn), hud.mount_btn.text)
	bk.call_camel(cam); tick_coach()
	ok("last: a parcel", hud.coach._title.text.begins_with("5 من 5"), hud.coach._title.text); fits("job")
	herd.stop_calls()
	life.accept({"what": "شوال سكر", "to": "x", "id": "x", "x": 0.0, "z": 0.0, "m": 100.0, "pay": 20}); tick_coach()
	ok("all done: a goodbye and it never returns", not hud.coach.on() and hud.coach.visible and not hud.coach.skip.visible and GraphicsSettings.coached, hud.coach._title.text); await shot("bye", 15)
	for i in 40: hud.coach._process(0.2)
	ok("and it leaves", not hud.coach.visible)
	# تخطّي باللمس
	hud.coach.start(); tick_coach(); await frames(3)
	for down: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0; e.pressed = down; e.position = hud.root.get_viewport().get_final_transform() * hud.coach.skip.get_global_rect().get_center() if false else hud.coach.skip.get_global_rect().get_center()
		hud._input(e)
	ok("skip by touch", not hud.coach.on() and not hud.coach.visible)
	# من الإعدادات
	hud.open_settings(); await shot("settings", 15); hud.settings.teach.emit(); tick_coach()
	ok("again from the settings", hud.coach.on() and hud.coach.visible and not hud.settings.visible)
	hud.open_map(); hud.coach._process(0.1); ok("not over the big map", not hud.coach.visible); hud.close_map()
	# الحفظ، وأي ترتيب
	hud.coach.did("name"); hud.coach.did("name")
	var js: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	hud.coach.stop(); SaveGame.restore(main, js); await frames(3)
	ok("saved in the middle", hud.coach.on() and hud.coach.st()["done"] == ["name"], str(hud.coach.st()))
	# الإبل بعيدة: الشغل أول
	hud.coach.did("walk"); pl.set_process(false); pl.pos += Vector3(900, 0, 0); tick_coach()
	ok("no camel near: work comes first", hud.coach._title.text.contains("أمانة"), hud.coach._title.text)
	# رحلة جديدة بالطريق العادي: أول مرة بس
	var home: Dictionary = WorldData.start_places().filter(func(p: Dictionary) -> bool: return p["id"] == "home")[0]
	DebugShot.args["coach"] = "1"; GraphicsSettings.set_coached(false)
	main._begin(home); await frames(3); tick_coach()
	ok("a first journey starts it", hud.coach.on() and hud.coach.visible and hud.coach._title.text.begins_with("1 من 5"))
	hud.coach.stop(); GraphicsSettings.coached = false; GraphicsSettings._load()
	ok("remembered on the phone", GraphicsSettings.coached)
	main._begin(home); await frames(3); tick_coach()
	ok("the next journey does not", not hud.coach.on() and not hud.coach.visible)
	for bad: Variant in [4, {"on": 1}, {"on": true, "done": "x"}, {"on": true, "done": Coach.STEPS}]: ok("a broken state is repaired", Coach.fix(bad)["done"] is Array and (bad is Dictionary and str(bad.get("done")) == "x") == Coach.fix(bad)["on"])
	SaveGame.new_game()
