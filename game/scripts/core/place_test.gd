extends Node
## فحص أصوات السوق والقرى: godot --headless --path game res://scripts/core/place_test.tscn -- --placetest
const DT := 1.0 / 30.0
var _fails := 0
var main: Node
var s: PlaceSounds

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func at(p: Vector2) -> void: main.player.pos = Vector3(p.x, 0, p.y)
func sim(sec: float) -> void: for i in int(sec / DT): s._process(DT)
func db(n: String) -> float: return s._loops[n].volume_db if s._loops[n].playing else -80.0
func hour(h: float) -> void: WorldClock.set_t(24.0 + h)
## نقطة برّه السوق على بعد d من طرفو
func out(r: Dictionary, d: float) -> Vector2:
	var a := float(r["ry"])
	return Vector2(r["x"], r["z"]) + Vector2(sin(a), cos(a)) * (float(r["d"]) * 0.5 + d)

## نقطة غرب السوق بُعدها d من طرفو كلو (القديم والمسقوف والمربوعات). الشرق فيهو المواقف وناسها
func clear_of_market(m: Dictionary, d: float) -> Vector2:
	var k := d
	while s._off(out(m, -k), s._markets) < d: k += 2.0
	return out(m, -k)

## فيديو بالصوت: godot --path game --write-movie x.avi --fixed-fps 24 res://scripts/core/place_test.tscn -- --placetest --film
func film(m: Dictionary, mid: Vector2) -> void:
	hour(10.0)
	var a := out(m, 150.0)
	main.world.load_around(mid)
	main.player.human.visible = false; main.hud.visible = false
	main.walkers.set_process(true)
	for i in 200: at(mid); await get_tree().process_frame           # الناس يطلعو
	print("FILM START ", Engine.get_process_frames())
	s.set_process(true)
	for i in 24 * 26:
		var k := smoothstep(0.0, 1.0, minf(i / (24.0 * 19.0), 1.0))
		var q := a.lerp(mid, k)
		at(q)
		var look := (mid - a).normalized().rotated(0.1 * maxf(0.0, i / 24.0 - 19.0))
		var c: Camera3D = main.player.cam
		c.position = Vector3(q.x, WorldData.get_height(q.x, q.y) + lerpf(17.0, 7.5, k), q.y)
		c.look_at(Vector3(q.x + look.x * 24.0, WorldData.get_height(mid.x, mid.y) + 1.0, q.y + look.y * 24.0)); c.fov = 62.0
		await get_tree().process_frame
	get_tree().quit()

