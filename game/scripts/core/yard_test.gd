extends Node
## فحص ساحة السواقة وإصلاحات المرحلة 1:
##   godot --headless --path game res://scripts/core/yard_test.tscn -- --yardtest --mobile --part=yard|fix|trip
## yard: الأماكن والمؤشرات واللمس. fix: المرجع ضد المصلّحة. trip: عنوان ← ساحة ← عنوان ← رحلة، والخريطة زي ما كانت.
const DT := 1.0 / 60.0
var fails := 0
var y: Node
var hud: Hud
var pl: Player

func ok(n: String, c: bool, extra := "") -> void:
	print("%s  %s   %s" % ["PASS" if c else "FAIL", n, extra])
	if not c: fails += 1

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("YARDTEST TIMEOUT"); get_tree().quit(2))
	var part := str(DebugShot.args.get("part", "yard"))
	if part == "trip": await _trip()
	else:
		y = (load("res://scenes/drive_yard.tscn") as PackedScene).instantiate()
		add_child(y)
		while not y.ready_now: await get_tree().process_frame
		hud = y.hud; pl = y.player
		if part == "fix": _fix()
		else: await _yard()
	print("YARDTEST DONE  fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

# ------------------------------------------------------------------ الساحة نفسها
func _wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = down
	y.stage.push_input(e, true)
func _drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = p
	y.stage.push_input(e, true)
func _mid(c: Control) -> Vector2: return c.get_global_rect().get_center()
func _tap(i: int, c: Control) -> void:
	_touch(i, _mid(c), true); await get_tree().process_frame; _touch(i, _mid(c), false); await get_tree().process_frame

func _yard() -> void:
	ok("dry road for a fair test", WorldClock.wet < 0.01, "%.2f" % WorldClock.wet)
	ok("no camels, no traffic", y.herd.camels.is_empty() and y.traffic.bikes.is_empty())
	print("viewport ", hud.root.get_viewport_rect().size)
	y.stage.size_2d_override = Vector2i(1280, 720)
	for f in 3: await get_tree().process_frame
	var want := ["أسفلت", "شارع تراب", "رملة", "أسفلت", "أسفلت", "أسفلت", "أسفلت", "خلا", "خلا", "خلا", "خلا"]
	for i in y.SPOTS.size():
		y.go(i)
		await get_tree().process_frame; await get_tree().process_frame
		var at: Vector2 = y.SPOTS[i][1]
		var m := pl.veh
		ok("spot %d" % i, y.meter.ground == want[i] and Vector2(m.position.x, m.position.z).distance_to(at) < 0.3, y.meter.ground)
	y.go(0)
	var gas: RoundBtn = hud.moto_hud.gas
	var brake: RoundBtn = hud.moto_hud.brake
	GraphicsSettings.moto_ctl = "arrows"
	await get_tree().process_frame; await get_tree().process_frame
	# البنزين بإصبع، وزرار اللوحة بإصبع تاني
	_touch(0, _mid(gas), true); await _wait(1.2)
	ok("gas finger drives", hud.gas_on and pl.veh.v > 2.0 and y.meter.gas > 0.5 and y.meter.push > 0.2, "%.0f km/h, %.2f g" % [y.meter.kmh, y.meter.push])
	await _tap(1, y.panel.hide_btn)
	ok("panel button with a second finger, gas stays", not y.panel.full and hud.gas_on)
	await _tap(1, y.panel.hide_btn)
	_drag(0, (_mid(gas) + _mid(brake)) * 0.5 + Vector2(0, -300)); ok("finger off the gas but not on the brake: gas stays (as before)", hud.gas_on and not hud.brake_on)
	_drag(0, _mid(brake)); await get_tree().process_frame; await get_tree().process_frame
	ok("slide gas to brake", not hud.gas_on and hud.brake_on and brake.held and not gas.held and y.meter.brake > 0.5)
	_drag(0, _mid(gas)); ok("slide back to gas", hud.gas_on and not hud.brake_on)
	_touch(0, _mid(gas), false); ok("lift: all off", not hud.gas_on and not hud.brake_on)
	var hb: RoundBtn = hud.moto_hud.hand
	_touch(0, _mid(hb), true); _drag(0, _mid(brake)); ok("hand brake finger does not turn into the brake", hud.hand_on and not hud.brake_on); _touch(0, _mid(brake), false)
	# مكالمة
	_touch(0, _mid(gas), true); _touch(1, hud.moto_hud._pads[1], true); await get_tree().process_frame
	ok("gas and right arrow held", hud.gas_on and hud.moto_hud.steer() > 0.5)
	y._notification(NOTIFICATION_APPLICATION_PAUSED)
	ok("app paused: everything let go", not hud.gas_on and not gas.held and hud.moto_hud.steer() == 0.0 and hud.btn_ids.is_empty())
	_touch(0, _mid(gas), false); _touch(1, Vector2.ZERO, false)
	_touch(0, _mid(gas), true); ok("gas works again after coming back", hud.gas_on); _touch(0, _mid(gas), false)
	# الأزرار
	await _tap(0, y.panel.bar_btns[1]); ok("places list opens", y.panel.list.visible)
	await _tap(0, y.panel.spot_btns[3]); ok("a place is picked", not y.panel.list.visible and y.spot == 3)
	await _tap(0, y.panel.ref_btn); ok("the current car", y.model == 1 and pl.veh.phys == null and pl.veh.mend)
	await _tap(0, y.panel.ref_btn); ok("the old car", y.model == 2 and pl.veh.phys == null and not pl.veh.mend)
	await _tap(0, y.panel.ref_btn); ok("the new car", y.model == 0 and pl.veh.phys != null)
	await _tap(0, y.panel.car_btn); ok("buffalo", pl.veh.kind == "buffalo" and pl.on_moto)
	await _tap(0, y.panel.car_btn); ok("motorbike untouched by the fixes", pl.veh.kind == "moto" and not pl.veh.mend and y.panel.ref_btn.disabled)
	await _tap(0, y.panel.car_btn); ok("back to the land cruiser", pl.veh.kind == "cruiser")
	for k: Key in [KEY_E, KEY_F, KEY_M]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = true
		y.stage.push_input(e, true)
	await get_tree().process_frame
	ok("E, F, M do nothing here", pl.on_moto and hud.map_mode == 0)
	hud.open_settings(); await get_tree().process_frame
	ok("settings open, no yard button inside the yard", hud.settings.visible and not hud.settings.lab_btn.visible)
	y._back(); ok("back closes settings first", not hud.settings.visible)
	# الأزرار ما فوق بعض، وجوه الشاشة
	for vs: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(960, 720)]:
		y.stage.size_2d_override = vs
		for f in 3: await get_tree().process_frame
		var all: Array = y.panel.bar_btns + [hud.set_btn, hud.time_btn, gas, brake, hb]
		var bad := 0
		for a: Control in all:
			if not Rect2(Vector2.ZERO, vs).encloses(a.get_global_rect()): bad += 1; print("   out ", a.text, a.get_global_rect())
			for b: Control in all: if a != b and a.get_global_rect().intersects(b.get_global_rect().grow(-2)): bad += 1; print("   over ", a.text, a.get_global_rect(), b.text, b.get_global_rect())
		ok("buttons fit %s" % vs, bad == 0, "bad %d" % bad)

