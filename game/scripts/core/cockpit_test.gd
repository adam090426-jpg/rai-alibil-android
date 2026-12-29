extends "res://scripts/core/buddy_test.gd"
## فحص مقعد السواق (actors/cockpit.gd و player.gd و زرار «جوه» في hud.gd)
## godot --headless --path game res://scripts/core/cockpit_test.tscn -- --cockpittest --mobile
## ومع نافذة: --cost بيقيس تمن المقصورة والمرايات (حقيقي على كرت الجهاز ده)
const S := "user://cockpit_test.json"

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("COCKPITTEST TIMEOUT"); get_tree().quit(2))
	if DebugShot.args.is_empty(): DebugShot.args["cockpittest"] = "1"
	SaveGame.path = S
	for n in range(1, SaveGame.SLOTS + 1): SaveGame.erase(n)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud; herd = main.herd
	SaveGame.new_game(); hud.start_game()
	WorldClock.frozen = false; WorldClock.running = false; WorldClock.set_t(24.0 * 5 + 10.0)
	var was := GraphicsSettings.inside
	GraphicsSettings.moto_ctl = "arrows"
	if DebugShot.args.has("cost"): await cost()
	else:
		for n: Node in [pl, life, main, main.folk, main.traffic, main.walkers]: n.set_process(false)
		for k: String in ["cruiser", "buffalo"]: view(k)
		same_drive()
		others()
	GraphicsSettings.set_inside(was)
	for n in range(1, SaveGame.SLOTS + 1): SaveGame.erase(n)
	print("COCKPITTEST DONE  fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)

## إصبع في سهم الشمال (−) أو اليمين (+)
func arrow(k: float) -> void:
	hud.moto_hud._fingers.clear()
	if k != 0.0: hud.moto_hud._fingers[7] = hud.moto_hud._hub() + Vector2(k * 60.0, 0)

func run(n: int) -> void: for i in n: pl._process(DT)

func car_at(k: String) -> Car:
	var m := Vector2(WorldData.market["x"], WorldData.market["z"]) + Vector2(120, 60)
	put(m)
	var c := pl.give_car(k, m, 0.0) as Car
	var sp := StuckHelp.spot(c)
	c.place(sp["p"], sp["h"]); put(sp["p"]); drive(c)
	return c

# ------------------------------------------------------------------ الكاميرا والعدادات والزرار
func view(k: String) -> void:
	GraphicsSettings.inside = false
	var c := car_at(k)
	run(20)
	ok("%s: starts outside, as before" % k, not pl.inside and is_equal_approx(pl.cam.near, 0.3) and c.cockpit == null and hud.moto_hud.dial.visible)
	hud._layout(); hud._process(DT)
	ok("%s: the button shows in a car" % k, hud.view_btn.visible)
	var hit := ""
	var r := hud.view_btn.get_global_rect()
	for b2: Control in hud.moto_hud.buttons + [hud.mount_btn, hud.set_btn, hud.time_btn, hud.wallet_btn, hud.act_btn]:
		if b2.visible and b2.get_global_rect().intersects(r): hit += b2.name + " "
	ok("%s: the button covers nothing" % k, hit == "", hit)
	var mesh := c._bodies[0].mesh
	hud.next_view(); run(30)
	ok("%s: goes inside" % k, pl.inside and c.cockpit.visible and is_equal_approx(pl.cam.near, 0.08) and not hud.moto_hud.dial.visible and not hud._lid.visible)
	var e := c.to_local(pl.cam.global_position)
	ok("%s: his own head is not in the way" % k, pl.human.neck_bone() >= 0 and pl.human.skel.get_bone_pose_scale(pl.human.neck_bone()).x < 0.01)
	ok("%s: the eye is in the driver's seat (left)" % k, e.distance_to(c.cockpit.eye) < 0.01 and e.x > 0.3 and absf(e.z - (c.q["seat"] as Vector3).z) < 0.2, str(e.snappedf(0.01)))
	var tr := Quality.tier
	Quality.tier = Quality.MEDIUM; c.cockpit.update()
	var low: bool = c.cockpit.live
	Quality.tier = Quality.HIGH; c.cockpit.update()
	ok("%s: mirror picture only on strong devices" % k, not low and c.cockpit.live)
	Quality.tier = tr
	# السواقة: العدادات = العربية، والدركسون مع التوجيه، والكاميرا ما بترجّ
	hud.gas_on = true
	var bad := 0; var turn := 0; var shake := 0.0; var off := 0.0; var top := 0.0
	var ld := 0.0; var lj := 0.0; var lb := 0.0; var lbj := 0.0; var body := 0.0
	var ang := func() -> float: return c.cockpit._wheel.basis.get_euler().z
	var a0: float = ang.call()
	for i in 210:
		arrow(0.0 if i < 100 or i % 6 > 2 else (1.0 if i < 150 else -1.0))
		pl._process(DT)
		var num: Vector3i = c.cockpit._dial.get_shader_parameter("num")
		if maxi(num.x, 0) * 100 + maxi(num.y, 0) * 10 + num.z != roundi(c.kmh()): bad += 1
		var at: Vector2 = c.cockpit._dial.get_shader_parameter("at")
		if absf(at.x - lerpf(CockpitPlan.DIAL_A, CockpitPlan.DIAL_B, c.kmh() / Cockpit.KMH_MAX)) > 0.01: bad += 1
		if absf(at.y - lerpf(CockpitPlan.DIAL_A, CockpitPlan.DIAL_B, clampf(c.rpm * c.tone / Cockpit.RPM_MAX, 0.0, 1.0))) > 0.02: bad += 1
		if int(c.cockpit._dial.get_shader_parameter("gear")) != (10 if c.v < -0.1 and c.gear == 0 else c.gear + 1): bad += 1
		if absf(c.bar) > 0.05 and signf(c.bar) == signf(c.wheel_angle()): turn += 1
		off = maxf(off, c.to_local(pl.cam.global_position).distance_to(c.cockpit.eye))
		var d := asin(pl.cam.global_basis.z.y); var bd := Player._tilt_of(c).x
		if i > 5: shake = maxf(shake, absf(d - ld - lj)); body = maxf(body, absf(bd - lb - lbj))
		lj = d - ld; ld = d; lbj = bd - lb; lb = bd; top = maxf(top, c.kmh())
	ok("%s: speed, revs and gear on the dash are the car's own" % k, bad == 0 and top > 30.0, "%d wrong, up to %.0f km/h" % [bad, top])
	ok("%s: the wheel turns with the steering" % k, turn > 40 and absf(a0) < 0.05, "%d frames" % turn)
	ok("%s: the camera stays in the seat and does not shake" % k, off < 0.01 and shake < deg_to_rad(0.4) and shake <= body, "off %.3f m, sudden nod %.2f deg (the car itself %.2f)" % [off, rad_to_deg(shake), rad_to_deg(body)])
	hud.gas_on = false; arrow(0.0)
	# يعاين بالسحب ويرجع
	pl.look(Vector2(-200, 0)); pl._camera(DT, pl.pos)
	var side := pl._eye_look.x
	c.v = 8.0
	for i in 150: pl._camera(DT, pl.pos)
	ok("%s: drag looks around, then comes back" % k, side > 0.8 and absf(pl._eye_look.x) < 0.05, "%.2f -> %.2f" % [side, pl._eye_look.x])
	c.v = 0.0
	hud.next_view(); run(30)
	ok("%s: back outside, all as it was" % k, not pl.inside and c._bodies[0].mesh == mesh and c._bodies[0].layers == 1 and not c.cockpit.visible and is_equal_approx(pl.cam.near, 0.3) and hud.moto_hud.dial.visible and pl.cam.global_position.distance_to(c.global_position) > 3.0)
	# الاختيار بيتذكّر: ينزل ويركب تاني
	hud.next_view(); run(30)
	down(); run(3)
	ok("%s: getting out goes back to the outside camera at once" % k, not pl.inside and is_equal_approx(pl.cam.near, 0.3) and pl.human.skel.get_bone_pose_scale(pl.human.neck_bone()).x > 0.99 and hud.moto_hud.dial.visible)
	pl.pos = c.position; drive(c); run(40)
	ok("%s: remembers the choice next time" % k, pl.inside)
	down(); run(3)

# ------------------------------------------------------------------ نفس السواقة من جوه ومن برّه
func same_drive() -> void:
	var ends: Array = []
	for m: bool in [false, true]:
		for ins: bool in [false, true]:
			GraphicsSettings.inside = ins
			var c := car_at("cruiser"); c.use_physics(m)
			var from := c.position; var h := c.heading()
			run(20); c.place(Vector2(from.x, from.z), h); c.v = 0.0; c.bar = 0.0
			hud.gas_on = true
			for i in 150: arrow(0.0 if i % 9 > 2 else signf(sin(i * 0.05))); pl._process(DT)
			hud.gas_on = false; arrow(0.0)
			ends.append([c.position, c.v]); c.use_physics(false); c.v = 0.0
			down(); run(3)
	for i in [0, 2]:
		ok("same driving inside and outside (%s model)" % ("old" if i == 0 else "new"), (ends[i][0] as Vector3).distance_to(ends[i + 1][0]) < 0.02 and absf(ends[i][1] - ends[i + 1][1]) < 0.01, "%.3f m, %.1f km/h" % [(ends[i][0] as Vector3).distance_to(ends[i + 1][0]), ends[i][1] * 3.6])

# ------------------------------------------------------------------ الموتر والجمل والمشي
func others() -> void:
	GraphicsSettings.inside = true
	pl.pos = pl.moto.position; drive(pl.moto); run(30); hud._process(DT)
	ok("motorbike: outside as before, no button", not pl.inside and not hud.view_btn.visible)
	down(); run(3)
	var a := car_at("cruiser"); run(40)
	var o1 := pl.inside and a.cockpit.visible
	var bf: Car = pl.fleet.filter(func(f: Node) -> bool: return f is Car and f != a)[0]
	pl.veh = bf; run(3)
	ok("changing the car while inside moves you to the other seat", o1 and pl.inside and bf.cockpit.visible and not a.cockpit.visible)
	pl.veh = pl.moto; run(3)
	ok("changing to the motorbike goes outside", not pl.inside and not bf.cockpit.visible)
	down(); run(10); hud._process(DT)
	ok("on foot: outside, no button", not pl.inside and not hud.view_btn.visible)

# ------------------------------------------------------------------ التمن
func cost() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var c := car_at("cruiser")
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for q: Array in [["outside", false, false], ["inside, plain mirrors", true, false], ["inside, live mirrors", true, true], ["outside again", false, false]]:
		DebugShot.args.erase("mirrors"); DebugShot.args.erase("nomirrors"); DebugShot.args["mirrors" if q[2] else "nomirrors"] = "1"
		GraphicsSettings.inside = false
		for i in 40: await get_tree().process_frame
		GraphicsSettings.inside = q[1]
		var worst := 0.0
		for i in 50:
			var t := Time.get_ticks_usec(); await get_tree().process_frame; worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		var t0 := Time.get_ticks_usec(); var g := 0.0; var cpu := 0.0; var n := 0; var dc := 0.0
		while Time.get_ticks_usec() - t0 < 5_000_000:
			await get_tree().process_frame
			n += 1; g += RenderingServer.viewport_get_measured_render_time_gpu(vp); cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp); dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
		print("COST %-24s frame %.2f ms  (cpu %.2f gpu %.2f)  draws %d  worst while switching %.0f ms" % [q[0], ms, cpu / n, g / n, dc / n, worst])
