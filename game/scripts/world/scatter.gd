class_name Scatter
extends RefCounted
## توزيع آلاف النسخ من نفس المجسم (شجر، حشيش، حيطان...) في «قطع» MultiMesh.
## كل قطعة بتختفي براها لما تبعد من الكاميرا (visibility_range) — ده أهم شي لأداء التلفون.

var mesh: Mesh
var chunk: float
var max_dist: float
var cast: bool
var cells := {}
var mat: Material = null   # لو فاضي: الخامة العادية
var nodes: Array[MultiMeshInstance3D] = []
## الشجر: مجسم قريب مفصّل (hi) في قطع 50 متر، و mesh هو البعيد الخفيف. الشادر بيبدّل بيناتهم عند Quality.tree_lod()
const HI_CHUNK := 50.0
var hi: Mesh = null
var hi_mat: Material = null
var hi_k := 1.0              # نسبة من Quality.tree_lod() (شجر الجناين كتير: القريب المفصّل أقصر)

## نفس النوع بمقاس قطعة وبُعد تانيين (الأحياء والبلاطات)
func like(chunk_size: float, max_distance: float, cast_shadow: bool) -> Scatter:
	var s := Scatter.new(mesh, chunk_size, max_distance, cast_shadow, mat)
	s.hi = hi; s.hi_mat = hi_mat; s.hi_k = hi_k
	return s

func _init(m: Mesh, chunk_size: float, max_distance: float, cast_shadow := false, material: Material = null) -> void:
	mesh = m; chunk = chunk_size; max_dist = max_distance; cast = cast_shadow; mat = material

## نفس ترتيب الـ prototype: موقع، دوران حول y، تكبير (s, sy, sz)، لون، ميلان tx/tz
func add(x: float, y: float, z: float, ry := 0.0, s := 1.0, sy := -1.0, color := Color.WHITE, tx := 0.0, tz := 0.0, sz := -1.0) -> void:
	if sy < 0.0: sy = s
	if sz < 0.0: sz = s
	var k := Vector2i(int(floor((x + WorldData.HALF) / chunk)), int(floor((z + WorldData.HALF) / chunk)))
	if not cells.has(k): cells[k] = []
	var b := Basis.from_euler(Vector3(tx, ry, tz), EULER_ORDER_XYZ) * Basis.from_scale(Vector3(s, sy, sz))
	cells[k].append([Transform3D(b, Vector3(x, y, z)), color])

func count() -> int:
	var n := 0
	for k in cells: n += cells[k].size()
	return n

## الأرقام بتتجهّز هنا (بتنفع في خيط تاني)، و put بيعمل العقدة منها
var baked: Array = []
func bake() -> void:
	baked = []
	if cells.is_empty(): return
	if hi != null:
		var near := {}
		for k: Vector2i in cells:
			for it: Array in cells[k]:
				var p: Vector3 = it[0].origin
				var q := Vector2i(floori((p.x + WorldData.HALF) / HI_CHUNK), floori((p.z + WorldData.HALF) / HI_CHUNK))
				if not near.has(q): near[q] = []
				near[q].append(it)
		for k: Vector2i in near: baked.append([true, _center(k, HI_CHUNK), _numbers(near[k], _center(k, HI_CHUNK))])
	for k: Vector2i in cells: baked.append([false, _center(k, chunk), _numbers(cells[k], _center(k, chunk))])

static func _center(k: Vector2i, ch: float) -> Vector3: return Vector3((k.x + 0.5) * ch - WorldData.HALF, 0, (k.y + 0.5) * ch - WorldData.HALF)

## 16 رقم لكل نسخة: 3 صفوف من المصفوفة واللون
static func _numbers(items: Array, c: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(items.size() * 16)
	var i := 0
	for it: Array in items:
		var t: Transform3D = it[0]
		var b := t.basis
		var col: Color = it[1]
		out[i] = b.x.x; out[i + 1] = b.y.x; out[i + 2] = b.z.x; out[i + 3] = t.origin.x - c.x
		out[i + 4] = b.x.y; out[i + 5] = b.y.y; out[i + 6] = b.z.y; out[i + 7] = t.origin.y - c.y
		out[i + 8] = b.x.z; out[i + 9] = b.y.z; out[i + 10] = b.z.z; out[i + 11] = t.origin.z - c.z
		out[i + 12] = col.r; out[i + 13] = col.g; out[i + 14] = col.b; out[i + 15] = col.a
		i += 16
	return out

func build(parent: Node3D) -> void:
	bake()
	for e: Array in baked: put(parent, e)
	baked = []

func put(parent: Node3D, e: Array) -> void:
	var fine: bool = e[0]                 # المجسم القريب المفصّل
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = hi if fine else mesh
	mm.instance_count = e[2].size() / 16
	mm.buffer = e[2]
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = e[1]
	if mat == People.mat(): mi.set_meta("nums", e[2])      # أماكن الناس، لضرب النار (actors/gunfight.gd)
	var m := hi_mat if fine else mat
	mi.material_override = m if m else Looks.surface()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast and (fine or hi == null) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = minf(Quality.tree_lod() * hi_k, max_dist) + HI_CHUNK * 0.71 if fine else max_dist + chunk * 0.71
	parent.add_child(mi)
	if not fine: nodes.append(mi)

## تغيير بُعد الاختفاء بعد البناء (لو مستوى الجودة اتغيّر)
func set_range(d: float) -> void:
	max_dist = d
	for mi in nodes: mi.visibility_range_end = d + chunk * 0.71
