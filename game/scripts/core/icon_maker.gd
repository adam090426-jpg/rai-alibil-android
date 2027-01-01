extends Node
## ظلال بيضا للأزرار من مجسمات اللعبة نفسها (جمل، موتر، جري، قفز) → assets/ui/icons/*.png
## godot --path game res://scripts/core/icon_maker.tscn -- --icons

## وشوش الشخصيات للركن الفوق شمال: … -- --faces  (بتصوّر مجسمات اللعبة وبتكتب assets/ui/faces.png، بترتيب FACE_AT)
const FACE := 160
const FACE_AT := {"shepherd": [Vector2(-0.006, 1.775), 0.335, UiKit.BROWN], "young_man": [Vector2(0.0066, 1.6666), 0.29, UiKit.CLAY], "amna": [Vector2(0.0, 0.05), 0.35, UiKit.LEAF], "bashir": [Vector2(0.004, 0.042), 0.29, UiKit.FILL]}      # نص الوش (ناس الفريق: من عضمة الراس)، والارتفاع بالمتر، والخلفية
func _faces() -> void:
	var out := Image.create(FACE * FACE_AT.size(), FACE, false, Image.FORMAT_RGBA8)
	for i in FACE_AT.size():
		var id: String = FACE_AT.keys()[i]
		var vp := SubViewport.new()
		vp.size = Vector2i(FACE, FACE) * 4; vp.transparent_bg = true; vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var we := WorldEnvironment.new(); var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color("c8b8a8"); e.ambient_light_energy = 0.75; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		we.environment = e; vp.add_child(we)
		for l: Array in [[Vector3(-0.65, 0.75, 0), "ffe0b0", 1.5], [Vector3(-0.2, -2.3, 0), "ff9a50", 0.7]]:
			var s := DirectionalLight3D.new(); s.rotation = l[0]; s.light_color = Color(str(l[1])); s.light_energy = l[2]; vp.add_child(s)
		var folk := FolkModel.GLBS.has(id)
		var n: Node3D = FolkModel.new(id) if folk else (Player.herder() if id == "shepherd" else YoungManModel.new())
		vp.add_child(n)
		for q in 10: n.animate(0.1, 0.0)
		n.rotation.y = -0.42
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): m.visibility_range_begin = 0.0; m.visibility_range_end = 0.0
		var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = FACE_AT[id][1]
		vp.add_child(cam)
		var at: Vector2 = FACE_AT[id][0]
		cam.position = Vector3(at.x, at.y, 2.0)
		for q in 10: await get_tree().process_frame
		if folk:
			var hb := (n as FolkModel).skel.find_bone("head")
			var h: Vector3 = ((n as FolkModel).skel.global_transform * (n as FolkModel).skel.get_bone_global_pose(hb)).origin
			cam.position = Vector3(h.x + at.x, h.y + at.y, h.z + 2.0)
			for q in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
		var bg := Image.create(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8); bg.fill(FACE_AT[id][2])
		bg.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i.ZERO)
		bg.resize(FACE, FACE, Image.INTERPOLATE_LANCZOS)
		for y in FACE: for x in FACE:
			var c := bg.get_pixel(x, y)
			c.a = clampf(FACE * 0.5 - Vector2(x + 0.5 - FACE * 0.5, y + 0.5 - FACE * 0.5).length(), 0.0, 1.0)
			bg.set_pixel(x, y, c)
		out.blit_rect(bg, Rect2i(0, 0, FACE, FACE), Vector2i(i * FACE, 0))
		vp.queue_free()
	out.save_png("res://assets/ui/faces.png")
	print("faces ", out.get_size())

## صورة الراعي في كرت الاختيار: … -- --portrait  (assets/ui/portrait_shepherd.png)
func _portrait() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(1536, 1536); vp.transparent_bg = true; vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c8b8a8"); e.ambient_light_energy = 0.75; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e; vp.add_child(we)
	for l: Array in [[Vector3(-0.65, 0.75, 0), "ffe0b0", 1.5], [Vector3(-0.2, -2.3, 0), "ff9a50", 0.7]]:
		var d := DirectionalLight3D.new(); d.rotation = l[0]; d.light_color = Color(str(l[1])); d.light_energy = l[2]; vp.add_child(d)
	var n := Player.herder(); vp.add_child(n); n.rotation.y = -0.42
	for q in 10: n.animate(0.1, 0.0)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 0.80; vp.add_child(cam); cam.position = Vector3(0.0, 1.60, 2.0)
	for q in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im.resize(384, 384, Image.INTERPOLATE_LANCZOS)
	im.save_png("res://assets/ui/portrait_shepherd.png"); print("portrait ", im.get_size())

