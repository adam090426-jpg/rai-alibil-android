# بيحوّل شجر Blender (art/nature/scripts/trees.py) لملفات .res في assets/nature:
#   godot --headless --path game --script res://scripts/core/gen_nature_tool.gd -- <فولدر nature_meshes> [أسماء بس: heglig_hi,heglig_lo]
extends SceneTree
func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/nature_meshes.json"))
	var f := FileAccess.get_file_as_bytes(dir + "/nature_meshes.bin").to_float32_array()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/nature"))
	var only := OS.get_cmdline_user_args()[1].split(",") if OS.get_cmdline_user_args().size() > 1 else PackedStringArray()
	for k: String in info:
		if not only.is_empty() and not k in only: continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var o := int(info[k]["off"])
		for i in int(info[k]["count"]):
			var a := o + i * 11
			st.set_normal(Vector3(f[a + 3], f[a + 4], f[a + 5]))
			st.set_color(Color(f[a + 6], f[a + 7], f[a + 8]))
			st.set_uv(Vector2(f[a + 9], f[a + 10]))
			st.add_vertex(Vector3(f[a], f[a + 1], f[a + 2]))
		st.index()
		var m := st.commit()
		m.resource_name = k
		ResourceSaver.save(m, "res://assets/nature/%s.res" % k, ResourceSaver.FLAG_COMPRESS)
		print("NATURE ", k, " tris ", int(info[k]["count"]) / 3)
	quit()
