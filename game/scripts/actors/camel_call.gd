class_name CamelCall
extends RefCounted
## النداء: جمل اللاعب سمع اسمو وجاي عليهو. Herd بيحرّكو من هنا بدل يومو العادي لحدي ما يصل.
## لو الخط مفتوح بيجي طوالي. ولو في حيطان بنحسب الدرب في خيط براهو (A* على مربعات متر)، فاللعبة ما بتقيف.
## النتيجة: "" ماشي • "here" وصل • "near" ما لقى درب لحدّك وواقف قريب • "lost" وقف (بعدت أو اتزنق)

const HEAR := 180.0                   # أبعد مسافة بيسمع منها
const RAD := 0.95                     # نص عرض الجمل
const PAD := 28                       # كم متر زيادة حوالين الخط، للّفات
const NEAR := 3.3                     # أقل من مسافة الركوب (4.2 في player.gd)
const TROT := 5.2 * Pace.K                     # م/ث
const STEPS := 1.9

var camel: Camel
var result := ""
var trot := TROT
var near := NEAR
var v := 0.0
var _path: Array[Vector2] = []
var _aim := Vector2.INF               # مكان اللاعب وقت الحساب
var _whole := true                    # الدرب واصل لحدّ اللاعب
var _since := 0.0
var _stuck := 0.0
var _tries := 0
var _age := 0.0
var _task := -1
var _job := {}

func _init(c: Camel) -> void: camel = c

func busy() -> bool: return _task >= 0
## لازم قبل ما نرمي النداء: الخيط ما يفضل معلّق
func finish() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1

static func _v2(p: Vector3) -> Vector2: return Vector2(p.x, p.z)

## فريم واحد. بترجّع السرعة الفعلية (م/ث) لحركة الرجلين
func step(dt: float, me: Vector2) -> float:
	var at := _v2(camel.position)
	var d := at.distance_to(me)
	_age += dt; _since += dt
	_take_plan()
	if d > HEAR + 50.0 or _age > 150.0: result = "lost"; return 0.0
	camel.want_lie = false; camel.want_graze = false
	if (d < near or (d < maxf(4.0, near) and _path.is_empty() and _aim != Vector2.INF and not busy())) and not _walled(at, me): result = "here"; return 0.0
	if camel.lie > 0.0 or camel.graze > 0.3: return 0.0                    # يقوم أول
	if not busy() and (_aim == Vector2.INF or (_since > 1.0 and _aim.distance_to(me) > 6.0)): _plan(at, me)
	if _path.is_empty():
		v = move_toward(v, 0.0, dt * 5.0 * Pace.K)
		if busy() or _since < 0.5: return v
		if not _whole and _aim.distance_to(me) < 6.0: result = "near"; return 0.0
		_tries += 1
		if _tries > 6: result = "near" if d < 25.0 else "lost"; return 0.0
		_plan(at, me)
		return v
	var to := _path[0] - at
	if to.length() < (0.6 if _path.size() == 1 else 1.0): _path.pop_front(); return v
	var dir := to.normalized()
	# يبطّئ لما يقرّب، ولما يكون لافّي على جهة تانية
	var diff := angle_difference(camel.rotation.y, atan2(dir.x, dir.y))
	camel.rotation.y += clampf(diff, -2.6 * dt, 2.6 * dt)
	var want := minf(lerpf(STEPS, trot, clampf((d - 7.0) / 14.0, 0.0, 1.0)), lerpf(STEPS, trot, clampf(to.length() / 6.0, 0.0, 1.0)) if _path.size() > 1 else trot)
	want *= clampf(1.25 - absf(diff) * 0.8, 0.12, 1.0)
	v = move_toward(v, want, dt * (3.0 if want > v else 6.0) * Pace.K)
	var p := Collision.collide(Vector3(at.x + dir.x * v * dt, 0, at.y + dir.y * v * dt), 0.9)
	camel.position.x = p.x; camel.position.z = p.z
	var got := (_v2(p) - at).dot(dir)
	_stuck = maxf(0.0, _stuck + (dt if v > 0.3 and got < v * dt * 0.35 else -dt))
	if _stuck > 1.6: _stuck = 0.0; _path.clear()          # مزنوق: نحسب من جديد من هنا
	return v

## في حيطة بيني وبينو؟
static func _walled(a: Vector2, b: Vector2) -> bool:
	return Collision.sight(Vector3(a.x, WorldData.get_height(a.x, a.y) + 1.2, a.y), Vector3(b.x, WorldData.get_height(b.x, b.y) + 1.2, b.y), 0.0) < 0.999

# ------------------------------------------------------------------ الدرب
func _plan(at: Vector2, me: Vector2) -> void:
	_aim = me; _since = 0.0
	var stop := me + (at - me).limit_length(2.5)
	if _straight(at, stop) and not _walled(stop, me): _path = [stop]; _whole = true; return
	var o := Vector2i((at.min(me)).floor()) - Vector2i(PAD, PAD)
	var e := Vector2i((at.max(me)).ceil()) + Vector2i(PAD, PAD)
	# نسخة من الحيطان القريبة من الخط (النسخ رخيص، والفرز في الخيط)
	var lists := []
	for i in range(floori(o.x / Collision.CG), floori(e.x / Collision.CG) + 1):
		for j in range(floori(o.y / Collision.CG), floori(e.y / Collision.CG) + 1):
			var l: Variant = Collision.grid.get(Vector2i(i, j))
			if l != null: lists.append((l as Array).duplicate())
	var pools := []
	for h: Dictionary in WorldData.hafirs: pools.append(Vector3(h["x"], h["z"], float(h["r"]) + 2.0))
	_job = {"o": o, "n": e - o, "lists": lists, "pools": pools, "at": at, "me": me}
	_task = WorkerThreadPool.add_task(solve.bind(_job), false, "camel")

