class_name FacilityLife
extends RefCounted
## الحياة والتفاصيل جوه المرافق: المدرسة (الطابور والحصة والفسحة)، والمستشفى (الأسرّة والسسترات)، والمحلية، والشرطة والسجن والقاعدة.
## FacilityBuilder بيناديه بعد المباني وقبل الشجر. الحاجات الصغيرة كلها مجسم واحد لكل مرفق، والناس في نفس MultiMesh البلاطة.
## التوزيع جوه السور تقدير مننا (layout_verified = false). المحلية والشرطة والسجن والقاعدة أماكن من خيال اللعبة (fictional).

const WHITE_TOBE := "f4f1ea"          # المعلمات والسسترات بيلبسو التوب الأبيض في الشغل
const POLICE := "7f9ec4"
const ARMY := "8c8658"
const INMATE_C := "c98a4a"
const WOOD_C := "7a5636"
const IRON := "5f6b70"

var F: FacilityBuilder
var D: DistrictBuilder
var L: Dictionary
var k: MeshKit
var kind := ""
var _col := false
static var marks := {}                # "المرفق.الحتة" → مكانها المحلي (للاختبار والصور)
var _id := ""
var _boards: Array = []               # [النص، محلي x، ارتفاع، z، دوران، عرض]

func rr(a: float, b: float) -> float: return F.R.randf_range(a, b)

func build(fb: FacilityBuilder, f: Dictionary, scat: Dictionary, col_on: bool, node: Node3D) -> void:
	kind = f["kind"]
	if not kind in ["school", "health", "hq", "police", "prison", "base", "public", "fuel", "square"]: return
	F = fb; D = F.B.district; L = scat; _col = col_on
	k = MeshKit.new(97); _id = str(f["id"])
	_boards = []
	var was: int = D.P.state
	D.P.seed = hash("life" + str(f["id"]))
	var own := {"quran_school": _khalwa, "club": _club, "guest_house": _guests, "uni_hostel": _hostel}
	if own.has(_id): (own[_id] as Callable).call()
	else: match kind:
		"school": _school()
		"health": _hospital(["العيادة", "الصيدلية", "المعمل"] if str(f.get("source", "")) == "map_seen" else WARDS)
		"fuel": _fuel()
		"square": _square()
		"public": _office(4)
		"hq": _locality()
		"police": _police()
		"prison": _prison()
		"base": _base()
	D.P.state = was
	var root := Node3D.new()
	root.position = Vector3(F._o.x, F._y, F._o.y); root.rotation.y = F._ry
	node.add_child(root)
	if not k.verts.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = k.commit()
		mi.material_override = Looks.surface(Color.WHITE, 0.35, 0.3, 0.0)
		mi.visibility_range_end = maxf(F._hw, F._hd) + Quality.small_props() * 1.6
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Quality.tier <= Quality.LOW else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)
	for n in _extra: node.add_child(n)
	_extra.clear()
	for b: Array in _boards:
		var lb := Label3D.new()
		lb.text = b[0]; lb.font = WorldBuilder.ui_font(); lb.font_size = 56
		lb.pixel_size = minf(0.0062, float(b[5]) / (56.0 * 0.52 * str(b[0]).length()))
		lb.outline_size = 0; lb.shaded = true; lb.double_sided = false
		lb.position = Vector3(b[1], b[2], b[3]); lb.rotation.y = b[4]
		lb.visibility_range_end = 46.0
		root.add_child(lb)
	F = null; D = null; L = {}; k = null

# ------------------------------------------------------------------ أدوات
func _b(x: float, y: float, z: float, w: float, h: float, d: float, c: String, ry := 0.0) -> void:
	k.box(Vector3(w, h, d), Color(c), MeshKit.T(Vector3(x, y + h * 0.5, z), Vector3(0, ry, 0)))
## صندوق جوه حاجة عندها مكان ودوران
func _p(o: Vector3, ry: float, l: Vector3, s: Vector3, c: String, rot := Vector3.ZERO) -> void:
	k.box(s, Color(c), Transform3D(Basis(Vector3.UP, ry), o) * MeshKit.T(l, rot))
func _cyl(x: float, y: float, z: float, r: float, h: float, c: String, seg := 6, rt := -1.0) -> void:
	k.cyl(r if rt < 0.0 else rt, r, h, seg, Color(c), MeshKit.T(Vector3(x, y + h * 0.5, z)))
func _solid(x: float, z: float, hx: float, hz: float, ry := 0.0, top := 1e9) -> void:
	if not _col: return
	var g := F._w(x, z)
	Collision.add_box(g.x, g.y, hx, hz, F._ry + ry, top)
func _who(key: String, x: float, z: float, ry: float, g: int, cloth := "", lift := 0.0, size := 1.0, solid := false) -> void:
	D.person(L, key, F._w(x, z), F._y + lift, F._ry + ry, solid and _col, g, cloth, size)
func _busy(x: float, z: float, r: float) -> void: F._busy.append(Vector3(x, z, r))
func _rnd() -> float: return D.P.randf()

func _chair(x: float, z: float, ry: float, c := "3f7fb0", y := 0.0) -> void:
	var o := Vector3(x, y, z)
	_p(o, ry, Vector3(0, 0.44, 0.02), Vector3(0.42, 0.05, 0.42), c); _p(o, ry, Vector3(0, 0.7, -0.2), Vector3(0.42, 0.5, 0.05), c)
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: _p(o, ry, Vector3(s.x * 0.18, 0.22, s.y * 0.18), Vector3(0.04, 0.44, 0.04), c)
func _desk(x: float, z: float, ry: float, y := 0.0) -> void:
	var o := Vector3(x, y, z)
	_p(o, ry, Vector3(0, 0.74, 0), Vector3(1.3, 0.05, 0.65), "8a6242"); _p(o, ry, Vector3(0, 0.45, 0.28), Vector3(1.2, 0.5, 0.03), WOOD_C)
	for s: float in [-0.6, 0.6]: _p(o, ry, Vector3(s, 0.36, 0), Vector3(0.05, 0.72, 0.6), WOOD_C)
	_p(o, ry, Vector3(-0.3, 0.79, 0.05), Vector3(0.3, 0.05, 0.22), "f0ece0"); _p(o, ry, Vector3(0.3, 0.8, 0.0), Vector3(0.24, 0.08, 0.3), "9a3f34")
func _bench(x: float, z: float, ry: float, w := 1.9, y := 0.0, c := WOOD_C) -> void:
	var o := Vector3(x, y, z)
	_p(o, ry, Vector3(0, 0.44, 0), Vector3(w, 0.05, 0.34), c)
	for s: float in [-0.42, 0.42]: _p(o, ry, Vector3(s * w, 0.21, 0), Vector3(0.05, 0.42, 0.3), IRON)
