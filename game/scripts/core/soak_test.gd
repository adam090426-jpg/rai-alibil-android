extends Node
## لعب طويل: اللاعب بيلف نفس الدورة في المدينة والخلا كم مرة، ونقيس الرام والعناصر في نفس النقطة كل لفة.
##   godot --path game --resolution 1280x720 res://scripts/core/soak_test.tscn -- --mobile --tier=0 [--laps=4] [--speed=60]
## لو الرام بتزيد لفة بعد لفة = تسريب. وبيطبع أبطأ الفريمات (رجّات تحميل البلاطات).

const LOOP := [Vector2(-916, 1500), Vector2(-1212, 2320), Vector2(300, 2150), Vector2(-250, 700), Vector2(244, -820), Vector2(-1100, -500), Vector2(-1900, 300)]

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	main.hud.start_game()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if DebugShot.args.has("slow"): Engine.max_fps = 30
	var a: Dictionary = DebugShot.args
	var laps := int(a.get("laps", "4"))
	var speed := float(a.get("speed", "60"))
	var pl: Node = main.player
	var legs := mini(int(a.get("legs", "99")), LOOP.size())      # --laps=0 --legs=2 --speed=25: دخول مناطق جديدة بس
	var base := 0.0
	var last := 0.0
	pl.place_at(LOOP[0].x, LOOP[0].y)
	main.world.load_around(LOOP[0])            # البداية جاهزة، عشان نقيس السواقة بس
	await get_tree().process_frame
	for lap in laps + 1:                       # اللفة 0 للتسخين (كل بلاطة بتسجّل عوائقها أول مرة)
		var times := PackedFloat32Array()
		var t := Time.get_ticks_usec()
		WorldData.sync_log = a.has("stacks")
		var sy := WorldData.sync_tiles
		var sus := WorldData.sync_us
		var bare := INF                    # أقرب بلاطة بيوتها لسه ما اتبنت
		var late := 0.0; var all := 0.0    # كم متر مشينا وفي بيوت ناقصة جوه المدى البيترسم
		var gap := INF                     # أقرب بلاطة لسه ما اتبنت (لازم تفضل أبعد من الغبار)
		for i in legs:
			var p: Vector2 = LOOP[i]
			var q: Vector2 = LOOP[(i + 1) % LOOP.size()]
			var d := 0.0
			while d < p.distance_to(q):
				await get_tree().process_frame
				var n := Time.get_ticks_usec()
				var dt := (n - t) / 1e6
				t = n
				times.append(dt * 1000.0)
				if a.has("stacks") and dt > 0.04: print("SLOW %.0f ms at leg %d, %.0f m, %s" % [dt * 1000.0, i, d, main.world.phase])
				d += speed * minf(dt, 0.1)
				if times.size() % 15 == 0 and (i > 0 or d > 300.0):      # أول 300 م بداية بسرعة كاملة من الوقفة، ما بتحصل في اللعب
					all += 1.0
					for k: Vector2i in main.world._wanted(main.world.focus_xz, Quality.town_far() + 30.0):
						if not main.world.live.has(k) or not main.world.live[k].get_meta("done", true): bare = minf(bare, main.world._tile_dist(k, main.world.focus_xz)); late += 1.0; break
					for k: Vector2i in main.world._wanted(main.world.focus_xz, Quality.fog_end()):
						if not main.world.live.has(k): gap = minf(gap, main.world._tile_dist(k, main.world.focus_xz)); break
				var at := p.lerp(q, minf(d / p.distance_to(q), 1.0))
				pl.pos = Vector3(at.x, WorldData.get_height(at.x, at.y), at.y)
				pl.yaw = atan2(p.x - q.x, p.y - q.y)
		print("SOAK lap %d: closest ground not built yet: %s (fog ends at %.0f m)" % [lap, "none" if gap == INF else "%.0f m" % gap, Quality.fog_end()])
		print("SOAK lap %d: houses missing in sight %.0f%% of the way, nearest %s" % [lap, 100.0 * late / maxf(all, 1.0), "none" if bare == INF else "%.0f m" % bare])
		while main.world.building: await get_tree().process_frame
		for i in 30: await get_tree().process_frame
		times.sort()
		last = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
		if lap == 1: base = last
		print("SOAK lap %d: %d ground tiles computed inside one frame (%.0f ms in total), frames over 50 ms: %d" % [lap, WorldData.sync_tiles - sy, (WorldData.sync_us - sus) / 1000.0, times.size() - times.bsearch(50.0)])
		print("SOAK lap %d: median %.1f ms, slowest 1%% %.1f ms, worst %.1f ms | memory %.1f MB, video %.0f MB, nodes %d, objects %d" % [lap, times[times.size() / 2],
			times[int(times.size() * 0.99)], times[times.size() - 1], last, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT)])
	var ok := laps == 0 or last - base < 3.0
	print("SOAK DONE  fails=%d  (memory grew %.1f MB since lap 1)" % [0 if ok else 1, last - base])
	get_tree().quit(0 if ok else 1)
