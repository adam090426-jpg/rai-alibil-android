class_name Talk
extends RefCounted
## الحوار: الكلام كلو في data/people.json (الشرح: docs/TALK_GUIDE_AR.md)، وهنا القواعد بس.
## الحالة: SaveGame.session["life"]["talk"] = {"f": {علامة: [قيمة، اليوم]}, "t": {شخص: محبة}} — فكل رحلة بتتذكر اختياراتها براها.
##   start(id) ← أول كلام شرطو تمام   •   choose(i) ← الاختيار ونتيجتو   •   say / answers = المعروض هسه

const FILE := "res://data/people.json"
const TRUST := 10                       # من سالب 10 لـ 10

static var _people := {}
var life: Living
var who := ""                           # بنتكلم مع منو هسه، "" = ما في كلام
var say := ""
var answers := []                       # الاختيارات الظاهرة
var got := ""                           # «+ لبن» بعد الاختيار

func _init(l: Living) -> void: life = l

static func people() -> Dictionary:
	if _people.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if j is Dictionary: _people = SaveGame._dict(j.get("people"))
		if _people.is_empty(): push_error("people.json ما اتقرا")
	return _people

static func fix(raw: Variant) -> Dictionary:
	var s := SaveGame._dict(raw)
	var f := {}
	var fs := SaveGame._dict(s.get("f"))
	for k: Variant in fs:
		var v: Variant = fs[k]
		if k is String and v is Array and v.size() == 2 and v[0] is String and SaveGame._is_num(v[1]): f[k] = [v[0], int(v[1])]
	var t := {}
	var ts := SaveGame._dict(s.get("t"))
	for k: Variant in ts: if k is String and SaveGame._is_num(ts[k]): t[k] = clampi(int(ts[k]), -TRUST, TRUST)
	return {"f": f, "t": t}

func d() -> Dictionary: return life.d()["talk"]
func flag(k: String) -> String: return d()["f"][k][0] if d()["f"].has(k) else ""
func trust(id: String) -> int: return d()["t"].get(id, 0)

## كل الشروط لازم تكون تمام. flags: العلامة بالقيمة دي • none: العلامة ما موجودة • days: مرّ عليها كم يوم • bag: معاك كم • trust: محبة الشخص
## buddy: بشير هسه وين (with معاك، guard حارس، home عند أهلو) • herd: معاهو إبل واقفة
func _ok(c: Dictionary, id: String) -> bool:
	var f: Dictionary = d()["f"]
	for k: String in c.get("flags", {}): if flag(k) != c["flags"][k]: return false
	for k: String in c.get("none", []): if f.has(k): return false
	for k: String in c.get("days", {}): if not f.has(k) or Living.today() - f[k][1] < int(c["days"][k]): return false
	for k: String in c.get("bag", {}): if life.bag(k) < int(c["bag"][k]): return false
	if c.has("buddy") and life.buddy.mode() != c["buddy"]: return false
	if c.has("herd") and life.buddy.camels().is_empty() == bool(c["herd"]): return false
	return trust(id) >= int(c.get("trust", -TRUST))

func start(id: String) -> bool:
	if not people().has(id): return false
	for t: Dictionary in people()[id]["talks"]:
		if not _ok(t.get("if", {}), id): continue
		who = id; got = ""
		_enter(t["go"])
		return true
	return false

func _enter(node: String) -> void:
	var n: Dictionary = people()[who]["nodes"][node]
	_mark(n.get("set", {}))
	say = n["say"]
	answers = n.get("answers", []).filter(func(a: Dictionary) -> bool: return _ok(a.get("if", {}), who))
	if answers.is_empty(): answers = [{"text": "تمام"}]

func _mark(s: Dictionary) -> void:
	for k: String in s: d()["f"][k] = [s[k], Living.today()]

## true = لسه في كلام، false = الحوار انتهى
func choose(i: int) -> bool:
	if who == "" or i < 0 or i >= answers.size(): return who != ""
	var a: Dictionary = answers[i]
	var bag: Dictionary = life.d()["bag"]
	for k: String in a.get("take", {}): if bag[k] < int(a["take"][k]): return true          # ما بقت معاهو
	for k: String in a.get("take", {}): bag[k] -= int(a["take"][k])
	got = ""
	for k: String in a.get("give", {}):
		var n := mini(int(a["give"][k]), int(Living.GOODS[k]["bag"]) - int(bag[k]))
		if n > 0: bag[k] += n; got = "+ " + str(Living.GOODS[k]["name"])
		else: got = "شايل كفايتك من %s" % Living.GOODS[k]["name"]
	_mark(a.get("set", {}))
	for k: String in a.get("trust", {}): d()["t"][k] = clampi(trust(k) + int(a["trust"][k]), -TRUST, TRUST)
	if a.has("take") or a.has("give"): life.changed.emit()
	if a.has("do"): life.buddy.order(a["do"])                    # follow يمشي معاك، guard يقيف يحرس، home يرجع بالإبل
	if a.has("go"): _enter(a["go"]); return true
	stop()
	return false

func stop() -> void: who = ""