func _mat(x: float, z: float, ry: float, w: float, d: float, c: String) -> void: _b(x, 0.005, z, w, 0.03, d, c, ry)
func _board(text: String, x: float, y: float, z: float, ry: float, w: float, back := "2f6f8a") -> void:
	var o := Vector3(x, y, z)
	_p(o, ry, Vector3.ZERO, Vector3(w, 0.46, 0.05), back)
	var n := Vector3(sin(ry), 0, cos(ry)) * 0.04
	_boards.append([text, x + n.x, y, z + n.z, ry, w * 0.92])
func _notice(x: float, z: float, ry: float) -> void:
	var o := Vector3(x, 0, z)
	for s: float in [-0.75, 0.75]: _p(o, ry, Vector3(s, 0.95, 0), Vector3(0.07, 1.9, 0.07), IRON)
	_p(o, ry, Vector3(0, 1.45, 0), Vector3(1.6, 0.95, 0.05), "4f6f58")
	for i in 5: _p(o, ry, Vector3(-0.55 + (i % 3) * 0.5, 1.62 - (i / 3) * 0.42, 0.035), Vector3(0.3, 0.34, 0.01), ["f4f0e4", "f0e4a8", "e8e8f0"][i % 3])
	_solid(x, z, 0.85, 0.12, ry); _busy(x, z, 1.4)
func _booth(x: float, z: float, c: String) -> void:
	_b(x, 0, z, 1.5, 1.05, 1.5, c)
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: _b(x + s.x * 0.7, 1.05, z + s.y * 0.7, 0.09, 1.15, 0.09, IRON)
	_b(x, 2.2, z, 2.1, 0.08, 2.1, "9fa09b")
	_solid(x, z, 0.75, 0.75, 0.0, 2.2); _busy(x, z, 1.6)
## حاجز الباب مرفوع: العربية والجمل بيخشّوا
func _barrier(x: float, z: float) -> void:
	_b(x, 0, z, 0.28, 1.05, 0.28, "d8d4c8")
	for i in 7: k.box(Vector3(0.1, 0.62, 0.1), Color("c03a2c" if i % 2 else "f0ece0"), MeshKit.T(Vector3(x - 0.22 - i * 0.2, 1.2 + i * 0.58, z), Vector3(0, 0, 0.33)))
	_solid(x, z, 0.16, 0.16); _busy(x, z, 1.0)
func _drum(x: float, z: float, c := "3f6f8f") -> void: _cyl(x, 0, z, 0.29, 0.88, c, 9); _solid(x, z, 0.28, 0.28, 0.0, 0.9)
func _zirs(x: float, z: float, ry: float) -> void:
	var g := F._w(x, z)
	L["zir"].add(g.x, F._y, g.y, F._ry + ry)
	if _col: Collision.add_circle(g.x, g.y, 0.5)
	_busy(x, z, 1.1)
func _shade(x: float, z: float) -> void:
	var g := F._w(x, z)
	L["rakuba"].add(g.x, F._y, g.y, F._ry); _busy(x, z, 2.4)
func _car(x: float, z: float, ry: float, what: String, paint: String) -> void:
	var g := F._w(x, z)
	for lod in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://assets/vehicles/traffic/city_%s_%s.res" % [what, ["near", "far"][lod]])
		mi.material_override = TrafficCar._body_mat(what)
		mi.set_instance_shader_parameter("paint", Color(paint))
		mi.position = Vector3(g.x, F._y, g.y); mi.rotation.y = F._ry + ry
		mi.visibility_range_begin = 34.0 if lod == 1 else 0.0
		mi.visibility_range_end = 34.0 if lod == 0 else 150.0
		_extra.append(mi)
	if _col: Collision.add_box(g.x, g.y, 1.0, 2.5, F._ry + ry, 1.7)
	_busy(x, z, 3.0)
var _extra: Array[Node3D] = []

## البرندة القدّام البلوك رقم i: [نص الواجهة محلي، الاتجاه، العرض، عمق البرندة]
func _front(i: int) -> Array:
	var b: Array = F._blocks[i]
	var w: float = b[2]; var d: float = b[3]; var a: float = b[4]
	if w < d: a += PI * 0.5; var sw := w; w = d; d = sw
	if Vector2(sin(a), cos(a)).dot(Vector2(-float(b[0]), -float(b[1]))) < 0.0: a += PI
	return [Vector2(b[0], b[1]), a, w, d]
## نقطة قدام البلوك: u على طول الواجهة، v من حافة البرندة لبرّه (سالب = جوه البرندة)
func _on(i: int, u: float, v: float) -> Vector2:
	var q := _front(i)
	var a: float = q[1]
	return (q[0] as Vector2) + Vector2(cos(a), -sin(a)) * u + Vector2(sin(a), cos(a)) * (float(q[3]) * 0.5 + v)
func _face(i: int) -> float: return _front(i)[1]
func _wide(i: int) -> float: return _front(i)[2]
func _big(i: int) -> bool: var q := _front(i); return float(q[3]) >= 7.0 and float(q[2]) >= 12.0
func _label(i: int, text: String, back := "2f6f8a") -> void:
	var p := _on(i, 0.0, -2.2 if _big(i) else 0.06)
	_board(text, p.x, 2.62, p.y, _face(i), clampf(text.length() * 0.24, 1.4, 3.4), back)

## مكان واسع فاضي أقرب شي للنقطة، بعيد من الحيطان
func _open(x: float, z: float, r: float) -> Vector2:
	var p := F._spot(x, z, r)
	return p if p.x < 1e8 and absf(p.x) < F._hw - r * 0.8 and absf(p.y) < F._hd - r * 0.8 else Vector2(1e9, 0)

