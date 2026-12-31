class_name HallShops
extends RefCounted
## محلات السوق المسقوف (MarketHall): غرفة صغيرة بعمق حقيقي ورا كل باب، وبضاعتها حسب القسم.
## نفس مواعيد باقي الدكاكين: الباب بيختفي لما المحل يفتح والبضاعة بتظهر (shop_open.gdshader)، من غير أي حساب في الفريم.
## المحلي: الباب عند z = 0، الوش +z، والمحل لجوه لحدي z = -DEEP.

const W := 0.98                 # نص فتحة المحل
const H := 2.3
const DEEP := 1.25
const FLOOR := 0.17
const BRIGHT := ["b8402c", "d8a838", "3f7f4c", "3f6fa0", "e6dcc6", "9a5a2c", "c86a90", "f0c85a", "5a8fb8", "8a4a7a"]

static var _made := {}
static var _mats := {}

static func mesh(key: String) -> ArrayMesh:
	if not _made.has(key):
		match key:
			"pair": _made[key] = _pair()
			"door": _made[key] = _door()
			"wide": _made[key] = _pair(2.5, 2.75, 3.42)
			"trim": _made[key] = trim()
			_: _made[key] = _shop(int(key))
	return _made[key]

## door: خامة الباب المقفول (بيختفي والمحل فاتح)
static func mat(door: bool) -> ShaderMaterial:
	if not _mats.has(door):
		var m := Props.shop_open_mat()
		m.set_shader_parameter("closed_door", door)
		_mats[door] = m
	return _mats[door]

