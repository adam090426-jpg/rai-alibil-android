class_name GroundCover
extends MultiMeshInstance3D
## العشب الكثيف حوالين الكاميرا: MultiMesh واحد (أمر رسم واحد) مقسوم مربعات 6×6 متر.
## كل مربع ليهو مكان ثابت في الـ MultiMesh؛ لما اللاعب يمشي المربعات الورا بتتنقل قدام، كم مربع في الفريم.
## نفس المربع بيطلع نفس العشب كل مرة (البذرة من مكانو). نوع الحزمة = خلية في الأطلس (INSTANCE_CUSTOM).
## الأنواع بتتبدّل ببقع زي الطبيعة: أم سهيم (رفيع ذهبي)، قش طويل، أخضر، قصير، ونباتات زهرها أصفر.

const CELL := 6.0
const PER_FRAME := 3
## خلية الأطلس (عمود، صف)، العرض، الطول
const KINDS := {"tall": [0, 2, 1.15, 1.15], "fine": [1, 2, 1.45, 1.35], "green": [2, 2, 1.5, 1.4], "forb": [3, 2, 0.75, 0.65], "short": [3, 3, 1.7, 1.75]}

var B: WorldBuilder
var W
var n := 15
var reach := 30.0
var _slot := {}                  # مربع → رقمو في الـ MultiMesh
var _free: Array[int] = []
var _last := Vector2i(1 << 20, 0)
var _todo: Array[Vector2i] = []
var _mat: ShaderMaterial

func _init(b: WorldBuilder) -> void:
	B = b; W = WorldData
	name = "GroundCover"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-20000, -500, -20000), Vector3(40000, 1500, 40000))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/cover.gdshader")
	_mat.set_shader_parameter("atlas", load("res://assets/nature/nature_atlas.png"))
	material_override = _mat
	reset()

## 3 بطاقات متقاطعة، UV من 0 لـ 1 (الشادر بيحطها في الخلية)
static func _mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var a := PI * i / 3.0 + 0.2
		var x := Vector3(cos(a), 0, sin(a)) * 0.5
		var lean := Vector3(-sin(a), 0, cos(a)) * (0.10 if i % 2 == 0 else -0.10)
		var p := [-x, x, x + Vector3.UP + lean, -x + Vector3.UP + lean]
		for j: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)][j])
			st.set_normal((Vector3.UP + (p[j] as Vector3) * 0.5).normalized())
			st.add_vertex(p[j])
	st.index()
	return st.commit()

## عدد جديد (في البداية، ولما مستوى الجودة يتغيّر)
func reset() -> void:
	n = Quality.cover_count(); reach = Quality.cover_range()
	var side := int(ceil(reach / CELL)) * 2 + 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = _mesh()
	mm.instance_count = side * side * n
	var off := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	for i in mm.instance_count: mm.set_instance_transform(i, off)
	multimesh = mm
	_slot.clear(); _todo.clear(); _free.clear()
	for i in side * side: _free.append(i)
	_last = Vector2i(1 << 20, 0)
	_mat.set_shader_parameter("reach", reach)

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := Vector2i(floori(cam.global_position.x / CELL), floori(cam.global_position.z / CELL))
	if c != _last: _move(c)
	# بعد نقلة مفاجئة نملا كل شي مرة واحدة (ورا شاشة)، وفي المشي كم مربع في الفريم
	var many := 9999 if _todo.size() > _slot.size() else PER_FRAME
	while many > 0 and not _todo.is_empty():
		_fill(_todo.pop_front())
		many -= 1

func _move(c: Vector2i) -> void:
	_last = c
	var k := int(ceil(reach / CELL))
	for q: Vector2i in _slot.keys():
		if absi(q.x - c.x) > k or absi(q.y - c.y) > k:
			_free.append(_slot[q]); _slot.erase(q)
	_todo.clear()
	for dz in range(-k, k + 1):
		for dx in range(-k, k + 1):
			var q := c + Vector2i(dx, dz)
			if not _slot.has(q) and Vector2(dx, dz).length() * CELL < reach + CELL: _todo.append(q)
	_todo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - c).length_squared() < (b - c).length_squared())

## 0 = ما في عشب، 1 = مفتوح كلو، 2 = جنب حاجة (بنفحص كل حزمة)
func _open(x: float, z: float) -> int:
	if not W.in_play(x, z) or W.in_town(x, z, 4.0) or W.near_settlement(x, z, -14.0) != null: return 0
	var m := 1
	if W.road_dist(x, z) < 12.0 or W.khor_dist(x, z) < 18.0 or W.in_hafir(x, z, 12.0) or W.in_town(x, z, 14.0) \
		or W.near_settlement(x, z, 0.0) != null or W.field_at(x, z, 8.0) != null: m = 2
	for e: Dictionary in W.planted: if (e["bb"] as Rect2).has_point(Vector2(x, z)): m = 2
	return m

func _ok(x: float, z: float) -> bool:
	return W.road_dist(x, z) > 4.2 and W.khor_dist(x, z) > 7.0 and not W.in_hafir(x, z, 2.0) and not W.in_town(x, z, 1.0) \
		and W.near_settlement(x, z, -10.0) == null and W.field_at(x, z, 1.0) == null and W.orchard_grass(x, z)

func _fill(q: Vector2i) -> void:
	if _free.is_empty(): return
	var s: int = _free.pop_back()
	_slot[q] = s
	var mm := multimesh
	var o := Vector2(q) * CELL
	var how := _open(o.x + CELL * 0.5, o.y + CELL * 0.5)
	var g := RandomNumberGenerator.new()
	g.seed = hash(q) ^ 0x6a55
	var off := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	# بقع: كتيف هنا وخفيف هناك، ونوع غالب في كل بقعة
	var dens: float = 0.0 if how == 0 else 0.30 + 0.75 * WorldData.ss(0.34, 0.62, WorldData.f01(W.n_grass, o.x - 30.0, o.y + 80.0))
	var wet: float = WorldData.f01(W.n_green, o.x + 7.0, o.y - 9.0)
	for i in n:
		var id := s * n + i
		if how == 0 or g.randf() > dens:
			mm.set_instance_transform(id, off); continue
		var x := o.x + g.randf() * CELL
		var z := o.y + g.randf() * CELL
		if how == 2 and not _ok(x, z):
			mm.set_instance_transform(id, off); continue
		var r := g.randf()
		var kind := "short"
		if wet > 0.55: kind = "green" if r < 0.45 else ("forb" if r < 0.62 else ("tall" if r < 0.75 else "short"))
		else: kind = "fine" if r < 0.42 else ("tall" if r < 0.62 else ("short" if r < 0.92 else "forb"))
		var K: Array = KINDS[kind]
		var sc := g.randf_range(0.65, 1.2)
		var b := Basis(Vector3.UP, g.randf() * TAU) * Basis.from_scale(Vector3(K[2] * sc, K[3] * sc * g.randf_range(0.8, 1.2), K[2] * sc))
		mm.set_instance_transform(id, Transform3D(b, Vector3(x, W.get_height(x, z) - 0.03, z)))
		mm.set_instance_custom_data(id, Color(K[0] * 0.25, K[1] * 0.25, g.randf(), 0.0))
		mm.set_instance_color(id, WorldBuilder.GRASS_COLS[g.randi() % WorldBuilder.GRASS_COLS.size()])
