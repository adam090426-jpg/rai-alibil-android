class_name FacilityShots
extends RefCounted
## أدوات فحص المرافق (مستشفى، مركز صحي، مؤسسات، دكاكين ومخابز) والسوق. بيناديها debug_shot.gd:
##   --marketdump=ملف.json   يكتب أماكن كل حاجة في السوق زي ما اللعبة بنتها (المرجع: tools/market_layout.json)

const MARKET_KEYS := ["shops", "stallRoof", "stallPosts", "mosque", "tank", "well"]

## كل نسخ MultiMesh للأنواع دي في بلاطة السوق: نوع → [[x, z, ry]...] (مرتبة)
static func market_layout(world) -> Dictionary:
	var W = WorldData
	var m: Dictionary = W.market
	var out := {}
	for key in MARKET_KEYS: out[key] = []
	for k in world.live:
		for mi in world.live[k].find_children("*", "MultiMeshInstance3D", true, false):
			for key in MARKET_KEYS:
				if mi.multimesh.mesh != world.S[key].mesh: continue
				for i in mi.multimesh.instance_count:
					var xf: Transform3D = mi.multimesh.get_instance_transform(i)
					var p: Vector3 = xf.origin + mi.position
					if W.rect_sd(p.x, p.z, m) > 0.0: continue
					out[key].append([snappedf(p.x, 0.01), snappedf(p.z, 0.01), snappedf(atan2(xf.basis.z.x, xf.basis.z.z), 0.0001)])
	for key in out: out[key].sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	return out

static func dump_market(main, path: String) -> void:
	main.world.load_around(Vector2(float(WorldData.market["x"]), float(WorldData.market["z"])))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(market_layout(main.world)))
	f.close()
	main.get_tree().quit()

## --districtshots=مجلد   صور من فوق: كل حي + السوق، وصورة للسوق من الأرض (من غير ضباب ولا إخفاء بالمسافة)
static func district_shots(main, dir: String) -> void:
	var W = WorldData
	var tree: SceneTree = main.get_tree()
	main.hud.start_game()
	main.hud.visible = false
	main.world.set_process(false)
	main.player.set_process(false)
	var env: Environment = main.stage.find_children("*", "WorldEnvironment", true, false)[0].environment
	env.fog_enabled = false
	var cam := Camera3D.new()
	main.stage.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 600.0
	cam.make_current()
	var shots: Array = W.districts.map(func(d): return [d["id"], d["rect"], 1.08])
	shots.append(["market", W.market, 1.5])
	for f in W.sports_fields: shots.append([f["id"], f, 1.25])
	for s in shots:
		var r: Dictionary = s[1]
		var c := Vector2(float(r["x"]), float(r["z"]))
		var half: float = Vector2(float(r["w"]), float(r["d"])).length() * 0.5
		for a in [-1.0, 0.0, 1.0]:
			for b in [-1.0, 0.0, 1.0]: main.world.load_around(c + Vector2(a, b) * half * 0.7)
		for mi in main.world.find_children("*", "GeometryInstance3D", true, false): mi.visibility_range_end = 0.0
		var ry: float = r["ry"]
		cam.size = maxf(float(r["d"]), float(r["w"]) * 9.0 / 16.0) * float(s[2])
		cam.global_transform = Transform3D(Basis(Vector3.UP, ry) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(c.x, W.get_height(c.x, c.y) + 300.0, c.y))
		for i in 8: await tree.process_frame
		main.stage.get_texture().get_image().save_png(dir.path_join(str(s[0]) + ".png"))
		print("district shot: ", s[0])
	tree.quit()

## --stadiumtest (بيشتغل --headless): الأرض مستوية، الجمل بيدخل من البوابتين، السور مقفول، والميدان فاضي من العوائق
static func stadium_test(main) -> void:
	var W = WorldData
	var fails := 0
	for f in W.sports_fields:
		var o := Vector2(float(f["x"]), float(f["z"]))
		var ry: float = f["ry"]
		var hw: float = float(f["w"]) * 0.5
		var hd: float = float(f["d"]) * 0.5
		for q in [Vector2.ZERO, Vector2(hw, hd), Vector2(-hw, -hd)]: main.world.load_around(o + q)
		var at := func(lx: float, lz: float) -> Vector3:
			var x := o.x + lx * cos(ry) + lz * sin(ry)
			var z := o.y - lx * sin(ry) + lz * cos(ry)
			return Vector3(x, W.get_height(x, z), z)
		var free := func(p: Vector3, r: float) -> bool: return Collision.collide(p, r).distance_to(p) < 0.01
		var lo := INF
		var hi := -INF
		for i in 23:
			for j in 31:
				var y: float = at.call(lerpf(-hw, hw, i / 22.0), lerpf(-hd, hd, j / 30.0)).y
				lo = minf(lo, y); hi = maxf(hi, y)
		var res := {"ground flat inside (%.3f m)" % (hi - lo): hi - lo < 0.03}
		var g1 := true
		var g2 := true
		var step := 0.0
		for m in range(-14, 15):
			g1 = g1 and free.call(at.call(StadiumBuilder.GATE_X, -hd + m), 1.1)
			g2 = g2 and free.call(at.call(hw + m, StadiumBuilder.GATE_Z), 1.1)
			step = maxf(step, absf(at.call(StadiumBuilder.GATE_X, -hd + m).y - at.call(StadiumBuilder.GATE_X, -hd + m - 1).y))
			step = maxf(step, absf(at.call(hw + m, StadiumBuilder.GATE_Z).y - at.call(hw + m - 1, StadiumBuilder.GATE_Z).y))
		res["camel fits through the main gate"] = g1
		res["camel fits through the east gate"] = g2
		res["no ground step at the gates (%.2f m/m)" % step] = step < 0.35
		var leaks := 0
		for i in int(hw * 2.0):
			var x := -hw + i + 0.5
			if absf(x - StadiumBuilder.GATE_X) > 3.2 and free.call(at.call(x, -hd), 0.4): leaks += 1
			if free.call(at.call(x, hd), 0.4): leaks += 1
		for i in int(hd * 2.0):
			var z := -hd + i + 0.5
			if absf(z - StadiumBuilder.GATE_Z) > 3.2 and free.call(at.call(hw, z), 0.4): leaks += 1
			if free.call(at.call(-hw, z), 0.4): leaks += 1
		res["wall closed (%d holes)" % leaks] = leaks == 0
		var hit := 0
		for i in range(-31, 32):
			for j in range(-48, 49):
				if not free.call(at.call(i, j), 0.4): hit += 1
		res["pitch free of obstacles (%d)" % hit] = hit == 0
		for r in res:
			print("%s  %s: %s" % ["PASS" if res[r] else "FAIL", f["id"], r])
			if not res[r]: fails += 1
	print("STADIUMTEST DONE  fails=%d" % fails)
	main.get_tree().quit(1 if fails else 0)
