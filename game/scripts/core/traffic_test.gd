extends Node
## فحص حركة الشوارع: godot --headless --path game res://scripts/core/traffic_test.tscn -- --traffictest --mobile [--tier=3]
## صور (بشباك): --out=C:/temp/x بيطلّع x_1.png لحدي x_6.png، و --time=20 للليل
## بيمشّي المواتر دقايق في أماكن مختلفة، ويتأكد: ما في حيطان، ما في نطّات، ما بيدخلوا في بعض ولا في اللاعب، وما بيظهروا قدامك فجأة.
const DT := 1.0 / 30.0
const PLACES := {"market": Vector2(-916, 1560), "east": Vector2(-656, 412), "centre": Vector2(-1100, 594), "north": Vector2(-1252, 108), "south": Vector2(-889, 1126), "edge": Vector2(-1000, 2560), "camp": Vector2(243, -860)}
var main: Node
var tr: Traffic
var pl: Player
var fails := 0

func ok(n: String, c: bool, extra := "") -> void:
	print(("PASS  " if c else "FAIL  ") + n + ("" if extra == "" else "   (" + extra + ")"))
	if not c: fails += 1

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; tr = main.traffic
	tr.set_process(false); main.walkers.set_process(false)
	main.hud.start_game()
	pl.set_process(false)
	WorldClock.frozen = false; WorldClock.running = false
	WorldClock.set_t(24.0 + 9.0)
	print("graph %d points, %d ms" % [tr.graph.star.get_point_count(), tr.graph.ms])
	if DebugShot.args.has("show"): await _show(str(DebugShot.args["out"])); return
	if DebugShot.args.has("out") and not DebugShot.args.has("amb"): await _shots(str(DebugShot.args["out"])); return
	if DebugShot.args.has("play"): await _play(); return
	if DebugShot.args.has("cost"): await _cost(); return
	if DebugShot.args.has("film"): await _film(); return
	if DebugShot.args.has("amb"): await _amb(str(DebugShot.args.get("out", ""))); return
	_hours()
	for n: String in PLACES: await _drive(n, PLACES[n])
	await _player()
	print("TRAFFICTEST DONE  fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

## فيديو: --film مع --write-movie x.avi --fixed-fps 24. في كل مكان الكاميرا بتختار الشارع الفيهو حركة أكتر
func _film() -> void:
	main.hud.root.visible = false
	pl.visible = false
	for shot: Array in [["market", 9.0], ["edge", 9.5], ["hospital", 9.5], ["school", 7.0], ["centre", 17.3], ["market", 18.7]]:
		WorldClock.set_t(24.0 + shot[1])
		var p: Vector2 = tr._hosp["gate"] if shot[0] == "hospital" else (Vector2(-1840, 640) if shot[0] == "school" else PLACES[shot[0]])
		_go(p)
		for i in int(25.0 / DT): _tick()
		var best := -1.0; var at := Vector3.ZERO; var to := Vector3.ZERO
		if shot[0] == "hospital":
			var by := tr.graph.star.get_point_position(tr.graph.star.get_closest_point(p)) + (p - (tr._hosp["far"] as Vector2)).normalized().orthogonal() * -30.0
			pl.place_at(by.x, by.y)
			var ax: Vector2 = (tr._hosp["gate"] - tr._hosp["far"]).normalized()
			var c := p + ax * 9.0 + ax.orthogonal() * 7.0
			at = Vector3(c.x, WorldData.get_height(c.x, c.y) + 2.6, c.y); to = Vector3(p.x, at.y - 1.4, p.y) - Vector3(ax.x, 0, ax.y) * 14.0
			if tr.amb: tr.amb.rest = 0.5
		else:
			var all: Array[Vector2] = []
			for b in tr.bikes: all.append(b.flat() + b.forward() * b.v * 2.0)
			for w in main.walkers.list: all.append(w.pos)
			for id in tr.graph.near(p, 90.0) if tr.graph.has_method("near") else tr._close:
				var o := tr.graph.star.get_point_position(id)
				var y := WorldData.get_height(o.x, o.y) + 2.7
				for k in 12:
					var a := k * TAU / 12.0
					var f := Vector2(cos(a), sin(a))
					var sc := 0.0
					for q in all:
						var d := q - o
						if d.length() < 5.0 or d.length() > 45.0 or d.normalized().dot(f) < 0.8: continue
						if Collision.sight(Vector3(o.x, y, o.y), Vector3(q.x, y - 1.5, q.y), 0.0) > 0.97: sc += 1.0 / (1.0 + d.length() * 0.04)
					if sc > best: best = sc; at = Vector3(o.x, y, o.y); to = at + Vector3(f.x, -0.09, f.y) * 10.0
		main.cam.position = at; main.cam.look_at(to)
		for i in 192:
			main.cam.position = at + (to - at).normalized() * i * 0.006 * Vector3(1, 0, 1)
			main.cam.look_at(to + Vector3(0, 0, 0))
			tr.tick(1.0 / 24.0); main.walkers.tick(1.0 / 24.0)
			await get_tree().process_frame
	get_tree().quit()

## الإسعاف: 10 دقايق جنب المستشفى. بتطلع وترجع، ما بتدخل في حيطة، وما بتظهر قدام العين. --amb (ومع --out صور)
func _amb(out: String) -> void:
	WorldClock.set_t(24.0 + float(DebugShot.args.get("time", "9.5")))
	var hosp: Dictionary = tr._hosp
	ok("hospital gate found", not hosp.is_empty())
	var at: Vector2 = hosp["gate"] + (hosp["gate"] - hosp["far"]).normalized() * 8.0 + (hosp["gate"] - hosp["far"]).normalized().orthogonal() * 9.0
	if DebugShot.args.has("far"): at = PLACES["centre"]
	_go(at)
	if out != "": main.hud.root.visible = false
	var was := ""; var log := []; var walls := 0; var wall_at := ""; var popped := 0; var still := 0.0; var most := 0.0; var hop := 0.0; var pos := Vector2.ZERO; var last: TrafficCar = null; var top := 0.0; var shots := {}; var turn := 0.0; var hd := 0.0; var hits := 0
	for i in int(float(DebugShot.args.get("mins", "10")) * 60.0 / DT):
		_tick()
		var a := tr.amb
		var now := a.state + ("*" if a.siren else "") if a else "-"
		if now != was: log.append("%s %.0fs" % [now, i * DT]); was = now
		if a:
			if a != last and i > 0 and (tr.seen(a.position)): popped += 1
			if a == last and a.owed == 0.0:
				hop = maxf(hop, a.flat().distance_to(pos) - a.v * DT * 4.0); turn = maxf(turn, absf(angle_difference(hd, a._h)))
			if a.owed == 0.0 or a != last: pos = a.flat(); hd = a._h
			top = maxf(top, a.v)
			still = still + DT if a.state != "park" and a.v < 0.1 else 0.0
			most = maxf(most, still)
			if i % 5 == 0:
				for e: float in [-0.8, 0.0, 0.8]:
					var q := a.flat() + a.forward() * a.half_len * e
					var w := Collision.collide(Vector3(q.x, 0, q.y), a.wide * 0.85)
					if Vector2(w.x - q.x, w.z - q.y).length() > 0.06: walls += 1; wall_at = "%s %s left %.0f" % [a.state, q, a.left()]
				for o in tr.bikes: if o != a and _near(a, o): hits += 1
			if out != "" and a.flat().distance_to(at) < 60.0:
				var k: String = "park" if a.state == "park" else ("yard_in" if a.state == "in" and a.left() < 16.0 else ("yard_out" if a.state == "out" and a.s > 8.0 and a.s < 18.0 else ("street" if a.left() > 60.0 and a.s > 45.0 else "")))
				if k != "" and not shots.has(k):
					for m: Vector2 in [Vector2(4.5, 6.0), Vector2(-4.5, 6.0), Vector2(5.0, -5.5), Vector2(-5.0, -5.5), Vector2(6.0, 3.0), Vector2(-6.0, 3.0)]:
						var c := a.flat() + a.right() * m.x + a.forward() * m.y
						var w := Collision.collide(Vector3(c.x, 0, c.y), 0.8)
						if Vector2(w.x, w.z).distance_to(c) > 0.05: continue
						main.cam.position = Vector3(c.x, WorldData.get_height(c.x, c.y) + 2.4, c.y); main.cam.look_at(a.position + Vector3.UP * 0.9)
						if Collision.sight(main.cam.position, a.position + Vector3.UP * 1.2, 0.0) < 0.97: continue
						shots[k] = true
						for j in 8: await get_tree().process_frame
						get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, k])
						main.cam.position = pl.pos + Vector3(5, 3, 5)
						break
		last = a
		if i % 60 == 0: await get_tree().process_frame
	if out != "":                                     # البرندات
		var f: Dictionary = WorldData.facilities.filter(func(q: Dictionary) -> bool: return str(q["id"]) == "hospital")[0]
		var ar := Walkers.Area.new(f)
		for v: Array in [[Vector2(-20, -8), Vector2(-4, -20)], [Vector2(6, 2), Vector2(24, -14)], [Vector2(-58, 14), Vector2(-70, -14)]]:
			var c := ar.world(v[0]); var q := ar.world(v[1])
			main.world.load_around(c)
			var y := WorldData.get_height(c.x, c.y)
			main.cam.position = Vector3(c.x, y + 2.1, c.y); main.cam.look_at(Vector3(q.x, y + 1.0, q.y))
			for j in 12: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("%s_ver%d.png" % [out, int(v[0].x)])
	print("ambulance: ", log)
	var trips := log.filter(func(t: String) -> bool: return t.begins_with("out")).size()
	var back := log.filter(func(t: String) -> bool: return t.begins_with("in*")).size()
	ok("goes out and comes back", trips > 1 and back > 0 if not DebugShot.args.has("far") else back > 0, "%d out, %d in, top %.0f km/h" % [trips, back, top * 3.6])
	ok("not inside walls", walls <= 2, "%d %s" % [walls, wall_at])
	ok("smooth", hop < 0.45 and turn < 0.4, "hop %.2f turn %.2f" % [hop, turn])
	ok("never appears in view", popped == 0, str(popped))
	ok("never stuck", most < 20.0, "%.0f s" % most)
	ok("does not touch others", hits < 12, str(hits))
	print("TRAFFICTEST DONE  fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

## صورة لكل نوع: --show (أو --show=lorry,karo). كل نوع بنقعد نستنى واحد منو يمر
func _show(out: String) -> void:
	main.hud.root.visible = false
	WorldClock.set_t(24.0 + float(DebugShot.args.get("time", "9")))
	var kinds: Array = str(DebugShot.args["show"]).split(",") if str(DebugShot.args["show"]).length() > 2 else ["karo", "rickshaw", "trike", "lorry", "daffar", "pickup", "sedan"]
	for k: String in kinds:
		var b: TrafficBike = null
		for n: String in ["market", "edge", "centre", "east", "market", "edge"]:
			_go(PLACES[n])
			for i in int(20.0 / DT):
				_tick()
				if i % 30 == 0 and i > 100: for q in tr.bikes: if q.kind == k and q.v > 1.0 and absf(angle_difference(q._h, q.forward().angle_to(q.dir_at(q.s + 6.0)) + q._h)) < 0.05: b = q
				if b: break
			if b: break
		if b == null: print("no ", k); continue
		main.world.load_around(b.flat())
		var l := b.half_len
		for v: Array in [[1.1 + l * 0.9, 1.6 + l * 1.5, 1.3 + l * 0.32], [-1.4 - l * 0.8, -1.5 - l * 1.4, 1.5 + l * 0.4]]:
			for i in 200:                         # لحدي ما مكان الكاميرا يكون فاضي (ما ورا حيطة)
				var c: Vector2 = b.flat() + b.right() * v[0] + b.forward() * v[1]
				var w := Collision.collide(Vector3(c.x, 0, c.y), 1.2)
				if Vector2(w.x, w.z).distance_to(c) < 0.05: break
				_tick()
			for i in 12:
				tr.tick(0.016)
				var f := b.forward(); var r := b.right()
				main.cam.position = b.position + Vector3(r.x * v[0] + f.x * v[1], v[2], r.y * v[0] + f.y * v[1])
				main.cam.look_at(b.position + Vector3.UP * 0.9)
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [out, k, 1 if v[0] > 0 else 2])
	get_tree().quit()

