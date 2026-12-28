extends Node
## أشكال ناس المدينة من بلندر (art/characters/town_people/work/mesh_*.json) لملفات اللعبة.
##   godot --headless --path game res://scripts/core/gen_people_tool.tscn        (بعد 04_atlas.py)
## UV2: x = الحتة البتتحرك + الوزن (العشري)، y = ارتفاع المفصل (كتف لليدين، ركبة للرجلين، حوض للجلابية، رقبة للراس)
const SRC := "res://../art/characters/town_people/work/"
const OUT := "res://assets/people/"
const SHIN := ["walk_man", "manStand", "walk_woman", "womanStand"]
const LEAN := {"walk_man": 0.15, "manStand": 0.15, "walk_woman": 0.08, "womanStand": 0.08, "walk_girl": 0.13, "girlStand": 0.10}

func _ready() -> void:
	var total := 0
	for f in DirAccess.get_files_at(ProjectSettings.globalize_path(SRC)):
		if not f.begins_with("mesh_") or not f.ends_with(".json"): continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(SRC) + f))
		var name_ := f.trim_prefix("mesh_").trim_suffix(".json")
		var n: int = d["pos"].size()
		var pos := PackedVector3Array(); var nrm := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var col := PackedColorArray(); var idx := PackedInt32Array()
		pos.resize(n); nrm.resize(n); uv.resize(n); uv2.resize(n); col.resize(n)
		for i in n:
			pos[i] = Vector3(d["pos"][i][0], d["pos"][i][1], d["pos"][i][2])
			nrm[i] = Vector3(d["nrm"][i][0], d["nrm"][i][1], d["nrm"][i][2]).normalized()
			uv[i] = Vector2(d["uv"][i][0], d["uv"][i][1])
			var tag := int(d["tag"][i][0])
			if tag == WalkMesh.SKIRT:                 # القماش وقع مايل لقدام: طرفو يرجع فوق الرجلين
				for k: String in LEAN: if f.contains(k): pos[i].z -= LEAN[k] * clampf(1.0 - pos[i].y / float(d["hip"]), 0.0, 1.0)
				if f.contains("walk_"): pos[i].z += (pos[i].z - 0.03) * 0.12 * clampf(1.0 - pos[i].y / float(d["hip"]), 0.0, 1.0)
			elif SHIN.has(name_) and tag in [WalkMesh.LEG_L, WalkMesh.LEG_R] and pos[i].y > 0.13:      # الساق جوه القماش أرفع، عشان ما تطلع منو
				var thin := 1.0 - 0.42 * smoothstep(0.13, 0.26, pos[i].y)
				pos[i].x = signf(pos[i].x) * 0.095 + (pos[i].x - signf(pos[i].x) * 0.095) * thin
				pos[i].z = 0.02 + (pos[i].z - 0.02) * thin
			uv2[i] = Vector2(tag + clampf(d["tag"][i][1], 0.0, 1.0) * 0.98, d["shoulder"] if tag in [WalkMesh.ARM_L, WalkMesh.ARM_R] else (d["knee"] if tag in [WalkMesh.LEG_L, WalkMesh.LEG_R] else (d["neck"][1] if tag == WalkMesh.HEAD else d["hip"])))
			col[i] = Color(1, 1, 1, d["code"][i])
		var t: Array = d["idx"]
		idx.resize(t.size())
		for i in range(0, t.size(), 3): idx[i] = int(t[i]); idx[i + 1] = int(t[i + 2]); idx[i + 2] = int(t[i + 1])
		if f.begins_with("mesh_walk_"): _loads(f.contains("woman"), f.contains("youth") or f.contains("girl"), d, pos, nrm, uv, uv2, col, idx)
		n = pos.size()
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_NORMAL] = nrm; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = uv2; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = idx
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		im.generate_lods(60.0, 25.0, [])
		var m: ArrayMesh = im.get_mesh()

		var err := ResourceSaver.save(m, OUT + name_ + ".res", ResourceSaver.FLAG_COMPRESS)
		total += FileAccess.get_file_as_bytes(OUT + name_ + ".res").size()
		print("%-12s tris %d verts %d lods %d  hip %.2f knee %.2f shoulder %.2f  err %d" % [name_, idx.size() / 3, n, im.get_surface_lod_count(0), d["hip"], d["knee"], d["shoulder"], err])
	print("total KB ", total / 1024)
	get_tree().quit()

