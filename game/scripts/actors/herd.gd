class_name Herd
extends Node3D
## كل الحيوانات: إبل الفرقان (فيها إبل الراعي) وغنم الحِلَل. كل حيوان بيتجول حول «بيته».
## لاحقاً: هنا بنضيف الجوع والعطش والمرض والولادة وعدّ القطيع.

var camels: Array[Camel] = []
var goats: Array = []   # [{node, home, range, speed, wait, target, bob}]
var R := RandomNumberGenerator.new()

## الفرقان للحركة: النار والمراح والأكواخ (نفس الأرقام في world_builder._build_camps)
var _camps: Array[Dictionary] = []
var _t := -99.0
var _beat := 0                        # المواعيد بنشوفها كل 15 فريم بس
const FAR := 200.0                    # أبعد من كده ما بنحرّكهم، ولما اللاعب يقرّب بنختّهم في مكانهم طوالي
const THORN := 15.0                   # نص قطر سور الشوك، وفتحتو جهة الغرب
const HUTS := 16.0

func rr(a: float, b: float) -> float: return R.randf_range(a, b)

func spawn() -> void:
	R.seed = 99
	var W = WorldData
	for c: Dictionary in W.camps:
		_camps.append({"fire": Vector2(c["x"], c["z"]), "pen": Vector2(c["pen"]["x"], c["pen"]["z"]), "huts": int(c.get("huts", 4)), "n": int(c.get("camels", 0)) + int(c.get("bishari", 0))})
	# الجمل القديم (Poly by Google) احتياط بس: لو ملف البشاري مافي، أو --oldcamels للمقارنة
	var old := not BishariCamel.available() or DebugShot.args.has("oldcamels")
	for c in W.camps:
		var pen: Dictionary = c["pen"]
		var n: int = c.get("camels", 5) if old else 0
		for i in n:
			var cm := Camel.new(R.randi())
			var s := rr(0.9, 1.1)
			cm.scale = Vector3(s, s, s)
			cm.position = Vector3(pen["x"] + rr(-8, 8), 0, pen["z"] + rr(-8, 8))
			cm.rotation.y = R.randf() * TAU
			cm.home = Vector3(pen["x"], 0, pen["z"])
			cm.range_r = pen["r"]
			cm.speed = rr(1.0, 1.45)          # مشي هادئ في المرعى (~1.25 م/ث)
			cm.wait = rr(0, 5)
			cm.bob = R.randf() * 6
			cm.owner_id = "player" if c.get("home", false) else "camp"
			add_child(cm)
			camels.append(cm)
	# الغنم
	var gm := Props.goat()
	var mats: Array = []
	for hex in ["f2ece0", "2a2420", "8a5a36", "d8c8a8"]:
		mats.append(Looks.surface(Color(hex), 0.7, 0.0, 0.0))
	var homes: Array = []
	for v in W.villages: homes.append([v["x"], v["z"], 15.0 if v.has("plots") else float(v["r"]) * 0.6, 6])
	for c in W.camps: homes.append([c["x"], c["z"], 16.0, c.get("goats", 8), true])
	# غنم في كم حوش في الحي الأول (بتتجول جوه الحوش)
	for j in [3, 41, 97, 160, 222]:
		if j >= W.plot_count: continue
		homes.append([W.plots[j * 6], W.plots[j * 6 + 1], 5.0, 3])
	for h in homes:
		for i in int(h[3]):
			var mi := MeshInstance3D.new()
			mi.mesh = gm
			mi.material_override = mats[R.randi() % mats.size()]
			mi.position = Vector3(h[0] + rr(-h[2], h[2]) * 0.7, 0, h[1] + rr(-h[2], h[2]) * 0.7)
			add_child(mi)
			goats.append({"node": mi, "home": Vector3(h[0], 0, h[1]), "range": h[2], "speed": rr(1.2, 2), "wait": rr(0, 4), "target": null, "bob": R.randf() * 6,
				"n": i, "k": LifeClock.h01(goats.size(), 3), "camp": h.size() > 4, "placed": false, "lie": 0.0, "phase": -1, "stuck": 0.0})

	_spawn_bishari(old)

## كل إبل اللعبة بشارية (العدد من world.json: camels + bishari). ليها عشوائية براها عشان أماكن الباقين ما تتغيّر.
## إبل الراعي بتمشي على الألوان بالترتيب عشان يكون فيها تنوّع أكيد؛ وفي كل فريق حوار واحد.
func _spawn_bishari(old: bool) -> void:
	if not BishariCamel.available() or DebugShot.args.has("nobishari"): return   # --nobishari لقياس الأداء
	var B := RandomNumberGenerator.new()
	B.seed = 2412
	var camp_i := 0
	for c in WorldData.camps:
		var pen: Dictionary = c["pen"]
		var n: int = int(c.get("bishari", 0)) + (0 if old else int(c.get("camels", 0)))
		for i in n:
			var calf := i == n - 1 and n > 2
			var number := camp_i * 100 + i
			var hide: String = BishariCamel.HIDES[(camp_i * 3 + i * (3 if camp_i else 1)) % BishariCamel.HIDES.size()]
			var a := B.randf() * TAU
			var d := B.randf_range(4.0, 10.0)
			var home: bool = c.get("home", false)
			var cm := make(number, hide, "Calf" if calf else "", "player" if home else "camp", Vector3(pen["x"] + cos(a) * d, 0, pen["z"] + sin(a) * d))
			cm.rotation.y = B.randf() * TAU
			cm.home = Vector3(pen["x"], 0, pen["z"])
			cm.range_r = pen["r"]
			cm.speed = B.randf_range(0.8, 1.0) if calf else B.randf_range(1.0, 1.45)
			cm.wait = B.randf_range(0, 5)
			cm.camp = camp_i; cm.num = i
			if home:
				_home = camp_i
				_mine[number] = {"hide": cm.hide_name, "build": cm.build_name, "num": i}
				if _milk.size() < 3 and HerdBook.female(number, cm.build_name) and not calf: _milk.append(number)
		camp_i += 1

