class_name MapMarks
extends Control
## علامات الخريطتين: دكان فاتح (أخضر)، شغل (دهبي)، أهلك، سوق المواشي، والموتر الواقف. دايرة مليانة وإطار دهبي.
## طبقة زي طبقة الدرب: بتتحرّك مع الخريطة، وبتترسم تاني لما حاجة تتغيّر بس.

const OPEN_COL := Color("3f6b2a")
const WORK_COL := Color("b0761a")
const ME_COL := Color("b3341d")            # سهمك
const SALE_COL := Color("6e6558")          # معروض للبيع، لسه ما حقك
const LEGEND := [["shop", "دكان فاتح", OPEN_COL], ["sack", "شغل وتوصيل", WORK_COL], ["home", "أهلك وبيتك", UiKit.CLAY], ["camel", "بيع وشرا الإبل", Color("7a4a20")], ["moto", "موترك وعربيتك", Color("b3341d")], ["mango", "جناين المانجو", UiKit.LEAF], ["hand", "عمال الجناين", Color("6b4a8a")], ["bus", "المواقف", Color("2e5f8f")], ["box", "المخازن", Color("7a5a2a")], ["gun", "متجر السلاح", Color("3c3a38")]]

var hud: Hud
var _t := 0.0
var _hour := -1
var _moto := {}

func _init(h: Hud) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.connect(_paint)

func refresh() -> void: queue_redraw()

## الخريطة الصغيرة لفّت: العلامات بتفضل معدولة. ما بنرسم في كل فريم، 10 مرات في الثانية كفاية
var _turn := 0.0
var _drawn_ms := 0
func turned(a: float) -> void:
	if absf(angle_difference(a, _turn)) < 0.06 or Time.get_ticks_msec() - _drawn_ms < 100: return
	queue_redraw()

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
	_turn = hud.map_turn; _drawn_ms = Time.get_ticks_msec()
	var ppm: float = hud._map_drawn
	var big := hud.map_mode == 1
	var view := Rect2(hud._map_c - size * 0.5 / ppm, size / ppm)
	var put := func(w: Vector2, ic: String, col: Color, r: float) -> void:
		if not view.has_point(w): return
		draw_set_transform(size * 0.5 + (w - hud._map_c) * ppm, -_turn)
		mark(self, Vector2.ZERO, ic, col, r)
		draw_set_transform(Vector2.ZERO)
	var small := 14.0 if big else 10.0
	if not big or ppm >= 0.3:                      # الدكاكين كتيرة: بتظهر لما تقرّب بس، وما فوق بعض
		var taken := {}
		var a := Vector2i((view.position / Walkers.CELL).floor())
		var b := Vector2i((view.end / Walkers.CELL).floor())
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				var l: Array = Walkers.shops.get(Vector2i(x, y), [])
				var wide := 2.0 if l.size() > 12 else 1.0      # جوه السوق كل حاجة دكان: علامة هنا وهناك بتكفي
				for e: Walkers.End in l:
					var k := Vector2i((e.p * ppm / (small * (2.8 if big else 3.6) * wide)).round())
					if taken.has(k) or not Living.shop_open(e): continue
					taken[k] = true
					if not Arms.shop_at(e.p): put.call(e.p, "shop", OPEN_COL, small)
	var r := 17.0 if big else 12.0
	for c: Dictionary in WorldData.camps:
		put.call(Vector2(c["x"], c["z"]), "home" if c.get("home", false) else "sack", LEGEND[2][2] if c.get("home", false) else WORK_COL, r)
	for v: Dictionary in WorldData.villages: put.call(Vector2(v["x"], v["z"]), "sack", WORK_COL, r)
	if big and ppm < 0.3 and not WorldData.market.is_empty(): put.call(Vector2(WorldData.market["x"], WorldData.market["z"]), "shop", OPEN_COL, r)
	for h: Dictionary in Homes.LIST:               # بيتو طوالي، والمعروضة في الخريطة الكبيرة لما تقرّب
		if Homes.owned(h["id"]): put.call(Vector2(h["x"], h["z"]), "home", LEGEND[2][2], r)
		elif big and ppm >= 0.12: put.call(Vector2(h["x"], h["z"]), "home", SALE_COL, small)
	for id: String in Groves.market():             # الجناين: زي البيوت
		if Groves.owned(id): put.call(Groves.board_at(id), "mango", LEGEND[5][2], r)
		elif big and ppm >= 0.12: put.call(Groves.board_at(id), "mango", SALE_COL, small)
	for q: Dictionary in Stores.list():             # المخازن: زي الجناين
		if Stores.owned(q["id"]): put.call(Stores.gate(q), "box", LEGEND[8][2], r)
		elif big and ppm >= 0.12: put.call(Stores.gate(q), "box", SALE_COL, small)
	for s: Dictionary in WorldData.stations:
		if ppm >= 0.12 or s["use"] == "bus": put.call(Vector2(s["x"], s["z"]), "bus", LEGEND[7][2], r if ppm >= 0.12 else small)
	if ppm >= 0.12: for s in Arms.SHOPS: put.call(s, "gun", LEGEND[9][2], r)
	put.call(MangoTrade.SHADE, "hand", LEGEND[6][2], r if ppm >= 0.12 else small)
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
	hud._map_names(self, view.grow(30.0), ppm)

static func mark(c: CanvasItem, p: Vector2, ic: String, col: Color, r: float) -> void:
	RoundBtn.disc(c, p, r, col, UiKit.GOLD, 2.0, 1.5)
	RoundBtn.icon(c, ic, p, r * 1.24, UiKit.SAND)
