extends Node
## فحص سواقة كل المركبات (الموتر والعربات): سرعة الدركسون، وإنو الخبطة ما بتنقل المركبة ولا بتلفّها فجأة.
##   godot --headless --path game res://scripts/core/ride_test.tscn -- --ridetest --mobile [--veh=moto|cruiser|buffalo] [--part=steer|crash] [--runs=N] [--seed=N] [--why] [--newcar = نموذج القيادة الجديد]
const DT := 1.0 / 30.0
const JUMP := 0.25            # متر زيادة على مشيو في الفريم
var fails := 0
var main: Node
var pl: Player
var hud: Hud
var m: Motorbike
var rng := RandomNumberGenerator.new()

func ok(n: String, c: bool, extra := "") -> void:
	print("%s  %s   %s" % ["PASS" if c else "FAIL", n, extra])
	if not c: fails += 1

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("RIDETEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	pl = main.player; hud = main.hud
	SaveGame.new_game(); hud.start_game()
	pl.set_process(false); main.set_process(false); main.traffic.set_process(false); main.walkers.set_process(false)
	WorldClock.frozen = false; WorldClock.running = false; WorldClock.set_t(33.0); WorldClock.refresh()
	var part := str(DebugShot.args.get("part", "all"))
	for k: String in ["moto", "cruiser", "buffalo"]:
		if DebugShot.args.has("veh") and str(DebugShot.args["veh"]) != k: continue
		m = pl.moto if k == "moto" else pl.give_car(k, Vector2(pl.pos.x + 6.0, pl.pos.z), 0.0)
		if part in ["all", "steer"]: _steer(k)
		if part in ["all", "crash"]: await _crash(k)
	print("RIDETEST DONE  fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

func _go(p: Vector2, ry: float) -> void:
	if pl.on_moto: pl._leave_moto()
	main.world.load_around(p)
	pl.mount_t = 0.0; pl.place_at(p.x, p.y); m.place(p, ry); m.high = true
	pl.veh = m; pl.near_moto = true; pl.toggle_mount(); pl.mount_t = 0.0; pl._mt_t = 1.0; pl.ride_k = 1.0
	pl.yaw = ry + PI; pl._since_look = 99.0
	hud.gas_on = false; hud.brake_on = false; hud.hand_on = false; hud.joy = Vector2.ZERO

# ------------------------------------------------------------------ الدركسون
## ضغطة على السهم من سرعة ثابتة: كم ثانية لحدي ما الدركسون يلف، وكم لحدي ما المركبة تلف ربع دورة، ونص قطر اللفّة
func _steer(k: String) -> void:
	hud.touch = true; GraphicsSettings.moto_ctl = "arrows"
	var open := Vector2(-3000, -3000)          # برّه البلد وما في عوائق: بنثبّت المكان وبنقيس اللفّ بس
	for sp: float in [4.0, 10.0, 20.0, 40.0]:
		_go(open, 0.0); m.v = sp
		hud.moto_hud.arrange({}, Vector2(1280, 720))
		hud.moto_hud._fingers = {0: hud.moto_hud._pads[1]}
		var bars := -1.0; var quarter := -1.0; var t := 0.0; var h0 := m._h; var top := 0.0; var slid := 0.0
		pl._key_turn = 0.0
		while t < 9.0 and quarter < 0.0:
			m.v = sp
			var at := m.position
			pl._drive_moto(DT, Vector2.ZERO)
			m.position = at; t += DT
			top = maxf(top, absf(m._omega)); slid = maxf(slid, absf(m.slip))
			if bars < 0.0 and absf(m.steer) >= 0.9: bars = t
			if absf(angle_difference(h0, m._h)) >= PI * 0.5: quarter = t
		hud.moto_hud._fingers = {}
		var back := 0.0
		while absf(m.steer) > 0.05 and back < 2.0: m.v = sp; var at := m.position; pl._drive_moto(DT, Vector2.ZERO); m.position = at; back += DT
		print("  %-8s %3.0f km/h: bars over in %.2f s, quarter turn in %.2f s, radius %.1f m, slides %.2f, straight again in %.2f s" % [k, sp * 3.6, bars, quarter, sp / top, slid, back])
		ok("%s at %.0f km/h: the wheel follows the thumb" % [k, sp * 3.6], bars > 0.0 and bars <= 0.25 and back <= 0.25, "%.2f s, back %.2f s" % [bars, back])

# ------------------------------------------------------------------ الخبط
## الخط من a لـ b بيقطع عائق؟
func _crosses(a: Vector2, b: Vector2) -> bool:
	for i in range(floori(minf(a.x, b.x) / 8.0), floori(maxf(a.x, b.x) / 8.0) + 1):
		for j in range(floori(minf(a.y, b.y) / 8.0), floori(maxf(a.y, b.y) / 8.0) + 1):
			for c: Collision.Col in Collision.grid.get(Vector2i(i, j), []):
				if c.roof or not c.box: continue
				var p := Vector2((a.x - c.x) * c.c - (a.y - c.z) * c.s, (a.x - c.x) * c.s + (a.y - c.z) * c.c)
				var q := Vector2((b.x - c.x) * c.c - (b.y - c.z) * c.s, (b.x - c.x) * c.s + (b.y - c.z) * c.c)
				var d := q - p; var t0 := 0.0; var t1 := 1.0; var hit := true
				for ax in 2:
					var e := c.hx if ax == 0 else c.hz
					if absf(d[ax]) < 1e-7:
						if absf(p[ax]) >= e: hit = false
						continue
					var u := (-e - p[ax]) / d[ax]; var w := (e - p[ax]) / d[ax]
					t0 = maxf(t0, minf(u, w)); t1 = minf(t1, maxf(u, w))
				if hit and t0 < t1: return true
	return false

## سرعتها كلها، بالجنب كمان (النموذج الجديد بيزحف)
func _pace() -> float:
	var p: CarPhysics = (m as Car).phys if m is Car else null
	return maxf(Vector2(p.vx, p.vy).length(), absf(m.v)) if p else absf(m.v)

func _clear() -> bool:
	for s: float in m.probes:
		var p := m.position + Vector3(sin(m._h), 0, cos(m._h)) * s
		if Collision.collide(p, m.rad).distance_to(p) > 0.02: return false
	return true

func _crash(k: String) -> void:
	rng.seed = int(DebugShot.args.get("seed", 11))
	var runs := int(DebugShot.args.get("runs", 36))
	var spots: Array[Vector2] = []
	for r: Dictionary in WorldData.roads:
		if r["kind"] in ["lane", "cross_lane", "town_street"]: for p: Vector2 in r["dense"]: if WorldData.in_play(p.x, p.y): spots.append(p)
	var jumps := 0; var spins := 0; var cross := 0; var far := 0.0; var wild := 0.0; var bumps := 0; var stuck := 0; var done := 0; var cams := 0; var cam_far := 0.0; var us := 0; var n := 0
	var at := Vector2.ZERO
	var other: Motorbike = pl.moto if m != pl.moto else pl.car("cruiser")
	for r in runs:
		if r % 3 == 0: at = spots[rng.randi() % spots.size()]; main.world.load_around(at)        # نفس المكان: مركبة واقفة، وإبل، وحركة
		if r % 5 == 0: await get_tree().process_frame
		var ry := rng.randf() * TAU
		_go(at, ry)
		if not _clear(): continue
		done += 1
		main.traffic.clear(); main.walkers.clear()
		var dt: float = [DT, DT, 1.0 / 60.0, 0.09][rng.randi() % 4]  # تلفون سلس، وتلفون بيقطّع
		var f := Vector2(sin(ry), cos(ry))
		if r % 3 == 0 and other: other.place(at + f * rng.randf_range(8.0, 14.0) + Vector2(f.y, -f.x) * rng.randf_range(-1.5, 1.5), rng.randf() * TAU)
		if r % 3 == 1: for i in 3: var c: Camel = main.herd.camels[i]; var q := at + f * (9.0 + i * 3.0) + Vector2(f.y, -f.x) * rng.randf_range(-1.2, 1.2); c.position = Vector3(q.x, WorldData.get_height(q.x, q.y), q.y)
		if r % 3 == 2: for i in 40: main.traffic.tick(0.1); main.walkers.tick(0.1)
		if not _clear(): continue
		m.v = rng.randf_range(4.0, 34.0)
		var turn := 0.0; var t := 0.0; var next := 0.0
		var cam0 := Vector3.INF
		pl.pos = m.position; pl.heading = m._h; pl._camera(10.0, pl.pos)        # الكاميرا وصلت مكانها قبل ما نبدا
		while t < 5.0:
			if t >= next: next = t + rng.randf_range(0.3, 1.2); turn = [0.0, -1.0, 1.0, rng.randf_range(-1, 1)][rng.randi() % 4]
			var was := m.position; var h0 := m._h; var v0 := _pace(); var hits0 := m.hits
			var old: Array[Vector2] = []
			for s: float in m.probes: old.append(Vector2(was.x + sin(h0) * s, was.z + cos(h0) * s))
			if r % 3 == 2: main.traffic.tick(dt); main.walkers.tick(dt)
			var t0 := Time.get_ticks_usec()
			m.drive(dt, 1.0, 0.0, turn)
			us += Time.get_ticks_usec() - t0; n += 1
			pl.pos = m.position; pl.heading = m._h; t += dt
			pl._camera(dt, pl.pos)
			var moved := Vector2(m.position.x - was.x, m.position.z - was.z).length()
			var jump := moved - maxf(v0, _pace()) * dt
			var spin := absf(angle_difference(h0, m._h)) - absf(m._omega) * dt
			if m.hits > hits0: bumps += 1
			far = maxf(far, jump); wild = maxf(wild, spin)
			var bad := false
			if jump > JUMP: jumps += 1; bad = true
			if spin > Motorbike.SWING * dt + 0.03: spins += 1; bad = true
			for i in m.probes.size():
				if _crosses(old[i], Vector2(m.position.x + sin(m._h) * m.probes[i], m.position.z + cos(m._h) * m.probes[i])): cross += 1; bad = true; break
			if cam0 != Vector3.INF:
				var cj := pl.cam.position.distance_to(cam0) - moved
				cam_far = maxf(cam_far, cj)
				if cj > 3.0: cams += 1; if DebugShot.args.has("why"): print("    run %d t %.2f dt %.3f v %.1f camera %.1f m, k %.2f, seen %.2f" % [r, t, dt, m.v, cj, pl._cam_k, Collision.sight(pl.pos + Vector3(0, 2.2, 0), pl._cam_far, 0.45)])
			cam0 = pl.cam.position
			if bad and DebugShot.args.has("why"): print("    run %d t %.2f dt %.3f v %.1f>%.1f jump %.2f spin %.2f with %s" % [r, t, dt, v0, m.v, jump, spin, ["a parked one", "camels", "traffic"][r % 3]])
		# يقدر يطلع: يرجع ورا، ولو ما قدر يمشي لقدام
		var stop := m.position; var best := 0.0
		for g in 2:
			for i in 75:
				if r % 3 == 2: main.traffic.tick(DT); main.walkers.tick(DT)
				m.drive(DT, float(g), 1.0 - g, 0.7 if r % 2 else -0.7); best = maxf(best, m.position.distance_to(stop))
		if best < 1.0: stuck += 1; if DebugShot.args.has("why"): 
			print("    run %d stuck at %s heading %.2f v %.2f, %s" % [r, m.position, m._h, m.v, ["a parked one", "camels", "traffic"][r % 3]])
			for s: float in m.probes:
				var p := m.position + m.forward() * s
				for i in [-1, 0, 1]: for j in [-1, 0, 1]: for c: Collision.Col in Collision.grid.get(Vector2i(floori(p.x / 8.0) + i, floori(p.z / 8.0) + j), []):
					if not c.roof and Vector2(c.x - p.x, c.z - p.z).length() < 4.0: print("      probe %.2f near %s r %.2f half %.2f %.2f at %.2f %.2f" % [s, "box" if c.box else "round", c.r, c.hx, c.hz, c.x - p.x, c.z - p.z])
				for c in main.herd.camels: if c.position.distance_to(p) < 3.0: print("      probe %.2f camel %.2f m scale %.2f" % [s, c.position.distance_to(p), c.scale.x])
	print("  %-8s %d runs, %d hard hits: jumps %d (worst %.2f m), snaps round %d (worst %.0f deg), through walls %d, stuck %d, camera leaps %d (worst %.1f m), %d us a frame" % [k, done, bumps, jumps, far, spins, rad_to_deg(wild), cross, stuck, cams, cam_far, us / maxi(n, 1)])
	ok(k + ": enough crashes to judge", done > runs / 2 and bumps > done / 3, "%d in %d" % [bumps, done])
	ok(k + ": a crash never moves it somewhere else", jumps == 0, "%d, worst %.2f m" % [jumps, far])
	ok(k + ": a crash never snaps it round", spins == 0, "%d, worst %.0f deg" % [spins, rad_to_deg(wild)])
	ok(k + ": never through a wall", cross == 0, "%d" % cross)
	ok(k + ": the picture does not leap", cam_far < 3.0, "%d, worst %.1f m" % [cams, cam_far])
	ok(k + ": can always drive away", stuck <= done / 30, "%d of %d" % [stuck, done])