# ------------------------------------------------------------------ إبل اللاعب بتزيد وتنقص (الحساب في core/herd_book.gd)
const STOCK_ID := 20000               # أرقام إبل السوق بتبدا من هنا
var _home := -1                       # رقم فريق اللاعب
var _mine := {}                       # إبل البداية: رقم ← {لون، شكل، ترتيب}
var _milk: Array[int] = []

func first_milkers() -> Array[int]: return _milk
func first_build(id: int) -> String: return _mine[id]["build"] if _mine.has(id) else ""
func home_pen() -> Vector2: return _camps[_home]["pen"] if _home >= 0 else Vector2.ZERO

func make(id: int, hide: String, build: String, owner: String, at: Vector3) -> BishariCamel:
	var cm := BishariCamel.new(id, hide, build)
	cm.uid = id
	cm.scale = Vector3.ONE * cm.size_k
	cm.position = at
	cm.owner_id = owner
	cm.day_k = LifeClock.h01(id, 4)
	add_child(cm)
	camels.append(cm)
	return cm

func stock() -> Array[Camel]:
	var out: Array[Camel] = []
	for c in camels: if c.owner_id == "market": out.append(c)
	return out

## طلع من العالم (ممكن الضل أو الزحمة لسه ماسكنّو فريم أو فريمين)
func drop(c: Camel) -> void:
	end_call(c)
	_boy_out(c)
	if drive: drive.remove(c)
	if water: water.remove(c)
	camels.erase(c)
	c.visible = false
	c.owner_id = "gone"
	get_tree().create_timer(1.0).timeout.connect(c.queue_free)

## يخلي إبل اللاعب = (إبل البداية − المتباعة) + المشترية، وبالترتيب ده دايماً (الحفظ بيعتمد عليهو)
func set_player_camels(sold: Array, bought: Array) -> void:
	if _mine.is_empty(): return
	var want: Array[Dictionary] = []
	for id: int in _mine: if not sold.has(id): want.append({"id": id, "hide": _mine[id]["hide"], "build": _mine[id]["build"], "num": _mine[id]["num"]})
	for i in bought.size(): want.append({"id": bought[i]["id"], "hide": bought[i]["hide"], "build": bought[i]["build"], "num": -1})
	var have := {}
	for c in camels.duplicate():
		if c.owner_id != "player": continue
		if not c.ridden and not want.any(func(w: Dictionary) -> bool: return w["id"] == c.uid): drop(c)
		else: have[c.uid] = c
	var rest: Array[Camel] = camels.filter(func(c: Camel) -> bool: return c.owner_id != "player")
	var list: Array[Camel] = []
	var used := {}
	for w in want: if have.has(w["id"]): used[have[w["id"]].num] = true
	for w in want:
		if not have.has(w["id"]):
			var n: int = w["num"]
			if n < 0 or used.has(n):
				n = 0
				while used.has(n): n += 1
			used[n] = true
			var c := make(w["id"], w["hide"], w["build"], "player", Vector3.ZERO)
			c.num = n; c.camp = _home
			to_home(c)
			have[w["id"]] = c
		list.append(have[w["id"]])
	for id: int in have: if not list.has(have[id]): list.append(have[id])       # راكبو هسه: يفضل لحدي ما ينزل
	list.append_array(rest)
	camels = list

func to_home(c: Camel) -> void:
	end_call(c)
	_boy_out(c)
	if drive: drive.remove(c)
	if water: water.remove(c)
	var pen: Dictionary = WorldData.camps[_home]["pen"]
	c.home = Vector3(pen["x"], 0, pen["z"]); c.range_r = pen["r"]
	c.camp = _home
	var q := _rest_spot(c)
	c.position = Vector3(q.x, WorldData.get_height(q.x, q.y) if WorldData.tiles.has(WorldData.tile_key(q.x, q.y)) else 0.0, q.y)
	c.placed = false; c.path.clear(); c.target = null; c.wait = 1.0

func player_camels() -> int:
	var n := 0
	for c in camels: if c.owner_id == "player": n += 1
	return n

func nearest_camel(p: Vector3, max_d: float) -> Camel:
	var best: Camel = null
	var bd := max_d
	for c in camels:
		if not c.rideable or c.ridden: continue           # الراكبو بشير
		var d := Vector2(c.position.x - p.x, c.position.z - p.z).length()
		if d < bd: bd = d; best = c
	return best