# ------------------------------------------------------------------ المرجع ضد المصلّحة
func _still(kind: String, ref: bool, i := 0) -> Motorbike:
	pl.set_process(false); y.set_process(false)
	y.kind = kind; y.model = 2 if ref else 1; y.go(i); y.meter.clear()
	return pl.veh

func _run(m: Motorbike, t: float, gas: float, brake: float, turn: float, dt := DT) -> void:
	for i in roundi(t / dt): m.drive(dt, gas, brake, turn); y.meter.feed(dt, m)

func _fix() -> void:
	var row := {}
	for k: String in ["cruiser", "buffalo", "moto"]:
		for ref: bool in [true, false]:
			if k == "moto" and not ref: continue
			var r := {}
			var m := _still(k, ref)
			_run(m, 9.0, 1.0, 0.0, 0.0); r["run"] = y.meter.run
			while m.v > 100.0 / 3.6: m.v = 100.0 / 3.6
			_run(m, 4.0, 0.0, 1.0, 0.0); r["stop"] = y.meter.stop[1] if not y.meter.stop.is_empty() else -1.0
			# راجع لورا وبعدها بنزين
			_run(m, 3.0, 0.0, 1.0, 0.0)
			var back := m.v; var t := 0.0
			while m.v < 1.0 and t < 5.0: m.drive(DT, 1.0, 0.0, 0.0); t += DT
			r["back"] = t; r["back_v"] = back * 3.6
			# لفّة ثابتة على الدواير
			for sp: float in [30.0, 60.0]:
				m = _still(k, ref, 3)
				for i in 120: m.v = sp / 3.6; m.drive(DT, 0.4, 0.0, 1.0); y.meter.feed(DT, m)
				r["yaw%d" % sp] = absf(y.meter.yaw); r["rear%d" % sp] = y.meter.rear; r["side%d" % sp] = absf(y.meter.side)
			for w: int in 4:
				var worst := 1e9; var jump := 0.0; var best := 0.0
				for dt: float in [1.0 / 60.0, 1.0 / 30.0, 1.0 / 24.0]:
					m = _still(k, ref, 7 + w); m.v = 58.0 / 3.6
					for i in roundi(8.0 / dt):
						if y.meter._crash.is_empty(): m.v = 58.0 / 3.6
						m.drive(dt, 0.0, 0.0, 0.0); y.meter.feed(dt, m)
						if not y.meter.crash.is_empty(): break
					var c: Array = y.meter.crash if not y.meter.crash.is_empty() else [0.0, 0.0, 99.0]
					worst = minf(worst, c[1]); best = maxf(best, c[1]); jump = maxf(jump, c[2])
				r["wall%d" % w] = worst; r["wmax%d" % w] = best; r["jump%d" % w] = jump
			row[k + ("_ref" if ref else "")] = r
			print("TABLE %s %s  0-100 %.2f s | 100-0 %.1f m | back %.0f km/h, forward after %.2f s | 30: %.0f deg/s %.2f g rear %.0f | 60: %.0f deg/s %.2f g rear %.0f | walls after 0.5 s: %.0f-%.0f %.0f-%.0f %.0f-%.0f %.0f-%.0f km/h, jump %.0f %.0f %.0f %.0f cm" % [k, "REF" if ref else "NEW",
				r["run"], r["stop"], r["back_v"], r["back"], r["yaw30"], r["side30"], r["rear30"], r["yaw60"], r["side60"], r["rear60"], r["wall0"], r["wmax0"], r["wall1"], r["wmax1"], r["wall2"], r["wmax2"], r["wall3"], r["wmax3"], r["jump0"], r["jump1"], r["jump2"], r["jump3"]])
	for k: String in ["cruiser", "buffalo"]:
		var a: Dictionary = row[k + "_ref"]
		var b: Dictionary = row[k]
		for q: String in ["run", "stop", "yaw30", "rear30", "wall0", "wall1", "wall2", "wall3"]: ok("%s %s same as the reference" % [k, q], is_equal_approx(a[q], b[q]), "%.3f" % b[q])
		# 2026-12-30، طلب صاحب اللعبة: اللفّة في السرعة أضيق (Motorbike._bend)
		ok(k + ": turns tighter at 60, without spinning out", b["yaw60"] > a["yaw60"] * 1.3 and b["yaw60"] < a["yaw60"] * 1.7 and b["rear60"] < 20.0, "%.0f deg/s, rear %.0f" % [b["yaw60"], b["rear60"]])
		ok(k + ": forward again within 1 s", b["back"] < 1.0 and a["back"] > 1.5, "%.2f was %.2f" % [b["back"], a["back"]])
		ok(k + ": 15 deg wall keeps most of the speed", b["wall0"] > 44.0, "%.0f" % b["wall0"])
		ok(k + ": head-on still stops", b["wmax3"] < 8.0, "%.0f" % b["wmax3"])
		for w in 4: ok(k + " wall %d no jump" % w, b["jump%d" % w] < 25.0, "%.0f cm" % b["jump%d" % w])
	# مشوار طويل عديل (اللفّة اتغيّرت بقصد) من غير خبط ولا رجوع: المرجع والمصلّحة لازم يكونوا في نفس النقطة بالظبط
	for k: String in ["cruiser", "buffalo"]:
		var ends := []
		for ref: bool in [true, false]:
			var m := _still(k, ref, 0)
			for i in 1500: m.drive(DT, 1.0 if i % 500 < 380 else 0.0, 1.0 if i % 500 > 440 else 0.0, 0.0, 1.0 if i % 700 > 670 else 0.0)
			ends.append([m.position, m.heading(), m.v])
		ok(k + ": same drive, same end point", ends[0][0].distance_to(ends[1][0]) < 1e-3 and is_equal_approx(ends[0][1], ends[1][1]), str(ends[1][0]))

