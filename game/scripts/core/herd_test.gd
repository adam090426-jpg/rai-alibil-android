extends Node
## فحص بيع وشرا الإبل، والحاجات البتتشرى، والأمانة الظاهرة، وعلامات الخريطة:
## godot --headless --path game res://scripts/core/herd_test.tscn -- --herdtest --mobile
## بصور (من غير headless): زيد --out=بداية_اسم_الصورة   و --char=young_man للشاب
var _fails := 0
var main: Node
var life: Living
var pl: Player
var hud: Hud
var bk: HerdBook

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func shot(n: String, frames := 40) -> void:
	if not DebugShot.args.has("out"): return
	for i in frames: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(DebugShot.args["out"]) + n + ".png")

func put(p: Vector2) -> void: main.world.load_around(p); pl.place_at(p.x, p.y); life.look()
func hour(h: float, day := 1) -> void: WorldClock.set_t(day * 24.0 + h); life._last = WorldClock.t
func ids() -> Array: return bk.mine().map(func(c: Camel) -> int: return c.uid)
func frames(n: int) -> void: for i in n: await get_tree().process_frame

## كاميرا على الجنب عشان نشوف الحاجة
func view(at: Vector3, side: float, d: float, h: float, up := 1.2) -> void:
	pl.set_process(false)
	pl.cam.position = at + Vector3(sin(side) * d, h, cos(side) * d)
	pl.cam.look_at(at + Vector3(0, up, 0))

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("HERDTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud; bk = life.book
	WorldClock.frozen = false; main.set_process(false); WorldClock.running = false
	SaveGame.new_game(); hud.start_game()
	hour(9.0)
	var home := WorldData.start_pos()
	put(home)
	await frames(20)
	var first := ids()
	print("herd: ", bk.mine().map(func(c: BishariCamel) -> String: return "%s (%s)%s %d" % [HerdBook.title(c.uid, c.hide_name, c.build_name), c.build_name, " لبن" if bk.gives_milk(c) else "", bk.sale_price(c)]))
	ok("the first herd is whole and numbered", first.size() == 11 and first.all(func(i: int) -> bool: return i >= 0), str(first))
	ok("three milk camels, all females", life.milkers().size() == 3 and life.milkers().all(func(c: BishariCamel) -> bool: return HerdBook.female(c.uid, c.build_name) and c.rideable))
	for bad: Variant in [{"sold": "x", "bought": [{"id": 1}, 5, {"id": 20011, "hide": "Pink", "build": "Cow"}], "taken": 4, "sale_day": INF}, null, {"bought": [{"id": 20010, "hide": "Red", "build": "Cow"}, {"id": 20010, "hide": "Red", "build": "Cow"}]}]:
		var f := HerdBook.fix(bad)
		ok("broken ledger is repaired", f["sold"].is_empty() and f["bought"].size() <= 1 and f["taken"]["ids"].is_empty() and f["sale_day"] >= -1)
	var gb := Gear.fix({"own": ["bell", "nope", 3], "robe": "bell", "moto": "moto_blue", "bell": "bell"})
	ok("broken things list is repaired", gb["own"] == ["bell"] and gb["robe"] == "" and gb["moto"] == "" and gb["bell"] == "bell")
	# --- الأسعار
	var worst := 0.0
	for day in 60:
		for i in 4:
			var id := Herd.STOCK_ID + day * 10 + i
			var k := (0.97 + 0.18 * LifeClock.h01(id, 3))
			worst = maxf(worst, HerdBook.AT_MARKET / k)
	ok("buying and selling the same day never makes money", worst < 1.0, "%.3f" % worst)
	# --- سوق المواشي
	var f := HerdBook.market()
	var gate := Vector2(f["x"], f["z"])
	ok("not sold at home", bk.sale_block(bk.mine()[1]) != "")
	var free := pl._free_near(gate, 0.6)
	put(free)
	for i in 300:
		await get_tree().process_frame
		if main.herd.stock().size() == 4: break
	ok("the market button", life.label == "سوق المواشي", life.label)
	ok("four camels for sale stand in the pens", main.herd.stock().size() == 4 and main.herd.stock().all(func(c: Camel) -> bool: return WorldData.rect_sd(c.position.x, c.position.z, f) < 0.0 and not c.rideable))
	ok("and each matches its offer", bk.offers().all(func(o: Dictionary) -> bool: return main.herd.stock().any(func(c: BishariCamel) -> bool: return c.uid == o["id"] and c.hide_name == o["hide"] and c.build_name == o["build"])))
	ok("they cannot be ridden or counted as yours", main.herd.player_camels() == 11)
	var of: Array = bk.offers()
	print("offers: ", of.map(func(o: Dictionary) -> String: return "%s %d" % [HerdBook.title(o["id"], o["hide"], o["build"]), o["price"]]))
	life.act()
	ok("the market opens on the camels for sale", hud.life_panel.visible and hud.life_panel.tab == "trade")
	await shot("trade")
	life.d()["money"] = 100
	ok("not without money", bk.buy(of[0]) != "" and ids() == first and life.money() == 100)
	life.add(5000, "هدية")
	hud.life_panel._buy_camel(of[0])
	ok("bought", ids() == first + [of[0]["id"]] and life.money() == 5100 - of[0]["price"] and life.d()["log"][0]["n"] == -of[0]["price"])
	var got: BishariCamel = bk.find(of[0]["id"])
	ok("it stands beside you and can be ridden", got.position.distance_to(pl.pos) < 14.0 and got.rideable == (got.build_name != "Calf") and Collision.collide(got.position, 0.9).distance_to(got.position) < 0.05, "%.1f" % got.position.distance_to(pl.pos))
	ok("and is gone from the offers", bk.offers().size() == 3 and main.herd.stock().size() == 3 and bk.buy(of[0]) == "اتباع خلاص")
	hud.life_panel.show_tab("herd"); await shot("herd")
	hud.life_panel._open_one(got.uid); await shot("one")
	# --- الاسم
	hud.life_panel._naming = true; hud.life_panel.refresh(); await shot("naming")
	for t: String in ["  برق\n ", "اسم طويل شديد ما بيكفي في الزرار"]:
		bk.set_name_of(got.uid, t)
		ok("name is cleaned", bk.name_of(got.uid).length() <= HerdBook.NAME_MAX and not bk.name_of(got.uid).contains("\n") and bk.name_of(got.uid) == bk.name_of(got.uid).strip_edges(), bk.name_of(got.uid))
	bk.set_name_of(got.uid, "غزالة")
	hud.life_panel._naming = false; hud.life_panel._open_one(got.uid); await shot("named")
	ok("the name is used", bk.called(got) == "غزالة" and bk.ride_label(got) == "اركب غزالة" and bk.ride_label(bk.mine()[1]) == "اركب الجمل")
	# --- البيع: مرة في اليوم، والسمسار أرخص
	var away: BishariCamel = bk.mine()[1]
	ok("the broker pays less", bk.sale_price(away) < HerdBook._round(HerdBook.value(away.uid, away.build_name, 1) * HerdBook.AT_MARKET) and not bk.beside(away) and bk.beside(got))
	var m0 := life.money()
	var p0 := bk.sale_price(away)
	var uid := away.uid
	hud.life_panel._sell_camel(away)
	ok("asks before selling", ids().has(uid) and life.money() == m0)
	hud.life_panel._sell_camel(away)
	ok("sold", life.money() == m0 + p0 and not ids().has(uid) and ids().size() == 11)
	ok("one sale a day", bk.sale_block(got) == "بعت واحد الليلة، تعال بكرة")
	hud.life_panel.close()
	# --- الحفظ والرجوع
	var at := got.position
	var order := ids()
	var j: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	SaveGame.new_game(); await frames(30)
	ok("a new journey starts with the first herd", ids() == first, str(ids()))
	SaveGame.restore(main, j)
	ok("the same herd comes back from the save, in order", ids() == order)
	ok("and its name too", bk.name_of(of[0]["id"]) == "غزالة" and bk.name_of(first[1]) == "")
	ok("each in its place", bk.find(of[0]["id"]).position.distance_to(at) < 0.1)
	var riding: BishariCamel = bk.mine()[-1]
	pl.near_camel = riding; pl.toggle_mount()
	j = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	pl.toggle_mount(); pl.mount_t = 0.0
	SaveGame.restore(main, j)
	ok("still riding the bought one", pl.ride != null and pl.ride.uid == of[0]["id"])
	ok("not sold while riding", bk.sale_block(pl.ride) != "")
	pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0
	var old := j.duplicate(true)                        # حفظة من 0.1.8: ما فيها دفتر ولا أرقام
	old.erase("life"); old["player"]["riding"] = null
	old["camels"] = range(11).map(func(i: int) -> Dictionary: return {"n": i, "x": home.x + 3.0 * i, "z": home.y, "ry": 0.0, "home_x": home.x, "home_z": home.y, "range": 5.0})
	SaveGame.restore(main, old)
	ok("an old save keeps all its camels", ids() == first and absf(bk.mine()[10].position.x - home.x - 30.0) < 0.1)
	SaveGame.restore(main, j); pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0
	bk.send_home(bk.find(of[0]["id"]))
	ok("sent home", bk.at_home(bk.find(of[0]["id"])) and bk.where(bk.find(of[0]["id"])) == "مع أهلك")
	# --- الحوار بيكبر
	SaveGame.new_game(); hour(9.0); await frames(30)
	var calf: BishariCamel = bk.find(first[10])
	var left := bk.days_left(calf)
	var s0 := calf.scale.x
	var v0 := bk.sale_price(calf)
	ok("the calf is young", calf.build_name == "Calf" and not calf.rideable and left >= 7 and left <= 11, "%s, %d days left, size %.2f" % [bk.looks(calf), left, s0])
	put(home); calf.position = pl.pos + Vector3(3, 0, 0); view(calf.position, 1.2, 5.0, 1.6, 0.9); await shot("calf_a", 6)
	hour(9.0, 1 + left - 1); await frames(30)
	ok("a day before: bigger, dearer, still not ridden", calf.scale.x > s0 * 1.15 and bk.sale_price(calf) > v0 and not calf.rideable and bk.looks(calf).begins_with("مفرود"), "%s size %.2f, %d -> %d" % [bk.looks(calf), calf.scale.x, v0, bk.sale_price(calf)])
	calf.position = pl.pos + Vector3(3, 0, 0); view(calf.position, 1.2, 5.0, 1.6, 0.9); await shot("calf_b", 6)
	var js: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	hour(9.0, 1 + left); await frames(30)
	ok("then it is grown and can be ridden", calf.build_name == HerdBook.adult_build(calf.uid) and calf.rideable and hud.place_lbl.text.contains("كبر"), hud.place_lbl.text + " / " + bk.looks(calf) + " / " + bk.age_text(calf))
	calf.position = pl.pos + Vector3(3, 0, 0); view(calf.position, 1.2, 5.0, 1.6, 0.9); await shot("calf_c", 6)
	pl.set_process(true)
	calf.position = pl.pos + Vector3(2, 0, 0); pl.near_camel = calf; pl.mount_t = 0.0; pl.toggle_mount(); await frames(3)
	ok("ridden", pl.ride == calf)
	pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0; await frames(2)
	SaveGame.restore(main, js); await frames(5)
	ok("an older save brings the calf back young", bk.find(first[10]).build_name == "Calf" and bk.days_left(bk.find(first[10])) == 1)
	hour(9.0, 1 + left); await frames(30)
	js = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	SaveGame.new_game(); await frames(30); SaveGame.restore(main, js); await frames(5)
	ok("a grown one stays grown after loading", bk.find(first[10]).rideable)
	var same := 0.0
	for id in range(Herd.STOCK_ID, Herd.STOCK_ID + 400): same = maxf(same, HerdBook.AT_MARKET / (0.97 + 0.18 * LifeClock.h01(id, 3)))
	ok("grown females may be milked, males never", range(200).all(func(i: int) -> bool: return HerdBook.adult_build(i) != "Cow" or HerdBook.female(i, "Calf")) and same < 1.0)
	SaveGame.restore(main, j); pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0; hour(9.0)
	# --- الحدود
	put(free)
	for day in range(2, 12):
		hour(9.0, day); life.look()
		for c in bk.mine(): if bk.sale_block(c) == "": bk.sell(c); break
	ok("never below %d, and never without a camel to ride" % HerdBook.MIN_HERD, bk.mine().size() >= HerdBook.MIN_HERD and bk.mine().filter(func(c: Camel) -> bool: return c.rideable).size() >= 2, str(bk.mine().size()))
	life.add(90000, "x")
	for day in range(12, 20):
		hour(9.0, day)
		for o: Dictionary in bk.offers(): bk.buy(o)
	ok("never above %d" % HerdBook.MAX_HERD, bk.mine().size() == HerdBook.MAX_HERD and bk.buy_block(bk.offers()[0]).contains("مليان"), str(bk.mine().size()))
	ok("never more than %d milkings a day" % HerdBook.MAX_MILK, life.milk_left() <= HerdBook.MAX_MILK, str(life.milk_left()))
	for c in bk.mine(): bk.send_home(c)
	var nums := {}
	for c in bk.mine(): nums[c.num] = true
	ok("every camel has its own bed at home", nums.size() == bk.mine().size())
	hour(23.0, 20); put(home); await frames(5)
	var clash := 0
	var list := bk.mine()
	for a in list.size(): for b in range(a + 1, list.size()): if list[a].position.distance_to(list[b].position) < 1.3: clash += 1
	ok("a full herd sleeps without lying on each other", clash == 0, str(clash))
	await shot("full_night")
	var t0 := Time.get_ticks_usec()
	for i in 200: main.herd.update(0.016, home.x, home.y)
	print("herd of 16 at home: %.2f ms a frame" % ((Time.get_ticks_usec() - t0) / 200000.0))
	hour(19.0, 21); put(free); ok("closed in the evening", bk.buy_block(bk.offers()[0]) != "")
	# --- الحاجات
	SaveGame.restore(main, j); pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0; hour(9.0)
	life.d()["gear"] = Gear.fix({}); life.d()["money"] = 100
	ok("cannot afford it", life.gear.buy("tassels") != "" and not life.gear.has("tassels"))
	life.add(5000, "هدية")
	for id: String in ["tassels", "bell", "robe_sky", "moto_blue"]: ok("buy " + id, life.gear.buy(id) == "" and life.gear.on(id))
	ok("paid once", life.gear.buy("bell") != "" and life.money() == 5100 - 250 - 120 - 150 - 400)
	ok("the bike is blue", pl.moto._skin.albedo_texture.resource_path.contains("Blue"))
	life.gear.wear("moto", ""); ok("and red again", not pl.moto._skin.albedo_texture.resource_path.contains("Blue")); life.gear.wear("moto", "moto_blue")
	# --- الأمانة
	for what: String in ["شوال سمسم", "كرتونة دوا", "لفّة حبال"]:
		life.d()["job"] = {"what": what, "to": "x", "id": "x", "x": 0.0, "z": 0.0, "m": 100.0, "pay": 30}
		life.gear.tick()
		ok("carried on foot: " + what, pl.human._cargo != null and pl.human._cargo.visible)
	life.d()["job"] = {"what": "شوال سمسم", "to": "x", "id": "x", "x": 0.0, "z": 0.0, "m": 100.0, "pay": 30}
	life.gear.tick()
	put(home + Vector2(14, 10)); pl._mt_t = 1.0; pl.human.rotation.y = 0.6; pl.heading = 0.6
	hour(9.5); WorldClock.refresh()
	await frames(10)
	view(pl.pos, 2.6, 3.2, 1.6, 1.0); await shot("foot_back")
	view(pl.pos, 0.9, 3.2, 1.6, 1.0); await shot("foot_front")
	pl.set_process(true)
	var ride: BishariCamel = bk.mine()[0]
	ride.position = pl.pos + Vector3(2, 0, 0); ride.lie = 0.0; ride.want_lie = false
	pl.near_camel = ride; pl.mount_t = 0.0; pl.toggle_mount(); await frames(3)
	ok("on the camel: load, bell and tassels, nothing on his back", ride._worn.size() == 3 and not pl.human._cargo.visible, str(ride._worn.keys()))
	hud.joy = Vector2(0, 0.8)
	for i in 90: await get_tree().process_frame
	hud.joy = Vector2.ZERO
	view(ride.position, ride.rotation.y + 1.5, 6.0, 2.2, 1.6); await shot("camel_side", 4)
	view(ride.position, ride.rotation.y + 2.6, 5.0, 2.8, 1.6); await shot("camel_back", 4)
	view(ride.position, ride.rotation.y + 0.5, 5.0, 2.0, 1.6); await shot("camel_front", 4)
	pl.set_process(true); pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0
	ok("and off it again", ride._worn.is_empty() and pl.human._cargo.visible)
	pl.moto.place(Vector2(pl.pos.x + 1.5, pl.pos.z), pl.heading)
	await frames(3); pl.near_camel = null; pl.near_moto = true; pl.toggle_mount(); await frames(60)
	ok("behind the rider on the bike", pl.on_moto and pl.moto._cargo.visible and not pl.human._cargo.visible)
	await shot("moto_hud")
	view(pl.moto.position, pl.moto.rotation.y + 1.9, 3.6, 1.5, 0.8); await shot("moto_side", 4)
	pl.set_process(true); pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0
	life.cancel(); life.gear.tick()
	ok("delivered: the load is gone", pl.human._cargo == null and pl.moto._cargo == null)
	# --- الشاشة والعلامات
	var mk := Vector2(WorldData.market["x"], WorldData.market["z"])
	put(mk); await frames(30)
	pl.yaw = 0.6
	await shot("hud")
	hud.open_map(); hud.big.ppm = 0.34; hud.big.c = mk; await shot("map_near")
	hud.big.ppm = 0.12; hud.big.c = Vector2(-100, 1300); await shot("map_far")
	hud.close_map()
	hud._say("معاك 99999 جنيه. الشغل بتلقاهو في الدكاكين والقرى"); await frames(3)
	var pr := hud.place_lbl.get_global_rect()
	ok("the message has a box of its own, inside the screen", hud.place_lbl.on and hud.place_lbl.kind == "" and Rect2(Vector2.ZERO, hud.root.get_viewport_rect().size).encloses(pr))
	hud._say("حاجة آمنة: جيب لي كرتونة دوا من الصيدلية جنب المستشفى، ووصّلها لناس القرية البعيدة قبل المغرب الله يرضى عليك"); await frames(3)
	var two := hud.place_lbl.get_global_rect()
	ok("a very long one takes two lines", hud.place_lbl.get_line_count() == 2 and two.size.x <= 760.0 and not two.intersects(hud.stats.get_global_rect()) and not two.intersects(Rect2(hud.minimap.global_position, Vector2.ONE * Hud.MAP_S)), str(two))
	hud._say("عطشت", "warn"); hud._place_hide = 0.0; hud._process(0.0); ok("and it leaves", not hud.place_lbl.on)
	hud._say("معاك 99999 جنيه. الشغل بتلقاهو في الدكاكين والقرى"); await frames(3)
	ok("a long message stays off the money and the map", not pr.intersects(hud.stats.get_global_rect()) and not pr.intersects(Rect2(hud.minimap.global_position, Vector2.ONE * Hud.MAP_S)), str(pr))
	await shot("say", 60)
	var st := {"kind": "shop", "name": "دكان • السوق", "pos": mk}
	hud.open_life(st); hud.life_panel.show_tab("gear"); await shot("gear"); hud.life_panel.close()
	var scr := Rect2(Vector2.ZERO, hud.root.get_viewport_rect().size)
	var out := 0
	for kind: String in ["shop", "home", "camp", "cattle"]:
		hud.open_life({"kind": kind, "name": "x", "pos": mk})
		for t: String in hud.life_panel.shown():
			hud.life_panel.show_tab(t)
			for step in 2:
				if step == 1:
					if t != "herd": continue
					hud.life_panel._open_one(bk.mine()[0].uid)
				var card: Rect2 = hud.life_panel._card.get_global_rect()
				for b: Button in hud.life_panel.find_children("*", "Button", true, false):
					if b.is_visible_in_tree() and not card.encloses(b.get_global_rect()): out += 1; print("  outside: ", kind, " ", t, " ", b.text, b.get_global_rect())
		hud.life_panel.close()
	ok("every button is inside the window, in every place", out == 0)
	hud.open_phone()
	for a: String in PhonePanel.APPS:
		if a == "map": continue
		hud.phone.home(); hud.phone.go(a)
		for seg in 3:
			hud.phone._seg = seg; hud.phone.refresh()
			for b: Button in hud.phone._body.find_children("*", "Button", true, false):
				var r := b.get_rect()
				if r.position.x < -1.0 or r.end.x > PhonePanel.LW + 1.0 or r.end.y > hud.phone._body.custom_minimum_size.y + 1.0: out += 1; print("  phone: ", a, " ", b.get_meta("says", b.text), r)
		var had: int = hud.phone._trail.size()
		hud.phone.back(); ok("back from " + a, had == 1 and hud.phone.app == "" and hud.phone.visible)
	hud.phone.go("herd"); hud.phone._open_one(bk.mine()[0].uid); hud.phone.back(); ok("back from one camel to the herd", hud.phone.app == "herd" and hud.phone.pick == -1)
	ok("every phone button is inside its screen", out == 0 and scr.encloses(hud.phone._shell.get_global_rect()), str(hud.phone._shell.get_global_rect()))
	hud.phone.home(); hud.phone.back(); ok("back from the first screen closes it, and the buttons come back", not hud.phone.visible and hud.minimap.visible and hud.skin.visible and hud.joy_draw.visible)
	print("HERDTEST DONE  fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)
