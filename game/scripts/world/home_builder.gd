class_name HomeBuilder
extends RefCounted
## بيت الشخصية (core/homes.gd): حوش بباب واسع للعربية، وأوض بتخشها برجليك وفيها عفش، وبرندة وراكوبة ومطبخ.
## الحيطان والسقوف من نفس الـ MultiMesh بتاع الحي (L)، والعفش كلو مجسم واحد لكل بيت بيختفي من بعيد.
## المحلي زي الحوش: x عرض الواجهة، +z ناحية الشارع. rank: 0 أوضة، 1 أوضة وديوان، 2 خرسانة وديوان وتلفزيون.

const GATE_W := 4.4
const T := 0.24                          # تخانة الحيطة
const DOOR := 1.35
const ROOM := Vector2(5.4, 5.2)          # أوضة النوم
const HALL := Vector2(6.0, 5.2)          # الديوان
const VER := 2.7                         # البرندة
const EDGE := 0.7                        # بُعد البيت من السور

static func gate_x(hw: float) -> float: return hw - GATE_W * 0.5 - 1.2
static func _room(hw: float, hd: float) -> Vector2: return Vector2(-hw + EDGE + ROOM.x * 0.5, -hd + EDGE + ROOM.y * 0.5)
## نص السرير: ورا على الشمال، راسو على الحيطة الورانية
static func bed_at(hw: float, hd: float) -> Vector2: return _room(hw, hd) + Vector2(-ROOM.x * 0.5 + T + 0.85, -ROOM.y * 0.5 + T + 1.1)

