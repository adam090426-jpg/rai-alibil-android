class_name WalkMesh
extends RefCounted
## ناس بيمشوا: نفس أشكال people.gd، ومعاها رجلين ويدين بتتحرك في walkers.gdshader (من غير عضام).
## UV2.x = الحتة البتتحرك، UV2.y = ارتفاع الكتف. +x شمالو، والوش +z.

enum {BODY, LEG_L, LEG_R, ARM_L, ARM_R, HAND_BAG, HEAD_LOAD, SKIRT, BACK_BAG}
const PANTS := 0.7                    # بنطلون (لونو من بذرة الزول)
const KEYS := ["man", "woman", "youth", "girl"]

static func mesh(key: String) -> ArrayMesh:
	var k := MeshKit.new(77)
	var tags := PackedVector2Array()
	match key:
		"man": _man(k, tags)
		"woman": _woman(k, tags)
		"youth": _youth(k, tags)
		"girl": _girl(k, tags)
	var arr := k.commit().surface_get_arrays(0)
	arr[Mesh.ARRAY_TEX_UV2] = tags
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## كل النقط الاتضافت من آخر مرة بتاخد الرقم ده
static func _tag(k: MeshKit, t: PackedVector2Array, n: int, pivot := 1.36) -> void:
	while t.size() < k.verts.size(): t.append(Vector2(n, pivot))

static func _legs(k: MeshKit, t: PackedVector2Array, part: float, r: float, shoe: float) -> void:
	for s: float in [1.0, -1.0]:
		People._limb(k, Vector3(s * 0.095, 0.88, 0), Vector3(s * 0.095, 0.46, 0.01), r * 1.25, r, People._a(part))
		People._limb(k, Vector3(s * 0.095, 0.47, 0.01), Vector3(s * 0.095, 0.07, -0.01), r, r * 0.8, People._a(part if part == PANTS else People.SKIN))
		k.box(Vector3(0.09, 0.07, 0.25), People._a(shoe), MeshKit.T(Vector3(s * 0.095, 0.035, 0.05)))
		_tag(k, t, LEG_L if s > 0.0 else LEG_R)

static func _hang(k: MeshKit, t: PackedVector2Array, y: float, x: float, sleeve: float, len := 1.0) -> void:
	for s: float in [1.0, -1.0]:
		People._arm(k, Vector3(s * x, y, 0), Vector3(s * (x + 0.055), y - 0.27 * len, -0.015), Vector3(s * (x + 0.045), y - 0.52 * len, 0.07), sleeve, People._a(People.CLOTH))
		_tag(k, t, ARM_L if s > 0.0 else ARM_R, y)
	# كيس في اليد اليمين
	k.box(Vector3(0.13, 0.27, 0.22), People._a(People.WHITE), MeshKit.T(Vector3(-(x + 0.05), y - 0.75 * len, 0.09)))
	_tag(k, t, HAND_BAG, y)

static func _man(k: MeshKit, t: PackedVector2Array) -> void:
	var c := People._a(People.CLOTH)
	_legs(k, t, People.WHITE, 0.05, People.WOOD)
	People._loft(k, [[0.2, 0.25, 0.22, 0.0], [0.5, 0.232, 0.2, 0.0], [0.85, 0.212, 0.168, 0.0], [1.1, 0.205, 0.15, 0.0]], 10, c, 0.08)
	_tag(k, t, SKIRT)
	People._loft(k, [[1.1, 0.205, 0.15, 0.0], [1.32, 0.225, 0.14, 0.0], [1.41, 0.19, 0.115, 0.0], [1.47, 0.07, 0.07, 0.0]], 8, c)
	k.box(Vector3(0.035, 0.2, 0.012), People._a(People.CLOTH, 0.9), MeshKit.T(Vector3(0, 1.31, 0.139), Vector3(-0.06, 0, 0)))
	People._limb(k, Vector3(0, 1.44, 0), Vector3(0, 1.57, 0.01), 0.055, 0.05, People._a(People.H_SKIN))
	var y := 1.645
	People._face(k, y, 0.012)
	k.sphere_part(0.095, 5, 2, PI / 2 - 1.0, 2.0, PI * 0.58, PI * 0.36, People._a(People.H_DARK), MeshKit.T(Vector3(0, y - 0.035, 0.028)))
	People._loft(k, [[y + 0.035, 0.105, 0.115, 0.0], [y + 0.055, 0.143, 0.15, 0.0], [y + 0.105, 0.155, 0.16, -0.005], [y + 0.15, 0.125, 0.13, -0.01], [y + 0.18, 0.065, 0.07, -0.01], [y + 0.19, 0.0, 0.0, -0.01]], 8, People._a(People.H_WHITE))
	k.box(Vector3(0.3, 0.03, 0.03), People._a(People.H_WHITE, 0.86), MeshKit.T(Vector3(0, y + 0.1, 0.145), Vector3(0, 0, 0.35), Vector3(0.75, 1, 1)))
	_tag(k, t, BODY)
	_hang(k, t, 1.36, 0.21, 0.75)

