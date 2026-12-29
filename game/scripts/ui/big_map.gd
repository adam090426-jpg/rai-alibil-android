class_name BigMap
extends Control
## الخريطة الكبيرة: سحب، تقريب بإصبعين (أو عجلة الماوس)، لمسة = وجهة جديدة. الرسم نفسه في Hud._draw_map.
## كل اللمس بيجي من Hud._input → pointer() (نفس الطريق للإصبع والماوس).

const TAP := 14.0                    # أقل من كده = لمسة، أكتر = سحب
const MAX_PPM := 1.1

var hud
var c := Vector2.ZERO                # مركز الرؤية (متر)
var ppm := 0.16
var _down := {}                      # id → [بداية، آخر مكان، على زرار؟]
var _moved := false
var _buttons: Array[Button] = []
var close_btn: Button
var plus_btn: Button
var minus_btn: Button
var me_btn: Button
var clear_btn: Button
var fast_btn: Button                  # الوصول السريع (core/journey.gd)
var go_btn: Button
var card: Panel
var card_name: Label
var card_info: Label
var tip: Label
var legend := Control.new()          # معنى العلامات

func _init(h) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	tip = UiKit.label("المس أي مكان عشان تحدد وجهتك", 26, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	tip.add_theme_stylebox_override("normal", UiKit.box(Color(0.11, 0.06, 0.03, 0.85), Color(UiKit.GOLD, 0.6), 24))
	add_child(tip)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.draw.connect(_draw_legend)
	add_child(legend)
	card = Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiKit.box(Color(0.11, 0.06, 0.03, 0.92), Color(UiKit.GOLD, 0.8), 20))
	add_child(card)
	card_name = UiKit.label("", 30, UiKit.GOLD)
	card_info = UiKit.label("", 21)
	UiKit.put(card, card_name, Rect2(300, 12, 300, 44))
	UiKit.put(card, card_info, Rect2(300, 56, 300, 34))
	close_btn = _btn("✕", 28)
	plus_btn = _btn("+", 32)
	minus_btn = _btn("−", 32)
	me_btn = _btn("مكاني", 21)
	go_btn = _btn("يلا نمشي", 26, true)
	clear_btn = _btn("امسح", 22)
	fast_btn = _btn("وصول سريع", 22)

func _btn(t: String, fs: int, primary := false) -> Button:
	var b := UiKit.button(t, primary, fs)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b)
	_buttons.append(b)
	return b

func layout() -> void:
	var vs: Vector2 = hud.root.get_viewport_rect().size
	size = vs
	var x: float = hud.SAFE_X
	var y: float = hud.SAFE_Y
	tip.position = Vector2(vs.x / 2 - 230, y); tip.size = Vector2(460, 52)
	for a in [[close_btn, Rect2(vs.x - x - 72, y, 72, 72)], [plus_btn, Rect2(vs.x - x - 72, vs.y * 0.5 - 126, 72, 72)], [minus_btn, Rect2(vs.x - x - 72, vs.y * 0.5 - 40, 72, 72)], [me_btn, Rect2(vs.x - x - 100, vs.y * 0.5 + 46, 100, 60)]]:
		a[0].position = a[1].position; a[0].size = a[1].size
	legend.position = Vector2(x, y); legend.size = Vector2(196, MapMarks.LEGEND.size() * 36 + 16)
	card.position = Vector2(vs.x / 2 - 400, vs.y - y - 104); card.size = Vector2(800, 102)
	card_name.position.x = 480; card_info.position.x = 480
	go_btn.position = card.position + Vector2(16, 17); go_btn.size = Vector2(164, 68)
	clear_btn.position = card.position + Vector2(192, 17); clear_btn.size = Vector2(98, 68)
	fast_btn.position = card.position + Vector2(302, 17); fast_btn.size = Vector2(168, 68)
	refresh()

func _draw_legend() -> void:
	legend.draw_style_box(UiKit.box(Color(0.07, 0.045, 0.03, 0.72), Color.TRANSPARENT, 16), Rect2(Vector2.ZERO, legend.size))
	for i in MapMarks.LEGEND.size():
		var e: Array = MapMarks.LEGEND[i]
		var y := 26.0 + i * 36.0
		MapMarks.mark(legend, Vector2(legend.size.x - 26, y), e[0], e[2], 14.0)
		legend.draw_string(hud.font, Vector2(8, y + 7), e[1], HORIZONTAL_ALIGNMENT_RIGHT, legend.size.x - 58, 19, UiKit.SAND)

func open() -> void:
	WayFinder.shared()                    # شبكة الدرب بتجهز في الخلف لحدي ما تختار
	c = Vector2(hud.player.pos.x, hud.player.pos.z)
	ppm = 0.16
	if hud.guide.has_dest:                # نوري الدرب كلو
		var r := Rect2(c, Vector2.ZERO)
		for p in hud.guide.route: r = r.expand(p)
		c = r.get_center()
		var vs: Vector2 = hud.root.get_viewport_rect().size
		ppm = clampf(minf(vs.x * 0.62 / maxf(r.size.x, 1.0), vs.y * 0.55 / maxf(r.size.y, 1.0)), _min_ppm(), 0.5)
	_down.clear(); _moved = false
	visible = true
	layout(); _clamp()

