extends Node
## صور الفصول كلها في تشغيلة واحدة (التحميل مرة واحدة):
##   godot --path game --resolution 1280x720 res://scripts/world/season_shots.tscn -- --mobile --tier=0 --out=folder [--only=khor]
## كل صورة: مكان × (ساعة، شهر، مطر، غبار)

const SPOTS := {
	"camp": [249, -872, 0.5, 0.2, 7], "khor": [205, -925, 0.8, 0.25, 8], "hafir": [176, -850, 1.3, 0.3, 9],
	"market": [-916, 1500, 0.5, 0.2, 7], "road": [-1990, -1249, 0.5, 0.25, 7], "town": [300, 2150, 0.5, 0.3, 8], "wild": [420, -1250, 2.2, 0.15, 8],
}
const TIMES := {
	"k9m1": [9, 1.0, 0, 0], "k12m1": [12, 1.0, 0, 0], "k15m1": [15.4, 1.0, 0, 0], "k9m4": [9, 4.0, 0, 0], "k12m4": [12, 4.0, 0, 0], "k15m4": [15.4, 4.0, 0, 0],
	"k9m7": [9, 7.5, 0, 0], "k12m7": [12, 7.5, 0, 0], "k15m7": [15.4, 7.5, 0, 0],
	"frozen": [15.4, 10.5, 0, 0], "kharif": [9, 7.5, 0, 0], "rain": [14, 7.5, 1, 0], "shita": [9, 1.0, 0, 0], "sayf": [9, 3.7, 0, 0],
	"dust": [14, 4.4, 0, 1], "nightrain": [22, 7.5, 1, 0],
}

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	main.hud.start_game()
	main.hud.root.visible = false
	if DebugShot.args.has("check"): await _check(main); return
	var only := str(DebugShot.args.get("only", "")).split(",", false)
	var when := str(DebugShot.args.get("when", "")).split(",", false)
	for s: String in SPOTS:
		if not only.is_empty() and not s in only: continue
		var q: Array = SPOTS[s]
		main.world.load_around(Vector2(q[0], q[1]))
		main.player.place_at(float(q[0]), float(q[1]))
		for k: String in TIMES:
			if not when.is_empty() and not k in when: continue
			var t: Array = TIMES[k]
			DebugShot.args["time"] = str(t[0]); DebugShot.args["month"] = str(t[1]); DebugShot.args["rain"] = str(t[2]); DebugShot.args["dust"] = str(t[3])
			WorldClock.refresh()
			main.player.yaw = float(q[2]); main.player.pitch = float(q[3]); main.player.dist = float(q[4])
			for i in 45: await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			img.resize(960, 540, Image.INTERPOLATE_BILINEAR)
			img.save_png("%s/%s_%s.png" % [DebugShot.args.get("out", "user://"), s, k])
	print("SEASON SHOTS DONE")
	get_tree().quit()

## --check : بيعدّي على السنة كلها ساعة ساعة، ويتأكد إن المطر والصوت والموية ماشين مع WorldClock (بينفع مع --headless)
func _check(main: Node) -> void:
	var w: Weather = main.weather
	var bad := 0
	var wet_hours := 0
	var dust_hours := 0
	var low := 9.0
	var dry := 0
	WorldClock.frozen = false
	for h in WorldClock.YEAR_DAYS * 24:
		WorldClock.set_t(24.0 + h)
		WorldClock.running = true
		w._slow(); w._process(0.05)
		if w.rain_mi.visible != (WorldClock.rain > 0.01) or w.dust_mi.visible != (WorldClock.dust > 0.01): bad += 1
		wet_hours += int(w.rain_mi.visible); dust_hours += int(w.dust_mi.visible)
		var ponds: Array[MeshInstance3D] = main.world.ponds
		if not ponds[0].visible: bad += 1                         # حفير الأهل ما بينشف
		low = minf(low, WorldBuilder.pond_depth(WorldClock.water, true) * -1.0)
		dry += int(not ponds[1].visible)
	# عاصفة كاملة: برق ورعد وصوت، وبعدها سكوت
	var storm := 0.0
	for h in WorldClock.YEAR_DAYS * 24:
		WorldClock.set_t(24.0 + h)
		if WorldClock.rain > 0.9: storm = WorldClock.t; break
	WorldClock.set_t(storm); w._next = 0.1
	var peak := 0.0
	for i in 80:
		WorldClock.running = true
		w._process(0.05); peak = maxf(peak, w._flash)
	var rain_on: bool = w._snd.has("rain") and w._snd["rain"].volume_db > -20.0
	WorldClock.running = false
	for i in 80: w._process(0.05)
	var quiet: bool = not w._snd["rain"].playing
	if storm == 0.0 or peak < 0.5 or not rain_on or not quiet: bad += 1
	print("SEASON CHECK %s  rain %d h, dust %d h, small hafirs dry %d h, home water lowest %.2f m, flash %.2f, sound %s, quiet %s" % ["PASS" if bad == 0 else "FAIL %d" % bad, wet_hours, dust_hours, dry, low, peak, rain_on, quiet])
	get_tree().quit(1 if bad else 0)
