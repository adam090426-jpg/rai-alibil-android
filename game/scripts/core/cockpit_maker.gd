extends SceneTree
## مقصورة عربية اللاعب من جوه (actors/cockpit.gd). بتطلّع في assets/vehicles/cockpit:
##   shell_cruiser/shell_buffalo.res = مجسم العربية ذاتو من غير الدركسون الملحوم والمراية، dash.res = الطبلون، wheel.res = الدركسون براهو، dials.png = وش العدادات
## godot --path game -s res://scripts/core/cockpit_maker.gd        (محتاج نافذة عشان الأرقام تترسم)

const OUT := "res://assets/vehicles/cockpit"
const DARK := Color("8b8378")
const TAN := Color("cdbfa4")
const TAN2 := Color("b0a287")
const BLACK := Color("5c5752")

func _initialize() -> void: _go.call_deferred()

func _go() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for k: String in ["cruiser", "buffalo"]: _save(_shell((load("res://assets/vehicles/traffic/city_%s_hero.res" % k) as ArrayMesh).surface_get_arrays(0), k), "shell_" + k)
	_save(_kit(_wheel(), 0.25), "wheel")
	_save(_kit(_dash(), 0.12), "dash")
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

## ألوان MeshKit → شادر العربيات: a = 0 (ما بياخد لون العربية)، UV2.y = اللمعة
func _kit(k: MeshKit, gloss: float) -> ArrayMesh:
	var a := k.commit().surface_get_arrays(0)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: Variant = a[Mesh.ARRAY_INDEX]
	for t in (idx.size() if idx != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()):
		var i: int = idx[t] if idx != null else t
		var c: Color = a[Mesh.ARRAY_COLOR][i]; c.a = 0.0
		st.set_normal(a[Mesh.ARRAY_NORMAL][i]); st.set_color(c); st.set_uv2(Vector2(0, gloss)); st.add_vertex(a[Mesh.ARRAY_VERTEX][i])
	st.index()
	return st.commit()

## الدركسون: x = شمال العربية، y = لفوق، z = بعيد من السواق. نفس نص القطر البتمسكو اليدين (car._hands)
func _wheel() -> MeshKit:
	var k := MeshKit.new(3)
	k.torus(0.185, 0.0145, BLACK, MeshKit.T(Vector3.ZERO, Vector3(PI / 2, 0, 0)), 30, 8)
	k.lathe([Vector2(0.0, -0.034), Vector2(0.038, -0.030), Vector2(0.056, -0.012), Vector2(0.056, 0.02), Vector2(0.03, 0.05)], 16, DARK, MeshKit.T(Vector3.ZERO, Vector3(PI / 2, 0, 0)))
	k.box(Vector3(0.05, 0.026, 0.006), TAN2, MeshKit.T(Vector3(0, 0, -0.033)))
	for a: float in [0.2, PI - 0.2, -PI / 2]:
		k.box(Vector3(0.14, 0.026, 0.012), DARK, Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * 0.115))
	return k

