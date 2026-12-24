class_name StadiumBuilder
extends RefCounted
## الملاعب (world.json: sectors.sports_fields) — إستاد أبوجبيهة: سور، بوابتين، ميدان تراب بخطوط جير، مرميين، مقصورة، مصاطب ونيم.
## المكان مؤكد من صاحب اللعبة. الترتيب الداخلي تصميم للعبة (القمر الصناعي بيوري السور والميدان بس).
## بيتبني مع البلاطة اللي فيها المركز (زي السوق)، وكله MultiMesh.
## المحلي: x عرض السور، z طوله (المرميين في الطرفين)، البوابة الكبيرة في −z (جهة السوق) والصغيرة في +x.

const WALL_H := 2.3
const GATE_W := 5.6           # الجمل بيدخل
const GATE_X := 34.0          # البوابة الكبيرة بعيدة من المرمى
const GATE_Z := -52.0         # البوابة الشرقية
const KEYS := ["wall", "gate", "bench", "neem", "zir"]

static var _goal: ArrayMesh
static var _stand: ArrayMesh

var B   # WorldBuilder
var W   # WorldData
var _o := Vector2.ZERO
var _ry := 0.0

func _init(builder) -> void:
	B = builder
	W = WorldData

func _w(lx: float, lz: float) -> Vector2:
	return _o + Vector2(lx * cos(_ry) + lz * sin(_ry), -lx * sin(_ry) + lz * cos(_ry))

## مرمى مواسير 7.32 × 2.44 (الخط عند z = 0، والشبكة لورا في −z)
static func goal() -> ArrayMesh:
	if _goal: return _goal
	var k := MeshKit.new(31)
	var white := Color("e8e4d8")
	for x in [-3.66, 3.66]:
		k.cyl(0.07, 0.07, 2.5, 6, white, MeshKit.T(Vector3(x, 1.25, 0)))
		k.cyl(0.04, 0.04, 2.9, 4, Color("8a8a84"), MeshKit.T(Vector3(x, 1.22, -0.75), Vector3(0.55, 0, 0)))
	k.cyl(0.07, 0.07, 7.46, 6, white, MeshKit.T(Vector3(0, 2.5, 0), Vector3(0, 0, PI / 2)))
	k.cyl(0.04, 0.04, 7.4, 4, Color("8a8a84"), MeshKit.T(Vector3(0, 0.06, -1.5), Vector3(0, 0, PI / 2)))
	_goal = k.commit()
	return _goal

## المقصورة: 4 درجات وسقف زنك، وشّها +z، العرض 22 م
static func stand() -> ArrayMesh:
	if _stand: return _stand
	var k := MeshKit.new(32)
	for i in 4:
		var h := 0.45 * (i + 1)
		k.box(Vector3(22, h, 1.0), Color("c9bfa8") if i % 2 == 0 else Color("b8ad95"), MeshKit.T(Vector3(0, h * 0.5, 1.5 - i)), 0.03)
	k.box(Vector3(22, 4.2, 0.25), Color("d8ccb2"), MeshKit.T(Vector3(0, 2.1, -2.12)), 0.03)
	k.box(Vector3(22.05, 0.5, 0.27), Color("3f7f5a"), MeshKit.T(Vector3(0, 3.6, -2.12)))
	for x in [-10.6, -3.5, 3.5, 10.6]: k.cyl(0.08, 0.08, 4.4, 5, Color("5a5f60"), MeshKit.T(Vector3(x, 2.2, 2.1)))
	k.box(Vector3(23, 0.1, 5.4), Color("9ea3a6"), MeshKit.T(Vector3(0, 4.35, 0.1), Vector3(-0.06, 0, 0)), 0.04)
	_stand = k.commit()
	return _stand

func build_tile(k: Vector2i, node: Node3D, col_on: bool) -> void:
	for f in W.sports_fields:
		if W.tile_key(float(f["x"]), float(f["z"])) == k: _build(f, node, col_on)

