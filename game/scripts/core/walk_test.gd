extends Node
## فحص الناس الماشين: godot --headless --path game res://scripts/core/walk_test.tscn -- --walktest --mobile [--tier=0..3] [--seed=N] [--only=market]
## صور (بشباك): --out=C:/temp/walk [--only=market] [--time=9]
var _fails := 0
var main: Node
var pl: Player
var wk: Walkers
var tr: Traffic
const DT := 1.0 / 30.0
var PLACES := {}

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("WALKTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	pl = main.player; wk = main.walkers; tr = main.traffic
	main.hud.start_game(); pl.set_process(false); main.set_process(false); tr.set_process(false); wk.set_process(false)
	WorldClock.running = false; WorldClock.frozen = false
	var m := WorldData.market
	PLACES["market"] = [Vector2(m["x"], m["z"]), 9.0]
	for a in wk.areas:
		if a.id == "hospital": PLACES["hospital"] = [a.gate.p + a.gate.out * 4.0, 9.5]
		if a.id == "school_old_secondary": PLACES["school"] = [a.gate.p + a.gate.out * 6.0, 7.0]
		if a.id == "court": PLACES["court"] = [a.gate.p + a.gate.out * 5.0, 9.0]
		if a.id == "mosque_grand": PLACES["mosque"] = [a.gate.p + a.gate.out * 6.0, 12.5]
	for a in wk.areas: if a.id.begins_with("fic_"): PLACES[a.id.trim_prefix("fic_")] = [a._o + a.gate.out * 12.0, 9.5]
	for i in WorldData.villages.size(): if WorldData.villages[i].has("plots"): PLACES["village%d" % i] = [Vector2(WorldData.villages[i]["x"], WorldData.villages[i]["z"]) + Vector2(0, -20), 17.0]
	PLACES["homes"] = [Vector2(-700, 900), 17.0]
	PLACES["night"] = [PLACES["market"][0], 1.0]
	if DebugShot.args.has("only"): for k: String in PLACES.keys(): if not k in str(DebugShot.args["only"]).split(","): PLACES.erase(k)
	if DebugShot.args.has("cost"): await _cost(); return
	if DebugShot.args.has("out"): await _shots(str(DebugShot.args["out"])); return
	for n: String in PLACES: await _run(n, PLACES[n][0], PLACES[n][1])
	if not DebugShot.args.has("only"): _player()
	print("WALKTEST DONE  fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)

func _go(p: Vector2, h: float) -> void:
	WorldClock.set_t(24.0 + h); WorldClock.refresh()
	main.world.load_around(p)
	pl.place_at(p.x, p.y)
	pl.moto.place(p + Vector2(300, 300), 0.0)
	main.cam.position = pl.pos + Vector3(5, 3, 5); main.cam.look_at(pl.pos + Vector3.UP)
	tr.clear(); wk.clear()

func _run(n: String, p: Vector2, h: float) -> void:
	_go(p, h)
	var was := {}; var born := {}; var made := 0; var popped := 0; var hop := 0.0; var walls := 0; var wall_at := ""; var most := 0; var sum := 0; var us := 0; var worst := 0
	var why := {}; var shops := 0; var stood := {}; var still := 0.0; var stop := {}; var hits := 0; var job := 0; var hold := 0; var turn := 0.0; var entered := 0; var closed := 0
	var steps := int(80.0 / DT)
	var astray := 0
	wk.tick(DT); wk.prof = {}
	for i in steps:
		tr.tick(DT)
		var t0 := Time.get_ticks_usec()
		var had := wk.list.duplicate() if i % 9 == 0 else []
		wk.tick(DT)
		var t := Time.get_ticks_usec() - t0
		if i > 0: us += t; worst = maxi(worst, t)
		most = maxi(most, wk.list.size()); sum += wk.list.size()
		for w in wk.list:
			if w.next and not stood.has(w) and w.b.node < 0 and w.line[w.line.size() - 1].distance_to(w.b.p) > 1.7: astray += 1
			if not born.has(w):
				born[w] = true; made += 1; why[w.why] = why.get(w.why, 0) + 1
				if i > 0 and not w.a.thru and tr.seen(Vector3(w.pos.x, w.y, w.pos.y)): popped += 1; print("  hit popped: %s at %s s %.1f lat %.2f, %.0f m, line seen %s" % [w.why, w.pos, w.s, w.lat, w.pos.distance_to(tr._at_player()), [0, 1, 2, 3, 4].map(func(k: int) -> bool: return wk._seen(w.line[k]))])
			elif w.owed == 0.0 and was.has(w):
				if w.pos.distance_to(was[w][0]) > 1.0: print("  hit hop %.1f: %s s %.1f left %.1f v %.1f side %.1f next %s stand %.1f from %s to %s, line %s" % [w.pos.distance_to(was[w][0]), w.why, w.s, w.left(), w.v, w.side, w.next, w.stand, was[w][0], w.pos, w.line.slice(0, 4)])
				hop = maxf(hop, w.pos.distance_to(was[w][0]) - (w.v + 0.95) * DT * (i - was[w][1]))
				turn = maxf(turn, absf(angle_difference(w.h, was[w][2])) / (i - was[w][1]))
			if w.owed == 0.0: was[w] = [w.pos, i, w.h]
			if w.next and w.stand > 0.5 and w.stand < 100.0 and not stood.has(w) and w.b.node < 0 and not w.b.thru:
				stood[w] = true; shops += 1
				if w.b.shop != Vector2.INF and not People.shop_open(People.seed_of(w.b.shop.x, w.b.shop.y), h): closed += 1
			if not w.next: stood.erase(w)
			stop[w] = stop.get(w, 0.0) + DT if w.v < 0.05 and w.stand <= 0.0 and not w.next else 0.0
			still = maxf(still, stop[w])
			if i % 6 == 0:
				if w.hold: hold += 1
				if not ((w.a.thru and w.s < 2.6) or (w.b.thru and w.left() < 2.6)):
					var q := Collision.collide(Vector3(w.pos.x, 0, w.pos.y), 0.18)
					if Vector2(q.x - w.pos.x, q.z - w.pos.y).length() > 0.03: walls += 1; _why(w) if walls < 3 else null; wall_at = "%s %s s %.1f left %.1f" % [w.why, w.pos, w.s, w.left()]
				for b in tr.bikes:
					var d := w.pos - b.flat()
					var k := clampf(d.dot(b.forward()), -b.half_len, b.half_len)
					if b.v > 0.6 and (d - b.forward() * k).length() < b.wide * 0.8 + 0.12: hits += 1; if hits % 3 == 1: print("  hit %d ahead %.1f lat %.1f heads %.1f goal %.1f stuck %.1f stand %.1f bike cap %.1f | %s v %.1f by %s v %.1f  hold %s road %s side %.1f, bike side %.1f gap %.1f at %s" % [i, d.dot(b.forward()), d.dot(b.right()), w.dir().dot(b.forward()), w.side_goal, w.stuck, w.stand, b.cap, w.why, w.v, b.kind, b.v, w.hold, w.road, w.side, b.side, b.gap, w.pos])
		if i % 60 == 0: await get_tree().process_frame
	print("%-8s want %d  max %d avg %.1f  made %d %s  shop stops %d  near: %d doors %d shops %d areas  tick %d us worst %d  held %d  lost %s" % [n, wk.wanted(), most, float(sum) / steps, made, why, shops, wk._doors.size(), wk._shops.size(), wk._near.size(), us / steps, worst, hold, wk.lost], wk.prof); wk.lost = {}; wk.prof = {}
	ok(n + ": people are there" if n != "night" else "night: the market is empty", (most >= mini(6, wk.wanted()) and most > 0 and (wk.wanted() > 3 or Quality.tier == 0 or n.begins_with("village"))) if n != "night" else most <= 1, "%d of %d" % [most, wk.wanted()])
	ok(n + ": not inside walls", walls <= 2, "%d %s" % [walls, wall_at])
	ok(n + ": smooth", hop < 0.12 and turn < 0.4, "hop %.2f turn %.2f" % [hop, turn])
	ok(n + ": every walk ends where it was meant to", astray == 0, str(astray))
	ok(n + ": never appear in view", popped == 0, str(popped))
	ok(n + ": nobody stuck", still < 20.0, "%.0f s" % still)
	ok(n + ": vehicles do not run people over", hits < 6, str(hits))
	if n == "market": ok("market: people buy, only from open shops", shops > 4 and closed == 0, "%d stops, %d at closed shops" % [shops, closed])
	if n in ["hospital", "school", "court", "mosque"]: ok(n + ": people go there", why.get({"hospital": "health", "court": "public"}.get(n, n), 0) > 2)

func _why(w: Walkers.Walker) -> void:
	print("  hit wall: %s at %s s %.1f left %.1f side %.2f lat %.2f line %s" % [w.why, w.pos, w.s, w.left(), w.side, w.lat, w.line.slice(maxi(0, w.seg - 2), w.seg + 4)])
	for c: Collision.Col in Collision.grid.get(Vector2i(floori(w.pos.x / 8.0), floori(w.pos.y / 8.0)), []):
		if Vector2(c.x - w.pos.x, c.z - w.pos.y).length() < 9.0 and not c.roof: print("  hit    %s (%.1f, %.1f) r %.2f hx %.1f hz %.1f top %.1f" % ["box" if c.box else "circle", c.x, c.z, c.r, c.hx, c.hz, c.top])

func _player() -> void:
	_go(PLACES["market"][0], 9.0)
	for i in 200: tr.tick(DT); wk.tick(DT)
	var w: Walkers.Walker = null
	for o in wk.list: if o.left() > 14.0 and o.v > 0.5 and not o.next: w = o
	if w == null: ok("someone to meet", false); return
	var goal := w.s + 9.0
	var q := w.point(w.s + 5.0)
	pl.place_at(q.x, q.y)
	var near := 1e9
	for i in int(25.0 / DT):
		wk.tick(DT)
		near = minf(near, w.pos.distance_to(q))
		if w.s > goal: break
	ok("walks around the player", w.s > goal and near > 0.45, "closest %.2f m" % near)
	var out := wk.push(Vector3(w.pos.x + 0.05, 0, w.pos.y), 0.35)
	ok("the player cannot walk through people", Vector2(out.x, out.z).distance_to(w.pos) > 0.5)

func _cost() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for n: String in ["market", "homes"]:
		if not PLACES.has(n): continue
		_go(PLACES[n][0], 9.0)
		pl.set_process(true); pl.yaw = 1.95; pl.pitch = 0.3
		for i in 60: tr.tick(0.016); wk.tick(0.016); await get_tree().process_frame
		var on: Array = []; var off: Array = []; var cpu := 0; var shown := 0; var tris := 0; var draws := 0
		wk.frozen = true
		for i in 11:
			wk.visible = true; wk.set_process(true)
			on.append(await DebugShot._ms(25)); cpu = maxi(cpu, wk.us)
			shown = 0
			for mi in wk._mm: shown += mi.multimesh.visible_instance_count
			tris = maxi(tris, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)); draws = maxi(draws, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			wk.visible = false; wk.set_process(false)
			off.append(await DebugShot._ms(25))
		wk.frozen = false; pl.set_process(false)
		on.sort(); off.sort()
		print("COST walkers %-7s tier %d people %d (in front %d)  %.2f ms with, %.2f ms without  (costs %.2f, script up to %d us)  all: %d triangles, %d draws" % [n, Quality.tier, wk.list.size(), shown, on[5], off[5], on[5] - off[5], cpu, tris, draws])
	get_tree().quit()

func _shots(out: String) -> void:
	main.hud.root.visible = false
	for n: String in PLACES:
		if DebugShot.args.has("only") and not n in str(DebugShot.args["only"]).split(","): continue
		_go(PLACES[n][0], float(DebugShot.args.get("time", PLACES[n][1])))
		for i in int(14.0 / DT): tr.tick(DT); wk.tick(DT)
		for shot in 2:
			# الكاميرا مكان ما في ناس كتار، وما ورا حيطة
			var best := -1.0; var at := Vector3.ZERO; var to := Vector3.ZERO
			if DebugShot.args.has("front"):                 # واجهة دكان فيهو زول بيشتري
				var fronts: Array = []
				for i in int(90.0 / DT):
					tr.tick(DT); wk.tick(DT)
					fronts = wk.list.filter(func(w: Walkers.Walker) -> bool: return w.next and w.stand > 3.0 and w.b.shop != Vector2.INF)
					if fronts.size() > shot: break
				print("front ", fronts.size())
				if fronts.is_empty(): continue
				var w: Walkers.Walker = fronts[mini(shot, fronts.size() - 1)]
				var sd := Vector2(-w.b.out.y, w.b.out.x)
				for d: float in [6.0, 4.5, 3.2, 2.4]:
					var o := w.pos + w.b.out * d + sd * d * 0.5
					at = Vector3(o.x, w.y + 1.9, o.y); to = Vector3(w.pos.x, w.y + 1.1, w.pos.y)
					if Collision.sight(at, to, 0.0) > 0.97: break
				main.cam.position = at; main.cam.look_at(to)
				for i in 10: wk.tick(0.016); await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [out, n, shot])
				continue
			for w in wk.list:
				for k in 8:
					var a := k * TAU / 8.0
					var o := w.pos + Vector2(cos(a), sin(a)) * (4.5 + shot * 3.0)
					var c := Collision.collide(Vector3(o.x, 0, o.y), 0.8)
					if absf(c.x - o.x) + absf(c.z - o.y) > 0.05: continue
					var cp := Vector3(o.x, WorldData.get_height(o.x, o.y) + 1.9 + shot * 0.8, o.y)
					var score := 0.0
					for q in wk.list:
						var d := q.pos - o
						if d.length() < 26.0 and d.length() > 2.0 and d.normalized().dot((w.pos - o).normalized()) > 0.86 and Collision.sight(cp, Vector3(q.pos.x, q.y + 1.2, q.pos.y), 0.0) > 0.97: score += 1.0 / (1.0 + d.length() * 0.08)
					if score > best: best = score; at = cp; to = Vector3(w.pos.x, w.y + 1.0, w.pos.y)
			main.cam.position = at; main.cam.look_at(to)
			for i in 10: wk.tick(0.016); await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [out, n, shot])
	get_tree().quit()