func _ready() -> void:
	if DebugShot.args.is_empty(): DebugShot.args["placetest"] = "1"
	get_tree().create_timer(400.0 if DebugShot.args.has("film") else 80.0).timeout.connect(func() -> void: print("PLACETEST TIMEOUT"); get_tree().quit(2))
	SaveGame.path = "user://place_test.json"
	for n in range(1, SaveGame.SLOTS + 1): SaveGame.erase(n)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	s = main.places
	SaveGame.new_game(); main.hud.start_game()
	for n: Node in [main, main.player, main.life, main.folk, main.walkers, s]: n.set_process(false)
	WorldClock.set_process(false); WorldClock.frozen = false; WorldClock.running = true; WorldClock.rain = 0.0
	var m: Dictionary = WorldData.market
	var mid := Vector2(m["x"], m["z"])

	if DebugShot.args.has("film"): await film(m, mid); return
	hour(10.0); at(out(m, 900.0)); sim(4.0)
	ok("far from the market it is silent", db("market_talk") < -70.0 and db("market_crowd") < -70.0)
	var was := -80.0
	var up := true
	var log_ := []
	for d: float in [150.0, 100.0, 50.0, 20.0, 0.0]:
		at(clear_of_market(m, d)); sim(3.0)              # سوق الصاغة لاصق من الشرق: نقرّب من جهة ما فيها سوق تاني
		up = up and db("market_crowd") > was; was = db("market_crowd"); log_.append("%d m: %.0f" % [d, was])
	ok("the crowd grows as you come closer", up, "  ".join(log_))
	at(clear_of_market(m, 100.0)); sim(4.0); ok("words are only heard near", db("market_talk") < -70.0 and db("market_crowd") > -40.0, "talk %.0f crowd %.0f, %.0f m from the market, %.0f m from a station" % [db("market_talk"), db("market_crowd"), s._off(clear_of_market(m, 100.0), s._markets), s._off(clear_of_market(m, 100.0), s._yards)])
	at(mid); sim(4.0)
	ok("in the middle both layers are full", db("market_talk") > -12.0 and db("market_crowd") > -14.0, "talk %.1f crowd %.1f" % [db("market_talk"), db("market_crowd")])
	var morning := db("market_crowd")
	hour(13.4); sim(4.0); ok("noon rest is quieter", db("market_crowd") < morning - 2.0, "%.1f" % db("market_crowd"))
	hour(10.0); WorldClock.rain = 0.9; sim(4.0); ok("rain empties the market", db("market_crowd") < morning - 6.0, "%.1f" % db("market_crowd")); WorldClock.rain = 0.0
	hour(2.0); sim(5.0); ok("silent at night", db("market_talk") < -70.0 and db("market_crowd") < -70.0)
	hour(10.0); sim(4.0)
	WorldClock.running = false; main.hud.talk_panel.visible = true; sim(3.0)
	ok("talking lowers the market, does not cut it", db("market_crowd") > -40.0 and db("market_crowd") < morning - 6.0, "%.1f" % db("market_crowd"))
	main.hud.talk_panel.visible = false; main.hud.map_mode = 1; sim(4.0); ok("map and menus are silent", db("market_crowd") < -70.0)
	main.hud.map_mode = 0; WorldClock.running = true; sim(4.0); ok("comes back after the map", absf(db("market_crowd") - morning) < 1.0)

	var tk: Array = WorldData.facilities.filter(func(f: Dictionary) -> bool: return f["kind"] == "market")
	at(Vector2(tk[0]["x"], tk[0]["z"])); sim(4.0); ok("the second market has its own crowd", db("market_crowd") > -18.0, str(tk[0]["name"]))
	var lv: Dictionary = WorldData.facilities.filter(func(f: Dictionary) -> bool: return f["kind"] == "livestock")[0]
	at(Vector2(lv["x"], lv["z"])); sim(4.0); ok("the livestock market is softer", db("market_crowd") > -26.0 and db("market_crowd") < morning - 3.0 and db("market_talk") < -70.0, "%.1f" % db("market_crowd"))
	s.bray.stop(); s.bray_t = 0.1; sim(0.5); ok("a donkey brays there", s.bray.playing and s.bray_t > 20.0, "%.1f dB" % s.bray.volume_db)
	s.bray.stop(); hour(23.0); s.bray_t = 0.1; sim(0.5); ok("donkeys sleep at night", not s.bray.playing)
	hour(10.0); at(out(m, 1500.0)); sim(0.5); s.bray_t = 0.1; sim(1.0); ok("no donkey in the empty land", not s.bray.playing)
	var v: Dictionary = WorldData.villages[5]
	at(Vector2(v["x"], v["z"])); sim(4.0); ok("villages have their own murmur", db("village") > -16.0 and db("market_crowd") < -70.0, "%s %.1f" % [v["name"], db("village")])

	# نداء البايعين
	main.world.load_around(mid); at(mid); hour(10.0)
	ok("open shops are found in the market", s.seller(mid) < 36.0, "%.0f m" % s.seller(mid))
	var had: Array[AudioStream] = s.calls.duplicate()
	s.calls.clear(); s.call_t = 0.0; sim(2.0); ok("no recordings: no calls, no error", not s.call_out.playing)
	s.calls = [s.brays[0], s.brays[1]] as Array[AudioStream]
	s.call_t = 0.0; sim(1.0); ok("a seller calls when recordings exist", s.call_out.playing and s.call_t > 5.0, "%.1f dB" % s.call_out.volume_db)
	s.call_out.stop(); hour(2.0); sim(4.0); s.call_t = 0.0; sim(1.0); ok("no calls at night", not s.call_out.playing)
	s.calls = had; hour(10.0)

	var bytes := 0
	for a: AudioStreamPlayer in s._loops.values(): bytes += (a.stream as AudioStreamWAV).data.size()
	for a: AudioStreamWAV in s.brays: bytes += a.data.size()
	ok("the sounds stay small", bytes < 2200000, "%.2f MB" % (bytes / 1048576.0))
	sim(2.0)
	var t := Time.get_ticks_usec()
	for i in 3000: s._process(DT)
	var us := (Time.get_ticks_usec() - t) / 3000.0
	ok("light on the processor", us < 120.0, "%.0f us a frame" % us)
	print("PLACETEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
