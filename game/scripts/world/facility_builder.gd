class_name FacilityBuilder
extends RefCounted
## المدارس والمباني العامة والمستشفى والجوامع والأسواق الصغيرة (world.json: sectors.facilities).
## المكان والبلوكات (بصمات المباني) جاية من البيانات. هنا الشكل بس، من docs/ARCHITECTURE_REF.md (4.1–4.4):
##   سور وباب، ومبنى طويل بسقف زنك بميلتين وبرندة لكل بلوك، وسارية علم للمدرسة، وشجر.
## DistrictBuilder بيناديه مع البلاطة اللي فيها المركز، وكله MultiMesh. المحلي: +z = جهة الباب.

const GATE_W := 4.4           # الجمل والعربية بيدخلوا

## kind → حيطة السور، المباني، الشبابيك والأبواب، الزنك، البوابة، نوع الضلفة
const STYLE := {
	"school": {"wall": "d0be8e", "blocks": ["b39a72", "b39a72", "d8c48c"], "shut": "6fa0c8", "zinc": "9fa09b", "gate": "e6e4dc", "bars": true, "post": "b8b0a0"},
	"health": {"wall": "d8c49a", "blocks": ["d8c49a", "dccba6"], "shut": "3f9a4a", "zinc": "c9cdca", "gate": "3f9a4a", "bars": false, "post": "b39a72"},
	"public": {"wall": "d6cbae", "blocks": ["8b8672", "cbbf9f", "c4b088"], "shut": "7a5640", "zinc": "9fa09b", "gate": "68b09a", "bars": false, "post": "68b09a"},
	"mosque": {"wall": "d4c6a0", "blocks": ["cfc09a"], "shut": "4f8f5e", "zinc": "b0b9be", "gate": "4f8f5e", "bars": false, "post": "c9b48a"},
	"compound": {"wall": "b39a72", "blocks": ["b39a72", "a8916a"], "shut": "70777a", "zinc": "9fa09b", "gate": "70777a", "bars": false, "post": "a8916a"},
	"market": {"wall": "b39a72", "blocks": ["a8916a", "b8a27a", "c4b088"], "shut": "7fa3b8", "zinc": "9fa09b", "gate": "7fa3b8", "bars": false, "post": "a8916a"},
	"hq": {"wall": "d8cba4", "blocks": ["d8c48c", "cfc09a"], "shut": "5a7f9a", "zinc": "b0b9be", "gate": "3f6f8f", "bars": false, "post": "3f6f8f"},
	"police": {"wall": "dfe0d8", "blocks": ["e4e2d6", "d8dcdc"], "shut": "2f4f80", "zinc": "9fa09b", "gate": "2f4f80", "bars": false, "post": "2f4f80", "belt": "4a6a9a"},
	"prison": {"wall": "b8ab90", "blocks": ["b8ab90", "a89a80"], "shut": "4f5558", "zinc": "9fa09b", "gate": "4f5558", "bars": false, "post": "a0937a", "h": 4.4},
	"base": {"wall": "b8a878", "blocks": ["c4b484", "b8a878"], "shut": "5f6838", "zinc": "8f927c", "gate": "5f6838", "bars": false, "post": "5f6838", "belt": "7a8050"},
	"fuel": {"wall": "d8d4c8", "blocks": ["dfe0d8", "d8d4c8"], "shut": "3f7fa8", "zinc": "c9cdca", "gate": "3f7fa8", "bars": false, "post": "3f7fa8"},
	"store": {"wall": "c8b48c", "blocks": ["cdbb94", "b9a47c", "d8cba4"], "shut": "5a7f9a", "zinc": "a9aeac", "gate": "5a7f9a", "bars": false, "post": "b39a72"},
	"livestock": {"wall": "b39a72", "blocks": ["a3906c"], "shut": "70777a", "zinc": "9fa09b", "gate": "70777a", "bars": false, "post": "a8916a"},
}

var B   # WorldBuilder
var W   # WorldData
var R := RandomNumberGenerator.new()
var _o := Vector2.ZERO
var _ry := 0.0
var _y := 0.0
var _hw := 0.0
var _hd := 0.0
var _blocks: Array = []
var _busy: Array[Vector3] = []
var _gin := false
var life := FacilityLife.new()

func _init(builder) -> void:
	B = builder
	W = WorldData

