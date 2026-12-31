extends SceneTree
## مقصورة عربية اللاعب من جوه (actors/cockpit.gd). بتطلّع في assets/vehicles/cockpit:
##   shell_cruiser/shell_buffalo.res = مجسم العربية ذاتو من غير الدركسون الملحوم والمراية، dash.res = الطبلون، wheel.res = الدركسون براهو،
##   dials.png = وش العدادات، trim.png = حبّة الجلد وعروق الخشب والغرز (shaders/cockpit_trim.gdshader)
## godot --path game -s res://scripts/core/cockpit_maker.gd        (محتاج نافذة عشان الأرقام تترسم). -- --look = الطبلون والدركسون والوش بس

const OUT := "res://assets/vehicles/cockpit"
## الطبلون الأسود (الرسمة art/ui/design/inside.jpg): جلد أسود بخياطة رملية، وشريط خشب بين خطين دهب.
## الخامات: [اللون، الخشونة، المعدن، النوع]. النوع: 0 سادة، 1 جلد، 2 خشب، 3 خياطة. MeshKit بيشيل رقم الخامة في مكان اللون.
const MATS := [
	["4a4542", 0.58, 0.0, 0],      # بلاستيك أسود
	["5e5a57", 0.60, 0.0, 1],      # جلد فوق
	["736e6a", 0.60, 0.0, 1],      # جلد الوش
	["6e6964", 0.46, 0.0, 1],      # جلد الدركسون
	["a07855", 0.26, 0.0, 2],      # خشب
	["efd39a", 0.34, 0.50, 0],     # خط دهبي
	["edc679", 0.28, 0.62, 0],     # إطار العدادات وشعار الدركسون
	["e6c27c", 0.80, 0.0, 3],      # غرز فوق
	["dcb970", 0.80, 0.0, 3],      # غرز الوش
	["33403a", 0.35, 0.0, 0],      # شاشة الراديو
	["6b6560", 0.45, 0.0, 0],      # مفاتيح
]
static func _m(i: int) -> Color: return Color8(i, 0, 0)
static var BLACK := _m(0)
static var TOP := _m(1)
static var FACE := _m(2)
static var RIM := _m(3)
static var WOOD := _m(4)
static var LINE := _m(5)
static var GOLD := _m(6)
static var SEW_TOP := _m(7)
static var SEW_FACE := _m(8)
static var GLASS := _m(9)
static var KEY := _m(10)
const CELLS := 24                      # حبّات الجلد في الصورة
const STITCH := 8                      # الغرز في الصورة
const RING := Vector2(9.0, 0.75)       # تكرار الجلد حوالين الدركسون، وحوالين ماسورتو
const SEW := 0.008                     # عرض شريط الخياطة
const WOOD_Y := Vector2(1.098, 1.152)
const SEW_Z := 0.668
const SEW_Y := 0.988

func _initialize() -> void: _go.call_deferred()

func _go() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	if not OS.get_cmdline_user_args().has("--look"): for k: String in ["cruiser", "buffalo"]: _save(_shell((load("res://assets/vehicles/traffic/city_%s_hero.res" % k) as ArrayMesh).surface_get_arrays(0), k), "shell_" + k)
	_save(_kit(_wheel(), true), "wheel")
	_save(_kit(_dash()), "dash")
	_trim()
	if DisplayServer.get_name() != "headless": await _dials()
	quit()

