extends Node
## اختبار الموتر، من غير شباك:
##   godot --headless --path game res://scripts/core/moto_test.tscn -- --mototest --mobile [--part=checks | --part=buttons | --part=stick] [--why]
## checks: السرعات والفرامل والغيارات والخبط والركوب والحفظ.
## buttons / stick: سوّاق آلي بيمشي نفس المشاوير بطريقة التحكم دي (إيدو متأخرة 0.2 ث وبترجف زي البشر)، عشان نقارن الطريقتين.

const DT := 1.0 / 30.0
## [من، إلى]: طريق كبير طويل، قطع المدينة، وأزقة الحي
const TRIPS := [[Vector2(244, -820), Vector2(-1100, -500)], [Vector2(-1212, 2320), Vector2(300, 2150)], [Vector2(-916, 1500), Vector2(-1212, 1900)], [Vector2(-1100, -500), Vector2(-250, 700)]]

var main: Node
var pl: Player
var hud: Hud
var m: Motorbike
var fails := 0

func ok(n: String, c: bool, extra := "") -> void:
	print(("PASS  " if c else "FAIL  ") + n + ("" if extra == "" else "   (" + extra + ")"))
	if not c: fails += 1

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; hud = main.hud; m = pl.moto
	hud.start_game()
	pl.set_process(false)
	if DebugShot.args.has("veh"): m = pl.give_car(str(DebugShot.args["veh"]), Vector2(pl.pos.x + 5.0, pl.pos.z), 0.0)
	var part := str(DebugShot.args.get("part", "checks"))
	if part == "checks": GraphicsSettings.moto_ctl = "buttons"; await _checks(); await _cars()
	else: await _trips(part)
	print("MOTOTEST %s DONE  fails=%d" % [part, fails])
	get_tree().quit(1 if fails else 0)

func _go(p: Vector2, ry: float) -> void:
	if pl.on_moto: pl._leave_moto()
	main.world.load_around(p)
	pl.mount_t = 0.0
	pl.place_at(p.x, p.y); m.place(p, ry); m.high = true
	pl.veh = m; pl.near_moto = true; pl.toggle_mount(); pl.mount_t = 0.0; pl._mt_t = 1.0; pl.ride_k = 1.0
	pl.yaw = ry + PI; pl._since_look = 99.0
	hud.joy = Vector2.ZERO; pl._process(DT)
	hud.gas_on = false; hud.brake_on = false; hud.horn_on = false

func _run(sec: float, each := Callable()) -> void:
	for i in int(sec / DT):
		pl._process(DT)
		if each.is_valid() and each.call(): return
		if i % 10 == 0: await get_tree().process_frame

## أطول خط شبه مستقيم في طرق النوع ده: [البداية، الاتجاه، الطول]
func _straight(kinds: Array) -> Array:
	var best := [Vector2.ZERO, 0.0, 0.0]
	for r: Dictionary in WorldData.roads:
		if not r["kind"] in kinds: continue
		var d: PackedVector2Array = r["dense"]
		var i := 0
		while i < d.size() - 2:
			var a := (d[i + 1] - d[i]).angle()
			var j := i + 1
			while j < d.size() - 1 and absf(angle_difference(a, (d[j + 1] - d[i]).angle())) < 0.02 and WorldData.in_play(d[j].x, d[j].y): j += 1
			var l := d[i].distance_to(d[j])
			if l > best[2] and WorldData.in_play(d[i].x, d[i].y): best = [d[i], atan2(d[j].x - d[i].x, d[j].y - d[i].y), l]
			i = j
	return best