func _build(f: Dictionary, node: Node3D, col_on: bool) -> void:
	_o = Vector2(float(f["x"]), float(f["z"]))
	_ry = f["ry"]
	var hw: float = float(f["w"]) * 0.5
	var hd: float = float(f["d"]) * 0.5
	var y: float = W.get_height(_o.x, _o.y)            # الأرض جوه السور مستوية (WorldData.height_core)
	var far: float = Quality.far_trees()
	var L := {}
	for key in KEYS:
		var src: Scatter = B.S[key]
		var small: bool = key == "bench" or key == "zir"
		L[key] = Scatter.new(src.mesh, 75.0 if small else WorldData.TILE, minf(src.max_dist, Quality.small_props()) if small else src.max_dist, key == "wall" or key == "neem", src.mat)
	L["line"] = Scatter.new(B.S["wall"].mesh, WorldData.TILE, 130.0, false)
	L["goal"] = Scatter.new(goal(), WorldData.TILE, 260.0, false)
	L["stand"] = Scatter.new(stand(), WorldData.TILE, far + 40.0, true)

	# السور (قطع 10 م عشان التصادم يكون خفيف)، ملبّس جير وفيه حزام أخضر
	var g := GATE_W * 0.5
	_wall(L, Vector2(-hw, -hd), Vector2(GATE_X - g, -hd), y, col_on)
	_wall(L, Vector2(GATE_X + g, -hd), Vector2(hw, -hd), y, col_on)
	_wall(L, Vector2(hw, -hd), Vector2(hw, GATE_Z - g), y, col_on)
	_wall(L, Vector2(hw, GATE_Z + g), Vector2(hw, hd), y, col_on)
	_wall(L, Vector2(hw, hd), Vector2(-hw, hd), y, col_on)
	_wall(L, Vector2(-hw, hd), Vector2(-hw, -hd), y, col_on)
	_gate(L, Vector2(GATE_X, -hd), 0.0, y, col_on)
	_gate(L, Vector2(hw, GATE_Z), PI * 0.5, y, col_on)

	# الميدان: خطوط جير على التراب
	var p: Dictionary = f["pitch"]
	var pw: float = float(p["w"]) * 0.5
	var pd: float = float(p["d"]) * 0.5
	_rect(L, y, -pw, -pd, pw, pd)
	_line(L, y, Vector2(-pw, 0), Vector2(pw, 0))
	for sg in [-1.0, 1.0]:
		_rect(L, y, -20.15, sg * pd, 20.15, sg * (pd - 16.5))
		_rect(L, y, -9.16, sg * pd, 9.16, sg * (pd - 5.5))
		_line(L, y, Vector2(-0.15, sg * (pd - 11.0)), Vector2(0.15, sg * (pd - 11.0)), 0.3)
		var gp := _w(0, sg * pd)
		L["goal"].add(gp.x, y, gp.y, _ry + (PI if sg > 0.0 else 0.0))
		if col_on:
			for x in [-3.66, 3.66]:
				var c := _w(x, sg * pd)
				Collision.add_circle(c.x, c.y, 0.12)
	for i in 24:
		var a0 := TAU * i / 24.0
		var a1 := TAU * (i + 1) / 24.0
		_line(L, y, Vector2(cos(a0), sin(a0)) * 9.15, Vector2(cos(a1), sin(a1)) * 9.15)

	# المقصورة في الجهة الغربية، وشّها للميدان
	var sp := _w(-hw + 4.0, 0)
	L["stand"].add(sp.x, y, sp.y, _ry + PI * 0.5)
	if col_on: Collision.add_box(sp.x, sp.y, 11.0, 2.2, _ry + PI * 0.5, 3.0)
	# مصاطب قصاد المقصورة وجنبها
	for i in 9: _prop(L, "bench", hw - 6.0, -32.0 + i * 8.0, PI * 0.5, y)
	for z in [-26.0, -18.0, 18.0, 26.0]: _prop(L, "bench", -hw + 6.0, z, PI * 0.5, y)
	# نيم في الضل: أركان السور وخلف المصاطب (برّه الميدان والبوابات)
	var R := RandomNumberGenerator.new()
	R.seed = 1970
	for q in [Vector2(-hw + 5, -hd + 6), Vector2(-hw + 5, hd - 6), Vector2(hw - 5, hd - 6), Vector2(-hw + 5, -44), Vector2(-hw + 5, 44),
			Vector2(hw - 3.4, -20), Vector2(hw - 3.4, 4), Vector2(hw - 3.4, 28), Vector2(hw - 3.4, 50)]:
		var np := _w(q.x, q.y)
		L["neem"].add(np.x, y - 0.1, np.y, R.randf() * TAU, R.randf_range(0.8, 1.05))
		if col_on: Collision.add_circle(np.x, np.y, 0.45)
	# سبيل جنب البوابة الكبيرة
	_prop(L, "zir", GATE_X + g + 2.5, -hd + 1.0, 0.0, y)
	if col_on:
		var zp := _w(GATE_X + g + 2.5, -hd + 1.0)
		Collision.add_circle(zp.x, zp.y, 0.45)
	for key in L: L[key].build(node)
	_name_board(node, str(f["name"]), y, -hd)

