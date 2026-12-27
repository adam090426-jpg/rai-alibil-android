extends Node
## فحص الحوار: godot --headless --path game res://scripts/core/talk_test.tscn -- --talktest
## الملف نفسو (كل كلام واصل، وما في اسم غلط، والطول بيكفي الشاشة)، والشخصيات في أماكنهم، والاختيارات بتتذكر وبتتحفظ لكل رحلة.
const P := "user://talk_test.json"
var _fails := 0
var main: Node
var life: Living
var pl: Player
var hud: Hud
var tk: Talk

func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func put(p: Vector2) -> void: main.world.load_around(p); pl.place_at(p.x, p.y); main.folk.tick(true); life.look()

## يفتح الكلام ويختار الجملة البتبدا بـ t
func pick(t: String) -> void:
	for i in tk.answers.size(): if str(tk.answers[i]["text"]).begins_with(t): hud.talk_panel._pick(i); return
	ok("answer exists: " + t, false, str(tk.answers))

func talk(id: String) -> String:
	put(main.folk.find(id).at + Vector2(1.4, 0.6)); life.act()
	return tk.say

func _file() -> void:
	var known := {"flags": 1, "none": 1, "days": 1, "bag": 1, "trust": 1, "buddy": 1, "herd": 1}
	var bad: Array[String] = []
	var set_flags := {}
	var used := {}
	var n_nodes := 0
	for id: String in Talk.people():
		var p: Dictionary = Talk.people()[id]
		var nodes: Dictionary = p["nodes"]
		var seen := {}
		var todo := []
		for t: Dictionary in p["talks"]:
			todo.append(t["go"])
			for k: String in t.get("if", {}): if not known.has(k): bad.append("شرط ما معروف " + k)
			for k: String in t.get("if", {}).get("flags", {}): used[k + "=" + t["if"]["flags"][k]] = 1
			for k: String in t.get("if", {}).get("bag", {}): if not Living.GOODS.get(k, {}).has("bag"): bad.append("حاجة ما بتتشال " + k)
		if not p["talks"][-1].get("if", {}).is_empty(): bad.append(id + ": آخر كلام لازم يكون من غير شرط")
		while not todo.is_empty():
			var g: String = todo.pop_back()
			if seen.has(g): continue
			if not nodes.has(g): bad.append("%s: ما في كلام اسمو %s" % [id, g]); continue
			seen[g] = 1; n_nodes += 1
			var n: Dictionary = nodes[g]
			if n["say"].length() > 125: bad.append("كلام طويل: " + g)
			for k: String in n.get("set", {}): set_flags[k + "=" + n["set"][k]] = 1
			if n.get("answers", []).size() > 3: bad.append("أكتر من 3 اختيارات: " + g)
			for a: Dictionary in n.get("answers", []):
				if a["text"].length() > 32: bad.append("اختيار طويل: " + a["text"])
				for k: String in a: if not k in ["text", "go", "set", "trust", "give", "take", "if", "do"]: bad.append("كلمة ما معروفة " + k)
				if a.has("do") and not a["do"] in ["follow", "guard", "home"]: bad.append("أمر ما معروف " + a["do"])
				for k: String in a.get("set", {}): set_flags[k + "=" + a["set"][k]] = 1
				for k: String in a.get("trust", {}): if not Talk.people().has(k): bad.append("شخص ما معروف " + k)
				for w: String in ["give", "take"]: for k: String in a.get(w, {}): if not Living.GOODS.get(k, {}).has("bag"): bad.append("حاجة ما بتتشال " + k)
				if a.has("go"): todo.append(a["go"])
		for g: String in nodes: if not seen.has(g): bad.append("%s: كلام ما بيوصلو زول %s" % [id, g])
	for k: String in used: if not set_flags.has(k): bad.append("علامة ما بتتحط أبداً " + k)
	ok("people.json is sound", bad.is_empty(), "%d كلام %s" % [n_nodes, str(bad)])

func _wipe() -> void: for n in range(1, SaveGame.SLOTS + 1): SaveGame.erase(n)

