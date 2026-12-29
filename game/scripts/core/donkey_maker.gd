extends SceneTree
## بيطلّع الحمار من مجسم الكارو (art/vehicles/city) من غير العربية والسرج، ومعاهو وتد وحبل:
## godot --headless --path game -s res://scripts/core/donkey_maker.gd     ← assets/animals/donkey_near.res و donkey_far.res
## UV2: x = وزن الراس (بيلف حوالين الرقبة)، y = 1 الضنب، 2 الأضان. لون النقط هو لون الحمار.

const MID := 1.10                     # نص الحمار في مجسم الكارو

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/animals")
	for lod: String in ["near", "far"]:
		var a: Array = (load("res://assets/vehicles/traffic/city_karo_sacks_%s.res" % lod) as ArrayMesh).surface_get_arrays(0)
		var m := _cut(a)
		ResourceSaver.save(m, "res://assets/animals/donkey_%s.res" % lod, ResourceSaver.FLAG_COMPRESS)
		print(lod, " ", (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, " tris ", m.get_aabb())
	quit()

func _cut(a: Array) -> ArrayMesh:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	# القطع المفصولة من بعض (النقط البنفس المكان = قطعة واحدة)
	var key := {}
	var up := PackedInt32Array(); up.resize(v.size())
	for i in v.size():
		var k := Vector3i((v[i] * 2000.0).round())
		if not key.has(k): key[k] = i
		up[i] = key[k]
	var root := func(x: int) -> int:
		while up[x] != x: x = up[x]
		return x
	for t in range(0, ix.size(), 3):
		for q in [1, 2]:
			var r0: int = root.call(ix[t]); var r1: int = root.call(ix[t + q])
			if r0 != r1: up[r1] = r0
	var box := {}
	for i in ix:
		var r: int = root.call(i)
		box[r] = (box[r] as AABB).expand(v[i]) if box.has(r) else AABB(v[i], Vector3.ZERO)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, ix.size(), 3):
		var b: AABB = box[root.call(ix[t])]
		if b.position.z < 0.42 or b.end.x > 0.27: continue                                 # العربية والعريش
		if b.position.z > 1.05 and b.end.z < 1.4 and b.position.y > 0.45: continue          # السرج وحزامو
		if b.position.z > 1.36 and b.end.z < 1.7 and b.size.x > 0.40 and b.size.y > 0.45: continue      # طوق الجر
		var tail := b.end.z < 0.60 and b.position.y > 0.3
		var ear := b.position.y > 1.3 and b.end.y > 1.6
		for q in 3:
			var i := ix[t + q]
			var p := v[i]
			st.set_normal(n[i]); st.set_color(Color(c[i].r, c[i].g, c[i].b, 1.0))
			st.set_uv2(Vector2(smoothstep(1.42, 1.86, p.z) if p.y > 0.8 else 0.0, 1.0 if tail else (2.0 if ear else 0.0)))
			st.add_vertex(p - Vector3(0, 0, MID))
	# الوتد والحبل
	var k := MeshKit.new(5)
	k.cyl(0.018, 0.028, 0.34, 5, Color("5a3f28"), MeshKit.T(Vector3(0.55, 0.13, 1.75), Vector3(0.12, 0, 0.1)))
	k.box(Vector3(0.10, 0.03, 0.06), Color("8a7a52"), MeshKit.T(Vector3(0.55, 0.05, 1.75)))
	_add(st, k.commit(), 0.0)
	var from := Vector3(0.05, 1.12, 0.86)
	var pts := [from, Vector3(0.12, 0.62, 0.98), Vector3(0.24, 0.14, 1.16), Vector3(0.38, 0.03, 1.42), Vector3(0.55, 0.08, 1.75)]
	for i in 4:
		var d: Vector3 = pts[i + 1] - pts[i]
		var s := d.cross(Vector3.UP).normalized() * 0.011
		var w := d.cross(s).normalized() * 0.011
		for e: Array in [[s, w], [-s, w]]:                                          # شريطين متقاطعين
			for q: Array in [[0, -1], [1, -1], [1, 1], [0, -1], [1, 1], [0, 1]]:
				var p: Vector3 = pts[i + q[0]] + ((e[0] as Vector3) + (e[1] as Vector3)) * float(q[1])
				st.set_normal(Vector3.UP); st.set_color(Color("a8945f").srgb_to_linear())
				st.set_uv2(Vector2([1.0, 0.55, 0.12, 0.0, 0.0][i + int(q[0])], 0.0))
				st.add_vertex(p)
	st.index()
	return st.commit()

func _add(st: SurfaceTool, m: ArrayMesh, w: float) -> void:
	var a := m.surface_get_arrays(0)
	var idx: Variant = a[Mesh.ARRAY_INDEX]
	var n: int = (idx as PackedInt32Array).size() if idx != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for t in n:
		var i: int = idx[t] if idx != null else t
		st.set_normal(a[Mesh.ARRAY_NORMAL][i]); st.set_color((a[Mesh.ARRAY_COLOR][i] as Color).srgb_to_linear()); st.set_uv2(Vector2(w, 0)); st.add_vertex(a[Mesh.ARRAY_VERTEX][i])
