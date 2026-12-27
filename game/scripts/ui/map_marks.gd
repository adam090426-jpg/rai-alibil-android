class_name MapMarks
extends Control
## علامات الخريطتين: دكان فاتح (أخضر)، شغل (دهبي)، أهلك، سوق المواشي، والموتر الواقف.
## طبقة زي طبقة الدرب: بتتحرّك مع الخريطة، وبتترسم تاني لما حاجة تتغيّر بس.

const OPEN_COL := Color("7fcf7a")
const LEGEND := [["shop", "دكان فاتح", OPEN_COL], ["sack", "شغل وتوصيل", UiKit.GOLD], ["home", "أهلك وبيتك", Color("ffe9c0")], ["camel", "بيع وشرا الإبل", Color("f0b070")], ["moto", "موترك وعربيتك", Color("ff8a70")]]

var hud: Hud
var _t := 0.0
var _hour := -1
var _moto := {}

func _init(h: Hud) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.connect(_paint)

func refresh() -> void: queue_redraw()

## 4 مرات في الثانية: نص ساعة لعب جديدة (فتح وقفل الدكاكين) أو الموتر اتحرّك
func tick() -> void:
	var h := int(WorldClock.t * 2.0)
	var m := _parked()
	if h != _hour or m.hash() != _moto.hash(): _hour = h; _moto = m; queue_redraw()

## الموتر والعربيات الواقفة: نوع ← مكان (بالمتر)
func _parked() -> Dictionary:
	var p: Player = hud.player
	var out := {}
	var b: Buddy = hud.life.buddy if hud.life else null
	if b and b.mode() == "guard": out["bashir"] = b.at.round()
	for v in p.fleet: if not p.on_moto or v != p.veh: out[v.kind] = Vector2(v.position.x, v.position.z).round()
	return out

func _paint() -> void:
	if hud.player == null or hud._map_drawn <= 0.0: return
	var ppm: float = hud._map_drawn
	var big := hud.map_mode == 1
	var view := Rect2(hud._map_c - size * 0.5 / ppm, size / ppm)
	var put := func(w: Vector2, ic: String, col: Color, r: float) -> void:
		if view.has_point(w): mark(self, size * 0.5 + (w - hud._map_c) * ppm, ic, col, r)
	var small := 13.0 if big else 10.0
	if not big or ppm >= 0.3:                      # الدكاكين كتيرة: بتظهر لما تقرّب بس، وما فوق بعض
		var taken := {}
		var a := Vector2i((view.position / Walkers.CELL).floor())
		var b := Vector2i((view.end / Walkers.CELL).floor())
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				for e: Walkers.End in Walkers.shops.get(Vector2i(x, y), []):
					var k := Vector2i((e.p * ppm / (small * (2.8 if big else 3.6))).round())
					if taken.has(k) or not Living.shop_open(e): continue
					taken[k] = true
					put.call(e.p, "shop", OPEN_COL, small)
	var r := 17.0 if big else 12.0
	for c: Dictionary in WorldData.camps:
		put.call(Vector2(c["x"], c["z"]), "home" if c.get("home", false) else "sack", LEGEND[2][2] if c.get("home", false) else UiKit.GOLD, r)
	for v: Dictionary in WorldData.villages: put.call(Vector2(v["x"], v["z"]), "sack", UiKit.GOLD, r)
	if big and ppm < 0.3 and not WorldData.market.is_empty(): put.call(Vector2(WorldData.market["x"], WorldData.market["z"]), "shop", OPEN_COL, r)
	for h: Dictionary in Homes.LIST:               # بيتو طوالي، والمعروضة في الخريطة الكبيرة لما تقرّب
		if Homes.owned(h["id"]): put.call(Vector2(h["x"], h["z"]), "home", LEGEND[2][2], r)
		elif big and ppm >= 0.12: put.call(Vector2(h["x"], h["z"]), "home", Color("c98a6a"), small)
	var f := HerdBook.market()
	if not f.is_empty(): put.call(Vector2(f["x"], f["z"]), "camel", LEGEND[3][2], r)
	var all := _parked()
	var used: Array[Vector2] = []
	for c: Dictionary in WorldData.camps: if c.get("home", false): used.append(Vector2(c["x"], c["z"]))
	for k: String in all:                          # لو فوق علامة أهلك أو بعض: جنبها، عشان كلهم يبانو
		var m: Vector2 = all[k]
		for u in used: if absf(m.x - u.x) * ppm < r * 2.0 and absf(m.y - u.y) * ppm < r * 2.0: m = Vector2(u.x + r * 2.15 / ppm, u.y)
		used.append(m)
		put.call(m, {"moto": "moto", "bashir": "hand"}.get(k, "car"), LEGEND[4][2], r)

static func mark(c: CanvasItem, p: Vector2, ic: String, col: Color, r: float) -> void:
	RoundBtn.disc(c, p, r, Color(0.10, 0.055, 0.03, 0.92), col)
	RoundBtn.icon(c, ic, p, r * 1.36, col)
