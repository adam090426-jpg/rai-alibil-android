class_name MarketRows
extends RefCounted
## توسعة السوق (tools/market_more.js): صفوف دكاكين، وجزارة، وفرشات خضار، وزريبة محاصيل في الأرض الفاضية حوالين السوق.
## السوق القديم (DistrictBuilder._market) ما اتغيّر. كل صف مستطيل في world.json، وبيتبني مع البلاطة الفيها نصو، بنفس الـ MultiMesh بتاع الحي (L).
## المحلي: x على طول الصف، +z = الوش.

static func in_tile(k: Vector2i) -> Array:
	return WorldData.market_rows.filter(func(r: Dictionary) -> bool: return WorldData.tile_key(float(r["x"]), float(r["z"])) == k)

static func build(D: DistrictBuilder, r: Dictionary, L: Dictionary, col_on: bool) -> void:
	var keep := [D.R.state, D.P.state]          # الباقي في البلاطة يفضل بنفس شكلو
	D.R.seed = hash(r["id"]); D.P.seed = hash(str(r["id"]) + "p")
	D._frame(float(r["x"]), float(r["z"]), float(r["ry"]))
	match r["kind"]:
		"shops": _shops(D, L, r["w"], r["part"] == "market_crops", col_on)
		"meat", "veg": _stalls(D, L, r["w"], r["kind"], col_on)
		"grain": _grain(D, L, r["w"], col_on)
		_: MarketBlocks.build(D, L, r, col_on)
	D.R.state = keep[0]; D.P.state = keep[1]

## دكاكين ضهر لضهر بمظلات زنك من الجهتين (نفس كتلة السوق القديم)
static func _shops(D: DistrictBuilder, L: Dictionary, w: float, grain: bool, col_on: bool) -> void:
	var y := D.gh(D._px, D._pz)
	var R := D.R
	var P := D.P
	var n := roundi(w / 4.8)
	var step := w / n
	for i in n:
		var x := (i + 0.5) * step - w * 0.5
		var p := D._w(x, 0.0)
		var tall := D.rr(0.95, 1.06)
		var fc := Color(str(Props.SHOP_FRONTS[R.randi() % 6])) * D.rr(0.95, 1.08)
		L["shopPair"].add(p.x, y - 0.08, p.y, D._ry, step / 5.0, tall, fc, 0, 0, 1.0)
		for side: float in [0.0, PI]:
			var ry := D._ry + side
			var out := Vector2(sin(ry), cos(ry))
			var door := p + out * 2.81
			var col := Color(str(Props.SHOP_DOORS[R.randi() % 6]))
			DistrictBuilder.shop_front(L, door, ry, y - 0.08, step / 5.0, tall, col * D.rr(0.9, 1.08), fc)
			var ys := y + 3.0 + D.rr(0.0, 0.12)
			DistrictBuilder.awning_wood(L, p + out * 3.35, ys - tan(0.235) * 1.4, ry, 0.235, step, 1.15)
			DistrictBuilder.sheet(L["zinc"], p.x + out.x * 1.95, ys, p.y + out.y * 1.95, ry, 0.235, step + 0.1, 4.05, D.zinc_col(0.4, 0.2))
			if col_on: Walkers.add_shop(door, ry, 1.0, 0.0, true)
			var ls := LifeClock.h01(roundi(door.x), roundi(door.y))
			if ls < 0.2: D.lamp(door.x + out.x * 0.1, y + 2.35, door.y + out.y * 0.1, ry, NightLights.STALL, ls / 0.2)
			elif ls > 0.86: D.person(L, "manStand", door + Vector2(out.y, -out.x) * -1.5 + out * 0.45, y, ry, false, People.TRADER)
			# قدام الدكان: شوالات في زريبة المحاصيل، وفرش على الأرض في الباقي
			var side_at := door + Vector2(out.y, -out.x) * -1.55 + out * 0.75
			var g := R.randf()
			if grain and g < 0.4:
				L["sacks"].add(side_at.x, y, side_at.y, ry + D.rr(-0.1, 0.1), 0.85, D.rr(0.7, 1.0))
				if col_on: Collision.add_box(side_at.x, side_at.y, 0.9, 0.5, ry)
			elif not grain and g < 0.3: L["goodsA" if R.randf() < 0.5 else "goodsB"].add(side_at.x, y, side_at.y, ry, D.rr(0.75, 0.9))
	for i in n + 1:
		for z: float in [-3.7, 3.7]:
			var pp := D._w(lerpf(0.1 - w * 0.5, w * 0.5 - 0.1, float(i) / n), z)
			L["post"].add(pp.x, y, pp.y, D._ry, 1, 2.52, Color("6b5540"), 0, 0, 1.0)
	if col_on:
		Collision.add_box(D._px, D._pz, w * 0.5, 2.85, D._ry, 3.4)
		Collision.add_roof(D._px, D._pz, w * 0.5, 3.9, D._ry, 2.5, 3.4)

