extends Node
## صور لأماكن كتيرة في تشغيلة واحدة: --placeview --mobile --out=بداية_اسم --at="id:lx,lz,yaw,ساعة;..." (id مرفق أو village_N أو w:x,z للعالم). النقطة محلية (+z جهة الباب)، yaw 0 = بيبص جوه من الباب
func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void: print("PLACEVIEW TIMEOUT"); get_tree().quit(2))
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	var pl: Player = main.player
	WorldClock.frozen = false; main.set_process(false)
	SaveGame.new_game(); main.hud.start_game(); main.hud.guide.set_process(false)
	WorldClock.running = false
	if DebugShot.args.has("clean"): main.hud.visible = false
	var n := 0
	for s: String in str(DebugShot.args["at"]).split(";", false):
		var id := s.get_slice(":", 0)
		var q := s.get_slice(":", 1).split(",")
		var o := Vector2.ZERO; var ry := 0.0
		for f: Dictionary in WorldData.facilities: if f["id"] == id.get_slice(".", 0): o = Vector2(f["x"], f["z"]); ry = f["ry"]
		if id.begins_with("village_"): var v: Dictionary = WorldData.villages[int(id.get_slice("_", 1))]; o = Vector2(v["x"], v["z"])
		if id == "w": o = Vector2.ZERO
		if id.begins_with("camp_"): var v: Dictionary = WorldData.camps[int(id.get_slice("_", 1))]; o = Vector2(v["x"], v["z"])
		var l := Vector2(float(q[0]), float(q[1]))
		if id.contains("."): main.world.load_around(o); await get_tree().process_frame; l += FacilityLife.marks.get(id, Vector2.ZERO)      # hospital.line:0,8,…
		var p := o + Vector2(l.x * cos(ry) + l.y * sin(ry), -l.x * sin(ry) + l.y * cos(ry))
		WorldClock.set_t(24.0 * float(DebugShot.args.get("day", 1)) + float(q[3])); WorldClock.refresh()
		main.world.load_around(p); pl.place_at(p.x, p.y)
		main.traffic.clear(); main.walkers.clear()
		pl.heading = ry + float(q[2]) + PI; pl.yaw = ry + float(q[2]); pl.pitch = float(q[4]) if q.size() > 4 else 0.16
		People.tick(get_tree())
		for i in 45: main.walkers.tick(0.1); await get_tree().process_frame
		await RenderingServer.frame_post_draw
		n += 1
		print("%s  draws %d  tris %dk  ms %.1f" % [s, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, 1000.0 / maxf(Engine.get_frames_per_second(), 1.0)])
		if DebugShot.args.has("cost"):                       # تكلفة الناس الواقفين والقاعدين
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); main.traffic.set_process(false); main.walkers.set_process(false)
			var ns := get_tree().get_nodes_in_group(People.NODES).filter(func(m: Node3D) -> bool: return m.visible)
			var a: Array = []; var b: Array = []
			for i in 11:
				for m: Node3D in ns: m.visible = true
				a.append(await DebugShot._ms(25))
				for m: Node3D in ns: m.visible = false
				b.append(await DebugShot._ms(25))
			a.sort(); b.sort()
			print("COST draws people %.2f ms with, %.2f without, costs %.2f" % [a[5], b[5], a[5] - b[5]])
			for m: Node3D in ns: m.visible = true
		get_viewport().get_texture().get_image().save_png("%s%d.png" % [DebugShot.args["out"], n])
	get_tree().quit()
