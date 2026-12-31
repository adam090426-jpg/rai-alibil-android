class_name SaveGame
extends RefCounted
## حفظ اللعبة (كلو static). كل رحلة في خانة براها، ملف JSON واحد لكل خانة ومعاهو نسخة احتياط .bak:
##   الخانة 1 = user://save.json (نفس ملف النسخ القديمة، عشان رحلة زمان ما تضيع) ، 2 = save_2.json ، 3 = save_3.json ...
##   slot = الخانة الشغالة. شاشة البداية بس البتغيّرها (قبل begin/resume)، والحفظ التلقائي بيكتب فيها هي وبس.
##   capture (من اللعبة) → write (للملف) ... read (من الملف) → restore (في اللعبة)
## أي مفتاح ما بنعرفو (جوع، عطش، قروش، مهمات) بيفضل زي ما هو لما نحفظ تاني: شوف session.
## في الاختبارات (DebugShot.args ما فاضية) الملف الحقيقي ما بيتقري ولا بيتكتب: غيّر path أو استعمل --savepath=user://x.json

const VERSION := 1
const DEFAULT_PATH := "user://save.json"
const MAX_BYTES := 4000000
const EVERY := 30.0

const SLOTS := 4                         # كم رحلة بتتحفظ

static var path := DEFAULT_PATH         # ملف الخانة 1، والباقيات اسمهن منو
static var slot := 1
static var play_time := 0.0             # ثواني اللعب
## آخر حالة اترجعت أو اتحفظت: منها بنشيل المفاتيح الزيادة. للجديد: SaveGame.session["money"] = 5 بيتحفظ براهو
static var session := {}
static var _task := -1

# ------------------------------------------------------------------ الملف
static func _base() -> String: return str(DebugShot.args.get("savepath", path))
static func file_path(n := slot) -> String: return _base() if n <= 1 else "%s_%d.json" % [_base().trim_suffix(".json"), n]

## اختبار شغال والمسار هو الحقيقي: ما نلمسو
static func _blocked() -> bool: return not DebugShot.args.is_empty() and _base() == DEFAULT_PATH

static func exists(n := slot) -> bool: return not read(n).is_empty()

## الحفظة السليمة: الملف الأساسي، ولو خربان الاحتياط، ولو الاتنين خربانين {}
static func read(n := slot) -> Dictionary:
	if _blocked(): return {}
	flush()
	var s := _load(file_path(n))
	return s if not s.is_empty() else _load(file_path(n) + ".bak")

## مسح رحلة (بعد ما اللاعب يأكّد). ملفات الخانة دي بس
static func erase(n: int) -> bool:
	if _blocked(): return false
	flush()
	var ok := true
	for x: String in [".tmp", ".bak", ""]:          # الأساسي آخر حاجة: لو وقفت في النص الرحلة لسه موجودة
		if FileAccess.file_exists(file_path(n) + x): ok = DirAccess.remove_absolute(file_path(n) + x) == OK and ok
	return ok

## يكتب فوراً (وبينتظر). false = ما اتكتب، والحفظة القديمة زي ما هي
static func write(state: Dictionary) -> bool:
	if _blocked() or not _valid(state): return false
	flush()
	return _put(file_path(), _text(state))

## نفس الشي لكن الكتابة في القرص في خيط تاني (للحفظ التلقائي وسط اللعب)
static func write_async(state: Dictionary) -> bool:
	if _blocked() or not _valid(state): return false
	if _task >= 0 and not WorkerThreadPool.is_task_completed(_task): return false
	flush()
	_task = WorkerThreadPool.add_task(_put.bind(file_path(), _text(state)))
	return true

## ينتظر لو في كتابة شغالة
static func flush() -> void:
	if _task < 0: return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1

static func _text(state: Dictionary) -> String:
	var s: Dictionary = _clean(state)
	s["version"] = maxi(VERSION, int(_num(s.get("version"), VERSION)))
	return JSON.stringify(s, "\t")

