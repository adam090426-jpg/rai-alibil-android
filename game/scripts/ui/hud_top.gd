class_name HudTop
extends Control
## فوق الشاشة وقت اللعب، زي الرسمة المعتمدة (art/ui/design: hud.jpg و needs_open.jpg و needs_low.jpg).
## شمال: صورة الزول، والقروش، وشريط رفيع للأكل والموية والراحة، وتحتهم سطر المشوار. يمين: الساعة تحت الخريطة.
## الضغط على الصورة أو الشريط بيفتح الأرقام، وضغطة تانية بتقفلها (أو براها بعد شوية). الناقصة شديد بتولّع وتطفي.
## كل حتة بترسم نفسها لما حاجتها تتغيّر بس، وسهم المشوار بيلف من غير رسم.

const W := 244.0
const H := 92.0
const JOB_Y := 100.0
const JOB_H := 36.0
const JOB_MAX := 292.0                   # اسم طويل: السطر بيطول لحدي عرض الأرقام
const BOX := Rect2(0, 102, 292, 156)
const WIDE := 304.0                      # عرض الركن والأرقام مفتوحة: الكلام الفي النص ما بيدخل هنا
const CLOCK := Vector2(176, 46)
const STAY := 12.0                       # ثواني، والأرقام بتتقفل براها
const ICON := {"food": "food", "water": "drop", "rest": "moon"}
const FACES := ["shepherd", "young_man"] # ترتيب الوشوش في faces.png (core/icon_maker.gd -- --faces)

var hud: Hud
var who := Control.new()
var needs := Control.new()
var box := Control.new()
var job := Control.new()
var clock := Control.new()
var _arrow := Control.new()
var _keys := {}                          # كل حتة ← آخر حاجة اترسمت
var _left := 0.0
var _turn := 0                           # سطر المشوار: لفّة (−1 شمال، 1 يمين) بدل السهم
var _right_way := true
var _faces: Texture2D = load("res://assets/ui/faces.png")
var _strip := UiKit.strip()
var _gold := UiKit.box(UiKit.FILL, Color.TRANSPARENT, 6)
var _clay := UiKit.box(UiKit.CLAY, Color.TRANSPARENT, 6)

func _init(h: Hud) -> void:
	hud = h
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	for a: Array in [[needs, _draw_needs], [who, _draw_who], [box, _draw_box], [job, _draw_job], [clock, _draw_clock]]:
		var c: Control = a[0]
		c.draw.connect(a[1])
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	if not h.touch:                          # في التلفون hud.gd بيمسك اللمس
		for c: Control in [who, box]:
			c.mouse_filter = Control.MOUSE_FILTER_STOP
			c.gui_input.connect(func(e: InputEvent) -> void: if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: toggle())
		clock.mouse_filter = Control.MOUSE_FILTER_STOP
		clock.gui_input.connect(func(e: InputEvent) -> void: if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: hud.open_time())
	box.visible = false; job.visible = false
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.position = Vector2(20, 18)
	_arrow.draw.connect(func() -> void:
		if _turn > 0: _arrow.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
		RoundBtn.icon(_arrow, "up" if _turn == 0 else "turn", Vector2.ZERO, 20.0, UiKit.INK if _right_way else Color.WHITE))
	job.add_child(_arrow)

func layout(vs: Vector2) -> void:
	var o := Vector2(hud.SAFE_X, hud.SAFE_Y)
	who.position = o; who.size = Vector2(W, H)
	needs.position = o + Vector2(68, 46); needs.size = Vector2(144, 30)
	box.position = o + BOX.position; box.size = BOX.size
	job.position = o + Vector2(0, BOX.end.y + 10.0 if box.visible else JOB_Y); job.size.y = JOB_H
	clock.position = Vector2(vs.x - hud.SAFE_X - (Hud.MAP_S + CLOCK.x) * 0.5, hud.SAFE_Y + Hud.MAP_S + 4.0); clock.size = CLOCK

func hit(p: Vector2) -> Control:
	if is_visible_in_tree(): for c: Control in [box, who, clock]: if c.visible and c.get_global_rect().grow(4.0).has_point(p): return c
	return null

func toggle() -> void: _open(not box.visible)
func shut() -> void: if box.visible: _open(false)
func _open(on: bool) -> void:
	box.visible = on; _left = STAY
	layout(hud.root.get_viewport_rect().size)
	hud.seat_words()
	tick()