static func build(D: DistrictBuilder, h: Dictionary, L: Dictionary, hw: float, hd: float, node: Node3D, col_on: bool) -> void:
	var ry := D._ry
	var y := D.gh(D._px, D._pz) - 0.02
	var rank: int = h["rank"]
	var wc: Color = [Color("c2b192"), Color("cdb98f"), Color("d9cfb6")][rank]
	var trim: Color = [Color("8a6a48"), Color("4f8f8a"), Color("4a7fa8")][rank]
	var H := 3.0
	# السور والباب
	var gx := gate_x(hw)
	var g := GATE_W * 0.5
	D._wall(L, D._w(-hw, -hd), D._w(hw, -hd), 2.1, wc, col_on)
	D._wall(L, D._w(-hw, -hd), D._w(-hw, hd), 2.1, wc, col_on)
	D._wall(L, D._w(hw, -hd), D._w(hw, hd), 2.1, wc, col_on)
	D._wall(L, D._w(-hw, hd), D._w(gx - g, hd), 2.1, wc, col_on)
	D._wall(L, D._w(gx + g, hd), D._w(hw, hd), 2.1, wc, col_on)
	for s: float in [-1.0, 1.0]:
		var p := D._w(gx + s * (g + 0.2), hd)
		L["pillar"].add(p.x, y - 0.25, p.y, ry, 0.5, 2.9, wc * 0.94, 0, 0, 0.5)
		if col_on: Collision.add_box(p.x, p.y, 0.25, 0.25, ry)
		var q := D._w(gx + s * g, hd - 0.1)      # الضلفتين فاتحات لجوه
		L["gate"].add(q.x, y, q.y, ry + PI * 0.5 + s * 0.08, 0.86, 1.02, trim, 0, 0, 1.0)
	# الأوض
	var r := _room(hw, hd)
	_shell(D, L, r, ROOM, H, wc, trim, y, rank, col_on)
	var wide := ROOM.x
	if rank > 0:
		_shell(D, L, r + Vector2(ROOM.x * 0.5 + HALL.x * 0.5 - T, 0), HALL, H, wc, trim, y, rank, col_on)
		wide += HALL.x - T
	# السقف والبرندة
	var mid := Vector2(r.x - ROOM.x * 0.5 + wide * 0.5, r.y)
	var zc := Color("b0b9be") if rank else Color("9fa09b")
	var c := D._w(mid.x, mid.y)
	if rank == 2:
		L["wall"].add(c.x, y + H, c.y, ry, wide + 0.4, 0.2, Color("b8b2a4"), 0, 0, ROOM.y + 0.4)
		for e: Array in [[0.0, -ROOM.y * 0.5 - 0.1, wide + 0.4, 0.16], [0.0, ROOM.y * 0.5 + 0.1, wide + 0.4, 0.16], [-wide * 0.5 - 0.1, 0.0, 0.16, ROOM.y + 0.2], [wide * 0.5 + 0.1, 0.0, 0.16, ROOM.y + 0.2]]:
			var p := D._w(mid.x + e[0], mid.y + e[1])
			L["wall"].add(p.x, y + H + 0.2, p.y, ry, e[2], 0.45, wc, 0, 0, e[3])
	else: DistrictBuilder.sheet(L["zinc"], c.x, y + H + 0.12, c.y, ry, 0.03, wide + 0.6, ROOM.y + 0.7, zc)
	var v := D._w(mid.x, mid.y + ROOM.y * 0.5 + VER * 0.5)
	DistrictBuilder.sheet(L["zinc"], v.x, y + H - 0.17, v.y, ry, 0.1, wide + 0.5, VER + 0.5, zc * 0.96)
	L["wall"].add(v.x, y - 0.2, v.y, ry, wide, 0.27, Color("a89a82") if rank < 2 else Color("b8b0a2"), 0, 0, VER)
	var np := 3 if rank == 0 else 5
	for i in np:
		var p := D._w(lerpf(mid.x - wide * 0.5 + 0.15, mid.x + wide * 0.5 - 0.15, float(i) / (np - 1)), mid.y + ROOM.y * 0.5 + VER - 0.15)
		L["post"].add(p.x, y, p.y, ry, 1.5, H - 0.32, trim, 0, 0, 1.5)
		if col_on: Collision.add_circle(p.x, p.y, 0.1)
	if col_on:
		Collision.add_roof(c.x, c.y, wide * 0.5 + 0.2, ROOM.y * 0.5 + 0.2, ry, H, H + 0.4)
		Collision.add_roof(v.x, v.y, wide * 0.5 + 0.2, VER * 0.5 + 0.2, ry, H - 0.4, H)
	# المطبخ والأدبخانة
	_hut(D, L, Vector2(-hw + EDGE + 1.6, hd - 2.0), Vector2(3.2, 2.7), wc * 0.95, trim, zc, y, col_on)
	_hut(D, L, Vector2(hw - 1.5, -hd + 1.5), Vector2(1.8, 1.8), wc * 0.92, trim, zc, y, col_on)
	# راكوبة وعناقريب، والزير، وشجرة
	var k := Vector2(-hw + 5.2, lerpf(mid.y + ROOM.y * 0.5 + VER, hd - 3.4, 0.5))
	var kp := D._w(k.x, k.y)
	L["rakuba"].add(kp.x, y, kp.y, ry, 1, 1, Color("ece4d4"))
	for s: float in [-0.75, 0.75]:
		var p := D._w(k.x + 0.1, k.y + s)
		L["angareb"].add(p.x, y, p.y, ry)
		if col_on: Collision.add_box(p.x, p.y, 0.9, 0.42, ry)
	var z := D._w(mid.x + wide * 0.5 + 0.9, mid.y + ROOM.y * 0.5 + 0.5)
	L["zir"].add(z.x, y, z.y, ry)
	if col_on: Collision.add_circle(z.x, z.y, 0.45)
	var t := D._w(minf(mid.x + wide * 0.5 + 2.4, hw - 3.4), -hd + 3.4)
	L["neem"].add(t.x, y - 0.1, t.y, 1.3, 1.0)
	if col_on: Collision.add_circle(t.x, t.y, 0.45)
	# النور: أوضة النوم والديوان والبرندة
	var b := D._w(r.x, r.y - ROOM.y * 0.5 + T + 0.02)
	D.lamp(b.x, y + 2.35, b.y, ry, NightLights.HOUSE, 0.02)
	var e := D._w(mid.x, mid.y + ROOM.y * 0.5 + 0.02)
	D.lamp(e.x, y + 2.3, e.y, ry, NightLights.HOUSE, 0.04)
	var gl := D._w(gx - g - 0.2, hd + 0.3)
	D.lamp(gl.x, y + 2.8, gl.y, ry, NightLights.GATE, 0.05)
	# العفش
	var root := Node3D.new()
	root.position = Vector3(D._px, y + 0.05, D._pz)
	root.rotation.y = ry
	node.add_child(root)
	var mi := MeshInstance3D.new()
	mi.mesh = _stuff(h, hw, hd, trim)
	mi.material_override = Looks.surface(Color.WHITE, 0.22, 0.0, 0.0)      # قماش وخشب مدهون، من غير تشققات الطين
	mi.visibility_range_end = 60.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if col_on: _stuff_walls(D, rank, hw, hd)
	_sign(h, root, gx - g - 1.7, hd + 0.16)

