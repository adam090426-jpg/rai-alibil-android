extends Node
## فحص الجناين المزروعة: godot --headless --path game res://scripts/core/orchard_test.tscn -- --orchardtest --mobile --part=near
## الأجزاء: near (اللاصقة في المدينة)، belt (الحزام على الوادي)، north (الشمال الغربي؛ معاها --half=0 أو 1، عشان الزمن)
const PARTS := {"near": Vector2(-1900, 1700), "belt": Vector2(-3600, 1100), "north": Vector2(-5600, -3000)}
var _fails := 0
var main: Node

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

## شجر بلاطة: [[النوع، المكان]] (الرسم في headless ما بيرجّع الأماكن، فبناخدها من البنّا)
func trees(k: Vector2i) -> Array:
	var out := []
	var node := Node3D.new()
	main.world.orchard.log = out
	main.world.orchard.build_tile(k, node, false, true)
	main.world.orchard.log = null
	node.free()
	return out

func _ready() -> void:
	if DebugShot.args.is_empty(): DebugShot.args["orchardtest"] = "1"
	get_tree().create_timer(100.0).timeout.connect(func() -> void: print("ORCHARDTEST TIMEOUT"); get_tree().quit(2))
	SaveGame.path = "user://orchard_test.json"
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate(); add_child(main)
	while not main.warmed: await get_tree().process_frame
	main.set_process(false); main.player.set_process(false)
	var W := WorldData
	ok("all three orchards are planted", W.orchards.size() == 3 and W.planted.size() == 3, "%d of %d" % [W.planted.size(), W.orchards.size()])
	var part := str(DebugShot.args.get("part", "near"))
	var mid: Vector2 = PARTS[part]
	var half := int(DebugShot.args.get("half", "-1"))
	var e: Dictionary = W.orchard_at(mid.x, mid.y)
	var plan: Dictionary = e["plan"]
	var bb: Rect2 = e["bb"]
	var tiles := {}
	var all := []
	var slow := 0.0
	var first: Vector2i = W.tile_key(mid.x, mid.y)
	# البحث السريع عن الحد والدروب (مربعات) لازم يدي نفس الحساب الكامل
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var wrong := 0
	for i in 4000:
		var p := Vector2(rng.randf_range(bb.position.x - 80, bb.end.x + 80), rng.randf_range(bb.position.y - 80, bb.end.y + 80))
		if is_same(W.orchard_at(p.x, p.y), e) != Geometry2D.is_point_in_polygon(p, e["poly"]): wrong += 1
		var d := 1e9
		for l: PackedVector2Array in e["tracks"]:
			for j in l.size() - 1: d = minf(d, W.seg_dist(p, l[j], l[j + 1]))
		if d < 14.0 and absf(d - W.orchard_track(e, p.x, p.y)) > 0.01: wrong += 1
	ok("fast lookup equals the full one", wrong == 0, str(wrong))
	# البلاطات الفيها جنينة بس (والنص المطلوب)
	var ha := 0.0
	var mine := {}
	for i in range(0, int(bb.size.x), 20):
		for j in range(0, int(bb.size.y), 20):
			var p := bb.position + Vector2(i + 10, j + 10)
			if not is_same(W.orchard_at(p.x, p.y), e): continue
			var k: Vector2i = W.tile_key(p.x, p.y)
			if half >= 0 and (1 if p.x > mid.x else 0) != half and k != first: continue
			if half >= 0 and k != first and (1 if W.tile_origin(k).x + W.TILE * 0.5 > mid.x else 0) != half: continue
			mine[k] = true; ha += 0.04
	tiles = mine
	var bad := {"outside": 0, "road": 0, "track": 0, "khor": 0, "yard": 0, "house": 0, "wall": 0}
	var seen := {}
	var twice := 0
	for k: Vector2i in tiles:
		if not main.world.live.has(k): main.world._build_tile(k, true)
		var t0 := Time.get_ticks_usec()
		var got := trees(k)
		slow = maxf(slow, (Time.get_ticks_usec() - t0) / 1000.0)
		all.append_array(got.filter(func(t: Array) -> bool: return is_same(W.orchard_at(t[1].x, t[1].y), e)))
		var o: Vector2 = W.tile_origin(k)
		var box := Rect2(o, Vector2(W.TILE, W.TILE)).grow(20.0)
		var hs: Array = plan["houses"].filter(func(h: Array) -> bool: return box.has_point(Vector2(h[0], h[1])))
		var ws: Array = plan["walls"].filter(func(w: Array) -> bool: return box.intersects(Rect2(w[0], w[1], 0, 0).expand(Vector2(w[2], w[3])).grow(0.1)))
		for t: Array in got:
			var p: Vector2 = t[1]
			if seen.has(p): twice += 1
			seen[p] = true
			var at: Variant = W.orchard_at(p.x, p.y)
			if at == null: bad["outside"] += 1
			elif not is_same(at, e): continue
			if W.road_dist(p.x, p.y) < 4.0: bad["road"] += 1
			if W.orchard_track(e, p.x, p.y) < 3.4: bad["track"] += 1
			if W.khor_dist(p.x, p.y) < 7.5: bad["khor"] += 1
			if W.plot_at(p.x, p.y).z < 1.0: bad["yard"] += 1
			for h: Array in hs: if p.distance_to(Vector2(h[0], h[1])) < float(h[3]) * 0.5 + 2.5: bad["house"] += 1
			for w: Array in ws: if W.seg_dist(p, Vector2(w[0], w[1]), Vector2(w[2], w[3])) < 1.0: bad["wall"] += 1
	print("part %s: %d tiles, %.0f ha, %d ms" % [part, tiles.size(), ha, Time.get_ticks_msec()])
	var n := {}
	for t: Array in all: n[t[0]] = int(n.get(t[0], 0)) + 1
	var mango: int = int(n.get("omango", 0)) + int(n.get("omango2", 0))
	ok("density like the satellite picture", mango / ha > 38.0 and mango / ha < 70.0, "%d mango = %.0f/ha, all %d %s, heaviest tile %.0f ms" % [mango, mango / ha, all.size(), n, slow])
	ok("mostly mango, some guava and lemon", mango > all.size() * 0.55 and int(n.get("guava", 0)) > 40 and int(n.get("lemon", 0)) > 40)
	ok("no tree planted twice", twice == 0, str(twice))
	for k: String in bad: ok("no tree on: " + k, bad[k] == 0, str(bad[k]))
	# نفس المكان نفس الشجر، حتى لو المستوى اتغيّر
	var before := trees(first).map(func(t: Array) -> Vector2: return t[1])
	var tier := Quality.tier
	Quality.tier = Quality.LOW if tier != Quality.LOW else Quality.MEDIUM
	main.world.apply_quality(); main.world._build_tile(first, true)
	var after := trees(first).map(func(t: Array) -> Vector2: return t[1])
	Quality.tier = tier; main.world.apply_quality()
	before.sort(); after.sort()
	ok("the same trees every time and on every quality", before.size() > 100 and before == after, "%d / %d" % [before.size(), after.size()])
	var built := func(p: Vector2) -> bool: return tiles.has(W.tile_key(p.x, p.y))
	# الدروب سالكة للجمل (نص قطر 1.1) من أولها لآخرها
	var stuck := 0
	var steps := 0
	for l: PackedVector2Array in e["tracks"]:
		for i in l.size() - 1:
			var m := maxi(1, int(l[i].distance_to(l[i + 1]) / 1.5))
			for j in m:
				var p := l[i].lerp(l[i + 1], float(j) / m)
				if not built.call(p): continue
				var q := Collision.collide_wide(Vector3(p.x, W.get_height(p.x, p.y), p.y), 1.1)
				steps += 1
				if Vector2(q.x, q.z).distance_to(p) > 0.05: stuck += 1; print("   stuck at ", p)
	ok("a camel walks every track end to end", stuck == 0 and steps > 1000, "%d of %d steps" % [stuck, steps])
	var hit := 0
	var asked := 0
	for t: Array in all.slice(0, 400):
		if not str(t[0]).begins_with("omango"): continue
		asked += 1
		var q := Collision.collide(Vector3(t[1].x + 0.1, W.get_height(t[1].x, t[1].y), t[1].y), 0.35)
		if Vector2(q.x, q.z).distance_to(t[1]) > 0.5: hit += 1
	ok("trunks are solid", asked > 50 and hit == asked, "%d of %d" % [hit, asked])
	var solid := 0
	var walls := 0
	for w: Array in plan["walls"]:
		var m := (Vector2(w[0], w[1]) + Vector2(w[2], w[3])) * 0.5
		if not built.call(m): continue
		walls += 1
		var q := Collision.collide(Vector3(m.x, W.get_height(m.x, m.y), m.y), 0.35)
		if Vector2(q.x, q.z).distance_to(m) > 0.15: solid += 1
	ok("walls and thorn fences are solid", walls > 0 and solid > walls * 0.95, "%d of %d" % [solid, walls])
	ok("place name", W.place_name(mid.x, mid.y).begins_with("جنينة "), W.place_name(mid.x, mid.y))
	season(all)
	print("ORCHARD TEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)

## موسم المانجو: كل الشجر في الصيف، وربعو في الخريف، والرسم ماشي مع التقويم
func season(all: Array) -> void:
	var F: OrchardFruit = main.world.orchard.fruit
	var mangoes: Array = all.filter(func(t: Array) -> bool: return str(t[0]).begins_with("omango")).slice(0, 3000).map(func(t: Array) -> Vector2: return t[1])
	var part := func(month: float, stages: Array) -> float:
		return float(mangoes.filter(func(p: Vector2) -> bool: return OrchardFruit.state(p, month)["stage"] in stages).size()) / mangoes.size()
	ok("winter: the trees flower", part.call(11.7, ["flower"]) > 0.95, str(part.call(11.7, ["flower"])))
	ok("end of winter: green fruit on every tree", part.call(2.0, ["green"]) == 1.0, str(part.call(2.0, ["green"])))
	ok("April and May: every tree bears", part.call(3.5, ["green", "ripe", "falling"]) == 1.0 and part.call(4.2, ["ripe", "falling"]) == 1.0, "%.2f %.2f" % [part.call(3.5, ["ripe"]), part.call(4.2, ["ripe", "falling"])])
	var autumn: float = part.call(8.8, ["green", "ripe", "falling"])
	ok("autumn: a light season on some trees", autumn > 0.15 and autumn < 0.35, "%.2f" % autumn)
	var crop := func(month: float) -> float: return mangoes.reduce(func(sum: float, p: Vector2) -> float: return sum + float(OrchardFruit.state(p, month)["much"]), 0.0)
	var share: float = crop.call(8.4) / crop.call(3.4)
	ok("September: about a fifth of the summer crop, ripe", share > 0.16 and share < 0.24 and part.call(8.5, ["ripe"]) > 0.6 * part.call(8.5, ["green", "ripe", "falling"]), "%.2f" % share)
	ok("between the seasons: nothing", part.call(10.3, ["green", "ripe", "falling"]) == 0.0, str(part.call(10.3, ["green", "ripe", "falling"])))
	var was: Variant = DebugShot.args.get("month")
	var seen := {}
	for mo: String in ["3.6", "4.4", "8.8", "10.0"]:
		DebugShot.args["month"] = mo
		WorldClock.refresh(); F.refresh(true)
		var n := {}
		for mi: MultiMeshInstance3D in get_tree().get_nodes_in_group(OrchardFruit.GROUP):
			if not mi.visible: continue
			var c := mi.multimesh.visible_instance_count
			var k: String = mi.get_meta("kind")
			n[k] = int(n.get(k, 0)) + (mi.multimesh.instance_count if c < 0 else c)
		seen[mo] = n
	if was == null: DebugShot.args.erase("month")
	else: DebugShot.args["month"] = was
	WorldClock.refresh(); F.refresh(true)
	print("   drawn by month: ", seen)
	ok("the picture follows the calendar", seen["3.6"].get("hi", 0) > 500 and seen["8.8"].get("hi", 0) < seen["3.6"]["hi"] * 0.4 and seen["8.8"].get("hi", 0) > 50 and seen["4.4"].get("fallen", 0) > seen["4.4"]["hi"] * 2)
