extends Node3D
## بيعمل مجسمات مواتر الناس من الموتر والشخصيات الموجودين (بيتشغّل مرة بس، بعد أي تعديل فيهم):
##   godot --path game res://scripts/core/gen_traffic_tool.tscn -- --traffictool --mobile      (--only=camel أو --only=moto لواحد بس)
## الراكب بياخد قعدة MotoPose نفسها وبتتخبز في مجسم ثابت: من غير عضام ولا حركة، فرخيص في التلفون.
const OUT := "res://assets/vehicles/traffic/"

func _ready() -> void:
	var only := str(DebugShot.args.get("only", ""))
	if only != "moto": await _camel()
	if only != "camel": await _motos()
	get_tree().quit()

func _motos() -> void:
	var bike := Motorbike.new(null)
	add_child(bike)
	bike.set_process(false)
	await get_tree().process_frame
	bike.transform = Transform3D.IDENTITY
	_bike(bike, "_LOD1", "moto_near")
	_bike(bike, "_LOD2", "moto_far")
	for who: Array in [["young", YoungManModel.new()], ["herder", ShepherdModel.new()]]: await _rider(bike, who[0], who[1])
	bike.queue_free()

func _bike(bike: Motorbike, lod: String, out: String) -> void:
	var st := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var root: Node3D = bike._model.find_child("GN125" + lod, true, false)
	for n: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if "Stand" in n.name: continue
		var wheel := 1.0 if "WheelF" in n.name else (2.0 if "WheelR" in n.name else 0.0)
		var t := bike.global_transform.affine_inverse() * n.global_transform
		if wheel > 0.0: print("AXLE ", n.name, " ", t.origin)
		var a := n.mesh.surface_get_arrays(0)
		var base: int = st["v"].size()
		for k in a[Mesh.ARRAY_VERTEX].size():
			st["v"].append(t * a[Mesh.ARRAY_VERTEX][k]); st["n"].append((t.basis * a[Mesh.ARRAY_NORMAL][k]).normalized())
			st["uv"].append(a[Mesh.ARRAY_TEX_UV][k]); st["uv2"].append(Vector2(wheel, 0)); st["c"].append(a[Mesh.ARRAY_COLOR][k] if a[Mesh.ARRAY_COLOR] else Color.WHITE)
		for q: int in a[Mesh.ARRAY_INDEX]: st["i"].append(base + q)
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = st["v"]; arr[Mesh.ARRAY_NORMAL] = st["n"]; arr[Mesh.ARRAY_TEX_UV] = st["uv"]; arr[Mesh.ARRAY_TEX_UV2] = st["uv2"]; arr[Mesh.ARRAY_COLOR] = st["c"]; arr[Mesh.ARRAY_INDEX] = st["i"]
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_save(m, out)

var _shift := Vector3.ZERO
var _crown := 0.04                    # أقصى نقص مسموح في الطول وهو بيتخفف
func _rider(bike: Motorbike, who: String, hu: ShepherdModel, out := "rider_") -> void:
	add_child(hu)
	hu.animate(0.0, 0.0, false, true)
	for i in 30: hu.set_moto(bike, 1.0, 0.05)
	hu.position = bike.seat_position() - hu.global_transform.basis * hu.ride_hip_offset()
	for i in 10: hu._moto_settled = 0.0; hu.set_moto(bike, 1.0, 0.05)      # الإيدين بعد ما القعدة ثبتت
	await get_tree().process_frame
	_bake_rider(hu, out + who)
	hu.queue_free()

