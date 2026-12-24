extends Node3D
## صورة لوضعيات الجمل من الجنب (راقد، نص رقدة، بيرعى): life_view.tscn -- --desktop --shot2=out.png
func _ready() -> void:
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 40)
	floor_mi.mesh = pm; add_child(floor_mi)
	var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.6, 0); add_child(l)
	var we := WorldEnvironment.new(); we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.6, 0.6, 0.7); add_child(we)
	var k := [1.0, 0.7, 0.4, 0.0]
	for i in 4:
		var c := BishariCamel.new(i, ["Sandy", "Red", "White", "Yellow"][i], "Normal")
		add_child(c)
		c.rotation.y = PI / 2
		c.position = Vector3(-4.6 + i * 3.1, 0, 0 if i % 2 == 0 else -1.5)
		c.step(0.1, 0.0)
		if i == 3:
			c.want_graze = true
			for q in 40: c.step(0.1, 0.0)
		else: c._couch(k[i])
	var cam := Camera3D.new(); add_child(cam)
	cam.position = Vector3(0, 1.6, 9.5); cam.look_at(Vector3(0, 0.9, 0)); cam.fov = 50; cam.current = true
	for i in 20: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(DebugShot.args.get("shot2", "user://life.png"))
	get_tree().quit()