## الجمل البشاري بيبعد بالراحة لو قرّب شديد من جمل تاني (عشان ما يدخلو في بعض)
func _keep_apart(c: Camel, dt: float) -> void:
	if c.lie > 0.0: return
	var pushed := false
	for o in camels:
		if o == c or o.camp != c.camp: continue          # الفرقان بعيدة من بعض
		var dx := c.position.x - o.position.x
		var dz := c.position.z - o.position.z
		var d2 := dx * dx + dz * dz
		if d2 > 6.25: continue
		var d := maxf(sqrt(d2), 0.05)
		var push := (2.5 - d) * minf(1.0, dt * 1.5)
		c.position.x += dx / d * push
		c.position.z += dz / d * push
		pushed = true
	if pushed:
		var p := Collision.collide(c.position, 0.9)
		var out := Vector2(p.x - c.position.x, p.z - c.position.z).limit_length(dt * 3.0)      # بيطلع من الشجرة بالراحة، ما بنطّة
		c.position.x += out.x; c.position.z += out.y

## خطوة تجوال واحدة للجمل؛ يرجّع true لو ماشي
func _wander(c: Camel, dt: float) -> bool:
	if c.wait > 0:
		c.wait -= dt
		return false
	if c.target == null:
		var ang := R.randf() * TAU
		var d := R.randf() * c.range_r
		c.target = Vector3(c.home.x + cos(ang) * d, 0, c.home.z + sin(ang) * d)
	var tg: Vector3 = c.target
	var dx := tg.x - c.position.x
	var dz := tg.z - c.position.z
	var d := sqrt(dx * dx + dz * dz)
	if d < 0.5:
		c.target = null
		c.wait = rr(2, 8)
		return false
	var p := Collision.collide(Vector3(c.position.x + dx / d * c.speed * dt, 0, c.position.z + dz / d * c.speed * dt), 0.9)
	if dt > 0.0 and (p.x - c.position.x) * dx + (p.z - c.position.z) * dz < d * c.speed * dt * 0.3: c.stuck += dt
	else: c.stuck = 0.0
	if c.stuck > 2.0: c.target = null; c.wait = 1.0; c.stuck = 0.0       # قدامو حيطة
	c.position.x = p.x; c.position.z = p.z
	c.rotation.y += angle_difference(c.rotation.y, atan2(dx, dz)) * minf(1, dt * 3)
	c.bob += dt * c.speed * 4
	return true

# ------------------------------------------------------------------ يوم الحيوانات (المواعيد في LifeClock.herd_phase)
func _v2(p: Vector3) -> Vector2: return Vector2(p.x, p.z)

## الجمل تبع الفريق لو بيتو جنب المراح. لو الراعي خلّاهو في مكان بعيد، بيقعد ويرقد هناك
func _in_camp(c: Camel) -> bool: return c.camp >= 0 and _v2(c.home).distance_to(_camps[c.camp]["pen"]) < 45.0

## مرقد الجمل: دايرة حوالين النار، وراسو عليها. مكان الراكوبة (5، -4) فاضي
func bed(c: Camel) -> Vector2:
	if not _in_camp(c): return _v2(c.home)
	var g := _camps[c.camp]
	var a := -0.675 + 0.55 + (c.num + 0.5) / float(maxi(g["n"], _beds(c.camp))) * (TAU - 1.1)
	return _clear((g["fire"] as Vector2) + Vector2(cos(a), sin(a)) * (6.0 + 0.9 * (c.num % 2)), 0.8)

## فريق اللاعب ممكن يزيد: الدايرة بتتقسم على الأكتر
func _beds(camp: int) -> int:
	if camp != _home: return 0
	var n := 0
	for c in camels: if c.camp == camp: n = maxi(n, c.num + 1)
	return n

func _rest_spot(c: Camel) -> Vector2:
	if not _in_camp(c): return _v2(c.home)
	var a := c.num * 2.39996 + 0.7
	return (_camps[c.camp]["pen"] as Vector2) + Vector2(cos(a), sin(a)) * (3.0 + 2.6 * sqrt(float(c.num)))

func _clear(p: Vector2, r: float) -> Vector2:
	var v := Vector3(p.x, 0, p.y)
	for i in 3: v = Collision.collide(v, r)
	return _v2(v)

## أرض بتنفع للسرحة: لا طريق ولا خور ولا بلد ولا حيطة
func free_ground(p: Vector2) -> bool:
	var W = WorldData
	return W.in_play(p.x, p.y) and W.road_dist(p.x, p.y) > 9.0 and W.khor_dist(p.x, p.y) > 8.0 and not W.in_town(p.x, p.y, 8.0) \
		and not W.in_hafir(p.x, p.y, 5.0) and W.field_at(p.x, p.y, 2.0) == null and _clear(p, 1.4).distance_to(p) < 0.01

func _graze_spot(c: Camel, u: float) -> Vector2:
	var g := _camps[c.camp]
	var far := 46.0 if WorldClock.hour < 13.0 else 34.0        # العصر أقرب
	for i in 10:
		var a := (LifeClock.h01(c.num * 31 + int(u * 1000.0), i) + u) * TAU
		var p: Vector2 = (g["pen"] as Vector2) + Vector2(cos(a), sin(a)) * lerpf(20.0, far, LifeClock.h01(c.num + int(u * 977.0), i + 50))
		if p.distance_to(g["fire"]) > 21.0 and free_ground(p): return p
	return _rest_spot(c)