func _prop(L: Dictionary, key: String, lx: float, lz: float, ry: float, y: float) -> void:
	var p := _w(lx, lz)
	L[key].add(p.x, y, p.y, _ry + ry)

func _wall(L: Dictionary, a: Vector2, b: Vector2, y: float, col_on: bool) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / 10.0))
	for i in n:
		var p := _w(a.lerp(b, float(i) / n).x, a.lerp(b, float(i) / n).y)
		var q := _w(a.lerp(b, float(i + 1) / n).x, a.lerp(b, float(i + 1) / n).y)
		var m := (p + q) * 0.5
		var len := p.distance_to(q)
		var ry := atan2(-(q.y - p.y), q.x - p.x)
		L["wall"].add(m.x, y - 0.4, m.y, ry, len + 0.05, WALL_H + 0.4, Color("d9ccb0"), 0, 0, 0.32)
		L["wall"].add(m.x, y + WALL_H - 0.45, m.y, ry, len + 0.05, 0.3, Color("3f7f5a"), 0, 0, 0.36)
		if col_on: Collision.add_box(m.x, m.y, len * 0.5, 0.18, ry, WALL_H)

## عمودين وضلفتين مفتوحات لجوه. ry = دوران فتحة البوابة (0 = في سور −z)
func _gate(L: Dictionary, at: Vector2, ry: float, y: float, col_on: bool) -> void:
	var dir := Vector2(cos(ry), sin(ry))              # على طول السور
	for sg in [-1.0, 1.0]:
		var l: Vector2 = at + dir * sg * (GATE_W * 0.5 + 0.3)
		var p := _w(l.x, l.y)
		L["wall"].add(p.x, y - 0.4, p.y, _ry, 0.7, 3.6, Color("3f7f5a"), 0, 0, 0.7)
		if col_on: Collision.add_box(p.x, p.y, 0.35, 0.35, _ry)
		var h: Vector2 = at + dir * sg * (GATE_W * 0.5 - 0.05)
		var hp := _w(h.x, h.y)
		# الضلفة طولها 2.5 على +x المحلي: بنلفّها لجوه السور
		var inward := _ry - PI * 0.5 if ry == 0.0 else _ry + PI
		L["gate"].add(hp.x, y, hp.y, inward, 1.0, 1.0, Color("2f6fa8"), 0, 0, 1.0)

func _line(L: Dictionary, y: float, a: Vector2, b: Vector2, width := 0.14) -> void:
	var p := _w(a.x, a.y)
	var q := _w(b.x, b.y)
	var m := (p + q) * 0.5
	L["line"].add(m.x, y - 0.02, m.y, atan2(-(q.y - p.y), q.x - p.x), p.distance_to(q) + width, 0.06, Color("f1ead8"), 0, 0, width)

func _rect(L: Dictionary, y: float, x0: float, z0: float, x1: float, z1: float) -> void:
	_line(L, y, Vector2(x0, z0), Vector2(x1, z0))
	_line(L, y, Vector2(x1, z0), Vector2(x1, z1))
	_line(L, y, Vector2(x1, z1), Vector2(x0, z1))
	_line(L, y, Vector2(x0, z1), Vector2(x0, z0))

## اسم الإستاد فوق البوابة الكبيرة (مكتوب لبرّه)
func _name_board(node: Node3D, text: String, y: float, lz: float) -> void:
	var p := _w(GATE_X, lz)
	var k := MeshKit.new(33)
	k.box(Vector3(GATE_W + 1.3, 1.0, 0.2), Color("2f6a46"), MeshKit.T(Vector3(0, 3.7, 0)))
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit()
	mi.material_override = Looks.surface()
	mi.position = Vector3(p.x, y, p.y)
	mi.rotation.y = _ry + PI
	mi.visibility_range_end = 260.0
	node.add_child(mi)
	var lb := Label3D.new()
	lb.text = text
	lb.font = WorldBuilder.ui_font()
	lb.font_size = 96
	lb.pixel_size = 0.0068
	lb.outline_size = 0; lb.shaded = true
	lb.position = Vector3(0, 3.7, 0.12)
	lb.double_sided = false
	lb.visibility_range_end = 160.0
	mi.add_child(lb)