## الحاجات البيشيلوها: كيس في اليد اليمين، وقفة على راس المرة، وشنطة ضهر. الشادر بيخفيها لو ما شايلين
func _loads(head: bool, back: bool, d: Dictionary, pos: PackedVector3Array, nrm: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, col: PackedColorArray, idx: PackedInt32Array) -> void:
	var hand := Vector3(0, 9, 0); var top := 0.0; var behind := 0.0
	for i in pos.size():
		if int(uv2[i].x) == WalkMesh.ARM_R and pos[i].y < hand.y: hand = pos[i]
		top = maxf(top, pos[i].y)
		if absf(pos[i].y - (d["shoulder"] - 0.18)) < 0.12 and absf(pos[i].x) < 0.1: behind = minf(behind, pos[i].z)
	# كيس: مربع بحواف ناعمة وضيق من فوق
	_loft(hand + Vector3(0, -0.30, 0), [[0.0, 0.02, 0.03], [0.01, 0.065, 0.12], [0.14, 0.07, 0.125], [0.23, 0.045, 0.09], [0.30, 0.008, 0.02]], 8, 2, WalkMesh.HAND_BAG, d["shoulder"], People.WHITE, pos, nrm, uv, uv2, col, idx)
	if head:
		_loft(Vector3(0, top - 0.015, float(d["neck"][1]) - 0.03), [[0.0, 0.06, 0.06], [0.015, 0.15, 0.15], [0.09, 0.195, 0.195], [0.16, 0.215, 0.215], [0.155, 0.19, 0.19]], 12, 0, WalkMesh.HEAD_LOAD, 0.0, People.PLAIN, pos, nrm, uv, uv2, col, idx)
		_loft(Vector3(0, top + 0.13, float(d["neck"][1]) - 0.03), [[0.0, 0.195, 0.195], [0.055, 0.14, 0.14], [0.085, 0.0, 0.0]], 10, 1, WalkMesh.HEAD_LOAD, 0.0, People.PLAIN, pos, nrm, uv, uv2, col, idx)
	if back:
		_loft(Vector3(0, float(d["shoulder"]) - 0.36, behind - 0.055), [[0.0, 0.03, 0.02], [0.01, 0.13, 0.065], [0.18, 0.14, 0.07], [0.33, 0.12, 0.055], [0.37, 0.03, 0.02]], 10, 3, WalkMesh.BACK_BAG, 0.0, People.PLAIN, pos, nrm, uv, uv2, col, idx)

## حلقات [ارتفاع، نص العرض، نص التخانة]. cell = أي مربع في صورة الحاجات (الركن اليمين الفوق)
func _loft(at: Vector3, rings: Array, seg: int, cell: int, tag: int, pivot: float, code: float, pos: PackedVector3Array, nrm: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, col: PackedColorArray, idx: PackedInt32Array) -> void:
	var b := pos.size()
	for r in rings.size():
		var q: Array = rings[r]
		var up: Array = rings[mini(r + 1, rings.size() - 1)]
		var dn: Array = rings[maxi(r - 1, 0)]
		for i in seg + 1:
			var a := TAU * i / seg
			pos.append(at + Vector3(sin(a) * q[1], q[0], cos(a) * q[2]))
			nrm.append(Vector3(sin(a) * maxf(up[0] - dn[0], 0.001), dn[1] - up[1], cos(a) * maxf(up[0] - dn[0], 0.001)).normalized())
			var u := absf(fposmod(2.0 * i / seg, 2.0) - 1.0)
			uv.append(Vector2((1984.0 + 3.0 + 58.0 * u) / 2048.0, (256.0 - 64.0 * cell - 3.0 - 58.0 * float(r) / (rings.size() - 1)) / 1024.0))
			uv2.append(Vector2(tag + 0.98, pivot)); col.append(Color(1, 1, 1, code))
	for r in rings.size() - 1:
		for i in seg:
			var p := b + r * (seg + 1) + i
			idx.append_array([p, p + seg + 1, p + 1, p + 1, p + seg + 1, p + seg + 2])