func rr(a: float, b: float) -> float: return R.randf_range(a, b)
func _w(lx: float, lz: float) -> Vector2:
	return _o + Vector2(lx * cos(_ry) + lz * sin(_ry), -lx * sin(_ry) + lz * cos(_ry))

## المرافق اللي مركزها جوه البلاطة
func in_tile(k: Vector2i) -> Array:
	return W.facilities.filter(func(f: Dictionary) -> bool: return W.tile_key(float(f["x"]), float(f["z"])) == k)

## L = الـ Scatters بتاعة البلاطة (من DistrictBuilder) عشان draw calls ما تزيد لكل مرفق
func build(f: Dictionary, L: Dictionary, col_on: bool, node: Node3D) -> void:
	_o = Vector2(float(f["x"]), float(f["z"]))
	_ry = f["ry"]
	_hw = float(f["w"]) * 0.5
	_hd = float(f["d"]) * 0.5
	_y = W.get_height(_o.x, _o.y)                      # الأرض جوه السور مستوية (WorldData.height_core)
	_blocks = f.get("blocks", [])
	_busy.clear()
	R.seed = hash(str(f["id"]))
	var kind: String = f["kind"]
	var st: Dictionary = STYLE.get(kind, STYLE["compound"])
	var gx := clampf(float(f.get("gate", 0.0)), -_hw + GATE_W, _hw - GATE_W)
	if f.get("wall", true): _walls(L, st, gx, col_on)
	_busy.append(Vector3(gx, _hd - 3.0, 4.5))
	if str(f["id"]) == "hospital": _busy.append_array([Vector3(21, 67, 5.0), Vector3(13, 66, 6.0), Vector3(6, 67, 7.0)])      # لفّة الإسعاف (traffic.AMB_IN)
	_gin = str(f["id"]) == "gin"
	# نور الحارس على الباب. المستشفى طول الليل (طاقة شمسية)
	var gl := _w(gx + GATE_W * 0.5 + 0.3, _hd + 0.45)
	if kind in ["health", "mosque", "public", "hq", "police", "prison", "base", "store"] or _gin:
		B.district.lamp(gl.x, _y + 2.7, gl.y, _ry, NightLights.HOSPITAL if kind == "health" else (NightLights.MOSQUE if kind == "mosque" else NightLights.GATE), 0.05)
	for b: Array in _blocks: _block(L, kind, st, b, col_on)
	match kind:
		"school": if str(f["id"]) != "quran_school": _flag(L, col_on)      # الخلوة ما مدرسة حكومية
		"mosque": _mosque(L, col_on)
		"market": _small_market(L, col_on)
		"livestock": _livestock(L, col_on)
	if str(f["id"]) == "gin": _cotton(L, col_on)
	life.build(self, f, L, col_on, node)
	if f.has("lorries"): _lorries(f, col_on, node)
	_trees(L, kind, col_on)

# ------------------------------------------------------------------ السور
func _walls(L: Dictionary, st: Dictionary, gx: float, col_on: bool) -> void:
	var col := Color(str(st["wall"]))
	var g := GATE_W * 0.5 + 0.3
	var H: float = st.get("h", 2.5)
	for s: Array in [[Vector2(-_hw, _hd), Vector2(gx - g, _hd)], [Vector2(gx + g, _hd), Vector2(_hw, _hd)], [Vector2(_hw, _hd), Vector2(_hw, -_hd)],
			[Vector2(_hw, -_hd), Vector2(-_hw, -_hd)], [Vector2(-_hw, -_hd), Vector2(-_hw, _hd)]]:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var n := maxi(1, ceili(a.distance_to(b) / 12.0))
		for i in n:
			var p := _w(a.lerp(b, float(i) / n).x, a.lerp(b, float(i) / n).y)
			var q := _w(a.lerp(b, float(i + 1) / n).x, a.lerp(b, float(i + 1) / n).y)
			var m := (p + q) * 0.5
			var ry := atan2(-(q.y - p.y), q.x - p.x)
			L["wall"].add(m.x, _y - 0.4, m.y, ry, p.distance_to(q) + 0.05, H, col, 0, 0, 0.28)
			if st.has("belt"): L["wall"].add(m.x, _y - 0.4, m.y, ry, p.distance_to(q) + 0.03, 1.15, Color(str(st["belt"])), 0, 0, 0.32)
			L["wall"].add(p.x, _y - 0.4, p.y, ry, 0.42, H + 0.22, Color(str(st["post"])), 0, 0, 0.42)      # عمود كل 12 م
			if col_on: Collision.add_box(m.x, m.y, p.distance_to(q) * 0.5, 0.18, ry, H - 0.4)
	for sg: float in [-1.0, 1.0]:
		var p := _w(gx + sg * (GATE_W * 0.5 + 0.3), _hd)
		L["wall"].add(p.x, _y - 0.4, p.y, _ry, 0.6, 3.4, Color(str(st["post"])), 0, 0, 0.6)
		if col_on: Collision.add_box(p.x, p.y, 0.3, 0.3, _ry)
		var h := _w(gx + sg * (GATE_W * 0.5 - 0.02), _hd - 0.1)
		L["gateBars" if st["bars"] else "gate"].add(h.x, _y, h.y, _ry + PI * 0.5 + sg * 0.12, 0.86, 1.0, Color(str(st["gate"])), 0, 0, 1.0)
	# اللوحة فوق الباب، والاسم بيكتبو sign_board()
	var bp := _w(gx, _hd)
	L["wall"].add(bp.x, _y + 2.95, bp.y, _ry, GATE_W + 0.9, 0.95, Color("4f8f6a") if st["bars"] else Color(str(st["gate"])).darkened(0.1), 0, 0, 0.12)

