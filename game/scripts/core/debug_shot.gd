extends Node
## أداة اختبار (للمطورين و الـ AI): تشغيل اللعبة من سطر الأوامر وأخذ صورة بعد عدد فريمات.
## مثال:
##   godot --path game -- --shot=out.png --frames=90 --pos=-426,245 --yaw=0.8 --pitch=0.24 --dist=7.5 --ride --map
## بدون --shot اللعبة بتشتغل عادي.

var args := {}
var _frames := -1
var _path := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"

func on_world_ready(main: Node) -> void:
	if args.has("marketdump"): FacilityShots.dump_market(main, args["marketdump"]); return
	if args.has("stadiumtest"): FacilityShots.stadium_test(main); return
	if args.has("districtshots"): FacilityShots.district_shots(main, args["districtshots"]); return
	if args.has("touchtest"): _touch_test(main); return
	if args.has("cameltest"): _camel_test(main); return
	if args.has("menutest"): _menu_test(main); return
	if args.has("navtest"): _nav_test(main); return
	if args.has("lanetest"): _lane_test(main); return
	if args.has("costtest"): _cost_test(main); return
	if args.has("maptest"): _map_test(main); return
	if args.has("herotest"): _hero_test(main); return
	if args.has("runtest"): _run_test(main); return
	if not args.has("shot"): return
	_path = args["shot"]
	_frames = int(args.get("frames", "60"))
	var hud = main.hud
	var pl = main.player
	if args.has("title"): return
	if args.has("menu"):                 # --menu=title | char | place | about | journeys | full | erase (مع --savepath لملف تجربة، ومع --place=market مثلاً)
		for s in WorldData.start_places(): if s["id"] == args.get("place", ""): hud.menu.place = s
		hud.menu._rebuild()
		if args["menu"] in ["journeys", "full", "erase"]:
			hud.menu._open_journeys(args["menu"] == "full")
			if args["menu"] == "erase": hud.menu._dels[-1].pressed.emit()
			return
		hud.menu.show_step({"title": 1, "char": 2, "place": 3, "about": 5}[args["menu"]]); return
	hud.start_game()
	if args.has("settings"): hud.open_settings()
	if args.has("talk"):                 # --talk=um|bashir : واقف قدامو والحوار مفتوح (--talkfar: من غير حوار)
		var o: Folk.One = main.folk.find(args["talk"])
		var q: Vector2 = o.at + Vector2(sin(o.yaw), cos(o.yaw)) * 1.9
		pl.place_at(q.x, q.y); main.life.look()
		if not args.has("talkfar"): hud.open_talk(args["talk"])
	if args.has("buddy"):                # --buddy : بشير اتعلّم وماشي معاك من فريق أهلك (مع --ride: كل واحد في جملو)
		var bo: Folk.One = main.folk.find(Buddy.ID)
		main.life.d()["talk"]["f"] = {"bashir": ["taught", 1], "lesson": ["names", 1], "gift": ["yes", 1]}
		pl.place_at(bo.at.x + 1.6, bo.at.y); main.folk.tick(true); main.life.buddy.order("follow")
		if args["buddy"] == "talk": hud.open_talk(Buddy.ID)
	if args.has("clean"): hud.root.visible = false
	if args.has("pos"):
		var p: PackedStringArray = args["pos"].split(",")
		pl.place_at(float(p[0]), float(p[1]))
		main.world.load_around(Vector2(float(p[0]), float(p[1])))
	if args.has("yaw"): pl.yaw = float(args["yaw"])
	if args.has("pitch"): pl.pitch = float(args["pitch"])
	if args.has("dist"): pl.dist = float(args["dist"])
	if args.has("heading"): pl.heading = float(args["heading"])
	if args.has("ride"):
		pl.near_camel = pl.herd.nearest_camel(pl.pos, 999.0)
		if args["ride"] == "bishari":   # --ride=bishari : أول جمل بشاري من إبل الراعي
			for c in pl.herd.camels: if c is BishariCamel: pl.near_camel = c; break
		pl.toggle_mount()
		if args.has("pos"): pl.ride.position = pl.pos   # الجمل نفسه ينتقل للمكان المطلوب (للاختبار برّه الزريبة)
	if args.has("moto"):                 # --moto : راكب الموتر.  --moto=park : واقف جنبو.  --gas --turn=0.5
		pl.moto.place(Vector2(pl.pos.x, pl.pos.z) + (Vector2(2.2, 0) if args["moto"] == "park" else Vector2.ZERO), pl.heading)
		if args["moto"] != "park":
			pl.near_moto = true; pl.toggle_mount()
			pl.mount_t = 0.0; pl._mt_t = 1.0; pl.ride_k = 1.0
			hud.set_moto(true, pl.moto)
			if args.has("gas"): hud.gas_on = true
			if args.has("turn"): hud.joy = Vector2(float(args["turn"]), 0)
	if args.has("car"):                  # --car=cruiser|buffalo : سايقها.  --carpark=… : واقفة جنبو
		pl.veh = pl.give_car(str(args["car"]), Vector2(pl.pos.x, pl.pos.z), pl.heading)
		pl.near_moto = true; pl.toggle_mount()
		pl.mount_t = 0.0; pl._mt_t = 1.0; pl.ride_k = 1.0
		hud.set_moto(true, pl.veh)
		if args.has("gas"): hud.gas_on = true
	if args.has("ctl"): GraphicsSettings.moto_ctl = str(args["ctl"])
	if args.has("carpark"):
		var i := 0
		for k: String in str(args["carpark"]).split(","): i += 1; pl.give_car(k, Vector2(pl.pos.x, pl.pos.z) + Vector2(3.6 * i, 0), pl.heading + 0.4)
	if args.has("nav"):                  # --nav=x,z : وجهة
		var q: PackedStringArray = args["nav"].split(",")
		hud.guide.set_dest(Vector2(float(q[0]), float(q[1])), WorldData.place_name(float(q[0]), float(q[1])))
		if args.has("along"):                 # --along=60 : ننزل على الدرب بعد 60 متر ونبصّ قدام
			var at: Vector2 = hud.guide.point_at(float(args["along"]))
			var dv: Vector2 = hud.guide.point_at(float(args["along"]) + 6.0) - at
			main.world.load_around(at); main.player.place_at(at.x, at.y)
			main.player.heading = atan2(dv.x, dv.y); main.player.yaw = main.player.heading + PI
	if args.has("map"):
		for i in maxi(1, int(args["map"])): hud.toggle_map()
	if args.has("walk"): hud.joy = Vector2(0, 1)
	if args.has("run"): hud.run_on = true
	if args.has("joy"): var j: PackedStringArray = args["joy"].split(","); hud.joy = Vector2(float(j[0]), float(j[1]))