func _bake_rider(hu: ShepherdModel, out_name: String) -> void:
	for mi: MeshInstance3D in hu.find_children("*", "MeshInstance3D", true, false):
		var baked := mi.bake_mesh_from_current_skeleton_pose()
		var t := mi.global_transform
		for s in baked.get_surface_count():
			var hair := s == 1
			var src := mi.mesh.surface_get_arrays(s)
			var a := baked.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for k in v.size(): v[k] = t * v[k] - _shift; n[k] = (t.basis * n[k]).normalized()
			var arr := []; arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_TEX_UV] = src[Mesh.ARRAY_TEX_UV]; arr[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX]
			if hair: arr[Mesh.ARRAY_COLOR] = src[Mesh.ARRAY_COLOR]
			if hair: _save(_reduce(arr, 1500), out_name + "_hair")
			else:
				_save(_reduce(arr, 4500), out_name + "_near")
				_save(_reduce(arr, 1300), out_name + "_far")

# ------------------------------------------------------------------ الجمل براكبو
## خطوة الجمل البشاري (IK) بتتخبز في صورة: كل عمود نقطة، وكل صف وقفة (0 = واقف، والباقي دورة المشي).
## الشادر traffic_camel بيقراها، فالجمل الماشي ما بياخد من المعالج شي.
const FRAMES := 16
const WALK_V := 1.9
func _camel() -> void:
	var c := BishariCamel.new(1, "White", "Normal")
	add_child(c)
	c.size_k = 1.0; c.leg_len = 1.28; c.freq_k = 1.45
	c.ridden = true
	await _pose(c, -1)
	for who: Array in [["young", YoungManModel.new()], ["herder", ShepherdModel.new()]]:
		var hu: ShepherdModel = who[1]
		add_child(hu)
		hu.animate(0.0, 0.0, false, true)
		hu.ap.advance(1.0)
		await get_tree().process_frame
		hu.position = c.seat_position() - hu.global_transform.basis * hu.ride_hip_offset()
		await get_tree().process_frame
		_bake_rider(hu, "camel_rider_" + who[0])
		hu.queue_free()
	var body := {"near": "Bishari_Camel_LOD1", "far": "Bishari_Camel_LOD2"}
	var made := {}
	for l: String in body:
		# الجسم والسرج مجسم واحد: UV2 = (سرج؟، رقم العمود)
		var keep: Array = []                # لكل قطعة: [المجسم، النقاط الباقية]
		var out := []; out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = PackedVector3Array(); out[Mesh.ARRAY_NORMAL] = PackedVector3Array()
		out[Mesh.ARRAY_TEX_UV] = PackedVector2Array(); out[Mesh.ARRAY_TEX_UV2] = PackedVector2Array(); out[Mesh.ARRAY_INDEX] = PackedInt32Array()
		for part: String in [body[l], "Bishari_Saddle"]:
			var mi: MeshInstance3D = c.model.find_child(part, true, false)
			var src := mi.mesh.surface_get_arrays(0)
			var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]
			if part == "Bishari_Saddle": idx = _lod(src, 1500 if l == "near" else 420)
			var map := {}
			var base: int = out[Mesh.ARRAY_VERTEX].size()
			for i in idx:
				if not map.has(i):
					map[i] = base + map.size()
					out[Mesh.ARRAY_VERTEX].append(src[Mesh.ARRAY_VERTEX][i]); out[Mesh.ARRAY_NORMAL].append(src[Mesh.ARRAY_NORMAL][i])
					out[Mesh.ARRAY_TEX_UV].append(src[Mesh.ARRAY_TEX_UV][i])
					out[Mesh.ARRAY_TEX_UV2].append(Vector2(1.0 if part == "Bishari_Saddle" else 0.0, map[i]))
				out[Mesh.ARRAY_INDEX].append(map[i])
			keep.append([mi, map.keys()])
		var w: int = out[Mesh.ARRAY_VERTEX].size()
		made[l] = [out, keep, Image.create(w, FRAMES + 1, false, Image.FORMAT_RGBA8), Image.create(w, FRAMES + 1, false, Image.FORMAT_RGBA8)]
	for f in range(-1, FRAMES):
		await _pose(c, f)
		for l: String in made:
			var x := 0
			for k: Array in made[l][1]:
				var mi: MeshInstance3D = k[0]
				var a := mi.bake_mesh_from_current_skeleton_pose().surface_get_arrays(0)
				var t := c.global_transform.affine_inverse() * mi.global_transform
				for i: int in k[1]:
					var p: Vector3 = t * a[Mesh.ARRAY_VERTEX][i]
					var n: Vector3 = (t.basis * a[Mesh.ARRAY_NORMAL][i]).normalized() * 0.5 + Vector3.ONE * 0.5
					# المكان في 16 بت (صورتين 8 بت: أي تلفون بيقراهم)، والاتجاه في خانة الشفافية
					var hi := Color(); var lo := Color()
					for ax in 3:
						var q := roundi(clampf((p[ax] + 1.0) / 4.0, 0.0, 1.0) * 65535.0)
						hi[ax] = (q >> 8) / 255.0; lo[ax] = (q & 255) / 255.0
					var o := ((n - Vector3.ONE * 0.5) * 2.0).octahedron_encode()
					hi.a = o.x; lo.a = o.y
					made[l][2].set_pixel(x, f + 1, hi); made[l][3].set_pixel(x, f + 1, lo)
					if f < 0: made[l][0][Mesh.ARRAY_VERTEX][x] = p; made[l][0][Mesh.ARRAY_NORMAL][x] = (n - Vector3.ONE * 0.5) * 2.0
					x += 1
	for l: String in made:
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made[l][0])
		m.custom_aabb = m.get_aabb().grow(0.5)
		_save(m, "camel_" + l)
		ResourceSaver.save(ImageTexture.create_from_image(made[l][2]), OUT + "camel_%s_hi.res" % l, ResourceSaver.FLAG_COMPRESS)
		ResourceSaver.save(ImageTexture.create_from_image(made[l][3]), OUT + "camel_%s_lo.res" % l, ResourceSaver.FLAG_COMPRESS)
	print("STRIDE ", WALK_V / ((0.55 + 0.12 * WALK_V) * c.freq_k), " m per cycle")
	c.queue_free()

