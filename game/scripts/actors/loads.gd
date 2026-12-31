class_name Loads
extends RefCounted
## الأمانات (شوال، كرتونة، لفّة) وزينة السرج والجرس: مجسمات صغيرة بالكود، وكل واحد بيتعمل مرة واحدة.

const CAR_ONLY := ["mango", "drum", "kids", "patient", "riders1", "riders2", "riders3", "riders4"]      # بيمشو بالعربية بس
const CREW := ["manSit", "womanSit", "shirtSit", "manSit"]
static var _m := {}

## نوع الشكل من اسم الأمانة
static func kind_of(what: String) -> String:
	if what.begins_with("شوال"): return "sack"
	if what.begins_with("كرتونة"): return "box"
	if what.begins_with("برميل"): return "drum"
	if what == "مانجو": return "mango"
	if what == "أولاد": return "kids"
	if what == "عيان": return "patient"
	if what.begins_with("ركاب "): return "riders" + what.right(1)
	if what.begins_with("عمال "): return "hands" + what.trim_prefix("عمال ")
	return "roll"

static func node(kind: String) -> MeshInstance3D:
	if not _m.has(kind):
		var k := MeshKit.new()
		match kind:
			"sack": _sack(k)
			"box": _box(k)
			"drum": _drum(k)
			"mango": _mango(k)
			"roll": _roll(k)
			"tassels": _tassels(k)
			"bell": _bell(k)
		_m[kind] = k.commit(true)
	var n := MeshInstance3D.new()
	n.mesh = _m[kind]
	n.material_override = MeshKit.material()
	n.visibility_range_end = 60.0
	return n

## ركّاب العربية: ناس قاعدين (نفس ناس الحيشان). at = أماكن المقاعد
static func riders(kind: String, at: Array) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	mm.mesh = People.mesh("boySit" if kind == "kids" else "manSit")
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, 0.12 * (i - 1)).scaled(Vector3.ONE * (0.95 if kind == "kids" else 0.92)), at[i]))
		mm.set_instance_color(i, People.paint(Color(Walkers.UNIFORM_B if kind == "kids" else ["f1ede4", "c9d6dd"][i % 2]), People.GUARD))
	n.multimesh = mm
	n.material_override = People.mat()
	n.visibility_range_end = 90.0
	return n

## ناس بأشكال مختلفة مع بعض (شكل لكل واحد): أمر رسم لكل شكل
static func crew(keys: Array, at: Array) -> Node3D:
	var root := Node3D.new()
	for key: String in ["manStand", "womanStand", "shirtStand", "manSit", "womanSit", "shirtSit"]:
		var mine := range(keys.size()).filter(func(i: int) -> bool: return keys[i] == key)
		if mine.is_empty(): continue
		var n := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
		mm.mesh = People.mesh(key)
		mm.instance_count = mine.size()
		for j in mine.size():
			mm.set_instance_transform(j, at[mine[j]])
			mm.set_instance_color(j, People.paint(Color({"m": ["f1ede4", "c9d6dd"], "w": ["3f7fa8", "d98a2b"], "s": ["8fa8b8", "c9bda6"]}[key[0]][j % 2]), People.GUARD))
		n.multimesh = mm
		n.material_override = People.mat()
		n.visibility_range_end = 130.0
		root.add_child(n)
	return root

static func _drum(k: MeshKit) -> void:
	for i in 3:
		var at := Transform3D(Basis(), Vector3([-0.36, 0.30, -0.02][i], 0.0, [0.0, 0.05, -0.66][i]))
		k.lathe([Vector2(0.0, -0.02), Vector2(0.29, -0.02), Vector2(0.30, 0.0), Vector2(0.29, 0.02), Vector2(0.29, 0.28), Vector2(0.302, 0.30), Vector2(0.29, 0.32), Vector2(0.29, 0.58), Vector2(0.302, 0.60), Vector2(0.29, 0.62), Vector2(0.29, 0.86), Vector2(0.27, 0.88), Vector2(0.0, 0.87)], 12, Color(["2f5f8a", "3f6f4a", "2f5f8a"][i]), at)

## كراتين مانجو مرصوصة في صندوق البوفالة: 3 في العرض × 5، دورين والوسط تلاتة، وفوقها ورق أخضر (زي OrchardCrew._stack). نص الصندوق = 0,0,0 على أرضيتو
static func _mango(k: MeshKit) -> void:
	for row in 5:
		for col in 3:
			var x := (col - 1) * 0.47
			var z := (row - 2) * 0.355
			var tall := (3 if row in [1, 2, 3] else 2) if (row * 3 + col) % 7 != 5 else 1            # واحدة ناقصة، ما مرصوصة بالمسطرة
			for up in tall: k.box(Vector3(0.45, 0.25, 0.335), Color(["8a6238", "94693d", "7f5a33"][(row + col + up) % 3]), MeshKit.T(Vector3(x, 0.13 + up * 0.265, z), Vector3(0, 0.03 * sin(row * 2.1 + col), 0)), 0.05)
			for i in 6:
				var a := i * 2.39996 + col
				k.sphere(0.1, 4, 2, Color(["24481b", "2f5a22", "3b6b28", "1e3f18"][(i + row) % 4]), MeshKit.T(Vector3(x + cos(a) * 0.13, 0.015 + tall * 0.265, z + sin(a) * 0.09), Vector3(0.25 * sin(i * 1.9), a * 1.7, 0.3 * cos(i * 2.7)), Vector3(1.25, 0.10, 0.6)), 0.08)