## ملف مؤقت ← نتأكد ← القديم السليم يبقى احتياط ← المؤقت يبقى الأساسي. في أي لحظة لو التلفون قفل في حفظة سليمة.
static func _put(to: String, text: String) -> bool:
	var tmp := to + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return false
	var ok := f.store_string(text)
	f.flush()
	ok = ok and f.get_error() == OK
	f.close()
	if not ok or _load(tmp).is_empty(): return false
	if not _load(to).is_empty() and DirAccess.rename_absolute(to, to + ".bak") != OK: return false
	return DirAccess.rename_absolute(tmp, to) == OK

static func _load(p: String) -> Dictionary:
	if not FileAccess.file_exists(p): return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES: return {}
	var b := f.get_buffer(f.get_length())
	if b.has(0): return {}                          # ملف نصو أصفار (التلفون قفل وسط الكتابة)
	var j := JSON.new()                             # parse هنا ما بيطبع خطأ
	if j.parse(b.get_string_from_utf8()) != OK or not j.data is Dictionary: return {}
	var s: Dictionary = j.data
	return s if _valid(s) else {}

static func _valid(s: Dictionary) -> bool:
	var p: Dictionary = _dict(s.get("player"))
	return _is_num(s.get("version")) and float(s["version"]) >= 1.0 and _is_num(p.get("x")) and _is_num(p.get("z"))

## JSON ما بيعرف NaN/INF: بنشيلهم
static func _clean(v: Variant) -> Variant:
	if v is Dictionary:
		var d := {}
		for k: Variant in v:
			if not v[k] is float or is_finite(v[k]): d[k] = _clean(v[k])
		return d
	if v is Array:
		var a := []
		for e: Variant in v: a.append(_clean(e))
		return a
	if v is float and not is_finite(v): return null
	return v

static func _is_num(v: Variant) -> bool: return (v is float or v is int) and is_finite(float(v))
static func _num(v: Variant, def: float) -> float: return float(v) if _is_num(v) else def
static func _dict(v: Variant) -> Dictionary: return v if v is Dictionary else {}
static func _str(v: Variant) -> String: return v if v is String else ""
static func _r(v: float) -> float: return snappedf(v, 0.001)

# ------------------------------------------------------------------ لزرار «كمّل»
## كل الخانات بالترتيب (الخانة 1 أول)، والفاضية {}
static func journeys() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n in range(1, SLOTS + 1): out.append(summary(n))
	return out

## {} لو ما في حفظة. غير كده: slot, place, play_time (ث), play_text, date, unix, character, start, camels, money (-1 = ما معروفة), riding
static func summary(n := slot) -> Dictionary:
	var s := read(n)
	if s.is_empty(): return {}
	var p := _dict(s.get("player"))
	var t := maxf(0.0, _num(s.get("play_time"), 0.0))
	var m := int(minf(t, 3.6e8) / 60.0)
	var cams: Variant = s.get("camels")
	return {
		"slot": n, "unix": _num(s.get("saved_unix"), 0.0), "money": int(_num(_dict(s.get("life")).get("money"), -1.0)),
		"place": _str(s.get("place")), "play_time": t,
		"play_text": "%d د" % m if m < 60 else "%d س %d د" % [m / 60, m % 60],
		"date": _str(s.get("saved_at")).left(16), "character": _str(s.get("character")), "start": _str(s.get("start")),
		"camels": (cams as Array).size() if cams is Array else 0, "riding": p.get("riding") is Dictionary,
	}

# ------------------------------------------------------------------ من اللعبة
## رحلة جديدة: ننسى المفاتيح الزيادة ووقت اللعب (الملف ما بيتمسح، بيتكتب فوقو مع أول حفظ)
static func new_game() -> void:
	session = {}
	play_time = 0.0
	WorldClock.new_game()

## إبل المالك بالترتيب. رقم الجمل = ترتيبو هنا (Herd.spawn بينزّلهم بنفس الترتيب كل مرة)
static func _owned(herd: Herd, owner: String) -> Array[Camel]:
	var out: Array[Camel] = []
	for c in herd.camels: if c.owner_id == owner: out.append(c)
	return out