## أوضة فاضية من جوه: باب في نص الواجهة، وشباك على كل جنب منو
static func _shell(D: DistrictBuilder, L: Dictionary, c: Vector2, s: Vector2, H: float, wc: Color, trim: Color, y: float, rank: int, col_on: bool) -> void:
	var ry := D._ry
	var put := func(x: float, z: float, w: float, d: float, y0: float, h: float, solid: bool) -> void:
		var p := D._w(c.x + x, c.y + z)
		L["wall"].add(p.x, y + y0, p.y, ry, w, h, wc, 0, 0, d)
		if solid and col_on: Collision.add_box(p.x, p.y, w * 0.5, d * 0.5, ry, H)
	var hx := s.x * 0.5
	var hz := s.y * 0.5
	put.call(0.0, -hz + T * 0.5, s.x, T, -0.2, H + 0.2, true)
	for q: float in [-1.0, 1.0]: put.call(q * (hx - T * 0.5), 0.0, T, s.y - T * 2.0, -0.2, H + 0.2, true)
	# الواجهة: حيطة، شباك 1 م، حيطة، باب
	var z := hz - T * 0.5
	var win := (DOOR * 0.5 + hx) * 0.5
	for q: float in [-1.0, 1.0]:
		var a := DOOR * 0.5
		put.call(q * (a + win - 0.5) * 0.5, z, win - 0.5 - a, T, -0.2, H + 0.2, false)
		put.call(q * (win + 0.5 + hx) * 0.5, z, hx - win - 0.5, T, -0.2, H + 0.2, false)
		put.call(q * win, z, 1.0, T, -0.2, 1.2, false)
		put.call(q * win, z, 1.0, T, 2.1, H - 2.1, false)
		if col_on:
			var p := D._w(c.x + q * (a + hx) * 0.5, c.y + z)
			Collision.add_box(p.x, p.y, (hx - a) * 0.5, T * 0.5, ry, H)
	put.call(0.0, z, DOOR, T, 2.15, H - 2.15, false)
	var f := D._w(c.x, c.y)
	L["wall"].add(f.x, y - 0.2, f.y, ry, s.x - 0.1, 0.24, [Color("8a7252"), Color("9a8468"), Color("b9b2a6")][rank], 0, 0, s.y - 0.1)      # الأرضية

static func _hut(D: DistrictBuilder, L: Dictionary, c: Vector2, s: Vector2, wc: Color, trim: Color, zc: Color, y: float, col_on: bool) -> void:
	var p := D._w(c.x, c.y)
	var a := D._ry + PI * 0.5 * (1.0 if c.x < 0.0 else -1.0)      # بابو لجوه الحوش
	L["body"].add(p.x, y - 0.1, p.y, a, s.y, 2.5, wc, 0, 0, s.x)
	DistrictBuilder.sheet(L["zinc"], p.x, y + 2.27, p.y, a, 0.12, s.y + 0.4, s.x + 0.4, zc)
	var q := p + Vector2(sin(a), cos(a)) * s.x * 0.5
	L["frontS"].add(q.x, y - 0.1, q.y, a, 0.9, 0.85, trim, 0, 0, 1.0)
	if col_on: Collision.add_box(p.x, p.y, s.x * 0.5, s.y * 0.5, D._ry, 2.4)

# ------------------------------------------------------------------ العفش
static func _b(k: MeshKit, x: float, y: float, z: float, w: float, h: float, d: float, c: String, ry := 0.0) -> void:
	k.box(Vector3(w, h, d), Color(c), MeshKit.T(Vector3(x, y + h * 0.5, z), Vector3(0, ry, 0)))

