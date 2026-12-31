class_name StoreBuilder
extends RefCounted
## شكل المخزن: أوض أو عنبر بحيطان وسقف زنك وأبواب واسعة فاتحة، بتخش جوه. والكراتين الرصّات البتزيد وتنقص (core/stores.gd).
## الحيطان والزنك في نفس MultiMesh البلاطة (FacilityBuilder)، والرصّات MultiMesh واحد لكل مخزن، قريب بس.

const PILE := 45                         # كراتين الرصّة: 3 × 3 × 5
const PW := Vector2(1.5, 1.05)
const STEP := Vector2(1.64, 1.16)
static var _mesh: ArrayMesh

static func dir(f: Dictionary, l: Vector2) -> Vector2:
	var c := cos(float(f["ry"])); var s := sin(float(f["ry"]))
	return Vector2(l.x * c + l.y * s, -l.x * s + l.y * c)
static func world(f: Dictionary, l: Vector2) -> Vector2: return Vector2(f["x"], f["z"]) + dir(f, l)

## [العرض، العمق، الزاوية]: الوش لنص الحوش
static func frame(b: Array) -> Array:
	var w: float = b[2]; var d: float = b[3]; var a: float = b[4]
	if w < d: a += PI * 0.5; var t := w; w = d; d = t
	if Vector2(sin(a), cos(a)).dot(Vector2(-float(b[0]), -float(b[1]))) < 0.0: a += PI
	return [w, d, a]
static func _big(w: float) -> bool: return w > 11.0
static func _doors(w: float) -> int: return 1 if w < 15.0 else (2 if w < 26.0 else 3)

static func room(F: FacilityBuilder, L: Dictionary, st: Dictionary, b: Array, col: Color, zc: Color, col_on: bool) -> void:
	var q := frame(b)
	var w: float = q[0]; var d: float = q[1]; var a: float = q[2]
	var big := _big(w)
	var H := 4.4 if big else 3.1
	var dw := 3.3 if big else 1.6
	var dh := 3.3 if big else 2.25
	var T := 0.26
	var ry: float = F._ry + a
	var y: float = F._y - 0.1
	var shut := Color(str(st["shut"]))
	var put := func(u: float, v: float, sw: float, sd: float, lo: float, hi: float, c: Color, solid := true) -> void:
		var p: Vector2 = F._at(b, u, v, a)
		L["wall"].add(p.x, y + lo, p.y, ry, sw, hi - lo, c, 0, 0, sd)
		if solid and col_on: Collision.add_box(p.x, p.y, sw * 0.5, sd * 0.5, ry, hi)
	put.call(0.0, 0.0, w - 0.1, d - 0.1, 0.0, 0.16, Color("9a9284"), false)                  # الأرضية
	put.call(0.0, -d * 0.5 + T * 0.5, w, T, 0.0, H + 0.15, col)
	for s: float in [-1.0, 1.0]:
		put.call(s * (w - T) * 0.5, -d * 0.25, T, d * 0.5, 0.0, H + 0.08, col)
		put.call(s * (w - T) * 0.5, d * 0.25, T, d * 0.5, 0.0, H - 0.08, col)
	var n := _doors(w)
	var x := -w * 0.5
	for i in n + 1:
		var u := w * ((i + 0.5) / n - 0.5)
		var to := u - dw * 0.5 if i < n else w * 0.5
		put.call((x + to) * 0.5, d * 0.5 - T * 0.5, to - x, T, 0.0, H - 0.15, col)
		if i == n: break
		put.call(u, d * 0.5 - T * 0.5, dw, T, dh, H - 0.15, col, false)
		# الضلفة: حديد مفتوح على جنب
		if big: put.call(u - dw * 0.5 - 1.35, d * 0.5 + 0.07, 2.6, 0.08, 0.1, dh, shut, false)
		else: put.call(u - dw * 0.5 - 0.06, d * 0.5 + 0.5, 0.07, 0.95, 0.1, dh, shut, false)
		x = u + dw * 0.5
	var tilt := 0.04
	var c := F._at(b, 0, 0.15, a)
	DistrictBuilder.sheet(L["zinc"], c.x, y + H + 0.06, c.y, ry, tilt, w + 0.6, d + 1.0, zc)
	if col_on: Collision.add_roof(c.x, c.y, w * 0.5 + 0.3, d * 0.5 + 0.5, ry, H - 0.3, H + 0.4)

