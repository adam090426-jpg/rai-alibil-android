extends Node
## فحص حياة الناس والحيوانات والأنوار: godot --headless --path game res://scripts/core/life_test.tscn -- --lifetest
var _fails := 0
var main: Node
var herd: Herd
var pl: Player
var mine: Array[Camel] = []
var fire := Vector2.ZERO
var pen := Vector2.ZERO

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func v2(p: Vector3) -> Vector2: return Vector2(p.x, p.z)
func at(h: float, d := 1) -> void: WorldClock.set_t(d * 24.0 + h); herd.update(0.0, pl.pos.x, pl.pos.z)
func inside(p: Vector3, r: float) -> bool: return Collision.collide(Vector3(p.x, 0, p.z), r).distance_to(Vector3(p.x, 0, p.z)) > 0.02
func stuck_in_wall() -> int:
	var n := 0
	for c in mine: if inside(c.position, 0.6): n += 1; print("  camel %d in a wall at %s, phase %d" % [c.num, v2(c.position) - fire, c.day_phase])
	for g in herd.goats: if g["placed"] and inside(g["node"].position, 0.25): n += 1; print("  goat %d in a wall at %s, lie %.1f" % [g["n"], v2(g["node"].position) - fire, g["lie"]])
	return n

## يمشّي الوقت من a لـ b زي اللعب (0.1 ث في المرة) ويرجّع أكبر نقلة في خطوة
func run(a: float, b: float, d := 1) -> Dictionary:
	at(a, d)
	var t: float = WorldClock.t
	var hop := 0.0; var walls := 0; var n := 0; var us := 0
	var was := {}
	for c in mine: was[c] = c.position
	while t < d * 24.0 + b:
		t += 0.1 / 60.0 * WorldClock.rate(fposmod(t, 24.0))
		if n % 10 == 0: WorldClock.set_t(t)
		var t0 := Time.get_ticks_usec()
		herd.update(0.1, pl.pos.x, pl.pos.z)
		us += Time.get_ticks_usec() - t0
		for c in mine: hop = maxf(hop, v2(c.position).distance_to(v2(was[c]))); was[c] = c.position
		if n % 20 == 0: walls += stuck_in_wall()
		n += 1
	return {"hop": hop, "walls": walls, "us": us / maxi(n, 1)}