## سرير حديد بمرتبة وبطانية ومخدة، راسو على −z
static func _bed(k: MeshKit, x: float, z: float, sheet: String, blanket: String, stripe: String) -> void:
	for a: float in [-0.52, 0.52]:
		for b: float in [-0.98, 0.98]: k.cyl(0.025, 0.025, 1.05 if b < 0 else 0.8, 5, Color("3c4248"), MeshKit.T(Vector3(x + a, 0.52 if b < 0 else 0.4, z + b)))
	for q: Array in [[-0.98, 1.02], [-0.98, 0.72], [0.98, 0.78]]:
		k.box(Vector3(1.06, 0.035, 0.035), Color("3c4248"), MeshKit.T(Vector3(x, q[1], z + q[0])))
	for i in 5: k.box(Vector3(0.02, 0.3, 0.02), Color("3c4248"), MeshKit.T(Vector3(x - 0.36 + i * 0.18, 0.87, z - 0.98)))
	_b(k, x, 0.34, z, 1.08, 0.06, 1.98, "3c4248")
	_b(k, x, 0.4, z, 1.04, 0.16, 1.92, sheet)
	_b(k, x, 0.42, z + 0.34, 1.1, 0.165, 1.22, blanket)
	for i in 3: _b(k, x, 0.425, z - 0.1 + i * 0.4, 1.105, 0.165, 0.09, stripe)
	k.box(Vector3(0.7, 0.13, 0.36), Color("f2ece0"), MeshKit.T(Vector3(x, 0.61, z - 0.72), Vector3(0.18, 0, 0)))

static func _rug(k: MeshKit, x: float, z: float, w: float, d: float, a: String, b: String, c: String) -> void:
	_b(k, x, 0.0, z, w, 0.03, d, a)
	_b(k, x, 0.005, z, w - 0.24, 0.03, d - 0.24, b)
	_b(k, x, 0.01, z, w - 0.44, 0.03, d - 0.44, a)
	for i in 3: k.box(Vector3(0.34, 0.03, 0.34), Color(c), MeshKit.T(Vector3(x + (i - 1) * w * 0.27, 0.031, z), Vector3(0, PI * 0.25, 0)))

## كنبة بمساند: طولها على x، والضهر على −z
static func _sofa(k: MeshKit, x: float, z: float, w: float, ry: float, col: String, pad: String) -> void:
	var o := MeshKit.T(Vector3(x, 0, z), Vector3(0, ry, 0))
	k.box(Vector3(w, 0.3, 0.75), Color("5e4330"), o * MeshKit.T(Vector3(0, 0.17, 0)))
	k.box(Vector3(w - 0.06, 0.16, 0.72), Color(col), o * MeshKit.T(Vector3(0, 0.4, 0.01)))
	k.box(Vector3(w - 0.06, 0.5, 0.14), Color(col), o * MeshKit.T(Vector3(0, 0.7, -0.32), Vector3(-0.12, 0, 0)))
	var n := maxi(2, roundi(w / 0.8))
	for i in n: k.box(Vector3(0.42, 0.38, 0.12), Color(pad), o * MeshKit.T(Vector3(w * ((i + 0.5) / n - 0.5), 0.66, -0.18), Vector3(-0.22, 0, 0.0)))

