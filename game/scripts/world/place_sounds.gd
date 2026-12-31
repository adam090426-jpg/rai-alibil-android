class_name PlaceSounds
extends Node
## أصوات الأماكن: ونسة السوق وزحمتو، القرى، حمير سوق المواشي، ونداء البايعين.
## والجناين: قماري وحفيف ورق.
## والخلا: صراصير بالليل، طيور الصباح والعصر، ونسيم (tools/build_nature_sounds.js).
## بتقوى كل ما تقرّب، وبتمشي مع الزحمة (Walkers.busy) والمطر. بالليل والقوائم: سكوت.
## التسجيلات CC0 من Freesound (docs/CREDITS.md)، الملفات من tools/build_market_sounds.js
## نداء البايعين: assets/sounds/vendors/call_1..6.wav من صوت صاحب اللعبة (docs/VENDOR_VOICES_AR.md). من غيرها ما في نداء.

const DIR := "res://assets/sounds/"
const TICK := 0.2
const FADE := 26.0                    # ديسيبل في الثانية
const TALK_R := 55.0                  # بعد كم متر من طرف السوق الكلام ما بيتسمع
const CROWD_R := 170.0
const VILLAGE_R := 90.0
const BRAY_R := 190.0
const CALL_R := 42.0
const DB := {"market_talk": -5.0, "market_crowd": -8.0, "village": -5.0, "crickets": -17.0, "birds": -15.0, "wind": -22.0, "doves": -12.0, "leaves": -19.0}

var main: Node
var want := {"market_talk": 0.0, "market_crowd": 0.0, "village": 0.0, "crickets": 0.0, "birds": 0.0, "wind": 0.0, "doves": 0.0, "leaves": 0.0}
var calls: Array[AudioStream] = []
var brays: Array[AudioStream] = []
var bray := AudioStreamPlayer.new()
var call_out := AudioStreamPlayer.new()
var bray_t := 12.0
var call_t := 4.0
var _loops := {}
var _markets: Array[Dictionary] = []
var _yards: Array[Dictionary] = []      # المواقف: نفس همهمة السوق، بس أخف وما بتوصل بعيد
var _cattle: Array[Dictionary] = []
var _t := 0.0
var _last_call := -1
var _far_bray := INF                 # بُعد أقرب حمار

func setup(m: Node) -> void:
	main = m
	if not WorldData.market.is_empty(): _markets.append(WorldData.market)
	for p: Dictionary in WorldData.market_parts: _markets.append(p)
	for y: Dictionary in WorldData.stations: _yards.append(y)
	for f: Dictionary in WorldData.facilities:
		if f["kind"] == "market": _markets.append(f)
		elif f["kind"] == "livestock": _cattle.append(f)
	for n: String in want:
		var s: AudioStreamWAV = load(DIR + n + ".wav")
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
		var a := AudioStreamPlayer.new()
		a.stream = s; a.volume_db = -60.0; a.bus = Sounds.bus(Sounds.PLACES)
		add_child(a)
		_loops[n] = a
	for i in range(1, 4): brays.append(load(DIR + "donkey_%d.wav" % i))
	for i in range(1, 7):
		var p := DIR + "vendors/call_%d.wav" % i
		if ResourceLoader.exists(p): calls.append(load(p))
	add_child(bray); add_child(call_out)
	bray.bus = Sounds.bus(Sounds.PLACES); call_out.bus = bray.bus

## 1 جوه المكان، وبتنزل لحدي صفر على بعد r من طرفو
static func near(d: float, r: float) -> float:
	var k := clampf(1.0 - maxf(d, 0.0) / r, 0.0, 1.0)
	return k * k

## 0..1: السوق مليان قدر شنو في الساعة دي
static func trade(h: float, rain: float) -> float:
	return clampf(Walkers.busy(h, rain) * Walkers.pull("shop", h) / 5.0, 0.0, 1.0)

func _off(p: Vector2, l: Array[Dictionary]) -> float:
	var best := INF
	for r in l: best = minf(best, WorldData.rect_sd(p.x, p.y, r))
	return best

func listen(p: Vector2) -> void:
	var h: float = WorldClock.hour
	var full := trade(h, WorldClock.rain)
	var d := _off(p, _markets)
	var c := _off(p, _cattle)
	var y := _off(p, _yards)
	want["market_talk"] = maxf(near(d, TALK_R), near(y, TALK_R * 0.6) * 0.6) * full
	want["market_crowd"] = maxf(maxf(near(d, CROWD_R), near(c, CROWD_R * 0.6) * 0.5), near(y, CROWD_R * 0.25) * 0.4) * full
	var v := INF
	for g: Dictionary in WorldData.villages: v = minf(v, p.distance_to(Vector2(g["x"], g["z"])) - float(g["r"]))
	want["village"] = near(v, VILLAGE_R) * Walkers.busy(h, WorldClock.rain)
	_far_bray = minf(c, v + 40.0)
	# الخلا: كم إنت بعيد من البيوت
	var wild := 1.0 if not WorldData.in_town(p.x, p.y, 40.0) else (0.55 if not WorldData.in_town(p.x, p.y, 0.0) else 0.3)
	wild = minf(wild, 1.0 - 0.7 * maxf(want["market_talk"], want["village"]))
	nature(h, wild)
	_shade(h, orchard(p))