var _log_t := 0.0
func _process(dt: float) -> void:
	if _frames < 0: return
	if args.has("log"):
		_log_t += dt
		if _log_t >= 1.0:
			_log_t = 0.0
			var pl = get_tree().root.find_children("*", "Player", true, false)
			if pl.size() > 0: print("LOG speed %.2f m/s  ride %.2f  pos %s  fps %d  draws %d  tris %d" % [pl[0].speed, pl[0].ride_speed, str(pl[0].pos.round()), Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	_frames -= 1
	if _frames == 16 and args.has("jump"):    # --jump : الصورة وهو في النطة
		for q in get_tree().root.find_children("*", "Player", true, false): q.hud.jump_pressed = true
	if _frames == 0:
		var img := get_viewport().get_texture().get_image()
		if args.has("crop"):               # --crop=x,y,w,h (من 0 لـ 1)
			var c: PackedStringArray = args["crop"].split(",")
			var iz := Vector2(img.get_size())
			img = img.get_region(Rect2i(Rect2(float(c[0]) * iz.x, float(c[1]) * iz.y, float(c[2]) * iz.x, float(c[3]) * iz.y)))
		if _path.ends_with(".jpg"): img.save_jpg(_path, 0.86)
		else: img.save_png(_path)
		print("shot saved: ", _path)
		get_tree().quit()


# ------------------------------------------------------------------ اختبار اللمس المتعدد
## godot --path game -- --touchtest --mobile   (جرّبها كمان بـ --resolution 720x1280 للطول)
## بيعمل أصابع مزيّفة (جويستيك + زرار + كاميرا مع بعض) ويطبع PASS/FAIL لكل فحص.
var _fails := 0
var _main: Node
## نقطة في الواجهة (جوة المسرح) → نقطة في الشباك (مع لفّة المسرح لو التلفون بالطول)
func _xf() -> Transform2D:
	var st: SubViewport = _main.stage
	var k := Vector2(st.size) / Vector2(st.size_2d_override)       # الواجهة (ارتفاع 720) → بكسلات المسرح
	return get_viewport().get_final_transform() * _main.stage_box.get_global_transform() * Transform2D(0.0, k, 0.0, Vector2.ZERO)
## زرارين مدوّرين ما لامسين بعض (أو زرار والخريطة)
func _apart(a: Control, b: Control) -> bool:
	if a is RoundBtn and b is RoundBtn:
		var n := func(x: RoundBtn) -> String: return {4: "gas", 3: "brake"}.get(x.bars, "")      # الدواسات مستطيلة
		return PadLayout.apart(n.call(a), a.get_global_rect().get_center(), a.size.x * 0.5, n.call(b), b.get_global_rect().get_center(), b.size.x * 0.5) > 0.0
	return not a.get_global_rect().intersects(b.get_global_rect())

func _ok(name: String, cond: bool, extra := "") -> void:
	print(("PASS  " if cond else "FAIL  ") + name + ("" if extra == "" else "   (" + extra + ")"))
	if not cond: _fails += 1

func _t(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = _xf() * p; e.pressed = down
	Input.parse_input_event(e)

func _d(i: int, p: Vector2, rel: Vector2) -> void:
	var xf := _xf()
	var e := InputEventScreenDrag.new(); e.index = i; e.position = xf * p; e.relative = xf.basis_xform(rel)
	Input.parse_input_event(e)

func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()

func _touch_test(main: Node) -> void:
	_main = main
	var hud = main.hud
	var pl = main.player
	hud.start_game()
	await _wait(0.3)
	var vs: Vector2 = hud.root.get_viewport_rect().size
	print("window ", DisplayServer.window_get_size(), " xf ", get_viewport().get_final_transform(), " vis ", get_viewport().get_visible_rect())
	print("screen ", vs, "  touch=", hud.touch, "  safe=", hud.SAFE_X, ",", hud.SAFE_Y)
	_ok("buttons ignore fake mouse on touch", hud.jump_btn.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	for b in [hud.run_btn, hud.jump_btn]:
		var r: Rect2 = b.get_global_rect()
		_ok("button inside screen + safe area: " + b.text, r.position.x >= hud.SAFE_X - 1 and r.end.x <= vs.x - hud.SAFE_X + 1 and r.end.y <= vs.y - hud.SAFE_Y + 1, str(r))
	var mr: Rect2 = hud.minimap.get_global_rect()
	_ok("minimap inside safe area", mr.position.x >= hud.SAFE_X - 1 and mr.position.y >= hud.SAFE_Y - 1)
	# 1) جويستيك
	var j0 := Vector2(vs.x * 0.15, vs.y * 0.75)
	_t(0, j0, true); await _wait(0.05)
	_d(0, j0 + Vector2(0, -70), Vector2(0, -70)); await _wait(0.1)
	_ok("joystick forward", hud.joy.y > 0.5, str(hud.joy))
	# 2) قفز وانت ماسك الجويستيك
	pl.manual_look()   # نوقف المحاذاة عشان نقيس الإصبع بس
	var y0: float = pl.yaw
	var jc: Vector2 = hud.jump_btn.get_global_rect().get_center()
	_t(1, jc, true); await _wait(0.06)
	for i in 3: await get_tree().process_frame        # لو الجهاز علّق فريم، 0.06 ثانية ممكن تكون فريم واحد
	_ok("jump works while joystick held", not pl.on_ground or pl.vy > 0.0, "vy=%.2f" % pl.vy)
	_d(1, jc + Vector2(60, 0), Vector2(60, 0)); await _wait(0.1)
	_ok("dragging on jump button does not turn camera", absf(pl.yaw - y0) < 0.001, "%.4f look_ids=%s" % [pl.yaw - y0, str(hud.look_ids.keys())])
	_t(1, jc + Vector2(60, 0), false); await _wait(0.6)
	_ok("joystick still held after jump", hud.joy.y > 0.5 and hud.joy_id == 0)
	# 3) جري (toggle) وانت ماسك الجويستيك
	var rc: Vector2 = hud.run_btn.get_global_rect().get_center()
	_t(2, rc, true); _t(2, rc, false); await _wait(0.05)
	_ok("run toggles on with joystick held", hud.run_on)
	_t(2, rc, true); _t(2, rc, false); await _wait(0.05)
	_ok("run toggles off", not hud.run_on)
	# 4) كاميرا بإصبع تالت مع الجويستيك
	y0 = pl.yaw
	var lc := Vector2(vs.x * 0.7, vs.y * 0.45)
	_t(3, lc, true); await _wait(0.03)
	_d(3, lc + Vector2(4, 0), Vector2(4, 0)); await _wait(0.1)
	_ok("tiny drag is ignored (deadzone)", absf(pl.yaw - y0) < 0.001)
	for k in 8:
		_d(3, lc + Vector2(4 + 15 * (k + 1), 0), Vector2(15, 0)); await _wait(0.02)
	await _wait(0.3)
	_ok("camera turns with joystick held", absf(pl.yaw - y0) > 0.3, "dyaw=%.2f" % (pl.yaw - y0))
	_ok("joystick unaffected by camera finger", hud.joy.y > 0.5)
	for k in 30:
		_d(3, lc, Vector2(0, 40)); await _wait(0.01)
	await _wait(0.3)
	_ok("pitch clamped", pl.pitch <= 1.2001 and pl.pitch >= -0.1501, "%.2f" % pl.pitch)
	_t(3, lc, false)
	pl.pitch = 0.24
	# 5) الخريطة
	var mc: Vector2 = hud.minimap.get_global_rect().get_center()
	_t(4, mc, true); _t(4, mc, false); await _wait(0.05)
	_ok("minimap tap with joystick held opens the big map", hud.map_mode == 1 and hud.big.visible)
	_ok("opening the map lets go of the joystick", hud.joy == Vector2.ZERO)
	_t(0, j0, false); await _wait(0.1)
	for b: Button in hud.big._buttons:
		if b.visible: _ok("map button inside screen: " + b.text, Rect2(Vector2.ZERO, vs).encloses(Rect2(b.position, b.size)))
	# لمسة = وجهة
	var tp := Vector2(vs.x * 0.36, vs.y * 0.6)
	var want: Vector2 = hud.big.to_world(tp)
	_t(4, tp, true); _t(4, tp, false); await _wait(0.1)
	_ok("tap sets a destination there", hud.guide.has_dest and hud.guide.dest.distance_to(want) < 40.0 / hud.big.ppm, "%.0f m away" % hud.guide.dest.distance_to(want))
	_ok("a route is drawn", hud.guide.route.size() >= 2)
	# سحب = تحريك، من غير وجهة جديدة
	var d0: Vector2 = hud.guide.dest
	var c0: Vector2 = hud.big.c
	_t(4, tp, true); await _wait(0.03)
	for k in 5: _d(4, tp + Vector2(30 * (k + 1), 0), Vector2(30, 0)); await _wait(0.02)
	_t(4, tp + Vector2(150, 0), false); await _wait(0.05)
	_ok("drag pans the map and keeps the destination", hud.big.c.x < c0.x - 50.0 and hud.guide.dest == d0)
	# إصبعين = تقريب
	var z0: float = hud.big.ppm
	_t(4, tp, true); _t(5, tp + Vector2(100, 0), true); await _wait(0.03)
	for k in 5: _d(5, tp + Vector2(100 + 30 * (k + 1), 0), Vector2(30, 0)); await _wait(0.02)
	_t(4, tp, false); _t(5, tp + Vector2(250, 0), false); await _wait(0.05)
	_ok("pinch zooms in", hud.big.ppm > z0 * 1.5 and hud.guide.dest == d0, "%.3f -> %.3f" % [z0, hud.big.ppm])
	# الإطار حوالين الخريطة ما خريطة
	for e: Array in [["legend", hud.big._leg.get_center()], ["title bar", Vector2(vs.x * 0.5, 6)], ["bottom bar", Vector2(hud.big._word.get_center().x, vs.y - 6)]]:
		_t(4, e[1], true); _t(4, e[1], false); await _wait(0.03)
		_ok("a tap on the %s sets nothing" % e[0], hud.guide.dest == d0 and hud.map_mode == 1)
	var on: Array = hud.big._buttons.filter(func(b: Button) -> bool: return b.visible)
	_ok("no two map buttons touch", on.all(func(a: Button) -> bool: return on.all(func(b: Button) -> bool: return a == b or not a.get_rect().intersects(b.get_rect()))))
	_ok("the buttons and the guide are clear of the map", on.all(func(b: Button) -> bool: return not b.get_rect().intersects(hud.big.win)) and not hud.big._leg.intersects(hud.big.win) and hud.big.win.size.x > 300.0)
	_ok("the destination is written beside the buttons", hud.big.card_name.text != "" and hud.big.card_name.get_rect().position.x > hud.big.clear_btn.get_rect().end.x, hud.big.card_name.text)
	var z1: float = hud.big.ppm
	for e: Array in [[hud.big.minus_btn, "minus"], [hud.big.me_btn, "me"]]: _t(4, e[0].get_rect().get_center(), true); _t(4, e[0].get_rect().get_center(), false); await _wait(0.05)
	_ok("the buttons work", hud.big.ppm < z1 and hud.map_mode == 1 and hud.guide.dest == d0)
	for b: Button in [hud.big.close_btn, hud.big.shut_btn]:
		if hud.map_mode == 0: hud.open_map(); await _wait(0.05)
		var bc: Vector2 = b.position + b.size / 2
		_t(4, bc, true); _t(4, bc, false); await _wait(0.1)
		for k in 5: await get_tree().process_frame       # جهاز تقيل: زرار القفز بيرجع في الفريم البعدو
		_ok("close button closes the map", hud.map_mode == 0 and not hud.big.visible and hud.jump_btn.visible, "%s %s %s" % [hud.map_mode, hud.big.visible, hud.jump_btn.visible])
	_ok("direction bar shows while playing", hud.guide_bar.visible)
	_ok("direction bar clear of the minimap", not hud.guide_bar.get_global_rect().intersects(hud.minimap.get_global_rect()))
	hud.guide.clear()
	_ok("joystick released", hud.joy == Vector2.ZERO and hud.joy_id == -1)
	# 6) محاذاة الكاميرا: قطري (30°) بتلف بعد المهلة بس؛ على الجنب وناحية الكاميرا ما بتلف
	var diag := Vector2(sin(0.5), cos(0.5)) * 70.0
	pl.manual_look()
	_t(0, j0, true); _d(0, j0 + Vector2(diag.x, -diag.y), Vector2(diag.x, -diag.y))
	y0 = pl.yaw
	await _wait(1.2)
	_ok("no auto-align during 1.5 s grace", absf(pl.yaw - y0) < 0.01, "%.3f" % (pl.yaw - y0))
	await _wait(2.5)
	_ok("auto-align after grace (gentle)", absf(pl.yaw - y0) > 0.15 and absf(pl.yaw - y0) < 2.0, "%.2f" % (pl.yaw - y0))
	_t(0, j0, false); await _wait(0.3)
	pl.manual_look(); pl._since_look = 99.0
	_t(0, j0, true); _d(0, j0 + Vector2(70, 0), Vector2(70, 0))
	await _wait(0.5); y0 = pl.yaw; await _wait(2.0)
	_ok("walking sideways: camera does not swing", absf(pl.yaw - y0) < 0.01, "%.3f" % (pl.yaw - y0))
	_t(0, j0, false); await _wait(0.3)
	_t(0, j0, true); _d(0, j0 + Vector2(0, 70), Vector2(0, 70))
	await _wait(0.5); y0 = pl.yaw; await _wait(2.0)
	_ok("walking toward camera: camera does not swing", absf(pl.yaw - y0) < 0.01, "%.3f" % (pl.yaw - y0))
	_t(0, j0, false)
	# الموتر: جويستيك + بنزين بإصبعين، والفرامل والبوري والسرعة والنزول
	GraphicsSettings.moto_ctl = "buttons"
	await _wait(0.3)
	var road: Vector2 = WorldData.roads.filter(func(r: Dictionary) -> bool: return r["kind"] != "lane")[-1]["dense"][20]
	main.world.load_around(road)
	pl.place_at(road.x, road.y); pl.moto.place(road + Vector2(1.6, 0), pl.heading)
	var hs: float = pl.heading
	await _wait(0.2)
	_ok("walk button hidden parts are back on foot", hud.run_btn.visible and hud.jump_btn.visible and not hud.moto_hud.visible)
	_ok("bike offers itself", hud.mount_btn.visible and hud.mount_btn.text == "اركب الموتر", hud.mount_btn.text)
	var bc2: Vector2 = hud.mount_btn.get_global_rect().get_center()
	_t(1, bc2, true); _t(1, bc2, false); await _wait(1.0)
	bc2 = hud.mount_btn.get_global_rect().get_center()
	var mh = hud.moto_hud
	_ok("on the bike: gas, brake, speed, horn shown; run and jump hidden", pl.on_moto and mh.gas.is_visible_in_tree() and mh.brake.is_visible_in_tree() and mh.mode.is_visible_in_tree() and mh.horn.is_visible_in_tree() and not hud.run_btn.visible and not hud.jump_btn.visible)
	var rects: Array = []
	for b in mh.buttons + [hud.mount_btn, hud.set_btn]:
		var r: Rect2 = b.get_global_rect()
		_ok("bike button inside safe area: " + b.text, r.position.x >= hud.SAFE_X - 1 and r.end.x <= vs.x - hud.SAFE_X + 1 and r.end.y <= vs.y - hud.SAFE_Y + 1, str(r))
		_ok("bike button not on top of another: " + b.text, not rects.any(func(q: Rect2) -> bool: return q.grow(6).intersects(r)))
		rects.append(r)
	_ok("speed dial clear of buttons and joystick", not rects.any(func(q: Rect2) -> bool: return q.intersects(mh.dial.get_global_rect())) and mh.dial.get_global_rect().position.x > hud._joy_rest().x + hud.JOY_R)
	var gc: Vector2 = mh.gas.get_global_rect().get_center()
	_t(0, j0, true); _t(2, gc, true); await _wait(1.2)
	_ok("gas button drives while the joystick is held", pl.moto.v > 2.5 and hud.joy_id == 0, "%.1f m/s" % pl.moto.v)
	var h1: float = pl.moto.heading()
	_d(0, j0 + Vector2(75, 0), Vector2(75, 0)); await _wait(0.8)
	_ok("joystick right steers right", angle_difference(h1, pl.moto.heading()) < -0.1, "%.2f" % angle_difference(h1, pl.moto.heading()))
	_t(0, j0, false)
	var mc2: Vector2 = mh.mode.get_global_rect().get_center()
	_t(4, mc2, true); _t(4, mc2, false); await _wait(0.2); await get_tree().process_frame
	_ok("speed button switches to low with gas held", not pl.moto.high and mh.mode.text == "واطي" and hud.gas_on, "high=%s text=%s gas=%s" % [pl.moto.high, mh.mode.text, hud.gas_on])
	var hc: Vector2 = mh.horn.get_global_rect().get_center()
	_t(4, hc, true); await _wait(0.1)
	_ok("horn sounds while pressed", pl.moto.sound._p["horn"].playing)
	_t(4, hc, false); await _wait(0.1)
	_ok("horn stops", not pl.moto.sound._p["horn"].playing)
	_ok("engine is running", pl.moto.sound._p["engine_low"].playing or pl.moto.sound._p["engine_high"].playing)
	_t(2, gc, false); await _wait(0.05)
	_ok("letting go of the gas", not hud.gas_on)
	var kc: Vector2 = mh.brake.get_global_rect().get_center()
	_t(2, kc, true); await _wait(1.0)
	_ok("brake stops the bike", pl.moto.v < 0.5, "%.1f m/s" % pl.moto.v)
	# الخريطة وهو ماسك الفرامل: كل شي ينفك
	hud.open_map(); await _wait(0.1)
	_ok("map lets go of the bike buttons", not hud.brake_on and not mh.visible)
	_t(2, kc, false); hud.close_map(); await _wait(0.1)
	_ok("bike buttons come back after the map", mh.visible and not hud.run_btn.visible)
	GraphicsSettings.moto_ctl = "stick"; await _wait(0.1)
	_ok("stick mode: no gas button", not mh.gas.visible and mh.brake.is_visible_in_tree())
	_t(0, j0, true); _d(0, j0 + Vector2(0, -75), Vector2(0, -75)); await _wait(1.2)
	_ok("stick mode: joystick forward drives", pl.moto.v > 2.0, "%.1f m/s" % pl.moto.v)
	_t(0, j0, false)
	# الأسهم: الإصبع ينزلق من سهم للتاني، والبنزين بالإيد التانية
	GraphicsSettings.moto_ctl = "arrows"; await _wait(0.3)
	var la: Vector2 = mh._pads[0]
	var ra: Vector2 = mh._pads[1]
	_ok("arrows inside the safe area, clear of the dial", la.x - mh._pads[2] * 0.5 >= hud.SAFE_X - 1 and la.y + mh._pads[2] * 0.5 <= vs.y - hud.SAFE_Y + 1 and not mh.dial.get_global_rect().grow(4).has_point(ra + Vector2(mh._pads[2] * 0.5, 0)), str(mh._pads))
	_t(2, gc, true); await _wait(1.2)
	h1 = pl.moto.heading()
	_t(0, ra, true); await _wait(0.6)
	_ok("right arrow turns right with gas held", angle_difference(h1, pl.moto.heading()) < -0.1 and hud.gas_on and hud.joy_id == -1, "%.2f" % angle_difference(h1, pl.moto.heading()))
	_d(0, la, la - ra); await _wait(0.25); h1 = pl.moto.heading(); await _wait(0.5)
	_ok("sliding the thumb to the left arrow turns left", angle_difference(h1, pl.moto.heading()) > 0.05, "%.2f" % angle_difference(h1, pl.moto.heading()))
	_t(0, la, false); await _wait(0.4)
	_ok("letting go: the bars come back to the middle", absf(pl.moto.steer) < 0.05)
	var hb: Vector2 = mh.hand.get_global_rect().get_center()
	pl.moto.place(road + Vector2(1.6, 0), hs); await _wait(1.0)          # بعد اللفّات ممكن يكون واقف في حيطة
	_t(4, hb, true); await _wait(0.1)
	_ok("hand brake button works", hud.hand_on and pl.moto.hand > 0.0, "%.1f m/s, hits %d" % [pl.moto.v, pl.moto.hits])
	_t(4, hb, false); _t(2, gc, false); await _wait(0.1)
	# الدركسون والميزان
	GraphicsSettings.moto_ctl = "wheel"; await _wait(0.1)
	var hc2: Vector2 = mh._hub()
	_t(0, hc2 + Vector2(0, -70), true); _d(0, hc2 + Vector2(70, 0), Vector2(70, 70)); await _wait(0.1)
	_ok("wheel turned right steers right", mh.steer() > 0.4, "%.2f" % mh.steer())
	_t(0, hc2 + Vector2(70, 0), false); await _wait(0.6)
	_ok("the wheel comes back", absf(mh.steer()) < 0.01)
	GraphicsSettings.moto_ctl = "tilt"
	MotoHud.fake_tilt = Vector3(sin(0.35), -cos(0.35), 0) * 9.8; await _wait(0.1)
	_ok("tilting the phone right steers right", mh.steer() > 0.5, "%.2f" % mh.steer())
	MotoHud.fake_tilt = Vector3(0.05, -7.0, -7.0); await _wait(0.05)
	_ok("held level: straight", mh.steer() == 0.0)
	MotoHud.fake_tilt = Vector3.ZERO
	_t(1, hud.time_btn.get_global_rect().get_center(), true); _t(1, hud.time_btn.get_global_rect().get_center(), false); await _wait(0.1)
	_ok("the wheel button on top changes the way of steering", GraphicsSettings.moto_ctl == "buttons", GraphicsSettings.moto_ctl)
	await _wait(0.1)
	_t(1, bc2, true); _t(1, bc2, false); await _wait(3.0)
	_ok("getting off stops first, then walking buttons are back", not pl.on_moto and hud.run_btn.visible and hud.jump_btn.visible and not mh.visible)
	# 7) الراعي في نص الصورة
	await _wait(0.8)
	var sp: Vector2 = pl.cam.unproject_position(pl.pos + Vector3(0, 1.0, 0))
	_ok("herder near frame centre", absf(sp.x / get_viewport().get_visible_rect().size.x - 0.5) < 0.12, str(sp))
	print("TOUCHTEST DONE  fails=", _fails)
	get_tree().quit(1 if _fails > 0 else 0)


# ------------------------------------------------------------------ اختبار الجمال البشارية
## godot --path game -- --cameltest[=مجلد للصور]   بيطبع PASS/FAIL: الركوب، السرج، الحوار، ولمس الخف للأرض
func _snap(main: Node, path: String, at: Vector3, from: Vector3) -> void:
	main.player.cam.look_at_from_position(from, at)
	for i in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)

func _camel_test(main: Node) -> void:
	var pl = main.player
	var dir: String = args["cameltest"] if args["cameltest"] != "1" else ""
	main.hud.start_game()
	await _wait(1.0)
	var mine: Array = pl.herd.camels.filter(func(c): return c is BishariCamel and c.owner_id == "player")
	var all: Array = pl.herd.camels.filter(func(c): return c is BishariCamel)
	_ok("bishari camels spawned", mine.size() == 11 and all.size() == 35, "%d / %d" % [mine.size(), all.size()])
	_ok("no old camels left", pl.herd.camels.size() == all.size())
	var hides := {}
	for c in mine: hides[c.hide_name] = true
	_ok("my camels have different coats", hides.size() >= 5, str(hides.keys()))
	_ok("no saddle while nobody rides", all.all(func(c): return not c._saddle.visible))
	var calf = mine.filter(func(c): return c.build_name == "Calf")[0]
	_ok("calf is not offered for riding", pl.herd.nearest_camel(calf.position, 0.01) == null)
	var c: BishariCamel = mine[0]
	var was := {}
	for m in pl.herd.camels: was[m] = m.position
	await _wait(6.0)
	_ok("the herd wanders", pl.herd.camels.any(func(m): return m.position.distance_to(was[m]) > 0.5))
	pl.near_camel = c; pl.toggle_mount()
	_ok("saddle appears when mounting", c._saddle.visible and c.ridden)
	await _wait(0.8)
	pl.set_process(false); main.hud.root.visible = false
	for m in pl.herd.camels: if m != c: m.visible = false
	for m in mine:
		var above: float = m.position.y - WorldData.get_height(m.position.x, m.position.z)
		if absf(above) > 0.05: print("  floating: ", m.hide_name, " ", above, " model ", m.model.position, " pos ", m.position)
	_ok("all my camels stand on the terrain", mine.all(func(m): return absf(m.position.y - WorldData.get_height(m.position.x, m.position.z)) < 0.05))
	var side := c.global_transform.basis.x.normalized()
	if dir != "": await _snap(main, dir + "/ct_sit.png", c.position + Vector3(0, 1.6, 0), c.position + side * 5.5 + Vector3(0, 2.2, 0))
	# المشي: الخف الفي الأرض لازم يكون في مستواها وما ينزلق
	for sp in [1.25, 2.2 * Pace.K, 4.2 * Pace.K]:
		var hi := 0.0; var lo := INF; var slip := 0.0; var n := 0
		var last := {}
		for i in 400:
			c.step(1.0 / 60.0, sp)
			if i < 100: continue
			for k in ["FL", "FR", "HL", "HR"]:
				var wp := smoothstep(2.2, 3.6, c._g)
				var duty := lerpf(0.66, 0.5, wp)
				if fposmod(c.phase - lerpf(Camel.W_OFF[k], Camel.P_OFF[k], wp), 1.0) >= duty: last.erase(k); continue
				var a: Vector3 = c.model.transform * c.skel.transform * c.skel.get_bone_global_pose(c._bi["Leg_Foot." + k]).origin
				var y := (a.y - 0.155) * c.scale.y
				hi = maxf(hi, y); lo = minf(lo, y)
				if last.has(k): slip += absf((a.z - last[k]) * c.scale.z * 60.0 + sp); n += 1
				last[k] = a.z
		_ok("feet on the ground at %.2f m/s" % sp, hi < 0.13 and lo > -0.04, "lowest %.3f highest %.3f m, mean slip %.2f m/s" % [lo, hi, slip / maxi(n, 1)])
		if dir != "" and sp < 4.0:
			await _snap(main, dir + "/ct_walk_%d.png" % int(sp * 100), c.position + Vector3(0, 1.4, 0), c.position + side * 6.5 + Vector3(0, 1.6, 0))
	for m in pl.herd.camels: m.visible = true
	pl.set_process(true)
	await _wait(0.6)
	pl.toggle_mount()
	_ok("saddle gone after getting off", not c._saddle.visible and not c.ridden)
	pl.set_process(false)
	for i in 8 if dir != "" else 0:                    # كل إبل الراعي في صف
		if i < mine.size(): mine[i].position = c.home + Vector3(i * 2.6 - 6.5, 0, 0); mine[i].rotation.y = PI * 0.25; mine[i].wait = 99.0
	if dir != "":
		for m in mine: m.position.y = WorldData.get_height(m.position.x, m.position.z)
		pl.herd.set_process(false); main.set_process(false)
		await _snap(main, dir + "/ct_herd.png", c.home + Vector3(0, 1.2, 0), c.home + Vector3(0, 3.0, 11))
	print("CAMELTEST DONE  fails=", _fails)
	get_tree().quit(1 if _fails > 0 else 0)

## godot --headless --path game -- --lanetest   بيمشي في كل أزقة الأحياء المفصّلة: ما في عائق في نص الزقاق
## (للراعي 0.4 م وللجمل 1.1 م)، وما في درجة في الأرض، لا في الزقاق ولا في الحد بين حي وحي
func _lane_test(main) -> void:
	var W = WorldData
	var fails := 0
	var loaded := {}
	# --part=1/4: المدينة بقت حوالي 100 مربع، فالاختبار بيتقسم على كذا تشغيلة. من غيرها بيمشي كل الأزقة
	var part: PackedStringArray = str(args.get("part", "1/1")).split("/")
	var mine: Array = []
	for i in W.districts.size():
		if i % int(part[1]) == int(part[0]) - 1: mine.append(W.districts[i])
	print("LANETEST part %s: %d of %d districts" % ["/".join(part), mine.size(), W.districts.size()])
	for d in mine:
		var n := 0
		var hit_man := 0
		var hit_camel := 0
		var step_max := 0.0
		var step_at := Vector2.ZERO
		var where := Vector2.ZERO
		for l in d["lanes"]:
			var pts: Array = l["points"]
			var last_h := INF
			for i in range(1, pts.size()):
				var a := Vector2(pts[i - 1][0], pts[i - 1][1])
				var b := Vector2(pts[i][0], pts[i][1])
				var cnt := maxi(1, int(a.distance_to(b)))
				for t in cnt:
					var p := a.lerp(b, float(t) / cnt)
					var k: Vector2i = W.tile_key(p.x, p.y)
					if not loaded.has(k):
						loaded[k] = true
						main.world.load_around(p)
					var h: float = W.get_height(p.x, p.y)
					var q := Vector3(p.x, h, p.y)
					if Collision.collide(q, 0.4).distance_to(q) > 0.01: hit_man += 1; where = p
					if Collision.collide(q, 1.1).distance_to(q) > 0.01: hit_camel += 1; where = p
					if last_h != INF and absf(h - last_h) > step_max and W.khor_query(p.x, p.y).x > 20.0:   # ضفة الخور منحدرة طبيعي
						step_max = absf(h - last_h); step_at = p
					last_h = h
					n += 1
		var bad := hit_man > 0 or hit_camel > 0 or step_max > 0.35
		if bad: fails += 1
		print("%s %s: %d points, herder blocked %d, camel blocked %d, max ground step %.2f m/m at %s (khor centre %.0f m)%s" % ["FAIL" if bad else "PASS", d["id"], n, hit_man, hit_camel, step_max, str(step_at.round()), minf(W.khor_query(step_at.x, step_at.y).x, 9999.0), (" near " + str(where)) if hit_man + hit_camel > 0 else ""])
	# الحد بين الأحياء: مشوار عمودي على كل ضلع (30 م من كل جهة)
	var seam := 0.0
	var seam_at := Vector2.ZERO
	for d in mine:
		var r: Dictionary = d["rect"]
		var c := cos(float(r["ry"]))
		var s := sin(float(r["ry"]))
		for side in 4:
			var along_x := side < 2
			var sg := 1.0 if side % 2 == 0 else -1.0
			var hw: float = float(r["w"]) * 0.5
			var hd: float = float(r["d"]) * 0.5
			for f in [-0.7, -0.25, 0.25, 0.7]:
				var prev := INF
				for m in range(-30, 31):
					var lx: float = hw * f if along_x else sg * (hw + m)
					var lz: float = sg * (hd + m) if along_x else hd * f
					var x: float = float(r["x"]) + lx * c + lz * s
					var z: float = float(r["z"]) - lx * s + lz * c
					if W.khor_query(x, z).x < 30.0: prev = INF; continue   # ضفة الخور منحدرة طبيعي
					var h: float = W.get_height(x, z)
					if prev != INF and absf(h - prev) > seam: seam = absf(h - prev); seam_at = Vector2(x, z)
					prev = h
	if seam > 0.5: fails += 1
	print("%s district edges: max ground step %.2f m/m at %s" % ["FAIL" if seam > 0.5 else "PASS", seam, str(seam_at.round())])
	print("LANETEST DONE  fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

## godot --path game --resolution 1280x720 -- --costtest --pos=x,z --yaw=1.95 --mobile
## بيخفي كل نوع مجسم براهو ويقيس كم ملي ثانية بيوفّر — عشان نعرف التقيل شنو قبل ما نخفّف
func _ms(frames: int) -> float:
	for i in 4: await get_tree().process_frame
	var ts: Array = []
	var t := Time.get_ticks_usec()
	for i in frames:
		await get_tree().process_frame
		var n := Time.get_ticks_usec()
		ts.append((n - t) / 1000.0)
		t = n
	ts.sort()
	return ts[ts.size() / 2]

func _cost_test(main) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	main.hud.start_game()
	var pl = main.player
	var p: PackedStringArray = str(args.get("pos", "-656.66,411.93")).split(",")
	pl.place_at(float(p[0]), float(p[1]))
	main.world.load_around(Vector2(float(p[0]), float(p[1])))
	pl.yaw = float(args.get("yaw", "1.95"))
	pl.pitch = float(args.get("pitch", "0.35"))
	if args.has("walk"): main.hud.joy = Vector2(0, 1)      # --walk [--run]: القياس وهو بيتحرّك
	if args.has("run"): main.hud.run_on = true
	await _wait(3.0)
	var names := {}
	for k in main.world.S: names[main.world.S[k].mesh] = k
	var groups := {}
	for n in main.world.find_children("*", "GeometryInstance3D", true, false):
		var key: String = "other"
		if n is MultiMeshInstance3D: key = names.get(n.multimesh.mesh, "other")
		elif n is MeshInstance3D: key = "roads" if n.name.begins_with("Roads") else "ground+rest"
		if not groups.has(key): groups[key] = []
		groups[key].append(n)
	var rows: Array = []
	var frames := int(args.get("frames", "24"))
	print("COST base %.1f ms  draws %d  tris %d" % [await _ms(60), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	var sun = main.find_children("*", "DirectionalLight3D", true, false)[0]
	groups["(all shadows)"] = [sun]
	groups["(herd)"] = main.find_children("*", "Camel", true, false)
	groups["(folk)"] = [main.folk]
	if args.has("only"): groups = {args["only"]: groups[args["only"]]}      # --only="(folk)" : مجموعة واحدة بس
	if args.has("brief"): groups = {}
	for key in groups:
		var g: Array = groups[key].filter(func(n): return is_instance_valid(n) and n.visible)
		if g.is_empty(): continue
		var a: float = await _ms(frames)
		var d0: float = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var t0: float = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		for n in g: n.visible = false
		var b: float = await _ms(frames)
		var d1: float = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var t1: float = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		for n in g: n.visible = true
		var c: float = await _ms(frames)
		rows.append([(a + c) * 0.5 - b, key, d0 - d1, t0 - t1])
	# وين بيمشي الزمن: السكربت، تجهيز الرسم في المعالج، كرت الشاشة
	var vps: Array = [get_viewport()] + main.find_children("*", "SubViewport", true, false)
	for v in vps: RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
	await _ms(20)
	print("COST process %.1f ms  physics %.1f ms  setup-cpu %.1f ms" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, RenderingServer.get_frame_setup_time_cpu()])
	for v in vps: print("COST viewport %s %s  cpu %.1f ms  gpu %.1f ms" % [v.name, str(v.size), RenderingServer.viewport_get_measured_render_time_cpu(v.get_viewport_rid()), RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())])
	var root: Viewport = main.stage
	var tests := {
		"no 3D at all": [func(): root.disable_3d = true, func(): root.disable_3d = false],
		"3D scale 0.25": [func(): root.scaling_3d_scale *= 0.25, func(): root.scaling_3d_scale *= 4.0],
		"player script off": [func(): pl.set_process(false), func(): pl.set_process(true)],
		"shepherd hidden": [func(): pl.human.visible = false, func(): pl.human.visible = true],
		"tile streaming off": [func(): main.world.set_process(false), func(): main.world.set_process(true)],
		"shadows off": [func(): sun.shadow_enabled = false, func(): sun.shadow_enabled = true],
		"no HUD": [func(): main.hud.visible = false, func(): main.hud.visible = true],
		"game scripts paused": [func(): get_tree().paused = true, func(): get_tree().paused = false],
		"world hidden": [func(): main.world.visible = false, func(): main.world.visible = true],
	}
	process_mode = Node.PROCESS_MODE_ALWAYS
	for t in tests:
		var a: float = await _ms(frames)
		tests[t][0].call()
		var b: float = await _ms(frames)
		tests[t][1].call()
		var c: float = await _ms(frames)
		print("COST [%s] %.1f -> %.1f ms" % [t, (a + c) * 0.5, b])
	if args.has("brief"): get_tree().quit(); return
	rows.sort_custom(func(x, y): return x[3] > y[3])
	for r in rows: print("COST %-14s saves %5.1f ms  draws %3d  tris %6d" % [r[1], r[0], r[2], r[3]])
	get_tree().quit()

## godot --path game --resolution 1280x720 -- --maptest --mobile
## الخريطة الصغيرة طبقة بتتحرّك: بننقل الراعي 5 م في 5 م في 4 اتجاهات ونتأكد إنها ما بتطلع فاضية
func _map_test(main) -> void:
	main.hud.start_game()
	var pl = main.player
	var hud = main.hud
	var fails := 0
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var blank := 0
		var steps := 32
		for i in steps:
			var q := Vector2(-883.64, 1150.09) + dir * i * 10.0
			pl.place_at(q.x, q.y)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im: Image = main.stage.get_texture().get_image()
			var g: Rect2 = hud.minimap.get_global_rect()
			var k: float = im.get_width() / hud.root.get_viewport_rect().size.x
			hud.minimap.visible = false
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im2: Image = main.stage.get_texture().get_image()
			hud.minimap.visible = true
			var same := 0
			for a in 6:
				for b in 6:
					var px := Vector2i((g.position + Vector2(18 + a * 22, 18 + b * 22)) * k)
					var c1 := im.get_pixelv(px)
					var c2 := im2.get_pixelv(px)
					if absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b) < 0.03: same += 1
			if same > 18: blank += 1
		if blank > 0: fails += 1
		print("%s minimap moving %s: %d blank of %d" % ["FAIL" if blank else "PASS", str(dir), blank, steps])
	print("MAPTEST DONE  fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

## godot --path game --resolution 1280x720 -- --herotest --mobile
## الراعي ماشي في مكانه (عشان القياس ثابت): مجسّمه وحركته بياكلوا كم ملي ثانية
func _hero_test(main) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	main.hud.start_game()
	var pl = main.player
	pl.place_at(-656.66, 411.93)
	main.world.load_around(Vector2(-656.66, 411.93))
	pl.yaw = 1.95; pl.pitch = 0.35
	await _wait(3.0)
	pl.set_process(false)
	var hu = pl.human
	hu.animate(0.016, 4.0)
	var verts := 0
	var parts := {}
	for mi: MeshInstance3D in hu.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible: continue
		parts["- " + mi.name] = [func(): mi.visible = false, func(): mi.visible = true]
		for i in mi.mesh.get_surface_count(): verts += mi.mesh.surface_get_array_len(i)
	print("HERO bones %d  meshes %d  vertices %d" % [hu.skel.get_bone_count(), parts.size(), verts])
	var tests := {
		"whole shepherd hidden": [func(): hu.visible = false, func(): hu.visible = true],
		"animation stopped": [func(): hu.ap.pause(), func(): hu.ap.play()],
	}
	tests.merge(parts)
	for t in tests:
		var on: Array = []
		var off: Array = []
		for i in 9:                              # 3 عينات كانت بتدّي أرقام بتتهزّ
			on.append(await _ms(20))
			tests[t][0].call()
			off.append(await _ms(20))
			tests[t][1].call()
		on.sort(); off.sort()
		print("HERO %-34s %.1f -> %.1f ms  (saves %.1f)" % [t, on[4], off[4], on[4] - off[4]])
	# الشخصيتين في نفس التشغيل، بالتبادل
	var by := {"shepherd": [], "young_man": []}
	for i in 14:
		var id: String = ["shepherd", "young_man"][i % 2]
		pl.set_hero(id); pl.human.animate(0.016, 4.0)
		await _wait(0.3)
		by[id].append(await _ms(25))
	for id in by: by[id].sort(); print("HERO side by side %-16s %.1f ms  (%.1f..%.1f)" % [id, by[id][3], by[id][0], by[id][-1]])
	get_tree().quit()

## godot --path game --resolution 1280x720 -- --runtest --mobile
## جري 25 ثانية من الحي الشرقي للأول: زمن الفريم والبلاطات بتتبني قدّامه، ومن غير بناء
func _run_test(main) -> void:
	if not args.has("vsync"): DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # --vsync: زي التلفون
	main.hud.start_game()
	var pl = main.player
	pl.place_at(-656.66, 411.93)
	main.world.load_around(Vector2(-656.66, 411.93))
	pl.yaw = 1.95; pl.pitch = 0.35
	if args.has("nohero"): pl.human.visible = false
	await _wait(2.0)
	for moving in [false, true]:
		if moving: main.hud.joy = Vector2(0, 1); main.hud.run_on = true
		var b: Array = []
		var f: Array = []
		var t_end := Time.get_ticks_msec() + (25000 if moving else 5000)
		var t := Time.get_ticks_usec()
		var from: Vector3 = pl.pos
		while Time.get_ticks_msec() < t_end:
			pl.yaw = 1.95; pl._since_look = 0.0      # في خط الزقاق بالضبط (من غير لف الكاميرا الآلي)
			await get_tree().process_frame
			var n := Time.get_ticks_usec()
			(b if main.world.building else f).append((n - t) / 1000.0)
			t = n
		b.sort(); f.sort()
		var stat := func(a: Array) -> String: return "none" if a.is_empty() else "%d frames, median %.1f ms, slowest 1%% %.1f ms" % [a.size(), a[a.size() / 2], a[int(a.size() * 0.99)]]
		print("RUN %s | tile building: %s | idle: %s" % ["running " if moving else "standing", stat.call(b), stat.call(f)])
		if moving and pl.pos.distance_to(from) < 230.0: print("RUN   INVALID: blocked by a wall, moved only %d m" % pl.pos.distance_to(from))
		print("RUN   now at %s, speed %.1f m/s, draws %d, tris %d" % [str(pl.pos.round()), pl.speed, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()

## --navtest (بيشتغل --headless): الشبكة، الدروب بين كل الأماكن، ماشي صاح/غلط، الوصول، وأماكن البداية
func _nav_test(main) -> void:
	var W = WorldData
	var pl = main.player
	var hud = main.hud
	var g: NavGuide = hud.guide
	hud.start_game()
	pl.set_process(false); g.set_process(false)
	g.set_dest(Vector2(-916, 1560), "test")
	print("graph: %d points, built in %d ms" % [g.graph.star.get_point_count(), g.graph.ms])
	var P: Array = W.start_places()
	_ok("places", P.size() == 29, str(P.size()))
	var worst := 0.0; var bad := 0; var slow := 0
	for a in P:
		for b in P:
			if a == b: continue
			var t0 := Time.get_ticks_msec()
			var r: PackedVector2Array = g.graph.path(W, a["pos"], b["pos"])
			slow = maxi(slow, Time.get_ticks_msec() - t0)
			var k: float = RoadGraph.length(r) / a["pos"].distance_to(b["pos"])
			worst = maxf(worst, k)
			if r[0].distance_to(a["pos"]) > 0.5 or r[r.size() - 1].distance_to(b["pos"]) > 0.5 or (k > 2.6 and RoadGraph.length(r) - a["pos"].distance_to(b["pos"]) > 650.0):   # جار ورا الحيطة: لفّة قصيرة عادي
				bad += 1; print("  odd route %s -> %s: x%.2f" % [a["name"], b["name"], k])
	_ok("routes between all places", bad == 0, "longest detour x%.2f, slowest %d ms" % [worst, slow])
	# نمشي على الدرب كلو من الفريق للسوق
	pl.pos = Vector3(W.start_pos().x, 0, W.start_pos().y)
	var got := [""]
	g.arrived.connect(func(n): got[0] = n)
	g.set_dest(Vector2(-916, 1560), "السوق")
	var len0 := g.total()
	pl.speed = 5.0
	var prev := INF
	var up := 0
	var wrong := 0
	for i in 2000:
		if not g.has_dest: break
		var q := g.point_at(g.at + 5.0)
		var d := q - Vector2(pl.pos.x, pl.pos.z)
		pl.heading = atan2(d.x, d.y); pl.pos = Vector3(q.x, 0, q.y)
		g.step(0.2)
		if g.has_dest:
			if g.left_m > prev + 1.0: up += 1
			if g.state != NavGuide.OK: wrong += 1
			prev = g.left_m
	_ok("walking the route arrives", got[0] == "السوق" and not g.has_dest, "%.0f m" % len0)
	_ok("distance only goes down, always 'right way'", up == 0 and wrong == 0, "%d / %d" % [up, wrong])
	# غلط: عكس الدرب، وبعدين برّه الدرب
	pl.pos = Vector3(-1000, 0, 300)
	g.set_dest(Vector2(-554, 1970), "الإستاد")
	pl.pos = Vector3(g.point_at(200.0).x, 0, g.point_at(200.0).y); g.step(0.2)
	var b2 := g.point_at(g.at - 20.0) - g.point_at(g.at)
	pl.heading = atan2(b2.x, b2.y)
	for i in 9: g.step(0.2)
	_ok("walking backwards is noticed", g.state == NavGuide.BACK)
	pl.speed = 0.0
	var away := (g.point_at(g.at + 5.0) - g.point_at(g.at)).normalized()
	pl.pos += Vector3(-away.y, 0, away.x) * 70.0
	g.step(0.2)
	var was_off := g.state == NavGuide.OFF_ROUTE or g.gap < NavGuide.OFF
	for i in 16: g.step(0.2)
	_ok("leaving the route makes a new one", was_off and g.state == NavGuide.OK and g.gap < 5.0, "reroutes %d" % g.reroutes)
	g.clear()
	# أماكن البداية
	for s in P:
		main.world.load_around(s["pos"])
		pl.start_at(s)
		var free: bool = Collision.collide(pl.pos, 0.5).distance_to(pl.pos) < 0.01
		var near := false
		for c in pl.herd.camels: if c.rideable and c.owner_id == "player" and c.position.distance_to(pl.pos) < 30.0: near = true
		_ok("start: " + str(s["name"]), free and near and Vector2(pl.pos.x, pl.pos.z).distance_to(s["pos"]) < 75.0, "%.0f m from its middle, on ground %.2f" % [Vector2(pl.pos.x, pl.pos.z).distance_to(s["pos"]), pl.pos.y - W.get_height(pl.pos.x, pl.pos.z)])
	print("NAVTEST DONE  fails=", _fails)
	get_tree().quit(1 if _fails > 0 else 0)

## --menutest: لمس حقيقي على شاشات البداية لحدي ما اللعبة تبدأ من قرية
func _tap(c: Control) -> void:
	var m: Vector2 = c.get_global_rect().get_center()
	_t(0, m, true); await _wait(0.12); _t(0, m, false); await _wait(0.25)

func _find_btn(n: Node, text: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and (b.text.begins_with(text) or str(b.get_meta("says", "")).begins_with(text)): return b
	return null

func _menu_test(main) -> void:
	_main = main
	var hud = main.hud
	var m: FrontMenu = hud.menu
	await _wait(1.0)
	_ok("title first", m.step == FrontMenu.TITLE)
	_ok("the loading line was filled to the end", is_equal_approx(m._bar, 1.0))
	_ok("no world is drawn behind the title", main.stage.disable_3d)
	_ok("a new player gets no journeys button", _find_btn(m, "رحلاتي") == null and _find_btn(m, "رحلة") == null)
	await _tap(_find_btn(m, "حول")); _ok("about page, with the map credit", m.step == FrontMenu.ABOUT and m.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.is_visible_in_tree() and l.text.contains("OpenStreetMap")))
	_ok("phone back leaves it", m.back() and m.step == FrontMenu.TITLE)
	await _tap(_find_btn(m, "كيف")); _ok("help opens", m._help.visible)
	await _tap(_find_btn(m, "تمام")); _ok("help closes", not m._help.visible)
	await _tap(_find_btn(m, "ابدأ")); _ok("then the character", m.step == FrontMenu.CHARACTER)
	_ok("the character stands in the real world", not main.stage.disable_3d and is_equal_approx(main.cam.fov, FrontMenu.LENS))
	var win: Rect2 = (m._pages[FrontMenu.CHARACTER] as Sheet).window
	var feet: Vector2 = main.cam.unproject_position(main.player.pos + Vector3(0, 0.05, 0))
	var head: Vector2 = main.cam.unproject_position(main.player.pos + Vector3(0, 1.85, 0))
	_ok("and all of him is in the window", win.has_point(feet) and win.has_point(head), "%s %s %s" % [feet, head, win])
	await _tap(_find_btn(m, "رجوع")); _ok("back works", m.step == FrontMenu.TITLE and is_equal_approx(main.cam.fov, 62.0))
	await _tap(_find_btn(m, "ابدأ"))
	await _tap(m._chars[1]); _ok("the young man can be chosen", main.player.hero == "young_man" and main.player.human is YoungManModel and m.character == 1)
	await _tap(m._chars[0]); _ok("and the shepherd again", main.player.hero == "shepherd" and not main.player.human is YoungManModel)
	await _tap(m._chars[1]); await _tap(_find_btn(m, "التالي")); _ok("then the place", m.step == FrontMenu.PLACE)
	await _tap(_find_btn(m, "القرى")); _ok("villages tab", m.group == "village")
	var s: Dictionary = WorldData.start_places()[-1]
	await _tap(m._cards[s["id"]][0]); _ok("place card", m.place["id"] == s["id"])
	var scr := Rect2(Vector2.ZERO, hud.root.get_viewport_rect().size)
	var out := 0
	for step in [1, 2, 4, 5, 3]:
		m.show_step(step)
		for b in m.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not scr.encloses(b.get_global_rect()): out += 1; print("  outside: ", b.text, b.get_global_rect())
	_ok("all buttons inside the screen", out == 0)
	var off := 0
	for q: Dictionary in WorldData.start_places():
		var at: Vector2 = m._on_map(q["pos"])
		if not Rect2(Vector2(12, 40), m._map.size - Vector2(24, 46)).has_point(at): off += 1; print("  off the map: ", q["name"], at)
		var c: Button = m._cards[q["id"]][0]
		if c.position.y + c.size.y > m._go.position.y - 30.0: off += 1; print("  card too low: ", q["name"], c.get_rect())
	_ok("every start place is on the map with room for its pin, and every card is above the button", off == 0)
	m._pick(s)
	await _tap(_find_btn(m, "ابدأ من")); await _wait(4.0)
	_ok("the menu pictures left the memory", m._pages.is_empty() and m._art.texture == null)
	_ok("the world is drawn again", not main.stage.disable_3d)
	_ok("game starts there", hud.started and not m.visible and Vector2(main.player.pos.x, main.player.pos.z).distance_to(s["pos"]) < 75.0)
	_ok("camel button offered nearby", main.player.herd.camels.any(func(c): return c.rideable and c.position.distance_to(main.player.pos) < 6.0))
	# الإعدادات وقت اللعب، بلمس حقيقي
	await _tap(hud.set_btn); _ok("settings open while playing", hud.settings.visible)
	var yaw0: float = main.player.yaw
	_ok("all settings buttons inside the screen", hud.settings.find_children("*", "Button", true, false).all(func(b): return not b.is_visible_in_tree() or scr.encloses(b.get_global_rect())))
	for i in 5: if hud.settings.rows["mode"]["show"].call() != "خفيف": await _tap(hud.settings.rows["mode"]["next"])
	await _wait(0.5)
	_ok("light level applies live", Quality.tier == 0)
	for i in 4: if hud.settings.rows["fps"]["show"].call() != "30": await _tap(hud.settings.rows["fps"]["next"])
	_ok("30 fps cap applies live", Engine.max_fps == 30, str(Engine.max_fps))
	_ok("touches do not turn the camera", is_equal_approx(main.player.yaw, yaw0) and hud.joy == Vector2.ZERO)
	await _tap(hud.settings._sheet.x_btn); _ok("settings close", not hud.settings.visible)
	# الراحة لحدي المغرب
	await _tap(hud.time_btn); _ok("rest panel opens from the clock", hud.rest.visible)
	_ok("rest buttons inside the screen", hud.rest.buttons.all(func(b: Button) -> bool: return scr.encloses(b.get_global_rect())))
	WorldClock.frozen = false
	await _tap(_find_btn(hud.rest, "المغرب")); await _wait(2.8)
	_ok("rested until sunset", not hud.rest.visible and absf(WorldClock.hour - 17.8) < 0.2, WorldClock.clock_text())
	# المحفظة والشغل، بلمس حقيقي
	await _tap(hud.phone_btn); _ok("phone opens", hud.phone.visible and hud.phone.app == "")
	_ok("phone inside the screen, the play buttons hidden", scr.encloses(hud.phone._shell.get_global_rect()) and not hud.skin.visible and not hud.minimap.visible, str(hud.phone._shell.get_global_rect()))
	await _tap(_find_btn(hud.phone, "المحفظة")); _ok("wallet opens", hud.phone.app == "wallet")
	await _tap(_find_btn(hud.phone, "nav_gt")); _ok("back to the first screen", hud.phone.visible and hud.phone.app == "")
	await _tap(_find_btn(hud.phone, "إبلي")); await _tap(hud.phone._body.get_child(0)); _ok("one camel opens", hud.phone.app == "herd" and hud.phone.pick >= 0)
	await _tap(_find_btn(hud.phone, "nav_home")); _ok("the middle button", hud.phone.app == "" and hud.phone.pick == -1)
	await _tap(_find_btn(hud.phone, "الخريطة")); _ok("the map from the phone", not hud.phone.visible and hud.map_mode == 1 and hud.skin.visible); hud.close_map(); await _wait(0.1)
	await _tap(hud.phone_btn); await _tap(_find_btn(hud.phone, "nav_x")); _ok("phone closes", not hud.phone.visible and hud.minimap.visible)
	await _tap(hud.phone_btn)
	var side := Vector2(scr.size.x * 0.12, scr.size.y * 0.5)
	if not hud.phone._shell.get_global_rect().has_point(side): _t(0, side, true); await _wait(0.12); _t(0, side, false); await _wait(0.25); _ok("a touch beside the phone closes it", not hud.phone.visible)
	hud.phone.close()
	var hp: Vector2 = WorldData.start_pos()
	main.world.load_around(hp); main.player.place_at(hp.x, hp.y); await _wait(0.6)
	_ok("work button at home", hud.act_btn.visible and scr.encloses(hud.act_btn.get_global_rect()), hud.act_btn.text)
	for b: Control in [hud.mount_btn, hud.run_btn, hud.jump_btn, hud.time_btn, hud.set_btn, hud.minimap]: _ok("not over " + b.get_class(), _apart(hud.act_btn, b) and _apart(hud.phone_btn, b), str(b.get_global_rect()))
	hud.open_life(Living.station(hp)); await _wait(0.3)
	await _tap(_find_btn(hud.life_panel, "الشرا")); _ok("home food tab", hud.life_panel.tab == "buy")
	await _tap(_find_btn(hud.life_panel, "المشاوير"))
	await _tap(hud.life_panel._body.find_children("*", "Button", true, false)[0]); _ok("a tap takes the job and sets the way", (not main.life.job().is_empty() or main.life.errands.active()) and hud.guide.has_dest and not hud.life_panel.visible)
	hud.go_back(); hud._back_t = 0.0
	hud.open_phone(); hud.go_back(); _ok("back button closes the phone", not hud.phone.visible and hud.started)
	main.life.cancel()
	if main.life.errands.active(): main.life.errands.cancel()
	var clock0: float = WorldClock.t
	# حفظ ثم «كمّل»
	SaveGame.path = "user://menutest_%d.json" % OS.get_process_id()       # تشغيلتين مع بعض ما يمسحوا لبعض
	for n in range(1, SaveGame.SLOTS + 1): SaveGame.erase(n)
	hud.guide.set_dest(Vector2(-916, 1560), "سوق أبو جبيهة")
	var was: Vector3 = main.player.pos
	_ok("save written", SaveGame.write(SaveGame.capture(main.player, hud.guide)))
	main.player.set_hero("shepherd"); m.character = 0
	hud.guide.clear(); main.player.place_at(243.0, -860.0); WorldClock.new_game()
	hud.started = false; hud.menu.visible = true; hud.menu.set_process(true); hud.menu.ready_to_play(); await _wait(0.3)
	await _tap(_find_btn(m, "رحلة")); _ok("new journey takes a free slot", m.step == FrontMenu.CHARACTER and SaveGame.slot == 2)
	await _tap(_find_btn(m, "رجوع"))
	# رحلاتي: 3 خانات زيادة مليانة
	var saved := SaveGame.read(1)
	for n in [2, 3, 4]:
		SaveGame.slot = n; saved["saved_unix"] = n; saved["character"] = "shepherd"; SaveGame.write(saved)
	hud.menu.ready_to_play(); await _wait(0.3)
	await _tap(_find_btn(m, "رحلة")); _ok("full: asks which journey to erase", m.step == FrontMenu.JOURNEYS and m._full)
	_ok("journey buttons inside the screen", m.find_children("*", "Button", true, false).all(func(b): return not b.is_visible_in_tree() or scr.encloses(b.get_global_rect())))
	var dels: Array = m._dels.duplicate()
	_ok("four journeys shown", dels.size() == 4)
	await _tap(dels[2]); _ok("erase asks first", m._confirm.visible and m._erase_n == 3)
	await _tap(dels[0]); _ok("nothing behind the question can be pressed", m._erase_n == 3)
	await _tap(_find_btn(m, "لا")); _ok("no keeps it", not m._confirm.visible and SaveGame.exists(3))
	await _tap(m._dels[2]); await _tap(_find_btn(m, "أيوه")); _ok("yes erases only that one", not SaveGame.exists(3) and SaveGame.exists(1) and SaveGame.exists(2) and SaveGame.exists(4))
	await _tap(_find_btn(m._pages[FrontMenu.JOURNEYS], "ابدأ رحلة")); _ok("empty slot starts a journey there", m.step == FrontMenu.CHARACTER and SaveGame.slot == 3)
	await _tap(_find_btn(m, "رجوع")); await _tap(_find_btn(m, "رحلاتي")); _ok("journeys opens from the title", m.step == FrontMenu.JOURNEYS and not m._full)
	_ok("phone back goes to the title", m.back() and m.step == FrontMenu.TITLE)
	await _tap(_find_btn(m, "مواصلة")); await _wait(4.0)
	_ok("continue brings the journey back", hud.started and not m.visible and main.player.pos.distance_to(was) < 3.0 and hud.guide.has_dest)
	_ok("and the same character", main.player.hero == "young_man" and m.character == 1 and main.player.get_children().filter(func(n: Node) -> bool: return n is ShepherdModel).size() == 1)
	_ok("continue took the last played one", SaveGame.slot == 1)
	_ok("and the time of day", absf(WorldClock.t - clock0) < 0.4, "%.2f %.2f" % [WorldClock.t, clock0])
	for n in range(1, SaveGame.SLOTS + 1): SaveGame.erase(n)
	hud.go_back(); _ok("back button asks first", hud.started and hud._back_t > 0.0)
	print("MENUTEST DONE  fails=", _fails)
	get_tree().quit(1 if _fails > 0 else 0)
