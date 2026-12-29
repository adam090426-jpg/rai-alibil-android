extends Node
## فحص البيوت: godot --headless --path game res://scripts/core/home_test.tscn -- --hometest
## الشرا، والدخول من الباب للسرير برجليهو، والنوم بالساعات، والحفظ، والبوفالة. بصور: --out=بداية_اسم_الصورة
var _fails := 0
var main: Node
var life: Living
var pl: Player
var hud: Hud

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func shot(n: String, wait := 30) -> void:
	if not DebugShot.args.has("out"): return
	for i in wait: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(DebugShot.args["out"]) + n + ".png")

func put(p: Vector2) -> void: main.world.load_around(p); pl.place_at(p.x, p.y); life.look()

func view(h: Dictionary, at: Vector2, yaw: float, n: String) -> void:
	if not DebugShot.args.has("out"): return
	put(Homes.world(h, at))
	var a: float = WorldData.plots[Homes.plot_of(h["id"]) * 6 + 4]
	pl.heading = a + yaw + PI; pl.yaw = a + yaw; pl.pitch = 0.2
	pl.set_process(true); await shot(n, 50); pl.set_process(false)

func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void: print("HOMETEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud
	WorldClock.frozen = false; main.set_process(false); WorldClock.running = false
	SaveGame.new_game(); hud.start_game(); pl.set_process(false)
	WorldClock.set_t(24.0 + float(DebugShot.args.get("time", 10.0)))
	var one := str(DebugShot.args.get("home", ""))
	for h: Dictionary in Homes.LIST:
		if one != "" and h["id"] != one: continue
		var id: String = h["id"]
		var j := Homes.plot_of(id)
		ok(id + ": its yard is in the data and empty", j >= 0 and WorldData.plot_rooms(j).size() <= 2)
		var gate := Homes.gate(h)
		main.world.load_around(gate)
		ok(id + ": the gate opens on a street", WorldData.road_dist(gate.x, gate.y) < 14.0, "%.1f" % WorldData.road_dist(gate.x, gate.y))
		var bed := Homes.bed(h)
		var side := Homes.bedside(h)
		var free := Collision.collide(Vector3(side.x, 0, side.y), 0.4)
		ok(id + ": room to stand by the bed", Vector2(free.x, free.z).distance_to(side) < 0.02)
		# يمشي برجليهو: الباب ← الحوش ← البرندة ← باب الأوضة ← السرير
		var hw: float = WorldData.plots[j * 6 + 2] * 0.5
		var hd: float = WorldData.plots[j * 6 + 3] * 0.5
		var r := HomeBuilder._room(hw, hd)
		var route := [Vector2(HomeBuilder.gate_x(hw), hd - 2.0), Vector2(HomeBuilder.gate_x(hw), r.y + 6.6), Vector2(r.x, r.y + 6.2), Vector2(r.x, r.y + 1.0), Homes.local(h, side)]
		if h["rank"] > 0: route.insert(4, Vector2(r.x, r.y - 0.6))
		var at := Vector3(gate.x, 0, gate.y)
		var worst := 0.0
		for q: Vector2 in route:
			var to := Homes.world(h, q)
			for i in 400:
				var d := to - Vector2(at.x, at.z)
				if d.length() < 0.08: break
				var st := d.normalized() * minf(0.09, d.length())
				at = Collision.collide(at + Vector3(st.x, 0, st.y), 0.4)
			worst = maxf(worst, to.distance_to(Vector2(at.x, at.z)))
		ok(id + ": you can walk from the street to the bed", worst < 0.3, "%.2f" % worst)
		# العربية بتخش الحوش
		var car_ok := true
		for z in range(0, 12):
			var p := Homes.world(h, Vector2(HomeBuilder.gate_x(hw), hd + 2.0 - z * 0.75))
			var q := Collision.collide(Vector3(p.x, 0, p.y), 1.05)
			if Vector2(q.x, q.z).distance_to(p) > 0.02: car_ok = false
		ok(id + ": a car fits through the gate", car_ok)
		# الشرا
		put(side)
		ok(id + ": for sale", life.here.get("kind") == "house" and not life.here["own"] and life.label == "البيت للبيع", life.label)
		life.d()["money"] = int(h["price"]) - 1
		ok(id + ": not without the money", life.homes.buy(id) != "" and not Homes.owned(id))
		await view(h, Vector2(HomeBuilder.gate_x(hw) + 1.0, hd + 7.0), 0.1, id + "_gate")
		await view(h, Vector2(HomeBuilder.gate_x(hw), hd - 3.0), 0.75, id + "_yard")
		life.d()["money"] = int(h["price"]) + 50
		put(side)
		hud.open_life(life.here); await shot(id + "_buy"); hud.life_panel._buy_home(id)
		ok(id + ": bought", Homes.owned(id) and life.money() == 50 and life.d()["log"][0]["n"] == -int(h["price"]), hud.life_panel._note.text)
		await shot(id + "_mine"); hud.life_panel.close()
		ok(id + ": the sign is gone", get_tree().get_nodes_in_group(Homes.GROUP).all(func(n: Node3D) -> bool: return n.visible != Homes.owned(str(n.get_meta("home")))))
		life.look(); ok(id + ": sleep by the bed", life._act == "sleep", life.label)
		await view(h, Vector2(r.x + 0.4, r.y + 1.4), 0.25, id + "_bed")
		if h["rank"] > 0: await view(h, Vector2(r.x + 5.6, r.y + 1.6), 0.2, id + "_hall")
		# النوم
		put(side)
		life.d()["rest"] = 10.0; life.d()["food"] = 90.0
		var t0: float = WorldClock.t
		life.act(); await get_tree().process_frame
		ok(id + ": asks how many hours", hud.rest.visible and hud.rest._bed.visible)
		hud.rest._set_hours(5); await shot(id + "_hours")
		pl.set_process(true)
		hud.rest._go.pressed.emit()
		await get_tree().create_timer(1.0).timeout
		ok(id + ": lies on the bed", pl.lying and pl.human.position.distance_to(Vector3(bed.x, pl.human.position.y, bed.y)) < 1.1)
		await shot(id + "_sleep", 2)
		while hud.rest.busy: await get_tree().process_frame
		await get_tree().process_frame
		ok(id + ": slept exactly five hours", absf(WorldClock.t - t0 - 5.0) < 0.05 and life.need("rest") > 99.0, "%.2f h, rest %.0f" % [WorldClock.t - t0, life.need("rest")])
		ok(id + ": up again beside the bed", not pl.lying and Vector2(pl.pos.x, pl.pos.z).distance_to(side) < 0.4)
		var up := pl.human.global_transform.basis.y.normalized().y
		hud.joy = Vector2(0, -1)
		for i in 12: await get_tree().process_frame
		ok(id + ": stands up straight and walks at once", up > 0.99 and pl.human.global_transform.basis.y.normalized().y > 0.99 and pl.speed > 1.0, "%.2f, %.1f m/s" % [up, pl.speed])
		hud.joy = Vector2.ZERO
		await shot(id + "_up", 2)
		pl.set_process(false); pl.speed = 0.0
	# الحفظ
	var st := SaveGame.capture(pl, hud.guide)
	var text := JSON.stringify(st)
	SaveGame.new_game(); ok("a new journey owns nothing", not Homes.owned("edge") and not Homes.owned("market"))
	SaveGame.restore(main, JSON.parse_string(text))
	ok("houses come back from the save", Homes.owned(one if one != "" else "edge") and life.homes.has(one if one != "" else "market"))
	ok("a broken list is repaired", Homes.fix(["x", 4, "edge", "edge"]) == ["edge"] and Homes.fix("no") == [])
	# البوفالة
	var mk := Vector2(WorldData.market["x"], WorldData.market["z"])
	put(mk)
	life.d()["money"] = 10; ok("no Buffalo on credit", life.homes.buy_buffalo() != "" and pl.car("buffalo") == null)
	life.d()["money"] = 2000
	hud.open_life({"kind": "shop", "name": "دكان", "pos": mk}); hud.life_panel.show_tab("own"); await shot("own")
	hud.life_panel._buy_buffalo()
	var b := pl.car("buffalo")
	ok("the Buffalo is parked near you", b != null and life.money() == 200 and Vector2(b.position.x, b.position.z).distance_to(mk) < 90.0, "%.0f m" % (Vector2(b.position.x, b.position.z).distance_to(mk) if b else -1.0))
	hud.life_panel.close()
	print("HOMETEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)