static func capture(player: Player, guide: NavGuide, extra := {}) -> Dictionary:
	var s := session.duplicate(true)
	s["version"] = maxi(VERSION, int(_num(s.get("version"), VERSION)))
	s["saved_at"] = Time.get_datetime_string_from_system(false, true)
	s["saved_unix"] = int(Time.get_unix_time_from_system())
	s["play_time"] = _r(play_time)
	s["place"] = WorldData.place_name(player.pos.x, player.pos.z)
	if player.hud:
		s["character"] = player.hero
		s["start"] = _str(_dict(player.hud.menu.place).get("id"))
	var p := _dict(s.get("player"))
	p.merge({"x": _r(player.pos.x), "z": _r(player.pos.z), "heading": _r(wrapf(player.heading, -PI, PI)),
		"yaw": _r(wrapf(player.yaw, -PI, PI)), "pitch": _r(player.pitch), "dist": _r(player.dist), "riding": null}, true)
	if player.ride:
		p["riding"] = {"owner": player.ride.owner_id, "n": _owned(player.herd, player.ride.owner_id).find(player.ride)}
	s["player"] = p
	s["clock"] = _r(WorldClock.t)
	s["day_len"] = WorldClock.day_len; s["clock_lag"] = _r(WorldClock.lag)      # سرعة الوقت الاختارها اللاعب
	s["moto"] = {"x": _r(player.moto.position.x), "z": _r(player.moto.position.z), "ry": _r(wrapf(player.moto.heading(), -PI, PI)), "on": player.on_moto and player.veh == player.moto}
	var cars := {}
	for f in player.fleet: if f != player.moto: cars[f.kind] = {"x": _r(f.position.x), "z": _r(f.position.z), "ry": _r(wrapf(f.heading(), -PI, PI)), "on": player.on_moto and player.veh == f}
	s["cars"] = cars
	var old := {}                                  # المفاتيح الزيادة لكل جمل (جوع، اسم...)
	if s.get("camels") is Array:
		for e: Variant in s["camels"]: if e is Dictionary and _is_num(e.get("n")): old[int(e.get("id", e["n"]))] = e      # id من 0.1.9: الترتيب بيتغيّر مع البيع
	var list := []
	var mine := _owned(player.herd, "player")
	for i in mine.size():
		var c := mine[i]
		var d := _dict(old.get(c.uid if c.uid >= 0 else i))
		d.merge({"n": i, "id": c.uid, "x": _r(c.position.x), "z": _r(c.position.z), "ry": _r(wrapf(c.rotation.y, -PI, PI)),
			"home_x": _r(c.home.x), "home_z": _r(c.home.z), "range": _r(c.range_r)}, true)
		list.append(d)
	s["camels"] = list
	s["dest"] = {"x": _r(guide.dest.x), "z": _r(guide.dest.y), "name": guide.dest_name} if guide and guide.has_dest else null
	s.merge(extra, true)
	session = s.duplicate(true)
	return s