## الكاميرا جنب موتر ماشي في كل مكان
func _shots(out: String) -> void:
	main.hud.root.visible = false
	WorldClock.set_t(24.0 + float(DebugShot.args.get("time", "9")))
	var k := 0
	var camel := DebugShot.args.has("camel")
	for n: String in ["market", "centre", "edge"] if camel else ["east", "market", "centre"]:
		_go(PLACES[n])
		for i in int(12.0 / DT): _tick()
		var b: TrafficBike = null
		for q in tr.bikes: if (q is TrafficCamel if camel else q.v > 3.0) and (b == null or q.flat().distance_to(PLACES[n]) < b.flat().distance_to(PLACES[n])): b = q
		if b == null: continue
		main.world.load_around(b.flat())
		for v: Array in [[3.6, 4.6, 1.9], [-4.6, -2.0, 2.0]] if camel else [[2.2, 4.2, 1.5], [-2.6, -5.0, 1.9]]:
			k += 1
			for i in 14:
				tr.tick(0.016)
				var f := b.forward(); var r := b.right()
				var c := b.position + Vector3(r.x * v[0] + f.x * v[1], v[2], r.y * v[0] + f.y * v[1])
				main.cam.position = c
				main.cam.look_at(b.position + Vector3.UP * (1.5 if camel else 0.85))
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, k])
	get_tree().quit()

