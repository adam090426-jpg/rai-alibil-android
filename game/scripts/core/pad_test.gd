extends Node
## فحص ترتيب الأزرار (الحجم، اليد الشمال، السحب) والاختيار السريع، بلمس مزيّف:
## godot --headless --path game res://scripts/core/pad_test.tscn -- --padtest --mobile     (بصور: من غير headless و --out=بداية_الاسم)
var _fails := 0
var main: Node
var hud: Hud
var pl: Player
var life: Living

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func shot(n: String, frames := 25) -> void:
	if not DebugShot.args.has("out"): return
	for i in frames: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(DebugShot.args["out"]) + n + ".png")

func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func mid(c: Control) -> Vector2: return c.get_global_rect().get_center()
func down(i: int, p: Vector2) -> void: DebugShot._t(i, p, true)
func up(i: int, p: Vector2) -> void: DebugShot._t(i, p, false)
func drag(i: int, p: Vector2) -> void: DebugShot._d(i, p, Vector2(1, 0))

## كل الأزرار جوه المساحة وما في زرار فوق زرار
func fits(vs: Vector2, sx: float, sy: float) -> String:
	for m: String in PadLayout.HOME:
		var at := PadLayout.place(m, vs, sx, sy)
		var ks := at.keys()
		for i in ks.size():
			var c: Vector2 = at[ks[i]][0]
			var r: float = at[ks[i]][1] * 0.5
			if c.x - r < sx - 0.6 or c.x + r > vs.x - sx + 0.6 or c.y + r > vs.y - sy + 0.6 or c.y - r < sy + (PadLayout.TOP_L if PadLayout.left else PadLayout.TOP_R) - 0.6: return "%s %s out %s" % [m, ks[i], c]
			var from_joy := vs.x - c.x if PadLayout.left else c.x
			if from_joy - r < vs.x * 0.42: return "%s %s in the joystick half" % [m, ks[i]]
			for j in range(i + 1, ks.size()):
				if c.distance_to(at[ks[j]][0]) < r + at[ks[j]][1] * 0.5 + 9.0: return "%s %s on %s" % [m, ks[i], ks[j]]
				if PadLayout.apart(ks[i], c, r, ks[j], at[ks[j]][0], at[ks[j]][1] * 0.5) < 5.0: return "%s the drawn %s touches %s" % [m, ks[i], ks[j]]
	return ""

func tap(p: Vector2) -> void: down(0, p); await wait(0.05); up(0, p); await wait(0.1)

## الركن الفوق: الصورة والشريط والأرقام وسطر المشوار
func corner() -> void:
	var t := hud.top
	var vs := hud.root.get_viewport_rect().size
	await tap(mid(t.box)); ok("a tap on the numbers closes them", not t.box.visible)
	await tap(Vector2(hud.SAFE_X + 44, hud.SAFE_Y + 46)); ok("a tap on the face opens them", t.box.visible and not hud.life_panel.visible)
	await tap(mid(hud.needs)); ok("and a tap on the icons closes them", not t.box.visible)
	hud.guide.set_dest(Vector2(WorldData.market["x"], WorldData.market["z"]), "سوق أبو جبيهة"); await wait(0.3)
	var y0 := t.job.position.y
	hud.guide.turn = 0; t.tick()
	ok("the way shows as one thin line", t.job.visible and t.job.size.y <= 40.0 and t.job.size.x <= HudTop.JOB_MAX and str(t._keys[t.job][0]).ends_with(UiKit.dist(hud.guide.left_m)), str(t._keys[t.job]))
	hud.guide.turn = 1; hud.guide.turn_m = 40.0; t.tick()
	ok("near a turn it says which way", t._keys[t.job] == ["لف يمين • 40 م", true, 1], str(t._keys[t.job]))
	t.toggle(); await wait(0.1)
	ok("open: the way moves under the numbers", t.job.position.y >= t.box.position.y + t.box.size.y and t.job.position.y > y0)
	var all: Array[Control] = [t.who, t.box, t.job, t.clock, hud.minimap, hud.set_btn, hud.time_btn, hud.phone_btn, hud.act_btn, hud.run_btn, hud.jump_btn, hud.mount_btn]
	var bad := ""
	for i in all.size():
		var a := all[i].get_global_rect()
		if not all[i].is_visible_in_tree(): continue
		if not Rect2(Vector2.ZERO, vs).encloses(a): bad += " out %d" % i
		for k in range(i + 1, all.size()): if all[k].is_visible_in_tree() and a.intersects(all[k].get_global_rect()) and not (all[i] is RoundBtn and all[k] is RoundBtn): bad += " %d on %d" % [i, k]
	ok("nothing on top of anything", bad == "", bad)
	life.d()["water"] = 10.0; t.tick(); await shot("needs")
	ok("a low one lights up", t._keys[t.needs][0] == [false, true, false], str(t._keys[t.needs]))
	var seen := {}
	for i in 24: t.tick(); seen[t._keys[t.needs][1]] = true; await wait(0.05)
	ok("and goes on and off", seen.size() == 2)
	life.d()["water"] = 80.0; t._left = 0.05; await wait(0.2)
	ok("the numbers close by themselves", not t.box.visible)
	t.toggle(); hud.open_map(); await wait(0.1); ok("the map hides the corner", not t.is_visible_in_tree())
	hud.close_map(); await wait(0.1); ok("and it comes back closed", t.is_visible_in_tree() and not t.box.visible)
	life.add(1234567, "شغل"); t.tick(); await wait(0.1); await shot("rich"); life.add(-1234567, "شغل")
	hud.guide.clear(); await wait(0.1); ok("no way: no line", not t.job.visible)