# ------------------------------------------------------------------ النداء (الدرب في actors/camel_call.gd)
var calls := {}                       # الجمل ← CamelCall
var ended: Array = []                 # [الجمل، النتيجة]: HerdBook بيقراها ويقول للاعب

func call_camel(c: Camel) -> void:
	if calls.has(c) or c.ridden: return
	if not c.placed: _place(c)
	c.path.clear(); c.target = null; c.stuck = 0.0
	calls[c] = CamelCall.new(c)

func end_call(c: Camel) -> void:
	if not calls.has(c): return
	(calls[c] as CamelCall).finish()
	calls.erase(c)

func stop_calls() -> void: for c: Camel in calls.keys(): end_call(c)
func _exit_tree() -> void: stop_calls(); end_drive(); end_boy(); end_water()

# ------------------------------------------------------------------ سوق القطيع (actors/herd_drive.gd)
var drive: HerdDrive

func busy(c: Camel) -> bool: return calls.has(c) or (drive != null and drive.has(c)) or (boy != null and boy.has(c)) or (water != null and water.has(c))

# ------------------------------------------------------------------ جمل بشير، أو الإبل السايقها (actors/buddy.gd)
var boy: HerdDrive
var boy_up: Camel                     # الراكبو هسه، أو null لو سايقهم راجل
var boy_at := Vector2.ZERO            # بشير، لما يسوق راجل
var boy_lost := false

func start_boy(list: Array[Camel], at: Vector2, up: Camel = null) -> void:
	end_boy()
	for c in list:
		end_call(c)
		if drive: drive.remove(c)
		if water: water.remove(c)
		if not c.placed: _place(c)
		c.path.clear(); c.target = null; c.stuck = 0.0
	boy_up = up; boy_at = at; boy_lost = false
	boy = HerdDrive.new(list, at, 5.0 if up else 3.5, 2.5 if up else 0.0)
	if up: up.ridden = true; up.dress_up(false)
	_line_up()

func end_boy() -> void:
	if boy == null: return
	if is_instance_valid(boy_up): boy_up.ridden = false
	for m in boy.members: _settle(m.c)
	boy.finish()
	boy = null; boy_up = null; boy_lost = false
	_line_up()

func _boy_out(c: Camel) -> void:
	if boy == null or not boy.has(c): return
	if c == boy_up: end_boy()
	else: boy.remove(c)

## القطيع بيفضّي محل لبشير وراك
func _line_up() -> void:
	if drive == null: return
	drive.first = 8.8 if boy_up else 6.0
	drive._order()

## يرجع المراح: القريب بيمشي براهو، والبعيد بنختّو هناك
func go_home(c: Camel) -> void:
	if _v2(c.position).distance_to(home_pen()) > 130.0: to_home(c); return
	var pen: Dictionary = WorldData.camps[_home]["pen"]
	c.home = Vector3(pen["x"], 0, pen["z"]); c.range_r = pen["r"]
	_after_water(c)

# ------------------------------------------------------------------ السقي (actors/herd_water.gd)
var water: HerdWater
var drank: Array[Camel] = []          # شربو هسه: HerdBook بيكتبهم

func start_water(list: Array[Camel], o: Vector2, r: float) -> void:
	end_water()
	for c in list:
		end_call(c)
		if drive: drive.remove(c)
		if not c.placed: _place(c)
		c.path.clear(); c.target = null; c.stuck = 0.0
	end_drive()
	water = HerdWater.new(list, o, r)

func end_water() -> void:
	if water == null: return
	var w := water
	water = null
	for m in w.members: _after_water(m.c)

## جنب المراح: بيرجع ليهو براهو. بعيد: بيستناك مكانو
func _after_water(c: Camel) -> void:
	if not is_instance_valid(c): return
	c.want_graze = false
	if _in_camp(c) and _v2(c.position).distance_to(_camps[c.camp]["pen"]) < 130.0:
		c.path.clear(); c.target = null; c.stuck = 0.0; c.placed = true; c.wait = 0.0
		c.day_phase = LifeClock.herd_phase(c.day_k)
		_route(c, _rest_spot(c))
	else: _settle(c)

func _watering() -> void:
	for c in water.done:
		var m := water.of(c)
		if m and m.t >= 0.0: drank.append(c)
		water.remove(c); _after_water(c)
	water.done.clear()
	if water.members.is_empty(): water = null

func start_drive(list: Array[Camel], me: Vector2) -> void:
	end_drive()
	for c in list:
		end_call(c)
		if not c.placed: _place(c)
		c.path.clear(); c.target = null; c.stuck = 0.0
	drive = HerdDrive.new(list, me, 8.8 if boy_up else 6.0)

## الواقفين: هنا بيتهم لحدي ما تسوقهم تاني. جنب المراح: بيرجعو لي مراحهم
func end_drive() -> void:
	if drive == null: return
	for m in drive.members: _settle(m.c)
	drive.finish()
	drive = null