const VIEW := {"east": 1.95, "centre": 0.6, "market": 2.4}      # النظرة بطول الشارع
## لعب عادي 20 ثانية في كل مكان: أطول فريم للحركة
func _play() -> void:
	pl.set_process(true); tr.set_process(true)
	for n: String in VIEW:
		if DebugShot.args.has("only") and str(DebugShot.args["only"]) != n: continue
		_go(PLACES[n])
		for i in 30: await get_tree().process_frame
		var walk := not DebugShot.args.has("stand")
		if walk: main.hud.joy = Vector2(0, 1); main.hud.run_on = true
		pl.yaw = VIEW[n]; pl.pitch = 0.22
		var viewed := 0
		# بيجري بطول الشوارع زي لاعب عادي، لحدي نقطة بعيدة
		var star := tr.graph.star
		var far := star.get_closest_point(PLACES[n] + Vector2(sin(VIEW[n]), cos(VIEW[n])) * -260.0)
		var road := star.get_point_path(star.get_closest_point(PLACES[n]), far)
		var at := 0
		var all: Array = []; var t := 0.0; var close := 0
		while t < 25.0:
			await get_tree().process_frame
			t += get_process_delta_time()
			if walk:
				while at < road.size() - 1 and road[at].distance_to(Vector2(pl.pos.x, pl.pos.z)) < 6.0: at += 1
				var d := road[at] - Vector2(pl.pos.x, pl.pos.z)
				pl.yaw = lerp_angle(pl.yaw, atan2(-d.x, -d.y), 0.1)
			all.append(tr.us)
			for b in tr.bikes: if b.position.distance_to(pl.pos) < 60.0: close += 1; break
			for b in tr.bikes: if b.position.distance_to(pl.pos) < 100.0 and tr.seen(b.position): viewed += 1; break
		all.sort()
		print("PLAY %s  frames %d  median %d us  99%% %d us  worst %d us   nodes close %d ring %d   bikes %d   within 60 m %d%% of the time, on screen within 100 m %d%%" % [n, all.size(), all[all.size() / 2], all[int(all.size() * 0.99)], all[-1], tr._close.size(), tr._ring.size(), tr.bikes.size(), 100 * close / all.size(), 100 * viewed / all.size()])
	get_tree().quit()

