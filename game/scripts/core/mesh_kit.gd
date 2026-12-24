class_name MeshKit
extends RefCounted
## أداة بناء مجسمات «لو-بولي» من أشكال بسيطة مدموجة في مجسم واحد بألوان على الرؤوس.
## الاستعمال:  var k := MeshKit.new();  k.cyl(...);  k.box(...);  var mesh := k.commit()

var verts := PackedVector3Array()
var cols := PackedColorArray()
var rng: RandomNumberGenerator
# «بطاقات» الأوراق: مربعات بخامة FoliageAtlas (UV حقيقي) ونورمال كروية من مركز التاج
var c_verts := PackedVector3Array()
var c_cols := PackedColorArray()
var c_uvs := PackedVector2Array()
var c_nors := PackedVector3Array()

func _init(seed_v: int = 7) -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = seed_v

# ---------------------------------------------------------------- تحويلات
## نفس ترتيب three.js: إزاحة × دوران(XYZ) × تكبير
static func T(pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot, EULER_ORDER_XYZ) * Basis.from_scale(scl), pos)

static func S(s: float) -> Vector3: return Vector3(s, s, s)

## غصن: يبدأ من P، مايل بزاوية a عن الرأسي، باتجاه b، وطوله L. يرجّع [التحويل، نهاية الغصن]
static func branch(P: Vector3, a: float, b: float, L: float) -> Array:
	var rot := Basis(Vector3.UP, b) * Basis(Vector3.BACK, -a)
	var m := Transform3D(rot, P) * Transform3D(Basis(), Vector3(0, L / 2.0, 0))
	return [m, P + rot * Vector3(0, L, 0)]

# ---------------------------------------------------------------- إضافة أشكال
func add_mesh(m: Mesh, color: Color, xf: Transform3D = Transform3D.IDENTITY, jitter: float = 0.0) -> void:
	var arr: Array = m.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx = arr[Mesh.ARRAY_INDEX]
	var tri_count: int = (idx.size() if idx != null and idx.size() > 0 else v.size()) / 3
	for t in tri_count:
		rng.randf()                       # (نفس ترتيب العشوائية القديم، عشان أشكال الشجر ما تتغيّر)
		for k in 3:
			var vi: int = idx[t * 3 + k] if idx != null and idx.size() > 0 else t * 3 + k
			var p: Vector3 = xf * v[vi]
			verts.append(p)
			cols.append(_vary(color, p, jitter))

## اختلاف اللون حسب مكان النقطة (مش المثلث) → تدرّج ناعم بدل مربعات
static func _vary(color: Color, p: Vector3, jitter: float) -> Color:
	if jitter <= 0.0: return color
	var j := 1.0 + jitter * sin(p.x * 12.7 + p.y * 7.3 + p.z * 9.1 + sin(p.x * 3.1 - p.z * 4.3) * 2.0)
	return Color(color.r * j, color.g * j, color.b * j)

func cyl(rt: float, rb: float, h: float, seg: int, color: Color, xf := Transform3D.IDENTITY, jitter := 0.0, caps := true) -> void:
	var m := CylinderMesh.new()
	m.top_radius = rt; m.bottom_radius = rb; m.height = h; m.radial_segments = seg; m.rings = 0
	m.cap_top = caps; m.cap_bottom = caps
	add_mesh(m, color, xf, jitter)

func cone(r: float, h: float, seg: int, color: Color, xf := Transform3D.IDENTITY, jitter := 0.0) -> void:
	cyl(0.0, r, h, seg, color, xf, jitter)

func sphere(r: float, seg: int, rings: int, color: Color, xf := Transform3D.IDENTITY, jitter := 0.0, hemi := false) -> void:
	var m := SphereMesh.new()
	m.radius = r; m.height = r * (1.0 if hemi else 2.0); m.radial_segments = seg; m.rings = rings; m.is_hemisphere = hemi
	add_mesh(m, color, xf, jitter)

## كرة خشنة (بديل icosahedron)
func blob(r: float, color: Color, xf := Transform3D.IDENTITY, jitter := 0.1) -> void:
	sphere(r, 7, 4, color, xf, jitter)

func box(size: Vector3, color: Color, xf := Transform3D.IDENTITY, jitter := 0.0) -> void:
	var m := BoxMesh.new()
	m.size = size
	add_mesh(m, color, xf, jitter)