static func _stuff(h: Dictionary, hw: float, hd: float, trim: Color) -> ArrayMesh:
	var k := MeshKit.new(61)
	var rank: int = h["rank"]
	var r := _room(hw, hd)
	var tc := trim.to_html(false)
	var bx := ROOM.x * 0.5 - T
	var bz := ROOM.y * 0.5 - T
	# الباب والشبابيك
	var rooms := [[r, ROOM.x]] if rank == 0 else [[r, ROOM.x], [r + Vector2(ROOM.x * 0.5 + HALL.x * 0.5 - T, 0), HALL.x]]
	for q: Array in rooms:
		var c: Vector2 = q[0]
		var fz := c.y + ROOM.y * 0.5 - T * 0.5
		var hx: float = q[1] * 0.5
		k.box(Vector3(DOOR - 0.04, 2.08, 0.05), trim, MeshKit.T(Vector3(c.x - DOOR * 0.5 - 0.02, 1.05, fz - 0.12 - DOOR * 0.5), Vector3(0, PI * 0.5, 0)))
		k.box(Vector3(0.05, 0.16, 0.05), Color("d8b048"), MeshKit.T(Vector3(c.x - DOOR * 0.5 + 0.03, 1.02, fz - DOOR + 0.05)))
		for s: float in [-1.0, 1.0]:
			_b(k, c.x + s * (DOOR * 0.5 + 0.04), 0, fz, 0.08, 2.2, T + 0.06, tc)
			var wx: float = c.x + s * (DOOR * 0.5 + hx) * 0.5
			for b: Array in [[0.0, 0.98, 1.08, 0.06], [0.0, 2.06, 1.08, 0.06], [-0.51, 0.98, 0.06, 1.1], [0.51, 0.98, 0.06, 1.1]]: _b(k, wx + b[0], b[1], fz, b[2], b[3], T + 0.05, tc)
			for i in 5: _b(k, wx - 0.36 + i * 0.18, 1.02, fz + 0.06, 0.02, 1.06, 0.02, "2f3438")
			# ستارة مربوطة على الجنب
			for i in 3: k.cyl(0.05, 0.07, 1.15, 5, Color("b8503c" if rank == 0 else ("3f7f8a" if rank == 1 else "c9a04a")), MeshKit.T(Vector3(wx + s * (0.32 + i * 0.09), 1.52, fz - T * 0.5 - 0.06)))
			_b(k, wx, 2.12, fz - T * 0.5 - 0.06, 1.25, 0.03, 0.03, "8a6a48")
		_b(k, c.x, 2.15, fz, DOOR + 0.16, 0.08, T + 0.06, tc)
		k.cyl(0.012, 0.012, 0.5, 4, Color("222222"), MeshKit.T(Vector3(c.x, 2.72, c.y)))
		k.sphere(0.06, 6, 4, Color("fff2cc"), MeshKit.T(Vector3(c.x, 2.44, c.y)))
	# أوضة النوم: سريرين ودولاب وبساط وتربيزة ومراية وصندوق
	var bed := bed_at(hw, hd)
	_bed(k, bed.x, bed.y, "e8e0d0", ["a8483a", "2f6f8a", "7a3f5c"][rank], ["e0b050", "e8dcc0", "d8b048"][rank])
	if rank > 0: _bed(k, bed.x + 2.35, bed.y, "e8e0d0", ["", "4f7f4a", "35506f"][rank], "e8dcc0")
	else:
		_b(k, bed.x + 1.2, 0, bed.y - 0.75, 0.5, 0.5, 0.45, "6b4a30")                       # صندوق خشب
		_b(k, bed.x + 1.2, 0.5, bed.y - 0.75, 0.54, 0.05, 0.49, "5a3c26")
	_rug(k, r.x + 0.1, r.y + 0.75, 2.4, 1.5, "8a2f2a", "d0a860", "f0e2c0")
	var wx := r.x + bx - 0.3
	_b(k, wx, 0, r.y + 0.3, 0.56, 1.95, 1.3, "7a5236"); _b(k, wx, 1.95, r.y + 0.3, 0.62, 0.06, 1.38, "5a3c26")                                  # الدولاب
	for s: float in [-1.0, 1.0]:
		_b(k, wx - 0.285, 0.12, r.y + 0.3 + s * 0.32, 0.02, 1.7, 0.58, "93673f"); _b(k, wx - 0.31, 0.95, r.y + 0.3 + s * 0.07, 0.03, 0.14, 0.03, "d8b048")
	var tb := bed + Vector2(0.95 if rank == 0 else 1.18, 0.0 if rank == 0 else -0.72)      # تربيزة جنب السرير، وفيها فانوس وكباية
	if rank == 0: tb = r + Vector2(bx - 0.4, -bz + 0.4)
	_b(k, tb.x, 0, tb.y, 0.46, 0.52, 0.4, "8a6242")
	k.cyl(0.07, 0.09, 0.05, 8, Color("a02c24"), MeshKit.T(Vector3(tb.x - 0.1, 0.545, tb.y)))
	k.cyl(0.05, 0.05, 0.15, 8, Color("ffe9b0"), MeshKit.T(Vector3(tb.x - 0.1, 0.65, tb.y)))
	k.cyl(0.02, 0.07, 0.06, 8, Color("a02c24"), MeshKit.T(Vector3(tb.x - 0.1, 0.755, tb.y)))
	k.cyl(0.035, 0.03, 0.09, 8, Color("cfe0e8"), MeshKit.T(Vector3(tb.x + 0.12, 0.565, tb.y + 0.06)))
	# مراية، وجلاليب معلّقة على المسامير
	var lx := r.x - bx + 0.02
	_b(k, lx, 1.25, r.y + 1.35, 0.03, 0.75, 0.5, "8a6242"); _b(k, lx + 0.02, 1.3, r.y + 1.35, 0.02, 0.65, 0.4, "b8ccd4")
	for i in 2:
		_b(k, lx + 0.05, 0.75, r.y + 0.3 + i * 0.4, 0.09, 1.05, 0.34, ["f1ede4", "b9c4c8"][i]); _b(k, lx + 0.04, 1.78, r.y + 0.3 + i * 0.4, 0.05, 0.04, 0.1, "5a3c26")
	# البرندة: برش، وكرسيين بلاستيك، وصينية شاي
	var vz := r.y + ROOM.y * 0.5 + VER * 0.5
	_b(k, r.x - 1.5, 0.03, vz, 1.9, 0.02, 1.3, "c4a868"); _b(k, r.x - 1.5, 0.035, vz, 1.6, 0.02, 1.0, "a8503c")
	for s: float in [0.0, 1.0]: _chair(k, r.x + 1.25 + s * 0.95, vz - 0.55, PI * (0.0 + s * 0.12), "3f7fb0" if s > 0.0 else "d8d4c8")
	_b(k, r.x + 1.75, 0.03, vz + 0.35, 0.5, 0.4, 0.5, "8a6242")
	_tea(k, r.x + 1.75, 0.45, vz + 0.35)
	# حبل غسيل، وبرميل موية، وصحن دش للبيت الكبير
	var cx := gate_x(hw) - 3.6
	for s: float in [-1.0, 1.0]: k.cyl(0.035, 0.045, 1.9, 5, Color("6b5540"), MeshKit.T(Vector3(cx + s * 1.5, 0.95, hd - 1.3)))
	k.box(Vector3(3.0, 0.015, 0.015), Color("d8d0c0"), MeshKit.T(Vector3(cx, 1.8, hd - 1.3)))
	for i in 4: _b(k, cx - 1.0 + i * 0.62, 1.8 - [0.8, 0.5, 0.95, 0.6][i], hd - 1.3, 0.46, [0.8, 0.5, 0.95, 0.6][i], 0.025, ["f1ede4", "c8503c", "3f7fa8", "e0c060"][i])
	k.cyl(0.29, 0.29, 0.88, 10, Color("2f5f8a"), MeshKit.T(Vector3(-hw + 0.9 + 3.3, 0.44, hd - 0.8)))
	for yy: float in [0.3, 0.6]: k.torus(0.29, 0.018, Color("28527a"), MeshKit.T(Vector3(-hw + 0.9 + 3.3, yy, hd - 0.8)), 10, 4)
	if rank > 0: _hall(k, rooms[1][0], rank)
	if rank == 2:
		k.cyl(0.03, 0.03, 0.9, 5, Color("777c80"), MeshKit.T(Vector3(r.x, 3.9, r.y)))
		k.lathe([Vector2(0.02, 0.0), Vector2(0.35, 0.08), Vector2(0.58, 0.24)], 10, Color("c8ccce"), MeshKit.T(Vector3(r.x, 4.3, r.y), Vector3(0.9, 0.4, 0)))
		k.cyl(0.5, 0.5, 1.1, 12, Color("2c2f33"), MeshKit.T(Vector3(r.x + 6.5, 3.85, r.y - 1.0)))                                                  # تنك موية
	return k.commit()