## كل فريم: سهم المشوار بيلف ناحية الدرب
func step(dt: float) -> void:
	if job.visible != hud.guide.has_dest: job.visible = hud.guide.has_dest; tick()
	if job.visible: _arrow.rotation = _aim() if _turn == 0 else 0.0
	if box.visible:
		_left -= dt
		if _left <= 0.0: _open(false)

## 4 مرات في الثانية: أي حتة اتغيّر رقمها بس هي البتترسم
func tick() -> void:
	if hud.life == null or hud.player == null: return
	_fresh(who, [hud.life.money(), hud.player.hero, ceili(hud.life.arms.hp())])
	var ks := Living.NEEDS.keys()
	var low := ks.map(func(k: String) -> bool: return hud.life.need(k) <= Living.LOW)
	_fresh(needs, [low, _lit() if low.has(true) else false])
	if box.visible: _fresh(box, [low, ks.map(func(k: String) -> int: return roundi(hud.life.need(k)))])
	if job.visible: _way(_line())
	_fresh(clock, [WorldClock.clock_text(), WorldClock.part_text(), WorldClock.date_text()])

func _fresh(c: Control, k: Array) -> void:
	if _keys.has(c) and _keys[c] == k: return
	_keys[c] = k
	c.queue_redraw()

func _way(l: Array) -> void:
	_right_way = l[1]; _turn = l[2]
	job.size.x = clampf(ceilf(UiKit.font(700).get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x) + 54.0, W, JOB_MAX)
	_fresh(job, l)

static func _lit() -> bool: return Time.get_ticks_msec() / 500 % 2 == 0

## كلام في نص السطر (y) بالظبط
static func _put(c: Control, w: int, x: float, y: float, t: String, align: HorizontalAlignment, room: float, fs: int, col: Color) -> void:
	c.draw_string(UiKit.font(w), Vector2(x, y + fs * 0.36), t, align, room, fs, col)

# ------------------------------------------------------------------ الركن
func _draw_who() -> void:
	if hud.life == null: return
	var t := UiKit.num(hud.life.money()) + " جنيه"
	var tw := UiKit.font(800).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var w := maxf(176.0, tw + 70.0)              # مبلغ كبير: الشريط بيطول
	who.draw_style_box(_strip, Rect2(68, 6, w, 34))
	var x := 94.0 + (w - 36.0 - tw - 27.0) * 0.5
	RoundBtn.icon(who, "coin", Vector2(x + tw + 17.0, 23), 20.0, Color("8fbf4a"))
	RoundBtn.disc(who, Vector2(44, 46), 44.0, UiKit.BROWN, UiKit.FILL, 6.0)
	who.draw_texture_rect_region(_faces, Rect2(5, 7, 78, 78), Rect2(maxi(0, FACES.find(hud.player.hero)) * 160.0, 0, 160, 160))
	# الدم: شريط دايري حوالين الصورة، بينقص مع عقارب الساعة
	var hp: float = hud.life.arms.hp() / 100.0
	who.draw_arc(Vector2(44, 46), 41.5, 0.0, TAU, 40, Color("2a1712"), 7.0)
	if hp > 0.0: who.draw_arc(Vector2(44, 46), 41.5, -PI * 0.5, -PI * 0.5 + TAU * hp, maxi(3, ceili(40 * hp)), blood(hp), 6.0)
	_put(who, 800, x, 23, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)

static func blood(k: float) -> Color: return Color("d23a22").lerp(Color("e0a92e"), clampf((k - 0.25) / 0.3, 0.0, 1.0)).lerp(Color("5fae3c"), clampf((k - 0.55) / 0.25, 0.0, 1.0))

func _draw_needs() -> void:
	if hud.life == null: return
	needs.draw_style_box(_strip, Rect2(Vector2.ZERO, needs.size))
	var i := 0
	for k: String in Living.NEEDS:
		var at := Vector2(47 + i * 32, 15)
		if hud.life.need(k) > Living.LOW: RoundBtn.icon(needs, ICON[k], at, 20.0, LifePanel.COL[k])
		else:
			var on := _lit()
			RoundBtn.disc(needs, at, 16.0, UiKit.RED if on else Color("6e2018"), Color("ffd9a0") if on else UiKit.CLAY, 2.0, 0.0)
			RoundBtn.icon(needs, ICON[k], at, 19.0, Color.WHITE if on else Color("e0b8a8"))
		i += 1