func _save(m: ArrayMesh, n: String) -> void:
	ResourceSaver.save(m, "%s/%s.res" % [OUT, n], ResourceSaver.FLAG_COMPRESS)
	print(n, " ", (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, " tris")

## القطع الملحومة البنبدّلها: الدركسون وعمودو، الطبلون القديم وعلبة عداداتو، والمراية الجوه
func _shell(a: Array, kind: String) -> ArrayMesh:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var key := {}
	var up := PackedInt32Array(); up.resize(v.size())
	for i in v.size():
		var k := Vector3i((v[i] * 4000.0).round())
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
	var gone := {}
	for r: int in box:
		var b: AABB = box[r]
		var steer := b.position.x > 0.14 and b.end.x < 0.58 and b.position.z > 0.30 and b.end.z < 0.80 and b.position.y > 0.95 and b.end.y < 1.45
		var mirror := absf(b.get_center().x) < 0.05 and b.position.y > 1.70 and b.end.y < 1.86 and b.position.z > 0.5 and b.end.z < 0.7
		var pad := b.size.x > 0.9 and b.position.y > 1.0 and b.end.y < 1.27 and b.position.z > 0.45 and b.end.z < 1.05      # الطبلون القديم الواطي
		if steer or mirror or pad: gone[r] = true; print("  ", kind, " drops ", b)
	var out := PackedInt32Array()
	for t in range(0, ix.size(), 3): if not gone.has(root.call(ix[t])): out.append_array([ix[t], ix[t + 1], ix[t + 2]])
	a[Mesh.ARRAY_INDEX] = out
	var st := SurfaceTool.new()
	st.create_from_arrays(a); st.optimize_indices_for_cache()
	return st.commit()

## أرقام الخامات في MeshKit → اللون والخشونة والنوع ومكان الصورة على كل مثلث (شادر cockpit_trim)
func _kit(k: MeshKit, ring := false) -> ArrayMesh:
	var a := k.commit().surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, pos.size(), 3):
		var id := roundi(col[t].r * 255.0)
		var m: Array = MATS[id]
		var face := (pos[t + 1] - pos[t]).cross(pos[t + 2] - pos[t]).abs()
		var uv: Array[Vector2] = []
		for i in 3: uv.append(_uv(pos[t + i], face, id, ring))
		if ring and id == 3: for i: int in [1, 2]: uv[i] -= ((uv[i] - uv[0]) / RING).round() * RING      # لفّة الدركسون بتقفل على نفسها
		var c := Color(str(m[0])); c.a = m[2]
		for i in 3:
			st.set_normal(nor[t + i]); st.set_color(c); st.set_uv(uv[i]); st.set_uv2(Vector2(m[3], m[1])); st.add_vertex(pos[t + i])
	st.index()
	return st.commit()

func _uv(p: Vector3, face: Vector3, id: int, ring: bool) -> Vector2:
	if id == 3 and ring: return Vector2(atan2(p.y, p.x), atan2(p.z, Vector2(p.x, p.y).length() - 0.185)) / TAU * RING
	match int(MATS[id][3]):
		2: return Vector2(p.x, (p.y - WOOD_Y.x) / 0.067)
		3: return Vector2(p.x * 70.0 / STITCH, ((p.z - SEW_Z) if id == 7 else (p.y - SEW_Y)) / SEW * 0.07 + 0.5)
	return (Vector2(p.x, p.z) if face.y > face.x and face.y > face.z else (Vector2(p.z, p.y) if face.x > face.z else Vector2(p.x, p.y))) * 125.0 / CELLS

## الدركسون: x = شمال العربية، y = لفوق، z = بعيد من السواق. نفس نص القطر البتمسكو اليدين (car._hands)
func _wheel() -> MeshKit:
	var k := MeshKit.new(3)
	k.torus(0.185, 0.0145, RIM, MeshKit.T(Vector3.ZERO, Vector3(PI / 2, 0, 0)), 36, 8)
	k.lathe([Vector2(0.0, -0.034), Vector2(0.038, -0.030), Vector2(0.056, -0.012), Vector2(0.056, 0.02), Vector2(0.03, 0.05)], 16, BLACK, MeshKit.T(Vector3.ZERO, Vector3(PI / 2, 0, 0)))
	k.torus(0.036, 0.0016, GOLD, MeshKit.T(Vector3(0, 0, -0.0305), Vector3(PI / 2, 0, 0)), 24, 4)
	k.box(Vector3(0.024, 0.024, 0.006), GOLD, MeshKit.T(Vector3(0, 0, -0.033), Vector3(0, 0, PI / 4)))      # معيّن زي زينة الشاشات
	for a: float in [0.2, PI - 0.2, -PI / 2]:
		k.box(Vector3(0.14, 0.026, 0.012), BLACK, Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * 0.115))
	return k