## جوه الجنينة: قماري وعصافير وحفيف ورق، والسوق والهوا يخفتو (tools/build_orchard_sounds.js)
const ORCHARD_R := 45.0
func _shade(h: float, k: float) -> void:
	var dry := 1.0 - smoothstep(0.1, 0.4, WorldClock.rain)
	var day := smoothstep(5.2, 6.2, h) * (1.0 - smoothstep(17.6, 18.8, h))
	want["doves"] = k * day * dry * lerpf(1.0, 0.45, smoothstep(10.5, 12.0, h) * (1.0 - smoothstep(14.5, 15.8, h)))      # الضهر الطير مقيّل
	want["leaves"] = k * (1.0 - smoothstep(0.1, 0.5, WorldClock.dust)) * dry
	if k <= 0.0: return
	for n: String in ["market_talk", "market_crowd"]: want[n] *= 1.0 - 0.65 * k
	want["birds"] *= 1.0 - 0.4 * k
	want["wind"] *= 1.0 - 0.7 * k

## 1 جوه الجنينة بين الشجر، وبتنزل لصفر على بُعد ORCHARD_R من طرفها
static func orchard(p: Vector2) -> float:
	var best := 0.0
	for e: Dictionary in WorldData.planted:
		if not (e["bb"] as Rect2).grow(ORCHARD_R).has_point(p): continue
		if WorldData.orchard_at(p.x, p.y) != null: return 1.0
		var poly: PackedVector2Array = e["poly"]
		var d := INF
		for i in poly.size(): d = minf(d, WorldData.seg_dist(p, poly[i], poly[(i + 1) % poly.size()]))
		best = maxf(best, near(d, ORCHARD_R))
	return best

## h الساعة، wild من 0.3 (نص البلد) لـ 1 (خلا)
func nature(h: float, wild: float) -> void:
	var dry := 1.0 - smoothstep(0.1, 0.4, WorldClock.rain)
	var night := maxf(smoothstep(18.4, 20.0, h), 1.0 - smoothstep(4.6, 5.8, h))
	var season: float = [1.0, 0.5, 0.65][WorldClock.season]                # الخريف صراصيرو كتيرة
	want["crickets"] = night * wild * season * dry
	var dawn := smoothstep(5.2, 6.0, h) * (1.0 - smoothstep(8.5, 11.0, h))
	var late := smoothstep(15.5, 16.8, h) * (1.0 - smoothstep(18.0, 18.8, h))
	var day := smoothstep(5.6, 6.6, h) * (1.0 - smoothstep(17.8, 18.6, h))
	want["birds"] = maxf(maxf(dawn, late * 0.7), day * 0.25) * lerpf(0.45, 1.0, wild) * dry
	want["wind"] = wild * wild * lerpf(0.45, 1.0, day) * (1.0 - smoothstep(0.1, 0.5, WorldClock.dust)) * dry      # الهبوب والمطرة ليهم صوتهم

func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = TICK
		listen(Vector2(main.player.pos.x, main.player.pos.z))
	var k := hush()
	for n: String in _loops: _fade(_loops[n], want[n] * k, DB[n], dt)
	if k < 1.0: return
	_bray(dt)
	_call(dt)

## الدكان والكلام: السوق بيوطى بس. القوائم والخريطة: سكوت
func hush() -> float:
	if WorldClock.running: return 1.0
	var hud: Hud = main.hud
	return 0.3 if hud.started and hud.map_mode == 0 and (hud.life_panel.visible or hud.phone.visible or hud.talk_panel.visible) else 0.0

func _fade(a: AudioStreamPlayer, k: float, db: float, dt: float) -> void:
	if k < 0.004 and not a.playing: return
	a.volume_db = move_toward(a.volume_db, maxf(db + linear_to_db(maxf(k, 0.0001)), -60.0), dt * FADE)
	if a.playing and a.volume_db <= -59.0: a.stop()
	elif not a.playing:
		a.volume_db = -45.0
		a.play(randf() * a.stream.get_length())         # كل مرة من حتة مختلفة

func _bray(dt: float) -> void:
	if _far_bray > BRAY_R: return
	bray_t -= dt
	if bray_t > 0.0: return
	bray_t = randf_range(28.0, 75.0)
	if WorldClock.hour < 5.0 or WorldClock.hour > 21.0 or WorldClock.rain > 0.4: return
	bray.stream = brays[randi() % brays.size()]
	bray.pitch_scale = randf_range(0.93, 1.05)
	bray.volume_db = -8.0 + linear_to_db(maxf(near(_far_bray, BRAY_R), 0.05))
	bray.play()

func _call(dt: float) -> void:
	if calls.is_empty() or want["market_talk"] < 0.05: return
	call_t -= dt
	if call_t > 0.0 or call_out.playing: return
	var s := seller(Vector2(main.player.pos.x, main.player.pos.z))
	call_t = randf_range(7.0, 16.0) if s != INF else 3.0
	if s == INF: return
	var i := randi() % calls.size()
	if i == _last_call: i = (i + 1) % calls.size()
	_last_call = i
	call_out.stream = calls[i]
	call_out.pitch_scale = randf_range(0.92, 1.08)          # نفس الصوت ما يبان زول واحد
	call_out.volume_db = -7.0 + linear_to_db(near(s - 4.0, CALL_R))
	call_out.play()

## بُعد دكان فاتح في السوق حوالين اللاعب (واحد بالصدفة)، أو INF
func seller(p: Vector2) -> float:
	var found: Array[float] = []
	var o := Vector2i((p / Walkers.CELL).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for e: Walkers.End in Walkers.shops.get(o + Vector2i(x, y), []):
				var d := e.p.distance_to(p)
				if d > CALL_R * 0.85 or _off(e.p, _markets) > 6.0: continue
				if e.shop != Vector2.INF and not People.shop_open(People.seed_of(e.shop.x, e.shop.y), WorldClock.hour): continue
				found.append(d)
	return found[randi() % found.size()] if not found.is_empty() else INF