# ------------------------------------------------------------------ المدرسة
func _school() -> void:
	var boys := Walkers.UNIFORM_B
	var girls := Walkers.UNIFORM_G
	# الطابور قدام العلم: 4 صفوف، والناظر قدامهم
	var p := _open(0, F._hd * 0.35, 6.0)
	if p.x > 1e8: p = _open(0, 0, 4.6)
	if p.x < 1e8:
		_busy(p.x, p.y, 5.5); marks[_id + ".line"] = p
		for r in 4:
			for c in 7:
				var g := c >= 4
				_who("girlStand" if g else "boyStand", p.x - 4.2 + c * 1.25 + (0.7 if g else 0.0), p.y + 2.4 - r * 1.35, PI, People.LINE, girls if g else boys, 0.0, 0.92 + (3 - r) * 0.05)
		_who("shirtStand", p.x - 0.6, p.y - 4.6, 0.0, People.LINE, "f4f4f0"); _who("womanStand", p.x + 1.0, p.y - 4.8, 0.0, People.LINE, WHITE_TOBE)
	# الجرس: حتة حديد مربوطة في عمود
	var q := _open(p.x + 7.0 if p.x < 1e8 else 0.0, p.y - 5.0 if p.x < 1e8 else 0.0, 1.2)
	if q.x < 1e8:
		for s: float in [-0.5, 0.5]: _b(q.x + s, 0, q.y, 0.08, 2.1, 0.08, IRON)
		_b(q.x, 2.1, q.y, 1.2, 0.08, 0.08, IRON); _b(q.x, 1.62, q.y, 0.02, 0.48, 0.02, "2a2a2a"); _cyl(q.x, 1.18, q.y, 0.17, 0.45, "8f8a80", 9)
		_solid(q.x, q.y, 0.6, 0.1); _busy(q.x, q.y, 1.0)
	# حصة في الضل: سبورة، وتلاميذ على البروش، والمعلمة واقفة
	for n in (2 if F._hw * F._hd > 2500.0 else 1):
		var c := _open(rr(-0.6, 0.6) * F._hw, rr(-0.6, 0.5) * F._hd, 4.0)
		if c.x > 1e8: continue
		_busy(c.x, c.y, 3.9); marks[_id + ".class"] = c
		for s: float in [-0.95, 0.95]: _b(c.x + s, 0, c.y - 3.1, 0.07, 1.95, 0.07, WOOD_C)
		_b(c.x, 0.85, c.y - 3.1, 2.0, 1.05, 0.06, "23302a"); _b(c.x, 0.8, c.y - 3.06, 2.1, 0.05, 0.12, WOOD_C)
		for i in 4: _b(c.x - 0.45 + rr(-0.2, 0.2), 1.68 - i * 0.2, c.y - 3.06, rr(0.7, 1.2), 0.025, 0.01, "e8e8e0")
		_solid(c.x, c.y - 3.1, 1.05, 0.12)
		for r in 3:
			_mat(c.x, c.y - 0.7 + r * 1.35, 0.0, 5.0, 1.05, ["b85a44", "c4a868", "4f7f8a"][r])
			for i in 5:
				if _rnd() < 0.86: _who("girlSit" if n == 1 or i > 2 else "boySit", c.x - 2.0 + i * 1.0, c.y - 0.7 + r * 1.35, PI, People.CLASS, girls if n == 1 or i > 2 else boys, 0.03, rr(0.92, 1.05))
		_who("womanStand" if n == 0 else "shirtStand", c.x + 1.5, c.y - 2.5, 0.25, People.CLASS, WHITE_TOBE)
	# الفسحة: شلل واقفين وقاعدين يفطرو
	for n in clampi(int(F._hw * F._hd / 260.0), 5, 15):
		var c := _open(rr(-0.6, 0.6) * F._hw, rr(-0.55, 0.65) * F._hd, 1.9)
		if c.x > 1e8: continue
		_busy(c.x, c.y, 1.7); marks[_id + ".break"] = c
		var g := n % 2 == 1
		var sit := _rnd() < 0.4
		var m := 3 + int(_rnd() * 2.9)
		for i in m:
			var a := TAU * i / m + rr(-0.3, 0.3)
			_who(("girl" if g else "boy") + ("Sit" if sit else "Stand"), c.x + sin(a) * 1.0, c.y + cos(a) * 1.0, a + PI, People.BREAK if sit else People.BREAK_PLAY, girls if g else boys, 0.0, rr(0.86, 1.08))
		if sit: _cyl(c.x, 0.0, c.y, 0.26, 0.05, "b8c0c4", 10); _cyl(c.x, 0.05, c.y, 0.2, 0.05, "9a5a34", 8)
	# ست الفطور: صينية وتربيزة جنب الباب
	var t := _open(8.0, F._hd - 5.0, 1.5)
	if t.x < 1e8:
		_busy(t.x, t.y, 1.5)
		_b(t.x, 0.62, t.y, 1.5, 0.05, 0.7, "3f7fb0")
		for s: float in [-0.65, 0.65]: _b(t.x + s, 0, t.y, 0.05, 0.62, 0.6, WOOD_C)
		_cyl(t.x - 0.4, 0.67, t.y, 0.24, 0.2, "b8c0c4", 10); _cyl(t.x + 0.3, 0.67, t.y, 0.22, 0.08, "c98a4a", 10)
		_who("womanSit", t.x, t.y - 0.9, 0.0, People.TEACHER, "", 0.1); _solid(t.x, t.y, 0.75, 0.35, 0.0, 0.8)
	# المعلمين في البرندة: كراسي وتربيزة
	if not F._blocks.is_empty():
		var o := _on(0, rr(-0.2, 0.2) * _wide(0), 1.4)
		if F._free(o.x, o.y, 0.4) or true:
			var a := _face(0)
			_who("womanStand", o.x - 0.7, o.y, a + 0.8, People.TEACHER, WHITE_TOBE); _who("womanStand", o.x + 0.4, o.y + 0.2, a - 0.9, People.TEACHER, WHITE_TOBE)
			_who("shirtStand", o.x + 1.6, o.y - 0.1, a, People.TEACHER, "dfe6ea")
			_busy(o.x, o.y, 2.0)
	for i in mini(F._blocks.size(), 5):
		if _big(i): _label(i, ["الإدارة", "الصف الأول", "الصف التاني", "الصف التالت", "المعمل"][i], "4f6f58")
	# الميدان: قونين بعيدين من بعض لو في مساحة
	var m1 := _open(-F._hw * 0.45, -F._hd * 0.45, 2.6)
	for g: Vector2 in ([m1] if m1.x < 1e8 else []):
		for s: float in [-1.8, 1.8]: _cyl(g.x + s, 0, g.y, 0.05, 2.0, "e8e4d8", 6)
		k.box(Vector3(3.7, 0.09, 0.09), Color("e8e4d8"), MeshKit.T(Vector3(g.x, 2.0, g.y)))
		k.sphere(0.12, 8, 6, Color("f0ece0"), MeshKit.T(Vector3(g.x + 0.8, 0.12, g.y + 2.0))); _busy(g.x, g.y, 2.4)
	var zz := _open(-F._hw * 0.3, F._hd - 4.0, 1.2)
	if zz.x < 1e8: _zirs(zz.x, zz.y, 0.0)