func _ready() -> void:
	get_tree().create_timer(110.0).timeout.connect(func() -> void: print("LIFETEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	pl = main.player; herd = main.herd
	main.hud.start_game(); pl.set_process(false); main.set_process(false)
	WorldClock.frozen = false; WorldClock.running = false
	for c in herd.camels: if c.owner_id == "player": mine.append(c)
	fire = v2(Vector3(WorldData.camps[0]["x"], 0, WorldData.camps[0]["z"])); pen = Vector2(WorldData.camps[0]["pen"]["x"], WorldData.camps[0]["pen"]["z"])
	var all := func(f: Callable) -> bool: return mine.all(f)

	# --- كل ساعة بعد قفزة (نوم): في مكانهم طوالي
	for h: float in [3.0, 22.0]:
		at(h)
		ok("%.0f:00 everyone lies by the fire" % h, all.call(func(c: Camel) -> bool: return c.lie == 1.0 and v2(c.position).distance_to(fire) < 9.0) and stuck_in_wall() == 0, "walls %d" % stuck_in_wall())
	at(6.8)
	ok("rains: wait for the dew", all.call(func(c: Camel) -> bool: return c.lie == 0.0 and c.day_phase == LifeClock.PEN))
	at(10.0)
	ok("10:00 grazing away from the pen", all.call(func(c: Camel) -> bool: return c.lie == 0.0 and v2(c.position).distance_to(pen) > 16.0 and v2(c.position).distance_to(pen) < 52.0) and stuck_in_wall() == 0, "walls %d" % stuck_in_wall())
	at(13.0)
	var low := mine.filter(func(c: Camel) -> bool: return c.lie == 1.0).size()
	ok("13:00 rest in the pen", all.call(func(c: Camel) -> bool: return v2(c.position).distance_to(pen) < 13.0) and low > 2 and low < mine.size(), "%d lie of %d" % [low, mine.size()])
	at(15.4)
	ok("15:24 on their feet at the pen", all.call(func(c: Camel) -> bool: return c.lie == 0.0 and v2(c.position).distance_to(pen) < 16.0))

	# --- المشي الحقيقي
	var r := run(15.6, 19.4)
	var home := mine.filter(func(c: Camel) -> bool: return c.lie == 1.0 and v2(c.position).distance_to(fire) < 10.0).size()
	ok("walk home before night and lie down", home >= mine.size() - 1, "%d of %d" % [home, mine.size()])
	ok("no jumps, no walls on the way home", r["hop"] < 0.6 and r["walls"] == 0, "%s" % r)
	r = run(4.5, 10.5)
	var out := mine.filter(func(c: Camel) -> bool: return c.lie == 0.0 and v2(c.position).distance_to(pen) > 16.0).size()
	ok("up at dawn and out to graze", out >= mine.size() - 1, "%d of %d" % [out, mine.size()])
	ok("no jumps, no walls in the morning", r["hop"] < 0.6 and r["walls"] == 0, "%s" % r)
	r = run(10.5, 13.6)
	var back := mine.filter(func(c: Camel) -> bool: return v2(c.position).distance_to(pen) < 15.0).size()
	ok("back in the pen at midday", back >= mine.size() - 1, "%d of %d, %s" % [back, mine.size(), r])
	at(23.0)
	ok("goats lie down at night", herd.goats.all(func(g: Dictionary) -> bool: return not g["placed"] or g["lie"] == 1.0))

	for h: float in [3.0, 10.0, 15.4]:                 # تكلفة الفريم (الإبل والغنم كلها قريبة)
		at(h)
		var t0 := Time.get_ticks_usec()
		for i in 300: herd.update(1.0 / 60.0, pl.pos.x, pl.pos.z)
		var t1 := Time.get_ticks_usec()
		for i in 300: for c in mine: herd._day(c, 0.0)
		print("cost at %.0f:00  herd.update %.2f ms/frame, of it the day logic %.3f ms" % [h, (t1 - t0) / 300000.0, (Time.get_ticks_usec() - t1) / 300000.0])
	at(23.0)

	# --- يركب جمل راقد
	var c0: Camel = mine[0]
	pl.pos = c0.position + Vector3(1.5, 0, 0)
	pl.near_camel = c0; pl.near_moto = false; pl.mount_t = 0.0; pl.toggle_mount()
	ok("mount a lying camel", pl.ride == c0 and c0.lie > 0.9)
	for i in 70: c0.step(1.0 / 60.0, 0.0)
	ok("it stands up within a second or so", c0.lie == 0.0 and absf(c0.model.position.y) < 0.02 and absf(c0.model.rotation.x) < 0.001, "%.2f" % c0.lie)
	c0.position += Vector3(120, 0, 0)
	pl.mount_t = 0.0; pl.toggle_mount()
	var left := c0.position
	for i in 400: herd.update(0.1, c0.position.x, c0.position.z)
	ok("left far away at night: lies where he left it", c0.lie == 1.0 and c0.position.distance_to(left) < 6.0, "%.1f m" % c0.position.distance_to(left))

	# --- السوق والأنوار
	var m := Vector2(WorldData.market["x"], WorldData.market["z"])
	main.world.load_around(m); pl.pos = Vector3(m.x, 0, m.y)
	var L: NightLights = main.night_lights
	# السوق وأجزاؤه بس: خفير العيادة أو الوزارة الجنبو واقف بالليل، وده صاح
	var in_market := func(p: Vector2) -> bool: return WorldData.rect_sd(p.x, p.y, WorldData.market) < 3.0 or WorldData.market_part(p.x, p.y, 3.0)
	var here := func(h: float) -> int:
		WorldClock.set_t(4.0 * 24.0 + h); L._check(); People.tick(get_tree())
		return People._solid.filter(func(e: Array) -> bool: return not (e[0] as Collision.Col).roof and in_market.call(Vector2((e[0] as Collision.Col).x, (e[0] as Collision.Col).z))).size()
	var n3: int = here.call(3.0); var n10: int = here.call(10.0); var n13: int = here.call(13.0); var n19: int = here.call(19.0)
	ok("market: empty at night, full in the morning, thin at noon", n3 == 0 and n10 > n13 and n13 > n19 and n19 > 0, "3:00 %d, 10:00 %d, 13:00 %d, 19:00 %d of %d" % [n3, n10, n13, n19, People._solid.size()])
	here.call(3.0)
	var up := get_tree().get_nodes_in_group(People.NODES).filter(func(n: GeometryInstance3D) -> bool:
		var c: Vector3 = n.global_transform * n.get_aabb().get_center()
		return n.visible and in_market.call(Vector2(c.x, c.z)))
	ok("no people drawn at 3:00", up.is_empty(), str(up.map(func(n: GeometryInstance3D) -> String: return "%s %d" % [n.global_transform * n.get_aabb().get_center(), n.get_meta("g")])))
	for tier in 4:
		Quality.tier = tier
		L._hour = -1.0; here.call(19.8)
		var many := L.cards
		var lights := main.find_children("*", "OmniLight3D", true, false).filter(func(o: Node3D) -> bool: return o.visible).size()
		L._hour = -1.0; here.call(2.5)
		var late := L.cards
		here.call(12.0)
		ok("tier %d lights" % tier, many > 0 and many <= NightLights.MAX_CARDS[tier] and late < many and lights <= (0 if tier == 0 else 1) and L.cards == 0 and not L._mi.visible and not L.real.visible, "19:48 %d cards, 2:30 %d, noon %d" % [many, late, L.cards])
	print("LIFETEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)
