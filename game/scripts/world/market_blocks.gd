class_name MarketBlocks
extends RefCounted
## باقي السوق حوالين المبنى المسقوف (tools/market_blocks.js): صفوف دكاكين بعمق حقيقي (HallShops)، مخازن، فرشات، رواكيب شاي، ونيم.
## كل صف مستطيل في world.json وبيتبني من MarketRows.build مع بلاطتو، بنفس الـ MultiMesh بتاع الحي (L).
## المحلي: x على طول الصف، +z = الوش.

const GOODS := {"cloth": MarketHall.CLOTH, "spice": MarketHall.SPICE, "wear": MarketHall.WEAR, "food": MarketHall.FOOD, "pots": MarketHall.POTS}
const MIX := [MarketHall.FOOD, MarketHall.WEAR, MarketHall.POTS, MarketHall.CLOTH, MarketHall.SPICE]

static func build(D: DistrictBuilder, L: Dictionary, r: Dictionary, col_on: bool) -> void:
	match r["kind"]:
		"rooms": _rooms(D, L, r["w"], GOODS[r["goods"]], col_on)
		"stores": _stores(D, L, r["w"], col_on)
		"mixed": _mixed(D, L, r["w"], col_on)
		"cafe": _cafe(D, L, r["w"], col_on)
		"trees": _trees(D, L, r["w"], col_on)

## دكاكين ضهر لضهر، مظلة زنك من كل جهة. أغلب المحلات من بضاعة الصف، والباقي مخلوط
static func _rooms(D: DistrictBuilder, L: Dictionary, w: float, goods: int, col_on: bool) -> void:
	var R := D.R
	var y := D.gh(D._px, D._pz)
	var n := maxi(1, roundi(w / 4.6))
	var step := w / n
	var tall := D.rr(0.96, 1.05)
	for i in n:
		if i > 0 and R.randf() < 0.3: tall = D.rr(0.96, 1.06)       # كل كم دكان مبنى براهو
		var p := D._w((i + 0.5) * step - w * 0.5, 0.0)
		var fc := Color(str(Props.SHOP_FRONTS[R.randi() % 6])) * D.rr(0.88, 1.06)
		L["soukPair"].add(p.x, y - 0.08, p.y, D._ry, step / 4.0, tall, fc, 0, 0, 1.0)
		DistrictBuilder.sheet(L["zinc"], p.x, y + 3.62 * tall + 0.03, p.y, D._ry, D.rr(-0.03, 0.03), step + 0.12, 5.9, D.zinc_col(0.5, 0.14))
		for side: float in [0.0, PI]:
			var a := D._ry + side
			var out := Vector2(sin(a), cos(a))
			var along := Vector2(out.y, -out.x)
			var door := p + out * (MarketHall.DEEP + 0.01)
			var col := Color(str(Props.SHOP_DOORS[R.randi() % 6])).lerp(Color("8a8a84"), 0.3)
			var kind: int = goods if R.randf() < 0.68 else MIX[R.randi() % 5]
			DistrictBuilder.shop_front(L, door, a, y - 0.08, step / 4.0, tall, col, fc, kind)
			if col_on: Walkers.add_shop(door, a, 1.0, 0.0, true)
			if R.randf() < 0.86:
				var m := p + out * (MarketHall.DEEP + 0.7)
				DistrictBuilder.sheet(L["zinc"], m.x, y + 2.98 * tall, m.y, a, 0.2, step + 0.08, 1.7, D.zinc_col(0.4, 0.2))
				DistrictBuilder.awning_wood(L, m, y + 2.98 * tall, a, 0.2, step, 1.7, true)
			if R.randf() < 0.6: MarketHall._goods(L, D, kind, door, out, along, a, y, col_on)
			var ls := LifeClock.h01(roundi(door.x * 2.0), roundi(door.y * 2.0))
			if ls < 0.11: D.lamp(door.x + out.x * 0.12, y + 2.6, door.y + out.y * 0.12, a, NightLights.STALL, ls / 0.11)
			elif ls > 0.88: D.person(L, "manStand" if D.P.randf() < 0.8 else "womanStand", door + along * -1.45 + out * 0.42, y, a, false, People.TRADER)
			elif ls > 0.84: D.person(L, "shirtStand" if D.P.randf() < 0.5 else "womanStand", door + along * D.P.randf_range(-0.4, 0.4) + out * 1.0, y, a + PI, false, People.BUYER)
	if col_on: Collision.add_box(D._px, D._pz, w * 0.5, MarketHall.DEEP, D._ry, 3.5)