## فرشات بمظلات قماش: لحم معلّق أو خضار على التربيزة. نصهم وشّو للجهة التانية
static func _stalls(D: DistrictBuilder, L: Dictionary, w: float, kind: String, col_on: bool) -> void:
	var n := floori(w / 4.0)
	for i in n:
		var p := D._w((i + 0.5) * w / n - w * 0.5, 0.0)
		var ry := D._ry + (0.0 if i % 2 else PI)
		var y := D.gh(p.x, p.y)
		var out := Vector2(sin(ry), cos(ry))
		L["stallPosts"].add(p.x, y, p.y, ry)
		L["stallRoof"].add(p.x, y, p.y, ry, 1, 1, Color(str(DistrictBuilder.STALL_COLS[D.R.randi() % DistrictBuilder.STALL_COLS.size()])))
		L[kind].add(p.x, y, p.y, ry)
		var ls := LifeClock.h01(roundi(p.x * 3.0), roundi(p.y * 3.0))
		if ls < 0.3: D.lamp(p.x, y + 1.6, p.y, ry, NightLights.STALL, ls / 0.3)
		if col_on:
			Collision.add_box(p.x + out.x * 0.7, p.y + out.y * 0.7, 1.4, 0.45, ry, 1.2)
			Walkers.add_shop(p, ry, 1.75)
		if D.P.randf() < 0.55:
			var who := p - out * 0.25
			D.person(L, "manStand" if kind == "meat" or D.P.randf() < 0.35 else "womanStand", who, y, ry, col_on, People.TRADER)

## محاصيل: أكوام عيش وسمسم على المشمع، ورصّات شوالات، على الجهتين
static func _grain(D: DistrictBuilder, L: Dictionary, w: float, col_on: bool) -> void:
	var n := floori(w / 3.6)
	for i in n:
		for z: float in [-1.35, 1.35]:
			var p := D._w((i + 0.5) * w / n - w * 0.5, z)
			var y := D.gh(p.x, p.y)
			if D.R.randf() < 0.55:
				L["heap"].add(p.x, y, p.y, D._ry + D.rr(-0.1, 0.1), 1, D.rr(0.8, 1.1), Color(str(["d8b070", "e6d9b0", "b8663a"][D.R.randi() % 3])))
				if col_on: Collision.add_circle(p.x, p.y, 0.95)
			else:
				L["sacks"].add(p.x, y, p.y, D._ry + D.rr(-0.12, 0.12), D.rr(1.0, 1.2))
				if col_on: Collision.add_box(p.x, p.y, 1.1, 0.6, D._ry)
			if col_on and i % 2 == 0: Walkers.add_shop(p, D._ry + (0.0 if z > 0.0 else PI), 1.9)
	for i in 2:
		var s := D._w((i * 2 - 1) * w * 0.25, 0.1)
		D.person(L, "manStand", s, D.gh(s.x, s.y), D._ry + i * PI, false, People.TRADER)