# ------------------------------------------------------------------ الرصّات
## أماكن الرصّات بالمحلي [مكان، زاوية]: من الحيطة الورا لقدام، والباب بيفضل فاضي
static func slots(f: Dictionary, most: int) -> Array:
	var all := []
	for b: Array in f["blocks"]:
		var q := frame(b)
		var w: float = q[0]; var d: float = q[1]; var a: float = q[2]
		var nx := int((w - 0.7) / STEP.x)
		var nz := int((d - 0.45 - (2.3 if _big(w) else 1.45)) / STEP.y)
		for j in nz:
			for i in nx:
				var u := (i - (nx - 1) * 0.5) * STEP.x
				var v := -d * 0.5 + 0.42 + PW.y * 0.5 + j * STEP.y
				all.append([j, Vector2(float(b[0]) + u * cos(a) + v * sin(a), float(b[1]) - u * sin(a) + v * cos(a)), a, all.size()])
	all.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0] or (p[0] == q[0] and p[3] < q[3]))
	return all.slice(0, most).map(func(p: Array) -> Array: return [p[1], p[2]])

static func pile() -> ArrayMesh:
	if _mesh: return _mesh
	var k := MeshKit.new(78)
	for i in 5: k.box(Vector3(1.5 - 0.03 * (i % 2), 0.255, 1.05 - 0.02 * ((i + 1) % 2)), Color(["8a6238", "94693d", "7f5a33"][i % 3]), MeshKit.T(Vector3(0.01 * sin(i * 2.0), 0.13 + i * 0.268, 0)), 0.04)
	for s: float in [-1.0, 1.0]:                                  # حدود الكراتين
		for x: float in [-0.25, 0.25]: k.box(Vector3(0.018, 1.33, 0.012), Color("4f361c"), MeshKit.T(Vector3(x, 0.67, s * 0.526)))
		for z: float in [-0.175, 0.175]: k.box(Vector3(0.012, 1.33, 0.018), Color("4f361c"), MeshKit.T(Vector3(s * 0.751, 0.67, z)))
	for i in 30:                                                  # الصفق الأخضر فوق
		var a := i * 2.39996
		var r := sqrt((i + 0.5) / 30.0)
		k.sphere(0.13, 4, 2, Color(["24481b", "2f5a22", "3b6b28", "1e3f18"][i % 4]), MeshKit.T(Vector3(cos(a) * 0.70 * r, 1.345 + 0.04 * (1.0 - r), sin(a) * 0.48 * r), Vector3(0.25 * sin(i * 1.9), a * 1.7, 0.3 * cos(i * 2.7)), Vector3(1.3, 0.1, 0.6)), 0.08)
	_mesh = k.commit()
	return _mesh

static func pile_node(most: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pile(); mm.instance_count = most; mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm; mi.material_override = MeshKit.material(); mi.visibility_range_end = 95.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func fill(mi: MultiMeshInstance3D, f: Dictionary, at: Array, n: int) -> void:
	var y: float = WorldData.get_height(f["x"], f["z"]) + 0.06
	var k := mini(at.size(), ceili(n / float(PILE)))
	mi.visible = k > 0
	mi.multimesh.visible_instance_count = k
	for i in k:
		var p := world(f, at[i][0])
		var part := clampf((n - i * PILE) / float(PILE), 0.2, 1.0)      # آخر رصّة: على قدرها
		mi.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(f["ry"]) + at[i][1]) * Basis.from_scale(Vector3(1, ceilf(part * 5.0) / 5.0, 1)), Vector3(p.x, y, p.y)))

static func push(f: Dictionary, at: Array, k: int, p: Vector3, r: float) -> Vector3:
	var h := Vector2(PW.x * 0.5 + 0.08 + r, PW.y * 0.5 + 0.06 + r)
	for i in mini(k, at.size()):
		var a: float = float(f["ry"]) + at[i][1]
		var d := Vector2(p.x, p.z) - world(f, at[i][0])
		var l := Vector2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a))
		if absf(l.x) >= h.x or absf(l.y) >= h.y: continue
		if h.y - l.y < h.x - absf(l.x) + 0.35: l.y = h.y               # لقدام (ناحية الباب) أول
		else: l.x = signf(l.x) * h.x
		var o := world(f, at[i][0]) + Vector2(l.x * cos(a) + l.y * sin(a), -l.x * sin(a) + l.y * cos(a))
		p.x = o.x; p.z = o.y
	return p