# ------------------------------------------------------------------ المستشفى
const WARDS := ["الطوارئ", "العيادة الخارجية", "الصيدلية", "المعمل", "عنبر الرجال", "عنبر النسا", "الأطفال", "الولادة", "الأشعة", "الإدارة"]
func _hospital(wards: Array) -> void:
	var n := 0
	for i in F._blocks.size():
		if not _big(i): continue
		var w := _wide(i)
		var a := _face(i)
		if n < wards.size(): _label(i, wards[n], "a03a30" if n == 0 and wards == WARDS else "2f7a5a")
		# أسرّة في البرندة، وفيها مرضى مغطّيين، ودرب معلّق
		if n > 3 or n == 0:
			for s: float in ([-0.32, 0.32] if w > 22.0 else [0.3]):
				var p := _on(i, w * s, -1.25)
				_sick_bed(p.x, p.y, a + PI * 0.5, _rnd() < 0.8, i)
				if _rnd() < 0.7:
					var v := _on(i, w * s + 0.2, 0.5)
					_who("womanSit" if _rnd() < 0.7 else "manSit", v.x, v.y, a + PI, People.VISITOR)
		for s: float in ([-0.12, 0.2] if w > 24.0 else [0.05]):
			var p := _on(i, w * s, 0.7)
			_who("womanStand" if _rnd() < 0.72 else "coatStand", p.x, p.y, a + rr(-1.4, 1.4), People.NURSE, WHITE_TOBE)
		if n < 5:
			var c := _on(i, w * -0.05, 0.75)
			_bench(c.x, c.y, a, 2.2, 0.0, "3f7f6a")
			if _rnd() < 0.8: _who("womanSit", c.x, c.y, a, People.VISITOR, "", 0.47)
		if n == 2:                                     # صف الصيدلية
			for j in 5:
				var c := _on(i, w * 0.22 + j * 0.85, 1.0)
				_who(["manStand", "womanStand", "womanStand", "shirtStand", "manStand"][j], c.x, c.y, a - PI * 0.5, People.VISITOR)
		if n == 0:
			var c := _on(i, w * 0.12, 1.5)
			_wheelchair(c.x, c.y, a); var e := _on(i, w * -0.2, 1.7); _stretcher(e.x, e.y, a + PI * 0.5)
		n += 1
	_guard_gate("5f7f68")
	for i in 3:
		var p := _open(rr(-0.6, 0.6) * F._hw, rr(-0.5, 0.7) * F._hd, 2.8)
		if p.x > 1e8: continue
		_shade(p.x, p.y); _mat(p.x, p.y, 0.0, 2.6, 1.8, "b85a44")
		for j in 4: _who("womanSit" if j < 3 else "manSit", p.x + sin(j * 1.57) * 0.8, p.y + cos(j * 1.57) * 0.6, j * 1.57 + PI, People.VISITOR, "", 0.03)
	var z := _open(10.0, F._hd * 0.5, 1.2)
	if z.x < 1e8: _zirs(z.x, z.y, 0.0)

func _sick_bed(x: float, z: float, ry: float, full: bool, s: int) -> void:
	var o := Vector3(x, 0.18, z)
	for e: float in [-0.92, 0.92]:
		_p(o, ry, Vector3(e, 0.45, 0), Vector3(0.05, 0.9 if e < 0.0 else 0.66, 0.86), "d8dcd8")
	_p(o, ry, Vector3(0, 0.42, 0), Vector3(1.85, 0.06, 0.82), "a8b0b0"); _p(o, ry, Vector3(0, 0.51, 0), Vector3(1.82, 0.12, 0.8), "f0eee8")
	_p(o, ry, Vector3(-0.72, 0.62, 0), Vector3(0.3, 0.1, 0.55), "ffffff")
	if full:
		var T := Transform3D(Basis(Vector3.UP, ry), o)
		k.sphere(0.105, 8, 5, Color("4a2a18"), T * MeshKit.T(Vector3(-0.66, 0.74, 0)))
		k.sphere(0.5, 8, 4, Color(["7fa8c0", "8fb08a", "c0a07f"][s % 3]), T * MeshKit.T(Vector3(0.1, 0.56, 0), Vector3.ZERO, Vector3(1.35, 0.34, 0.52)))
		_p(o, ry, Vector3(-0.8, 1.0, 0.55), Vector3(0.03, 2.0, 0.03), "c8ccd0"); _p(o, ry, Vector3(-0.74, 1.86, 0.55), Vector3(0.1, 0.2, 0.05), "e4f0f4")
	_solid(x, z, 0.95, 0.42, ry, 1.0)

func _wheelchair(x: float, z: float, ry: float) -> void:
	var o := Vector3(x, 0, z)
	_p(o, ry, Vector3(0, 0.5, 0), Vector3(0.44, 0.06, 0.44), "2f4f6f"); _p(o, ry, Vector3(0, 0.8, -0.22), Vector3(0.44, 0.56, 0.05), "2f4f6f")
	for s: float in [-0.27, 0.27]:
		k.cyl(0.3, 0.3, 0.035, 12, Color("2a2a2a"), Transform3D(Basis(Vector3.UP, ry), o) * MeshKit.T(Vector3(s, 0.3, -0.08), Vector3(0, 0, PI * 0.5)))
		k.cyl(0.24, 0.24, 0.045, 10, Color("b8bcc0"), Transform3D(Basis(Vector3.UP, ry), o) * MeshKit.T(Vector3(s, 0.3, -0.08), Vector3(0, 0, PI * 0.5)))
func _stretcher(x: float, z: float, ry: float) -> void:
	var o := Vector3(x, 0, z)
	_p(o, ry, Vector3(0, 0.78, 0), Vector3(1.9, 0.08, 0.6), "e8ece8"); _p(o, ry, Vector3(0, 0.7, 0), Vector3(1.95, 0.05, 0.64), IRON)
	for e: Vector2 in [Vector2(-0.8, -0.25), Vector2(0.8, -0.25), Vector2(-0.8, 0.25), Vector2(0.8, 0.25)]: _p(o, ry, Vector3(e.x, 0.35, e.y), Vector3(0.04, 0.7, 0.04), IRON)

## خفير الباب: كشك وكرسي، والباب فاضي
func _guard_gate(cloth: String, both := false) -> void:
	var gx: float = F._busy[0].x
	var z := F._hd - 2.0
	_who("capStand", gx - 3.3, z, 0.4, People.GUARD, cloth, 0.0, 1.0, true)
	if both: _who("capStand", gx + 3.4, z + 0.2, -0.3, People.GUARD, cloth, 0.0, 1.0, true)
	_chair(gx - 4.2, z - 0.6, 0.3)

