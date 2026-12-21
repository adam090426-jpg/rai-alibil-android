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

static var grid := {}

static func clear() -> void: grid.clear()

static func _insert(col: Col, r: float) -> void:
	for i in range(int(floor((col.x - r) / CG)), int(floor((col.x + r) / CG)) + 1):
		for j in range(int(floor((col.z - r) / CG)), int(floor((col.z + r) / CG)) + 1):
			var k := Vector2i(i, j)
			if not grid.has(k): grid[k] = []
			grid[k].append(col)

static func add_circle(x: float, z: float, r: float) -> void:
	var col := Col.new()
	col.x = x; col.z = z; col.r = r
	_insert(col, r)

static func add_box(x: float, z: float, hx: float, hz: float, ry: float) -> void:
	var col := Col.new()
	col.x = x; col.z = z; col.hx = hx; col.hz = hz; col.c = cos(ry); col.s = sin(ry); col.box = true
	_insert(col, sqrt(hx * hx + hz * hz) + 1.0)

## يدفع النقطة p (نصف قطرها r) لبره العوائق ويرجّعها
static func collide(p: Vector3, r: float) -> Vector3:
	var l = grid.get(Vector2i(int(floor(p.x / CG)), int(floor(p.z / CG))))
	if l == null: return p
	for col: Col in l:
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