static func _woman(k: MeshKit, t: PackedVector2Array) -> void:
	var c := People._a(People.CLOTH)
	_legs(k, t, People.SKIN, 0.045, People.WOOD)
	People._loft(k, [[0.1, 0.225, 0.21, 0.0], [0.45, 0.24, 0.21, 0.0], [0.85, 0.25, 0.195, 0.0], [1.0, 0.235, 0.18, 0.0]], 10, c, 0.08)
	_tag(k, t, SKIRT)
	People._loft(k, [[1.0, 0.235, 0.18, 0.0], [1.22, 0.245, 0.165, 0.0], [1.33, 0.215, 0.14, -0.005], [1.4, 0.14, 0.115, -0.015], [1.46, 0.105, 0.105, -0.025]], 8, c)
	People._limb(k, Vector3(0.2, 1.0, 0.15), Vector3(-0.17, 1.35, 0.08), 0.05, 0.045, People._a(People.CLOTH, 0.88))
	_scarf(k, 1.56, People._a(People.H_CLOTH), true)
	_tag(k, t, BODY)
	k.box(Vector3(0.22, 0.62, 0.02), People._a(People.CLOTH, 0.94), MeshKit.T(Vector3(-0.1, 1.03, -0.178), Vector3(0.06, 0, 0.04)))      # طرف التوب
	_tag(k, t, BODY)
	_hang(k, t, 1.27, 0.21, 0.55, 0.94)
	# قفة على راسها (وهي راجعة من السوق)
	People._loft(k, [[1.70, 0.07, 0.07, -0.03], [1.73, 0.16, 0.16, -0.03], [1.80, 0.20, 0.20, -0.03], [1.86, 0.215, 0.215, -0.03]], 9, People._a(People.WOOD))
	People._loft(k, [[1.84, 0.2, 0.2, -0.03], [1.90, 0.13, 0.13, -0.03], [1.93, 0.0, 0.0, -0.03]], 7, People._a(People.WHITE))
	_tag(k, t, HEAD_LOAD)

static func _scarf(k: MeshKit, y: float, c: Color, hair: bool) -> void:
	People._loft(k, [[y - 0.14, 0.125, 0.115, -0.03], [y - 0.04, 0.122, 0.118, -0.035], [y + 0.05, 0.12, 0.122, -0.03], [y + 0.11, 0.09, 0.1, -0.025], [y + 0.14, 0.04, 0.05, -0.03], [y + 0.147, 0.0, 0.0, -0.03]], 8, c)
	People._face(k, y - 0.015, 0.03)
	if hair: k.sphere_part(0.108, 6, 1, PI / 2 - 1.1, 2.2, PI * 0.16, PI * 0.18, People._a(People.H_DARK), MeshKit.T(Vector3(0, y - 0.01, 0.018)))

static func _back_bag(k: MeshKit, t: PackedVector2Array) -> void:
	k.box(Vector3(0.27, 0.34, 0.13), People._a(People.DARK), MeshKit.T(Vector3(0, 1.2, -0.2)))
	_tag(k, t, BACK_BAG)

static func _youth(k: MeshKit, t: PackedVector2Array) -> void:
	var c := People._a(People.CLOTH)
	_legs(k, t, PANTS, 0.066, People.DARK)
	People._loft(k, [[0.82, 0.165, 0.12, 0.0], [0.95, 0.17, 0.125, 0.0]], 8, People._a(PANTS))
	People._loft(k, [[0.9, 0.185, 0.135, 0.0], [1.1, 0.18, 0.13, 0.0], [1.32, 0.205, 0.13, 0.0], [1.41, 0.17, 0.105, 0.0], [1.47, 0.065, 0.065, 0.0]], 8, c)
	People._limb(k, Vector3(0, 1.44, 0), Vector3(0, 1.57, 0.01), 0.052, 0.05, People._a(People.H_SKIN))
	People._face(k, 1.645, 0.012)
	k.sphere_part(0.108, 8, 3, 0.0, TAU, 0.0, PI * 0.46, People._a(People.H_DARK), MeshKit.T(Vector3(0, 1.665, -0.004), Vector3(-0.25, 0, 0), Vector3(0.98, 1.2, 1.06)))
	_tag(k, t, BODY)
	_hang(k, t, 1.36, 0.19, 0.3)
	_back_bag(k, t)

## تلميذة: فستان وطرحة بيضا (تقدير مننا للزي المدرسي)
static func _girl(k: MeshKit, t: PackedVector2Array) -> void:
	var c := People._a(People.CLOTH)
	_legs(k, t, People.WHITE, 0.055, People.DARK)
	People._loft(k, [[0.32, 0.23, 0.2, 0.0], [0.6, 0.21, 0.18, 0.0], [0.92, 0.175, 0.135, 0.0], [1.05, 0.175, 0.13, 0.0]], 9, c, 0.09)
	_tag(k, t, SKIRT)
	People._loft(k, [[1.05, 0.175, 0.13, 0.0], [1.3, 0.195, 0.13, 0.0], [1.4, 0.15, 0.105, 0.0], [1.46, 0.07, 0.07, 0.0]], 8, c)
	People._loft(k, [[1.24, 0.2, 0.15, 0.0], [1.36, 0.19, 0.14, -0.01], [1.46, 0.12, 0.115, -0.025]], 8, People._a(People.WHITE))
	_scarf(k, 1.58, People._a(People.H_WHITE), false)
	_tag(k, t, BODY)
	_hang(k, t, 1.34, 0.185, 0.7, 0.96)
	_back_bag(k, t)