# ------------------------------------------------------------------ عنوان ← ساحة ← عنوان
func _print_of_world() -> Array:
	var r := RandomNumberGenerator.new(); r.seed = 5
	var out := [WorldData.roads.size(), WorldData.khors.size(), WorldData.plots.size(), WorldData.settle.size(), WorldData.max_x, WorldData.min_z, WorldData.rs_a.size()]
	for i in 60:
		var p := Vector2(r.randf_range(-2500, 2500), r.randf_range(-2500, 2500))
		out.append(snappedf(WorldData.get_height(p.x, p.y), 0.001)); out.append(snappedf(Motorbike.ground_limit(p.x, p.y), 0.001)); out.append(WorldData.place_name(p.x, p.y))
	return out

func _title() -> Node:
	while get_tree().current_scene == null or not get_tree().current_scene.get("warmed"): await get_tree().process_frame
	await get_tree().process_frame
	return get_tree().current_scene

func _trip() -> void:
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame; await get_tree().process_frame
	get_tree().current_scene = null               # عشان تبديل المشهد ما يمسح الفحص نفسو
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	var a: Node = await _title()
	var before := _print_of_world()
	var walls := Collision.grid.size()
	var clock: float = WorldClock.t
	a.hud.open_settings(); await get_tree().process_frame
	a.hud.settings.show_page(2)
	ok("yard button on the title screen, in the control page", a.hud.settings.lab_btn.is_visible_in_tree())
	a.hud.settings.lab_btn.pressed.emit()
	while not get_tree().current_scene or not get_tree().current_scene.get("ready_now"): await get_tree().process_frame
	y = get_tree().current_scene
	ok("in the yard", y.player.on_moto and WorldData.roads.size() == 4)
	y.hud.gas_on = true; await _wait(1.0)
	ok("it drives", y.player.veh.v > 1.0)
	y.hud.gas_on = false; y._back()
	for i in 5: await get_tree().process_frame
	var b: Node = await _title()
	ok("back on the title screen", b.hud != null and not b.hud.started and b.hud.menu.visible)
	ok("map data exactly as before", _print_of_world() == before)
	ok("walls as before", absi(Collision.grid.size() - walls) <= walls / 50, "%d was %d" % [Collision.grid.size(), walls])
	ok("clock as before", is_equal_approx(WorldClock.t, clock))
	var place: Dictionary = WorldData.start_places()[0]
	b._begin(place)
	await _wait(1.5)
	ok("a journey starts after the yard", b.hud.started and b.herd.camels.size() > 5 and not b.player.on_moto and b.player.pos.distance_to(Vector3(place["pos"].x, b.player.pos.y, place["pos"].y)) < 40.0)
	b.hud.open_settings(); await get_tree().process_frame
	ok("no yard button during a journey", not b.hud.settings.lab_btn.visible)
