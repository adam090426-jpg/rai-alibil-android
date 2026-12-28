extends Node
## قياس الذاكرة: وين مشت؟ (الصور، المجسمات، العناصر) في البداية وبعد لفة في المدينة.
##   godot --path game --resolution 1280x720 res://scripts/core/mem_test.tscn -- --mobile --tier=0 --memtest [--top=25] [--laps=1]
const LOOP := [Vector2(-916, 1500), Vector2(-1212, 2320), Vector2(300, 2150), Vector2(-250, 700), Vector2(244, -820), Vector2(-1100, -500), Vector2(-1900, 300)]

func _mb(b: float) -> String: return "%.1f" % (b / 1048576.0)

func report(name: String, top := 0) -> void:
	print("MEM %-22s ram %s (peak %s)  textures %s  meshes %s  objects %d nodes %d resources %d" % [name, _mb(OS.get_static_memory_usage()), _mb(OS.get_static_memory_peak_usage()),
		_mb(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)), _mb(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)),
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
	if top == 0: return
	_tex.clear(); _mesh.clear(); _seen.clear()
	_walk(get_tree().root, "")
	_files("res://assets"); _files("res://data")
	var l := _tex.values()
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var sum := 0
	for d: Array in l: sum += int(d[0])
	print("  textures found: %d, %s MB" % [l.size(), _mb(sum)])
	for d: Array in l.slice(0, top): print("  T %6s MB  %s" % [_mb(d[0]), d[1]])
	var m := _mesh.values()
	m.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	sum = 0
	for d: Array in m: sum += int(d[0])
	print("  meshes found: %d, about %s MB" % [m.size(), _mb(sum)])
	for d: Array in m.slice(0, top): print("  M %6s MB  %s" % [_mb(d[0]), d[1]])

var _tex := {}
var _mesh := {}
var _seen := {}
func _add_tex(t: Texture2D, who: String) -> void:
	if t is ViewportTexture or _tex.has(t.get_rid()): return
	var i := t.get_image()
	if i: _tex[t.get_rid()] = [i.get_data_size(), "%dx%d f%d mip%d  %s  %s" % [i.get_width(), i.get_height(), i.get_format(), int(i.has_mipmaps()), t.resource_path, who]]
func _res(r: Resource, who: String) -> void:
	if r == null or _seen.has(r.get_instance_id()): return
	_seen[r.get_instance_id()] = 1
	if r is Texture2D: _add_tex(r, who); return
	if r is ShaderMaterial and r.shader:
		for u: Dictionary in r.shader.get_shader_uniform_list():
			var v: Variant = r.get_shader_parameter(u["name"])
			if v is Texture2D: _add_tex(v, who)
	if r is ArrayMesh:
		var b := 0
		for k in r.get_surface_count(): b += r.surface_get_array_len(k) * 32 + maxi(r.surface_get_array_index_len(k), 0) * 2; _res(r.surface_get_material(k), who)
		_mesh[r.get_instance_id()] = [b, "%s %s" % [r.resource_path, who]]
	elif r is MultiMesh:
		_mesh[r.get_instance_id()] = [r.instance_count * (12 + (4 if r.use_colors else 0) + (4 if r.use_custom_data else 0)) * 4, "multimesh %d %s" % [r.instance_count, who]]
		_res(r.mesh, who)
	elif r is BaseMaterial3D:
		for p: Dictionary in r.get_property_list():
			if p["type"] == TYPE_OBJECT and p["name"].ends_with("_texture") and r.get(p["name"]) is Texture2D: _add_tex(r.get(p["name"]), who)
	if r is Material: _res(r.next_pass, who)
func _walk(n: Node, path: String) -> void:
	var p := (path + "/" + String(n.name)).right(70)
	if n is GeometryInstance3D: _res(n.material_override, p); _res(n.material_overlay, p)
	if n is MeshInstance3D:
		_res(n.mesh, p)
		for k in n.get_surface_override_material_count(): _res(n.get_surface_override_material(k), p)
	if n is MultiMeshInstance3D: _res(n.multimesh, p)
	if n is TextureRect: _res(n.texture, p)
	for c in n.get_children(true): _walk(c, p)
func _files(d: String) -> void:
	for x in DirAccess.get_directories_at(d): _files(d + "/" + x)
	for x in DirAccess.get_files_at(d):
		var p := d + "/" + x
		if x.get_extension() in ["png", "jpg", "webp", "exr", "res", "tres"] and ResourceLoader.has_cached(p): _res(load(p), "cached file")

func _ready() -> void:
	report("empty")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	main.hud.start_game()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 30: await get_tree().process_frame
	report("start", int(DebugShot.args.get("top", "25")))
	var pl: Player = main.player
	for lap in int(DebugShot.args.get("laps", "1")):
		for p: Vector2 in LOOP:
			main.world.load_around(p); pl.place_at(p.x, p.y)
			for i in 90: await get_tree().process_frame
			report("lap %d %s" % [lap, p])
	report("end", int(DebugShot.args.get("top", "25")))
	print("MEMTEST DONE"); get_tree().quit()