## تكلفة الحركة في الفريم (بشباك): --cost
func _cost() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	pl.set_process(true)
	for n: String in ["east", "market"]:
		_go(PLACES[n])
		pl.yaw = 1.95; pl.pitch = 0.3
		tr.set_process(true)
		for i in 60: await get_tree().process_frame
		# أسوأ حالة: كلهم قدام الكاميرا
		tr.frozen = true
		pl.set_process(false)
		for i in tr.bikes.size():
			var b := tr.bikes[i]
			var w: Transform3D = main.cam.global_transform
			var q := w.origin - w.basis.z * (7.0 + i * 4.0) + w.basis.x * ((i % 3) - 1) * 2.0
			var fw := Vector2(-w.basis.z.x, -w.basis.z.z).normalized()
			var a := Vector2(q.x, q.z)
			b.set_line(PackedVector2Array([a, a + fw * 100.0, a + fw * 300.0]), PackedFloat32Array([6, 6, 6]), PackedFloat32Array([0.4, 0.4, 0.4]), 1.0)
		var on: Array = []; var off: Array = []; var cpu := 0
		for i in 11:
			tr.visible = true; tr.set_process(true)
			on.append(await DebugShot._ms(25)); cpu = maxi(cpu, tr.us)
			tr.visible = false; tr.set_process(false)
			off.append(await DebugShot._ms(25))
		tr.frozen = false; pl.set_process(true)
		on.sort(); off.sort()
		print("COST %-7s tier %d bikes %d  %.2f ms with, %.2f ms without  (costs %.2f, script up to %d us)" % [n, Quality.tier, tr.bikes.size(), on[5], off[5], on[5] - off[5], cpu])
	get_tree().quit()