func shut() -> void:
	visible = false
	_down.clear()

func refresh() -> void:
	var g: NavGuide = hud.guide
	for n: Control in [card, go_btn, clear_btn, fast_btn]: n.visible = g.has_dest
	if not g.has_dest: return
	var j: Journey = hud.life.journey
	fast_btn.modulate = Color(1, 1, 1, 1.0 if j.block(g.dest) == "" else 0.45)
	card_name.text = g.title()
	var mins := maxi(1, roundi(g.left_m / Player.CAMEL_TROT / 60.0))
	card_info.text = "%s  •  بالجمل %d دقيقة" % [UiKit.dist(g.left_m), mins]

func _min_ppm() -> float: return hud.root.get_viewport_rect().size.y / (WorldData.max_z - WorldData.min_z)

func _clamp() -> void:
	ppm = clampf(ppm, _min_ppm(), MAX_PPM)
	c = c.clamp(Vector2(WorldData.min_x, WorldData.min_z), Vector2(WorldData.max_x, WorldData.max_z))

func to_world(p: Vector2) -> Vector2: return c + (p - hud.root.get_viewport_rect().size / 2) / ppm
func to_screen(w: Vector2) -> Vector2: return hud.root.get_viewport_rect().size / 2 + (w - c) * ppm

func zoom(k: float, at: Vector2) -> void:
	var w := to_world(at)
	ppm *= k; _clamp()
	c += w - to_world(at)                 # النقطة تحت الإصبع بتفضل مكانها
	_clamp()

func _hit(p: Vector2) -> Button:
	for b in _buttons:
		if b.visible and Rect2(b.position, b.size).grow(6).has_point(p): return b
	return null

## what: 1 نزل، 0 اتحرّك، −1 اترفع
func pointer(id: int, p: Vector2, what: int) -> void:
	if what == 1:
		if _down.is_empty(): _moved = false
		var b := _hit(p)
		_down[id] = [p, p, b]
		if b: b.modulate = Color(1.25, 1.1, 0.8)
		if _down.size() > 1: _moved = true
	elif not _down.has(id):
		return
	elif what == 0:
		var d: Array = _down[id]
		if d[2]: return
		if not _moved and p.distance_to(d[0]) < TAP: return
		_moved = true
		if _down.size() == 1:
			c -= (p - d[1]) / ppm; _clamp()
		else:
			for o in _down:
				if o == id or _down[o][2]: continue
				var q: Vector2 = _down[o][1]
				var before := maxf(20.0, q.distance_to(d[1]))
				zoom(clampf(q.distance_to(p) / before, 0.7, 1.4), (q + p) / 2)
				c -= (p - d[1]) * 0.5 / ppm; _clamp()
				break
		d[1] = p
	else:
		var d: Array = _down[id]
		_down.erase(id)
		if d[2]:
			d[2].modulate = Color.WHITE
			if _hit(p) == d[2]: _press(d[2])
		elif not _moved and not (card.visible and Rect2(card.position, card.size).has_point(p)):
			pick(p)

func _press(b: Button) -> void:
	var mid: Vector2 = hud.root.get_viewport_rect().size / 2
	if b == close_btn or b == go_btn: hud.close_map()
	elif b == plus_btn: zoom(1.6, mid)
	elif b == minus_btn: zoom(1.0 / 1.6, mid)
	elif b == me_btn: c = Vector2(hud.player.pos.x, hud.player.pos.z); ppm = maxf(ppm, 0.16)
	elif b == clear_btn: hud.guide.clear()
	elif b == fast_btn:
		var why: String = hud.life.journey.block(hud.guide.dest)
		if why != "": card_info.text = why; return
		hud.close_map(); hud.life.journey.go(hud.guide.dest)

## لمسة على الخريطة: لو قريبة من مكان معروف بتمسك فيهو، غير كده النقطة ذاتها
func pick(p: Vector2) -> void:
	var w := to_world(p)
	if not WorldData.in_play(w.x, w.y): return
	var best := {}
	var bd := 34.0
	for s in WorldData.start_places():
		var d := to_screen(s["pos"]).distance_to(p)
		if d < bd: bd = d; best = s
	var all: Dictionary = hud.map_marks._parked()
	var hit := ""
	for k: String in all: if to_screen(all[k]).distance_to(p) < minf(bd, 24.0): hit = k; bd = to_screen(all[k]).distance_to(p)
	if hit != "": hud.guide.set_dest(all[hit], "موترك" if hit == "moto" else "بشير" if hit == "bashir" else hud.player.car(hit).label, true)
	elif best.is_empty(): hud.guide.set_dest(w, WorldData.place_name(w.x, w.y))
	else: hud.guide.set_dest(best["pos"], best["name"])