# ------------------------------------------------------------------ للعبة
## main: عقدة main.gd بعد ما العالم يجهز. false = الحالة ما نافعة وما غيّرنا أي شي.
## بعدها نادي hud.start_game()
static func restore(main: Node, state: Dictionary) -> bool:
	if not _valid(state): return false
	var player: Player = main.player
	var herd: Herd = main.herd
	var guide: NavGuide = main.hud.guide
	var menu: FrontMenu = main.hud.menu
	session = state.duplicate(true)
	play_time = maxf(0.0, _num(state.get("play_time"), 0.0))
	WorldClock.set_day(int(_num(state.get("day_len"), WorldClock.DAY_USUAL))); WorldClock.lag = clampf(_num(state.get("clock_lag"), 0.0), 0.0, 1e7)
	WorldClock.set_t(_num(state.get("clock"), WorldClock.START_T))          # الحفظات القديمة: من صباح الخريف
	for i in FrontMenu.CHARACTERS.size():
		var id: String = FrontMenu.CHARACTERS[i]["id"]
		if id != "" and id == _str(state.get("character")): menu.character = i
	for pl: Dictionary in WorldData.start_places(): if pl["id"] == _str(state.get("start")): menu.place = pl
	if player.on_moto: player._leave_moto()
	if player.ride:                                # لو راكب هسه: ينزل
		player.ride.ridden = false; player.ride = null
	player.set_hero(FrontMenu.CHARACTERS[menu.character]["id"])
	player.ride_speed = 0.0; player.speed = 0.0; player.vy = 0.0; player.on_ground = true
	player.ride_k = 0.0; player.mount_t = 0.0; player._mt_t = 1.0; player.near_camel = null
	# الراعي
	var p := _dict(state["player"])
	var at := _play(p["x"], p["z"])
	main.world.load_around(at)
	var v := Vector3(at.x, 0, at.y)
	if Collision.collide(v, 0.3).distance_to(v) > 0.01:            # جوه حيطة
		at = player._free_near(at, 0.6)
		main.world.load_around(at)
	# الإبل (المافي منها في العالم بنتجاهلو، وما بنزيد ولا بننقص)
	herd.stop_calls(); herd.end_drive(); herd.end_water(); herd.drank.clear()
	if main.get("life") != null: main.life.buddy.sync()
	if main.get("life") != null: main.life.book.sync(); main.life.search.sync()             # البيع والشرا: نفس الإبل ونفس الترتيب وقت الحفظ
	var mine := _owned(herd, "player")
	if state.get("camels") is Array:
		for e: Variant in state["camels"]:
			if not e is Dictionary: continue
			var c := _pick(mine, e.get("n"))
			if c == null: continue
			if _is_num(e.get("x")) and _is_num(e.get("z")): _put_camel(c, _play(e["x"], e["z"]))
			if _is_num(e.get("home_x")) and _is_num(e.get("home_z")):
				var h := _play(e["home_x"], e["home_z"])
				c.home = Vector3(h.x, 0, h.y)
			c.rotation.y = wrapf(_num(e.get("ry"), c.rotation.y), -PI, PI)
			c.range_r = clampf(_num(e.get("range"), c.range_r), 0.5, 200.0)
			c.target = null; c.wait = randf_range(1, 6)
	player.place_at(at.x, at.y)
	player.heading = wrapf(_num(p.get("heading"), PI), -PI, PI)
	player.yaw = wrapf(_num(p.get("yaw"), player.heading + PI), -PI, PI)
	player.pitch = clampf(_num(p.get("pitch"), 0.24), -0.15, 1.2)
	player.dist = clampf(_num(p.get("dist"), 7.5), 3.5, 16.0)
	player.human.rotation.y = player.heading
	# راكب
	var r := _dict(p.get("riding"))
	var mount := _pick(_owned(herd, _str(r.get("owner"))), r.get("n"))
	if mount and mount.rideable:
		_put_camel(mount, at)
		mount.rotation.y = player.heading
		player.near_camel = mount
		player.toggle_mount()
		player.near_camel = null
		player.mount_t = 0.0; player._mt_t = 1.0; player.ride_k = 1.0      # راكب من الأول، من غير نطّة
	# الموتر: مكانو المحفوظ، والحفظات القديمة ما فيها موتر فبنختّو جنب الراعي
	var mo := _dict(state.get("moto"))
	if _is_num(mo.get("x")) and _is_num(mo.get("z")):
		player.moto.place(_play(mo["x"], mo["z"]), wrapf(_num(mo.get("ry"), 0.0), -PI, PI))
		if mo.get("on") is bool and mo["on"] and player.ride == null:
			player.moto.place(at, player.heading); player.veh = player.moto
			player.near_moto = true
			player.toggle_mount()
			player.mount_t = 0.0; player._mt_t = 1.0; player.ride_k = 1.0
	else: player.park_moto(at, player.heading)
	# العربيات. الحفظات القديمة ما فيها: اللاندكروزر بتجي جنبو
	var cars := _dict(state.get("cars"))
	for k: String in Car.SPECS:
		var c := _dict(cars.get(k))
		if not _is_num(c.get("x")) or not _is_num(c.get("z")):
			if k == "cruiser": player.park_car(k, at)
			else: player.drop_car(k)
			continue
		var f := player.give_car(k, _play(c["x"], c["z"]), wrapf(_num(c.get("ry"), 0.0), -PI, PI))
		if c.get("on") is bool and c["on"] and player.ride == null and not player.on_moto:
			f.place(at, player.heading)
			player.veh = f; player.near_moto = true; player.toggle_mount()
			player.mount_t = 0.0; player._mt_t = 1.0; player.ride_k = 1.0
	if main.get("life") != null: main.life.homes.refresh()
	# الكاميرا وراهو طوالي (ما تطير من بعيد)
	var d := player.dist * (1.45 if player.ride else 1.0)
	var cp := player.pos + Vector3(sin(player.yaw) * cos(player.pitch) * d, (3.0 if player.ride else 1.6) + sin(player.pitch) * d, cos(player.yaw) * cos(player.pitch) * d)
	cp = WorldData.clamp_cam(cp)
	cp.y = maxf(cp.y, WorldData.get_height(cp.x, cp.z) + 0.7)
	player.cam.position = cp
	# الوجهة
	var dest := _dict(state.get("dest"))
	if _is_num(dest.get("x")) and _is_num(dest.get("z")):
		var q := _play(dest["x"], dest["z"])
		var title := _str(dest.get("name"))
		guide.set_dest(q, title if title != "" else WorldData.place_name(q.x, q.y))
	else: guide.clear()
	return true