# ------------------------------------------------------------------ المكاتب
## موظفين على مكاتب في البرندات، وناس مستنين
func _office(most: int, names: Array = []) -> void:
	var n := 0
	for i in F._blocks.size():
		if not _big(i) or n >= most: continue
		var w := _wide(i); var a := _face(i)
		if n < names.size(): _label(i, names[n], "5a4632")
		for s: float in ([-0.28, 0.28] if w > 20.0 else [0.25]):
			var p := _on(i, w * s, -1.5)
			_desk(p.x, p.y, a, 0.18)
			var c := _on(i, w * s, -1.98)
			_chair(c.x, c.y, a, "3a3f44", 0.18)
			_who("shirtSit" if _rnd() < 0.7 else "womanSit", c.x, c.y, a, People.STAFF, "" if _rnd() < 0.6 else "f4f4f0", 0.18 if true else 0.0)
			_solid(p.x, p.y, 0.7, 0.4, a, 1.0)
			for j in 2 + int(_rnd() * 2.0):
				var v := _on(i, w * s + (j - 1) * 0.75, 0.55 + j * 0.25)
				_who(["manStand", "womanStand", "shirtStand"][int(_rnd() * 2.99)], v.x, v.y, a + PI, People.VISITOR)
		var b := _on(i, 0.0, 0.5)
		_bench(b.x, b.y, a, 2.4)
		for s: float in [-0.7, 0.1, 0.8]:
			if _rnd() < 0.6: var q := _on(i, s, 0.5); _who("manSit" if _rnd() < 0.6 else "womanSit", q.x, q.y, a, People.VISITOR, "", 0.47)
		n += 1

# ------------------------------------------------------------------ أماكن الأحياء (tools/institutions.js)
## الخلوة: شيخ وحيران على البروش بألواحهم، من غير علم ولا طابور
func _khalwa() -> void:
	for n in 2:
		var c := _open(rr(-0.3, 0.3) * F._hw, (0.35 - n * 0.5) * F._hd, 2.6)
		if c.x > 1e8: continue
		_busy(c.x, c.y, 2.6); marks[_id + ".class"] = c
		_mat(c.x, c.y, 0.0, 4.2, 3.2, ["b85a44", "c4a868"][n])
		_who("manSit", c.x, c.y - 1.2, 0.0, People.CLASS, "f1ede4", 0.03)
		for i in 6:
			var a := lerpf(-1.25, 1.25, i / 5.0)
			var q := Vector2(c.x + sin(a) * 1.7, c.y - 1.0 + cos(a) * 1.9)
			_who("boySit", q.x, q.y, a + PI, People.CLASS, "ebe6da", 0.03, rr(0.9, 1.05))
			_p(Vector3(q.x, 0.42, q.y), a + PI, Vector3(0.1, 0, 0.32), Vector3(0.24, 0.36, 0.02), "c8a878", Vector3(-0.5, 0, 0))
	var z := _open(0.0, F._hd * 0.4, 1.2)
	if z.x < 1e8: _zirs(z.x, z.y, 0.0)

## قعدات في الضل: ترابيز وكراسي
func _tables(most: int, g: int) -> void:
	for n in most:
		var c := _open(rr(-0.55, 0.55) * F._hw, rr(-0.3, 0.65) * F._hd, 2.2)
		if c.x > 1e8: continue
		_shade(c.x, c.y); marks[_id + ".table"] = c
		_b(c.x, 0.68, c.y, 0.8, 0.05, 0.8, "8a6242"); _b(c.x, 0, c.y, 0.09, 0.68, 0.09, WOOD_C)
		for i in 4:
			var a := i * PI * 0.5
			_chair(c.x + sin(a) * 0.95, c.y + cos(a) * 0.95, a + PI, ["3f7fb0", "c23b2c"][n % 2])
			if _rnd() < 0.7: _who("shirtSit" if _rnd() < 0.55 else "manSit", c.x + sin(a) * 0.95, c.y + cos(a) * 0.95, a + PI, g, "", 0.0)
func _club() -> void:
	_tables(4, People.ELDER); _goal(-F._hw * 0.4, -F._hd * 0.2)
func _guests() -> void:
	_tables(2, People.VISITOR); _guard_gate("8a8f94")
	if not F._blocks.is_empty(): _label(0, "الاستقبال", "5a4632")
func _hostel() -> void:
	_tables(3, People.VISITOR); _guard_gate("8a8f94")
func _goal(x: float, z: float) -> void:
	var g := _open(x, z, 2.6)
	if g.x > 1e8: return
	_goal_at(g)
func _goal_at(g: Vector2) -> void:
	for s: float in [-1.8, 1.8]: _cyl(g.x + s, 0, g.y, 0.05, 2.0, "e8e4d8", 6)
	k.box(Vector3(3.7, 0.09, 0.09), Color("e8e4d8"), MeshKit.T(Vector3(g.x, 2.0, g.y)))
	_busy(g.x, g.y, 2.4)

## الميدان: ساحة فاضية، قونين، وأولاد بيلعبو العصر، وكبار قاعدين في الطرف
func _square() -> void:
	var far := minf(F._hd * 0.6, 26.0)
	_goal_at(Vector2(0, far)); _goal_at(Vector2(0, -far)); marks[_id + ".pitch"] = Vector2.ZERO
	_busy(0, 0, far * 0.7)
	k.sphere(0.12, 8, 6, Color("f0ece0"), MeshKit.T(Vector3(1.4, 0.12, 2.0)))
	for i in 9: _who("boyStand", rr(-0.7, 0.7) * far, rr(-0.75, 0.75) * far, rr(-PI, PI), People.KID_PLAY, "", 0.0, rr(0.9, 1.15))
	for s: float in [-1.0, 1.0]:
		var b := Vector2(s * (F._hw - 5.0), F._hd * 0.25)
		_bench(b.x, b.y, -s * PI * 0.5, 2.4); _busy(b.x, b.y, 1.8); _solid(b.x, b.y, 0.25, 1.2, 0.0, 0.6)
		for j in 2: _who("manSit", b.x, b.y + (j - 0.5) * 1.1, -s * PI * 0.5, People.ELDER, "", 0.47)