## حلقة مسطحة حول محور Y
func torus(R: float, tube: float, color: Color, xf := Transform3D.IDENTITY, rings := 16, seg := 6) -> void:
	var m := TorusMesh.new()
	m.inner_radius = R - tube; m.outer_radius = R + tube; m.rings = rings; m.ring_segments = seg
	add_mesh(m, color, xf)

## شكل دوراني من بروفايل [(نصف القطر، الارتفاع) ...] من تحت لفوق
func lathe(profile: Array, seg: int, color: Color, xf := Transform3D.IDENTITY, jitter := 0.0) -> void:
	for k in profile.size() - 1:
		var p0: Vector2 = profile[k]
		var p1: Vector2 = profile[k + 1]
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var v00 := Vector3(p0.x * cos(a0), p0.y, p0.x * sin(a0))
			var v10 := Vector3(p0.x * cos(a1), p0.y, p0.x * sin(a1))
			var v01 := Vector3(p1.x * cos(a0), p1.y, p1.x * sin(a0))
			var v11 := Vector3(p1.x * cos(a1), p1.y, p1.x * sin(a1))
			rng.randf()
			for v in [v00, v10, v01, v10, v11, v01]:
				var p: Vector3 = xf * v
				verts.append(p); cols.append(_vary(color, p, jitter))

## جزء من كرة (زي three.js SphereGeometry بزوايا phi/theta) — للحية مثلاً
func sphere_part(r: float, wseg: int, hseg: int, phi0: float, phi_len: float, th0: float, th_len: float, color: Color, xf := Transform3D.IDENTITY) -> void:
	var P := func(u: float, v: float) -> Vector3:
		var ph := phi0 + u * phi_len
		var th := th0 + v * th_len
		return Vector3(-r * cos(ph) * sin(th), r * cos(th), r * sin(ph) * sin(th))
	for iy in hseg:
		for ix in wseg:
			var a: Vector3 = P.call(float(ix) / wseg, float(iy) / hseg)
			var b: Vector3 = P.call(float(ix + 1) / wseg, float(iy) / hseg)
			var c: Vector3 = P.call(float(ix) / wseg, float(iy + 1) / hseg)
			var d: Vector3 = P.call(float(ix + 1) / wseg, float(iy + 1) / hseg)
			for v in [a, c, b, b, c, d]:
				verts.append(xf * v); cols.append(color)

# ---------------------------------------------------------------- بطاقات الأوراق
## مربع (في مستوى XY من -0.5 لـ 0.5، بعدين xf). rect = جزء الأطلس. nc = مركز التاج (النورمال طالعة منه + لفوق)
func card(xf: Transform3D, rect: Rect2, color: Color, nc: Vector3, up_bias := 0.5) -> void:
	var P := [Vector3(-0.5, -0.5, 0), Vector3(0.5, -0.5, 0), Vector3(0.5, 0.5, 0), Vector3(-0.5, 0.5, 0)]
	var U := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	var j := 1.0 + rng.randf_range(-0.08, 0.08)
	var cc := Color(color.r * j, color.g * j, color.b * j)
	for i in [0, 1, 2, 0, 2, 3]:
		var v: Vector3 = xf * P[i]
		c_verts.append(v); c_cols.append(cc)
		c_uvs.append(rect.position + U[i] * rect.size)
		var d := v - nc
		c_nors.append(((d.normalized() if d.length_squared() > 1e-6 else Vector3.UP) + Vector3.UP * up_bias).normalized())

## مربع بزاوية عشوائية حوالين نقطة (لتاج مدوّر)
func card_random(center: Vector3, size: float, rect: Rect2, color: Color, nc: Vector3, up_bias := 0.4) -> void:
	var b := Basis.from_euler(Vector3(rng.randf_range(-1.2, 1.2), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)))
	card(Transform3D(b.scaled(Vector3(size, size, 1)), center), rect, color, nc, up_bias)

## بطاقة لازقة على سطح التاج: وشها لبرّه (out) مع ميلة بسيطة — بتغطي أكتر من العشوائية بنفس العدد
func card_out(center: Vector3, out: Vector3, size: float, rect: Rect2, color: Color, nc: Vector3, up_bias := 0.4, tilt := 0.45) -> void:
	var z := (out.normalized() + Vector3(rng.randf_range(-tilt, tilt), rng.randf_range(-tilt, tilt), rng.randf_range(-tilt, tilt))).normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized().rotated(z, rng.randf() * TAU)
	card(Transform3D(Basis(x * size, z.cross(x) * size, z), center), rect, color, nc, up_bias)

