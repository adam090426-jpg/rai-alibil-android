class_name Homes
extends RefCounted
## بيوت الشخصية: 3 بيوت للبيع في حيشان فاضية من بيانات المدينة (ما فيها مباني حقيقية)، والبوفالة.
## الشكل في world/home_builder.gd، والشاشة «أملاكي» في ui/pages.gd (التلفون وصفحة المكان)، والنوم في ui/rest_panel.gd.
## الحالة: SaveGame.session["life"]["homes"] = [ids]. الأسعار «حق اللعبة»، ما أسعار حقيقية.

const LIST := [
	{"id": "edge", "name": "بيت طرف المدينة", "x": -76.76, "z": -655.0, "price": 900, "rank": 0, "note": "أوضة وبرندة، قريب من فريق أهلك"},
	{"id": "west", "name": "بيت الحي الغربي", "x": -1836.4, "z": 724.73, "price": 1600, "rank": 1, "note": "أوضة نوم وديوان وبرندة"},
	{"id": "market", "name": "بيت جنب السوق", "x": -787.7, "z": 1637.42, "price": 2600, "rank": 2, "note": "بيت خرسانة، أوضة وديوان وتلفزيون"},
]
const BUFFALO := 1800
const GROUP := "home_signs"
const REST := 20.0                       # الراحة في ساعة نوم على سريرك (برّه 12.5)

var life: Living
static var _plot := {}                   # رقم الحوش ← البيت
static var _by_tile := false

func _init(l: Living) -> void: life = l

static func get_home(id: String) -> Dictionary:
	for h: Dictionary in LIST: if h["id"] == id: return h
	return {}

## البيت اللي في الحوش ده، أو {}
static func of_plot(j: int) -> Dictionary:
	if not _by_tile:
		_by_tile = true
		var W := WorldData
		for h: Dictionary in LIST:
			for q: int in W.plot_tiles.get(W.tile_key(h["x"], h["z"]), []):
				if absf(W.plots[q * 6] - h["x"]) < 0.1 and absf(W.plots[q * 6 + 1] - h["z"]) < 0.1: _plot[q] = h
	return _plot.get(j, {})

static func plot_of(id: String) -> int:
	of_plot(-1)
	for j: int in _plot: if _plot[j]["id"] == id: return j
	return -1

static func fix(v: Variant) -> Array:
	var out := []
	if v is Array: for e: Variant in v: if e is String and not get_home(e).is_empty() and not out.has(e): out.append(e)
	return out

static func owned(id: String) -> bool:
	var l: Variant = SaveGame.session.get("life")
	return l is Dictionary and l.get("homes") is Array and l["homes"].has(id)

## البيت الواقف فيهو أو قدام بابو (3 م)، أو {}
static func at(p: Vector2) -> Dictionary:
	for h: Dictionary in LIST:
		if absf(p.x - h["x"]) > 24.0 or absf(p.y - h["z"]) > 24.0: continue
		var l := local(h, p)
		var j := plot_of(h["id"]) * 6
		if j >= 0 and absf(l.x) < WorldData.plots[j + 2] * 0.5 and absf(l.y) < WorldData.plots[j + 3] * 0.5 + 3.0: return h
	return {}

## من نقطة في العالم لجوه الحوش (+y = ناحية الباب)، والعكس
static func local(h: Dictionary, p: Vector2) -> Vector2:
	var a: float = WorldData.plots[plot_of(h["id"]) * 6 + 4]
	var d := p - Vector2(h["x"], h["z"])
	return Vector2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a))
static func world(h: Dictionary, l: Vector2) -> Vector2:
	var a: float = WorldData.plots[plot_of(h["id"]) * 6 + 4]
	return Vector2(h["x"] + l.x * cos(a) + l.y * sin(a), h["z"] - l.x * sin(a) + l.y * cos(a))

static func gate(h: Dictionary) -> Vector2:
	var j := plot_of(h["id"]) * 6
	return world(h, Vector2(HomeBuilder.gate_x(WorldData.plots[j + 2] * 0.5), WorldData.plots[j + 3] * 0.5 + 1.6))

## نص السرير، والمكان البيقيف فيهو لما يصحى
static func bed(h: Dictionary) -> Vector2:
	var j := plot_of(h["id"]) * 6
	return world(h, HomeBuilder.bed_at(WorldData.plots[j + 2] * 0.5, WorldData.plots[j + 3] * 0.5))
static func bedside(h: Dictionary) -> Vector2:
	var j := plot_of(h["id"]) * 6
	return world(h, HomeBuilder.bed_at(WorldData.plots[j + 2] * 0.5, WorldData.plots[j + 3] * 0.5) + Vector2(1.25, 0.3))

# ------------------------------------------------------------------ شرا
func has(id: String) -> bool: return life.d()["homes"].has(id)

## "" = تم، غير كده السبب
func buy(id: String) -> String:
	var h := get_home(id)
	if has(id): return "البيت ده حقك خلاص"
	if at(life._here()).get("id", "") != id: return "لازم تكون في البيت"
	if life.money() < h["price"]: return "ناقصك %d جنيه" % (int(h["price"]) - life.money())
	life.add(-int(h["price"]), h["name"])
	life.d()["homes"].append(id)
	refresh()
	Haptic.done()
	life.changed.emit()
	return ""

func buy_buffalo() -> String:
	var pl: Player = life.main.player
	if pl.car("buffalo"): return "عندك واحدة خلاص"
	if life.money() < BUFFALO: return "ناقصك %d جنيه" % (BUFFALO - life.money())
	life.add(-BUFFALO, "البوفالة")
	pl.park_car("buffalo", life._here(), 6.0)
	Haptic.done()
	life.changed.emit()
	return ""

## لوحات «للبيع»: بتختفي من البيت البقى حقك (بعد الشرا، وبعد ما حفظة ترجع)
func refresh() -> void:
	for n: Node3D in life.get_tree().get_nodes_in_group(GROUP): n.visible = not owned(str(n.get_meta("home")))