func _ready() -> void:
	if DebugShot.args.is_empty(): DebugShot.args["talktest"] = "1"
	get_tree().create_timer(90.0).timeout.connect(func() -> void: print("TALKTEST TIMEOUT"); get_tree().quit(2))
	_file()
	SaveGame.path = P; _wipe()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	while not main.warmed: await get_tree().process_frame
	pl = main.player; life = main.life; hud = main.hud; tk = life.talk
	SaveGame.new_game(); hud.start_game(); pl.set_process(false); life.set_process(false); main.set_process(false); WorldClock.running = false; WorldClock.frozen = false
	WorldClock.set_t(34.0)                               # يوم 1، الساعة 10
	# في أماكنهم
	for o: Folk.One in main.folk.all:
		put(o.at + Vector2(1.4, 0.6))
		var v := Vector3(o.at.x, 0, o.at.y)
		o.col.roof = true                               # من غير عمودو هو
		ok(o.id + " stands on free ground, near the fire", Collision.collide(v, 0.4).distance_to(v) < 0.01 and Living.station(o.at).get("kind") == "home")
		o.col.roof = false
		ok(o.id + " is shown and can be talked to", o.node.visible and life._act == "talk" and life.label == o.p["call"], life.label)
		ok(o.id + " can not be walked through", Collision.collide(v + Vector3(0.2, 0, 0), 0.3).distance_to(v) > 0.6)
	ok("the brother has his model", main.folk.find("bashir").model != null)
	var um: Folk.One = main.folk.find("um")
	ok("the mother has hers, and the simple one is hidden", um.model != null and um.model.sits and um.model.visible and not um.plain.visible)
	put(um.at + Vector2(0, 70)); ok("from far the simple one is enough", not um.model.visible and um.plain.visible)
	hud.started = true; put(um.at + Vector2(cos(um.yaw), -sin(um.yaw)) * 2.0)
	for i in 90: await get_tree().process_frame
	ok("she turns her head to him and stays sitting", um.model.look.now > 0.3 and is_equal_approx(um.node.rotation.y, um.yaw), "%.2f" % um.model.look.now)
	hud.open_talk("um"); await get_tree().process_frame; await get_tree().process_frame
	ok("her hand moves while she talks", um.model.cur == "Talk"); hud.talk_panel.close(); await get_tree().process_frame; await get_tree().process_frame
	ok("and rests after", um.model.cur == "Idle"); life.d()["talk"] = {"f": {}, "t": {}}
	put(main.folk.find("um").at + Vector2(0, 7.0)); ok("a few steps away: the family menu as before", life._act in ["open", "milk"], life._act)
	WorldClock.set_t(47.0); put(main.folk.find("um").at + Vector2(1.4, 0.6))
	ok("at night they are inside", not main.folk.find("um").node.visible and not main.folk.find("bashir").node.visible and life._act != "talk")
	WorldClock.set_t(34.0)
	# بشير: وعد
	ok("the brother asks first", talk("bashir").begins_with("كنت وين") and hud.talk_panel.visible)
	WorldClock.running = true; main._process(0.0); ok("the clock stops while talking", not WorldClock.running)
	var yaw := hud.talk_panel._view
	pick("بعلّمك"); ok("he is happy", tk.say.begins_with("والله") and tk.trust("bashir") == 2)
	pick("تمام"); ok("closing brings the camera back", not hud.talk_panel.visible and is_equal_approx(pl.yaw, yaw.x) and is_equal_approx(pl.dist, yaw.z) and pl.cam.v_offset == 0.0)
	ok("same day: he waits", talk("bashir").begins_with("اتفقنا")); hud.go_back(); ok("phone back closes the talk", not hud.talk_panel.visible)
	# الأم: أول سلام، وبعدو بتعرف الوعد
	ok("mother greets first", talk("um").begins_with("حبابك")); pick("كيفك"); pick("بجيبو"); pick("تمام")
	ok("mother heard about the promise", talk("um").begins_with("بشير فرحان")); pick("جد"); pick("تمام")
	ok("then she waits for the food", talk("um").begins_with("مستنية")); hud.talk_panel.close()
	life.d()["bag"]["zad"] = 2
	ok("she sees the food you carry", talk("um").begins_with("شايفة")); pick("أيوه")
	ok("gives and takes", life.bag("zad") == 1 and life.bag("milk") == 1 and hud.talk_panel._got.text == "+ لبن" and tk.trust("um") == 4); pick("تمام")
	ok("she is warmer now", talk("um").begins_with("نوّرت")); hud.talk_panel.close()
	# حفظ، ورحلة تانية من الصفر
	SaveGame.slot = 1; ok("saved", SaveGame.write(SaveGame.capture(pl, hud.guide)))
	SaveGame.slot = 2; SaveGame.new_game(); WorldClock.set_t(34.0)
	ok("a new journey remembers nothing", tk.trust("um") == 0 and talk("bashir").begins_with("كنت وين")); pick("لسه"); pick("تمام")
	ok("he is upset", talk("bashir").begins_with("داير")); hud.talk_panel.close()
	talk("um"); pick("مستعجل"); ok("mother tells you he is upset", talk("um").begins_with("بشير زعلان")); pick("بمشي"); pick("تمام")
	talk("bashir"); pick("معليش"); ok("made up", tk.flag("bashir") == "promised"); pick("تمام")
	SaveGame.write(SaveGame.capture(pl, hud.guide))
	SaveGame.slot = 1; ok("the first journey remembers", SaveGame.restore(main, SaveGame.read()) and tk.flag("zad") == "done" and tk.trust("um") == 4 and tk.flag("lesson") == "")
	# بكرة
	WorldClock.set_t(24.0 * 2 + 9.0)
	ok("next day he is ready", talk("bashir").begins_with("بكرة جات")); pick("أحفظ"); pick("تمام")
	ok("he learned that lesson", talk("bashir").begins_with("حفظت")); hud.talk_panel.close()
	WorldClock.set_t(24.0 * 3 + 9.0)
	ok("a gift the day after", talk("bashir").begins_with("عبّيت")); pick("تسلم"); ok("water given once", life.bag("jerry") == 1 and not talk("bashir").begins_with("عبّيت")); hud.talk_panel.close()
	life.d()["bag"]["jerry"] = 99
	# أي حفظة خربانة
	var junk := Talk.fix({"f": {"a": 5, "b": ["x", 2], "c": ["y"]}, "t": {"um": 900, "z": "q"}})
	ok("broken data is cleaned", junk["f"].keys() == ["b"] and junk["t"] == {"um": 10} and Talk.fix(null) == {"f": {}, "t": {}})
	pl.toggle_mount(); put(Vector2(-915, 1530)); ok("far away: the model is dropped", main.folk.find("bashir").model == null and not main.folk.find("um").node.visible)
	put(main.folk.find("bashir").at + Vector2(1.4, 0.6)); ok("and comes back", main.folk.find("bashir").model != null)
	_wipe()
	print("TALKTEST DONE fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)
