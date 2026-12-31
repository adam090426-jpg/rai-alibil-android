extends Node
## فحص نموذج القيادة الجديد (actors/car_physics.gd) ضد الحالي، في ساحة السواقة:
##   godot --headless --path game res://scripts/core/phys_test.tscn -- --phystest --mobile [--veh=cruiser|buffalo] [--part=go|turn|road|wall]
## go: تسارع وفرملة ورجوع وسرعة قصوى. turn: توجيه في سرعات مختلفة وثبات. road: مطبات وطلعات وفريمات. wall: حيطان. من غير part = كلها.
const DT := 1.0 / 60.0
const GROUND := {"road": 0, "dirt": 1, "sand": 2}
var fails := 0
var y: Node
var pl: Player
var m: Car
var res := {}                     # [عربية][اسم] = رقم

func ok(n: String, c: bool, extra := "") -> void:
	print("%s  %s   %s" % ["PASS" if c else "FAIL", n, extra])
	if not c: fails += 1

func _ready() -> void:
	get_tree().create_timer(110.0).timeout.connect(func() -> void: print("PHYSTEST TIMEOUT"); get_tree().quit(2))
	y = (load("res://scenes/drive_yard.tscn") as PackedScene).instantiate()
	add_child(y)
	while not y.ready_now: await get_tree().process_frame
	pl = y.player
	pl.set_process(false); y.set_process(false)
	var part := str(DebugShot.args.get("part", "all"))
	for k: String in ["cruiser", "buffalo"]:
		if DebugShot.args.has("veh") and str(DebugShot.args["veh"]) != k: continue
		res[k] = {}
		if part in ["all", "go"]: await _go(k)
		if part in ["all", "turn"]: await _turn(k)
		if part in ["all", "road"]: await _road(k)
		if part in ["all", "wall"]: await _wall(k)
	if res.size() == 2 and part in ["all", "go"]:
		for q: String in ["0-100", "stop", "top road", "top sand"]: ok("the two cars differ: " + q, absf(res["cruiser"][q] - res["buffalo"][q]) > 0.02 * res["cruiser"][q], "%.1f / %.1f" % [res["cruiser"][q], res["buffalo"][q]])
	print("PHYSTEST DONE  fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

## فريم بين كل تجربة والتانية: آلاف الخطوات في فريم واحد كانت بتخلّي اللعبة ترتّب الأماكن دقايق بعد ما الفحص يخلص
func rest() -> void: await get_tree().process_frame

func start(k: String, spot: int, model := 0) -> void:
	y.kind = k; y.model = model; y.go(spot); y.meter.clear()
	m = pl.veh as Car

func run(t: float, gas: float, brake := 0.0, turn := 0.0, pull := 0.0, dt := DT) -> void:
	for i in roundi(t / dt): m.drive(dt, gas, brake, turn, pull); y.meter.feed(dt, m)

## نفس المكان طوال الوقت: عشان نقيس اللفّة من غير ما نطلع من الأرض دي
func pinned(t: float, sp: float, gas: float, turn: float, pull := 0.0) -> void:
	for i in roundi(t / DT):
		var at := m.position
		if sp > 0.0: m.phys.vx = sp; m.v = sp; m.phys._wrote = sp
		m.drive(DT, gas, 0.0, turn, pull)
		m.position = Vector3(at.x, m.position.y, at.z)

# ------------------------------------------------------------------ لقدام ولورا
func _go(k: String) -> void:
	for g: String in GROUND:
		await rest()
		start(k, GROUND[g])
		var t := 0.0; var t100 := -1.0; var top := 0.0; var most := 0.0
		while t < (24.0 if g == "road" else 14.0):
			var was := m.v
			m.drive(DT, 1.0, 0.0, 0.0); t += DT
			most = maxf(most, (m.v - was) / DT)
			if t100 < 0.0 and m.kmh() >= 100.0: t100 = t
			top = maxf(top, m.kmh())
			if m.position.z > 1400.0 or (g != "road" and m.position.z > 860.0): break
		res[k]["top " + g] = top
		if g == "road": res[k]["0-100"] = t100
		start(k, GROUND[g]); m.v = 100.0 / 3.6
		if g == "sand": m.v = 50.0 / 3.6
		var v0 := m.kmh(); m.limit = 60.0
		var z0 := m.position.z; var hard := 0.0; t = 0.0
		while m.v > 0.0 and t < 9.0:
			var was := m.v
			m.drive(DT, 0.0, 1.0, 0.0); t += DT; hard = maxf(hard, (was - m.v) / DT)
		if g == "road": res[k]["stop"] = m.position.z - z0
		print("  %s %s: 0-100 %.2f s, top %.0f km/h, push %.2f g | %.0f-0 in %.1f m, %.2f s, peak %.2f g" % [k, g, t100, top, most / 9.81, v0, m.position.z - z0, t, hard / 9.81])
	ok(k + ": slower on sand than dirt than road", res[k]["top sand"] < res[k]["top dirt"] * 0.8 and res[k]["top dirt"] < res[k]["top road"])
	ok(k + ": 0-100 believable for the game", res[k]["0-100"] > 4.5 and res[k]["0-100"] < 9.0, "%.2f" % res[k]["0-100"])
	ok(k + ": 100-0 not a sudden stop", res[k]["stop"] > 26.0 and res[k]["stop"] < 45.0, "%.1f m" % res[k]["stop"])
	# وقوف، رجوع لورا، وبعدها لقدام
	start(k, 0); run(1.5, 1.0); run(4.0, 0.0, 1.0); var back := m.v
	ok(k + ": brake held = reverse", back < -5.0, "%.0f km/h" % (back * 3.6))
	var z1 := m.position.z; run(0.5, 0.0, 1.0); ok(k + ": really moves back", m.position.z < z1 - 2.0)
	var t2 := 0.0
	while m.v < 1.0 and t2 < 5.0: m.drive(DT, 1.0, 0.0, 0.0); t2 += DT
	ok(k + ": gas from reverse goes forward within 1.2 s", t2 < 1.2, "%.2f s" % t2)
	# رجوع بالدركسون: الورا بيمشي ناحية اللفّة
	start(k, 3); run(2.0, 0.0, 1.0); var h0 := m.heading(); run(1.0, 0.0, 1.0, 1.0)
	ok(k + ": reverse with right lock swings the nose left", angle_difference(h0, m.heading()) > 0.2, "%.2f" % angle_difference(h0, m.heading()))
	# لا بنزين لا فرامل: بيهدا براهو ويقيف
	start(k, 0); m.v = 20.0; var t3 := 0.0
	while m.v > 0.0 and t3 < 60.0: m.drive(DT, 0.0, 0.0, 0.0); t3 += DT
	ok(k + ": coasts to a full stop", t3 > 5.0 and t3 < 25.0, "%.1f s" % t3)

# ------------------------------------------------------------------ اللفّ
func _turn(k: String) -> void:
	for g: String in GROUND:
		for sp: float in [10.0, 30.0, 60.0, 100.0, 150.0]:
			if g == "sand" and sp > 60.0: continue
			await rest()
			start(k, GROUND[g]); m.limit = 60.0
			var v := sp / 3.6
			pinned(0.5, v, 0.3, 0.0)
			var yaw := []; var slide := 0.0; var t := 0.0
			for i in 120:
				pinned(DT, v, 0.3, 1.0); yaw.append(absf(m.phys.r)); slide = maxf(slide, absf(m.phys.tail))
			var steady: float = yaw[119]; var rise := 0.0; var peak: float = yaw.max()
			for i in 120: if yaw[i] >= steady * 0.63: rise = (i + 1) * DT; break
			var back := 0
			while absf(m.phys.r) > steady * 0.08 and back < 240: pinned(DT, v, 0.3, 0.0); back += 1
			var rad := v / maxf(steady, 0.001)
			print("  %s %s %3.0f km/h: yaw %3.0f deg/s, %.2f g, radius %5.1f m, answers in %.2f s, overshoot %2.0f%%, straight in %.2f s, rear slides %.0f deg" % [k, g, sp, rad_to_deg(steady), steady * v / 9.81, rad, rise, (peak / steady - 1.0) * 100.0, back * DT, rad_to_deg(slide)])
			res[k]["%s %d" % [g, int(sp)]] = steady * v / 9.81
			ok("%s %s %.0f: quick but not instant, comes back straight" % [k, g, sp], rise > 0.03 and rise < 0.40 and back * DT < 0.9, "%.2f / %.2f" % [rise, back * DT])
			ok("%s %s %.0f: no spin" % [k, g, sp], rad_to_deg(slide) < 24.0 and peak / steady < 1.45)
	ok(k + ": grip road > dirt > sand", res[k]["road 60"] > res[k]["dirt 60"] * 1.1 and res[k]["dirt 60"] > res[k]["sand 60"] * 1.1)
	# بعد المطر
	var dry := WorldClock.wet; WorldClock.wet = 1.0
	start(k, 1); m.limit = 60.0; pinned(1.5, 60.0 / 3.6, 0.3, 1.0); var wet := absf(m.phys.r) * 60.0 / 3.6 / 9.81; WorldClock.wet = dry
	ok(k + ": wet dirt holds less than dry dirt", wet < res[k]["dirt 60"] * 0.85, "%.2f g, dry %.2f g" % [wet, res[k]["dirt 60"]])
	# لفّة بطيئة: محور العجل الورا ما بيزحف بالجنب، ومركز اللفّة على خطو
	start(k, 3); pinned(1.0, 10.0 / 3.6, 0.3, 1.0)
	var a := m.position; var b0 := _rear(); var side := 0.0; var way := 0.0
	for i in 60:
		m.phys.vx = 10.0 / 3.6; m.v = m.phys.vx; m.phys._wrote = m.v
		var h0 := m.heading(); m.drive(DT, 0.3, 0.0, 1.0)
		var d := _rear() - b0; b0 = _rear()
		var f := Vector2(sin((h0 + m.heading()) * 0.5), cos((h0 + m.heading()) * 0.5))
		side += absf(d.cross(f)); way += d.length()
	ok(k + ": slow turn rolls around the rear axle", side / way < 0.03 and a.distance_to(m.position) > 0.5, "%.3f" % (side / way))
	# غاز ودركسون على الآخر 6 ثواني في كل أرض: ما بتلفّ حوالين نفسها
	for g: String in GROUND:
		await rest()
		start(k, GROUND[g]); m.limit = 60.0; pinned(1.5, 0.0, 1.0, 0.0)
		var worst := 0.0
		for i in 360: pinned(DT, 0.0, 1.0, 1.0 if i % 90 < 45 else -1.0); worst = maxf(worst, absf(m.phys.tail))
		ok("%s %s: full gas, wheel left and right, stays pointed" % [k, g], rad_to_deg(worst) < 32.0, "%.0f deg at %.0f km/h" % [rad_to_deg(worst), m.kmh()])
	# فرامل على الآخر وهي لافّة
	start(k, 0); m.v = 25.0; m.limit = 60.0; var bad := 0.0
	for i in 200: m.drive(DT, 0.0, 1.0 if m.v > 0.3 else 0.0, 0.6 if m.v > 0.3 else 0.0); bad = maxf(bad, absf(m.phys.tail))
	ok(k + ": braking in a turn keeps the tail behind", rad_to_deg(bad) < 20.0, "%.0f deg" % rad_to_deg(bad))
	# فرامل اليد: الضهر بيزحف، ولما تفكّها بترجع
	start(k, 3); m.v = 60.0 / 3.6; m.limit = 60.0; var h1 := m.heading(); var out := 0.0
	run(0.25, 0.0, 0.0, 1.0)
	for i in 50: m.drive(DT, 0.0, 0.0, 1.0, 1.0); out = maxf(out, absf(m.phys.tail))
	var turned := absf(angle_difference(h1, m.heading()))
	run(1.5, 0.4, 0.0, 0.0)
	ok(k + ": hand brake throws the tail out, then it settles", rad_to_deg(out) > 20.0 and rad_to_deg(absf(m.phys.tail)) < 6.0 and turned > 0.7, "tail %.0f deg, turned %.0f deg" % [rad_to_deg(out), rad_to_deg(turned)])

func _rear() -> Vector2: return Vector2(m.position.x, m.position.z) + Vector2(sin(m.heading()), cos(m.heading())) * float(m.q["b"])

# ------------------------------------------------------------------ المطبات والطلعات والفريمات
func _road(k: String) -> void:
	# الوش بينزل في الفرامل وبيطلع في البنزين، والجسم بيميل برّه اللفّة
	start(k, 0); run(0.8, 1.0); var up := rad_to_deg(m.phys._p); run(1.6, 1.0); run(0.5, 0.0, 1.0); var down := rad_to_deg(m.phys._p)
	ok(k + ": nose up with gas, down with brakes", up > 0.4 and down < -0.8 and down > -6.0, "%.1f / %.1f deg" % [up, down])
	start(k, 3); pinned(1.2, 16.0, 0.3, 1.0); var lean := rad_to_deg(m.phys._q)
	ok(k + ": right turn leans the body left", lean < -1.2 and lean > -8.0, "%.1f deg" % lean)
	pinned(1.2, 16.0, 0.3, 0.0); ok(k + ": level again", absf(rad_to_deg(m.phys._q)) < 0.3)
	for sp: float in [30.0, 60.0, 100.0]:
		await rest()
		start(k, 5); m.v = sp / 3.6; m.limit = 60.0
		var lo := 9.0; var hi := -9.0; var fly := 0; var nose := 0.0; var gapped := 0.0
		while m.position.z < 845.0:
			m.v = sp / 3.6; m.drive(DT, 0.3, 0.0, 0.0)
			var gnd: float = (m.phys._g[0] + m.phys._g[1] + m.phys._g[2] + m.phys._g[3]) * 0.25
			lo = minf(lo, m.position.y - gnd); hi = maxf(hi, m.position.y - gnd); nose = maxf(nose, absf(m.phys._p))
			for i in 4: gapped = maxf(gapped, absf(m.phys.drop[i]))
			if m.phys.air: fly += 1
		print("  %s bumps %3.0f km/h: body %.0f to +%.0f cm over the wheels, nose %.1f deg, %d frames in the air" % [k, sp, lo * 100.0, hi * 100.0, rad_to_deg(nose), fly])
		ok("%s bumps %.0f: springs hold" % [k, sp], lo > -0.19 and hi < 0.6 and rad_to_deg(nose) < 14.0)
		run(1.5, 0.0, 1.0 if sp > 0.0 else 0.0)
	# الطلعات: بيطلع 30% من واقف، وبيقيف فيها وما بيتدحرج
	for i in 3:
		await rest()
		start(k, 6); var e: Array = y.HILLS[i]
		m.place(Vector2(430, float(e[0]) + 15.0), 0.0); pl.pos = m.position
		run(1.0, 0.0); var z0 := m.position.z
		run(2.0, 0.0); ok("%s %.0f%% hill: parked, does not roll" % [k, float(e[1]) * 100.0], absf(m.position.z - z0) < 0.05, "%.2f m" % (m.position.z - z0))
		run(2.0, 1.0); res[k]["hill%d" % i] = m.kmh()
	ok(k + ": steeper is slower, but climbs", res[k]["hill0"] > res[k]["hill1"] and res[k]["hill1"] > res[k]["hill2"] and res[k]["hill2"] > 12.0, "%.0f %.0f %.0f km/h after 2 s" % [res[k]["hill0"], res[k]["hill1"], res[k]["hill2"]])
	# نفس المشوار في 60 و 30 و 20 فريم
	var ends := []
	for dt: float in [1.0 / 60.0, 1.0 / 30.0, 1.0 / 20.0]:
		await rest()
		start(k, 0); var t := 0.0
		while t < 9.0 - 1e-6:
			m.drive(dt, 1.0 if t < 5.0 else 0.0, 1.0 if t > 7.0 else 0.0, (0.25 if t > 3.0 and t < 4.0 else 0.0) - (0.25 if t > 4.0 and t < 5.0 else 0.0)); t += dt
		ends.append(Vector2(m.position.x, m.position.z))
	ok(k + ": same drive at 60, 30 and 20 frames", ends[0].distance_to(ends[1]) < 4.0 and ends[0].distance_to(ends[2]) < 8.0, "%.1f m, %.1f m apart after %.0f m" % [ends[0].distance_to(ends[1]), ends[0].distance_to(ends[2]), ends[0].distance_to(Vector2(150, 50))])
	# التكلفة: نفس المشوار بالحالي وبالجديد
	var us := []
	for md: int in [1, 0, 1, 0]:
		await rest()
		start(k, 0, md); var t0 := Time.get_ticks_usec()
		for i in 900: m.drive(DT, 1.0 if i % 300 < 220 else 0.0, 1.0 if i % 300 > 250 else 0.0, sin(i * 0.02) * 0.3)
		us.append((Time.get_ticks_usec() - t0) / 900.0)
	var old := minf(us[0], us[2]); var new := minf(us[1], us[3])
	print("  %s cost per frame: current %.0f us, new %.0f us" % [k, old, new])
	ok(k + ": cheap", new - old < 350.0, "+%.0f us on this PC" % (new - old))

# ------------------------------------------------------------------ الحيطان
func _wall(k: String) -> void:
	for w in 4:
		var out := []
		for dt: float in [1.0 / 60.0, 1.0 / 30.0, 1.0 / 24.0]:
			await rest()
			start(k, 7 + w); m.v = 58.0 / 3.6
			for i in roundi(8.0 / dt):
				if y.meter._crash.is_empty(): m.v = 58.0 / 3.6
				m.drive(dt, 0.0, 0.0, 0.0); y.meter.feed(dt, m)
				if not y.meter.crash.is_empty(): break
			var c: Array = y.meter.crash if not y.meter.crash.is_empty() else [0.0, 0.0, 99.0]
			out.append(c)
		print("  %s wall %s: %s" % [k, [15, 30, 45, 90][w], out.map(func(c: Array) -> String: return "%.0f>%.0f km/h, jump %.0f cm" % c)])
		var kept: float = out.map(func(c: Array) -> float: return c[1]).min(); var most: float = out.map(func(c: Array) -> float: return c[1]).max()
		ok("%s wall %d: keeps what a wall leaves" % [k, w], kept > [42.0, 30.0, 14.0, -1.0][w] and most < [58.0, 54.0, 45.0, 9.0][w], "%.0f-%.0f" % [kept, most])
		ok("%s wall %d: no jump" % [k, w], out.all(func(c: Array) -> bool: return c[2] < 25.0))