func _dash() -> MeshKit:
	var k := MeshKit.new(4)
	# فوق: مسطّح غامق عشان ما يعكس في القزاز، من تحت القزاز لحد السواق
	var top := MeshKit.T(Vector3(0, 1.205, 0.820), Vector3(-0.07, 0, 0))
	k.box(Vector3(1.50, 0.035, 0.37), TOP, top)
	k.box(Vector3(1.49, 0.0008, SEW), SEW_TOP, top.translated_local(Vector3(0, 0.0178, SEW_Z - 0.820)))
	k.cyl(0.026, 0.026, 1.50, 10, TOP, MeshKit.T(Vector3(0, 1.180, 0.625), Vector3(0, 0, PI / 2)))
	# الوش: جلد، وشريط خشب بين خطين دهب، وخياطة تحتو
	var face := MeshKit.T(Vector3(0, 1.065, 0.635), Vector3(-0.10, 0, 0))
	k.box(Vector3(1.49, 0.24, 0.05), FACE, face)
	k.box(Vector3(1.488, WOOD_Y.y - WOOD_Y.x, 0.004), WOOD, face.translated_local(Vector3(0, (WOOD_Y.x + WOOD_Y.y) * 0.5 - 1.065, -0.026)))
	for y: float in [WOOD_Y.x, WOOD_Y.y]: k.box(Vector3(1.489, 0.0036, 0.007), LINE, face.translated_local(Vector3(0, y - 1.065, -0.0265)))
	k.box(Vector3(1.488, SEW, 0.0008), SEW_FACE, face.translated_local(Vector3(0, SEW_Y - 1.065, -0.0253)))
	k.box(Vector3(1.49, 0.05, 0.09), FACE, MeshKit.T(Vector3(0, 0.945, 0.640)))
	# علبة العدادات قدام السواق: واطية تحت خط الشارع، والوش بيتقري من جوه الدركسون. سقفها طالع شوية عشان الضل
	k.box(Vector3(0.42, 0.016, 0.10), BLACK, MeshKit.T(Vector3(0.36, 1.336, 0.655), Vector3(-0.10, 0, 0)))
	for x: float in [-0.200, 0.200]: k.box(Vector3(0.016, 0.19, 0.13), BLACK, MeshKit.T(Vector3(0.36 + x, 1.245, 0.635), Vector3(-0.16, 0, 0)))
	k.box(Vector3(0.40, 0.19, 0.03), BLACK, Transform3D(CockpitPlan.facing((CockpitPlan.EYE - CockpitPlan.DIALS).normalized()), CockpitPlan.DIALS).translated_local(Vector3(0, 0, 0.018)))
	# إطار دهبي حوالين كل عدّاد
	var dial := CockpitPlan.facing((CockpitPlan.EYE - CockpitPlan.DIALS).normalized())
	for s: float in [-1.0, 1.0]: k.torus(0.077, 0.0035, GOLD, Transform3D(dial * Basis(Vector3.RIGHT, PI / 2), CockpitPlan.DIALS + dial * Vector3(s * 0.093, 0.0, -0.002)), 40, 6)
	# عمود الدركسون
	var ax := Vector3(0, 0.51, -0.86)
	k.cyl(0.032, 0.040, 0.20, 10, BLACK, Transform3D(Basis(Quaternion(Vector3.UP, ax.normalized())), Vector3(0.36, 1.20, 0.44) - ax * 0.135))
	for s: float in [-1.0, 1.0]: k.cyl(0.006, 0.008, 0.15, 6, BLACK, MeshKit.T(Vector3(0.36 + s * 0.095, 1.175, 0.515), Vector3(0, 0, s * 1.35)))
	# الهوا: 4 فتحات
	for x: float in [0.66, 0.09, -0.09, -0.66]:
		k.box(Vector3(0.13, 0.066, 0.012), BLACK, MeshKit.T(Vector3(x, 1.125, 0.602), Vector3(-0.10, 0, 0)))
		for i in 3: k.box(Vector3(0.118, 0.006, 0.010), KEY, MeshKit.T(Vector3(x, 1.105 + i * 0.020, 0.596), Vector3(-0.55, 0, 0)))
	# الراديو ومفاتيح
	k.box(Vector3(0.21, 0.058, 0.012), BLACK, MeshKit.T(Vector3(0, 1.040, 0.606), Vector3(-0.10, 0, 0)))
	k.box(Vector3(0.10, 0.022, 0.008), GLASS, MeshKit.T(Vector3(0, 1.047, 0.599), Vector3(-0.10, 0, 0)))
	for x: float in [-0.08, 0.08]: k.cyl(0.013, 0.013, 0.018, 10, KEY, MeshKit.T(Vector3(x, 1.040, 0.594), Vector3(PI / 2, 0, 0)))
	for x: float in [-0.07, 0.0, 0.07]: k.cyl(0.017, 0.019, 0.020, 10, BLACK, MeshKit.T(Vector3(x, 0.985, 0.606), Vector3(PI / 2, 0, 0)))
	# درج الراكب، ومقبض يمسك فيهو
	k.box(Vector3(0.40, 0.004, 0.012), BLACK, MeshKit.T(Vector3(-0.43, 1.075, 0.604), Vector3(-0.10, 0, 0)))
	k.box(Vector3(0.40, 0.004, 0.012), BLACK, MeshKit.T(Vector3(-0.43, 0.965, 0.612), Vector3(-0.10, 0, 0)))
	k.box(Vector3(0.05, 0.016, 0.014), BLACK, MeshKit.T(Vector3(-0.43, 1.05, 0.598)))
	k.cyl(0.013, 0.013, 0.30, 8, BLACK, MeshKit.T(Vector3(-0.43, 1.215, 0.560), Vector3(0, 0, PI / 2)))
	for x: float in [-0.29, -0.57]: k.box(Vector3(0.022, 0.03, 0.05), BLACK, MeshKit.T(Vector3(x, 1.205, 0.580)))
	# المراية الجوه: الإطار بس، والقزازة في cockpit.gd
	k.box(Vector3(0.262, 0.078, 0.018), BLACK, Transform3D(CockpitPlan.mirror_basis(), CockpitPlan.MIRROR + CockpitPlan.mirror_basis().z * 0.011))
	k.cyl(0.007, 0.007, 0.11, 6, BLACK, MeshKit.T(CockpitPlan.MIRROR + Vector3(0, 0.060, 0.045), Vector3(0.7, 0, 0)))
	return k