static func _chair(k: MeshKit, x: float, z: float, ry: float, c: String) -> void:
	var o := MeshKit.T(Vector3(x, 0.05, z), Vector3(0, ry, 0))
	k.box(Vector3(0.44, 0.04, 0.42), Color(c), o * MeshKit.T(Vector3(0, 0.42, 0)))
	k.box(Vector3(0.44, 0.46, 0.04), Color(c), o * MeshKit.T(Vector3(0, 0.66, -0.2), Vector3(-0.15, 0, 0)))
	for a: float in [-0.19, 0.19]:
		for b: float in [-0.18, 0.18]: k.box(Vector3(0.04, 0.42, 0.04), Color(c), o * MeshKit.T(Vector3(a, 0.21, b)))
		k.box(Vector3(0.04, 0.04, 0.4), Color(c), o * MeshKit.T(Vector3(a * 1.12, 0.62, 0)))

static func _tea(k: MeshKit, x: float, y: float, z: float) -> void:
	k.cyl(0.2, 0.19, 0.02, 10, Color("c8ccce"), MeshKit.T(Vector3(x, y, z)))
	k.lathe([Vector2(0.0, 0.0), Vector2(0.075, 0.01), Vector2(0.085, 0.07), Vector2(0.05, 0.14), Vector2(0.0, 0.16)], 8, Color("6fa0b8"), MeshKit.T(Vector3(x - 0.05, y + 0.01, z)))
	for i in 3: k.cyl(0.022, 0.018, 0.055, 6, Color("9a4a1c"), MeshKit.T(Vector3(x + 0.1 * cos(i * 1.2 - 0.6), y + 0.035, z + 0.12 * sin(i * 1.2 - 0.6))))