func _checks() -> void:
	ok("20% over the spec sheet, then 65% more", is_equal_approx(Motorbike.ROAD, 33.6 * 1.65) and is_equal_approx(Motorbike.TRACK, 26.4 * 1.65) and is_equal_approx(Motorbike.OPEN, 18.0 * 1.65) and is_equal_approx(Motorbike.LANE, 12.0 * 1.65))
	# الأرض المحسوبة في خيط تاني = نفس الأرض بالظبط
	var same := true
	for tk: Vector2i in [Vector2i(3, 4), Vector2i(5, 6), Vector2i(8, 9)]:
		var out := {}
		var id := WorkerThreadPool.add_task(WorldData.tile_job.bind(tk, out))
		var a := WorldData.tile_prepare(tk)
		WorldData.tile_compute_rows(a, WorldData.TA)
		WorkerThreadPool.wait_for_task_completion(id)
		var b1: Dictionary = main.world._surface_start(a)
		var b2: Dictionary = main.world._surface_start(out["st"])
		id = WorkerThreadPool.add_task(main.world._surface_rows.bind(b2, 999))
		main.world._surface_rows(b1, 999)
		WorkerThreadPool.wait_for_task_completion(id)
		same = same and a["h"] == out["st"]["h"] and b1["c"] == b2["c"] and b1["a"] == b2["a"] and b1["b"] == b2["b"]
	ok("ground from the worker thread is identical", same)
	# السرعة على طريق كبير: نثبّت الأرض على «طريق» بقياس كلو في نفس الخط المستقيم
	var s := _straight(["arterial", "connector"])
	print("longest straight main road: %.0f m" % s[2])
	_go(s[0], s[1])
	hud.gas_on = true
	var box := {"t": 0.0, "t60": 0.0, "g": 0, "top": 0.0, "rpm": 0.0, "d": 0.0}
	var end: Vector2 = s[0] + Vector2(sin(s[1]), cos(s[1])) * (float(s[2]) - 60.0)
	await _run(60.0, func() -> bool:
		box["t"] += DT; box["d"] += m.v * DT
		if box["t60"] == 0.0 and m.kmh() >= 60.0: box["t60"] = box["t"]
		box["g"] = maxi(box["g"], m.gear); box["top"] = maxf(box["top"], m.v); box["rpm"] = maxf(box["rpm"], m.rpm)
		# السوّاق بيعدّل الاتجاه على الخط
		var want := atan2(end.x - m.position.x, end.y - m.position.z)
		hud.joy = Vector2(clampf(-angle_difference(m.heading(), want) * 4.0, -1, 1), 0)
		return Vector2(m.position.x, m.position.z).distance_to(end) < 20.0)
	print("main road: 0-60 km/h in %.1f s, reached %.0f km/h after %.1f s and %.0f m, gear %d, peak %.0f rpm" % [box["t60"], box["top"] * 3.6, box["t"], box["d"], box["g"] + 1, box["rpm"]])
	ok("faster than a galloping camel twice over", box["top"] > 24.0 * Pace.K, "%.1f m/s" % box["top"])
	ok("never over the limit", box["top"] <= Motorbike.ROAD + 0.01)
	ok("uses the gearbox", box["g"] >= 3 and box["rpm"] < 9800.0)
	hud.gas_on = false; hud.joy = Vector2.ZERO; hud.brake_on = true
	var v0 := m.v; var p0 := m.position
	await _run(8.0, func() -> bool: return m.v <= 0.05)
	var want_d := v0 * v0 / (2.0 * Motorbike.BRAKE)
	ok("brakes to a stop", m.v <= 0.05 and absf(p0.distance_to(m.position) - want_d) < 6.0, "%.0f km/h to 0 in %.0f m" % [v0 * 3.6, p0.distance_to(m.position)])
	await _run(1.5)
	ok("holding the brake backs up slowly", m.v < -1.0 and m.v >= -Motorbike.REVERSE - 0.01, "%.2f m/s" % m.v)
	hud.brake_on = false
	# أقصى سرعة على كل أرض (بنطلب السرعة 40 ث على أرض ثابتة من غير ما نتحرّك في الخريطة)
	for e: Array in [["main road", Motorbike.ROAD], ["track / town street", Motorbike.TRACK], ["open ground", Motorbike.OPEN], ["lane", Motorbike.LANE]]:
		var b := Motorbike.new(pl.herd); add_child(b)
		b.position = Vector3(1e5, 0, 1e5)
		b.limit = e[1]
		var t := 0.0
		while b.v < float(e[1]) * 0.98 and t < 90.0:
			b._road_t = 0.0; b.limit = e[1]; b._speed(DT, 1.0, 0.0); t += DT
		print("  %s: %.0f km/h, 98%% of it in %.1f s, gear %d at %.0f rpm" % [e[0], float(e[1]) * 3.6, t, b.gear + 1, b.rpm])
		ok("reaches the top speed on " + e[0], t < 60.0)
		b.high = false
		while b.v > Motorbike.LOW_MAX + 0.05 and t < 120.0: b._road_t = 0.0; b.limit = e[1]; b._speed(DT, 1.0, 0.0); t += DT
		ok("low speed holds 71 km/h or less, gears 1-3", b.v <= Motorbike.LOW_MAX + 0.06 and b.gear <= 2, "%.1f m/s gear %d" % [b.v, b.gear + 1])
		b.free()
	# الاتجاه: الجويستيك يمين = يلف يمين ويميل يمين
	_go(s[0], s[1]); hud.gas_on = true
	await _run(2.0)
	hud.joy = Vector2(1, 0); var h0 := m.heading()
	await _run(0.7)
	ok("stick right turns right and leans right", angle_difference(h0, m.heading()) < -0.15 and m._lean > 0.1, "turned %.2f lean %.2f" % [angle_difference(h0, m.heading()), m._lean])
	ok("rider sits on the seat", pl.human.position.distance_to(m.position) < 1.2 and pl.human.global_transform.basis.y.dot(m.global_transform.basis.y) > 0.99)
	# الحيطان: بنضرب في كل حيطة جنب الحي بسرعة عالية من كذا زاوية، وما لازم نعدّي
	var through := 0; var tries := 0; var stuck := 0
	for j in range(0, 60, 4):
		var o := j * 6
		var W := WorldData
		var c := Vector2(W.plots[o], W.plots[o + 1])
		main.world.load_around(c)
		var walls: Array = []
		for k: Variant in Collision.grid.get(Vector2i(floori(c.x / 8.0), floori(c.y / 8.0)), []): if k.box and not k.roof and k.hx * k.hz > 0.3: walls.append(k)
		if walls.is_empty(): continue
		var w: Collision.Col = walls[0]
		var long := w.hx > w.hz
		var nrm := Vector2(w.s, w.c) if long else Vector2(w.c, -w.s)
		for ang: float in [0.0, 0.6, 1.2]:
			var dir := (-nrm).rotated(ang)
			var from := Vector2(w.x, w.z) - dir * 14.0
			if not _open(from, dir, 0.6, Motorbike.R): continue        # البداية جوه بيت
			var b := Motorbike.new(pl.herd); add_child(b)
			b.place(from, atan2(dir.x, dir.y)); b.ridden = true; b.v = 33.0 * Pace.K
			var inside := false
			for i in 40:
				b.drive(DT, 0.0, 0.0, 0.0)
				var q := Collision.collide(b.position, 0.05)
				if Vector2(q.x - b.position.x, q.z - b.position.z).length() > 0.02: inside = true
			tries += 1
			if inside: through += 1
			# يقدر يطلع: يرجع ورا أو يلف
			var p1 := b.position
			for i in 90: b.drive(DT, 0.0, 1.0, 0.6)
			if b.position.distance_to(p1) < 0.8: stuck += 1
			b.free()
	ok("never inside a wall at 200 km/h", tries > 20 and through == 0, "%d of %d" % [through, tries])
	ok("can back away after a crash", stuck <= tries / 10, "%d of %d stuck" % [stuck, tries])
	# الركوب والنزول
	_go(s[0], s[1]); hud.gas_on = true
	await _run(3.0)
	var fast := m.v
	hud.mount_pressed = true; hud.gas_on = true
	await _run(6.0, func() -> bool: return not pl.on_moto)
	ok("getting off while riding brakes first", fast > 5.0 and not pl.on_moto and absf(m.v) < 0.01)
	await _run(1.0)
	ok("stands beside the bike, staff back, bike on its stand", pl.pos.distance_to(m.position) < 1.6 and pl.human.moto.k == 0.0 and m._lean < -0.1)
	ok("bike offered again", pl.near_moto and hud.mount_btn.text.begins_with("اركب الموتر"), hud.mount_btn.text)
	hud.gas_on = false
	# الحفظ
	var st := SaveGame.capture(pl, hud.guide)
	var at := m.position; var ry := m.heading()
	m.place(Vector2(0, 0), 1.0)
	ok("saved parked bike comes back", SaveGame.restore(main, st) and m.position.distance_to(at) < 0.1 and absf(angle_difference(m.heading(), ry)) < 0.01 and not pl.on_moto)
	pl.veh = m; pl.near_moto = true; pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0
	st = SaveGame.capture(pl, hud.guide)
	pl._leave_moto(); pl.mount_t = 0.0
	ok("saved while riding: riding again", SaveGame.restore(main, JSON.parse_string(JSON.stringify(st))) and pl.on_moto and pl.ride == null)
	st.erase("moto")
	ok("old save without a bike: parked next to the herder", SaveGame.restore(main, st) and not pl.on_moto and m.position.distance_to(pl.pos) < 25.0, "%.1f m" % m.position.distance_to(pl.pos))
	ok("bike is not in a wall", Collision.collide(m.position, 0.5).distance_to(m.position) < 0.01)