func _hours() -> void:
	ok("busy in the morning, quiet at noon, empty at night", Traffic.busy(9, 0) > 0.9 and Traffic.busy(13.5, 0) < 0.7 and Traffic.busy(20.5, 0) < 0.45 and Traffic.busy(2, 0) == 0.0 and Traffic.busy(9, 1.0) < 0.5)

## العربات والناس مع بعض، زي اللعب
var tick_us := 0
func _tick() -> void:
	var t := Time.get_ticks_usec()
	tr.tick(DT)
	tick_us = Time.get_ticks_usec() - t
	if not tr.frozen: main.walkers.tick(DT)

func _go(p: Vector2) -> void:
	main.world.load_around(p)
	pl.place_at(p.x, p.y)
	pl.moto.place(p + Vector2(300, 300), 0.0)
	main.cam.position = pl.pos + Vector3(5, 3, 5); main.cam.look_at(pl.pos + Vector3.UP)
	tr.clear(); main.walkers.clear()

func _drive(n: String, p: Vector2) -> void:
	_go(p)
	var most := 0; var walls := 0; var wall_at := ""; var hop := 0.0; var hits := 0; var us := 0; var worst := 0; var still := 0.0; var popped := 0; var turn := 0.0
	var camels := {}; var on_route := tr._ring_route.size()
	var made := 0; var fast := 0.0; var steps := int(100.0 / DT); var seen_near := 0; var sum := 0
	var stage := {}; var walls_by := {}
	var was := {}; var stop := {}; var head := {}; var when := {}
	for i in steps:
		_tick()
		var t := tick_us
		us += t; stage[str(tr._job[0]) if not tr._job.is_empty() else "-"] = maxi(stage.get(str(tr._job[0]) if not tr._job.is_empty() else "-", 0), t) if i > 0 else 0
		if i > 0: worst = maxi(worst, t)
		most = maxi(most, tr.bikes.size()); sum += tr.bikes.size()
		for b in tr.bikes:
			var at := b.flat()
			camels[b.kind] = camels.get(b.kind, 0) + 1
			if b.owed > 0.0: continue               # ورا الكاميرا: لسه ما اتحرّك
			if was.has(b):
				var dn: int = i - when[b]
				hop = maxf(hop, at.distance_to(was[b]) - b.v * DT * dn)
				turn = maxf(turn, absf(angle_difference(head[b], b._h)) / dn)
			else:
				made += 1
				if i > 0 and tr._seen2(b.point(1.0)): popped += 1; print("  popped at %s, %.0f m from the camera, first seen by its line: %s" % [b.flat(), b.position.distance_to(main.cam.position), [0.0, 0.5, 1.0, 1.5, 4.0].map(func(m: float) -> bool: return tr._seen2(b.point(m)))])      # طالع من ورا حيطة عادي
			was[b] = at; head[b] = b._h; when[b] = i
			fast = maxf(fast, b.v)
			if b.parked or (b.blocked_by_player and b.v < 0.1): pass      # واقف للاعب: بيستنى زي سواق حقيقي
			else: stop[b] = stop.get(b, 0.0) + DT if b.v < 0.1 and b.left() > 1.0 else 0.0
			still = maxf(still, stop.get(b, 0.0))
			if stop.get(b, 0.0) > 15.0 and stop.get(b, 0.0) < 15.0 + DT * 1.5: print("  stuck %s at %s, you %.0f m, side %.1f>%.1f gap %.1f by player %s, back %.1f hold %.1f wedged %.1f jam %s s %.0f left %.0f nudge %s" % [b.kind, at.round(), b.position.distance_to(pl.pos), b.side, b.side_goal, b.gap, b.blocked_by_player, b.back, b.hold, b.wedged, ("%s %.1f m v %.1f back %.1f hold %.1f jam %s byp %s side %.1f>%.1f h %.0f/%.0f" % [b.jam.kind, b.jam.flat().distance_to(at), b.jam.v, b.jam.back, b.jam.hold, b.jam.jam.kind if is_instance_valid(b.jam.jam) and b.jam.jam else "-", b.jam.blocked_by_player, b.jam.side, b.jam.side_goal, rad_to_deg(b._h), rad_to_deg(b.jam._h)]) if is_instance_valid(b.jam) and b.jam else "-", b.s, b.left(), b.nudge])
			if i % 5 == 0:
				for e: float in ([0.0] if b.half_len < 1.5 else [-0.75, 0.0, 0.75]):       # الطويل: قدّام ونص وورا
					var at2 := at + b.forward() * b.half_len * e
					var q := Collision.collide(Vector3(at2.x, 0, at2.y), maxf(b.wide * 0.8, 0.3))
					if Vector2(q.x - at2.x, q.z - at2.y).length() > 0.06: walls += 1; walls_by[b.kind] = walls_by.get(b.kind, 0) + 1; if walls % 8 == 1: _why(b, at2); wall_at = "%s side %.1f half %.1f" % [at2.round(), b.side, b.half_here()]
				if at.distance_to(p) < 60.0: seen_near += 1
				for o in tr.bikes: if o != b and b.get_index() < o.get_index() and _near(b, o): hits += 1; if hits < 12 and hits % 3 == 1: print("  touch %d at %s, you %.0f m, %s %s: v %.1f %.1f  side %.1f>%.1f %.1f>%.1f  wait %.1f %.1f  ghost %.1f %.1f  heading %.0f %.0f  half %.1f gap %.1f %.1f  cap %.1f %.1f  dist %.1f" % [i, b.flat().round(), b.position.distance_to(pl.pos), b.kind, o.kind, b.v, o.v, b.side, b.side_goal, o.side, o.side_goal, b.waiting, o.waiting, b.ghost, o.ghost, rad_to_deg(b._h), rad_to_deg(o._h), b.half_here(), b.gap, o.gap, b.cap, o.cap, b.flat().distance_to(o.flat())])
		if i % 60 == 0: await get_tree().process_frame
	print("%-8s bikes max %d avg %.1f  kinds %s  made %d  near you %d%%  top %.0f km/h  tick avg %d us, worst %d us %s" % [n, most, float(sum) / steps, str(camels.keys()), made, 100 * seen_near / maxi(1, steps / 5), fast * 3.6, us / steps, worst, stage], tr.prof.map(func(x: int) -> int: return x / steps)); tr.prof = [0, 0, 0]
	ok(n + ": there is traffic", n == "camp" or (most >= mini(Traffic.MAX[Quality.tier], 3) and (camels.has("camel") or n in ["east", "north"])))
	ok(n + ": not inside walls", walls <= 2, "%d %s %s" % [walls, wall_at, walls_by])
	ok(n + ": smooth", hop < 0.45 and turn < 0.35, "hop %.2f m, turn %.2f rad" % [hop, turn])
	ok(n + ": do not touch each other", hits < 12, str(hits))
	ok(n + ": nobody stuck", still < 20.0, "%.0f s, %d backed up, %d through" % [still, tr.backs, tr.thrus]); tr.backs = 0; tr.thrus = 0
	ok(n + ": never appear in view", popped == 0, str(popped))