# ------------------------------------------------------------------ المباني
func _at(b: Array, u: float, v: float, a: float) -> Vector2:
	return _w(float(b[0]) + u * cos(a) + v * sin(a), float(b[1]) - u * sin(a) + v * cos(a))

func _block(L: Dictionary, kind: String, st: Dictionary, b: Array, col_on: bool) -> void:
	var w: float = b[2]
	var d: float = b[3]
	var a: float = b[4]
	if w < d: a += PI * 0.5; var sw := w; w = d; d = sw
	# الوش (البرندة) لجهة نص الحوش
	if Vector2(sin(a), cos(a)).dot(Vector2(-float(b[0]), -float(b[1]))) < 0.0: a += PI
	var ry := _ry + a
	var p := _at(b, 0, 0, a)
	var cols: Array = st["blocks"]
	var col := Color(str(cols[R.randi() % cols.size()])) * rr(0.96, 1.04)
	var shut := Color(str(st["shut"]))
	var zc := Color(str(st["zinc"])) * rr(0.94, 1.05)
	var y := _y - 0.1
	if kind == "store": StoreBuilder.room(self, L, st, b, col, zc, col_on); return
	if b.size() > 5 and int(b[5]) == 2:                 # طابقين
		TwoStorey.draw(B.district, L, p, y, ry, w, d, col, shut, col_on, 2.3 if d >= 7.0 and w >= 12.0 else 0.0, NightLights.HOSPITAL if kind == "health" else NightLights.HOUSE)
		return
	if kind == "mosque" and w > 9.0:                    # صالة بسقف مسطح وشبابيك
		var h := 5.0 if w > 20.0 else 4.2
		L["wall"].add(p.x, y, p.y, ry, w, h, col, 0, 0, d)
		L["wall"].add(p.x, y + h - 0.05, p.y, ry, w + 0.4, 0.5, col * 0.9, 0, 0, d + 0.4)
		for side: float in [1.0, -1.0]:
			_row(L, "window", b, a, w, d * 0.5 * side, 0.0 if side > 0.0 else PI, 3.2, shut, y + 0.1, 1.55)
			_row(L, "window", b, a + PI * 0.5, d, w * 0.5 * side, 0.0 if side > 0.0 else PI, 3.2, shut, y + 0.1, 1.55)
		for u: float in [-0.3, 0.0, 0.3]:
			for sd: float in [1.0, -1.0]:
				var q := _at(b, w * u, sd * (d * 0.5 + 0.05), a)
				B.district.lamp(q.x, y + 3.3, q.y, ry + (0.0 if sd > 0.0 else PI), NightLights.MOSQUE, 0.5)
		if col_on: Collision.add_box(p.x, p.y, w * 0.5, d * 0.5, ry, h + 0.4)
		return
	if kind == "market" and w > 8.0:                    # دكاكين تحت الزنك
		_shops_block(L, b, a, w, d, col, col_on)
		return
	if _gin and w > 25.0:
		_gin_shed(L, b, a, w, d, col, zc, col_on)
		return
	if w * d < 60.0:
		_small_block(L, b, a, w, d, col, shut, zc, col_on)
		return
	var ver := 2.3 if kind in ["school", "public", "health", "hq", "police", "prison", "base"] and d >= 7.0 and w >= 12.0 else 0.0
	var bd := d - ver
	var H := 4.4 if kind != "compound" else (6.2 if d > 12.0 else 4.8)
	var bp := _at(b, 0, -ver * 0.5, a)
	DistrictBuilder.gable(L, bp.x, y, bp.y, ry, w, bd, H, col, zc)
	L["wall"].add(bp.x, y, bp.y, ry, w + 0.1, 0.95 if st.has("belt") else 0.75, Color(str(st["belt"])) if st.has("belt") else col * 0.78, 0, 0, bd + 0.1)       # حزام تحت غامق
	if col_on: Collision.add_box(bp.x, bp.y, w * 0.5, bd * 0.5, ry, H * 0.9)
	var front := d * 0.5 - ver
	_row(L, "frontM", b, a, w, front + 0.05, 0.0, 4.4 if kind != "school" else 3.9, shut, y)
	_row(L, "window", b, a, w, -d * 0.5 - 0.05, PI, 3.0, shut, y)
	if kind == "health":
		var nl := maxi(1, roundi(w / 9.0))
		for i in nl:
			var q := _at(b, w * ((i + 0.5) / nl - 0.5), front + 0.05, a)
			B.district.lamp(q.x, y + 2.5, q.y, ry, NightLights.HOSPITAL, 0.5)
	if ver > 0.0:
		var hw_y := H * Props.HALL_WALL
		var tilt := 0.13
		var ap := _at(b, 0, front + ver * 0.5 + 0.1, a)
		DistrictBuilder.sheet(L["zinc"], ap.x, y + hw_y - 0.28 - tan(tilt) * (ver * 0.5 + 0.1), ap.y, ry, tilt, w + 0.3, (ver + 0.5) / cos(tilt), zc * 0.96)
		L["wall"].add(ap.x, y, ap.y, ry, w, 0.28, Color("a89a82"), 0, 0, ver)
		var n := maxi(2, roundi(w / 3.6) + 1)
		for i in n:
			var pp := _at(b, lerpf(-w * 0.5 + 0.2, w * 0.5 - 0.2, float(i) / (n - 1)), d * 0.5 - 0.15, a)
			L["post"].add(pp.x, y, pp.y, ry, 1.3, hw_y - 0.28 - tan(tilt) * ver, Color("8f9498"), 0, 0, 1.3)
		if kind == "health": _patients(L, b, a, w, d, y, ry)

