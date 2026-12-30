class_name StationYard
extends RefCounted
## المواقف التلاتة (world.json: sectors.stations، من tools/stations.js): موقف الركشات والكوارو جنب السوق،
## موقف اللواري والعربات للأرياف البعيدة، وموقف الباصات لبرّه المدينة. الركوب نفسو في core/stations.gd.
## الأرض والرواكيب والناس بيتبنو مع بلاطة الأرض بنفس الـ MultiMesh بتاع الحي (L)، والدكاكين صفوف سوق عادية (MarketRows).
## الباصات ذاتها بتطلع وبترجع: actors/bus_line.gd (محلاتها x من -33 لـ -13.5، والدخلة عند x = 4.2: يفضلو فاضيات).
## باقي الوسايل واقفة شكل بس: رسمة واحدة لكل نوع (قريب أو بعيد)، بدون حساب في الفريم.
## المحلي: x على طول الشارع، +z = ناحية الشارع. نص الموقف (0، 0) لازم يفضل فاضي: اللاعب بينزل فيهو.

const DIR := "res://assets/vehicles/traffic/city_"
## الوسايل: [نوع، x، z، لفّة]
const PARK := {
	"near": [["rickshaw", 2.6, 3.4, 0.05], ["rickshaw", 5.3, 3.6, -0.04], ["rickshaw", 8.0, 3.3, 0.06], ["rickshaw", 10.7, 3.5, 0.0], ["karo_sacks", -11.0, 2.4, 0.08], ["karo_sacks", -7.7, 2.7, -0.05], ["karo_water", -4.4, 2.3, 0.04]],
	"far": [["lorry", -21.5, 6.6, 0.03], ["lorry", -17.3, 6.2, -0.03], ["lorry", -13.1, 6.7, 0.02], ["daffar", -8.9, 6.9, 0.0], ["daffar", -5.3, 6.6, 0.04], ["buffalo", 5.0, 7.0, 0.05], ["buffalo", 8.5, 7.2, -0.04], ["cruiser", 12.0, 7.0, 0.03], ["cruiser", 15.5, 7.3, 0.0], ["cruiser", 19.0, 6.9, -0.05]],
	"bus": [["rickshaw", 29.0, 16.0, -0.5], ["rickshaw", 32.0, 16.6, -0.45], ["rickshaw", 35.0, 16.2, -0.5]]}
## نص العرض ونص الطول ومكان نص الجسم، للتصادم
const BODY := {"rickshaw": [0.64, 1.3, 0.0], "karo_sacks": [0.72, 1.9, 0.35], "karo_water": [0.72, 1.9, 0.35], "lorry": [1.2, 3.35, -0.25], "daffar": [1.05, 2.5, 0.0], "cruiser": [0.95, 2.35, 0.0], "buffalo": [0.95, 2.6, -0.15], "bus": [1.25, 5.3, 0.0]}
const PAINT := {"rickshaw": ["d8b021", "2f7d46", "2d62a8", "b8342a"], "lorry": ["c23b2c", "2f6fa8", "3a8a55"], "daffar": ["e8e6df", "4d8fb0"], "cruiser": ["f0eee8", "c9b88c", "5c6b52"], "buffalo": ["f0eee8", "6d7f8c"], "bus": ["f0eee8", "dfe7ea", "e9d9a8", "8fb7c9"]}
## الرواكيب: [x، z، العرض]
const SHADES := {"near": [[4.4, -4.3, 14.0]], "far": [[13.0, -8.2, 17.0]], "bus": [[17.0, -12.5, 18.0], [17.0, 2.0, 18.0]]}
const TREES := {"near": [], "far": [[22.6, -11.4]], "bus": [[33.0, -17.0], [2.4, -18.5], [34.5, 6.0]]}

static var _mat: ShaderMaterial

static func in_tile(k: Vector2i) -> Array:
	return WorldData.stations.filter(func(s: Dictionary) -> bool: return WorldData.tile_key(float(s["x"]), float(s["z"])) == k)

