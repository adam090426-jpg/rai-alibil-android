extends Node
## الكاميرا ما بتدخل في الحيطان والبيوت:  godot --headless --path game res://scripts/core/cam_test.tscn -- --camtest --mobile --tier=0
## في كل مكان: أماكن واقف فيها الراعي × 12 اتجاه × 3 ميلات، ماشي وراكب. بيتأكد إن الكاميرا برّه كل عائق وإن yaw/pitch ما اتغيّروا

const SPOTS := {"market": Vector2(-916, 1560), "district": Vector2(-1397, -41)}

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	main.hud.start_game()
	var pl: Player = main.player
	pl.set_process(false)
	var spots := SPOTS.duplicate()
	for f: Dictionary in WorldData.facilities:
		if spots.size() < 7: spots[str(f["name"])] = Vector2(f["x"], f["z"])
	var R := RandomNumberGenerator.new()
	R.seed = 5
	var fails := 0
	for name: String in spots:
		var c: Vector2 = spots[name]
		main.world.load_around(c)
		var n := 0; var bad := 0; var old := 0; var short := 0; var us := 0; var where := ""
		var tries := 0
		while n < 90 * 36 and tries < 4000:
			tries += 1
			var q := c + Vector2(R.randf_range(-70, 70), R.randf_range(-70, 70))
			var p := Collision.collide(Vector3(q.x, 0, q.y), 0.4)            # كتير منها لازق في حيطة، وده المطلوب
			if Collision.collide(p, 0.39).distance_to(p) > 0.001 or _inside(p + Vector3(0, WorldData.get_height(p.x, p.z) + 1.6, 0)): continue
			p.y = WorldData.get_height(p.x, p.z)
			pl.ride_k = 1.0 if tries % 3 == 0 else 0.0
			if pl.ride_k > 0.5 and Collision.collide(p, 1.09).distance_to(p) > 0.001: continue
			# راكب وراسو جوه سقف برندة واطية: ده من الركوب، ما من الكاميرا
			if pl.ride_k > 0.5 and _inside(p + Vector3(0, 3.0, 0)): continue
			for i in 12: for pitch: float in [0.05, 0.24, 0.7]:
				pl.yaw = i * TAU / 12.0; pl.pitch = pitch
				var y0 := pl.yaw
				var t := Time.get_ticks_usec()
				pl._camera(10.0, p)
				us += Time.get_ticks_usec() - t
				n += 1
				if pl.yaw != y0 or pl.pitch != pitch or not pl.cam.position.is_finite(): bad += 1; where = "angle changed"
				if _inside(pl._cam_far):
					old += 1
					if DebugShot.args.has("spots") and pitch == 0.24 and old % 9 == 0: print("SPOT %s %.2f,%.2f %.2f ride %.0f k %.2f" % [name, p.x, p.z, pl.yaw, pl.ride_k, pl._cam_k])
				if _inside(pl.cam.position):
					bad += 1
					if DebugShot.args.has("why"): _why(pl, p)
					where = "%.1f, %.1f yaw %.2f pitch %.2f ride %.0f" % [p.x, p.z, pl.yaw, pitch, pl.ride_k]
				if pl._cam_k < 0.35: short += 1
		if bad > 0 or n < 1000: fails += 1
		print("%s  %s: %d views, camera inside a wall or roof %d (before the fix %d), pulled very close %d, %.0f us each%s" % ["PASS" if bad == 0 and n >= 1000 else "FAIL", name, n, bad, old, short, float(us) / maxi(n, 1), "  " + where if bad else ""])
	print("CAMTEST DONE  fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

func _why(pl: Player, p: Vector3) -> void:
	var h := p + Vector3(0, lerpf(1.6, 3.0, pl.ride_k), 0)
	print("  head ", h, " far ", pl._cam_far, " cam ", pl.cam.position, " k ", pl._cam_k)
	for col: Collision.Col in Collision.grid.get(Vector2i(int(floor(pl.cam.position.x / Collision.CG)), int(floor(pl.cam.position.z / Collision.CG))), []):
		if col.top <= 0.0: continue
		var o := []
		for q: Vector3 in [h, pl.cam.position]:
			var dx := q.x - col.x
			var dz := q.z - col.z
			o.append(Vector3(dx * col.c - dz * col.s, q.y - WorldData.get_height(col.x, col.z), dx * col.s + dz * col.c))
		print("    size %.2f %.2f  y %.2f..%.2f roof %s  head %s cam %s" % [col.hx, col.hz, col.lo, col.top, col.roof, o[0], o[1]])

func _inside(p: Vector3) -> bool:
	for col: Collision.Col in Collision.grid.get(Vector2i(int(floor(p.x / Collision.CG)), int(floor(p.z / Collision.CG))), []):
		if col.top <= 0.0: continue
		var dx := p.x - col.x
		var dz := p.z - col.z
		var y := p.y - WorldData.get_height(col.x, col.z)
		if absf(dx * col.c - dz * col.s) < col.hx and absf(dx * col.s + dz * col.c) < col.hz and y > col.lo and y < col.top: return true
	return false