## قلب التاج: كرة صماء بملمس الأوراق (UV.x + 2 = «ورق من غير قص» في foliage.gdshader)، عشان البطاقات تكون قليلة
func leaf_ball(center: Vector3, r: Vector3, seg: int, rings: int, rect: Rect2, color: Color, nc: Vector3, up_bias := 0.4) -> void:
	var P := func(i: int, j: int) -> Vector3:
		var th := PI * j / rings
		var ph := TAU * i / seg
		return center + Vector3(cos(ph) * sin(th) * r.x, cos(th) * r.y, sin(ph) * sin(th) * r.z)
	var mid := rect.get_center()
	for j in rings:
		for i in seg:
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var v: Vector3 = P.call(i + q[0], j + q[1])
				c_verts.append(v); c_cols.append(color)
				# كل مربع بياخد حتة من نص الورق (مراية عشان ما يبان فاصل)
				var uv := Vector2(((i + q[0]) % 2) * 0.22 - 0.05, ((j + q[1]) % 2) * 0.22 - 0.16)
				c_uvs.append(mid + uv * rect.size + Vector2(2, 0))
				c_nors.append(((v - nc).normalized() + Vector3.UP * up_bias).normalized())

## n مربعات واقفة متقاطعة (حشيش) — تحتها على الأرض
func cross(pos: Vector3, w: float, h: float, n: int, rect: Rect2, color: Color, up_bias := 2.0) -> void:
	var a0 := rng.randf() * TAU
	for i in n:
		var a := a0 + PI * i / n
		var b := Basis(Vector3.UP, a)
		card(Transform3D(b.scaled(Vector3(w, h, 1)), pos + Vector3(0, h * 0.5, 0)), rect, color, pos - Vector3(0, 1, 0), up_bias)

# ---------------------------------------------------------------- إنهاء
## يبني ArrayMesh بنورمال مسطح لكل مثلث (شكل لو-بولي)
func commit(smooth := false) -> ArrayMesh:
	if smooth and c_verts.is_empty():
		# نورمال ناعم: الرؤوس المتطابقة بتتدمج وبيتحسب متوسط اتجاهها
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in verts.size():
			st.set_color(cols[i]); st.add_vertex(verts[i])
		st.index()
		st.generate_normals()
		return st.commit()
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for t in range(0, verts.size(), 3):
		var a := verts[t]
		var n := (verts[t + 2] - a).cross(verts[t + 1] - a)
		n = n.normalized() if n.length_squared() > 1e-12 else Vector3.UP
		normals[t] = n; normals[t + 1] = n; normals[t + 2] = n
	_soften(normals)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	if not c_verts.is_empty():
		# الجذع والأغصان UV = (-1,-1) → الشادر بيعرف إنها ما أوراق
		var uvs := PackedVector2Array(); uvs.resize(verts.size()); uvs.fill(Vector2(-1, -1))
		uvs.append_array(c_uvs)
		var all_v := verts.duplicate(); all_v.append_array(c_verts)
		var all_c := cols.duplicate(); all_c.append_array(c_cols)
		normals.append_array(c_nors)
		arrays[Mesh.ARRAY_VERTEX] = all_v
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = all_c
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		var cm := ArrayMesh.new()
		cm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return cm
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

## الوشوش المتجاورة اللي زاويتها أقل من ~50° بتاخد نورمال ناعم (قبب، أعمدة، سيقان)، والأركان الحادة بتفضل حادة
func _soften(normals: PackedVector3Array) -> void:
	if verts.size() > 9000: return
	var at := {}
	for i in verts.size():
		var key := Vector3i((verts[i] * 500.0).round())
		if at.has(key): at[key].append(i)
		else: at[key] = [i]
	var flat := normals.duplicate()
	for key in at:
		var same: Array = at[key]
		for i in same:
			var s := Vector3.ZERO
			for j in same:
				if flat[i].dot(flat[j]) > 0.64: s += flat[j]
			normals[i] = s.normalized()

## الخامة المشتركة لكل المجسمات الملونة بالرؤوس
static var _mat: StandardMaterial3D
static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 1.0
		_mat.metallic_specular = 0.2
	return _mat