func _pose(c: BishariCamel, f: int) -> void:
	c._v = 0.0 if f < 0 else WALK_V
	c.phase = maxf(f, 0) / float(FRAMES)
	c.step(0.0, c._v)
	await get_tree().process_frame

func _lod(arr: Array, most: int) -> PackedInt32Array:
	var im := ImporterMesh.new()
	var a := []; a.resize(Mesh.ARRAY_MAX)
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]: a[k] = arr[k]
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for l in im.get_surface_lod_count(0):
		if idx.size() / 3 <= most: break
		idx = im.get_surface_lod_indices(0, l)
	return idx

## أول مستوى LOD من Godot عدد مثلثاتو تحت المطلوب، ومن غير النقاط الزايدة
func _reduce(arr: Array, most: int) -> ArrayMesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60.0, 25.0, [])
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for l in im.get_surface_lod_count(0):
		if idx.size() / 3 <= most: break
		var nx := im.get_surface_lod_indices(0, l)
		if _top(arr, nx) < _top(arr, idx) - _crown: break      # الاختصار أكل العِمّة
		idx = nx
	var map := {}
	var out := []; out.resize(Mesh.ARRAY_MAX)
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
		if arr[k] != null: out[k] = arr[k].slice(0, 0)
	var ni := PackedInt32Array()
	for i in idx:
		if not map.has(i):
			map[i] = map.size()
			for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
				if arr[k] != null: out[k].append(arr[k][i])
		ni.append(map[i])
	out[Mesh.ARRAY_INDEX] = ni
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m

func _top(arr: Array, idx: PackedInt32Array) -> float:
	var y := 0.0
	for i in idx: y = maxf(y, arr[Mesh.ARRAY_VERTEX][i].y)
	return y

func _save(m: ArrayMesh, n: String) -> void:
	var e := ResourceSaver.save(m, OUT + n + ".res", ResourceSaver.FLAG_COMPRESS)
	print("SAVED %s  tris %d  verts %d  box %s  err %d" % [n, m.surface_get_array_index_len(0) / 3, m.surface_get_array_len(0), m.get_aabb(), e])
