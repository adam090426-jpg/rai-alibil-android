class_name Collision
extends RefCounted
## تصادم بسيط وسريع: دوائر (أشجار، قطاطي) + مستطيلات مدوّرة (حيطان، بيوت) في شبكة 8 متر.
## ما بنستعمل فيزياء المحرك هنا عشان العالم فيه آلاف العوائق والتلفون محتاج يكون خفيف.

const CG := 8.0

class Col:
	var x: float
	var z: float
	var r: float
	var box := false
	var hx: float
	var hz: float
	var c: float
	var s: float
	# للكاميرا بس: العائق من lo لحدي top متر فوق الأرض (top = 0: ما بيحجب الكاميرا، زي الشوالات والأعمدة)
	var top := 0.0
	var lo := -2.0
	var roof := false          # سقف مظلة: الراعي بيمشي تحتو، والكاميرا ما بتخترقو

static var grid := {}

static func clear() -> void: grid.clear(); rec = []

## البيوت بتتحسب في خيط تاني (world_builder): العوائق والأبواب بتتلمّ هنا، والخيط الأساسي بيسجّلها بعدين
static var rec: Array = []
static func off_main() -> bool: return OS.get_thread_caller_id() != OS.get_main_thread_id()

static func _insert(col: Col, r: float) -> void:
	if off_main(): rec.append(_insert.bind(col, r)); return
	for i in range(int(floor((col.x - r) / CG)), int(floor((col.x + r) / CG)) + 1):
		for j in range(int(floor((col.z - r) / CG)), int(floor((col.z + r) / CG)) + 1):
			var k := Vector2i(i, j)
			if not grid.has(k): grid[k] = []
			grid[k].append(col)

static func add_circle(x: float, z: float, r: float, top := 0.0) -> void:
	var col := Col.new()
	col.x = x; col.z = z; col.r = r; col.top = top
	col.hx = r * 0.87; col.hz = r * 0.87; col.c = 1.0; col.s = 0.0       # القطية للكاميرا مربع قريب من مقاسها
	_insert(col, r)

static func add_box(x: float, z: float, hx: float, hz: float, ry: float, top := 0.0) -> void:
	var col := Col.new()
	col.x = x; col.z = z; col.hx = hx; col.hz = hz; col.c = cos(ry); col.s = sin(ry); col.box = true; col.top = top
	_insert(col, sqrt(hx * hx + hz * hz) + 1.0)

## سقف مظلة أو برندة (من lo لحدي top فوق الأرض): للكاميرا بس
static func add_roof(x: float, z: float, hx: float, hz: float, ry: float, lo: float, top: float) -> void:
	var col := Col.new()
	col.x = x; col.z = z; col.hx = hx; col.hz = hz; col.c = cos(ry); col.s = sin(ry); col.box = true
	col.lo = lo; col.top = top; col.roof = true
	_insert(col, sqrt(hx * hx + hz * hz) + 1.0)

## من a لـ b: كم من المسافة (0 لـ 1) فاضي قبل أول حيطة أو سقف. m = المسافة البتفضل بين الكاميرا والحيطة
static func sight(a: Vector3, b: Vector3, m: float) -> float:
	var d := b - a
	var best := 1.0
	var n := maxi(1, ceili(Vector2(d.x, d.z).length() / 2.0))
	var last := Vector2i(1 << 30, 0)
	for i in n + 1:
		if float(i - 1) / n > best: break
		var p := a + d * (float(i) / n)
		var k := Vector2i(int(floor(p.x / CG)), int(floor(p.z / CG)))
		if k == last: continue
		last = k
		var l = grid.get(k)
		if l == null: continue
		for col: Col in l:
			if col.top > 0.0: best = minf(best, _hit(col, a, d, m))
	return best

static func _hit(col: Col, a: Vector3, d: Vector3, m: float) -> float:
	var dx := a.x - col.x
	var dz := a.z - col.z
	var o := Vector3(dx * col.c - dz * col.s, 0.0, dx * col.s + dz * col.c)
	var v := Vector3(d.x * col.c - d.z * col.s, d.y, d.x * col.s + d.z * col.c)
	if minf(o.x, o.x + v.x) > col.hx + m or maxf(o.x, o.x + v.x) < -col.hx - m: return 1.0
	if minf(o.z, o.z + v.z) > col.hz + m or maxf(o.z, o.z + v.z) < -col.hz - m: return 1.0
	var h := (col.top - col.lo) * 0.5
	o.y = a.y - WorldData.get_height(col.x, col.z) - (col.top + col.lo) * 0.5
	# الراعي لازق في الحيطة: الهامش بيقل لحدي بُعدو منها
	var sep := maxf(maxf(absf(o.x) - col.hx, absf(o.z) - col.hz), absf(o.y) - h)
	if sep < 0.02: return 1.0
	m = minf(m, sep - 0.01)
	var e := Vector3(col.hx + m, h + m, col.hz + m)
	var t0 := 0.0
	var t1 := 1.0
	for i in 3:
		if absf(v[i]) < 1e-6:
			if absf(o[i]) >= e[i]: return 1.0
			continue
		var p := (-e[i] - o[i]) / v[i]
		var q := (e[i] - o[i]) / v[i]
		t0 = maxf(t0, minf(p, q)); t1 = minf(t1, maxf(p, q))
		if t0 > t1: return 1.0
	return t0

## نفس collide لكن بيشوف كل المربعات البتلمسها الدايرة: الشجرة الجنب حد المربع ما بتظهر فجأة (للمركبات)
static func collide_wide(p: Vector3, r: float) -> Vector3:
	var a := Vector2i(floori((p.x - r) / CG), floori((p.z - r) / CG))
	var b := Vector2i(floori((p.x + r) / CG), floori((p.z + r) / CG))
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			var l = grid.get(Vector2i(i, j))
			if l != null: p = _push_out(l, p, r)
	return p

## يدفع النقطة p (نصف قطرها r) لبره العوائق ويرجّعها
static func collide(p: Vector3, r: float) -> Vector3:
	var l = grid.get(Vector2i(int(floor(p.x / CG)), int(floor(p.z / CG))))
	return p if l == null else _push_out(l, p, r)

static func _push_out(l: Array, p: Vector3, r: float) -> Vector3:
	for col: Col in l:
		if col.roof: continue
		var dx := p.x - col.x
		var dz := p.z - col.z
		if col.box:
			var lx := dx * col.c - dz * col.s
			var lz := dx * col.s + dz * col.c
			var qx := clampf(lx, -col.hx, col.hx)
			var qz := clampf(lz, -col.hz, col.hz)
			var ex := lx - qx
			var ez := lz - qz
			var d2 := ex * ex + ez * ez
			if d2 >= r * r: continue
			var nx: float
			var nz: float
			if d2 > 1e-8:
				var d := sqrt(d2)
				var k := (r - d) / d
				nx = lx + ex * k; nz = lz + ez * k
			elif col.hx - absf(lx) < col.hz - absf(lz):
				nx = (signf(lx) if lx != 0.0 else 1.0) * (col.hx + r); nz = lz
			else:
				nz = (signf(lz) if lz != 0.0 else 1.0) * (col.hz + r); nx = lx
			p.x = col.x + nx * col.c + nz * col.s
			p.z = col.z - nx * col.s + nz * col.c
		else:
			var d2 := dx * dx + dz * dz
			var mn := r + col.r
			if d2 < mn * mn and d2 > 1e-8:
				var d := sqrt(d2)
				var k := (mn - d) / d
				p.x += dx * k; p.z += dz * k
	return p
