extends "res://scripts/core/gen_traffic_tool.gd"
## وسايل المدينة: بيقرا art/vehicles/city/export/*.bin (من vehicles.py في بلندر) وبيحفظهم مجسمات للعبة،
## وبيخبز سواقين قاعدين (rein = كارو، wheel = عربية) وركاب.
##   godot --path game res://scripts/core/gen_city_tool.tscn -- --citytool --mobile          (--only=models أو riders أو people)
## صور:  … -- --citytool --mobile --view=C:/temp/v [--kind=lorry]
const POSES := {      # بالنسبة لمكان القعدة: الإيدين والرجلين (شمال، والتاني عكسو)
	"rein": [Vector3(0.11, 0.24, 0.40), Vector3(0.14, -0.50, 0.40)],
	"tuk": [Vector3(0.32, 0.33, 0.44), Vector3(0.15, -0.25, 0.42)],
	"wheel": [Vector3(0.17, 0.34, 0.47), Vector3(0.13, -0.38, 0.55)]}

func _ready() -> void:
	if DebugShot.args.has("view"): await _view(str(DebugShot.args["view"])); get_tree().quit(); return
	var only := str(DebugShot.args.get("only", ""))
	if only in ["", "models"]: _models()
	if only in ["", "people"]: _people()
	if only in ["", "riders"]: await _drivers()
	get_tree().quit()

func _models() -> void:
	var dir := ProjectSettings.globalize_path("res://").path_join("../art/vehicles/city/export")
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".bin") or not str(DebugShot.args.get("file", "")) in f: continue      # --file=mango: الجديدة بس
		var d := FileAccess.get_file_as_bytes(dir.path_join(f)).to_float32_array()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in d.size() / 12:
			var o := i / 3 * 36 + (2 - i % 3) * 12      # بلندر عكس عقارب الساعة، و Godot معاها
			st.set_normal(Vector3(d[o + 3], d[o + 4], d[o + 5]))
			st.set_color(Color(d[o + 6], d[o + 7], d[o + 8], d[o + 9]))
			st.set_uv2(Vector2(d[o + 10], d[o + 11]))
			st.add_vertex(Vector3(d[o], d[o + 1], d[o + 2]))
		st.index()
		_save(st.commit(), "city_" + f.get_basename())

## سواق قاعد: نفس قعدة الموتر (MotoPose)، بس بمكان تاني للإيدين والرجلين
func _drivers() -> void:
	var bike := Motorbike.new(null)
	add_child(bike)
	bike.set_process(false)
	await get_tree().process_frame
	bike.transform = Transform3D.IDENTITY
	var seat := bike.seat_position()
	for pose: String in POSES:
		for i in 2:
			var m := Vector3(1 if i == 0 else -1, 1, 1)
			bike.grips[i].global_position = seat + POSES[pose][0] * m
			bike.pegs[i].global_position = seat + POSES[pose][1] * m
		for who: Array in [["young", YoungManModel.new()], ["herder", ShepherdModel.new()]]:
			_shift = seat; _crown = 0.09
			await _rider(bike, who[0], who[1], "driver_%s_" % pose)
	bike.queue_free()

## ناس قاعدين فوق البضاعة أو في الكنبة: [موديل، مكان، لفّة، لون]
const CROWDS := {
	"lorry": [["manSit", Vector3(-0.45, 2.72, -0.9), 0.4, 0], ["manSit", Vector3(0.45, 2.70, -1.5), 1.4, 3], ["womanSit", Vector3(-0.35, 2.72, -2.3), 2.6, 1], ["manSit", Vector3(0.4, 2.72, -0.35), 0.0, 5]],
	"daffar": [["manSit", Vector3(-0.4, 1.90, -0.6), 0.5, 2], ["manSit", Vector3(0.4, 1.90, -1.5), 2.2, 6]],
	"rickshaw": [["womanSit", Vector3(-0.23, 0.54, -0.80), 0.12, 3], ["manSit", Vector3(0.23, 0.52, -0.82), -0.12, 1]],
	"trike": [["manSit", Vector3(0.05, 1.10, -1.35), 0.2, 4]],
	"karo": [["manSit", Vector3(-0.1, 1.18, -1.1), 0.35, 5]]}