func _draw_box() -> void:
	if hud.life == null: return
	box.draw_style_box(_strip, Rect2(Vector2.ZERO, box.size))
	var y := 8.0
	for k: String in Living.NEEDS:
		var v := hud.life.need(k)
		var low := v <= Living.LOW
		RoundBtn.dot(box, Vector2(265, y + 21), 17.0, UiKit.RED if low else Color("22324e"))
		RoundBtn.icon(box, ICON[k], Vector2(265, y + 21), 22.0, Color.WHITE if low else LifePanel.COL[k])
		RoundBtn.bar(box, Rect2(10, y + 29, 228, 9), Color("2a3a56"))
		RoundBtn.bar(box, Rect2(238 - 2.28 * v, y + 29, 2.28 * v, 9), Color("e0452f") if low else LifePanel.COL[k])
		y += 48.0
	y = 8.0
	for k: String in Living.NEEDS:
		var n := roundi(hud.life.need(k))
		var low := hud.life.need(k) <= Living.LOW
		_put(box, 800, 118, y + 12, Living.NEEDS[k], HORIZONTAL_ALIGNMENT_RIGHT, 120, 18, UiKit.SAND)
		_put(box, 700, 10, y + 13, "ناقصك %d" % (100 - n) if low else "%d من 100" % n, HORIZONTAL_ALIGNMENT_LEFT, 116, 16, UiKit.WARN if low else UiKit.GOLD)
		y += 48.0

func _draw_clock() -> void:
	clock.draw_style_box(_strip, Rect2(Vector2.ZERO, clock.size))
	_put(clock, 800, 4, 14, "%s %s" % [WorldClock.clock_text(), WorldClock.part_text()], HORIZONTAL_ALIGNMENT_CENTER, CLOCK.x - 8, 20, UiKit.GOLD)
	_put(clock, 600, 4, 34, WorldClock.date_text(), HORIZONTAL_ALIGNMENT_CENTER, CLOCK.x - 8, 15, UiKit.SAND)

# ------------------------------------------------------------------ سطر المشوار
## [الكلام، ماشي صاح؟، لفّة]: اللفّة القريبة، أو الشايلو ولي وين وكم باقي. طلع من الدرب: بالطوبي
func _line() -> Array:
	var g := hud.guide
	if g.state == NavGuide.BACK: return ["لف وارجع، الدرب وراك", false, 0]
	if g.state == NavGuide.OFF_ROUTE: return ["طلعت من الدرب", false, 0]
	if g.turn != 0 and g.turn_m < (170.0 if hud.on_moto else 60.0):
		return ["لف %s" % ("يمين" if g.turn > 0 else "شمال") + (" • " + UiKit.dist(g.turn_m) if g.turn_m > 22.0 else ""), true, g.turn]
	return [_fit(_title(), " • " + UiKit.dist(g.left_m)), true, 0]

## الأمانة الماشي بيها، أو الركاب، أو اسم المكان
func _title() -> String:
	var g := hud.guide
	var j := hud.life.job()
	if not j.is_empty() and g.dest.distance_to(Vector2(j["x"], j["z"])) < 1.0: return j["what"]
	if hud.life.errands.is_fare() and g.dest_name == hud.life.errands.step()["to"]: return "ركاب " + g.dest_name
	return g.title()

## اسم طويل: بيتقص من آخرو، والمسافة بتفضل
static func _fit(t: String, tail: String) -> String:
	var f := UiKit.font(700)
	var wide := func(s: String) -> bool: return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > JOB_MAX - 54.0
	if not wide.call(t + tail): return t + tail
	while t.length() > 1 and wide.call(t + "…" + tail): t = t.left(-1).strip_edges()
	return t + "…" + tail

func _draw_job() -> void:
	if not _keys.has(job): return
	job.draw_style_box(_strip, Rect2(Vector2.ZERO, job.size))
	job.draw_style_box(_gold if _right_way else _clay, Rect2(6, 4, 28, 28))
	_put(job, 700, 42, 18, _keys[job][0], HORIZONTAL_ALIGNMENT_RIGHT, job.size.x - 54.0, 17, UiKit.SAND if _right_way else UiKit.WARN)
	_arrow.queue_redraw()

## زاوية الدرب من وشّ الكاميرا
func _aim() -> float:
	var pl: Player = hud.player
	var d := (hud.guide.aim() - Vector2(pl.pos.x, pl.pos.z)).normalized()
	var f := Vector2(-sin(pl.yaw), -cos(pl.yaw))
	return atan2(d.dot(Vector2(-f.y, f.x)), d.dot(f))