## بيلمسو بعض؟ (بطولهم، مش بالنص بس)
func _near(a: TrafficBike, b: TrafficBike) -> bool:
	var fa := a.forward() * (a.half_len - 0.1); var fb := b.forward() * (b.half_len - 0.1)
	var q := Geometry2D.get_closest_points_between_segments(a.flat() - fa, a.flat() + fa, b.flat() - fb, b.flat() + fb)
	return q[0].distance_to(q[1]) < (a.wide + b.wide) * 0.55

func _why(b: TrafficBike, at: Vector2) -> void:
	print("  wall: %s at %s heading %.0f on the line %.1f..%.1f %s" % [b.kind, at, rad_to_deg(b._h), b.s, b.length(), b.line.slice(maxi(0, b._seg - 2), b._seg + 5)])
	for c: Collision.Col in Collision.grid.get(Vector2i(floori(at.x / 8.0), floori(at.y / 8.0)), []):
		if Vector2(c.x - at.x, c.z - at.y).length() < 7.0: print("    %s (%.1f, %.1f) r %.2f hx %.1f hz %.1f roof %s top %.1f" % ["box" if c.box else "circle", c.x, c.z, c.r, c.hx, c.hz, c.roof, c.top])

## اللاعب واقف في نص الشارع قدام موتر جاي
func _player() -> void:
	var closest := 1e9; var passed := 0; var tries := 0; var stopped := 0; var where := ""; var near_c := 1e9
	for n: String in PLACES:
		if n == "camp": continue
		for turn in 4:
			tr.frozen = false
			_go(PLACES[n] + Vector2(turn * 40, 0))
			for i in 150: _tick()
			tr.frozen = true
			var b: TrafficBike = null
			for o in tr.bikes: if o.left() > 80.0 and (o is TrafficCamel) == (turn == 3) and (b == null or o.v > b.v): b = o
			if b == null: continue
			tries += 1
			for o in tr.bikes.duplicate(): if o != b: tr._drop(o)
			var q: Vector2 = b.point(b.s + 35.0) + Vector2(turn % 3 - 1, 0) * 0.4
			main.world.load_around(q)
			pl.place_at(q.x, q.y); pl.speed = 0.0
			var goal := b.s + 45.0
			for i in int((45.0 if turn == 3 else 30.0) / DT):
				_tick()
				var d := b.flat() - q
				var k := clampf(d.dot(b.forward()), -b.half_len, b.half_len)      # أقرب حتة من الموتر، مش نصّو بس
				var near := (d - b.forward() * k).length()
				if near < closest: closest = near; where = "%s %d v %.1f side %.1f half %.1f" % [n, turn, b.v, b.side, b.half_here()]
				if turn == 3: near_c = minf(near_c, near)
				if b.s > goal: passed += 1; break
			if b.s <= goal and b.v < 0.2: stopped += 1
			elif b.s <= goal: print("  neither: %s %d %s s %.0f of %.0f v %.1f back %.1f side %.1f>%.1f rounds %d" % [n, turn, b.kind, b.s, goal, b.v, b.back, b.side, b.side_goal, b.rounds])
	ok("a bike never runs over the player", tries > 5 and closest > 0.7, "%d tries, closest %.2f m (%s), by camel %.2f, passed %d, waited %d" % [tries, closest, where, near_c, passed, stopped])
	ok("and it goes around or waits", passed + stopped == tries)
	if tr.bikes.is_empty(): return
	var b: TrafficBike = tr.bikes[0]
	var out := tr.push(b.position + Vector3(0.1, 0, 0), 0.35)
	ok("the player cannot walk through a bike", Vector2(out.x - b.position.x, out.z - b.position.z).length() > 0.5)