static func _play(x: Variant, z: Variant) -> Vector2:
	var c := WorldData.clamp_play(Vector3(float(x), 0, float(z)))
	return Vector2(c.x, c.z)

static func _pick(list: Array[Camel], n: Variant) -> Camel:
	if not _is_num(n) or float(n) < 0.0 or float(n) >= list.size(): return null
	return list[int(n)]

## الارتفاع بس لو أرض المكان محسوبة (الباقي Herd بيظبطو لما اللاعب يقرّب)
static func _put_camel(c: Camel, q: Vector2) -> void:
	var y := WorldData.get_height(q.x, q.y) if WorldData.tiles.has(WorldData.tile_key(q.x, q.y)) else 0.0
	c.position = Vector3(q.x, y, q.y)

# ------------------------------------------------------------------ الحفظ التلقائي
static func start_autosave(main: Node) -> AutoSaver:
	var a := AutoSaver.new()
	a.main = main
	main.add_child(a)
	return a

class AutoSaver extends Node:
	var main: Node
	var every := EVERY
	var last_usec := 0                     # تكلفة آخر حفظ على الخيط الأساسي
	var saves := 0
	var _t := 0.0

	func _playing() -> bool: return main.player != null and main.hud != null and main.hud.started

	func _process(dt: float) -> void:
		if not _playing(): return
		SaveGame.play_time += minf(dt, 1.0)
		_t += dt
		if _t >= every: save(false)

	## now = بننتظر الكتابة (التطبيق ممكن يقفل في أي لحظة)
	func save(now := true) -> bool:
		if not _playing() or SaveGame._blocked(): return false
		_t = 0.0
		var t0 := Time.get_ticks_usec()
		var s := SaveGame.capture(main.player, main.hud.guide)
		var ok := SaveGame.write(s) if now else SaveGame.write_async(s)
		last_usec = Time.get_ticks_usec() - t0
		if ok: saves += 1
		else: push_warning("autosave failed")
		return ok

	func _notification(what: int) -> void:
		match what:
			NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST:
				if main: save()
			NOTIFICATION_EXIT_TREE: SaveGame.flush()
