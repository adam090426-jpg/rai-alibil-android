class_name TwoStorey
extends RefCounted
## مبنى طابقين بسقف مسطح (كلام صاحب اللعبة: البنك والوزارة، وبيوت شوية في أطراف السوق). الشكل تصميم لعبة.
##   gallery = برندة على طول الوش في الطابقين (المكاتب)، ومن غيرها بلكونة صغيرة فوق الباب (البيوت).
## كلو من نفس الـ MultiMesh بتاع الحي (wall، frontM، window، post)، يعني ما في رسمة زيادة.
## p = نص المبنى في الأرض، ry = جهة الوش (+z)، w على طول الوش.

const FLOOR := 3.3                 # ارتفاع الطابق
const TOP := FLOOR * 2.0 + 0.15

static func draw(D: DistrictBuilder, L: Dictionary, p: Vector2, y: float, ry: float, w: float, d: float, col: Color, shut: Color, col_on: bool, gallery := 0.0, light := NightLights.HOUSE) -> void:
	var fwd := Vector2(sin(ry), cos(ry))
	var side := Vector2(cos(ry), -sin(ry))
	var trim := col * 0.8
	var bd := d - gallery
	var c := p - fwd * gallery * 0.5                    # نص الجسم
	var front := bd * 0.5
	var wall := func(at: Vector2, h0: float, ww: float, h: float, dd: float, cc: Color) -> void:
		L["wall"].add(at.x, y + h0, at.y, ry, ww, h, cc, 0, 0, dd)
	wall.call(c, 0.0, w, TOP, bd, col)
	wall.call(c, 0.0, w + 0.1, 0.8, bd + 0.1, col * 0.76)
	wall.call(p, TOP - 0.02, w + 0.4, 0.24, d + 0.4, trim)                  # بلاطة السقف
	for s: float in [-1.0, 1.0]:                                              # الساتر
		wall.call(p + fwd * s * (d * 0.5 + 0.08), TOP + 0.2, w + 0.4, 0.6, 0.18, col * 0.95)
		wall.call(p + side * s * (w * 0.5 + 0.08), TOP + 0.2, 0.18, 0.6, d + 0.1, col * 0.95)
	var tank := p + side * w * 0.3 - fwd * d * 0.18
	wall.call(tank, TOP + 0.2, 1.3, 1.25, 1.3, Color("30343a"))                # خزان موية فوق السطوح
	# الأبواب والشبابيك: الطابقين من قدّام وورا والجنبين
	for f in 2:
		var h := y + FLOOR * f + (0.02 if f == 1 else 0.0)
		var n := maxi(1, int((w - 0.6) / 4.3))
		for i in n:
			var q := c + side * w * ((i + 0.5) / n - 0.5) + fwd * (front + 0.05)
			L["frontM"].add(q.x, h, q.y, ry, 1, 1, shut)
			var b := c + side * w * ((i + 0.5) / n - 0.5) - fwd * (front + 0.05)
			L["window"].add(b.x, h, b.y, ry + PI, 1, 1, shut)
		if bd > 4.0:
			for s: float in [-1.0, 1.0]:
				var q := c + side * s * (w * 0.5 + 0.05)
				L["window"].add(q.x, h, q.y, ry + s * PI * 0.5, 1, 1, shut)
		var lp := c + fwd * (front + 0.1) + side * w * (0.12 if f == 0 else -0.2)
		D.lamp(lp.x, h + 2.4, lp.y, ry, light, 0.35 if f == 0 else 0.6)
	if gallery <= 0.0:
		for s: float in [-1.0, 1.0]: wall.call(c + fwd * s * (front + 0.02), FLOOR - 0.12, w + 0.12, 0.2, 0.12, trim)      # حزام بين الطابقين
		var bw := clampf(w * 0.45, 2.6, 4.6)
		var at := c + fwd * (front + 0.62)
		wall.call(at, FLOOR - 0.12, bw, 0.16, 1.25, trim)
		wall.call(at + fwd * 0.6, FLOOR + 0.05, bw, 0.85, 0.08, col * 0.92)
		for s: float in [-1.0, 1.0]:
			wall.call(at + side * s * (bw * 0.5 - 0.04), FLOOR + 0.05, 0.08, 0.85, 1.25, col * 0.92)
			L["post"].add((at + side * s * (bw * 0.5 - 0.15) + fwd * 0.5).x, y, (at + side * s * (bw * 0.5 - 0.15) + fwd * 0.5).y, ry, 1.6, FLOOR - 0.1, Color("8f9498"), 0, 0, 1.6)
		if col_on: Collision.add_roof(at.x, at.y, bw * 0.5, 0.65, ry, FLOOR - 0.2, FLOOR + 0.9)
	else:
		var g := p + fwd * (d * 0.5 - gallery * 0.5)
		wall.call(g, 0.0, w, 0.28, gallery, Color("a89a82"))
		wall.call(g, FLOOR - 0.14, w + 0.2, 0.2, gallery + 0.1, trim)
		wall.call(g + fwd * (gallery * 0.5 - 0.08), FLOOR + 0.86, w, 0.09, 0.1, shut)          # درابزين
		wall.call(g + fwd * (gallery * 0.5 - 0.08), FLOOR + 0.42, w, 0.06, 0.06, shut)
		var n := maxi(2, roundi(w / 3.7) + 1)
		for i in n:
			var q := g + side * lerpf(-w * 0.5 + 0.2, w * 0.5 - 0.2, float(i) / (n - 1)) + fwd * (gallery * 0.5 - 0.2)
			wall.call(q, 0.0, 0.34, TOP, 0.34, col * 1.04)
			if col_on: Collision.add_box(q.x, q.y, 0.17, 0.17, ry, TOP)
		if col_on: Collision.add_roof(p.x, p.y, w * 0.5, d * 0.5, ry, FLOOR - 0.2, TOP + 0.8)
	if col_on: Collision.add_box(c.x, c.y, w * 0.5, bd * 0.5, ry, TOP + 0.8)
