extends Node
## اختبار الحفظ: godot --headless --path game res://scripts/core/save_test.tscn -- --savetest
## بيستعمل ملف براهو (user://save_test.json) والحفظة الحقيقية ما بتتلمس.

const P := "user://save_test.json"
var fails := 0
var main: Node
var pl: Player
var herd: Herd
var guide: NavGuide

func ok(name_s: String, cond: bool, extra := "") -> void:
	print(("PASS  " if cond else "FAIL  ") + name_s + ("" if extra == "" else "   (" + extra + ")"))
	if not cond: fails += 1

func put(p: String, text: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(text); f.close()

func wipe() -> void:
	for e: String in ["", ".bak", ".tmp"]:
		for n in range(1, SaveGame.SLOTS + 1):
			if FileAccess.file_exists(SaveGame.file_path(n) + e): DirAccess.remove_absolute(SaveGame.file_path(n) + e)

func mine() -> Array[Camel]: return SaveGame._owned(herd, "player")

func scramble() -> void:
	if pl.ride: pl.mount_t = 0.0; pl.toggle_mount()
	pl.pos = Vector3(100, 0, 100); pl.heading = 0.1; pl.yaw = 0.2; pl.pitch = 1.0; pl.dist = 4.0
	for c in mine(): c.position = Vector3(5, 0, 5); c.home = Vector3(6, 0, 6); c.range_r = 3.0; c.rotation.y = 0.0
	guide.clear()
	SaveGame.new_game()

func stamp(p: String) -> String:
	return "%d %s" % [FileAccess.get_modified_time(p), FileAccess.get_md5(p)] if FileAccess.file_exists(p) else "none"

func near(a: float, b: float) -> bool: return absf(a - b) < 0.01

func _ready() -> void:
	if DebugShot.args.is_empty(): DebugShot.args["savetest"] = "1"
	get_tree().create_timer(80.0).timeout.connect(func() -> void: print("SAVETEST TIMEOUT"); get_tree().quit(2))
	var real := stamp(SaveGame.DEFAULT_PATH)
	ok("real path blocked in tests", SaveGame._blocked() and not SaveGame.exists())
	SaveGame.path = P
	wipe()
	ok("no save: exists/read/summary empty", not SaveGame.exists() and SaveGame.read().is_empty() and SaveGame.summary().is_empty())
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	await get_tree().process_frame
	pl = main.player; herd = main.herd; guide = main.hud.guide
	var total := herd.camels.size()
	var auto := SaveGame.start_autosave(main)
	ok("autosave does nothing on the start screen", not auto.save() and not FileAccess.file_exists(P))
	main.hud.start_game()

	# --- على الأقدام
	SaveGame.new_game(); SaveGame.play_time = 3725.0
	var spot := pl._free_near(Vector2(WorldData.market["x"], WorldData.market["z"]), 0.6)
	main.world.load_around(spot); pl.place_at(spot.x, spot.y)
	pl.heading = 1.25; pl.yaw = 9.0; pl.pitch = 0.5; pl.dist = 9.0
	var cs := mine()
	for i in cs.size():
		cs[i].position = Vector3(spot.x + 5 + i * 3, 0, spot.y + 7); cs[i].home = Vector3(spot.x + i, 0, spot.y - i)
		cs[i].range_r = 2.0 + i; cs[i].rotation.y = 0.3 * i
	var dst: Vector2 = WorldData.start_places()[-1]["pos"]
	guide.set_dest(dst, "وجهة التجربة")
	var st := SaveGame.capture(pl, guide, {"money": 12.5, "missions": {"a": [1, "x"]}})
	ok("write", SaveGame.write(st))
	scramble()
	ok("restore", SaveGame.restore(main, SaveGame.read()))
	ok("player position", near(pl.pos.x, spot.x) and near(pl.pos.z, spot.y) and near(pl.pos.y, WorldData.get_height(spot.x, spot.y)))
	ok("heading, camera", near(pl.heading, 1.25) and near(angle_difference(pl.yaw, 9.0), 0) and near(pl.pitch, 0.5) and near(pl.dist, 9.0))
	ok("camera behind player", pl.cam.position.distance_to(pl.pos) < 12.0)
	var good := cs.size() > 1
	for i in cs.size():
		good = good and near(cs[i].position.x, spot.x + 5 + i * 3) and near(cs[i].position.z, spot.y + 7) \
			and near(cs[i].home.x, spot.x + i) and near(cs[i].home.z, spot.y - i) and near(cs[i].range_r, 2.0 + i) and near(cs[i].rotation.y, 0.3 * i)
	ok("camels position/home/range", good, "%d camels" % cs.size())
	ok("destination", guide.has_dest and guide.dest.distance_to(dst) < 0.1 and guide.dest_name == "وجهة التجربة" and guide.route.size() > 1)
	ok("play time, not riding", near(SaveGame.play_time, 3725.0) and pl.ride == null)
	var sm := SaveGame.summary()
	ok("summary", sm["place"] == WorldData.market["name"] and near(sm["play_time"], 3725.0) and sm["date"].length() == 16 and sm["camels"] == cs.size(), str(sm))
	# --- مفاتيح ما معروفة
	var raw := SaveGame.read()
	raw["thirst"] = 0.4; raw["player"]["coat"] = "blue"; raw["camels"][1]["hunger"] = 7
	SaveGame.restore(main, raw); SaveGame.write(SaveGame.capture(pl, guide))
	raw = SaveGame.read()
	ok("unknown keys kept", raw["money"] == 12.5 and raw["missions"]["a"][1] == "x" and raw["thirst"] == 0.4 and raw["player"]["coat"] == "blue" and raw["camels"][1]["hunger"] == 7.0)
	SaveGame.new_game()
	ok("new_game drops them", not SaveGame.capture(pl, guide).has("money"))

	# --- راكب
	var c1: Camel = null
	for c in cs: if c.rideable and c != cs[0]: c1 = c; break
	guide.clear(); pl.near_camel = c1; pl.mount_t = 0.0; pl.toggle_mount()
	pl.pos = c1.position; pl.heading = 2.0
	SaveGame.write(SaveGame.capture(pl, guide)); scramble()
	SaveGame.restore(main, SaveGame.read())
	ok("riding the same camel", pl.ride == c1 and c1.ridden and near(c1.position.x, pl.pos.x) and near(c1.position.z, pl.pos.z) and near(c1.rotation.y, 2.0))
	ok("no destination restored as none", not guide.has_dest)
	SaveGame.restore(main, SaveGame.read())
	var ridden := 0
	for c in herd.camels: if c.ridden: ridden += 1
	ok("restore while riding: one camel ridden", ridden == 1 and pl.ride == c1)
	for i in 5: await get_tree().process_frame
	ok("frames after riding restore", pl.ride == c1 and pl.human.position.distance_to(c1.position) < 4.0)
	var camp_c: Camel = null
	for c in herd.camels: if c.owner_id != "player" and c.rideable: camp_c = c
	if camp_c:
		pl.mount_t = 0.0; pl.toggle_mount(); pl.near_camel = camp_c; pl.mount_t = 0.0; pl.toggle_mount(); pl.pos = camp_c.position
		var cst := SaveGame.capture(pl, guide); scramble(); SaveGame.restore(main, cst)
		ok("riding a camp camel", pl.ride == camp_c)

	# --- ملفات خربانة
	var base := SaveGame.read()
	base["money"] = 1.0; SaveGame.write(base); base["money"] = 2.0; SaveGame.write(base)
	var full := FileAccess.get_file_as_string(P)
	ok("backup is the previous save", SaveGame._load(P + ".bak").get("money") == 1.0 and SaveGame.read()["money"] == 2.0)
	for t: String in ["", "{", "[]", "null", "garbage \u0001", full.left(full.length() / 2), "{\"version\":1}", "{\"version\":\"x\",\"player\":{\"x\":1,\"z\":1}}", "{\"version\":1,\"player\":{\"x\":\"5\",\"z\":1e999}}", "[".repeat(5000)]:
		put(P, t)
		ok("bad main → backup: " + t.left(12).c_escape(), SaveGame.read().get("money") == 1.0)
	base["money"] = 3.0; SaveGame.write(base)
	ok("corrupt main never replaces good backup", SaveGame._load(P + ".bak").get("money") == 1.0 and SaveGame.read()["money"] == 3.0)
	DirAccess.remove_absolute(P)
	ok("main missing → backup", SaveGame.read().get("money") == 1.0)
	put(P, "xx"); put(P + ".bak", full.left(40))
	var before := pl.pos
	ok("both corrupt = no save", not SaveGame.exists() and SaveGame.summary().is_empty() and not SaveGame.restore(main, SaveGame.read()) and pl.pos == before)
	ok("can save again after both corrupt", SaveGame.write(base) and SaveGame.exists())

	# --- قيم غلط
	var bad := SaveGame.read()
	bad["player"]["x"] = NAN
	ok("NaN position refused", not SaveGame.write(bad) and SaveGame.read()["money"] == 3.0 and not SaveGame.restore(main, bad))
	bad = SaveGame.read(); bad["fatigue"] = NAN; bad["list"] = [INF]
	ok("NaN elsewhere removed", SaveGame.write(bad) and not SaveGame.read().has("fatigue") and SaveGame.exists())
	bad = {"version": 1, "play_time": "long", "place": 5, "saved_at": [], "character": 3, "start": {}, "dest": {"x": "a", "z": 2},
		"camels": [5, null, {"n": -1, "x": 0, "z": 0}, {"n": 9999, "x": 0, "z": 0}, {"n": "0"}, {"n": 0, "x": NAN, "z": 1, "home_x": 1e30, "home_z": -1e30, "range": INF, "ry": "q"}],
		"player": {"x": 1e30, "z": -1e30, "heading": NAN, "yaw": "n", "pitch": 99, "dist": -5, "riding": {"owner": 4, "n": 1}}}
	put(P, JSON.stringify(SaveGame._clean(bad)))
	ok("wrong types: summary", not SaveGame.summary().is_empty())
	var r := SaveGame.restore(main, bad)
	ok("wrong types: restored safely, clamped to world", r and WorldData.in_bounds(pl.pos.x, pl.pos.z) and pl.pos.is_finite() and is_finite(pl.heading) and is_finite(pl.yaw) and pl.pitch <= 1.2 and pl.dist >= 3.5 and pl.cam.position.is_finite() and pl.ride == null and not guide.has_dest)
	good = true
	for c in herd.camels: good = good and c.position.is_finite() and c.home.is_finite() and is_finite(c.range_r) and WorldData.in_bounds(c.home.x, c.home.z)
	ok("camels finite, count unchanged", good and herd.camels.size() == total and mine().size() == cs.size(), "%d" % total)
	bad = SaveGame.capture(pl, guide); bad["camels"] = "none"; bad["player"]["riding"] = {"owner": "player", "n": 500}
	ok("no camels list / missing mount", SaveGame.restore(main, bad) and pl.ride == null and herd.camels.size() == total)
	# --- جوه حيطة
	main.world.load_around(spot)
	var wall := Vector2.INF
	for k: Vector2i in Collision.grid:
		for col: Collision.Col in Collision.grid[k]:
			var w := Vector2(col.x, col.z)
			if col.box and w.distance_to(spot) < 150.0 and Collision.collide(Vector3(w.x, 0, w.y), 0.3).distance_to(Vector3(w.x, 0, w.y)) > 0.1: wall = w
	base["player"]["x"] = wall.x; base["player"]["z"] = wall.y; base["player"]["riding"] = null
	SaveGame.restore(main, base)
	ok("inside a wall → free spot", wall.is_finite() and Collision.collide(Vector3(pl.pos.x, 0, pl.pos.z), 0.4).distance_to(Vector3(pl.pos.x, 0, pl.pos.z)) < 0.01 and Vector2(pl.pos.x, pl.pos.z).distance_to(wall) < 90.0, "%.1f m" % Vector2(pl.pos.x, pl.pos.z).distance_to(wall))

	# --- الحفظ التلقائي
	wipe()
	auto.every = 0.3
	var n0 := auto.saves
	var worst := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000:
		await get_tree().process_frame
		worst = maxi(worst, auto.last_usec)
	SaveGame.flush()
	ok("autosave by time", auto.saves - n0 > 3 and SaveGame.exists(), "%d saves, worst main-thread cost %.2f ms" % [auto.saves - n0, worst / 1000.0])
	auto.every = 999.0
	for what: int in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		wipe(); auto.notification(what)
		ok("save on notification %d" % what, SaveGame.exists(), "%.2f ms" % (auto.last_usec / 1000.0))
	var sum := 0
	worst = 0
	for i in 30:
		var a := Time.get_ticks_usec()
		SaveGame.write(st)
		var u := Time.get_ticks_usec() - a
		sum += u; worst = maxi(worst, u)
	print("TIME sync write avg %.2f ms, worst %.2f ms, %d bytes" % [sum / 30000.0, worst / 1000.0, FileAccess.get_file_as_bytes(P).size()])
	var r0 := Time.get_ticks_usec()
	SaveGame.read()
	var r1 := Time.get_ticks_usec()
	SaveGame.restore(main, st)
	print("TIME read %.2f ms, restore %.0f ms" % [(r1 - r0) / 1000.0, (Time.get_ticks_usec() - r1) / 1000.0])
	# --- كل رحلة في خانتها
	wipe()
	ok("slot files: 1 is the old save file", SaveGame.file_path(1) == P and SaveGame.file_path(2) == "user://save_test_2.json" and SaveGame.file_path(4) == "user://save_test_4.json")
	ok("all slots empty", SaveGame.journeys().size() == SaveGame.SLOTS and SaveGame.journeys().all(func(j: Dictionary) -> bool: return j.is_empty()))
	var places := WorldData.start_places()
	auto.every = 999.0
	for n in [1, 2, 3]:                              # 3 رحلات بحالات مختلفة، بالحفظ التلقائي نفسو
		SaveGame.slot = n; SaveGame.new_game(); main.life.d()["money"] = 100; main.life.add(n * 1000, "فحص")
		pl.set_hero("young_man" if n == 2 else "shepherd")
		main.world.load_around(places[n]["pos"]); pl.start_at(places[n]); SaveGame.play_time = n * 600.0
		ok("slot %d saved" % n, auto.save())
	var js := SaveGame.journeys()
	ok("each journey keeps its own", js[0]["money"] == 1100 and js[1]["money"] == 2100 and js[2]["money"] == 3100 and js[1]["character"] == "young_man" and js[0]["character"] == "shepherd" and js[3].is_empty() \
		and near(js[0]["play_time"], 600.0) and near(js[2]["play_time"], 1800.0) and js[1]["slot"] == 2, str(js.map(func(j: Dictionary) -> Variant: return j.get("money"))))
	var sums := [stamp(P), stamp(SaveGame.file_path(3))]
	SaveGame.slot = 2
	ok("restore slot 2", SaveGame.restore(main, SaveGame.read()) and main.life.money() == 2100 and pl.hero == "young_man" and Vector2(pl.pos.x, pl.pos.z).distance_to(places[2]["pos"]) < 90.0)
	main.life.add(50, "فحص"); auto.save(); SaveGame.write_async(SaveGame.capture(pl, guide)); SaveGame.slot = 1; SaveGame.flush()
	ok("playing slot 2 never touches the others", SaveGame.summary(2)["money"] == 2150 and sums == [stamp(P), stamp(SaveGame.file_path(3))])
	put(SaveGame.file_path(2), "xx")
	ok("a corrupt slot uses its own backup", SaveGame.summary(2)["money"] == 2150 and SaveGame.summary(1)["money"] == 1100)
	ok("erase one journey only", SaveGame.erase(2) and SaveGame.summary(2).is_empty() and not FileAccess.file_exists(SaveGame.file_path(2) + ".bak") and sums == [stamp(P), stamp(SaveGame.file_path(3))])
	SaveGame.path = SaveGame.DEFAULT_PATH
	SaveGame.slot = 2
	ok("other real slots blocked in tests too", SaveGame._blocked() and not SaveGame.erase(1) and not SaveGame.write(st))
	SaveGame.slot = 1
	ok("real save untouched", not auto.save() and not SaveGame.write(st) and stamp(SaveGame.DEFAULT_PATH) == real, real)
	SaveGame.path = P
	wipe()
	print("SAVETEST DONE fails=%d" % fails)
	get_tree().quit(1 if fails else 0)
