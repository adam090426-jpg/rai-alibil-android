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
	if args.has("touchtest"): _touch_test(main); return
	if not args.has("shot"): return
	_path = args["shot"]
	_frames = int(args.get("frames", "60"))
	var hud = main.hud
	var pl = main.player
	if args.has("title"): return
	hud.start_game()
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
		pl.toggle_mount()
		if args.has("pos"): pl.ride.position = pl.pos   # الجمل نفسه ينتقل للمكان المطلوب (للاختبار برّه الزريبة)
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
			if pl.size() > 0: print("LOG speed %.2f m/s  ride %.2f  pos %s" % [pl[0].speed, pl[0].ride_speed, str(pl[0].pos.round())])
	_frames -= 1
	if _frames == 0:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_path)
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
	_ok("minimap tap with joystick held", hud.map_mode == 1)
	mc = hud.minimap.get_global_rect().get_center()
	_t(4, mc, true); _t(4, mc, false); await _wait(0.05)
	_t(4, mc, true); _t(4, mc, false); await _wait(0.05)
	_ok("minimap cycles back", hud.map_mode == 0)
	_t(0, j0, false); await _wait(0.1)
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
	# 7) الراعي في نص الصورة
	await _wait(0.5)
	var sp: Vector2 = pl.cam.unproject_position(pl.pos + Vector3(0, 1.0, 0))
	_ok("herder near frame centre", absf(sp.x / get_viewport().get_visible_rect().size.x - 0.5) < 0.12, str(sp))
	print("TOUCHTEST DONE  fails=", _fails)
	get_tree().quit(1 if _fails > 0 else 0)
