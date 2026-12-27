extends Node
## فحص بشير الماشي معاك: godot --headless --path game res://scripts/core/buddy_test.tscn -- --buddytest
## (المنطق في actors/buddy.gd، وجملو في herd.gd: boy). مع --shots=مجلد ومن غير --headless بيصوّر المواقف.
const P := "user://buddy_test.json"
const DT := 1.0 / 30.0
var _fails := 0
var main: Node
var life: Living
var pl: Player
var hud: Hud
var herd: Herd
var b: Buddy
var o: Folk.One
var _us := 0
var _n := 0
var _top := 0

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func xz(c: Node3D) -> Vector2: return Vector2(c.position.x, c.position.z)
func put(p: Vector2) -> void: main.world.load_around(p); pl.place_at(p.x, p.y); main.folk.tick(true)

## اللاعب يتحرك من غير إدخال: to = وين، sp = السرعة
func sim(sec: float, to := Vector2.INF, sp := 0.0) -> void:
	for i in int(sec / DT):
		if to != Vector2.INF:
			var me := life._here()
			var q := me.move_toward(to, sp * DT)
			var w := Collision.collide(Vector3(q.x, 0, q.y), 1.1 if pl.ride else 0.4)      # زي اللاعب: ما بيعدّي من حيطة
			q = Vector2(w.x, w.z)
			var h := atan2(to.x - me.x, to.y - me.y) if me.distance_to(to) > 0.1 else pl.heading
			pl.heading = h; pl.yaw = h + PI
			pl.pos = Vector3(q.x, WorldData.get_height(q.x, q.y), q.y)
			if pl.ride: pl.ride.position = pl.pos; pl.ride.rotation.y = h
			elif pl.on_moto: pl.veh.position = pl.pos; pl.veh._h = h; pl.veh.basis = Basis(Vector3.UP, h)
			pl.cam.position = pl.pos + Vector3(sin(pl.yaw) * 8.0, 3.0, cos(pl.yaw) * 8.0); pl.cam.look_at(pl.pos + Vector3.UP * 1.5)
		pl.human.position = pl.pos
		herd.update(DT, pl.pos.x, pl.pos.z)
		if i % 9 == 0: main.folk.tick(true)
		var u := Time.get_ticks_usec()
		b.step(DT)
		u = Time.get_ticks_usec() - u; _us += u; _n += 1; _top = maxi(_top, u)

func mount(c: Camel) -> void: pl.near_camel = c; pl.near_moto = false; pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0; pl._mt_t = 1.0
func drive(v: Motorbike) -> void: pl.veh = v; pl.near_moto = true; pl.near_camel = null; pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0; pl._mt_t = 1.0; pl.ride_k = 1.0
func down() -> void: pl.mount_t = 0.0; pl.toggle_mount(); pl.mount_t = 0.0

func shot(n: String, side := 0.9, d := 5.0, up := 1.4) -> void:
	if not DebugShot.args.has("shots"): return
	var t := o.node.global_position + Vector3(0, 1.0, 0)
	var y := pl.heading + side
	for i in 12:
		pl.cam.position = t + Vector3(sin(y) * d, up, cos(y) * d); pl.cam.look_at(t); pl.cam.fov = 55.0
		if pl.on_moto: pl.human.global_transform.basis = pl.veh.global_transform.basis; pl.human.animate(DT, 0.0, false, true); pl.human.position = pl.veh.seat_position() - pl.human.global_transform.basis * pl.human.ride_hip_offset(); pl.human.set_moto(pl.veh, 1.0, DT)
		elif pl.ride: pl.human.rotation.y = pl.ride.rotation.y; pl.human.animate(DT, 0.0, false, true); pl.human.position = pl.ride.seat_position() - pl.human.global_transform.basis * pl.human.ride_hip_offset()
		else: pl.human.rotation.y = pl.heading; pl.human.animate(DT, 0.0)
		b.step(DT)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	pl.cam.get_viewport().get_texture().get_image().save_png("%s/bud_%s.png" % [DebugShot.args["shots"], n])