func _settle(c: Camel) -> void:
	if not is_instance_valid(c): return
	c.path.clear(); c.target = null; c.stuck = 0.0; c.placed = true
	c.wait = rr(8.0, 20.0); c.day_phase = LifeClock.herd_phase(c.day_k)
	if c.camp == _home and _home >= 0 and _v2(c.position).distance_to(home_pen()) < 60.0:
		var pen: Dictionary = WorldData.camps[_home]["pen"]
		c.home = Vector3(pen["x"], 0, pen["z"]); c.range_r = pen["r"]
	else: c.home = c.position; c.range_r = 5.0

func _lead(me: Vector2, dt: float) -> void:
	if not drive.lead(me, dt): end_drive(); return
	for c in drive.left:
		drive.remove(c); _settle(c); ended.append([c, "lost"])
	drive.left.clear()
	if drive.members.is_empty(): end_drive()

func _coming(c: Camel, dt: float, me: Vector2) -> float:
	var cl: CamelCall = calls[c]
	var go := cl.step(dt, me)
	if cl.result == "": return go
	end_call(c)
	c.home = c.position; c.range_r = 1.5; c.wait = 40.0         # زي النازل منو: بيستناك
	c.target = null; c.path.clear(); c.stuck = 0.0; c.placed = true
	c.day_phase = LifeClock.herd_phase(c.day_k)
	ended.append([c, cl.result])
	return 0.0

# ------------------------------------------------------------------ الحوار ورا أمو
func _nurses(c: Camel) -> bool:
	if c.mother == null or not is_instance_valid(c.mother) or not c is BishariCamel: return false
	var m := c.mother
	return c.build_name == "Calf" and c.grown < 0.5 and m.owner_id == c.owner_id and not m.ridden and not busy(m) and _v2(m.position).distance_to(_v2(c.position)) < 45.0

func _beside(m: Camel) -> Vector2:
	var f := Vector2(sin(m.rotation.y), cos(m.rotation.y))
	return _v2(m.position) + (f * -3.3 if m.want_lie or m.lie > 0.0 else f * -2.3 + Vector2(f.y, -f.x) * 1.7)

func _with_mother(c: Camel, dt: float) -> float:
	var m := c.mother
	var low := m.want_lie or m.lie > 0.0
	var spot := _beside(m)
	var to := spot - _v2(c.position)
	var d := to.length()
	c.day_phase = -1                  # لما يتفرد بيبدا يومو براهو من جديد
	if d > 9.0 and c.path.is_empty() and _in_camp(c) and c.lie <= 0.0: _route(c, spot)      # الدرب بيعرف فتحة السور
	if not c.path.is_empty():
		if d < 5.0: c.path.clear(); return 0.0
		return c.speed if _follow(c, dt) else 0.0
	if d < 0.7 or (c.target == null and d < (1.6 if low else 3.4)) or (c.stuck > 2.0 and d < 7.0):      # واصل
		c.target = null
		if d > 3.4: c.stuck = maxf(0.0, c.stuck - dt * 0.2)
		else: c.stuck = 0.0
		c.want_lie = low and m.want_lie
		c.want_graze = m.want_graze and not low
		return 0.0
	c.want_lie = false; c.want_graze = false
	if c.lie > 0.0 or c.graze > 0.3: return 0.0
	c.target = Vector3(spot.x, 0, spot.y)
	var v := clampf(d * 0.7, minf(c.speed, 0.8), 2.8)
	var dir := to / d
	var p := Collision.collide(Vector3(c.position.x + dir.x * v * dt, 0, c.position.z + dir.y * v * dt), 0.7)
	c.stuck = c.stuck + dt if (_v2(p) - _v2(c.position)).dot(dir) < v * dt * 0.35 else maxf(0.0, c.stuck - dt)
	c.position.x = p.x; c.position.z = p.z
	c.rotation.y += angle_difference(c.rotation.y, atan2(dir.x, dir.y)) * minf(1, dt * 3)
	return v

## يختّ الجمل في مكانو الصاح للساعة دي من غير مشي (بداية، نوم، أو اللاعب جا من بعيد)
func _place(c: Camel) -> void:
	c.placed = true; c.target = null; c.path.clear(); c.stuck = 0.0
	if _nurses(c):
		var m := c.mother
		if not m.placed: _place(m)
		var q := _clear(_beside(m), 0.7)
		c.position.x = q.x; c.position.z = q.y
		c.rotation.y = m.rotation.y; c.want_lie = m.want_lie; c.want_graze = false; c.lie = m.lie; c.day_phase = -1
		(c as BishariCamel)._couch(c.lie)
		return
	var ph := LifeClock.herd_phase(c.day_k)
	c.day_phase = ph
	c.want_graze = false
	var at := _v2(c.position)
	var camp := _in_camp(c)
	var down := false
	match ph:
		LifeClock.NIGHT:
			at = bed(c)
			down = true
		LifeClock.REST:
			if camp: at = _rest_spot(c)
			down = c.day_k < 0.6
		LifeClock.PEN:
			if at.distance_to(_v2(c.home)) > c.range_r + 40.0: at = _v2(c.home) + Vector2(cos(c.num * 2.4), sin(c.num * 2.4)) * minf(c.range_r, 7.0)
		LifeClock.GRAZE:
			if camp and (at.distance_to(_camps[c.camp]["pen"]) > 50.0 or at.distance_to(_camps[c.camp]["pen"]) < 18.0 or not free_ground(at)): at = _graze_spot(c, c.day_k)
			if camp and c is BishariCamel: c.want_graze = true; c.graze = 1.0; c.target = Vector3.ZERO; c.wait = 3.0 + 14.0 * c.day_k; c.rotation.y = c.day_k * TAU
	if not camp and at.distance_to(_v2(c.position)) > 0.01: at = _clear(at, 1.0)
	c.position.x = at.x; c.position.z = at.y
	if down and camp:
		var to: Vector2 = (_camps[c.camp]["fire"] as Vector2) - at
		c.rotation.y = atan2(to.x, to.y) + (c.day_k - 0.5) * 0.8 if ph == LifeClock.NIGHT else c.day_k * TAU
	c.want_lie = down
	c.lie = 1.0 if down and c is BishariCamel else 0.0
	if c is BishariCamel: (c as BishariCamel)._couch(c.lie)

