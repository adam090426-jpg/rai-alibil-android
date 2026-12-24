extends Node
## يوم كامل بسرعة: بنقيس سطوع الصورة كل 6 دقايق لعب. ما في نطّة (تبديل الشمس والقمر)، والليل ما أسود.
##   godot --path game res://scripts/core/day_test.tscn -- --clock --mobile --tier=0 [--rainy]
var main: Node

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while main.player == null or not main.warmed: await get_tree().process_frame
	main.hud.start_game(); main.hud.root.visible = false
	main.world.load_around(Vector2(420, -1250)); main.player.place_at(420.0, -1250.0)      # خلا، عشان ما يمر حيوان قدام الكاميرا
	main.herd.visible = false; main.player.moto.visible = false
	for k in 60: await get_tree().process_frame
	WorldClock.frozen = true                       # بنحرّك الوقت بإيدنا
	if DebugShot.args.has("hitch"): await _hitch(); return
	var fails := 0
	var rainy := DebugShot.args.has("rainy")
	if rainy: DebugShot.args["rain"] = "1"
	var last := -1.0; var worst := 0.0; var worst_h := 0.0; var night := 999.0; var noon := 0.0; var line := ""
	for i in 241:
		var h := i * 0.1
		DebugShot.args["time"] = str(h); DebugShot.args["month"] = "7.5" if rainy else "10.5"
		WorldClock.refresh(); main.day_sky.apply()
		for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		if DebugShot.args.has("out") and i % 10 in [0, 8, 9]: img.save_png("%s/d%03d.png" % [DebugShot.args["out"], i])
		# الأرض بس (تحت)، من غير النار
		img = img.get_region(Rect2i(0, int(img.get_height() * 0.72), img.get_width(), int(img.get_height() * 0.26)))
		var b := 0.0; var n := 0
		for y in range(0, img.get_height(), 3):
			for x in range(0, img.get_width(), 5): b += img.get_pixel(x, y).get_luminance(); n += 1
		b *= 255.0 / n
		if last >= 0.0 and absf(b - last) > worst: worst = absf(b - last); worst_h = h
		last = b; night = minf(night, b); noon = maxf(noon, b)
		if i % 10 == 0: line += "%d:%d  " % [int(h), int(b)]
	print(line)
	for c: Array in [["no sudden jump in brightness", worst < (10.0 if rainy else 7.0), "%.1f/255 at %.1f h" % [worst, worst_h]], ["night is readable", night > (20.0 if rainy else 28.0), "%.0f/255" % night], ["night is clearly night", night < noon * 0.55, "%.0f of %.0f" % [night, noon]]]:
		if not c[1]: fails += 1
		print("%s  %s   %s" % ["PASS" if c[1] else "FAIL", c[0], c[2]])
	print("DAYTEST DONE  fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

## --hitch: أول مغرب وأول مطر وأول غبار، هل بيعملوا وقفة؟ (شادر بيتجهّز أول ما يظهر)
func _hitch() -> void:
	main.herd.visible = true; main.player.moto.visible = true
	main.world.load_around(Vector2(249, -872)); main.player.place_at(249.0, -872.0)
	var fails := 0
	for c: Array in [["day", 12.0, 0, 0], ["dusk", 18.3, 0, 0], ["night", 20.5, 0, 0], ["rain", 14.0, 1, 0], ["night rain", 22.0, 1, 0], ["dust", 14.0, 0, 1], ["dawn", 5.8, 0, 0]]:
		for k in 40: await get_tree().process_frame
		DebugShot.args["time"] = str(c[1]); DebugShot.args["month"] = "7.5"; DebugShot.args["rain"] = str(c[2]); DebugShot.args["dust"] = str(c[3])
		WorldClock.refresh()
		var t := Time.get_ticks_usec(); var worst := 0.0; var second := 0.0
		for k in 60:
			await get_tree().process_frame
			var n := Time.get_ticks_usec(); var ms := (n - t) / 1000.0; t = n
			if ms > worst: second = worst; worst = ms
			elif ms > second: second = ms
		var ok: bool = c[0] == "day" or worst < (60.0 if Quality.tier == 0 else 260.0)      # المتوسطة: ظل وتجهيز أول مرة
		if not ok: fails += 1
		print("%s  first %s: worst frame %.0f ms, next %.0f ms" % ["PASS" if ok else "FAIL", c[0], worst, second])
	print("HITCHTEST DONE  fails=%d" % fails)
	get_tree().quit(1 if fails else 0)