func _take_plan() -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task): return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_path.assign(_job.get("path", []))
	_whole = _job.get("whole", false)
	_job = {}
	_since = 0.0

static func _straight(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 0.7))
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / n)
		var p := Vector3(q.x, 0, q.y)
		if Collision.collide(p, RAD).distance_squared_to(p) > 1e-6 or WorldData.in_hafir(q.x, q.y, 2.0): return false
	return true

## الشغل كلو هنا في الخيط: بيقرا القاموس بتاعو بس
static func solve(j: Dictionary) -> void:
	var o: Vector2i = j["o"]
	var n: Vector2i = j["n"]
	var g := AStarGrid2D.new()
	g.region = Rect2i(Vector2i.ZERO, n)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	var cols := {}
	for l: Array in j["lists"]: for c: Collision.Col in l: if not c.roof: cols[c] = true
	for c: Collision.Col in cols:
		var ex := (absf(c.hx * c.c) + absf(c.hz * c.s) if c.box else c.r) + RAD
		var ez := (absf(c.hx * c.s) + absf(c.hz * c.c) if c.box else c.r) + RAD
		for x in range(maxi(0, floori(c.x - ex - o.x)), mini(n.x, ceili(c.x + ex - o.x) + 1)):
			for y in range(maxi(0, floori(c.z - ez - o.y)), mini(n.y, ceili(c.z + ez - o.y) + 1)):
				var dx := o.x + x - c.x
				var dz := o.y + y - c.z
				var hit := dx * dx + dz * dz < (c.r + RAD) * (c.r + RAD)
				if c.box: hit = absf(dx * c.c - dz * c.s) < c.hx + RAD and absf(dx * c.s + dz * c.c) < c.hz + RAD
				if hit: g.set_point_solid(Vector2i(x, y))
	for h: Vector3 in j["pools"]:
		for x in range(maxi(0, floori(h.x - h.z - o.x)), mini(n.x, ceili(h.x + h.z - o.x) + 1)):
			for y in range(maxi(0, floori(h.y - h.z - o.y)), mini(n.y, ceili(h.y + h.z - o.y) + 1)):
				if Vector2(o.x + x - h.x, o.y + y - h.y).length() < h.z: g.set_point_solid(Vector2i(x, y))
	var at: Vector2 = j["at"]
	var me: Vector2 = j["me"]
	var a := _free(g, n, at - Vector2(o), 0.0, 5, at - Vector2(o))
	var b := _free(g, n, me - Vector2(o), 2.2, 6, at - Vector2(o))
	if a.x < 0 or b.x < 0: j["path"] = []; j["whole"] = false; return
	var ids := g.get_id_path(a, b, true)
	var out: Array[Vector2] = []
	var i := 0
	while i < ids.size() - 1:                      # نقطّع الزوايا: أبعد نقطة بنشوفها طوالي
		var k := i + 1
		while k + 3 < ids.size() and k - i < 45 and _see(g, ids[i], ids[k + 3]): k += 3
		out.append(Vector2(ids[k] + o))
		i = k
	j["path"] = out
	j["whole"] = not ids.is_empty() and Vector2(ids[ids.size() - 1] + o).distance_to(me) < 7.0 and ids[ids.size() - 1] == b

## أقرب مربع فاضي على بُعد from أو أكتر من p، وفي جهة الجمل
static func _free(g: AStarGrid2D, n: Vector2i, p: Vector2, from: float, reach: int, toward: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bs := INF
	var c := Vector2i(p.round())
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			var q := c + Vector2i(x, y)
			if q.x < 0 or q.y < 0 or q.x >= n.x or q.y >= n.y or g.is_point_solid(q): continue
			var d := p.distance_to(q)
			if d < from: continue
			var s := d + 0.15 * Vector2(q).distance_to(toward) * (1.0 if from > 0.0 else 0.0)
			if s < bs and (from <= 0.0 or _thin(g, c, q)): bs = s; best = q
	return best

## المكان ده ما ورا حيطة من اللاعب: ما بنعدّي أكتر من مربعين مقفولين (الحيطة الواحدة 2 م بعرض الجمل)
static func _thin(g: AStarGrid2D, a: Vector2i, b: Vector2i) -> bool:
	var m := maxi(absi(b.x - a.x), absi(b.y - a.y))
	var shut := 0
	var open := g.is_in_boundsv(a) and not g.is_point_solid(a)
	for i in range(1, m):
		var q := Vector2i(Vector2(a).lerp(Vector2(b), float(i) / m).round())
		if g.is_in_boundsv(q) and g.is_point_solid(q): shut += 1
	return shut == 0 if open else shut < 3

static func _see(g: AStarGrid2D, a: Vector2i, b: Vector2i) -> bool:
	var m := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in range(1, m):
		var q := Vector2(a).lerp(Vector2(b), float(i) / m)
		# المربعين الحوالين النقطة، عشان ما نحك في ركن
		if g.is_point_solid(Vector2i(q.floor())) or g.is_point_solid(Vector2i(q.ceil())): return false
	return true