func _people() -> void:
	for n: String in CROWDS:
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array(); arr[Mesh.ARRAY_NORMAL] = PackedVector3Array(); arr[Mesh.ARRAY_COLOR] = PackedColorArray(); arr[Mesh.ARRAY_INDEX] = PackedInt32Array()
		for p: Array in CROWDS[n]:
			var src := People.simple(p[0]).surface_get_arrays(0)
			var pal: Array = People.ROBES if str(p[0]).begins_with("man") else People.TOBES
			var cloth := Color(str(pal[p[3]]))
			var t := Transform3D(Basis(Vector3.UP, p[2]).scaled(Vector3.ONE * (0.88 if n == "rickshaw" else 0.94)), p[1])
			var base: int = arr[Mesh.ARRAY_VERTEX].size()
			var count: int = src[Mesh.ARRAY_VERTEX].size()
			for i in count:
				arr[Mesh.ARRAY_VERTEX].append(t * src[Mesh.ARRAY_VERTEX][i]); arr[Mesh.ARRAY_NORMAL].append(t.basis * src[Mesh.ARRAY_NORMAL][i])
				var c: Color = src[Mesh.ARRAY_COLOR][i]
				arr[Mesh.ARRAY_COLOR].append(Color(c.r * cloth.r, c.g * cloth.g, c.b * cloth.b, c.a))
			if src[Mesh.ARRAY_INDEX] == null: for i in count: arr[Mesh.ARRAY_INDEX].append(base + i)
			else: for i: int in src[Mesh.ARRAY_INDEX]: arr[Mesh.ARRAY_INDEX].append(base + i)
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_save(m, "crowd_" + n)

# ------------------------------------------------------------------ صور المراجعة
func _view(out: String) -> void:
	var e := WorldEnvironment.new(); e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color("a9b9c9")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color("cfd6e0"); e.environment.ambient_light_energy = 0.55
	add_child(e)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.85, 0.7, 0); sun.shadow_enabled = true; sun.light_energy = 1.2; add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color("a98a66"); g.material_override = gm; add_child(g)
	var cam := Camera3D.new(); cam.fov = 38; add_child(cam)
	for kind: String in TrafficCar.KINDS:
		if DebugShot.args.has("kind") and not str(DebugShot.args["kind"]) in kind: continue
		var a: Array[TrafficCar] = []
		for i in 3:
			var c := TrafficCar.new(i * 13 + 4, kind)
			add_child(c); a.append(c)
			var far := c._far[0].mesh.get_aabb().size.z
			c.position = Vector3(0 if i < 2 else 0.0, 0, 0) + [Vector3(-far * 0.55, 0, 0), Vector3(far * 0.62, 0, 0.0), Vector3(0, 0, -far * 1.25)][i]
			c.rotation.y = [0.65, 0.65 + PI, PI / 2][i]
			if i == 2:
				for m in c._near: m.visible = false
				for m in c._far: m.visibility_range_begin = 0.0
			c.line = PackedVector2Array([Vector2.ZERO, Vector2(0, 50), Vector2(0, 90)]); c.cum = PackedFloat32Array([0, 50, 90])
			c.v = 2.0; c._spin = 0.8
			for q in 20: c._anim(0.05, 0.0)
		var l := a[0]._far[0].mesh.get_aabb().size.z
		cam.look_at_from_position(Vector3(0, l * 0.75 + 0.6, l * 1.75 + 2.2), Vector3(0, 0.75, -l * 0.2))
		for i in 8: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, kind])
		for c in a: c.free()
