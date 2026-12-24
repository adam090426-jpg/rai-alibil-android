extends Node
## قياس شكل المدينة (من غير vsync):  godot --path game --resolution 1280x720 res://scripts/core/art_test.tscn -- --arttest --mobile --tier=1 --lines=720
##   --at=x,z;x,z   أماكن القياس (4 اتجاهات لكل مكان)     --keys   مثلثات ورسمات كل مجسم في أول مكان
##   --buildtime    زمن بنا حيشان البلاطات التقيلة           --lanes   (بيشتغل --headless) ممرات السوق وبوابات المرافق سالكة

var main: Node

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	var a: Dictionary = DebugShot.args
	main.hud.start_game()
	var fails := 0
	if a.has("lanes"): fails = _lanes()
	if a.has("buildtime"): _build_time()
	if a.has("at"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		for s: String in str(a["at"]).split(";"): await _measure(s)
	print("ARTTEST DONE  fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

func _ms(n: int) -> float:
	var t := Time.get_ticks_usec()
	for i in n: await get_tree().process_frame
	return float(Time.get_ticks_usec() - t) / 1000.0 / n

func _measure(s: String) -> void:
	var q: PackedStringArray = s.split(",")
	var p := Vector2(float(q[0]), float(q[1]))
	var pl: Node = main.player
	main.world.load_around(p)
	pl.place_at(p.x, p.y)
	pl.pitch = 0.2; pl.dist = 7.5
	var sum := 0.0
	var worst := 0.0
	var tris := 0.0
	var draws := 0.0
	await _ms(60)
	for i in 4:
		pl.yaw = 0.38 + i * PI * 0.5
		await _ms(25)
		var m: float = await _ms(70)
		sum += m; worst = maxf(worst, m)
		tris += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 4.0
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME) / 4.0
	print("ART %s  avg %.1f ms (%.0f fps)  worst %.1f ms  tris %d  draws %d" % [s, sum / 4.0, 4000.0 / sum, worst, tris, draws])
	if not DebugShot.args.has("keys"): return
	var names := {}
	for k: String in main.world.S: names[main.world.S[k].mesh] = k
	var groups := {}
	for n: Node in main.world.find_children("*", "MultiMeshInstance3D", true, false):
		var key: String = names.get(n.multimesh.mesh, "other")
		if not groups.has(key): groups[key] = []
		groups[key].append(n)
	var rows: Array = []
	var t0 := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var d0 := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	for key: String in groups:
		groups[key] = groups[key].filter(func(n: Variant) -> bool: return is_instance_valid(n))
		for n: Variant in groups[key]: if is_instance_valid(n): n.visible = false
		await _ms(3)
		var off: float = await _ms(40)
		rows.append([t0 - Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), d0 - Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), key, off])
		for n: Variant in groups[key]: if is_instance_valid(n): n.visible = true
		await _ms(3)
		rows[-1].append(await _ms(40) - off)
	rows.sort_custom(func(x: Array, y: Array) -> bool: return x[4] > y[4])
	for r: Array in rows: if r[0] > 0 or r[4] > 0.25: print("  %7d tris %4d draws  %.2f ms  %s" % [r[0], r[1], r[4], r[2]])
	DebugShot.args.erase("keys")

## زمن _plot وبنا الـ MultiMesh لأتقل بلاطات (عدد الحيشان)
func _build_time() -> void:
	var W: Node = WorldData
	var ks: Array = W.plot_tiles.keys()
	ks.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return W.plot_tiles[x].size() > W.plot_tiles[y].size())
	for i in 4:
		var k: Vector2i = ks[i]
		W.tile_data(k)
		var warm := Node3D.new()                   # المرة الأولى بتحسب ارتفاعات البلاطات الجارة
		main.world.district.build_tile(k, warm, false, true)
		warm.free()
		var n := Node3D.new()
		var t := Time.get_ticks_usec()
		main.world.district.build_tile(k, n, false, true)
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		var c := 0
		for m: Node in n.get_children(): c += (m as MultiMeshInstance3D).multimesh.instance_count
		print("ART tile %s  %d yards  %d instances  %d nodes  %.1f ms" % [str(k), W.plot_tiles[k].size(), c, n.get_child_count(), ms])
		n.free()

func _hit(p: Vector2, r: float) -> bool:
	var v := Vector3(p.x, 0, p.y)
	return Collision.collide(v, r).distance_to(v) > 0.01

## فيضان من بداية السوق: الجمل (نص قطر 1.1) بيصل كل الممرات ويطلع من السوق. وبوابة كل مرفق سالكة والجوه واصل
func _lanes() -> int:
	var W: Node = WorldData
	var fails := 0
	var m: Dictionary = W.market
	var jobs: Array = [["market", m, Vector2.ZERO, [Vector2(0, 18.9), Vector2(0, -18.9), Vector2(16.5, 24), Vector2(-16.5, 24), Vector2(16.5, -24), Vector2(-16.5, -24), Vector2(0, 30.4), Vector2(0, -30.4), Vector2(0, 45), Vector2(0, -45), Vector2(-72, 30), Vector2(72, 0)]]]
	for f: Dictionary in W.facilities:
		var gx: float = f.get("gate", 0.0)
		jobs.append([f["id"], f, Vector2(gx, float(f["d"]) * 0.5 + 2.0), [Vector2(gx, float(f["d"]) * 0.5 - 2.0)]])
	for j: Array in jobs:
		var r: Dictionary = j[1]
		var o := Vector2(float(r["x"]), float(r["z"]))
		main.world.load_around(o)
		var hw := float(r["w"]) * 0.5 + 9.0
		var hd := float(r["d"]) * 0.5 + 9.0
		var ry: float = r["ry"]
		var seen := {}
		var start: Vector2 = j[2]
		var todo: Array[Vector2i] = [Vector2i(roundi(start.x), roundi(start.y))]
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			if seen.has(c) or absf(c.x) > hw or absf(c.y) > hd: continue
			var p := o + Vector2(c.x * cos(ry) + c.y * sin(ry), -c.x * sin(ry) + c.y * cos(ry))
			if _hit(p, 1.1): continue
			seen[c] = true
			for s: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]: todo.append(c + s)
		var miss: Array = []
		for t: Vector2 in j[3]:
			var ok := false
			for dx in [-1, 0, 1]: for dz in [-1, 0, 1]: ok = ok or seen.has(Vector2i(roundi(t.x) + dx, roundi(t.y) + dz))
			if not ok: miss.append(t)
		var inside := 0
		for c: Vector2i in seen: if absf(c.x) < hw - 10.0 and absf(c.y) < hd - 10.0: inside += 1
		print("%s  %s: camel reaches %d of %d points, %.0f%% of the ground inside is open%s" % ["PASS" if miss.is_empty() else "FAIL", j[0], j[3].size() - miss.size(), j[3].size(), 100.0 * inside / ((hw - 9.0) * (hd - 9.0) * 4.0), "" if miss.is_empty() else "  missing " + str(miss)])
		if not miss.is_empty(): fails += 1
	return fails