## وبعدها الصورة الواحدة: --headless … -- --atlas  (بتقرا assets/ui/icons/* وبتكتب assets/ui/icons.png)
func _atlas() -> void:
	var rows := ceili(RoundBtn.NAMES.size() / float(RoundBtn.COLS))
	var out := Image.create(RoundBtn.COLS * RoundBtn.CELL, 272 + rows * RoundBtn.CELL, false, Image.FORMAT_RGBA8)
	out.fill(Color(1, 1, 1, 0))
	var svg := func(body: String) -> Image:
		var im := Image.new()
		im.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256">%s</svg>' % body)
		im.convert(Image.FORMAT_RGBA8)
		return im
	out.blend_rect(svg.call('<circle cx="128" cy="128" r="127" fill="#fff"/>'), Rect2i(0, 0, 256, 256), Vector2i(RoundBtn.DISC.position))
	out.blend_rect(svg.call('<circle cx="128" cy="128" r="124.500" fill="none" stroke="#fff" stroke-width="5"/>'), Rect2i(0, 0, 256, 256), Vector2i(RoundBtn.RING.position))
	for n: String in RoundBtn.NAMES:
		var im := Image.new()
		var at := "res://assets/ui/icons/" + n
		if FileAccess.file_exists(at + ".svg"): im.load_svg_from_string(FileAccess.get_file_as_string(at + ".svg"))
		else: im.load_png_from_buffer(FileAccess.get_file_as_bytes(at + ".png"))
		im.convert(Image.FORMAT_RGBA8)
		out.blend_rect(im, Rect2i(0, 0, 128, 128), Vector2i(RoundBtn.cell(n).position))
	out.convert(Image.FORMAT_LA8)              # بيضا كلها: نص الذاكرة
	out.save_png(RoundBtn.ATLAS_PATH)
	print("atlas ", out.get_size())

func _ready() -> void:
	if DebugShot.args.has("atlas"): _atlas(); get_tree().quit(); return
	if DebugShot.args.has("portrait"): await _portrait(); get_tree().quit(); return
	if DebugShot.args.has("faces"): await _faces(); get_tree().quit(); return
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 512); vp.transparent_bg = true; vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	for job: Array in [["camel", "", 0.0], ["moto", "", 0.0], ["run", "Run", float(DebugShot.args.get("run", "0.42"))], ["jump", "Air", 0.4]]:
		var n: Node3D
		match job[0]:
			"camel": n = BishariCamel.new(1, "White", "BigHump")
			"moto": n = Motorbike.new(Herd.new())
			_: n = YoungManModel.new()
		vp.add_child(n)
		n.rotation.y = PI / 2
		if n is YoungManModel:
			var ap: AnimationPlayer = n.ap
			ap.play(job[1]); ap.seek(job[2] * ap.get_animation(job[1]).length, true); ap.pause()
		if n is Motorbike: n.set_process(false)
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			m.material_override = white
			m.visibility_range_begin = 0.0; m.visibility_range_end = 0.0
			if m.name.contains("LOD1") or m.name.contains("LOD2") or m.name.contains("Fur") or m.name.contains("Saddle"): m.visible = false
			if m.get_parent() is MotoPuffs or m is MotoPuffs or m.name.contains("Lamp"): m.visible = false
		for c in n.find_children("*", "", true, false): if c is MultiMeshInstance3D or c is Light3D or c is CPUParticles3D or c is GPUParticles3D: c.visible = false
		cam.size = 3.6
		cam.position = Vector3(0, 1.2, 8)
		for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		for y in im.get_height(): for x in im.get_width(): im.set_pixel(x, y, Color(1, 1, 1, im.get_pixel(x, y).a))
		var r := im.get_used_rect()
		var side := maxi(r.size.x, r.size.y) + 12
		var sq := Image.create(side, side, false, Image.FORMAT_RGBA8)
		sq.fill(Color(1, 1, 1, 0))
		sq.blit_rect(im, r, (Vector2i(side, side) - r.size) / 2)
		sq.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		if job[0] == "jump":                       # سهم لفوق جنبو، عشان ما يتلخبط مع الجري
			var a := Image.new()
			a.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128"><path fill="#fff" d="M104 14L126 44H113V84H95V44H82Z"/></svg>')
			a.convert(Image.FORMAT_RGBA8)
			var m := Image.create(128, 128, false, Image.FORMAT_RGBA8); m.fill(Color(1, 1, 1, 0))
			m.blend_rect(sq, Rect2i(0, 0, 128, 128), Vector2i(-18, 0)); m.blend_rect(a, Rect2i(0, 0, 128, 128), Vector2i.ZERO)
			sq = m
		sq.save_png("res://assets/ui/icons/%s.png" % job[0])
		print(job[0], " ", r)
		n.queue_free()
		await get_tree().process_frame
	get_tree().quit()