## صورة صغيرة بتتكرّر: R حبّة الجلد (خط غامق بين الحبّات)، G عروق الخشب، B الغرز (متقطّعة على العرض، في نص الطول)
func _trim() -> void:
	var n := 256
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	var dots := PackedVector2Array()
	for i in CELLS * CELLS: dots.append(Vector2(rng.randf(), rng.randf()))
	var g := PackedFloat32Array()
	for i in 64 * 64: g.append(rng.randf())
	# ضوضاء ناعمة بتقفل على نفسها (per = الدورة)
	var vn := func(p: Vector2, per: Vector2i) -> float:
		var i := Vector2i(p.floor()); var f := p - p.floor(); f = f * f * (Vector2(3, 3) - 2.0 * f)
		var at := func(x: int, y: int) -> float: return g[posmod(y, per.y) * 64 + posmod(x, per.x)]
		return lerpf(lerpf(at.call(i.x, i.y), at.call(i.x + 1, i.y), f.x), lerpf(at.call(i.x, i.y + 1), at.call(i.x + 1, i.y + 1), f.x), f.y)
	var im := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5) / n
			var q := p * CELLS; var o := q.floor(); var a := 9.0; var b := 9.0
			for v in range(-1, 2): for u in range(-1, 2):
				var c := o + Vector2(u, v)
				var d := (c + dots[posmod(int(c.y), CELLS) * CELLS + posmod(int(c.x), CELLS)]).distance_to(q)
				if d < a: b = a; a = d
				elif d < b: b = d
			var skin := lerpf(0.0, 1.0, smoothstep(0.03, 0.36, b - a)) * lerpf(0.86, 1.0, vn.call(p * 6.0, Vector2i(6, 6)))
			var w: float = vn.call(Vector2(p.x * 5.0, p.y * 8.0 + 1.6 * vn.call(p * Vector2(9, 3), Vector2i(9, 3))), Vector2i(5, 8)) * 0.8 + vn.call(p * Vector2(40, 48), Vector2i(40, 48)) * 0.2
			var s := fposmod(p.x * STITCH, 1.0)
			var sew := smoothstep(0.0, 0.10, s) * (1.0 - smoothstep(0.52, 0.62, s)) * (1.0 - smoothstep(0.012, 0.026, absf(p.y - 0.5)))
			im.set_pixel(x, y, Color(skin, w, sew))
	im.save_png(OUT + "/trim.png")
	print("trim ", im.get_size())