static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/parked_vehicle.gdshader")
	return _mat

static func build(D: DistrictBuilder, s: Dictionary, L: Dictionary, col_on: bool, node: Node3D) -> void:
	var keep := [D.R.state, D.P.state]
	D.R.seed = hash(s["id"]); D.P.seed = hash(str(s["id"]) + "p")
	D._frame(float(s["x"]), float(s["z"]), float(s["ry"]))
	var use: String = s["use"]
	for q: Array in SHADES[use]: _shade(D, L, q[0], q[1], q[2], col_on)
	for q: Array in TREES[use]:
		var t := D._w(q[0], q[1])
		L["neem"].add(t.x, D.gh(t.x, t.y) - 0.05, t.y, D.R.randf() * TAU, D.rr(0.75, 0.9), D.rr(0.75, 0.9))
		if col_on: Collision.add_circle(t.x, t.y, 0.35)
	_things(D, L, use, col_on)
	_park(D, PARK[use], node, col_on)
	# اللافتة على الشارع في الركن
	D.facility.sign_board({"x": s["x"], "z": s["z"], "w": s["w"], "d": float(s["d"]) - 2.4, "ry": s["ry"], "name": s["name"], "wall": false, "gate": -6.2 if use != "near" else -7.0}, node)
	D.R.state = keep[0]; D.P.state = keep[1]

## راكوبة زنك مفتوحة، تحتها مصاطب وناس مستنيين
static func _shade(D: DistrictBuilder, L: Dictionary, x: float, z: float, w: float, col_on: bool) -> void:
	var c := D._w(x, z)
	var y := D.gh(c.x, c.y)
	var n := maxi(1, roundi(w / 4.6))
	var step := w / n
	for i in n:
		var p := D._w(x + (i + 0.5) * step - w * 0.5, z)
		DistrictBuilder.sheet(L["zinc"], p.x, y + 2.72 + D.rr(0.0, 0.05), p.y, D._ry, 0.09, step + 0.12, 4.3, D.zinc_col(0.5, 0.15))
		var b := D._w(x + (i + 0.5) * step - w * 0.5, z - 1.0)
		L["bench"].add(b.x, y, b.y, D._ry)
		if col_on: Collision.add_box(b.x, b.y, 0.9, 0.25, D._ry, 0.6)
		for k in 2:
			var seat := D._w(x + (i + 0.5) * step - w * 0.5 + (k - 0.5) * 0.95, z - 0.95)
			if D.P.randf() < 0.62: D.person(L, "womanSit" if D.P.randf() < 0.45 else ("manSit" if D.P.randf() < 0.6 else "shirtSit"), seat, y + 0.28, D._ry, false, People.BUYER)
		if D.P.randf() < 0.55:
			var at := D._w(x + (i + 0.5) * step - w * 0.5 + D.P.randf_range(-1.2, 1.2), z + D.P.randf_range(0.5, 1.4))
			D.person(L, ["manStand", "womanStand", "shirtStand"][D.P.randi() % 3], at, y, D._ry + D.P.randf_range(-0.9, 0.9), col_on, People.BUYER)
	for i in n + 1:
		for dz: float in [-1.95, 1.95]:
			var pp := D._w(x + i * step - w * 0.5, z + dz)
			L["post"].add(pp.x, y, pp.y, D._ry, 1, 2.6 - dz * 0.09, Color("6b5540"), 0, 0, 1.0)
			if col_on: Collision.add_circle(pp.x, pp.y, 0.1)
	if col_on: Collision.add_roof(c.x, c.y, w * 0.5, 2.15, D._ry, 2.5, 2.9)
	for k: float in [-0.25, 0.3]:
		var l := D._w(x + w * k, z)
		D.lamp(l.x, y + 2.45, l.y, D._ry, NightLights.STALL, 0.3 + k)