func _open(p: Vector2, dir: Vector2, half: float, r: float) -> bool:
	for s: float in [-half, 0.0, half]:
		var q := Vector3(p.x + dir.x * s, 0, p.y + dir.y * s)
		if Collision.collide_wide(q, r).distance_to(q) > 0.02: return false
	return true

## العربيات: الزحلقة وفرامل اليد، والحيطان، والحفظ، والركوب
func _cars() -> void:
	var s := _straight(["arterial", "connector"])
	main.life.set_process(false)                 # لوري المانجو من غير مشوار: اللعبة بتشيلو (MangoRun.tick)
	for k: String in Car.SPECS:
		m = pl.give_car(k, s[0], s[1])
		ok(k + ": hero, near and far bodies", (m as Car)._bodies.size() == 3 and (m as Car)._bodies.all(func(b: MeshInstance3D) -> bool: return b.mesh != null))
		_go(s[0], s[1]); hud.gas_on = true
		ok(k + ": driving it, not the bike", pl.on_moto and pl.veh == m and pl.moto.ridden == false)
		var top := [0.0, 0.0]
		await _run(14.0, func() -> bool:
			top[0] = maxf(top[0], m.v); top[1] += DT
			hud.joy = Vector2(clampf(-angle_difference(m.heading(), s[1]) * 4.0, -1, 1), 0)
			return false)
		ok(k + ": gets moving", top[0] > 20.0 * Pace.K * float(Car.SPECS[k].get("pace", 1.0)) and top[0] <= Motorbike.ROAD + 0.01, "%.0f km/h in 14 s" % (top[0] * 3.6))
		ok(k + ": the driver sits inside", pl.human.position.distance_to(m.position) < 1.6)
		# اللفّة العادية ما بتزحلق كتير، وفرامل اليد بتزحلق
		m.v = 16.0 * Pace.K; hud.gas_on = false; hud.joy = Vector2(1, 0)
		var most := [0.0]
		await _run(0.9, func() -> bool: most[0] = maxf(most[0], absf(m.slip)); return false)
		var calm: float = most[0]
		_go(s[0], s[1]); m.v = 16.0 * Pace.K; hud.joy = Vector2(1, 0); hud.hand_on = true; most[0] = 0.0
		var h0 := m.heading()
		await _run(0.9, func() -> bool: most[0] = maxf(most[0], absf(m.slip)); return false)
		ok(k + ": the hand brake slides, a normal turn does not", calm < 0.2 and most[0] > calm * 1.8, "%.2f and %.2f, turned %.0f deg" % [calm, most[0], rad_to_deg(absf(angle_difference(h0, m.heading())))])
		hud.hand_on = false; hud.joy = Vector2.ZERO; hud.brake_on = true
		await _run(5.0)
		ok(k + ": brakes, then backs up", m.v < -2.0, "%.1f" % m.v)
		hud.brake_on = false
		# الحيطان
		var through := 0; var tries := 0
		for j in range(0, 60, 6):
			var W := WorldData
			var c := Vector2(W.plots[j * 6], W.plots[j * 6 + 1])
			main.world.load_around(c)
			var walls: Array = []
			for q: Variant in Collision.grid.get(Vector2i(floori(c.x / 8.0), floori(c.y / 8.0)), []): if q.box and not q.roof and q.hx * q.hz > 0.3: walls.append(q)
			if walls.is_empty(): continue
			var w: Collision.Col = walls[0]
			var nrm := Vector2(w.s, w.c) if w.hx > w.hz else Vector2(w.c, -w.s)
			for ang: float in [0.0, 0.8]:
				var dir := (-nrm).rotated(ang)
				if not _open(Vector2(w.x, w.z) - dir * 14.0, dir, 2.0, Car.HALF_W): continue
				var b := Car.new(pl.herd, k); add_child(b)
				b.place(Vector2(w.x, w.z) - dir * 14.0, atan2(dir.x, dir.y)); b.ridden = true; b.v = 33.0 * Pace.K
				var inside := false
				for i in 40:
					b.drive(DT, 0.0, 0.0, 0.0)
					var z := Collision.collide(b.position, 0.05)
					if Vector2(z.x - b.position.x, z.z - b.position.z).length() > 0.02: inside = true
				tries += 1
				if inside: through += 1
				b.free()
		ok(k + ": never through a wall", tries > 6 and through == 0, "%d of %d" % [through, tries])
		# الحفظ وهو سايق، وبعدها واقفة
		_go(s[0], s[1])
		var st: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
		pl._leave_moto(); pl.mount_t = 0.0
		ok(k + ": out on the left side, clear of the car", m.gap(pl.pos) > 0.3 and m.gap(pl.pos) < 1.4, "%.2f" % m.gap(pl.pos))
		var inside_p := m.shove(m.position + Vector3(0.3, 0, 0.2), 0.4)
		ok(k + ": nobody walks into it", m.gap(inside_p) > 0.35)
		ok(k + ": saved while driving", SaveGame.restore(main, st) and pl.on_moto and pl.veh.kind == k)
		pl._leave_moto(); pl.mount_t = 0.0
		var at := pl.car(k).position
		st = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
		pl.car(k).place(Vector2(0, 0), 0.0)
		ok(k + ": saved parked", SaveGame.restore(main, st) and not pl.on_moto and pl.car(k).position.distance_to(at) < 0.1)
	var old: Dictionary = SaveGame.capture(pl, hud.guide); old.erase("cars")
	ok("an old save gets the Land Cruiser and no Buffalo", SaveGame.restore(main, old) and pl.car("cruiser") != null and pl.car("buffalo") == null and pl.fleet.size() == 2 and pl.car("cruiser").position.distance_to(pl.pos) < 60.0)
	ok("it is not in a wall", Collision.collide(pl.car("cruiser").position, 0.9).distance_to(pl.car("cruiser").position) < 0.01)