## المرضى ومرافقينهم في برندات المستشفى: قاعدين مستنين، وناس واقفين يتونّسوا
func _patients(L: Dictionary, b: Array, a: float, w: float, d: float, y: float, ry: float) -> void:
	var D: DistrictBuilder = B.district
	var st := D.P.state
	D.P.seed = hash(Vector2(float(b[0]), float(b[1])))
	var n := int(w / 5.5)
	for i in n:
		var r := D.P.randf()
		if r > 0.62: continue
		var u := w * ((i + 0.5) / n - 0.5) + D.P.randf_range(-0.8, 0.8)
		if r < 0.42:
			var p := _at(b, u, d * 0.5 - 0.55, a)
			D.person(L, "womanSit" if D.P.randf() < 0.55 else "manSit", p, y + 0.28, ry, false, People.BUYER if D.P.randf() < 0.6 else People.YARD_SIT)
			if D.P.randf() < 0.5: D.person(L, "womanSit" if D.P.randf() < 0.6 else "manSit", _at(b, u + 0.85, d * 0.5 - 0.6, a), y + 0.28, ry + 0.3, false, People.BUYER)
		else:
			D.person(L, "manStand" if D.P.randf() < 0.6 else "womanStand", _at(b, u - 0.5, d * 0.5 + 1.1, a), y + 0.1, ry + PI * 0.5, false, People.BUYER)
			D.person(L, "womanStand" if D.P.randf() < 0.6 else "manStand", _at(b, u + 0.5, d * 0.5 + 1.1, a), y + 0.1, ry - PI * 0.5, false, People.BUYER)
	D.P.state = st

