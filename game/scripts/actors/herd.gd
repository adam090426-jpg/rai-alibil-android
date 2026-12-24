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
	for v in W.villages: homes.append([v["x"], v["z"], float(v["r"]) * 0.6, 6])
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
			var cm := BishariCamel.new(number, hide, "Calf" if calf else "")
			cm.scale = Vector3.ONE * cm.size_k
			var a := B.randf() * TAU
			var d := B.randf_range(4.0, 10.0)
			cm.position = Vector3(pen["x"] + cos(a) * d, 0, pen["z"] + sin(a) * d)
			cm.rotation.y = B.randf() * TAU
			cm.home = Vector3(pen["x"], 0, pen["z"])
			cm.range_r = pen["r"]
			cm.speed = B.randf_range(0.8, 1.0) if calf else B.randf_range(1.0, 1.45)
			cm.wait = B.randf_range(0, 5)
			cm.owner_id = "player" if c.get("home", false) else "camp"
			cm.camp = camp_i; cm.num = i; cm.day_k = LifeClock.h01(number, 4)
			add_child(cm)
			camels.append(cm)
		camp_i += 1

func player_camels() -> int:
	var n := 0
	for c in camels: if c.owner_id == "player": n += 1
	return n

func nearest_camel(p: Vector3, max_d: float) -> Camel:
	var best: Camel = null
	var bd := max_d
	for c in camels:
		if not c.rideable: continue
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
		c.position.x = p.x; c.position.z = p.z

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
	var a := -0.675 + 0.55 + (c.num + 0.5) / float(g["n"]) * (TAU - 1.1)
	return _clear((g["fire"] as Vector2) + Vector2(cos(a), sin(a)) * (6.0 + 0.9 * (c.num % 2)), 0.8)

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

## يختّ الجمل في مكانو الصاح للساعة دي من غير مشي (بداية، نوم، أو اللاعب جا من بعيد)
func _place(c: Camel) -> void:
	c.placed = true; c.target = null; c.path.clear(); c.stuck = 0.0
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
		c.target = null; c.path.clear(); c.wait = c.day_k * 4.0; c.stuck = 0.0
	elif c.want_lie and c.lie >= 1.0: return false          # راقد: ما في حساب
	if ph == LifeClock.PEN or not c is BishariCamel or (ph == LifeClock.GRAZE and not _in_camp(c)):
		c.want_lie = false; c.want_graze = false
		if c.lie > 0.0: return false
		if _in_camp(c) and _v2(c.position).distance_to(_v2(c.home)) > c.range_r + 3.0 and _v2(c.position).distance_to(_camps[c.camp]["fire"]) < 60.0:
			if c.path.is_empty() and c.wait <= 0.0: _route(c, _rest_spot(c))
			if not c.path.is_empty(): return _follow(c, dt)
		c.path.clear()
		return _wander(c, dt)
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

func _late() -> bool: return WorldClock.hour > LifeClock.sunset() + 0.6 or WorldClock.hour < 12.0

func update(dt: float, px: float, pz: float) -> void:
	var W = WorldData
	var now := LifeClock.now()
	if now < _t - 0.01 or now > _t + 1.0:           # نوم أو تحميل: كلهم يتختّو من جديد
		for c in camels: c.placed = false
		for g in goats: g["placed"] = false
	_t = now
	_beat = (_beat + 1) % 15
	for c in camels:
		if c.ridden: c.placed = true; c.path.clear(); c.target = null; continue
		if absf(c.position.x - px) > FAR or absf(c.position.z - pz) > FAR: c.placed = false; continue
		if not c.placed: _place(c)
		var moving := _day(c, dt)
		if c is BishariCamel: _keep_apart(c, dt)
		# البعيد بنحرّك عضامو كل كم فريم (العين ما بتفرق، والتلفون بيرتاح). والراقد أبطأ
		c.lag += dt
		c.skip -= 1
		if c.skip <= 0:
			var far := maxf(absf(c.position.x - px), absf(c.position.z - pz))
			c.skip = 1 if far < 18.0 else (3 if far < 60.0 else 6)
			if c.lie >= 1.0 and c.want_lie: c.skip = 4 if far < 18.0 else (15 if far < 45.0 else 60)
			c.step(c.lag, c.speed if moving else 0.0)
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
