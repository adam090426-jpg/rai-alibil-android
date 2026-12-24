extends Node3D
## صورة لموديلات الناس براهم:  godot --path game --resolution 1280x720 res://scripts/core/people_view.tscn -- --out=C:/temp/people.png
func _ready() -> void:
	var e := WorldEnvironment.new(); e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color("b9a88c")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color("cfd6e0"); e.environment.ambient_light_energy = 0.55
	add_child(e)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); add_child(sun)
	var cam := Camera3D.new(); cam.fov = 32; add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.5, 7.2), Vector3(0, 0.85, 0))
	for i in 8:
		var key: String = People.KEYS[i % 4]
		var s := Scatter.new(People.mesh(key), 5000, 500, false, People.mat())
		s.add(-3.0 + i * 0.86, 0, 0, 0.25 if i < 4 else 2.4, 1, 1, Color(str((People.ROBES if i % 4 < 2 else People.TOBES)[i])))
		s.build(self)
		if i < 4: print(key, " ", (s.mesh.surface_get_array_len(0)) / 3, " tris")
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(str(DebugShot.args["out"]))
	get_tree().quit()