func _ready() -> void:
	if DebugShot.args.is_empty(): DebugShot.args["buddytest"] = "1"
	get_tree().create_timer(100.0).timeout.connect(func() -> void: print("BUDDYTEST TIMEOUT"); get_tree().quit(2))
	SaveGame.path = P
	for n in range(1, SaveGame.SLOTS + 1): SaveGame.erase(n)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud; herd = main.herd; b = life.buddy; o = main.folk.find("bashir")
	SaveGame.new_game(); hud.start_game()
	for n: Node in [pl, life, main, main.folk]: n.set_process(false)
	WorldClock.running = false; WorldClock.frozen = false
	WorldClock.set_t(34.0)
	life.look(); b.step(DT)
	var spot := o.spot
	put(spot + Vector2(1.4, 0.6)); life.look()
	# قبل ما يتعلّم: ما في «تعال معاي»
	life.act(); ok("he can not come before he learns", not life.talk.answers.any(func(a: Dictionary) -> bool: return a.has("do"))); hud.talk_panel.close()
	life.d()["talk"]["f"] = {"bashir": ["taught", 1], "lesson": ["names", 1], "gift": ["yes", 1]}
	life.act(); ok("after the lesson he can be asked", life.talk.answers[0].get("do") == "follow")
	hud.talk_panel._pick(0); ok("he agrees", life.talk.say.begins_with("يلا") and b.mode() == "with" and o.free); hud.talk_panel._pick(0)
	# راجل
	var start := life._here()
	var free := pl._free_near(start + Vector2(-30, 26), 1.0)
	sim(9.0, free, 5.5); sim(2.0)
	ok("he walks behind you", o.at.distance_to(life._here()) < 4.0 and o.at.distance_to(spot) > 15.0, "%.1f m" % o.at.distance_to(life._here()))
	ok("and never stands inside a wall", Collision.collide(Vector3(o.at.x, 0, o.at.y), 0.3).distance_to(Vector3(o.at.x, 0, o.at.y)) < 0.01)
	ok("he does not block you", o.col.roof)
	await shot("foot")
	life.look(); ok("close to him: the button talks", (life._act == "talk") == (o.at.distance_to(life._here()) <= 3.2), life._act)
	put(o.at + Vector2(1.2, 0)); life.look(); ok("walk up to him to talk", life._act == "talk" and life.talker == "bashir")
	ok("also in the long press menu", life.quick().any(func(i: Dictionary) -> bool: return i["id"] == "buddy"))
	var run := life._here() + Vector2(-60, 10)
	sim(7.0, run, 11.5); ok("he keeps up when you run", o.at.distance_to(life._here()) < 14.0, "%.1f m" % o.at.distance_to(life._here())); sim(3.0)
	# جمل
	put(herd.home_pen() + Vector2(4, 4)); sim(1.5)
	var c: Camel = herd.nearest_camel(pl.pos, 30.0)
	pl.pos = Vector3(c.position.x + 1.5, 0, c.position.z); mount(c)
	sim(11.0)
	ok("you mount and he takes a camel of yours", b.up == "camel" and b.cm != c and b.cm.owner_id == "player" and b.cm.ridden and herd.boy != null)
	var his := b.cm
	ok("his camel can not be taken from him", herd.nearest_camel(his.position, 1.0) != his and not life.book.can_drive().has(his) and not life.book.callable_now().has(his))
	await shot("camel_still", 1.2, 7.0, 2.2)
	var out := herd.home_pen() + Vector2(-19, 0)
	sim(7.0, herd.home_pen(), 4.0); sim(7.0, out, 4.0); sim(3.0); var road := out + Vector2(-260, -40)
	for i in 14: sim(1.0, road, minf(12.0, 3.0 + 2.4 * i) * Pace.K)                    # نفس تسارع الجمل
	ok("he rides after you at full speed", b.up == "camel" and o.at.distance_to(life._here()) < 60.0, "%.0f m" % o.at.distance_to(life._here()))
	sim(6.0); ok("and stops near you", o.at.distance_to(life._here()) < 12.0 and herd.boy_up == his, "%.1f m" % o.at.distance_to(life._here()))
	ok("he sits on it", o.node.position.y > his.position.y + 0.6 or o.model == null, "%.2f" % (o.node.position.y - his.position.y))
	await shot("camel", 1.3, 7.5, 2.0)
	# القطيع وراك وهو جنبك
	for i in 2:
		var m: Camel = life.book.mine().filter(func(q: Camel) -> bool: return q != c and q != his and q.rideable)[i]
		life.book.set_name_of(m.uid, "جمل%d" % i); m.position = pl.pos + Vector3(8 + 4 * i, 0, 6); m.home = m.position; m.placed = true
	life.book.start_drive(); ok("the herd leaves room for him", herd.drive != null and herd.drive.members.all(func(m: HerdDrive.Member) -> bool: return m.gap >= 8.7))
	sim(8.0, life._here() + Vector2(-70, 0), 7.0); sim(3.0)
	ok("both follow, not inside each other", herd.drive.members.size() == 2 and herd.drive.members.all(func(m: HerdDrive.Member) -> bool: return xz(m.c).distance_to(xz(his)) > 1.8), str(herd.drive.members.map(func(m: HerdDrive.Member) -> float: return snappedf(xz(m.c).distance_to(xz(his)), 0.1))))
	# نزلو، وحراسة
	down(); sim(3.0)
	ok("you get off and so does he", b.up == "" and not his.ridden and herd.boy == null and o.at.distance_to(life._here()) < 8.0)
	ok("he sees the camels", b.camels().size() >= 3, str(b.camels().size()))
	hud.open_talk("bashir"); ok("he asks about the herd", life.talk.say.begins_with("الإبل واقفة")); hud.talk_panel._pick(0)
	ok("he guards, and the herd stops", b.mode() == "guard" and herd.drive == null); hud.talk_panel._pick(0)
	var post := o.at
	var held := b.camels()
	put(life._here() + Vector2(-70, 0)); sim(3.0)
	ok("he stays at his post", o.at == post and b.mode() == "guard")
	ok("he is on the map", hud.map_marks._parked().has("bashir"))
	# حفظ ورجوع وهو حارس
	var j: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	SaveGame.new_game(); b.step(DT); ok("a new journey has him at home", b.mode() == "home" and o.at == spot and not o.free)
	SaveGame.restore(main, j); b.step(DT); ok("the save remembers his post", b.mode() == "guard" and o.at.distance_to(post) < 0.1)
	# المغرب وانت بعيد
	WorldClock.set_t(34.0 + 9.0); b.step(DT); ok("near him at dusk he still waits", b.mode() == "guard")
	b._last = held[0].uid
	put(Vector2(-656, 411)); b.step(DT)
	ok("far at dusk he takes them home", b.mode() == "home" and o.at == spot and held.slice(1).all(func(q: Camel) -> bool: return life.book.at_home(q)))
	ok("but leaves the camel you came on", not life.book.at_home(held[0]))
	# بليل نمت بعيد: اليوم اتغيّر
	SaveGame.restore(main, j); put(Vector2(-656, 411)); WorldClock.set_t(58.0); b.step(DT); ok("the next day he is home too", b.mode() == "home")
	# يسوقهم البيت قدامك
	SaveGame.restore(main, j); put(post + Vector2(2, 0)); WorldClock.set_t(34.0)
	b.order("home"); ok("he sets off with the herd", b.mode() == "going" and herd.boy != null and herd.boy.members.size() == held.size() and not b.can_talk())
	var from := o.at; pl.yaw = 0.0; sim(8.0); ok("walking home, camels behind him", b.mode() == "home" or o.at.distance_to(spot) < from.distance_to(spot) - 5.0, "%.0f → %.0f m" % [from.distance_to(spot), o.at.distance_to(spot)])
	put(life._here() + Vector2(-200, 0)); sim(0.5); ok("out of sight they arrive", b.mode() == "home" and held.all(func(q: Camel) -> bool: return life.book.at_home(q)))
	# موتر
	WorldClock.set_t(34.0); put(spot + Vector2(1.6, 0)); b.order("follow"); sim(1.0)
	var road2 := pl._free_near(spot + Vector2(-60, 30), 2.4)
	put(road2); sim(0.5); pl.moto.place(road2 + Vector2(1.5, 0), 0.5); drive(pl.moto); sim(1.0)
	ok("he rides behind you on the motorbike", b.up == "veh" and b.veh == pl.moto)
	await shot("moto", 1.4, 3.6, 0.8)
	sim(6.0, road2 + Vector2(-200, 30), 25.0); ok("and stays on it", b.up == "veh" and o.at.distance_to(xz(pl.moto)) < 0.1)
	down(); sim(1.0); ok("he gets off with you", b.up == "" and o.at.distance_to(life._here()) < 4.0)
	life.d()["job"] = {"what": "شوال سكر", "to": "x", "id": "x", "x": 0.0, "z": 0.0, "pay": 10, "m": 10.0}; life.gear.tick()
	drive(pl.moto); sim(0.5); ok("a sack on the bike: no room, he waits", b.mode() == "guard" and b.up == ""); down(); life.d()["job"] = {}; life.gear.tick()
	# عربية
	b.order("follow"); sim(1.0)
	for k: String in ["cruiser", "buffalo"]:
		var car := pl.give_car(k, life._here() + Vector2(2.5, 0), 0.4)
		drive(car); sim(1.0); ok("he sits beside you in the " + k, b.up == "veh" and b.veh == car); await shot(k, 0.7, 4.2, 1.0)
		down(); sim(1.0)
	drive(pl.car("cruiser")); sim(1.0)
	put(Vector2(-656, 411)); pl.veh.place(Vector2(-656, 411), 0.0); sim(0.5); ok("quick travel brings him along", b.up == "veh" and o.at.distance_to(life._here()) < 3.0)
	j = JSON.parse_string(JSON.stringify(SaveGame.capture(pl, hud.guide)))
	SaveGame.restore(main, j); sim(0.5); ok("a save while driving puts him back in the seat", b.mode() == "with" and b.up == "veh"); down(); sim(1.0)
	put(Vector2(-300, 700)); sim(0.5); ok("on foot too", b.up == "" and o.at.distance_to(life._here()) < 12.0, "%.1f m" % o.at.distance_to(life._here()))
	pl.pos = Vector3(-300, 0, 700); var none: Camel = herd.camels.filter(func(q: Camel) -> bool: return q.owner_id == "player" and q.rideable)[0]
	none.position = pl.pos + Vector3(2, 0, 0); mount(none); sim(1.0); ok("no camel for him: he waits and says so", b.mode() == "guard" and b.up == ""); down()
	# المسا في البيت
	b.order("follow"); put(spot + Vector2(2, 0)); WorldClock.set_t(24.0 + 21.0); sim(6.0); ok("at night near home he goes in", b.mode() == "home" and not o.free)
	ok("he is light on the processor", float(_us) / _n < 500.0, "%.2f ms a frame, worst %.1f ms" % [_us / 1000.0 / _n, _top / 1000.0])
	ok("broken data is cleaned", Buddy.fix({"mode": "x"})["mode"] == "home" and Buddy.fix({"mode": "guard", "x": "q"})["mode"] == "home" and Buddy.fix(null)["mode"] == "home")
	for n in range(1, SaveGame.SLOTS + 1): SaveGame.erase(n)
	print("BUDDYTEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)
