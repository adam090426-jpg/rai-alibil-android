extends Node
## فحص حركة البطل (hero_life.gd و Run.res) وحياة الجناين: godot --headless --path game res://scripts/core/hero_life_test.tscn -- --herolife --mobile
var _fails := 0
var main: Node
var pl: Player
const DT := 1.0 / 60.0

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func _ready() -> void:
	get_tree().create_timer(110.0).timeout.connect(func() -> void: print("HEROLIFE TIMEOUT"); get_tree().quit(2))
	await hero()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player
	WorldClock.frozen = false; WorldClock.running = false; WorldClock.set_process(false)
	SaveGame.new_game(); main.hud.start_game()
	for n: Node in [main, pl, main.traffic, main.walkers, main.crew, main.life, main.places]: n.set_process(false)
	talk()
	eat()
	homes()
	sounds()
	ok("the orchards are green on the map", main.hud.grove_mesh != null and WorldData.orchards.all(func(e: Dictionary) -> bool: return not Geometry2D.triangulate_polygon(e["poly"]).is_empty()))
	print("HEROLIFE DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)

func hero() -> void:
	for m: ShepherdModel in [ShepherdModel.new(), YoungManModel.new(), HerderModel.new()]:
		add_child(m)
		var new_one := m is HerderModel
		var who := "new herder" if new_one else ("herder" if m.ap.has_animation(ShepherdModel.WALK) else "young man")
		var herder := who == "herder"
		var names := m.skel.get_bone_count()
		m.animate(DT, 5.5); if herder: ok("walking stays walking", m.cur == ShepherdModel.WALK, m.cur)
		m.animate(DT, 11.5); ok(who + ": runs for real", m.cur == ("Sprint" if new_one else "Run"), "%s x%.2f" % [m.cur, m.ap.speed_scale])
		if herder:
			m.animate(DT, 6.1); ok("no flicker at the edge", m.cur == "Run"); m.animate(DT, 5.7); ok("and back to walking", m.cur == ShepherdModel.WALK, m.cur)
			m.animate(DT, 11.5, false, true); ok("riding is untouched", m.cur == ShepherdModel.RIDE and not m.alive.active)
			m.animate(DT, 0.0, true); ok("jumping is untouched", m.cur == ShepherdModel.AIR and not m.alive.active)
			clip(m)
		if new_one: gaits(m as HerderModel)
		var seen := 0; var top := -1e9; var low := 1e9
		m.gaze(Vector3.INF)
		for i in 900:
			m.animate(DT, 0.0)
			if m.alive._lids and m.alive._lids.visible: seen += 1
			if herder and i > 60: var b := sin(m.alive._t); top = maxf(top, b); low = minf(low, b)
		if herder: ok("he blinks and breathes", seen > 8 and seen < 120 and top > 0.9 and low < -0.9, "%d frames of 900 shut" % seen)
		if new_one: ok("the new herder blinks", seen > 8 and seen < 120, "%d frames of 900 shut" % seen)
		m.gaze(m.global_position + Vector3(3, 1.6, 1.5))
		var h := m.skel.find_bone("head")
		for i in 60: m.animate(DT, 0.0); await get_tree().process_frame
		ok(who + ": the head turns", m.alive.active and absf(m.alive._turn.x) > 0.02 and m.alive._turn.x <= HeroLife.YAW, "%.2f" % m.alive._turn.x)
		m.first_person = true; m.animate(DT, 0.0); ok(who + ": nothing in the driver's eyes", not m.alive.active); m.first_person = false
		ok(who + ": same bones", m.skel.get_bone_count() == names and h >= 0)
		m.queue_free()
	var f := FolkModel.new("amna"); add_child(f); f.animate(DT, 0.0); ok("family people are as they were", f.alive == null); f.queue_free()

## كل سرعة ليها حركتها، من غير تقلّب على الحدود، والدورات بتلف من غير نطّة
func gaits(m: HerderModel) -> void:
	for g: Array in [[1.4, "Walk"], [3.0, "Jog"], [5.5, "Stride"], [11.5, "Sprint"], [7.8, "Sprint"], [5.5, "Stride"], [3.8, "Stride"], [2.5, "Jog"], [1.8, "Jog"], [1.0, "Walk"], [0.0, "Idle"]]:
		m.animate(DT, g[0]); ok("new herder at %.1f m/s" % g[0], m.cur == g[1], "%s x%.2f" % [m.cur, m.ap.speed_scale])
	m.animate(DT, 11.5, false, true); ok("new herder rides", m.cur == "Ride" and not m.alive.active)
	m.animate(DT, 0.0, true); ok("new herder in the air", m.cur == "Air" and not m.alive.active)
	m.greet(); m.ap.advance(0.1); m.animate(DT, 0.0); ok("the greeting is not cut", m.cur == "Salam"); m.animate(DT, 3.0)
	for a: String in ["Idle", "Walk", "Jog", "Stride", "Sprint", "Ride"]:
		var c := m.ap.get_animation(a); var bad := 0; var lost := 0
		for t in c.get_track_count():
			if m.skel.find_bone(str(c.track_get_path(t)).get_slice(":", 1)) < 0: lost += 1
			if c.track_get_type(t) != Animation.TYPE_ROTATION_3D: continue
			if c.rotation_track_interpolate(t, 0.0).angle_to(c.rotation_track_interpolate(t, c.length)) > 0.01: bad += 1
		ok("%s is a clean loop" % a, c.loop_mode == Animation.LOOP_LINEAR and bad == 0 and lost == 0, "%.3f s, %d tracks" % [c.length, c.get_track_count()])
	ok("no stick, a robe to colour", m.model.find_child("*Staff*", true, false) == null and m.model.find_child("Outfit_Game", true, false) != null and load(HerderModel.ROBE_MASK) != null)
	ok("the young man and the old herder are still there", Player.herder() is HerderModel and ResourceLoader.exists(ShepherdModel.LITE))

func clip(m: ShepherdModel) -> void:
	var a: Animation = load(ShepherdModel.RUN_RES)
	ok("the run is a loop", a.loop_mode == Animation.LOOP_LINEAR and a.length > 0.4 and a.length < 0.9, "%.2f s" % a.length)
	var bad := 0
	for t in a.get_track_count(): if m.skel.find_bone(str(a.track_get_path(t)).get_slice(":", 1)) < 0: bad += 1
	ok("it moves only bones he has", bad == 0, "%d tracks" % a.get_track_count())

func talk() -> void:
	var o: Folk.One = main.folk.all[0]
	pl.place_at(o.at.x + 1.6, o.at.y); main.life.look()
	ok("he looks at the person in front", main.life.talker == o.id and pl.human.alive.look_to != Vector3.INF, main.life.talker)
	pl.place_at(o.at.x + 60.0, o.at.y + 60.0); main.life.look()
	ok("and stops when he leaves", pl.human.alive.look_to == Vector3.INF)

func eat() -> void:
	var life: Living = main.life; var G: Groves = life.groves
	var h: Array = WorldData.planted[0]["plan"]["houses"][0]
	main.world.load_around(Vector2(h[0], h[1]))
	WorldClock.set_t(150.0); WorldClock.set_t(floorf((Groves.season()["from"] + 30.0) / 24.0) * 24.0 + 8.0); WorldClock.rain = 0.0
	var tree := Vector2.INF
	for l: Array in main.world.orchard.mangoes.values(): for t: Array in l: if tree == Vector2.INF and Groves.ripe(t[0]) and G.at(t[0]) != "": tree = t[0]
	ok("a ripe tree is there", tree != Vector2.INF)
	pl.place_at(tree.x + 1.5, tree.y); life.d()["food"] = 40.0; life.d()["water"] = 40.0; life.look()
	var m := life.money()
	ok("the button says eat", life._act == "eat", life._act)
	ok("a mango fills and wets a little", G.eat() == "" and life.need("food") == 58.0 and life.need("water") == 54.0 and life.money() == m)
	for i in Groves.EAT_MAX: life.d()["food"] = 40.0; G.eat()
	ok("four a day are enough", life.need("food") == 40.0 and G.eat() != "", G.eat())
	ok("and in the quick list", life.quick().any(func(q: Dictionary) -> bool: return q["id"] == "eat"))
	WorldClock.set_t(WorldClock.t + 24.0); ok("tomorrow again", G.eat() == "")
	WorldClock.set_t(Groves.season()["from"] - 60.0); life.look()
	ok("nothing to eat before the season", not G.can_eat(life._here()) and G.eat() != "" and life._act != "eat")

func homes() -> void:
	var kinds := {}; var near := 0; var low := 0
	for l: Array in main.world.orchard.log_life:
		kinds[l[0]] = kinds.get(l[0], 0) + 1
		var p: Vector2 = l[1]
		if WorldData.orchard_at(p.x, p.y) == null: low += 1
		var c := Vector2i((p / OrchardBuilder.CELL).floor())
		if l[0] == "yardGoat": for i in range(c.x - 1, c.x + 2): for j in range(c.y - 1, c.y + 2): if OrchardBuilder._spot(i, j).distance_to(p) < 1.6: near += 1
	ok("people and goats before the orchard house", kinds.size() >= 3 and kinds.get("yardGoat", 0) >= 1, str(kinds))
	ok("no goat in a tree, nobody outside the orchard", near == 0 and low == 0, "%d, %d" % [near, low])

func sounds() -> void:
	var ps: PlaceSounds = main.places
	var e: Dictionary = WorldData.planted[0]
	var h: Array = e["plan"]["houses"][0]
	WorldClock.set_t(floorf(WorldClock.t / 24.0) * 24.0 + 8.0); WorldClock.rain = 0.0; WorldClock.dust = 0.0
	ps.listen(Vector2(h[0], h[1])); ok("doves and leaves inside", ps.want["doves"] > 0.9 and ps.want["leaves"] > 0.9, str(ps.want))
	var o: Folk.One = main.folk.all[0]
	ps.listen(o.at); ok("silent far away", ps.want["doves"] == 0.0 and ps.want["leaves"] == 0.0)
	WorldClock.set_t(WorldClock.t + 15.0); ps.listen(Vector2(h[0], h[1])); ok("the doves sleep at night, the leaves do not", ps.want["doves"] < 0.01 and ps.want["leaves"] > 0.9)
