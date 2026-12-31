extends Node
## فحص السوق المسقوف: godot --headless --path game res://scripts/core/hall_test.tscn -- --halltest --mobile
var _fails := 0
var main: Node
var life: Living
var pl: Player
var hud: Hud
var r: Dictionary

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])
func f(n: int) -> void:
	for i in n: await get_tree().process_frame
func at(a: float, b: float) -> Vector2:
	var c := cos(float(r["ry"])); var n := sin(float(r["ry"]))
	return Vector2(r["x"] + a * c + b * n, r["z"] - a * n + b * c)
func empty(p: Vector2, rad: float) -> bool:
	return Collision.collide(Vector3(p.x, 0, p.y), rad).distance_to(Vector3(p.x, 0, p.y)) < 0.01
## مشي حقيقي بالتصادم من نقطة لنقطة: كم متر فضل
func march(a: Vector2, b: Vector2, rad := 0.4) -> float:
	var p := Vector3(a.x, 0, a.y)
	for i in int(a.distance_to(b) / 0.1 * 1.6):
		var d := b - Vector2(p.x, p.z)
		if d.length() < 0.3: break
		var q := d.normalized() * 0.1
		p = Collision.collide(p + Vector3(q.x, 0, q.y), rad)
	return Vector2(p.x, p.z).distance_to(b)