## عنبر المحلج: عالي، سقف بميلتين وفوقو منور للتهوية، أبواب كبيرة للعربات، ومن غير شبابيك بيوت
func _gin_shed(L: Dictionary, b: Array, a: float, w: float, d: float, col: Color, zc: Color, col_on: bool) -> void:
	var p := _at(b, 0, 0, a)
	var ry := _ry + a
	var y := _y - 0.1
	const H := 8.2
	DistrictBuilder.gable(L, p.x, y, p.y, ry, w, d, H, col, zc)
	DistrictBuilder.gable(L, p.x, y + H - 0.9, p.y, ry, w * 0.7, 2.6, 1.9, Color("70777a"), zc * 0.95, 0.4)      # المنور
	var n := roundi(w / 5.0)
	for s: float in [1.0, -1.0]:
		for i in n + 1:                                       # أكتاف طوب بتقوي الحيطة
			var q := _at(b, lerpf(-w * 0.5 + 0.3, w * 0.5 - 0.3, float(i) / n), s * (d * 0.5 + 0.1), a)
			L["wall"].add(q.x, y, q.y, ry, 0.6, H * Props.HALL_WALL - 0.2, col * 0.86, 0, 0, 0.5)
		for i in n:
			var u := w * ((i + 0.5) / n - 0.5)
			var q := _at(b, u, s * (d * 0.5 + 0.02), a)
			if s > 0.0 and i % 3 == 1: L["wall"].add(q.x, y, q.y, ry, 3.4, 3.9, Color("6f8f9f"), 0, 0, 0.16)       # باب جرّار
			else: L["wall"].add(q.x, y + 3.3, q.y, ry, 1.6, 0.8, Color("4a4238"), 0, 0, 0.12)                        # فتحة تهوية عالية
	if col_on: Collision.add_box(p.x, p.y, w * 0.5 + 0.2, d * 0.5 + 0.3, ry, H * 0.9)

## حوش المحلج: بالات مرصوصة وأكوام قطن خام جنب العنابر
func _cotton(L: Dictionary, col_on: bool) -> void:
	for i in 13:
		var heap := i >= 10
		var p := _spot(rr(-_hw, _hw) * 0.6, rr(-_hd * 0.55, _hd * 0.7), 4.6 if heap else 3.0)
		if p.x > 1e8: continue
		_busy.append(Vector3(p.x, p.y, 3.4 if heap else 1.9))
		var g := _w(p.x, p.y)
		var ry := _ry + (0.0 if R.randf() < 0.7 else PI * 0.5)
		if heap:
			L["cottonHeap"].add(g.x, _y - 0.05, g.y, rr(0, 6), rr(0.8, 1.15))
			if col_on: Collision.add_circle(g.x, g.y, 2.4)
		else:
			L["bales"].add(g.x, _y, g.y, ry)
			if col_on: Collision.add_box(g.x, g.y, 1.8, 0.9, ry)

## اسم المرفق: فوق الباب من الوشين، أو على عمودين لو ما عندو سور. بيختفي من بعيد
func sign_board(f: Dictionary, node: Node3D) -> void:
	_o = Vector2(float(f["x"]), float(f["z"]))
	_ry = f["ry"]
	var hw := float(f["w"]) * 0.5
	var hd := float(f["d"]) * 0.5
	var y: float = W.get_height(_o.x, _o.y)
	var gx := clampf(float(f.get("gate", 0.0)), -hw + GATE_W, hw - GATE_W)
	var walled: bool = f.get("wall", true)
	var p := _w(gx if walled else gx + 6.2, hd if walled else hd + 0.5)
	var root := Node3D.new()
	root.position = Vector3(p.x, y + 3.42, p.y)
	root.rotation.y = _ry
	node.add_child(root)
	if not walled:
		var k := MeshKit.new(3)
		k.box(Vector3(4.6, 0.95, 0.12), Color("4f8f6a"))
		for s: float in [-2.0, 2.0]: k.cyl(0.07, 0.07, 3.6, 5, Color("777777"), MeshKit.T(Vector3(s, -1.75, 0)))
		var mi := MeshInstance3D.new()
		mi.mesh = k.commit()
		mi.material_override = Looks.surface()
		mi.visibility_range_end = 200.0
		root.add_child(mi)
	for side: float in [0.0, PI]:
		var lb := Label3D.new()
		lb.text = f["name"]
		lb.font = WorldBuilder.ui_font()
		lb.font_size = 72
		lb.pixel_size = minf(0.0075, 4.6 / (72.0 * 0.5 * str(f["name"]).length()))
		lb.outline_size = 0; lb.shaded = true
		lb.position = Vector3(0, 0, 0.075).rotated(Vector3.UP, side)
		lb.rotation.y = side
		lb.double_sided = false
		lb.visibility_range_end = 90.0
		root.add_child(lb)

