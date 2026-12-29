# بيحوّل زهر وثمار الجناين (art/nature/scripts/orchard_fruit.py) لملفات .res في assets/nature:
#   godot --headless --path game --script res://scripts/core/gen_fruit_tool.gd -- <الفولدر الفيهو fruit_meshes.bin>
extends SceneTree
func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/fruit_meshes.json"))
	var f := FileAccess.get_file_as_bytes(dir + "/fruit_meshes.bin").to_float32_array()
	for k: String in info:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		for i in int(info[k]["count"]):
			var a := int(info[k]["off"]) + i * 15
			st.set_normal(Vector3(f[a + 3], f[a + 4], f[a + 5]))
			st.set_color(Color(f[a + 6], f[a + 7], f[a + 8]))
			st.set_uv(Vector2(f[a + 9], f[a + 10]))
			st.set_custom(0, Color(f[a + 11], f[a + 12], f[a + 13], f[a + 14]))
			st.add_vertex(Vector3(f[a], f[a + 1], f[a + 2]))
		st.index()
		var m := st.commit()
		m.resource_name = k
		ResourceSaver.save(m, "res://assets/nature/%s.res" % k, ResourceSaver.FLAG_COMPRESS)
		print("FRUIT ", k, " tris ", int(info[k]["count"]) / 3, " verts ", m.surface_get_array_len(0))
	quit()