## الديوان: كنب على حيطتين، وسجادة، وتربيزة شاي، ورف عدّة، وتلفزيون في البيت الكبير
static func _hall(k: MeshKit, c: Vector2, rank: int) -> void:
	var hx := HALL.x * 0.5 - T
	var hz := ROOM.y * 0.5 - T
	var cloth := "7a3038" if rank == 1 else "2f5a5e"
	var pad := "d8b060" if rank == 1 else "e0d6c0"
	_sofa(k, c.x - 0.2, c.y - hz + 0.42, 3.6, 0.0, cloth, pad)
	_sofa(k, c.x - hx + 0.42, c.y + 0.35, 2.4, PI * 0.5, cloth, pad)
	_rug(k, c.x + 0.3, c.y + 0.35, 2.9, 2.0, "2f4a6a" if rank == 1 else "7a2a30", "c8a45a", "ece0c4")
	_b(k, c.x + 0.3, 0, c.y + 0.3, 0.95, 0.38, 0.55, "6b4528")
	_tea(k, c.x + 0.3, 0.39, c.y + 0.3)
	# رف العدّة
	var sx := c.x + hx - 0.16
	for yy: float in [1.35, 1.7]: _b(k, sx, yy, c.y + 0.9, 0.3, 0.03, 1.2, "7a5236")
	for i in 5: k.cyl(0.075, 0.05, 0.13, 8, Color(["c8ccce", "b8503c", "6fa0b8", "e0c060", "c8ccce"][i]), MeshKit.T(Vector3(sx, 1.45 if i < 3 else 1.8, c.y + 0.5 + (i % 3) * 0.36)))
	if rank == 2:
		_b(k, sx - 0.05, 0, c.y - 0.75, 0.42, 0.55, 1.3, "5e4330")
		_b(k, sx - 0.02, 0.6, c.y - 0.75, 0.06, 0.62, 1.05, "15171a"); _b(k, sx - 0.055, 0.63, c.y - 0.75, 0.02, 0.56, 0.99, "2a3644")
		_b(k, sx - 0.02, 0.55, c.y - 0.75, 0.2, 0.05, 0.4, "15171a")
	else: _b(k, sx - 0.05, 0, c.y - 0.75, 0.42, 0.75, 0.9, "6b4a30")
	# صورة على الحيطة، ومروحة سقف
	_b(k, c.x - 0.2, 1.75, c.y - hz + 0.02, 0.8, 0.5, 0.03, "8a6242"); _b(k, c.x - 0.2, 1.79, c.y - hz + 0.04, 0.7, 0.42, 0.02, "7fa06a"); _b(k, c.x - 0.2, 2.0, c.y - hz + 0.045, 0.7, 0.21, 0.02, "9cc4d8")
	for i in 3: k.box(Vector3(0.62, 0.015, 0.13), Color("d8d4c8"), MeshKit.T(Vector3(c.x + 0.4 * cos(i * TAU / 3.0), 2.6, c.y - 0.6 + 0.4 * sin(i * TAU / 3.0)), Vector3(0, -i * TAU / 3.0, 0)))
	k.cyl(0.09, 0.09, 0.1, 8, Color("8f9498"), MeshKit.T(Vector3(c.x, 2.63, c.y - 0.6)))
	k.cyl(0.015, 0.015, 0.35, 4, Color("8f9498"), MeshKit.T(Vector3(c.x, 2.82, c.y - 0.6)))