## الطلمبة: مظلة على أربعة عيدان، ماكنتين، وركشة بتعبّي. من غير اسم شركة
func _fuel() -> void:
	var z := F._hd * 0.12
	marks[_id + ".pumps"] = Vector2(0, z)
	for x: float in [-3.6, 3.6]:
		for dz: float in [-2.2, 2.2]: _b(x, 0, z + dz, 0.26, 4.0, 0.26, "e8e6df"); _solid(x, z + dz, 0.14, 0.14, 0.0, 4.0)
	_b(0, 4.0, z, 9.4, 0.5, 6.4, "e8e6df"); _b(0, 4.06, z, 9.5, 0.3, 6.5, "3f7fa8")
	if _col: var g := F._w(0, z); Collision.add_roof(g.x, g.y, 4.7, 3.2, F._ry, 3.9, 4.6)
	_b(0, 0, z, 6.2, 0.16, 1.1, "b8b4a8"); _solid(0, z, 3.1, 0.55, 0.0, 1.7)
	for x: float in [-1.7, 1.7]:
		_b(x, 0.16, z, 0.75, 1.55, 0.5, "c23b2c" if x < 0.0 else "2f7d46"); _b(x, 1.2, z, 0.6, 0.36, 0.54, "20262a")
		_b(x + 0.44, 0.8, z, 0.08, 0.4, 0.12, "20262a")
	_who("capStand", -0.4, z + 1.2, 0.3, People.TRADER, "3f7fa8", 0.0, 1.0, true)
	_car(1.8, z + 2.2, PI * 0.5, "rickshaw", "d8b021")
	_busy(0, z, 5.0)
	for i in 3: _drum(F._hw - 2.0, -F._hd + 2.4 + i * 0.75, ["3f6f8f", "8f3a2c", "3f6f8f"][i])
	_busy(F._hw - 2.0, -F._hd + 3.2, 1.6)

# ------------------------------------------------------------------ المحلية (من خيال اللعبة)
func _locality() -> void:
	_office(5, ["مكتب المدير التنفيذي", "شؤون المواطنين", "المالية والتحصيل", "الصحة", "السجل المدني"])
	_flagpole(0, 6.0)
	_guard_gate("8a8f94")
	_notice(-9.0, F._hd - 9.0, 0.0); _notice(-6.4, F._hd - 9.0, 0.0)
	_car(18.0, F._hd - 8.0, PI * 0.5, "cruiser", "f0eee8"); _car(18.0, F._hd - 12.4, PI * 0.5, "buffalo", "d8dcd8")
	# عمال البلدية: كارو نضافة ومقشاشات وبراميل
	for i in 3: _drum(-20.0 - i * 0.8, F._hd - 6.0, ["2f7a4a", "2f7a4a", "c98a2a"][i])
	_busy(-21, F._hd - 6, 2.6)
	_wheelbarrow(-16.5, F._hd - 7.0, 0.4); _wheelbarrow(-14.2, F._hd - 8.2, -0.5)
	for i in 5:
		var p := Vector2(-18.0 + i * 1.5, F._hd - 10.5 + (i % 2) * 1.1)
		_who("shirtStand", p.x, p.y, rr(-1.5, 1.5), People.STAFF, "e08a2a", 0.0, 1.0, false)
		if i % 2 == 0: k.cyl(0.015, 0.015, 1.5, 4, Color("a88a58"), MeshKit.T(Vector3(p.x + 0.3, 0.75, p.y + 0.1), Vector3(0.1, 0, 0.08))); _b(p.x + 0.3, 0, p.y + 0.18, 0.3, 0.2, 0.08, "c4a858")
	_busy(-15, F._hd - 9.6, 4.5)
	for s: float in [-1.0, 1.0]:
		var p := _open(s * 14.0, 8.0, 2.8)
		if p.x > 1e8: continue
		_shade(p.x, p.y); _mat(p.x, p.y, 0.0, 2.8, 1.8, "4f7f8a")
		for j in 4: _who("manSit" if j != 2 else "womanSit", p.x + sin(j * 1.57) * 0.9, p.y + cos(j * 1.57) * 0.6, j * 1.57 + PI, People.VISITOR, "", 0.03)
	_zirs(8.0, 14.0, 0.0)

func _wheelbarrow(x: float, z: float, ry: float) -> void:
	var o := Vector3(x, 0, z)
	_p(o, ry, Vector3(0, 0.48, 0), Vector3(0.6, 0.3, 0.8), "3f7f5a"); _p(o, ry, Vector3(0, 0.66, 0), Vector3(0.5, 0.12, 0.65), "6a5a40")
	for s: float in [-0.27, 0.27]: _p(o, ry, Vector3(s, 0.45, -0.7), Vector3(0.04, 0.04, 0.8), IRON, Vector3(0.12, 0, 0)); _p(o, ry, Vector3(s, 0.18, -0.35), Vector3(0.04, 0.36, 0.04), IRON)
	k.cyl(0.18, 0.18, 0.08, 9, Color("2a2a2a"), Transform3D(Basis(Vector3.UP, ry), o) * MeshKit.T(Vector3(0, 0.18, 0.5), Vector3(0, 0, PI * 0.5)))

func _flagpole(x: float, z: float) -> void:
	var g := F._w(x, z)
	L["flag"].add(g.x, F._y - 0.05, g.y, F._ry)
	if _col: Collision.add_box(g.x, g.y, 1.2, 1.2, F._ry)
	# دايرة حجار مبيّضة حوالينو
	for i in 14: var a := TAU * i / 14.0; k.sphere(0.17, 5, 3, Color("f0ece0"), MeshKit.T(Vector3(x + sin(a) * 2.6, 0.05, z + cos(a) * 2.6), Vector3(0, a, 0), Vector3(1.2, 0.8, 0.9)))
	_busy(x, z, 3.2)

## حجار مبيّضة على جنبتين الدرب من الباب لجوه
func _path(z1: float, half := 3.4) -> void:
	var gx: float = F._busy[0].x
	var z := F._hd - 3.0
	while z > z1:
		for s: float in [-half, half]: k.sphere(0.15, 5, 3, Color("f0ece0"), MeshKit.T(Vector3(gx + s, 0.04, z), Vector3(0, z, 0), Vector3(1.2, 0.8, 0.9)))
		z -= 1.7