# ------------------------------------------------------------------ السوّاق الآلي
func _trips(ctl: String) -> void:
	GraphicsSettings.moto_ctl = ctl
	var sum := [0.0, 0.0, 0, 0.0, 0.0, 0]
	for t in TRIPS.size():
		if DebugShot.args.has("trip") and int(DebugShot.args["trip"]) != t: continue
		var r := await _trip(ctl, t)
		sum[5] += r["reset"]
		sum[0] += r["time"]; sum[1] += r["len"]; sum[2] += r["hits"]; sum[3] += r["off"] * r["time"]; sum[4] += r["wob"] * r["time"]
		print("  %s trip %d: %.0f m in %.0f s = %.0f km/h average (top %.0f), mean %.1f m from the line, worst %.1f m, off the road %.0f%%, hard hits %d, contacts %d, put back %d, thumb work %.1f /s, handlebar flips %.2f /s, finished %s" % [
			ctl, t, r["len"], r["time"], r["len"] / r["time"] * 3.6, r["top"] * 3.6, r["off"], r["worst"], r["out"] * 100.0, r["hits"], r["touch"], r["reset"], r["wob"], r["flips"], r["done"]])
		ok("%s trip %d finished" % [ctl, t], r["done"])
	print("%s TOTAL: %.0f m, average %.0f km/h, mean %.2f m off the line, hard hits %d, put back %d, thumb work %.2f /s" % [ctl, sum[1], sum[1] / sum[0] * 3.6, sum[3] / sum[0], sum[2], sum[5], sum[4] / sum[0]])

