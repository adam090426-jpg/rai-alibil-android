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

func build(parent: Node3D) -> void:
	if hi != null and not cells.is_empty():
		var near := {}
		for k: Vector2i in cells:
			for it: Array in cells[k]:
				var p: Vector3 = it[0].origin
				var q := Vector2i(floori((p.x + WorldData.HALF) / HI_CHUNK), floori((p.z + WorldData.HALF) / HI_CHUNK))
				if not near.has(q): near[q] = []
				near[q].append(it)
		_emit(parent, near, HI_CHUNK, hi, hi_mat, cast, minf(Quality.tree_lod() * hi_k, max_dist), [])
	_emit(parent, cells, chunk, mesh, mat, cast and hi == null, max_dist, nodes)

func _emit(parent: Node3D, from: Dictionary, chunk: float, mesh: Mesh, mat: Material, cast: bool, max_dist: float, nodes: Array) -> void:
	for k: Vector2i in from:
		var items: Array = from[k]
		var center := Vector3((k.x + 0.5) * chunk - WorldData.HALF, 0, (k.y + 0.5) * chunk - WorldData.HALF)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = items.size()
		for i in items.size():
			var xf: Transform3D = items[i][0]
			xf.origin -= center
			mm.set_instance_transform(i, xf)
			mm.set_instance_color(i, items[i][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = center
		mi.material_override = mat if mat else Looks.surface()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = max_dist + chunk * 0.71
		parent.add_child(mi)
		nodes.append(mi)

## تغيير بُعد الاختفاء بعد البناء (لو مستوى الجودة اتغيّر)
func set_range(d: float) -> void:
	max_dist = d
	for mi in nodes: mi.visibility_range_end = d + chunk * 0.71