# ------------------------------------------------------------------ قسم الشرطة (من خيال اللعبة)
func _police() -> void:
	_label(0, "مكتب البلاغات", "2a4a7a"); _label(1, "الحراسة", "2a4a7a"); _label(2, "المرور", "2a4a7a")
	_flagpole(0, 5.0); _path(8.0)
	_booth(-5.6, F._hd - 3.2, "dfe6ea"); _barrier(-2.9, F._hd - 1.6)
	_guard_gate(POLICE)
	var a := _face(0)
	for s: float in [-0.25, 0.2]:                      # البلاغات: ضابط على مكتب، وناس بيشتكو
		var p := _on(0, _wide(0) * s, -1.5); var c := _on(0, _wide(0) * s, -1.98)
		_desk(p.x, p.y, a, 0.18); _chair(c.x, c.y, a, "3a3f44", 0.18); _solid(p.x, p.y, 0.7, 0.4, a, 1.0)
		_who("shirtSit", c.x, c.y, a, People.NURSE, POLICE, 0.18)
		for j in 2: var v := _on(0, _wide(0) * s + j * 0.8 - 0.4, 0.6); _who("manStand" if j else "womanStand", v.x, v.y, a + PI, People.VISITOR)
	var b := _on(0, 0.0, 0.5); _bench(b.x, b.y, a, 2.6)
	for s: float in [-0.8, 0.0, 0.8]: var q := _on(0, s, 0.5); _who("manSit", q.x, q.y, a, People.VISITOR, "", 0.47)
	_bars(1)
	var gd := _on(1, 0.0, 0.9); _who("capStand", gd.x, gd.y, _face(1), People.GUARD, POLICE, 0.0, 1.0, true)
	for i in 4: _who("capStand", 6.0 + i * 1.0, 11.0 + (i % 2) * 1.0, -1.2 + i * 0.9, People.NURSE, POLICE)
	_busy(7.5, 11.5, 2.4)
	_car(13.0, F._hd - 5.0, PI, "buffalo", "3f5f8f"); _car(17.4, F._hd - 5.0, PI, "cruiser", "e8ecf0")
	_notice(-9.5, 12.0, 0.5)
	_shade(-13.0, 14.0); _mat(-13.0, 14.0, 0.0, 2.6, 1.8, "4f7f8a")
	for j in 3: _who("manSit" if j else "womanSit", -13.0 + sin(j * 2.1) * 0.8, 14.0 + cos(j * 2.1) * 0.6, j * 2.1 + PI, People.VISITOR, "", 0.03)
	_zirs(-20.0, 16.0, 0.0)

## شبابيك بقضبان على وش البلوك
func _bars(i: int) -> void:
	var w := _wide(i); var a := _face(i)
	var n := maxi(2, int(w / 3.4))
	for j in n:
		var p := _on(i, w * ((j + 0.5) / n - 0.5), (-2.2 if _big(i) else 0.0) + 0.09)
		var o := Vector3(p.x, 0, p.y)
		_p(o, a, Vector3(0, 1.75, 0), Vector3(1.05, 0.85, 0.05), "241f1c")
		for q in 6: _p(o, a, Vector3(-0.45 + q * 0.18, 1.75, 0.05), Vector3(0.03, 0.9, 0.03), "8a9094")

# ------------------------------------------------------------------ السجن (من خيال اللعبة)
func _prison() -> void:
	_label(0, "الإدارة", "4a4a44"); _label(1, "الزيارة", "4a4a44"); _label(4, "المطبخ", "4a4a44")
	_bars(2); _bars(3)
	_booth(-5.8, F._hd - 3.2, "c8c0a8"); _barrier(-2.9, F._hd - 1.6); _guard_gate("6f7f6a", true)
	# أبراج الأركان: سلم وكشك فوق، والحارس بيتمشّى بعينو
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: _tower(s.x * (F._hw - 2.4), s.y * (F._hd - 2.4), "6f7f6a", 5.0)
	# سلك شايك فوق السور
	for e: Array in [[Vector2(-F._hw, -F._hd), Vector2(F._hw, -F._hd)], [Vector2(-F._hw, -F._hd), Vector2(-F._hw, F._hd)], [Vector2(F._hw, -F._hd), Vector2(F._hw, F._hd)]]: _wire(e[0], e[1], 4.0, 3)
	# حوش النزلا جوه سلك: قاعدين وماشين، وحنفية وكورة
	var x0 := -26.0; var x1 := 26.0; var z0 := -24.0; var z1 := 18.0
	for e: Array in [[Vector2(x0, z1), Vector2(-2.2, z1)], [Vector2(2.2, z1), Vector2(x1, z1)], [Vector2(x0, z0), Vector2(x0, z1)], [Vector2(x1, z0), Vector2(x1, z1)], [Vector2(x0, z0), Vector2(x1, z0)]]:
		_wire(e[0], e[1], 0.0, 7, true)
	for i in 5:
		var c := Vector2(-18.0 + i * 9.0, -14.0 + (i * 7) % 24)
		_mat(c.x, c.y, i * 0.4, 2.4, 1.7, ["b85a44", "c4a868", "4f7f8a"][i % 3])
		for j in 3 + i % 2: var a := TAU * j / (3 + i % 2); _who("shirtStand" if i % 3 == 1 else "manSit", c.x + sin(a) * 0.95, c.y + cos(a) * 0.75, a + PI, People.INMATE, INMATE_C, 0.03)
		_busy(c.x, c.y, 2.2)
	for i in 4: _who("capStand", -20.0 + i * 13.0, z1 + 1.6, PI + rr(-0.3, 0.3), People.GUARD, "6f7f6a", 0.0, 1.0, true)
	for i in 4: _bench(20.0, -10.0 + i * 3.0, PI * 0.5, 2.0)
	_busy(20, -5, 5.0)
	# الزيارة: راكوبة وبروش وأسر مستنية
	_shade(17.0, 24.5); _mat(17.0, 24.5, 0.0, 2.8, 1.9, "b85a44")
	for j in 4: _who("womanSit" if j < 3 else "manSit", 17.0 + sin(j * 1.57) * 0.9, 24.5 + cos(j * 1.57) * 0.6, j * 1.57 + PI, People.VISITOR, "", 0.03)
	_who("girlStand", 19.6, 24.0, -1.0, People.VISITOR)
	_car(-17.0, 24.6, PI * 0.5, "buffalo", "8c8c78")
	_zirs(8.5, 26.0, 0.0)