func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void: print("HALLTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud
	SaveGame.path = "user://halltest.json"
	WorldClock.frozen = false; WorldClock.running = false
	SaveGame.new_game(); hud.start_game()
	WorldClock.set_t(24.0 + 11.0); life._last = WorldClock.t
	var W := WorldData
	r = MarketHall.rect()
	ok("the hall is in the city", not r.is_empty() and r["w"] == MarketHall.HX * 2.0 and r["d"] == MarketHall.HZ * 2.0)
	# --- الحيشان الاتشالت: لا أرض ولا باب ولا مرسومة، وأرقام الباقي ما اتغيّرت
	var gone := range(W.plot_count).filter(func(j: int) -> bool: return W.plots[j * 6 + 5] < -1.5)
	ok("the cleared yards are off, and only those", gone.size() == 335, str(gone.size()))
	var left := 0
	for j: int in range(W.plot_count):
		if W.plots[j * 6 + 5] > -1.5 and W.rect_sd(W.plots[j * 6], W.plots[j * 6 + 1], r) < 3.0: left += 1
	ok("no house stands in the hall", left == 0, str(left))
	ok("no cleared yard is a home or an owner's yard", not gone.any(func(j: int) -> bool: return not Homes.of_plot(j).is_empty()))
	ok("the house for sale beside the market stays", Homes.LIST.any(func(h: Dictionary) -> bool: return h["name"] == "بيت جنب السوق" and Homes.plot_of(h["id"]) >= 0))
	main.world.load_around(at(0, 0)); pl.place_at(at(0, 0).x, at(0, 0).y); await f(10)
	var lo := 1e9; var hi := -1e9
	for i in 14: for j in 7:
		var p := at((i / 13.0 - 0.5) * 128.0, (j / 6.0 - 0.5) * 56.0)
		var y := W.get_height(p.x, p.y); lo = minf(lo, y); hi = maxf(hi, y)
	ok("level floor", hi - lo < 0.1, "%.2f m" % (hi - lo))
	ok("its name", W.place_name(at(0, 0).x, at(0, 0).y) == "السوق المسقوف", W.place_name(at(0, 0).x, at(0, 0).y))
	# --- كل ممر من طرف لطرف، وكل ممر عرضي، ومن برّه لجوه في كل باب
	var bad := ""
	for z: int in MarketHall.AISLES:
		var e := 64.0 if absi(z) != 10 else 57.0
		for s: float in [1.0, -1.0]:
			var d := march(at(-e * s, z + 0.3), at(e * s, z + 0.3)); if d > 0.4: bad += "aisle %d %.1f; " % [z, d]
	for q in MarketHall.gaps(0.0):
		if march(at(q, -9.0), at(q, 9.0)) > 0.4: bad += "cross %d; " % q
	for q in MarketHall.gaps(15.0): if march(at(q, 8.0), at(q, 21.0)) > 0.4: bad += "cross %d; " % q
	for d: Array in MarketHall.DOORS:
		var out := Vector2(0, signf(d[1])) if d[2] else Vector2(signf(d[0]), 0)
		var a := at(d[0] + out.x * 4.0, d[1] + out.y * 4.0); var b := at(d[0] - out.x * 6.0, d[1] - out.y * 6.0)
		if march(a, b) > 0.4: bad += "door %s; " % str(d)
		var car := true                                       # العربية ما بتخش
		var mid := at(d[0] - out.x * 1.4, d[1] - out.y * 1.4)
		for s: float in [-1.2, 0.0, 1.2]: var m := mid + (at(out.y, out.x) - at(0, 0)) * s; if Collision.collide_wide(Vector3(m.x, 0, m.y), 0.9).distance_to(Vector3(m.x, 0, m.y)) < 0.01: car = false
		if not car: bad += "a car fits at %s; " % str(d)
	ok("every aisle, crossing and door can be walked, and no car fits in", bad == "", bad)
	# --- الناس: شبكة الممرات بتوصل من كل باب لنص المبنى
	var area: Walkers.Area = null
	for a: Walkers.Area in main.walkers.areas: if a.id == "market_hall": area = a
	ok("the walkers know the hall", area != null)
	if area:
		while not area.ready: area.step(20)
		var cut := 0
		for d: Array in MarketHall.DOORS:
			var o := at(d[0] * (1.0 if d[2] else 1.06), d[1] * (1.12 if d[2] else 1.0))
			if area.path(o, at(3.0, 0.4)).is_empty(): cut += 1
		ok("people can reach the middle from every door", cut == 0, "%d cut" % cut)
	# --- المحلات: العدد، وبتفتح، وبتقدر تشتري
	var n := 0; var open := 0; var blocked := 0
	for k: Vector2i in Walkers.shops:
		for e: Walkers.End in Walkers.shops[k]:
			if W.rect_sd(e.shop.x, e.shop.y, r) > 0.6 or e.shop == Vector2.INF: continue
			n += 1
			if Living.shop_open(e): open += 1
			if not empty(e.p, 0.35): blocked += 1
	ok("about 300 small shops", n > 270 and n < 340, str(n))
	ok("most are open in the morning", open > n * 0.7 and open < n, "%d open" % open)
	ok("a customer can stand before every shop", blocked == 0, "%d blocked" % blocked)
	var buy := 0
	for x in range(-50, 51, 10):
		var p := at(x + 2.0, 10.3); pl.place_at(p.x, p.y); life.look()
		if life.here.get("kind") == "shop": buy += 1
	ok("you can buy along the grocery aisle", buy >= 8, "%d of 11" % buy)
	# --- الكاميرا: تحت السقف، وما جوه حيطة
	var roof := 0; var wall := 0; var near := 0; var looks := 0
	for z: float in [-20.0, 0.3, 10.0]:
		for x: float in [-44.0, -8.0, 0.0, 22.0, 50.0]:
			var p := at(x, z); pl.place_at(p.x, p.y)
			for i in 8:
				pl.yaw = i * TAU / 8.0; pl.pitch = 0.25; pl.dist = 6.0
				await f(12)
				var c: Vector3 = main.cam.global_position
				looks += 1
				if c.y > pl.pos.y + 3.9 and MarketHall.inside(Vector2(c.x, c.z)): roof += 1
				var cl := area.local(Vector2(c.x, c.z)); if MarketHall.inside(Vector2(c.x, c.z)) and not MarketHall.lanes().any(func(q: Rect2) -> bool: return q.has_point(cl)): wall += 1
				if c.distance_to(pl.pos + Vector3(0, 1.5, 0)) < 0.7: near += 1
	ok("the camera stays under the roof and out of the walls", roof == 0 and wall == 0, "%d looks, roof %d, wall %d, very near %d" % [looks, roof, wall, near])
	# --- الدليل بيوصلك لباب، والمواتر واقفة برّه
	var g: NavGuide = hud.guide
	var from := Vector2(-700.0, 1500.0); main.world.load_around(from); pl.place_at(from.x, from.y); g.set_dest(at(0, 0), "السوق المسقوف"); g.step(0.2)
	var goal: Vector2 = g.stop
	ok("the guide leads to a door of the hall", MarketHall.DOORS.any(func(d: Array) -> bool: return at(d[0], d[1]).distance_to(goal) < 2.5), str(goal)); g.clear()
	var inside := 0
	main.parked._scan(at(0, 0))
	for s: Variant in main.parked.spots: if s.kind == "shop" and MarketHall.inside(s.p): inside += 1
	ok("no motorbike is parked in the aisles", inside == 0, str(inside))
	for q in range(1, SaveGame.SLOTS + 1): SaveGame.erase(q)
	print("HALLTEST DONE fails=%d" % _fails); get_tree().quit(1 if _fails else 0)
