class_name OrchardOwners
extends RefCounted
## أصحاب الجناين: كل جنينة مقسومة قطع (PLOT متر)، وكل قطعة ملك أسرة ساكنة في حوش حقيقي من حيشان المدينة.
## كلو حساب من رقم القطعة: ما في شي محفوظ، ونفس الأسرة في كل مرة. الأسماء خيالية (data/orchard_owners.json).
## ⚠ تصميم لعبة: القطع والأسرة ما من مصدر حقيقي. شراء القطعة (المرحلة 5) بيستعمل نفس id.

const PLOT := 200.0

static var _names := {}
static var _yards := -1
static var _done := {}                     # القطع الاتحسبت (الشاشة بتسأل عن اسم المكان كل شوية)

static func _pool() -> Dictionary:
	if _names.is_empty(): _names = JSON.parse_string(FileAccess.get_file_as_string("res://data/orchard_owners.json"))
	return _names

## القطعة في المكان ده، أو {} لو ما في جنينة مزروعة:
## id، family (اسم رب الأسرة)، name («جنينة الطيب ود آدم»)، yard (رقم الحوش في WorldData.plots)، home (مكانو)، where (اسم الناحية)، rect
static func at(x: float, z: float) -> Dictionary:
	var e: Variant = WorldData.orchard_at(x, z)
	if e == null: return {}
	return of(str((e as Dictionary)["id"]), floori(x / PLOT), floori(z / PLOT))

static func of(orchard: String, i: int, j: int) -> Dictionary:
	var key := [orchard, i, j]
	if not _done.has(key): _done[key] = _of(orchard, i, j)
	return _done[key]

static func _of(orchard: String, i: int, j: int) -> Dictionary:
	var h := func(n: int) -> float: return WorldData._hash(i * 37 + n * 911 + hash(orchard) % 1009, j * 53 - n * 577)
	var p := _pool()
	var first: Array = p["first"]
	var father: Array = p["father"]
	var family := "%s ود %s" % [first[int(h.call(1) * 0.9999 * first.size())], father[int(h.call(2) * 0.9999 * father.size())]]
	var f := hash(family)                    # البيت من اسم الأسرة: لو عندها قطعتين، البيت واحد
	var y := _yard(WorldData._hash(f % 7919, f % 6007))
	var home := Vector2(WorldData.plots[y * 6], WorldData.plots[y * 6 + 1])
	return {"id": "%s/%d/%d" % [orchard, i, j], "family": family, "name": "جنينة " + family, "yard": y, "home": home,
		"where": WorldData.place_name(home.x, home.y), "rect": Rect2(Vector2(i, j) * PLOT, Vector2.ONE * PLOT)}

## حوش من أحياء المدينة (الأحياء أول حاجة في plots، فالرقم ثابت). ما بيت من البيوت المعروضة للبيع
static func _yard(v: float) -> int:
	if _yards < 0:
		_yards = 0
		for d: Dictionary in WorldData.districts: _yards += (d["plots"] as Array).size()
	var y := int(v * 0.9999 * _yards)
	while not Homes.of_plot(y).is_empty() or WorldData.plots[y * 6 + 5] < 0.0: y = (y + 1) % _yards
	return y