## مخازن: غرف كبيرة بباب حديد عريض، وقدامها شوالات وبالات
static func _stores(D: DistrictBuilder, L: Dictionary, w: float, col_on: bool) -> void:
	var y := D.gh(D._px, D._pz) - 0.08
	var n := maxi(1, roundi(w / 9.5))
	var step := w / n
	for i in n:
		var p := D._w((i + 0.5) * step - w * 0.5, 0.0)
		var a := D._ry + (0.0 if D.R.randf() < 0.5 else PI)
		var h := D.rr(3.7, 4.5)
		var wide := step - 0.25
		var wc := Color(str(DistrictBuilder.WALL_COLS[D.R.randi() % DistrictBuilder.WALL_COLS.size()]))
		L["body"].add(p.x, y, p.y, a, wide, h, wc, 0, 0, 5.4)
		D._j = roundi(p.x)
		D._skirt(L, i, p, y, a, wide, 5.4, h * 0.85, wc)
		var fz := 1.0 if absf(a - D._ry) < 1.0 else -1.0
		D._vents(L, Vector2((i + 0.5) * step - w * 0.5, 0.0), Vector2(0.0, fz), Vector2(fz, 0.0), wide, 5.4, y + h * 0.7, a, wc)
		DistrictBuilder.sheet(L["zinc"], p.x, y + h * 0.925 + 0.06, p.y, a, atan(h * 0.15 / 5.4), wide + 0.4, 6.0, D.zinc_col(0.45, 0.2))
		var out := Vector2(sin(a), cos(a))
		var along := Vector2(out.y, -out.x)
		var col := Color(str(Props.SHOP_DOORS[D.R.randi() % 6]))
		var door := p + out * 2.71
		L["shopDoor"].add(door.x, y, door.y, a, 1.35, 1.12, col.lerp(Color("8a8a84"), 0.25), 0, 0, 1)
		var ep := p + out * 2.98
		L["trim"].add(ep.x, y + h * 0.84 - 0.13, ep.y, a, wide + 0.3, 0.13, Color("5f4a36"), 0, 0, 0.05)
		var by := door + along * (wide * 0.5 - 1.2) + out * 0.75
		var g := D.R.randf()
		if g < 0.6:
			L["sacks" if g < 0.42 else "bales"].add(by.x, y + 0.06, by.y, a + D.rr(-0.1, 0.1), 0.8, D.rr(0.7, 1.0))
			if col_on: Collision.add_box(by.x, by.y, 0.9, 0.5, a)
		if LifeClock.h01(roundi(p.x), roundi(p.y)) < 0.3: D.lamp(door.x + out.x * 0.1, y + 3.0, door.y + out.y * 0.1, a, NightLights.STALL, 0.5)
	if col_on: Collision.add_box(D._px, D._pz, w * 0.5, 2.7, D._ry, 4.0)

## فرشات في نص الممر الواسع: قماش وأواني وبهار وخضار، تحت مظلات قماش
static func _mixed(D: DistrictBuilder, L: Dictionary, w: float, col_on: bool) -> void:
	var n := floori(w / 4.6)
	for i in n:
		if D.R.randf() < 0.14: continue                               # مكان فاضي: الناس بتعدي منو
		var p := D._w((i + 0.5) * w / n - w * 0.5, 0.0)
		var a := D._ry + (0.0 if i % 2 else PI)
		var y := D.gh(p.x, p.y)
		var out := Vector2(sin(a), cos(a))
		var along := Vector2(out.y, -out.x)
		var g := D.R.randi() % 5
		L["stallPosts"].add(p.x, y, p.y, a)
		L["stallRoof"].add(p.x, y, p.y, a, 1, 1, Color(str(DistrictBuilder.STALL_COLS[D.R.randi() % DistrictBuilder.STALL_COLS.size()])))
		if g < 2: L["veg"].add(p.x, y, p.y, a)
		elif g == 2:
			for k: float in [-0.8, 0.75]: var q := p + along * k + out * 0.72; L["pots"].add(q.x, y + 0.72, q.y, a, 0.72)
		elif g == 3: L["goodsA"].add(p.x + out.x * 0.72, y + 0.7, p.y + out.y * 0.72, a, 0.82, 0.8, Color.WHITE, 0, 0, 0.55)
		else: L["drape"].add(p.x + out.x * 0.1, y - 0.95, p.y + out.y * 0.1, a, 0.85, 1.0)
		if col_on:
			Collision.add_box(p.x + out.x * 0.7, p.y + out.y * 0.7, 1.4, 0.45, a, 1.2)
			Walkers.add_shop(p, a, 1.75)
		var ls := LifeClock.h01(roundi(p.x * 3.0), roundi(p.y * 3.0))
		if ls < 0.2: D.lamp(p.x, y + 1.6, p.y, a, NightLights.STALL, ls / 0.2)
		if D.P.randf() < 0.4: D.person(L, "womanStand" if D.P.randf() < 0.6 else "manStand", p - out * 0.25, y, a, col_on, People.TRADER)

## راكوبة شاي: مصاطب وناس قاعدين، وست الشاي بعدّتها، وزير موية
static func _cafe(D: DistrictBuilder, L: Dictionary, w: float, col_on: bool) -> void:
	StationYard._shade(D, L, 0.0, 0.0, w, col_on)
	var t := D._w(w * 0.5 - 1.3, 1.1)
	var y := D.gh(t.x, t.y)
	D.person(L, "womanSit", t, y, D._ry + PI, false, People.TRADER)
	var e := D._w(w * 0.5 - 2.0, 0.75)
	L["pots"].add(e.x, y, e.y, D._ry, 0.55)
	var z := D._w(-w * 0.5 + 0.7, 1.2)
	L["zir"].add(z.x, y, z.y, D._ry + PI)
	if col_on: Collision.add_circle(z.x, z.y, 0.45)

## نيم في الفسحات، وتحتو عناقريب
static func _trees(D: DistrictBuilder, L: Dictionary, w: float, col_on: bool) -> void:
	var n := maxi(1, roundi(w / 9.0))
	for i in n:
		var p := D._w((i + 0.5) * w / n - w * 0.5 + D.rr(-0.8, 0.8), 0.0)
		var y := D.gh(p.x, p.y)
		L["neem"].add(p.x, y - 0.05, p.y, D.R.randf() * TAU, D.rr(0.65, 0.85), D.rr(0.68, 0.85))
		if col_on: Collision.add_circle(p.x, p.y, 0.35)
		if D.R.randf() < 0.55:
			var q := D._w((i + 0.5) * w / n - w * 0.5 + 2.1, 0.0)
			L["angareb"].add(q.x, y, q.y, D._ry)
			if D.P.randf() < 0.6: D.person(L, "manSit", q, y + 0.28, D._ry + (PI if i % 2 else 0.0), false, People.BUYER)