func _on_road(p: Vector2) -> bool:
	var l := Motorbike.ground_limit(p.x, p.y)
	return l != Motorbike.OPEN and l != Motorbike.SAND

func _trip(ctl: String, idx: int) -> Dictionary:
	var a: Vector2 = TRIPS[idx][0]
	main.world.load_around(a)
	pl.place_at(a.x, a.y)
	hud.guide.set_dest(TRIPS[idx][1], "x")
	var g: NavGuide = hud.guide
	var line := WorldData.densify(g.route, 2.0)
	hud.guide.clear()
	# من أول الشارع لآخرو (الطرفين ممكن يكونو جوه حوش)
	var i0 := 0
	while i0 < line.size() - 8 and not _on_road(line[i0]): i0 += 1
	var e := line.size()
	while e > i0 + 8 and not _on_road(line[e - 1]): e -= 1
	line = line.slice(0, e)
	var d0 := line[i0 + 2] - line[i0]
	_go(line[i0], atan2(d0.x, d0.y))
	m.hits = 0
	var N := RandomNumberGenerator.new(); N.seed = 40 + idx
	var seen: Array = []                  # تأخير الإيد
	var thumb := Vector2.ZERO
	var shaky := Vector2.ZERO
	var out := {"time": 0.0, "len": 0.0, "hits": 0, "off": 0.0, "worst": 0.0, "out": 0.0, "touch": 0, "reset": 0, "wob": 0.0, "flips": 0.0, "top": 0.0, "done": false}
	for k in range(i0, line.size() - 1): out["len"] += line[k].distance_to(line[k + 1])
	var at := i0
	var last_sign := 0.0
	var slow := 0.0
	var stuck := 0
	var n := 0
	while n < int(out["len"] / 3.0 / DT):
		n += 1
		var p := Vector2(m.position.x, m.position.z)
		for k in range(at, mini(at + 30, line.size())): if line[k].distance_squared_to(p) <= line[at].distance_squared_to(p): at = k
		if at >= line.size() - 6: out["done"] = true; break
		var off := line[at].distance_to(p)
		out["off"] += off; out["worst"] = maxf(out["worst"], off); out["top"] = maxf(out["top"], m.v)
		if Motorbike.ground_limit(p.x, p.y) <= Motorbike.OPEN and Motorbike.ground_limit(p.x, p.y) != Motorbike.LANE: out["out"] += 1.0
		# عينو على قدام حسب السرعة، والسرعة المناسبة للّفات الجاية
		var look := line[mini(at + int(clampf(m.v * 0.6, 4.0, 26.0) / 2.0), line.size() - 1)]
		var want := atan2(look.x - p.x, look.y - p.y)
		var safe := 99.0
		var ahead := int(clampf(m.v * m.v / 12.0 + 10.0, 10.0, 90.0) / 2.0)
		for k in range(maxi(3, at - 1), mini(at + ahead, line.size() - 6)):
			var bend := absf((line[k] - line[k - 3 if k >= 3 else 0]).angle_to(line[mini(k + 3, line.size() - 1)] - line[k]))
			if bend < 0.12: continue
			var vc := clampf(sqrt(Motorbike.TURN_G * 0.6 * 7.0 / bend), 3.5, 40.0 * Pace.K)
			safe = minf(safe, sqrt(vc * vc + 2.0 * Motorbike.BRAKE * 0.5 * maxf(0.0, (k - at) * 2.0 - 3.0)))
		seen.append([want, safe])
		var now: Array = seen[maxi(0, seen.size() - 7)]
		var goal := Vector2.ZERO
		var err := angle_difference(m.heading(), now[0])
		if n % 4 == 0: shaky = Vector2(N.randfn(0.0, 0.07), N.randfn(0.0, 0.07))
		if ctl == "buttons":
			goal = Vector2(clampf(-err * 2.2, -1.0, 1.0), 0.0)
			hud.gas_on = m.v < now[1]
			hud.brake_on = m.v > float(now[1]) + 1.5
		elif ctl in ["arrows", "wheel"]:
			# الأسهم: يضغط لما يبعد عن الخط، ويفك لما يقرب. الدركسون: زاوية
			hud.gas_on = m.v < now[1]
			hud.brake_on = m.v > float(now[1]) + 1.5
			if ctl == "wheel": goal = Vector2(clampf(-err * 1.8, -1.0, 1.0), 0.0); hud.moto_hud._angle = thumb.x * MotoHud.LOCK; hud.moto_hud._fingers = {0: Vector2.ZERO}
			else:
				var need := -err * 2.2
				var push := 0.0 if absf(need) < 0.16 or absf(m.steer) > absf(need) and signf(m.steer) == signf(need) else signf(need)
				hud.moto_hud._fingers = {} if push == 0.0 else {0: hud.moto_hud._hub() + Vector2(push * 40.0, 0)}
		else:
			var rel := clampf(angle_difference(pl.yaw + PI, now[0]), -1.7, 1.7)           # من الكاميرا
			var mag := clampf(float(now[1]) / m.limit, 0.3, 1.0)
			goal = Vector2(-sin(rel), cos(rel)) * mag
			hud.brake_on = m.v > float(now[1]) + 3.0
		var was := thumb
		thumb = thumb.move_toward((goal + shaky).limit_length(1.0), DT * 7.0)
		out["wob"] += was.distance_to(thumb)
		hud.joy = thumb
		var hit := m.position
		pl._process(DT)
		var f := m.forward() * m.v * DT
		if (m.position - hit - f).length() > maxf(0.12, absf(m.v) * DT * 0.3): out["touch"] += 1; if DebugShot.args.has("why") and int(out["touch"]) % 60 == 1: print("    contact at ", m.position.round(), " v ", snappedf(m.v, 0.1), " pushed ", (m.position - hit - f).snappedf(0.01), " limit ", m.limit)
		if absf(m.steer) > 0.12 and signf(m.steer) != last_sign: out["flips"] += 1.0; last_sign = signf(m.steer)
		# علق: زي أي زول بيرجع لورا
		slow = slow + DT if absf(m.v) < 0.5 else 0.0
		if slow > 1.5:
			stuck += 1
			if stuck > 12: break
			slow = 0.0
			if stuck % 2 == 0:                 # ما طلع براهو: نرجّعو في الشارع ونحسبها عليهو
				out["reset"] += 1; at = mini(at + 3, line.size() - 7)
				var hn := line[at + 2] - line[at]
				m.place(line[at], atan2(hn.x, hn.y)); pl.yaw = m.heading() + PI; seen.clear(); thumb = Vector2.ZERO
				continue
			hud.gas_on = false; hud.brake_on = true; hud.joy = Vector2(-hud.joy.x, 0) if ctl == "buttons" else Vector2.ZERO
			if ctl in ["arrows", "wheel"]: hud.moto_hud._fingers = {0: hud.moto_hud._hub() + Vector2(-40.0 if angle_difference(m.heading(), now[0]) < 0.0 else 40.0, 0)}; hud.moto_hud._angle = 0.0
			for k in 50: pl._process(DT); n += 1
			hud.brake_on = false
			if DebugShot.args.has("why"): print("    stuck at ", p.round(), " trip ", idx)
		if n % 3 == 0: await get_tree().process_frame
	out["time"] = n * DT
	out["off"] /= n; out["out"] /= n; out["wob"] /= out["time"]; out["flips"] /= out["time"]; out["hits"] = m.hits
	return out