## العفش والناس بين الوسايل
static func _things(D: DistrictBuilder, L: Dictionary, use: String, col_on: bool) -> void:
	var put := func(key: String, x: float, z: float, a: float, hw: float, hd: float) -> void:
		var p := D._w(x, z)
		L[key].add(p.x, D.gh(p.x, p.y), p.y, D._ry + a, D.rr(0.85, 1.0), D.rr(0.8, 1.0))
		if col_on: Collision.add_box(p.x, p.y, hw, hd, D._ry + a)
	var who := func(key: String, x: float, z: float, a: float) -> void:
		var p := D._w(x, z)
		D.person(L, key, p, D.gh(p.x, p.y), D._ry + a, col_on, People.TRADER)
	match use:
		"near":
			put.call("sacks", -10.4, -4.4, 0.1, 1.0, 0.55); put.call("sacks", -7.6, -4.7, -0.08, 1.0, 0.55); put.call("goodsA", -5.0, -4.6, 0.05, 0.9, 0.5)
			who.call("manStand", -9.3, 0.5, 2.4); who.call("shirtStand", -2.9, 3.6, -1.2); who.call("shirtStand", 6.7, 5.4, 0.2)
		"far":
			put.call("sacks", -15.2, 0.6, 0.1, 1.0, 0.55); put.call("sacks", -10.9, 0.9, -0.1, 1.0, 0.55); put.call("bales", -19.6, 0.4, 0.2, 1.0, 0.6)
			who.call("manStand", -13.0, 0.4, 0.3); who.call("shirtStand", -7.1, 3.4, 2.6); who.call("shirtStand", 6.8, 3.4, 0.5); who.call("manStand", 13.7, 3.2, 2.8)
		"bus":
			put.call("sacks", 9.0, 7.0, 0.3, 1.0, 0.55); put.call("bales", 12.0, 7.6, -0.2, 1.0, 0.6); put.call("sacks", 24.0, 6.8, 0.1, 1.0, 0.55)
			who.call("shirtStand", -8.0, 9.5, 0.6); who.call("manStand", -7.0, 8.4, -2.2); who.call("shirtStand", 27.0, 14.0, 0.4); who.call("womanStand", 10.4, 5.6, 1.0); who.call("manStand", 22.6, 5.4, -0.6)

static func _park(D: DistrictBuilder, list: Array, node: Node3D, col_on: bool) -> void:
	var by := {}
	for q: Array in list:
		if not by.has(q[0]): by[q[0]] = []
		by[q[0]].append(q)
		if col_on:
			var b: Array = BODY[q[0]]
			var a: float = D._ry + float(q[3])
			var p := D._w(q[1], q[2])
			Collision.add_box(p.x + sin(a) * b[2], p.y + cos(a) * b[2], b[0], b[1], a, 1.3 if b[0] < 0.8 else 2.2)
	var far := minf(Quality.town_far(), 280.0)
	for kind: String in by:
		var mine: Array = by[kind]
		for near: bool in [true, false]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
			mm.mesh = load("%s%s_%s.res" % [DIR, kind, "near" if near else "far"])
			mm.instance_count = mine.size()
			for i in mine.size():
				var q: Array = mine[i]
				var p := D._w(q[1], q[2])
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, D._ry + float(q[3])), Vector3(p.x, D.gh(p.x, p.y), p.y)))
				var pal: Array = PAINT.get(kind, ["ffffff"])
				var col := Color(str(pal[i % pal.size()])).srgb_to_linear()
				mm.set_instance_custom_data(i, col); mm.set_instance_color(i, Color.WHITE)      # من غير لون النقط بتطلع سودا
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm; mi.material_override = mat()
			var cut := (30.0 if Quality.tier <= Quality.LOW else 48.0) * (1.4 if kind == "bus" else 1.0)
			if near: mi.visibility_range_end = cut
			else: mi.visibility_range_begin = cut; mi.visibility_range_end = far; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mi)
