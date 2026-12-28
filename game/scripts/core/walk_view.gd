extends Node3D
## الناس الماشين براهم، في كذا لحظة من الخطوة:  godot --path game --resolution 1600x900 res://scripts/core/walk_view.tscn -- --out=C:/temp/walk.png
func _ready() -> void:
	var e := WorldEnvironment.new(); e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color("b9a88c")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color("cfd6e0"); e.environment.ambient_light_energy = 0.55
	add_child(e)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); add_child(sun)
	var cam := Camera3D.new(); cam.fov = 30; add_child(cam)
	cam.look_at_from_position(Vector3(0, 2.6, 13.5), Vector3(0, 0.1, 0))
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/walkers.gdshader"); mat.set_shader_parameter("atlas", load(People.DIR + "T_Town_People.png"))
	for i in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
		mm.mesh = WalkMesh.mesh(WalkMesh.KEYS[i])
		print(WalkMesh.KEYS[i], " ", mm.mesh.surface_get_array_index_len(0) / 3, " tris")
		mm.instance_count = 7
		for j in 7:
			var yaw: float = [0.4, 1.3, 1.57, 1.57, 1.57, 2.6, 0.0][j]
			mm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, yaw), Vector3(-4.5 + j * 1.5 + (i % 2) * 0.5, 0, 3.0 - i * 2.4)))
			mm.set_instance_color(j, Color(str((People.ROBES if i in [0, 2] else People.TOBES)[j])))
			mm.set_instance_custom_data(j, Color(j * 0.9, -1.0 if j == 6 else 1.0, j * 0.137, [0, 0, 1, 2, 0, 1, 0][j]))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat
		add_child(mi)
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(str(DebugShot.args["out"]))
	get_tree().quit()