func _tower(x: float, z: float, cloth: String, h: float) -> void:
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: _b(x + s.x * 1.0, 0, z + s.y * 1.0, 0.16, h + 2.2, 0.16, IRON)
	_b(x, h, z, 2.4, 0.12, 2.4, "8a7a60")
	for e: Array in [[0.0, -1.15, 2.4, 0.06], [0.0, 1.15, 2.4, 0.06], [-1.15, 0.0, 0.06, 2.4], [1.15, 0.0, 0.06, 2.4]]: _b(x + e[0], h + 0.1, z + e[1], e[2], 0.95, e[3], "a39a80")
	_b(x, h + 2.2, z, 2.9, 0.08, 2.9, "9fa09b")
	var side := -signf(z)
	for i in int(h / 0.4): _b(x + 0.45, 0.3 + i * 0.4, z + side * 1.22, 0.5, 0.05, 0.05, IRON)
	for s: float in [0.2, 0.7]: _b(x + s, 0, z + side * 1.22, 0.05, h + 0.9, 0.05, IRON)
	_who("capStand", x, z, atan2(-x, -z), People.GUARD, cloth, h + 0.12)
	_solid(x, z, 1.15, 1.3, 0.0, h + 1.2); _busy(x, z, 2.2)

## صفوف سلك بين نقطتين. posts: بعواميد من الأرض (سور سلك)
func _wire(a: Vector2, b: Vector2, y: float, rows: int, posts := false) -> void:
	var len := a.distance_to(b)
	var ry := atan2(-(b.y - a.y), b.x - a.x)
	var m := (a + b) * 0.5
	for r in rows: k.box(Vector3(len, 0.022, 0.022), Color("9aa0a4"), MeshKit.T(Vector3(m.x, y + (0.3 + r * 0.32 if posts else 0.2 + r * 0.17), m.y), Vector3(0, ry, 0)))
	var n := maxi(1, int(len / (4.0 if posts else 6.0)))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		_b(p.x, y if not posts else 0.0, p.y, 0.07, 2.35 if posts else 0.62, 0.07, IRON)
	if posts: _solid(m.x, m.y, len * 0.5, 0.1, ry)

# ------------------------------------------------------------------ القاعدة (من خيال اللعبة): سكن وخيم وطابور، من غير أي سلاح
func _base() -> void:
	_label(0, "القيادة", "4f5a34"); _label(3, "المخزن", "4f5a34"); _label(4, "الورشة", "4f5a34"); _label(1, "سكن ١", "4f5a34"); _label(2, "سكن ٢", "4f5a34")
	_booth(-6.0, F._hd - 3.2, "8c8658"); _barrier(-2.9, F._hd - 1.6); _guard_gate(ARMY, true); _path(20.0)
	_flagpole(0, -26.0)
	# ميدان الطابور
	for r in 4:
		for c in 7: _who("capStand", -9.0 + c * 1.5 + 4.5, -14.0 + r * 1.6, PI, People.DRILL, ARMY)
	_who("capStand", 0.0, -18.5, 0.0, People.DRILL, ARMY)
	_busy(0, -11.0, 8.0)
	for e: Array in [[0.0, -21.0, 26.0, 0.2], [0.0, -2.0, 26.0, 0.2], [-13.0, -11.5, 0.2, 19.0], [13.0, -11.5, 0.2, 19.0]]: _b(e[0], 0.0, e[1], e[2], 0.05, e[3], "e8e4d4")
	# خيم صفين
	for i in 8:
		var x := -52.0 + (i % 4) * 8.5
		var z := 8.0 + (i / 4) * 12.0
		_tent(x, z)
		if i % 2 == 0: _who("shirtSit" if i % 4 == 0 else "shirtStand", x + 2.9, z + 3.6, rr(-1, 1), People.COMMON, ARMY); _crate(x + 2.9, z + 3.55 if i % 4 == 0 else z + 4.6)
	_tower(-F._hw + 4.0, F._hd - 4.0, ARMY, 5.6); _tower(F._hw - 4.0, -F._hd + 4.0, ARMY, 5.6)
	# صهريج موية على رجلين
	var tx := 28.0; var tz := 30.0
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: _b(tx + s.x * 1.5, 0, tz + s.y * 1.5, 0.2, 5.4, 0.2, IRON)
	_cyl(tx, 5.4, tz, 2.0, 2.4, "8f9a90", 12); k.cone(2.1, 0.6, 12, Color("7f8a80"), MeshKit.T(Vector3(tx, 8.1, tz)))
	_solid(tx, tz, 1.7, 1.7, 0.0, 5.0); _busy(tx, tz, 3.2)
	_car(40.0, 20.0, PI, "buffalo", ARMY); _car(44.6, 20.0, PI, "buffalo", ARMY); _car(49.2, 20.0, PI, "cruiser", ARMY)
	# عارضات وإطارات للرياضة
	for i in 6: k.cyl(0.42, 0.42, 0.24, 11, Color("26282a"), MeshKit.T(Vector3(20.0 + (i % 2) * 0.95, 0.12, 38.0 - (i / 2) * 0.95)))
	for i in 3: _b(24.0 + i * 2.6, 0, 38.0, 0.12, 1.1 + i * 0.35, 0.12, WOOD_C); _b(25.4 + i * 2.6, 0, 38.0, 0.12, 1.1 + i * 0.35, 0.12, WOOD_C); _b(24.7 + i * 2.6, 1.1 + i * 0.35, 38.0, 1.6, 0.1, 0.12, WOOD_C); _solid(24.7 + i * 2.6, 38.0, 0.8, 0.1)
	_busy(24, 37, 5.0)
	for i in 5: _who("capStand", 36.0 + i * 1.3, 29.0 + (i % 2) * 1.2, i * 1.4, People.COMMON, ARMY)
	_busy(38, 30, 3.0)
	_zirs(-14.0, 34.0, 0.0); _drum(-12.0, 34.0); _drum(-11.2, 34.3, "6f7a4a")

func _tent(x: float, z: float) -> void:
	var hw := 2.0; var h := 2.2; var hd := 2.6
	var c := Color("a89a6a")
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.06, Vector2(hw, h).length() + 0.1, hd * 2.0), c, MeshKit.T(Vector3(x + s * hw * 0.5, h * 0.5, z), Vector3(0, 0, s * atan2(hw, h))))
	k.box(Vector3(0.09, 0.09, hd * 2.0 + 0.3), Color("6b5540"), MeshKit.T(Vector3(x, h + 0.02, z)))
	for i in 5: var w := hw * 1.9 * (1.0 - (i + 0.5) / 5.0); _b(x, h * i / 5.0, z - hd + 0.05, w, h / 5.0, 0.05, "9a8c5e")
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.5, 1.7, 0.04), Color("b8aa78"), MeshKit.T(Vector3(x + s * 0.95, 0.75, z + hd + 0.1), Vector3(0, s * 0.7, s * 0.5)))
	_solid(x, z, hw * 0.85, hd, 0.0, 2.2); _busy(x, z, 3.6)
func _crate(x: float, z: float) -> void: _b(x, 0, z - 0.05, 0.6, 0.46, 0.5, "7a6a40")