## العفش البتقيف قدامو (نفس الأماكن الفي _stuff)
static func _stuff_walls(D: DistrictBuilder, rank: int, hw: float, hd: float) -> void:
	var r := _room(hw, hd)
	var bed := bed_at(hw, hd)
	var bx := ROOM.x * 0.5 - T
	var put := func(x: float, z: float, w: float, d: float) -> void:
		var p := D._w(x, z)
		Collision.add_box(p.x, p.y, w * 0.5, d * 0.5, D._ry)
	put.call(bed.x, bed.y, 0.9, 1.9)
	if rank > 0: put.call(bed.x + 2.35, bed.y, 0.9, 1.9)
	else: put.call(bed.x + 1.2, bed.y - 0.75, 0.5, 0.45)
	put.call(r.x + bx - 0.3, r.y + 0.3, 0.56, 1.3)
	var vz := r.y + ROOM.y * 0.5 + VER * 0.5
	put.call(r.x + 1.75, vz + 0.35, 0.4, 0.4)
	for s: float in [0.0, 0.95]: put.call(r.x + 1.25 + s, vz - 0.6, 0.35, 0.35)
	var bp := D._w(-hw + 4.2, hd - 0.8)
	Collision.add_circle(bp.x, bp.y, 0.3)
	if rank == 0: return
	var c := r + Vector2(ROOM.x * 0.5 + HALL.x * 0.5 - T, 0)
	put.call(c.x - 0.2, c.y - ROOM.y * 0.5 + T + 0.38, 3.6, 0.7)
	put.call(c.x - HALL.x * 0.5 + T + 0.38, c.y + 0.35, 0.7, 2.4)
	put.call(c.x + 0.3, c.y + 0.3, 0.8, 0.4)
	put.call(c.x + HALL.x * 0.5 - T - 0.2, c.y - 0.75, 0.42, 1.2)

## لوحة «للبيع» على السور من برّه
static func _sign(h: Dictionary, root: Node3D, x: float, z: float) -> void:
	var s := board("للبيع", h["name"])
	s.position = Vector3(x, 1.45, z)
	s.set_meta("home", h["id"])
	s.add_to_group(Homes.GROUP)
	s.visible = not Homes.owned(h["id"])
	root.add_child(s)

## اللوحة نفسها. legs = واقفة على عمودين، ومكتوبة من الناحيتين (لوحات الجناين: core/groves.gd)
static func board(title: String, sub: String, legs := false) -> Node3D:
	var s := Node3D.new()
	var k := MeshKit.new(5)
	if legs: for x: float in [-0.95, 0.95]: k.box(Vector3(0.09, 2.3, 0.045), Color("6b4a2c"), MeshKit.T(Vector3(x, -0.62, 0)))
	k.box(Vector3(2.1, 1.0, 0.05), Color("f0ead8"))
	k.box(Vector3(2.2, 0.08, 0.07), Color("a8402c"), MeshKit.T(Vector3(0, 0.5, 0))); k.box(Vector3(2.2, 0.08, 0.07), Color("a8402c"), MeshKit.T(Vector3(0, -0.5, 0)))
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(); mi.material_override = Looks.surface(); mi.visibility_range_end = 140.0
	s.add_child(mi)
	for back: bool in ([false, true] if legs else [false]):
		for q: Array in [[title, 0.16, 0.0065 if title.length() < 8 else (0.0058 if legs else 0.0048), "6e1408" if legs else "a8402c"], [sub, -0.24, 0.0033, "2a1c12" if legs else "3a2c20"]]:
			var lb := Label3D.new()
			lb.text = q[0]; lb.font = WorldBuilder.ui_font(); lb.font_size = 72; lb.pixel_size = q[2]
			lb.modulate = Color(q[3]); lb.outline_size = 5 if legs else 0; lb.outline_modulate = Color(q[3]); lb.shaded = true; lb.double_sided = false
			lb.position = Vector3(0, q[1], -0.035 if back else 0.035)
			if back: lb.rotation.y = PI
			lb.visibility_range_end = 70.0
			s.add_child(lb)
	return s
