extends Node
## فحص السلاح والدم: godot --headless --path game res://scripts/core/arms_test.tscn -- --armstest --mobile --part=shop|fire|fight
## shop: المتاجر والشرا والحفظ. fire: المسك والضرب والناس البتقع وتختفي، والما بيتصابو. fight: الحرامية ودم اللاعب والصحيان.
var _fails := 0
var main: Node
var life: Living
var pl: Player
var hud: Hud
var f: Gunfight

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func put(p: Vector2, yaw := 0.0) -> void:
	main.world.load_around(p); pl.place_at(p.x, p.y); pl.yaw = yaw; pl.heading = yaw + PI
func give(id: String) -> void: life.d()["arms"] = Arms.fix({"own": [id], "mag": {id: 99}, "ammo": {id: 999}, "cur": id})

## زول واقف في مكان محدد
func stand(at: Vector2, kind := 0, size := 1.0) -> Walkers.Walker:
	var w := Walkers.Walker.new()
	w.pos = at; w.y = WorldData.get_height(at.x, at.y); w.kind = kind; w.size = size; w.stand = 999.0; w.hold = true; w.colour = Color.WHITE
	w.set_line(PackedVector2Array([at, at + Vector2(0, 30)]))
	main.walkers.list.append(w)
	return w
## يصوّب على نقطة
func at_point(p: Vector3) -> void:
	for i in 40:
		var d := (p - pl.cam.global_position).normalized()
		pl.yaw = atan2(-d.x, -d.z); pl.pitch = clampf(-asin(d.y), -0.5, 0.9); pl._since_look = 0.0
		await get_tree().process_frame

