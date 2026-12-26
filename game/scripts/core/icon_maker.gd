extends Node
## ظلال بيضا للأزرار من مجسمات اللعبة نفسها (جمل، موتر، جري، قفز) → assets/ui/icons/*.png
## godot --path game res://scripts/core/icon_maker.tscn -- --icons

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