## بلوك صغير (أقل من 60 م²): نفس أوضة البيوت، زنك بميلة واحدة
func _small_block(L: Dictionary, b: Array, a: float, w: float, d: float, col: Color, shut: Color, zc: Color, col_on: bool) -> void:
	var p := _at(b, 0, 0, a)
	var ry := _ry + a
	var y := _y - 0.1
	var tan_a := 3.1 * 0.15 / d
	L["body"].add(p.x, y, p.y, ry, w, 3.1, col, 0, 0, d)
	DistrictBuilder.sheet(L["zinc"], p.x, y + 3.1 - tan_a * d * 0.5 + 0.05, p.y, ry, atan(tan_a), w + 0.6, d + 0.7, zc)
	_row(L, "frontM" if w > 3.4 else "frontS", b, a, w, d * 0.5, 0.0, 4.4, shut, y)
	if col_on: Collision.add_box(p.x, p.y, w * 0.5, d * 0.5, ry, 3.1)

## صف أبواب أو شبابيك على وش طوله w، على بُعد v من النص
func _row(L: Dictionary, key: String, b: Array, a: float, w: float, v: float, turn: float, step: float, col: Color, y: float, tall := 1.0) -> void:
	var n := maxi(1, int((w - 0.6) / step))
	for i in n:
		var p := _at(b, w * ((i + 0.5) / n - 0.5), v, a)
		L[key].add(p.x, y, p.y, _ry + a + turn, 1, tall, col)

func _shops_block(L: Dictionary, b: Array, a: float, w: float, d: float, col: Color, col_on: bool) -> void:
	var n := maxi(1, roundi(w / 4.8))
	var body_d := maxf(d - 2.2, 4.4)
	for i in n:
		var p := _at(b, w * ((i + 0.5) / n - 0.5), 0, a)
		L["shopPair"].add(p.x, _y - 0.08, p.y, _ry + a, w / n / 5.0, 1.0, col * rr(0.92, 1.08), 0, 0, body_d / 5.6)
		for s: float in [0.0, PI]:
			var ry := _ry + a + s
			L["shopDoor"].add(p.x + sin(ry) * (body_d * 0.5 + 0.01), _y - 0.08, p.y + cos(ry) * (body_d * 0.5 + 0.01), ry, 1, 1, Color(str(Props.SHOP_DOORS[R.randi() % 6])))
			var door := Vector2(p.x + sin(ry) * (body_d * 0.5 + 0.01), p.y + cos(ry) * (body_d * 0.5 + 0.01))
			L["shopOpen"].add(door.x, _y - 0.08, door.y, ry, 0.94, 1, Color(str(Props.SHOP_DOORS[i % 6])), 0, 0, 1)
			if col_on: Walkers.add_shop(door, ry, 1.1, 0.0, true)
			var run := body_d * 0.5 + 1.1
			var rust := R.randf()
			var zc := Color("b0b9be") if rust < 0.4 else (Color("9fa09b") if rust < 0.8 else Color("85695a"))
			var tilt := atan(1.33 / body_d)
			DistrictBuilder.sheet(L["zinc"], p.x + sin(ry) * run * 0.5, _y + 3.46 - tan(tilt) * run * 0.5, p.y + cos(ry) * run * 0.5, ry, tilt, w / n + 0.08, run / cos(tilt), zc * rr(0.94, 1.05))
	var c := _at(b, 0, 0, a)
	if col_on: Collision.add_box(c.x, c.y, w * 0.5, body_d * 0.5, _ry + a, 3.4)

# ------------------------------------------------------------------ حاجات خاصة بالنوع
func _free(x: float, z: float, r: float) -> bool:
	for b: Array in _blocks:
		var a: float = b[4]
		var dx := x - float(b[0])
		var dz := z - float(b[1])
		var lx := absf(dx * cos(a) - dz * sin(a)) - float(b[2]) * 0.5
		var lz := absf(dx * sin(a) + dz * cos(a)) - float(b[3]) * 0.5
		if Vector2(maxf(lx, 0.0), maxf(lz, 0.0)).length() < r: return false
	for q in _busy:
		if Vector2(x - q.x, z - q.y).length() < r + q.z: return false
	return absf(x) < _hw - 0.8 and absf(z) < _hd - 0.8

