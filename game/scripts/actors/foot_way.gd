class_name FootWay
extends RefCounted
## درب زول ماشي برجليهو بين الحيطان والأبواب (A* على مربعات 40 سم، في خيط براهو). بشير بيستعملو (buddy.gd).
## من نص الأوضة بيطلع من الباب، ومن الحوش بيطلع من البوابة، وما بيمشي على الحيطة.

const CELL := 0.4
const RAD := 0.38
const PAD := 22.0

var path: Array[Vector2] = []
var whole := true                       # وصل للهدف، ما أقرب مكان ليهو
var rad := RAD                          # عرض الماشي: خط الدليل بيستعمل أوسع للعربية
var _task := -1
var _job := {}

func busy() -> bool: return _task >= 0

func stop() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	path.clear()

## نبدا الحساب
func plan(a: Vector2, b: Vector2) -> void:
	stop()
	var o := a.min(b) - Vector2(PAD, PAD)
	var e := a.max(b) + Vector2(PAD, PAD)
	var lists := []
	for i in range(floori(o.x / Collision.CG), floori(e.x / Collision.CG) + 1):
		for j in range(floori(o.y / Collision.CG), floori(e.y / Collision.CG) + 1):
			var l: Variant = Collision.grid.get(Vector2i(i, j))
			if l != null: lists.append((l as Array).duplicate())
	var pools := []
	for h: Dictionary in WorldData.hafirs: pools.append(Vector3(h["x"], h["z"], float(h["r"]) + 0.8))
	_job = {"o": o, "n": Vector2i(((e - o) / CELL).ceil()), "lists": lists, "pools": pools, "a": a, "b": b, "rad": rad}
	_task = WorkerThreadPool.add_task(_solve.bind(_job), true, "foot")

## خلص؟ بتختّ الدرب في path
func take() -> bool:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task): return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	path.assign(_job["path"]); whole = _job["whole"]
	_job = {}
	return true

static func _solve(j: Dictionary) -> void:
	var o: Vector2 = j["o"]
	var n: Vector2i = j["n"]
	var R: float = j["rad"]
	var g := AStarGrid2D.new()
	g.region = Rect2i(Vector2i.ZERO, n)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	var cols := {}
	for l: Array in j["lists"]: for c: Collision.Col in l: if not c.roof: cols[c] = true
	for c: Collision.Col in cols:
		var ex := (absf(c.hx * c.c) + absf(c.hz * c.s) if c.box else c.r) + R
		var ez := (absf(c.hx * c.s) + absf(c.hz * c.c) if c.box else c.r) + R
		for x in range(maxi(0, ceili((c.x - ex - o.x) / CELL)), mini(n.x, floori((c.x + ex - o.x) / CELL) + 1)):
			for y in range(maxi(0, ceili((c.z - ez - o.y) / CELL)), mini(n.y, floori((c.z + ez - o.y) / CELL) + 1)):
				var dx := o.x + x * CELL - c.x
				var dz := o.y + y * CELL - c.z
				var hit := dx * dx + dz * dz < (c.r + R) * (c.r + R)
				if c.box: hit = absf(dx * c.c - dz * c.s) < c.hx + R and absf(dx * c.s + dz * c.c) < c.hz + R
				if hit: g.set_point_solid(Vector2i(x, y))
	for h: Vector3 in j["pools"]:
		for x in range(maxi(0, ceili((h.x - h.z - o.x) / CELL)), mini(n.x, floori((h.x + h.z - o.x) / CELL) + 1)):
			for y in range(maxi(0, ceili((h.y - h.z - o.y) / CELL)), mini(n.y, floori((h.y + h.z - o.y) / CELL) + 1)):
				if Vector2(o.x + x * CELL - h.x, o.y + y * CELL - h.y).length() < h.z: g.set_point_solid(Vector2i(x, y))
	var a := _free(g, n, (j["a"] - o) / CELL)
	var b := _free(g, n, (j["b"] - o) / CELL)
	j["path"] = []; j["whole"] = false
	if a.x < 0 or b.x < 0: return
	var ids := g.get_id_path(a, b, true)
	var out := []
	var i := 0
	while i < ids.size() - 1:
		var k := i + 1
		while k + 2 < ids.size() and k - i < 60 and _see(g, ids[i], ids[k + 2]): k += 2
		out.append(o + Vector2(ids[k]) * CELL)
		i = k
	j["path"] = out
	j["whole"] = not ids.is_empty() and ids[-1] == b

static func _free(g: AStarGrid2D, n: Vector2i, p: Vector2) -> Vector2i:
	var c := Vector2i(p.round())
	var best := Vector2i(-1, -1)
	var bd := INF
	for x in range(-9, 10):
		for y in range(-9, 10):
			var q := c + Vector2i(x, y)
			if q.x < 0 or q.y < 0 or q.x >= n.x or q.y >= n.y or g.is_point_solid(q): continue
			var d := p.distance_squared_to(q)
			if d < bd: bd = d; best = q
	return best

static func _see(g: AStarGrid2D, a: Vector2i, b: Vector2i) -> bool:
	var m := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in range(1, m):
		var q := Vector2(a).lerp(Vector2(b), float(i) / m)
		if g.is_point_solid(Vector2i(q.floor())) or g.is_point_solid(Vector2i(q.ceil())): return false
	return true