func _ready() -> void:
	get_tree().create_timer(100.0).timeout.connect(func() -> void: print("ARMSTEST TIMEOUT"); get_tree().quit(2))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud; f = pl.fight
	DebugShot._main = main
	SaveGame.new_game(); hud.start_game()
	WorldClock.frozen = false; WorldClock.set_t(24.0 + 10.0)
	await wait(0.3)
	match str(DebugShot.args.get("part", "shop")):
		"shop": await shop()
		"fire": await fire()
		"fight": await fight()
	print("ARMSTEST ", "OK" if _fails == 0 else "FAILED %d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)

func shop() -> void:
	ok("no gun to begin with", life.arms.list().is_empty() and not hud.gun_btn.visible and not PadLayout.has_gun)
	f.next(); ok("and nothing to draw", not f.drawn)
	for s in Arms.SHOPS:
		put(s + Vector2(0.3, 0.5)); life.look()
		ok("the weapon shop is a real shop door", life.here.get("kind") == "arms" and life._act == "open", str(life.here))
		ok("you can stand there", Vector2(pl.pos.x, pl.pos.z).distance_to(s) < 3.0)
	var near := Arms.SHOPS.all(func(s: Vector2) -> bool: return WorldData.in_play(s.x, s.y))
	ok("both are on the map", near)
	life.act(); await wait(0.1)
	ok("its page opens", hud.life_panel.visible and hud.life_panel.tab == "guns")
	life.add(50000 - life.money(), "شغل")
	hud.life_panel._gun_tap("pistol"); hud.life_panel._ammo_tap("pistol")
	ok("buying takes the price", life.money() == 50000 - 3500 - 120 and life.arms.own("pistol") and life.arms.ammo("pistol") == 24)
	ok("not twice", life.arms.buy("pistol") != "" and life.money() == 50000 - 3620)
	ok("no rounds for a gun you lack", life.arms.buy_ammo("rifle") != "")
	hud.life_panel.show_tab("fight"); await wait(0.05); hud.life_panel.close()
	life.add(-life.money(), "شغل"); ok("no money, no gun", life.arms.buy("rifle") != "" and not life.arms.own("rifle"))
	WorldClock.set_t(24.0 + 22.0); life.look(); ok("closed at night", life.here.get("kind") != "arms")
	WorldClock.set_t(24.0 + 10.0)
	await wait(0.3); ok("now the button shows", hud.gun_btn.visible)
	# الحفظ
	var bad := Arms.fix({"own": ["pistol", "tank", 3], "mag": {"pistol": 9999}, "ammo": "x", "cur": "tank", "hp": NAN})
	ok("a broken save is repaired", bad["own"] == ["pistol"] and bad["mag"]["pistol"] == 12 and bad["ammo"]["pistol"] == 0 and bad["cur"] == "pistol" and bad["hp"] == 100.0, str(bad))
	ok("an old save has full health and no gun", Arms.fix(null)["hp"] == 100.0 and Arms.fix(null)["own"] == [])
	ok("it goes through a save file", Arms.fix(JSON.parse_string(JSON.stringify(life.arms.st())))["own"] == ["pistol"])
	# الدم
	life.arms.hurt(70.0); ok("hurt", is_equal_approx(life.arms.hp(), 30.0))
	life._take({"food": 40}); ok("food heals", life.arms.hp() > 50.0)
	life.arms.hurt(40.0); life.arms.tick(8.0); ok("and rest gives back a little", life.arms.hp() > 20.0 and life.arms.hp() <= 50.0, str(life.arms.hp()))
	ok("a place to be treated", str(Arms.care(Arms.SHOPS[0]).get("name", "")) != "", str(Arms.care(Arms.SHOPS[0]).get("name")))

func fire() -> void:
	give("pistol"); put(Gunfight.CAMP); await wait(0.3)
	main.walkers.set_process(false); main.walkers.list.clear()
	var c := Vector2(pl.pos.x, pl.pos.z)
	f.next(); await wait(0.9)
	ok("the gun comes to hand", f.drawn and f.pose.gun != null and f.pose.gun.visible and hud.armed)
	ok("the other buttons come", hud.fire_btn.visible == hud.touch and hud.gun.ammo.visible)
	var hand := f.pose.get_skeleton().global_transform * f.pose.get_skeleton().get_bone_global_pose(f.pose.get_skeleton().find_bone("wrist.R")).origin
	ok("and it is in his hand", hand.distance_to(f.pose.gun.global_position) < 0.16, "%.2f m" % hand.distance_to(f.pose.gun.global_position))
	var w := stand(c + Vector2(0, -12))
	f.set_aim(true); await wait(0.5)
	f.lock = null
	await at_point(Vector3(w.pos.x, w.y + 1.2, w.pos.y)); await wait(0.3)
	await at_point(Vector3(w.pos.x, w.y + 1.2, w.pos.y))
	ok("the mark turns on a person", f.on_target)
	ok("the barrel looks where he aims", f.pose.dir.dot((Vector3(w.pos.x, w.y + 1.2, w.pos.y) - pl.pos - Vector3(0, 1.45, 0)).normalized()) > 0.98)
	var n := life.arms.mag("pistol")
	f.trigger(true); await wait(0.15); f.trigger(false)
	ok("one press, one round", life.arms.mag("pistol") == n - 1, "%d" % (n - life.arms.mag("pistol")))
	ok("the person falls", f.bodies.size() == 1 and not main.walkers.list.has(w), "hits %d" % f.hits)
	await wait(1.0)
	ok("and lies on the ground", f.bodies.size() == 1 and f.bodies[0].node.basis.y.normalized().y < 0.3, "%.2f" % f.bodies[0].node.basis.y.normalized().y)
	f.bodies[0].t = Gunfight.LIE - 0.05; await wait(1.8)
	ok("after a while the body is gone", f.bodies.is_empty())
	# الما بيتصابو
	var kid := stand(c + Vector2(0, -8), 2, 0.8); var girl := stand(c + Vector2(1, -8), 3); var pupil := stand(c + Vector2(-1, -8), 2); pupil.why = "school"
	var t := f.targets()
	ok("children are never a target", not t.any(func(e: Array) -> bool: return e[0] in [kid, girl, pupil]))
	main.walkers.list.clear()
	var far := stand(c + Vector2(0, -20))
	var tr := f.trace(pl.pos + Vector3(0, 1.4, 0), (Vector3(far.pos.x, far.y + 1.1, far.pos.y) - pl.pos - Vector3(0, 1.4, 0)).normalized(), 60.0)
	ok("a clear line reaches him", tr.get("ref") == far, str(tr))
	ok("the ground stops a low shot", f.trace(pl.pos + Vector3(0, 1.4, 0), Vector3(0, -0.5, -1).normalized(), 60.0)["what"] == "ground")
	main.walkers.list.clear()
	# التعمير
	life.arms.st()["mag"]["pistol"] = 0; var left := life.arms.ammo("pistol")
	f.trigger(true); await wait(0.1); f.trigger(false); await wait(1.7)
	ok("empty: he reloads by himself", life.arms.mag("pistol") == 12 and life.arms.ammo("pistol") == left - 12, "%d %d" % [life.arms.mag("pistol"), life.arms.ammo("pistol")])
	# الرشاش ماسك
	give("rifle"); f.holster(); await wait(0.5); f.next(); await wait(0.9); f.set_aim(true); await wait(0.5)
	n = life.arms.mag("rifle"); f.trigger(true); await wait(1.0); f.trigger(false)
	ok("the automatic keeps firing", n - life.arms.mag("rifle") in range(6, 12), str(n - life.arms.mag("rifle")))
	# بيجرو
	var run := stand(c + Vector2(6, 6)); run.hold = false
	f.noise(pl.pos); ok("people run from the noise", run.panic > 0.0)
	main.walkers.list.clear()
	# المشي وهو مصوّب، ومن غير سلاح زي ما كان
	hud.joy = Vector2(0, -1); await wait(0.8)
	ok("aiming he backs off slowly", pl.speed < 2.8 and f.back, "%.1f" % pl.speed)
	f.holster(); hud.joy = Vector2(0, 1); await wait(1.2)
	ok("gun away: he walks as before", absf(pl.speed - 5.5) < 0.4 and f.aim_k == 0.0, "%.2f" % pl.speed)
	hud.joy = Vector2.ZERO
	# ناس السوق الواقفين
	main.walkers.set_process(true)
	put(Vector2(-916, 1560)); await wait(0.6); f.next(); await wait(0.8); f._find_still()
	var st := f.targets().filter(func(e: Array) -> bool: return e[0] is Gunfight.Still)
	ok("the people standing in the market count too", st.size() > 3, str(st.size()))
	if st.size() > 0:
		var s: Gunfight.Still = st[0][0]
		f._strike(s, 99.0, Vector3(0, 0, -1))
		ok("one of them falls and his place empties", f.bodies.size() == 1 and not f._alive(s))

func fight() -> void:
	give("rifle"); life.add(1000 - life.money(), "شغل")
	put(Gunfight.CAMP + Vector2(0, 170)); await wait(0.2)
	f.start_trial(); ok("the line leads there", hud.guide.dest.distance_to(Gunfight.CAMP) < 30.0)
	await wait(0.3); ok("nobody yet from afar", f.bandits.is_empty())
	put(Gunfight.CAMP + Vector2(0, 30)); await wait(1.0)
	ok("three bandits wait", f.bandits.size() == Gunfight.GANG and f.trial == "on", str(f.bandits.size()))
	f.next(); await wait(0.8)
	var t0 := Time.get_ticks_msec()
	while life.arms.hp() > 92.9 and Time.get_ticks_msec() - t0 < 25000: await get_tree().process_frame
	ok("they see you and hit you", life.arms.hp() < 100.0, "hp %.0f after %.1f s" % [life.arms.hp(), (Time.get_ticks_msec() - t0) / 1000.0])
	ok("not underground or flying", f.bandits.all(func(b: Bandit) -> bool: return absf(b.position.y - WorldData.get_height(b.position.x, b.position.z)) < 0.05))
	var b := f.bandits[0]
	f._strike(b, 60.0, Vector3(0, 0, -1)); ok("a bandit takes more than one", f.bandits.has(b))
	f._strike(b, 60.0, Vector3(0, 0, -1)); ok("then falls", not f.bandits.has(b) and f.left == 2)
	# الموت
	life.arms.st()["hp"] = 5.0; f.hurt_player(7.0, pl.pos + Vector3(0, 0, -9))
	ok("no blood left: he falls", f.dead and pl.fallen and not f.drawn)
	await wait(1.2); ok("he lies down", pl.human.basis.y.y < 0.4, "%.2f" % pl.human.basis.y.y)
	t0 = Time.get_ticks_msec()
	while f.dead and Time.get_ticks_msec() - t0 < 12000: await get_tree().process_frame
	await wait(0.5)
	var care := Arms.care(Gunfight.CAMP)
	ok("he wakes at the nearest place of care", not pl.fallen and Vector2(pl.pos.x, pl.pos.z).distance_to(Vector2(care["x"], care["z"])) < 80.0, "%s %.0f m" % [care["name"], Vector2(pl.pos.x, pl.pos.z).distance_to(Vector2(care["x"], care["z"]))])
	ok("well again, and the care is paid", life.arms.hp() == 100.0 and life.money() == 1000 - Arms.CARE, str(life.money()))
	ok("the bandits are gone", f.bandits.is_empty() and f.trial == "")
	ok("standing up straight", pl.human.basis.y.y > 0.99)
	while hud.rest.visible: await get_tree().process_frame
	hud.joy = Vector2(0, 1); await wait(0.8); ok("and can walk", pl.speed > 2.0, "%.1f" % pl.speed)
