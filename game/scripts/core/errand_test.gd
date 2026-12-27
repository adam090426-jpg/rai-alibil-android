extends Node
## فحص المشاوير الكبيرة والوصول السريع: godot --headless --path game res://scripts/core/errand_test.tscn -- --errandtest --mobile   (بصور من غير headless: --out=بداية_الاسم)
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

## نمشي للنقطة بالراكبينو
func to(p: Vector2) -> void:
	main.world.load_around(p)
	if pl.on_moto: pl.veh.place(p, 0.4); pl.veh.v = 0.0
	pl.place_at(p.x, p.y); life.look()
func hour(h: float, day := 1) -> void: WorldClock.set_t(day * 24.0 + h); life._last = WorldClock.t

func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void: print("ERRANDTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud
	WorldClock.frozen = false; main.set_process(false); WorldClock.running = false
	SaveGame.new_game(); hud.start_game(); pl.set_process(false); life.set_process(false)
	hud.guide.set_process(false)
	hour(9.5)
	var er := life.errands
	var home := WorldData.start_pos()
	pl.start_at(WorldData.start_places()[0])
	var car: Motorbike = pl.car("cruiser")
	ok("the car is there", car != null and Errands.has_car(pl))
	# --- كل المشاوير من أول خطوة لآخر خطوة
	var from := {"home": {"kind": "home", "name": "فريق أهلك", "pos": home}, "camp": {"kind": "camp", "name": WorldData.villages[1]["name"], "pos": Vector2(WorldData.villages[1]["x"], WorldData.villages[1]["z"])},
		"shop": {"kind": "shop", "name": "دكان", "pos": Vector2(WorldData.market["x"], WorldData.market["z"])}}
	for f: Dictionary in WorldData.facilities: if f["kind"] in Errands.OFFICE and not from.has(f["kind"]): from[f["kind"]] = {"kind": "office", "fkind": f["kind"], "id": f["id"], "name": f["name"], "pos": Vector2(f["x"], f["z"])}
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for id: String in Errands.DEFS:
		var df: Dictionary = Errands.DEFS[id]
		var o := {}
		for k: String in df["from"]:
			if from.has(k): o = er._make(id, from[k], rng)
			if not o.is_empty(): break
		if o.is_empty(): ok(id + " can be offered", false); continue
		hour(10.0)
		var before := life.money()
		er.accept(o)
		ok(id + ": accepted, the way is set", er.active() and hud.guide.has_dest and life.offers(from["home"]).is_empty(), "%d m, %d pounds" % [o["m"], o["pay"]])
		var good := true
		var why := ""
		var n: int = df["steps"].size()
		if df.has("car"):
			to(Vector2(er.step()["x"], er.step()["z"]) + Vector2(0, 14))
			er.act(); good = er.d()["i"] == 0 and life.label == "تعال بالعربية"; why = "needs the car: " + life.label
			pl.near_moto = true; pl.veh = car; pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0
		for i in n:
			if not er.active(): good = false; why = "ended early"; break
			var s := er.step()
			if s.has("open"): hour(clampf(10.0, s["open"][0] + 0.2, s["open"][1] - 0.2))
			to(Vector2(s["x"], s["z"]) + Vector2(0, 14))
			if life._act != "errand" or life.label != s["act"]: good = false; why = "%s: button says «%s»" % [s["to"], life.label]
			life.act(); life.gear.tick()
			if i < n - 1 and (er.cargo() == "" or (df.has("car") and car._cargo == null)): good = false; why = "nothing is carried after " + s["to"]
			if id == "kids" and i == 0: pl.cam.position = car.position + Vector3(3.5, 2.6, -4.2); pl.cam.look_at(car.position + Vector3(0, 0.9, 0)); await shot("_kids")
			if i == 0:                                    # حفظ ورجوع في النص
				var e := er.d().duplicate(true)
				var back := Living._fix(JSON.parse_string(JSON.stringify(life.d())))
				if JSON.stringify(back["errand"]) != JSON.stringify(e): good = false; why = "save changes it"
		ok(id + ": all %d steps, paid" % n, good and not er.active() and life.money() == before + int(o["pay"]) and not hud.guide.has_dest, why)
		if pl.on_moto: pl.veh.v = 0.0; pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0
		pl.near_moto = false
	ok("nothing is left on the car", car._cargo == null)
	ok("ten jobs are counted", life.d()["errands"] == Errands.DEFS.size())
	# --- اتأخر، وقفل، وخلّاها، وحفظة خربانة
	var o := er._make("medicine", from["home"], rng)
	hour(8.0); er.accept(o)
	ok("a fast job has an hour", float(er.d()["by"]) > WorldClock.t + 1.0 and er.time_text().begins_with("قبل"), er.time_text())
	er.d()["i"] = 1; hour(8.0, 3); to(Vector2(er.step()["x"], er.step()["z"]) + Vector2(0, 14))
	var m0 := life.money(); er.act()
	ok("late: half the pay, no fine", absi(life.money() - m0 - int(o["pay"]) / 2) <= 5 and life.money() > m0)
	hour(20.0); er.accept(er._make("paper", from["shop"], rng)); to(Vector2(er.step()["x"], er.step()["z"]) + Vector2(0, 14)); er.act()
	ok("a closed office says so", er.d()["i"] == 0 and er.block().begins_with("قافل"), er.block())
	m0 = life.money(); er.cancel()
	ok("leaving it costs nothing", not er.active() and life.money() == m0 and not hud.guide.has_dest)
	for bad: Variant in [{"id": "medicine"}, {"id": "nope", "i": 0, "by": 0, "pay": 5, "steps": []}, {"id": "bread", "i": 9, "by": 0, "pay": 1, "steps": [{}, {}]}, 7, {"id": "bread", "i": 0, "by": 0, "pay": 1, "steps": [{"to": 4}, {}]}]: ok("a broken save is dropped", Errands.fix(bad).is_empty())
	# --- العرض في كل مكان
	hour(10.0)
	var offered := 0; var bad_text := ""
	for k: String in from:
		for day in 3:
			hour(10.0, day + 1)
			var q := er.offer(from[k])
			if not q.is_empty(): offered += 1
			if not q.is_empty() and hud.font.get_string_size(er.about(q), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > LifePanel.W - 80 - 172: bad_text += er.about(q) + " | "
	ok("offers in most places", offered >= from.size() * 2, "%d of %d" % [offered, from.size() * 3])
	ok("the text fits its row", bad_text == "", bad_text)
	for f: Dictionary in WorldData.facilities:
		if f["kind"] == "prison": to(Vector2(f["x"], f["z"]) + Vector2(3, 9)); ok("the prison office answers by day", life.here.get("kind") == "office", str(life.here)); hour(22.0); life.look(); ok("and not at night", life.here.is_empty())
	# --- الوصول السريع
	hour(9.0)
	var jo := life.journey
	life.d()["been"] = []
	var far: Dictionary = WorldData.start_places().filter(func(s: Dictionary) -> bool: return s["id"] == "village_3")[0]
	to(home); hud.guide.set_dest(far["pos"], far["name"])
	ok("not before you have been there", jo.block(far["pos"]).begins_with("أول مرة"), jo.block(far["pos"]))
	to(far["pos"]); jo._t = 0.0; jo.tick(0.0); ok("a visit is remembered", jo.been("village_3"))
	to(home); ok("now it is open", jo.block(far["pos"]) == "", jo.block(far["pos"]))
	ok("but not for any point", jo.block(far["pos"] + Vector2(90, 0)) != "")
	life.accept({"what": "شوال سكر", "to": "x", "id": "x", "x": 0.0, "z": 0.0, "pay": 5, "m": 1.0}); ok("not with a delivery", jo.block(far["pos"]) != ""); life.cancel()
	hud.toggle_map(); hud.guide.set_dest(far["pos"], far["name"]); hud.big.layout(); await shot("_map"); hud.close_map()
	var t0 := WorldClock.t; var food := life.need("food")
	hud.guide.set_dest(far["pos"], far["name"])
	await jo.go(far["pos"])
	ok("arrived beside it, on free ground", life._here().distance_to(far["pos"]) < 80.0 and Collision.collide(pl.pos, 0.4).distance_to(pl.pos) < 0.05, "%.0f m" % life._here().distance_to(far["pos"]))
	ok("the hours passed", WorldClock.t - t0 > 4.0 and WorldClock.t - t0 < 40.0 and (life.need("food") < food or food == 0.0), "%.1f h" % (WorldClock.t - t0))
	pl.near_moto = true; pl.veh = car; pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0
	t0 = WorldClock.t
	hud.guide.clear(); await jo.go(WorldData.start_places()[0]["pos"])
	ok("the car comes with you, and is faster", car.position.distance_to(pl.pos) < 3.0 and life._here().distance_to(home) < 90.0 and WorldClock.t - t0 < 12.0, "%.1f h" % (WorldClock.t - t0))
	pl.veh.v = 0.0; pl.toggle_mount()
	hour(10.0)
	to(from["shop"]["pos"]); life.here = from["shop"]; hud.open_life(from["shop"]); await shot("_offer")
	var q := er.offer(from["shop"]); if not q.is_empty(): er.accept(q)
	hud.life_panel.open(from["shop"]); await shot("_active")
	print("ERRANDTEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)
