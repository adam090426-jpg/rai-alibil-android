class_name Gear
extends RefCounted
## الحاجات البتتشرى بالتوفير (زينة السرج، الجرس، لون اللبس، لون الموتر)، والأمانة البتبان على الجمل أو الموتر.
## شكل بس: ما بتغيّر سرعة ولا تحكم. الحالة: SaveGame.session["life"]["gear"] = {own: [ids], robe, moto, tassels, bell}

const ITEMS := [
	{"id": "bell", "slot": "bell", "name": "جرس للجمل", "price": 120, "icon": "bell"},
	{"id": "tassels", "slot": "tassels", "name": "زينة للسرج", "price": 250, "icon": "star"},
	{"id": "robe_sky", "slot": "robe", "name": "سماوي", "price": 150, "col": "9fc3dc"},
	{"id": "robe_green", "slot": "robe", "name": "أخضر", "price": 150, "col": "a3c39a"},
	{"id": "robe_sand", "slot": "robe", "name": "بيجي", "price": 150, "col": "dcbf92"},
	{"id": "robe_grey", "slot": "robe", "name": "رمادي", "price": 150, "col": "9a9a9e"},
	{"id": "moto_black", "slot": "moto", "name": "أسود", "price": 400, "col": "2c2c30"},
	{"id": "moto_blue", "slot": "moto", "name": "أزرق", "price": 400, "col": "2f5fae"},
]
const MOTO_TEX := {"moto_black": "res://assets/vehicles/traffic/T_GN125_BaseColor_Black.png", "moto_blue": "res://assets/vehicles/traffic/T_GN125_BaseColor_Blue.png"}

var life: Living
var _key := ""

func _init(l: Living) -> void: life = l

static func item(id: String) -> Dictionary:
	for i: Dictionary in ITEMS: if i["id"] == id: return i
	return {}

static func fix(v: Variant) -> Dictionary:
	var raw := SaveGame._dict(v)
	var s := raw.duplicate(true)
	var own := []
	if raw.get("own") is Array: for e: Variant in raw["own"]: if e is String and not item(e).is_empty() and not own.has(e): own.append(e)
	s["own"] = own
	for k: String in ["robe", "moto", "tassels", "bell"]:
		var id: String = SaveGame._str(raw.get(k))
		s[k] = id if own.has(id) and item(id)["slot"] == k else ""
	return s

func st() -> Dictionary: return life.d()["gear"]
func has(id: String) -> bool: return st()["own"].has(id)
func on(id: String) -> bool: return st()[item(id)["slot"]] == id

## "" = تم. الاتشرى بيتلبس طوالي
func buy(id: String) -> String:
	if has(id): return "عندك خلاص"
	var i := item(id)
	if life.money() < i["price"]: return "ناقصك %d جنيه" % (i["price"] - life.money())
	life.add(-int(i["price"]), {"robe": "لبس ", "moto": "لون موتر "}.get(i["slot"], "") + i["name"])
	st()["own"].append(id)
	st()[i["slot"]] = id
	tick()
	life.changed.emit()
	return ""

## يلبس أو يقلع ("" = الأصلي)
func wear(slot: String, id: String) -> void:
	if id != "" and not has(id): return
	st()[slot] = id
	tick()
	life.changed.emit()

## لو أي حاجة اتغيّرت (شرا، رجوع من حفظة، شخصية تانية) نلبّسها. الباقي مقارنة نص بس
func tick() -> void:
	var pl: Player = life.main.player
	var s := st()
	var j := life.job()
	var what: String = j["what"] if not j.is_empty() else life.errands.cargo()
	var cargo: String = Loads.kind_of(what) if what != "" else ""
	var k := "%s|%s|%s|%s|%s|%d" % [s["robe"], s["moto"], s["tassels"], s["bell"], cargo, pl.human.get_instance_id() + pl.fleet.size()]
	if k == _key: return
	_key = k
	for v in pl.fleet: if v is Car: v.set_cargo(cargo if life.errands.rides_in(v.kind) else "")
	if cargo in Loads.CAR_ONLY or cargo.begins_with("hands"): cargo = ""
	pl.human.set_cloth(Color(item(s["robe"])["col"]) if s["robe"] != "" else Color.WHITE)
	pl.moto.set_paint(MOTO_TEX.get(s["moto"], ""))
	BishariCamel.wear = {"tassels": s["tassels"] != "", "bell": s["bell"] != "", "cargo": cargo}
	if pl.ride is BishariCamel: (pl.ride as BishariCamel).dress_up(true)
	pl.moto.set_cargo(cargo)
	pl.human.set_cargo(cargo)
	pl.show_cargo()