## الوش: شمال السرعة (0–240)، يمين لفات المكنة (0–7 آلاف). والأرقام 0–9 وحرف R في صف تحت للرقم الكبير
func _dials() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(1024, 640); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var c := Control.new(); c.size = Vector2(1024, 640); vp.add_child(c)
	# الألوان والخط زي ui_kit.gd. (السكربت ده شغال براهو، والـ autoload ما بيتقري منو)
	var gold := Color("d9a441"); var sand := Color("fff3d6"); var dust := Color("e9c77b")
	var f := FontVariation.new()
	f.base_font = load("res://assets/fonts/NotoSansArabic.ttf"); f.fallbacks = [ThemeDB.fallback_font]
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(0, 0, 1024, 640), Color("0a0d14"))
		for i in 2:
			var o := Vector2(256 + i * 512, 216)
			c.draw_circle(o, 209, gold, true, -1.0, true)
			c.draw_circle(o, 200, Color("0b1526"), true, -1.0, true)
			c.draw_circle(o, 108, Color("14233d"), true, -1.0, true)
			var n := 24 if i == 0 else 14
			if i == 1: c.draw_arc(o, 186, lerpf(CockpitPlan.DIAL_A, CockpitPlan.DIAL_B, 11.0 / 14.0), CockpitPlan.DIAL_B, 32, Color("b3341d"), 16, true)      # لفات عالية شديد
			for t in n + 1:
				var a := lerpf(CockpitPlan.DIAL_A, CockpitPlan.DIAL_B, float(t) / n)
				var big := t % 4 == 0 if i == 0 else t % 2 == 0
				c.draw_line(o + Vector2.from_angle(a) * (164 if big else 180), o + Vector2.from_angle(a) * 194, sand if big else dust, 9 if big else 5, true)
				if big:
					var s := str(t * 10) if i == 0 else str(t / 2)
					var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 40)
					c.draw_string(f, o + Vector2.from_angle(a) * 134 + Vector2(-w.x * 0.5, 14), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, sand)
			c.draw_string(f, o + Vector2(-70, -46), "km/h" if i == 0 else "x1000", HORIZONTAL_ALIGNMENT_CENTER, 140, 28, Color("f4cc72"))
		for t in 11: c.draw_string(f, Vector2(t * 93, 604), "0123456789R"[t], HORIZONTAL_ALIGNMENT_CENTER, 93, 140, Color.WHITE))
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	im.resize(768, 480, Image.INTERPOLATE_LANCZOS)       # العدّاد في الشاشة 150–230 بكسل: ده بيكفي، وبصور مصغّرة (mipmaps) بيكون أنعم وأخف من الأول
	im.convert(Image.FORMAT_RGB8)
	im.save_png(OUT + "/dials.png")
	print("dials ", im.get_size())