## الدرب: من فتحة سور الشوك، ومن بين الأكواخ، وحوالين المراح لو واقع في النص
func _route(c: Camel, to: Vector2) -> void:
	c.path.clear(); c.stuck = 0.0
	var g := _camps[c.camp]
	var pen: Vector2 = g["pen"]
	var fire: Vector2 = g["fire"]
	var a := _v2(c.position)
	var b := to
	var tail: Array[Vector2] = []
	var gate := [pen + Vector2(-THORN + 2.5, 0), pen + Vector2(-THORN - 2.4, 0)]
	if a.distance_to(pen) < THORN and to.distance_to(pen) >= THORN: c.path.append_array([gate[0], gate[1]]); a = gate[1]
	elif to.distance_to(pen) < THORN and a.distance_to(pen) >= THORN: tail.append_array([gate[1], gate[0]]); b = gate[1]
	if to.distance_to(fire) < 9.0 and a.distance_to(fire) > 11.0:
		var d := _door(g, a)
		tail = [fire + d * HUTS, fire + d * 8.6]; b = tail[0]
	elif a.distance_to(fire) < 9.0 and to.distance_to(fire) > 11.0:
		var d := _door(g, b)
		c.path.append_array([fire + d * 8.6, fire + d * HUTS]); a = fire + d * HUTS
	_around(c, a, b, pen, THORN + 2.4)
	c.path.append_array(tail)
	c.path.append(to)

## أقرب فسحة بين كوخين لجهة p
func _door(g: Dictionary, p: Vector2) -> Vector2:
	var best := Vector2.RIGHT
	var bs := -9.0
	var dir := (p - (g["fire"] as Vector2)).normalized()
	for i in int(g["huts"]):
		var v := Vector2.from_angle((i + 0.5) / float(g["huts"]) * TAU + 0.4)
		var sc := v.dot(dir) - (1.0 if absf(angle_difference(v.angle(), -0.675)) < 0.45 else 0.0)
		if sc > bs: bs = sc; best = v
	return best

func _around(c: Camel, a: Vector2, b: Vector2, o: Vector2, r: float) -> void:
	if a.distance_to(b) < 0.1 or Geometry2D.get_closest_point_to_segment(o, a, b).distance_to(o) > r - 0.6: return
	var a0 := (a - o).angle()
	var d := angle_difference(a0, (b - o).angle())
	var n := ceili(absf(d) / 0.6)
	for i in range(0, n + 1): c.path.append(o + Vector2.from_angle(a0 + d * i / n) * (r + 0.4))

## خطوة على الدرب. true = ماشي
func _follow(c: Camel, dt: float) -> bool:
	if c.lie > 0.0: c.want_lie = false; return false          # يقوم أول
	c.want_graze = false
	if c.graze > 0.3: return false
	var to := c.path[0] - _v2(c.position)
	if to.length() < (0.5 if c.path.size() == 1 else 1.2):
		c.path.pop_front()
		return not c.path.is_empty()
	var was := _v2(c.position)
	var st := to.normalized() * c.speed * dt
	var p := Collision.collide(Vector3(was.x + st.x, 0, was.y + st.y), 0.9)
	c.position.x = p.x; c.position.z = p.z
	c.rotation.y += angle_difference(c.rotation.y, atan2(to.x, to.y)) * minf(1, dt * 3)
	if dt > 0.0: c.stuck = maxf(0.0, c.stuck + (dt if (_v2(p) - was).dot(to.normalized()) < c.speed * dt * 0.35 else -dt))
	if c.stuck > 4.0: c.path.clear(); c.stuck = 0.0; c.wait = 2.0        # مزنوق: يقيف ويختار غيرو
	return true