## يعلّق حاجة على عظمة. at = مكانها في الموديل وهو واقف في وضع الراحة
static func hang(skel: Skeleton3D, bone: String, n: Node3D, at: Transform3D) -> Node3D:
	var b := BoneAttachment3D.new()
	b.bone_name = bone
	skel.add_child(b)
	b.add_child(n)
	n.transform = skel.get_bone_global_rest(skel.find_bone(bone)).affine_inverse() * at
	return n

## شوال راقد على الجنب، طولو على X (0.85 م)
static func _sack(k: MeshKit) -> void:
	var c := Color("9c8055")
	var lie := Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO)
	k.lathe([Vector2(0.0, -0.40), Vector2(0.10, -0.40), Vector2(0.19, -0.33), Vector2(0.225, -0.15), Vector2(0.23, 0.08), Vector2(0.20, 0.26), Vector2(0.10, 0.35), Vector2(0.045, 0.38), Vector2(0.085, 0.45), Vector2(0.0, 0.45)], 10, c, lie, 0.07)
	k.torus(0.055, 0.014, Color("7a5a32"), lie * Transform3D(Basis(), Vector3(0, 0.38, 0)), 8, 4)
	for y: float in [-0.12, 0.1]: k.torus(0.228, 0.008, Color("4f6f8a"), lie * Transform3D(Basis(), Vector3(0, y, 0)), 10, 3)

static func _box(k: MeshKit) -> void:
	k.box(Vector3(0.52, 0.34, 0.38), Color("a5794a"), Transform3D.IDENTITY, 0.04)
	k.box(Vector3(0.53, 0.012, 0.07), Color("d9c49a"), Transform3D(Basis(), Vector3(0, 0.171, 0)))
	k.box(Vector3(0.012, 0.2, 0.07), Color("d9c49a"), Transform3D(Basis(), Vector3(0.261, 0.08, 0)))
	k.box(Vector3(0.012, 0.2, 0.07), Color("d9c49a"), Transform3D(Basis(), Vector3(-0.261, 0.08, 0)))
	for x: float in [-0.13, 0.13]: k.box(Vector3(0.016, 0.352, 0.392), Color("6b4a2a"), Transform3D(Basis(), Vector3(x, 0, 0)))

static func _roll(k: MeshKit) -> void:
	var side := Basis(Vector3.BACK, PI / 2)
	for i in 5: k.torus(0.15, 0.045, Color("a9854f") if i % 2 else Color("96733f"), Transform3D(side, Vector3(-0.16 + i * 0.08, 0, 0)), 10, 5)

## زينة السرج: دلادل على الجنبين ورا الراكب. الإحداثيات من نص السنام
static func _tassels(k: MeshKit) -> void:
	var cols := ["b3262a", "e0a030", "2f5f9a", "efe2c4", "2f7a46"]
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.012, 0.075, 0.80), Color("7d1d20"), Transform3D(Basis(), Vector3(s * 0.335, 0.0, 0.0)))
		k.box(Vector3(0.016, 0.022, 0.80), Color("e8b84a"), Transform3D(Basis(), Vector3(s * 0.336, 0.0, 0.0)))
		for i in 9:
			var z := -0.37 + i * 0.0925
			var c := Color(cols[i % 5])
			var l := 0.20 + 0.05 * (i % 2)
			var at := Vector3(s * 0.338, -0.04, z)
			k.sphere(0.024, 6, 3, Color("e8b84a"), Transform3D(Basis(), at))
			k.cone(0.040, l, 6, c, Transform3D(Basis(), at + Vector3(0, -l * 0.5, 0)), 0.1)

static func _bell(k: MeshKit) -> void:
	var c := Color("c79a3a")
	k.lathe([Vector2(0.075, -0.13), Vector2(0.066, -0.09), Vector2(0.05, 0.0), Vector2(0.036, 0.03), Vector2(0.0, 0.04)], 10, c)
	k.torus(0.074, 0.008, c.darkened(0.25), Transform3D(Basis(), Vector3(0, -0.13, 0)), 10, 4)
	k.sphere(0.022, 6, 3, Color("5a4320"), Transform3D(Basis(), Vector3(0, -0.14, 0)))
	k.torus(0.02, 0.006, c.darkened(0.3), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.055, 0)), 8, 4)