## أقرب مكان فاضي لنقطة (حلزون)
func _spot(x: float, z: float, r: float) -> Vector2:
	for i in 90:
		var p := Vector2(x, z) + Vector2(cos(i * 2.4), sin(i * 2.4)) * sqrt(float(i)) * 2.2
		if _free(p.x, p.y, r): return p
	return Vector2(1e9, 0)

func _flag(L: Dictionary, col_on: bool) -> void:
	var p := _spot(0, _hd * 0.15, 4.0)
	if p.x > 1e8: return
	_busy.append(Vector3(p.x, p.y, 7.0))
	var q := _w(p.x, p.y)
	L["flag"].add(q.x, _y - 0.05, q.y, _ry)
	if col_on: Collision.add_box(q.x, q.y, 1.2, 1.2, _ry)

func _mosque(L: Dictionary, col_on: bool) -> void:
	if _blocks.is_empty(): return
	var b: Array = _blocks[0]
	var w: float = b[2]
	var d: float = b[3]
	var c := _at(b, 0, 0, b[4])
	var h := 5.0 if maxf(w, d) > 20.0 else 4.2
	var s := clampf(minf(w, d) / 13.0, 0.8, 1.7)
	L["dome"].add(c.x, _y - 0.1 + h + 0.3, c.y, _ry, s, s)
	# المئذنة في ركن الصالة الأقرب للباب
	var best := Vector2.ZERO
	var bd := 1e9
	for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var m := _at(b, q.x * (w * 0.5 - 0.6), q.y * (d * 0.5 - 0.6), b[4])
		var dist := m.distance_to(_w(0, _hd))
		if dist < bd: bd = dist; best = m
	B.district.lamp(best.x, _y + 15.6, best.y, _ry, NightLights.MINARET, 0.5)
	L["minaret"].add(best.x, _y - 0.1, best.y, _ry + float(b[4]), 0.95 if maxf(w, d) < 20.0 else 1.1)
	if col_on: Collision.add_box(best.x, best.y, 1.4, 1.4, _ry + float(b[4]), 12.0)

func _small_market(L: Dictionary, col_on: bool) -> void:
	var D: DistrictBuilder = B.district
	D.P.seed = R.seed
	for i in 34:
		var x := rr(-_hw + 3, _hw - 3)
		var z := rr(-_hd + 3, _hd - 3)
		if not _free(x, z, 2.2): continue
		_busy.append(Vector3(x, z, 1.8))
		var p := _w(x, z)
		var r := R.randf()
		if r < 0.4:
			L["goodsA" if r < 0.2 else "goodsB"].add(p.x, _y, p.y, _ry + rr(-0.3, 0.3))
			if D.P.randf() < 0.7:
				D.person(L, "womanSit" if D.P.randf() < 0.6 else "manSit", _w(x, z - 1.15), _y, _ry, false, People.TRADER)
				if col_on: Walkers.add_shop(p, _ry, 1.3)
		elif r < 0.6:
			L["sacks"].add(p.x, _y, p.y, _ry + rr(-0.3, 0.3))
			if col_on: Collision.add_box(p.x, p.y, 1.1, 0.6, _ry)
		elif r < 0.8:
			L["rakuba"].add(p.x, _y, p.y, _ry)
		else:
			L["kiosk"].add(p.x, _y - 0.05, p.y, _ry + float(R.randi() % 4) * PI * 0.5, 1, 1, Color(str(["8fb2c4", "d8d4c8", "a8604a"][R.randi() % 3])))
			if col_on: Collision.add_box(p.x, p.y, 1.1, 1.05, _ry, 2.3)