## يوم الجمل، خطوة واحدة. true = ماشي
func _day(c: Camel, dt: float) -> bool:
	var ph := LifeClock.herd_phase(c.day_k) if _beat == c.num % 15 else c.day_phase
	if ph != c.day_phase:
		c.day_phase = ph
		c.target = null; c.path.clear(); c.wait = c.day_k * 4.0; c.stuck = 0.0; c.tired = 0.0
	elif c.want_lie and c.lie >= 1.0: return false          # راقد: ما في حساب
	if ph == LifeClock.PEN or not c is BishariCamel or (ph == LifeClock.GRAZE and not _in_camp(c)):
		c.want_lie = false; c.want_graze = false
		if c.lie > 0.0: return false
		if _in_camp(c) and _v2(c.position).distance_to(_v2(c.home)) > c.range_r + 3.0 and _v2(c.position).distance_to(_camps[c.camp]["fire"]) < 60.0:
			if c.path.is_empty() and c.wait <= 0.0: _route(c, _rest_spot(c))
			if not c.path.is_empty(): return _follow(c, dt)
		c.path.clear()
		return _wander(c, dt)
	# مكانو مقفول بالراقدين: بعد شوية يبرك في أقرب حتة فاضية جنب النار، وما يفضل يلف طول الليل
	if ph == LifeClock.NIGHT and _in_camp(c) and _v2(c.position).distance_to(_camps[c.camp]["fire"]) < 10.0:
		c.tired += dt
		if c.tired > TIRED:
			c.want_graze = false
			if _room(c): c.path.clear(); c.want_lie = true; return false
			c.path.clear(); c.stuck = 0.0; c.tired = TIRED - 5.0
			c.path.append(_free_bed(c))
	if not c.path.is_empty(): return _follow(c, dt)
	if c.wait > 0.0:
		c.wait -= dt
		return false
	if ph == LifeClock.GRAZE:
		var out := _v2(c.position).distance_to(_camps[c.camp]["pen"]) > 18.0
		if out and not c.want_graze and c.target == null:       # وصل: ياكل شوية
			c.want_graze = true; c.want_lie = false; c.wait = rr(8.0, 22.0); c.target = Vector3.ZERO
			return false
		c.target = null
		_route(c, _graze_spot(c, R.randf()))
		return false
	c.want_graze = false
	var goal := bed(c) if ph == LifeClock.NIGHT else _rest_spot(c)
	var far := _v2(c.position).distance_to(goal)
	# اتأخر كتير وما وصل (مزنوق): يرقد مكانو
	if far > 1.4 and c.target == null and _in_camp(c):
		_route(c, goal); c.target = Vector3.ZERO
		return false
	if ph == LifeClock.REST and c.day_k >= 0.6: return false
	if far > 3.0 and _in_camp(c) and not _late(): c.target = null; return false
	if not c.want_lie and _in_camp(c) and ph == LifeClock.NIGHT:   # يلف على النار وبعدها يبرك
		var to: Vector2 = (_camps[c.camp]["fire"] as Vector2) - _v2(c.position)
		var df := angle_difference(c.rotation.y, atan2(to.x, to.y) + (c.day_k - 0.5) * 0.8)
		if absf(df) > 0.12: c.rotation.y += clampf(df, -dt, dt); return false
	c.want_lie = true
	return false

const TIRED := 25.0
## أقرب حتة فاضية في دايرة النار
func _free_bed(c: Camel) -> Vector2:
	var fire: Vector2 = _camps[c.camp]["fire"]
	var me := _v2(c.position)
	var a := (me - fire).angle()
	var best := me
	var bs := INF
	for i in 24:
		for r: float in [6.0, 7.4]:
			var p := fire + Vector2.from_angle(a + TAU * i / 24.0) * r
			if _clear(p, 0.9).distance_to(p) > 0.05: continue
			var free := true
			for o in camels: if o != c and o.camp == c.camp and _v2(o.position).distance_squared_to(p) < 2.6 * 2.6: free = false; break
			if free and p.distance_to(me) < bs: bs = p.distance_to(me); best = p
	return best

func _room(c: Camel) -> bool:
	for o in camels: if o != c and o.camp == c.camp and _v2(o.position).distance_squared_to(_v2(c.position)) < 2.3 * 2.3: return false
	return _clear(_v2(c.position), 0.8).distance_to(_v2(c.position)) < 0.3

func _late() -> bool: return WorldClock.hour > LifeClock.sunset() + 0.6 or WorldClock.hour < 12.0