func camel() -> void:
	var c: Camel = life.book.mine()[1]
	c.position = pl.pos + Vector3(2.4, 0, 0); c.placed = true; c.wait = 60.0; c.target = null
	await wait(0.3)
	var foot := hud.run_btn.size.x
	var down_at := mid(hud.mount_btn)
	pl.mount_t = 0.0; pl.near_camel = c; pl.near_moto = false; pl.toggle_mount(); await wait(0.2)
	ok("on the camel the run button grows", pl.ride != null and hud.run_btn.size.x > foot + 10.0, "%.0f -> %.0f" % [foot, hud.run_btn.size.x])
	ok("the same place gets you off", mid(hud.mount_btn).distance_to(down_at) < 1.0)
	await tap(mid(hud.run_btn)); ok("a touch still gallops", hud.run_on); await tap(mid(hud.run_btn))
	pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0; await wait(0.2)
	ok("off again: as before", pl.ride == null and is_equal_approx(hud.run_btn.size.x, foot))

func _ready() -> void:
	get_tree().create_timer(110.0).timeout.connect(func() -> void: print("PADTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud
	DebugShot._main = main
	SaveGame.new_game(); hud.start_game()
	WorldClock.set_t(24.0 + 9.0); WorldClock.running = false
	await wait(0.4)
	# --- الحساب: كل شاشة وكل حجم وكل يد، وأماكن عشوائية
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var bad := ""
	var n := 0
	var ctl: String = GraphicsSettings.moto_ctl
	for vs: Vector2 in [Vector2(864, 720), Vector2(960, 720), Vector2(1152, 720), Vector2(1280, 720), Vector2(1600, 720), Vector2(1760, 720)]:
		for safe: Vector2 in [Vector2(44, 18), Vector2(90, 30)]:
			for sz: String in PadLayout.SIZES:
				for lf in [false, true]:
					for c: String in ["arrows", "buttons", "stick"]:
						GraphicsSettings.moto_ctl = c
						for t in 6:
							PadLayout.has_gun = t % 2 == 1
							PadLayout.reset(); PadLayout.size = sz; PadLayout.left = lf
							for m: String in PadLayout.HOME: for k: String in PadLayout.HOME[m]:
								if t > 0 and rng.randf() < 0.5: PadLayout.moved[m + "/" + k] = Vector2(rng.randf_range(-200, 1500), rng.randf_range(-200, 900))
							var why := fits(vs, safe.x, safe.y); n += 1
							if why != "" and bad == "": bad = "%s %s %s left=%s t=%d: %s" % [vs, safe, sz, lf, t, why]
	ok("no layout ever overlaps or leaves its area", bad == "", "%d layouts  %s" % [n, bad])
	GraphicsSettings.moto_ctl = ctl
	PadLayout.reset(); PadLayout.has_gun = false
	var d := PadLayout.place("foot", Vector2(1280, 720), 44, 18)
	ok("the default places are the drawing's", d["run"] == [Vector2(976, 632), 108.0] and d["jump"] == [Vector2(1186, 640), 96.0] and d["act"] == [Vector2(1104, 540), 128.0] and d["mount"] == [Vector2(1182, 420), 108.0], str(d))
	d = PadLayout.place("ride", Vector2(1280, 720), 44, 18)
	ok("on a camel: run is the big one, and the way off stays put", d["run"] == [Vector2(1104, 560), 128.0] and d["act"] == [Vector2(976, 632), 108.0] and d["mount"] == [Vector2(1182, 420), 108.0], str(d))
	d = PadLayout.place("moto", Vector2(1600, 720), 44, 18)
	ok("driving: the pedals and the rest are where the drawing has them", d["gas"] == [Vector2(1492, 622), 128.0] and d["brake"] == [Vector2(1354, 634), 112.0] and d["hand"] == [Vector2(1372, 506), 92.0] and d["mode"] == [Vector2(1240, 530), 88.0] and d["horn"] == [Vector2(1242, 646), 78.0] and d["mount"] == [Vector2(1502, 470), 108.0], str(d))
	PadLayout.moved = {"foot/run": Vector2(400, 300)}
	ok("a place you chose on foot is kept on the camel", PadLayout.place("ride", Vector2(1280, 720), 44, 18)["run"][0] == PadLayout.place("foot", Vector2(1280, 720), 44, 18)["run"][0])
	PadLayout.read("huge", 5, {"foot/run": "x", "foot/nope": Vector2.ONE, "moto/gas": Vector2(NAN, 1), "moto/horn": Vector2(300, 200)})
	ok("a broken settings file is repaired", PadLayout.size == "medium" and not PadLayout.left and PadLayout.moved.keys() == ["moto/horn"])
	PadLayout.reset()
	# --- الشاشة
	var vs: Vector2 = hud.root.get_viewport_rect().size
	hud.open_settings()
	hud.settings.arrange.emit()
	await wait(0.1)
	ok("the editor opens from the settings", hud.pad.visible and not hud.settings.visible and not hud.skin.visible)
	await shot("edit")
	var run: RoundBtn = hud.pad.ghosts["run"]
	var from := mid(run)
	var to := Vector2(vs.x * 0.62, vs.y * 0.62)
	down(0, from); await wait(0.05)
	for i in 6: drag(0, from.lerp(to, (i + 1) / 6.0)); await wait(0.02)
	up(0, to); await wait(0.1)
	ok("a finger drags a button", mid(run).distance_to(to) < 6.0, "%s want %s" % [mid(run), to])
	var act := mid(hud.pad.ghosts["act"])
	from = mid(hud.pad.ghosts["jump"])
	down(0, from); await wait(0.05); drag(0, act); await wait(0.03); up(0, act); await wait(0.1)
	ok("dropped on another button: it settles beside it", mid(hud.pad.ghosts["act"]).distance_to(act) < 1.0 and mid(hud.pad.ghosts["jump"]).distance_to(act) > 100.0)
	hud.pad._choose("large"); hud.pad._choose("left"); await wait(0.1)
	ok("large and left handed", fits(vs, hud.SAFE_X, hud.SAFE_Y) == "" and mid(run).x < vs.x * 0.5)
	await shot("edit_left")
	hud.pad._choose("moto"); await shot("edit_moto")
	var scr := Rect2(Vector2.ZERO, vs)
	ok("the editor's own buttons fit", hud.pad._opts.values().all(func(b: Button) -> bool: return scr.encloses(b.get_global_rect())))
	hud.go_back(); await wait(0.1)
	ok("the back button saves and closes", not hud.pad.visible and hud.skin.visible and hud.run_btn.size.x > 125.0 and mid(hud.run_btn).x < vs.x * 0.5, str(hud.run_btn.get_global_rect()))
	if DebugShot.args.has("cfg"):
		PadLayout.reset(); GraphicsSettings._load()
		ok("the file remembers it", PadLayout.left and PadLayout.size == "large" and PadLayout.moved.has("foot/run"))
	# --- اللعب باليد الشمال: الجويستيك يمين، والأزرار شمال
	var j := Vector2(vs.x * 0.85, vs.y * 0.75)
	down(0, j); await wait(0.05); drag(0, j + Vector2(0, -70)); await wait(0.1)
	ok("the joystick works on the right", hud.joy.y > 0.5 and absf(hud.joy.x) < 0.1, str(hud.joy))
	down(1, mid(hud.run_btn)); up(1, mid(hud.run_btn)); await wait(0.1)
	ok("run works on the left with the joystick held", hud.run_on and hud.joy.y > 0.5)
	down(1, mid(hud.run_btn)); up(1, mid(hud.run_btn))
	var y0 := pl.yaw
	pl.manual_look()
	down(2, Vector2(vs.x * 0.35, vs.y * 0.42)); await wait(0.03)
	for i in 8: DebugShot._d(2, Vector2(vs.x * 0.35 + 15.0 * (i + 1), vs.y * 0.42), Vector2(15, 0)); await wait(0.02)
	up(2, Vector2(vs.x * 0.35, vs.y * 0.42)); await wait(0.2)
	ok("the camera turns on the left side", absf(pl.yaw - y0) > 0.2)
	up(0, j); await wait(0.1)
	await shot("play_left")
	PadLayout.reset(); hud.pad_changed()
	# --- فوق الموتر: زرار الأمانة ما فوق زرار السرعة
	pl.moto.place(Vector2(pl.pos.x + 1.5, pl.pos.z), pl.heading)
	await wait(0.1); pl.near_camel = null; pl.near_moto = true; pl.toggle_mount(); await wait(0.3)
	life.d()["job"] = {"what": "شوال سمسم", "to": "x", "id": "x", "x": pl.pos.x, "z": pl.pos.z, "m": 100.0, "pay": 30}
	life.look(); await wait(0.1)
	var m0: int = life.money()
	ok("the parcel button shows on the bike, clear of the others", hud.act_btn.visible and hud.moto_hud.buttons.all(func(b: RoundBtn) -> bool: return mid(b).distance_to(mid(hud.act_btn)) > (b.size.x + hud.act_btn.size.x) * 0.5 + 8.0))
	var mh: MotoHud = hud.moto_hud
	ok("gas and brake are drawn as pedals, inside their touch areas", mh.gas.bars == 4 and mh.brake.bars == 3 and [mh.gas, mh.brake].all(func(b: RoundBtn) -> bool: return b.slab.x * b.size.x / b.base <= b.size.x + 12.0 and b.slab.y * b.size.x / b.base <= b.size.y + 12.0))
	for b: RoundBtn in [mh.gas, mh.brake]:             # ركن الدواسة بيشتغل زي نصها
		var q := mid(b) + b.slab * b.size.x / b.base * 0.5 - Vector2(12, 12)
		down(0, q); await wait(0.06); var on := mh.gas.held if b == mh.gas else mh.brake.held
		up(0, q); await wait(0.06); ok("the corner of a pedal works, and lets go", on and not b.held)
	await shot("moto")
	down(0, mid(hud.act_btn)); await wait(0.05); up(0, mid(hud.act_btn)); await wait(0.1)
	ok("and a touch delivers it", life.money() == m0 + 30 and pl.on_moto)
	pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0; await wait(0.3)
	# --- الاختيار السريع
	var home: Dictionary = WorldData.camps.filter(func(c: Dictionary) -> bool: return c.get("home", false))[0]
	pl.place_at(home["x"] + 6.0, home["z"] + 6.0)
	life.d()["food"] = 30.0; life.d()["water"] = 30.0; life.d()["bag"]["jerry"] = 1
	life.look(); await wait(0.4)
	ok("at home", life.label == "أهلك", life.label)
	var a := mid(hud.act_btn)
	down(0, a); await wait(0.1); up(0, a); await wait(0.1)
	ok("a short press still opens the place", hud.life_panel.visible)
	hud.life_panel.close(); await wait(0.1)
	var hz := Haptic.count
	down(0, a); await wait(0.55)
	ok("a long press opens the quick list", hud.quick.visible and hud.quick.items.size() == 4 and not hud.act_btn.held, str(hud.quick.items.map(func(i: Dictionary) -> String: return i["label"])))
	ok("with one light buzz", Haptic.count == hz + 1)
	ok("the list is inside the screen", hud.quick._rects.all(func(r: Rect2) -> bool: return scr.encloses(r)))
	var asida: Vector2 = hud.quick._rects[1].get_center()
	ok("every line has room for its words", hud.quick.items.all(func(i: Dictionary) -> bool: return QuickPick.big(i["label"], i["side"]) >= 19) and QuickPick.big("نادي السحاب الأبيض", "3.4 كم") >= 19)
	drag(0, asida); await wait(0.05)
	await shot("quick")
	up(0, asida); await wait(0.1)
	ok("slide and let go: eaten, and no screen opened", life.need("food") == 100.0 and not hud.life_panel.visible and not hud.quick.visible, str(life.need("food")))
	down(0, a); await wait(0.55); up(0, a); await wait(0.1)
	ok("let go in place: the list stays", hud.quick.visible)
	down(1, j * Vector2(0.2, 1.0)); await wait(0.05); drag(1, j * Vector2(0.2, 1.0) + Vector2(0, -60)); await wait(0.05)
	ok("the joystick closes it and works", not hud.quick.visible and hud.joy.y > 0.4)
	up(1, j * Vector2(0.2, 1.0)); await wait(0.1)
	var nd := mid(hud.needs)
	down(0, nd); await wait(0.55); up(0, nd); await wait(0.1)
	ok("the food and water bars open it too", hud.quick.visible)
	var w: Vector2 = hud.quick._rects[0].get_center()
	await shot("quick_needs")
	down(0, w); await wait(0.05); up(0, w); await wait(0.1)
	ok("then a tap drinks from the jerrycan", life.need("water") == 80.0 and life.bag("jerry") == 0, str(life.need("water")))
	hud.quick.close()
	pl.place_at(home["x"] + 300.0, home["z"] + 300.0); life.look(); await wait(0.1)
	life.pick("buy:asida")
	ok("not from far away", hud.place_lbl.text == "بعدت من المكان")
	down(0, nd); await wait(0.55); up(0, nd); await wait(0.1)
	ok("nothing to pick: the numbers open", hud.top.box.visible and not hud.quick.visible and not hud.life_panel.visible)
	await corner()
	await camel()
	print("PADTEST DONE  fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)