func _dash() -> MeshKit:
	var k := MeshKit.new(4)
	# فوق: مسطّح غامق عشان ما يعكس في القزاز، من تحت القزاز لحد السواق
	k.box(Vector3(1.50, 0.035, 0.37), DARK, MeshKit.T(Vector3(0, 1.205, 0.820), Vector3(-0.07, 0, 0)))
	k.cyl(0.026, 0.026, 1.50, 10, DARK, MeshKit.T(Vector3(0, 1.180, 0.625), Vector3(0, 0, PI / 2)))
	# الوش
	k.box(Vector3(1.49, 0.24, 0.05), TAN, MeshKit.T(Vector3(0, 1.065, 0.635), Vector3(-0.10, 0, 0)))
	k.box(Vector3(1.49, 0.05, 0.09), TAN2, MeshKit.T(Vector3(0, 0.945, 0.640)))
	# علبة العدادات قدام السواق: واطية تحت خط الشارع، والوش بيتقري من جوه الدركسون. سقفها طالع شوية عشان الضل
	k.box(Vector3(0.42, 0.016, 0.10), BLACK, MeshKit.T(Vector3(0.36, 1.336, 0.655), Vector3(-0.10, 0, 0)))
	for x: float in [-0.200, 0.200]: k.box(Vector3(0.016, 0.19, 0.13), BLACK, MeshKit.T(Vector3(0.36 + x, 1.245, 0.635), Vector3(-0.16, 0, 0)))
	k.box(Vector3(0.40, 0.19, 0.03), BLACK, Transform3D(CockpitPlan.facing((CockpitPlan.EYE - CockpitPlan.DIALS).normalized()), CockpitPlan.DIALS).translated_local(Vector3(0, 0, 0.018)))
	# عمود الدركسون
	var ax := Vector3(0, 0.51, -0.86)
	k.cyl(0.032, 0.040, 0.20, 10, BLACK, Transform3D(Basis(Quaternion(Vector3.UP, ax.normalized())), Vector3(0.36, 1.20, 0.44) - ax * 0.135))
	for s: float in [-1.0, 1.0]: k.cyl(0.006, 0.008, 0.15, 6, BLACK, MeshKit.T(Vector3(0.36 + s * 0.095, 1.175, 0.515), Vector3(0, 0, s * 1.35)))
	# الهوا: 4 فتحات
	for x: float in [0.66, 0.09, -0.09, -0.66]:
		k.box(Vector3(0.13, 0.066, 0.012), BLACK, MeshKit.T(Vector3(x, 1.125, 0.602), Vector3(-0.10, 0, 0)))
		for i in 3: k.box(Vector3(0.118, 0.006, 0.010), TAN2, MeshKit.T(Vector3(x, 1.105 + i * 0.020, 0.596), Vector3(-0.55, 0, 0)))
	# الراديو ومفاتيح
	k.box(Vector3(0.21, 0.058, 0.012), BLACK, MeshKit.T(Vector3(0, 1.040, 0.606), Vector3(-0.10, 0, 0)))
	k.box(Vector3(0.10, 0.022, 0.008), Color("33403a"), MeshKit.T(Vector3(0, 1.047, 0.599), Vector3(-0.10, 0, 0)))
	for x: float in [-0.08, 0.08]: k.cyl(0.013, 0.013, 0.018, 10, TAN2, MeshKit.T(Vector3(x, 1.040, 0.594), Vector3(PI / 2, 0, 0)))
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

## الوش: شمال السرعة (0–240)، يمين لفات المكنة (0–7 آلاف). والأرقام 0–9 وحرف R في صف تحت للرقم الكبير
func _dials() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(1024, 640); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var c := Control.new(); c.size = Vector2(1024, 640); vp.add_child(c)
	var f := ThemeDB.fallback_font
	var white := Color("f3ead6")
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(0, 0, 1024, 640), Color("0d0c0b"))
		for i in 2:
			var o := Vector2(256 + i * 512, 216)
			c.draw_circle(o, 208, Color("1b1917"), true, -1.0, true)
			c.draw_arc(o, 206, 0, TAU, 96, Color("8d8069"), 5, true)
			var n := 24 if i == 0 else 14
			for t in n + 1:
				var a := lerpf(CockpitPlan.DIAL_A, CockpitPlan.DIAL_B, float(t) / n)
				var big := t % 4 == 0 if i == 0 else t % 2 == 0
				var hot := i == 1 and t >= 11
				c.draw_line(o + Vector2.from_angle(a) * (170 if big else 182), o + Vector2.from_angle(a) * 197, Color("d8432b") if hot else white, 7 if big else 4, true)
				if big:
					var s := str(t * 10) if i == 0 else str(t / 2)
					var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 42)
					c.draw_string(f, o + Vector2.from_angle(a) * 136 + Vector2(-w.x * 0.5, 15), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 42, Color("d8432b") if hot else white)
			var u := "km/h" if i == 0 else "x1000"
			c.draw_string(f, o + Vector2(-60, -52), u, HORIZONTAL_ALIGNMENT_CENTER, 120, 30, Color(white, 0.75))
		for t in 11: c.draw_string(f, Vector2(t * 93, 604), "0123456789R"[t], HORIZONTAL_ALIGNMENT_CENTER, 93, 150, Color.WHITE))
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.save_png(OUT + "/dials.png")
	print("dials ", im.get_size())
