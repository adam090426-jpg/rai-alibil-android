extends Node
## فحص الأسر والمواعيد والمرافق: godot --headless --path game res://scripts/core/folk_test.tscn -- --folktest --mobile
var _fails := 0
var main: Node
func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

## عدد الموجودين هسه من كل مجموعة، حوالين نقطة
func folk(c: Vector2, r: float, h: float) -> Dictionary:
	var out := {}
	for n: MultiMeshInstance3D in get_tree().get_nodes_in_group(People.NODES):
		for e: Array in n.get_meta("who", []):
			var p: Vector3 = e[1]
			if Vector2(p.x, p.z).distance_to(c) > r: continue
			var g: int = e[0]
			out["all"] = out.get("all", 0) + 1
			if People.present(g, People.seed_of(p.x, p.z), h, false, 0.0): out[g] = out.get(g, 0) + 1; out["now"] = out.get("now", 0) + 1
	return out

func _ready() -> void:
	get_tree().create_timer(100.0).timeout.connect(func() -> void: print("FOLKTEST TIMEOUT"); get_tree().quit(2))
	for g in People.MOTHER + People.WHEN.size():
		var c := People.paint(Color(0.0, 0.5, 1.0), g)
		if People.group_of(c) != g: ok("group %d survives the colour" % g, false, str(c))
	ok("every timetable has its group", People.WHEN.size() == People.COMMON - People.MOTHER + 1 and People.WHEN.all(func(t: Array) -> bool: return t.size() == 10))
	ok("the shader holds the whole timetable", (load("res://shaders/people.gdshader") as Shader).code.contains("when_t[%d]" % (People.WHEN.size() * 3)))
	var least := 99; var most := 0; var sum := 0
	for j in 3000: var n := People.family(j).size(); least = mini(least, n); most = maxi(most, n); sum += n
	ok("4 to 7 people in every home", least == 4 and most == 7, "average %.1f" % (sum / 3000.0))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	main.hud.start_game(); main.set_process(false); main.player.set_process(false); WorldClock.running = false; WorldClock.frozen = false
	# بيوت: عد الناس جوه الحيطان
	var c := Vector2(-700, 900)
	main.world.load_around(c); await get_tree().process_frame
	var good := 0; var homes := 0; var few := ""
	for j in WorldData.plots.size() / 6:
		var o := j * 6
		var p := Vector2(WorldData.plots[o], WorldData.plots[o + 1])
		if p.distance_to(c) > 90.0 or WorldData.plot_rooms(j).size() < 6 or WorldData.plots[o + 5] < 0.0 or not Homes.of_plot(j).is_empty(): continue
		homes += 1
		var n: int = folk(p, minf(WorldData.plots[o + 2], WorldData.plots[o + 3]) * 0.5, 8.0).get("all", 0)
		var all: int = folk(p, Vector2(WorldData.plots[o + 2], WorldData.plots[o + 3]).length() * 0.5, 8.0).get("all", 0)
		if all >= 4: good += 1
		else: few += " %d(%d)" % [j, all]
	ok("homes are lived in", homes > 5 and good >= homes * 0.85, "%d of %d homes have 4 or more%s" % [good, homes, few])
	var h7 := folk(c, 90, 6.2); var h10 := folk(c, 90, 10.0); var h17 := folk(c, 90, 17.5); var h3 := folk(c, 90, 3.0)
	ok("children are at school in the morning, home in the afternoon", h10.get(People.KID, 0) + h10.get(People.KID_PLAY, 0) == 0 and h17.get(People.KID, 0) + h17.get(People.KID_PLAY, 0) > 8)
	ok("fathers leave for work and come back", h10.get(People.FATHER, 0) == 0 and h7.get(People.FATHER, 0) > 3 and h17.get(People.FATHER, 0) > 3)
	ok("the yard sleeps at night", h3.get("now", 0) == 0, str(h3))
	print("yards 90 m: 6:10 %d, 10:00 %d, 17:30 %d of %d" % [h7.get("now", 0), h10.get("now", 0), h17.get("now", 0), h17.get("all", 0)])
	# المرافق: مين برّه وبتين
	for q: Array in [["school_north", 7.2, People.LINE, 20, 9.0], ["school_north", 8.5, People.CLASS, 8, 10.3], ["school_old_secondary", 10.3, People.BREAK_PLAY, 5, 8.5], ["hospital", 10.0, People.NURSE, 6, -1.0], ["hospital", 2.0, People.NURSE, 1, -1.0],
			["fic_locality", 10.0, People.STAFF, 8, 18.0], ["fic_police", 2.0, People.GUARD, 2, -1.0], ["fic_prison", 10.0, People.INMATE, 8, 13.0], ["fic_base", 6.8, People.DRILL, 25, 12.0]]:
		var f: Dictionary = WorldData.facilities.filter(func(d: Dictionary) -> bool: return d["id"] == q[0])[0]
		var p := Vector2(f["x"], f["z"])
		main.world.load_around(p)
		var r := Vector2(f["w"], f["d"]).length() * 0.5
		var n: int = folk(p, r, q[1]).get(q[2], 0)
		ok("%s at %.1f" % [q[0], q[1]], n >= q[3] and (q[4] < 0.0 or folk(p, r, q[4]).get(q[2], 0) == 0), "%d there, all %d" % [n, folk(p, r, q[1]).get("all", 0)])
		# الباب مفتوح للعربية
		var gx: float = f.get("gate", 0.0)
		var clear := true
		var at := ""
		for i in 9:
			var l := Vector2(gx, float(f["d"]) * 0.5 + 3.0 - i)
			var w := p + Vector2(l.x * cos(float(f["ry"])) + l.y * sin(float(f["ry"])), -l.x * sin(float(f["ry"])) + l.y * cos(float(f["ry"])))
			var e := Collision.collide(Vector3(w.x, 0, w.y), 1.0)
			if Vector2(e.x, e.z).distance_to(w) > 0.02: clear = false; at = str(l)
		if q[1] > 6.0: ok("%s gate is open for a car" % q[0], clear, at)
	for f: Dictionary in WorldData.facilities:
		if f.get("fictional", false): ok(str(f["id"]) + " never a start place, always marked imaginary", f["source"] == "fictional" and not WorldData.start_places().any(func(d: Dictionary) -> bool: return d["id"] == f["id"]))
	print("FOLKTEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)