static func _quad(k: MeshKit, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void: Props._q(k, a, b, c, d, col)

## دكانين ضهر لضهر: 4 م عرض × 5.6 م، وفي كل جهة فتحة وغرفة وراها
## وش محل واحد بفتحة وغرفة وراها. p = (x، y، z لقدّام) → مكان في المجسم، hw = نص عرض المحل
static func face(k: MeshKit, p: Callable, hw: float, top: float, col: Color) -> void:
	var dark := col * Color(0.52, 0.47, 0.41)
	var wall := func(x0: float, x1: float, y0: float, y1: float, z: float, cc: Color) -> void:
		_quad(k, p.call(x0, y0, z), p.call(x0, y1, z), p.call(x1, y1, z), p.call(x1, y0, z), cc)
	wall.call(-hw, -W, 0.0, top, 0.0, col)
	wall.call(W, hw, 0.0, top, 0.0, col)
	wall.call(-W, W, H, top, 0.0, col)
	wall.call(-W, W, 0.0, H, -DEEP, dark)
	_quad(k, p.call(-W, 0, 0), p.call(-W, H, 0), p.call(-W, H, -DEEP), p.call(-W, 0, -DEEP), dark * 1.15)
	_quad(k, p.call(W, 0, -DEEP), p.call(W, H, -DEEP), p.call(W, H, 0), p.call(W, 0, 0), dark * 1.15)
	_quad(k, p.call(-W, H, -DEEP), p.call(-W, H, 0), p.call(W, H, 0), p.call(W, H, -DEEP), dark * 0.8)
	_quad(k, p.call(-W, FLOOR, 0), p.call(-W, FLOOR, -DEEP), p.call(W, FLOOR, -DEEP), p.call(W, FLOOR, 0), Color(0.5, 0.43, 0.36))

static func _pair(hw := 2.0, top := 3.62, ridge := 0.0) -> ArrayMesh:
	var k := MeshKit.new(48)
	for s: float in [1.0, -1.0]:
		face(k, func(x: float, y: float, z: float) -> Vector3: return Vector3(x * s, y, (2.8 + z) * s), hw, top, Color.WHITE)
		var side := Color(0.88, 0.88, 0.88)
		_quad(k, Vector3(hw * s, 0, 2.8 * s), Vector3(hw * s, top, 2.8 * s), Vector3(hw * s, top, -2.8 * s), Vector3(hw * s, 0, -2.8 * s), side)
		if ridge > 0.0:
			for v: Vector3 in [Vector3(hw * s, top, 2.8 * s), Vector3(hw * s, ridge, 0), Vector3(hw * s, top, -2.8 * s)]:
				k.verts.append(v); k.cols.append(side)
	return k.commit()

## الحاجات البارزة من الوش (قريب بس): كتفين وعتبة خشب وإطار ودرجة وكعب. اللون من النسخة = لون الحيطة
static func trim() -> ArrayMesh:
	var k := MeshKit.new(73)
	var w := Color.WHITE
	var wood := Color(0.42, 0.36, 0.31)
	for s: float in [-1.0, 1.0]:
		Props._slab(k, s * 1.965, 0.0, 0.07, 2.36, 0.15, w)
		Props._slab(k, s * 1.965, 0.0, 0.1, 0.5, 0.18, w * 0.8)
		Props._slab(k, s * 0.955, FLOOR, 0.055, H - FLOOR, 0.1, wood)
		Props._panel(k, s * 1.46, 0.0, 0.03, 0.94, 0.44, w * 0.74)
	Props._slab(k, 0.0, H - 0.03, 2.2, 0.1, 0.13, wood)
	Props._slab(k, 0.0, H + 0.07, 4.0, 0.05, 0.17, w * 0.95)
	Props._slab(k, 0.0, 0.0, 2.3, FLOOR, 0.4, w * 0.82)
	return k.commit()

## الألوان في UV عشان لون النسخة يلوّن الباب بس. leaf = من ياتو نقطة بتبدا الضلف
static func _commit(k: MeshKit, leaf: int) -> ArrayMesh:
	var arr := k.commit().surface_get_arrays(0)
	var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var cl := PackedColorArray()
	for i in k.verts.size():
		var q := k.cols[i]
		uv.append(Vector2(q.r, q.g)); uv2.append(Vector2(q.b, 1.0 if i >= leaf else 0.0)); cl.append(q if i >= leaf else Color.WHITE)
	arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = uv2; arr[Mesh.ARRAY_COLOR] = cl
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## ضلفة باب حديد: عوارض، ومستطيلين بارزين (خط غامق وجوه فاتح)
static func leaf(k: MeshKit, x: float, z: float, c: Color) -> void:
	Props._panel(k, x, 0.12, z, 0.95, H - 0.16, c)
	for y: float in [0.3, 1.16, 2.0]: Props._panel(k, x, y, z + 0.012, 0.95, 0.06, c * 0.84)
	for y: float in [0.46, 1.32]:
		Props._panel(k, x, y, z + 0.006, 0.74, 0.58, c * 0.8)
		Props._panel(k, x, y + 0.04, z + 0.01, 0.66, 0.5, c * 0.95)
	Props._panel(k, x - 0.45, 0.12, z + 0.014, 0.04, H - 0.16, c * 0.8)
	Props._panel(k, x + 0.45, 0.12, z + 0.014, 0.04, H - 0.16, c * 0.8)

static func _door() -> ArrayMesh:
	var k := MeshKit.new(51)
	Props._panel(k, 0, 0.1, 0.02, W * 2.0 + 0.1, H - 0.08, Color("3c3630"))
	var a := k.verts.size()
	for s: float in [-1.0, 1.0]:
		var c := Color(1, 1, 1) if s < 0.0 else Color(0.92, 0.92, 0.92)
		leaf(k, s * 0.495, 0.05, c)
	Props._panel(k, 0.12, 1.06, 0.075, 0.09, 0.13, Color(0.35, 0.3, 0.2))        # القفل
	return _commit(k, a)

## حاجة على الرف: وش وضهر فوق (الباقي ما بيبان)
static func _good(k: MeshKit, x: float, y: float, z: float, w: float, h: float, d: float, col: Color) -> void:
	Props._panel(k, x, y, z, w, h, col)
	_quad(k, Vector3(x - w * 0.5, y + h, z), Vector3(x - w * 0.5, y + h, z - d), Vector3(x + w * 0.5, y + h, z - d), Vector3(x + w * 0.5, y + h, z), col.lightened(0.12))

static func _shop(what: int) -> ArrayMesh:
	var k := MeshKit.new(60 + what)
	var rng := RandomNumberGenerator.new(); rng.seed = 40 + what
	var wood := Color("7a5a3c")
	var pick := func(from: Array) -> Color: return Color(str(from[rng.randi() % from.size()])).lightened(rng.randf_range(-0.06, 0.08))
	var shelves := [0.62, 1.06, 1.5, 1.92] if what != MarketHall.WEAR else [0.42]
	for y: float in shelves: _good(k, 0.0, y - 0.04, -0.86, W * 2.0 - 0.04, 0.04, 0.36, wood)
	# الطربيزة على اليمين، والباب فاضي على الشمال
	var bench := Color("8a6a48")
	if what != MarketHall.WEAR:
		k.box(Vector3(1.24, 0.78, 0.42), bench, MeshKit.T(Vector3(-0.32, 0.49, -0.12)))
		_good(k, -0.32, 0.88, 0.12, 1.32, 0.05, 0.5, bench.lightened(0.15))
	match what:
		MarketHall.CLOTH:
			for y: float in shelves:
				for i in 6:
					var h := 0.0
					for j in 3:
						var t := rng.randf_range(0.08, 0.11)
						_good(k, -0.8 + i * 0.32, y + h, -0.88 + rng.randf() * 0.03, 0.29, t - 0.012, 0.3, pick.call(BRIGHT)); h += t
			for s: float in [-1.0, 1.0]:                        # توبات منشورة على الجنبين
				for i in 3:
					var c: Color = pick.call(BRIGHT)
					var z := -0.15 - i * 0.24
					_quad(k, Vector3(s * 0.93, 0.95, z), Vector3(s * 0.95, 2.2, z), Vector3(s * 0.95, 2.2, z - 0.2), Vector3(s * 0.9, 0.95, z - 0.22), c)
			for i in 4: _good(k, -0.8 + i * 0.32, 0.93, 0.06, 0.28, 0.1 + 0.05 * (i % 2), 0.36, pick.call(BRIGHT))
		MarketHall.SPICE:
			for y: float in shelves:
				for i in 9:
					var h := rng.randf_range(0.18, 0.3)
					var x := -0.84 + i * 0.21
					var c: Color = pick.call(["8a3a24", "b98a44", "6b4a30", "c8b486", "d8902c", "5e6a38", "c9a24a", "7a2f4a"])
					Props._panel(k, x, y, -0.88, 0.16, h, c)
					Props._panel(k, x, y + h, -0.885, 0.1, 0.05, Color("d8b04a") if i % 2 else Color("e8e2d4"))
			for i in 5: k.cyl(0.01, 0.14, 0.2, 6, Color(["a83a20", "d09028", "6b4a30", "c8b070", "7a8a3a"][i]), MeshKit.T(Vector3(-0.82 + i * 0.25, 1.03, -0.1)), 0.03, false)
		MarketHall.WEAR:
			Props._panel(k, 0, 2.08, -0.7, W * 2.0, 0.04, Color("b0b4b6"))
			for i in 10:
				var x := -0.84 + i * 0.187
				var h := rng.randf_range(0.8, 1.15)
				var c: Color = pick.call(BRIGHT + ["f0ece0", "f0ece0"])
				var z := -0.72 + 0.06 * (i % 2)
				_quad(k, Vector3(x - 0.14, 2.08 - h, z + 0.05), Vector3(x - 0.09, 2.08, z), Vector3(x + 0.09, 2.08, z), Vector3(x + 0.14, 2.08 - h, z + 0.05), c)
				Props._panel(k, x, 1.94 - h * 0.1, z + 0.03, 0.03, 0.1, c.darkened(0.35))
			for r in 2:                                         # مراكيب وجزم
				for i in 7: _good(k, -0.78 + i * 0.26, 0.42 - r * 0.3, -0.68 + r * 0.34, 0.18, 0.08, 0.24, pick.call(["5a3820", "8a5a30", "2c2622", "a8743c", "c8b48a"]))
		MarketHall.POTS:
			for y: float in shelves:
				for i in 5:
					var tin: bool = rng.randf() < 0.55
					var c: Color = Color("c3c9cc").darkened(rng.randf() * 0.15) if tin else pick.call(["3a7fb0", "c23b2a", "3f9a5a", "e0b030", "e6e0d2"])
					var rad := rng.randf_range(0.12, 0.165)
					k.cyl(rad, rad * (1.0 if tin else 0.75), rng.randf_range(0.18, 0.32), 6, c, MeshKit.T(Vector3(-0.76 + i * 0.38, y + 0.14, -0.98)), 0.0, true)
			for i in 4: k.cyl(0.13, 0.08, 0.16, 6, Color("b9bfc2").darkened(0.1 * (i % 2)), MeshKit.T(Vector3(-0.66 + i * 0.44, 2.05, -0.2)), 0.0, false)
			for i in 3: k.cyl(0.17, 0.11, 0.14, 7, Color(["e0b030", "c3c9cc", "3a7fb0"][i]), MeshKit.T(Vector3(-0.72 + i * 0.4, 1.0, -0.1)), 0.0, true)
		_:
			for y: float in shelves:
				var x := -0.92
				while x < 0.8:
					var w := rng.randf_range(0.1, 0.2)
					var tall := rng.randf_range(0.16, 0.34)
					_good(k, x + w * 0.5, y, -0.88 + rng.randf() * 0.04, w - 0.014, tall, 0.2, pick.call(BRIGHT))
					if rng.randf() < 0.5: Props._panel(k, x + w * 0.5, y + tall * 0.35, -0.835, w * 0.7, tall * 0.25, Color("f0ead8"))
					x += w
			for i in 5: k.cyl(0.06, 0.06, 0.18, 6, Color("c8842a") if i < 3 else Color("e8dfc8"), MeshKit.T(Vector3(-0.82 + i * 0.15, 1.02, 0.0)), 0.0, true)       # عسل
			_good(k, 0.1, 0.93, 0.02, 0.3, 0.2, 0.2, Color("7f8f98"))
			for i in 2: k.box(Vector3(0.36, 0.5, 0.34), Color("c8b088"), MeshKit.T(Vector3(0.62, 0.35, -0.62 + i * 0.4)), 0.05)
	var a := k.verts.size()
	for s: float in [-1.0, 1.0]:                                # الضلفتين مفتوحات على الحيطة
		leaf(k, s * (W + 0.48), 0.05, Color.WHITE)
	return _commit(k, a)