## سوق المواشي: سور عيدان واطي بفتحة واسعة جهة الباب، زريبتين جوه، أحواض موية ورواكيب
func _livestock(L: Dictionary, col_on: bool) -> void:
	for s: Array in [[Vector2(-_hw, _hd), Vector2(-7, _hd)], [Vector2(7, _hd), Vector2(_hw, _hd)], [Vector2(_hw, _hd), Vector2(_hw, -_hd)], [Vector2(_hw, -_hd), Vector2(-_hw, -_hd)], [Vector2(-_hw, -_hd), Vector2(-_hw, _hd)]]:
		var a := _w((s[0] as Vector2).x, (s[0] as Vector2).y)
		var b := _w((s[1] as Vector2).x, (s[1] as Vector2).y)
		var ry := atan2(-(b.y - a.y), b.x - a.x)
		var n := maxi(1, roundi(a.distance_to(b) / 4.2))
		for i in n:
			var p := a.lerp(b, (i + 0.5) / n)
			var len := a.distance_to(b) / n
			L["fence"].add(p.x, W.get_height(p.x, p.y) - 0.1, p.y, ry + rr(-0.03, 0.03), len / 3.96, rr(1.0, 1.25), Color("857258") * rr(0.9, 1.08), 0, 0, 1.0)
			if col_on: Collision.add_box(p.x, p.y, len * 0.5, 0.16, ry)
	_busy.append(Vector3(0, _hd - 6.0, 8.0))
	for q: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.45, 0.35)]:
		var cx := q.x * _hw
		var cz := q.y * _hd
		var r := minf(_hw, _hd) * 0.3
		if not _free(cx, cz, r): continue
		_busy.append(Vector3(cx, cz, r + 1.0))
		var n := int(TAU * r / 0.7)
		var open := atan2(-cz, -cx)
		for i in n:
			var an := TAU * i / n
			if absf(angle_difference(an, open)) < 2.0 / r: continue
			var p := _w(cx + cos(an) * r, cz + sin(an) * r)
			L["stick"].add(p.x, _y - 0.1, p.y, rr(0, 6), 1, rr(0.8, 1.05), Color.WHITE * rr(0.85, 1.05), rr(-0.1, 0.1), rr(-0.1, 0.1))
			if col_on: Collision.add_circle(p.x, p.y, 0.14)
		var tp := _w(cx, cz)
		L["trough"].add(tp.x, _y, tp.y, _ry + rr(0, 3))
		if col_on: Collision.add_circle(tp.x, tp.y, 0.9)
	for i in 4:
		var p := _spot(rr(-_hw, _hw) * 0.7, rr(-_hd, _hd) * 0.7, 2.6)
		if p.x > 1e8: continue
		_busy.append(Vector3(p.x, p.y, 2.6))
		var g := _w(p.x, p.y)
		L["rakuba"].add(g.x, _y, g.y, _ry)

## لواري واقفة في طرف الميدان، قصاد الباب (زي صورة ميدان الحرية): شكل بس، رسمة واحدة لكل نوع
func _lorries(f: Dictionary, col_on: bool, node: Node3D) -> void:
	var D: DistrictBuilder = B.district
	D._frame(_o.x, _o.y, _ry)
	var n := int(f["lorries"])
	var list: Array = []
	for i in n:
		var x := lerpf(-_hw + 9.0, _hw - 9.0, (i + 0.5) / n) + rr(-0.8, 0.8)
		if absf(x) < 5.0: continue                          # درب في النص
		var z := -_hd + 6.5 + rr(-0.6, 0.6)
		list.append(["lorry" if i % 3 != 1 else "daffar", x, z, rr(-0.06, 0.06)])
		_busy.append(Vector3(x, z, 4.2))
	StationYard._park(D, list, node, col_on)

func _trees(L: Dictionary, kind: String, col_on: bool) -> void:
	var area := _hw * _hd * 4.0
	var per: float = {"health": 400.0, "school": 420.0, "mosque": 300.0, "public": 330.0, "hq": 420.0, "police": 480.0, "prison": 1500.0, "base": 1100.0, "square": 1300.0, "fuel": 400.0, "store": 1e9}.get(kind, 900.0)
	var want := clampi(int(area / per), 2, 70)
	if kind == "store": want = 1                        # الحوش فاضي للعربات
	for t in want * 8:
		if want <= 0: break
		# أغلبها جنب السور
		var x := rr(-_hw + 2.5, _hw - 2.5)
		var z := rr(-_hd + 2.5, _hd - 2.5)
		if R.randf() < 0.65 or kind == "square":            # الميدان مفتوح: شجرو في الأطراف بس
			if R.randf() < _hd / (_hw + _hd): x = signf(x) * (_hw - rr(2.5, 4.5))
			else: z = signf(z) * (_hd - rr(2.5, 4.5))
		if not _free(x, z, 2.2): continue
		want -= 1
		_busy.append(Vector3(x, z, 3.5))
		var p := _w(x, z)
		L["mango" if R.randf() < 0.35 else "neem"].add(p.x, _y - 0.1, p.y, R.randf() * TAU, rr(0.95, 1.4))
		if col_on: Collision.add_circle(p.x, p.y, 0.5)