func update(dt: float, px: float, pz: float) -> void:
	var W = WorldData
	var now := LifeClock.now()
	if now < _t - 0.01 or now > _t + 1.0:           # نوم أو تحميل: كلهم يتختّو من جديد
		stop_calls(); end_drive(); end_water()
		for c in camels: c.placed = false
		for g in goats: g["placed"] = false
	_t = now
	_beat = (_beat + 1) % 15
	if drive: _lead(Vector2(px, pz), dt)
	if boy:
		if not boy.lead(Vector2(px, pz) if boy_up else boy_at, dt) or not boy.left.is_empty(): boy_lost = true; boy.left.clear()
	if water: _watering()
	for c in camels:
		if c.ridden and c != boy_up:
			c.placed = true; c.path.clear(); c.target = null; end_call(c)
			if drive: drive.remove(c)
			if water: water.remove(c)
			continue
		var go := 0.0                   # م/ث
		var dm: HerdDrive.Member = drive.of(c) if drive else null
		var wm: HerdWater.Member = water.of(c) if water else null
		var bm: HerdDrive.Member = boy.of(c) if boy else null
		if bm: go = boy.step(bm, dt); c.placed = true
		elif dm: go = drive.step(dm, dt); c.placed = true
		elif wm: go = water.step(wm, dt); c.placed = true
		elif calls.has(c): go = _coming(c, dt, Vector2(px, pz))
		else:
			if absf(c.position.x - px) > FAR or absf(c.position.z - pz) > FAR: c.placed = false; continue
			if not c.placed: _place(c)
			if _nurses(c): go = _with_mother(c, dt)
			elif _day(c, dt): go = c.speed
		if c is BishariCamel: _keep_apart(c, dt)
		# البعيد بنحرّك عضامو كل كم فريم (العين ما بتفرق، والتلفون بيرتاح). والراقد أبطأ
		c.lag += dt
		c.skip -= 1
		if c.skip <= 0:
			var far := maxf(absf(c.position.x - px), absf(c.position.z - pz))
			c.skip = 1 if far < 18.0 else (3 if far < 60.0 else 6)
			if c.lie >= 1.0 and c.want_lie: c.skip = 4 if far < 18.0 else (15 if far < 45.0 else 60)
			c.step(c.lag, go)
			c.lag = 0.0
		c.position.y = W.get_height(c.position.x, c.position.z)
	for g in goats:
		var n: Node3D = g["node"]
		if absf(n.position.x - px) > FAR or absf(n.position.z - pz) > FAR: g["placed"] = false; continue
		var moving := _goat_day(n, g, dt)
		n.position.y = W.get_height(n.position.x, n.position.z) + (absf(sin(g["bob"])) * 0.06 if moving else 0.0) - 0.36 * float(g["lie"])

## مرقد الغنماية: في الفريق حلقة ورا الأكواخ، وفي الحِلّة والحوش جنب نص بيتها
func goat_bed(g: Dictionary) -> Vector2:
	var h := _v2(g["home"])
	var i := int(g["n"])
	var p: Vector2 = h + Vector2.from_angle(2.4 + i * 0.22) * (17.0 + 1.3 * (i % 2)) if g["camp"] else h + Vector2.from_angle(i * 2.4 + float(g["k"])) * minf(1.2 + 0.7 * i, float(g["range"]) * 0.6)
	return _clear(p, 0.45)

func _goat_day(n: Node3D, g: Dictionary, dt: float) -> bool:
	var ph: int = LifeClock.herd_phase(g["k"]) if _beat == int(g["n"]) or not g["placed"] else int(g["phase"])
	var low := ph == LifeClock.NIGHT or (ph == LifeClock.REST and float(g["k"]) < 0.7)
	if not g["placed"]:
		g["placed"] = true; g["phase"] = ph; g["target"] = null
		g["lie"] = 1.0 if low else 0.0
		var q := goat_bed(g) if low else _clear(_v2(n.position), 0.45)
		n.position.x = q.x; n.position.z = q.y
	if ph != int(g["phase"]): g["phase"] = ph; g["target"] = null; g["wait"] = float(g["k"]) * 3.0; g["stuck"] = 0.0
	if low:
		if float(g["lie"]) >= 1.0: return false
		if g["target"] == null and g["wait"] <= 0.0 and float(g["lie"]) < 1.0:
			var b := goat_bed(g)
			if _v2(n.position).distance_to(b) > 0.8 and float(g["stuck"]) < 6.0: g["target"] = Vector3(b.x, 0, b.y)
		if g["target"] == null: g["lie"] = move_toward(float(g["lie"]), 1.0, dt)
		if g["target"] == null and g["wait"] <= 0.0: return false
	elif float(g["lie"]) > 0.0:
		g["lie"] = move_toward(float(g["lie"]), 0.0, dt)
		return false
	return _wander_goat(n, g, dt)

func _wander_goat(n: Node3D, g: Dictionary, dt: float) -> bool:
	if g["wait"] > 0:
		g["wait"] -= dt
		return false
	if g["target"] == null:
		var ang := R.randf() * TAU
		var d := R.randf() * float(g["range"]) * (1.7 if g["camp"] and int(g["phase"]) == LifeClock.GRAZE else 1.0)
		var h: Vector3 = g["home"]
		g["target"] = Vector3(h.x + cos(ang) * d, 0, h.z + sin(ang) * d)
	var tg: Vector3 = g["target"]
	var dx := tg.x - n.position.x
	var dz := tg.z - n.position.z
	var d := sqrt(dx * dx + dz * dz)
	if d < 0.5:
		g["target"] = null
		g["wait"] = rr(2, 8)
		return false
	var sp: float = g["speed"]
	var p := Collision.collide(Vector3(n.position.x + dx / d * sp * dt, 0, n.position.z + dz / d * sp * dt), 0.4)
	if Collision.collide(p, 0.4).distance_squared_to(p) > 0.0004: p = n.position        # محشور بين شوكتين
	# واقف قدام حيطة: يختار جهة تانية
	var got := (p.x - n.position.x) * dx / d + (p.z - n.position.z) * dz / d
	g["stuck"] = float(g["stuck"]) + dt if got < sp * dt * 0.3 else 0.0
	if float(g["stuck"]) > 1.5: g["target"] = null; g["wait"] = 1.0; g["stuck"] = 9.0
	n.position.x = p.x; n.position.z = p.z
	n.rotation.y += angle_difference(n.rotation.y, atan2(dx, dz)) * minf(1, dt * 3)
	g["bob"] += dt * sp * 4
	return true
