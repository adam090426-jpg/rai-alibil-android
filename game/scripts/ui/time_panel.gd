class_name TimePanel
extends Control
## «الوقت والمواسم»: من لمسة على الساعة، أو من «راحة». فوق: اليوم يكون كم دقيقة (كلام صاحب اللعبة 2026-12-31).
## تحت: السنة كلها (12 يوم لعب) من اليمين للشمال، وكل محصول متين بينمو ومتين بينضج، وخط «هسه».
## المانجو من نفس حساب اللعبة (Groves.season_at). الباقي عرض بس، لسه ما بيتزرع ولا بيتباع (docs/MANGO_RESEARCH.md 9).

const PAD := 34.0
const NAME_W := 170.0
const SIDE_W := 292.0
const TOP := 318.0                       # أول الجدول
const ROW := 48.0
## الشهر: 5 = أول يونيو … 17 = آخر مايو. [الاسم، بداية النمو، النضج، النهاية، اللون، شغال في اللعبة]
const CROPS := [
	["مانجو الخريف", 0, 0, 0, "e39a2d", true],
	["السمسم", 6.0, 9.3, 10.8, "e8d9a8", false],
	["الذرة", 6.0, 10.0, 13.0, "c4572e", false],
	["الصمغ", 9.5, 11.0, 14.5, "d2a05a", false],
	["مانجو الصيف", 0, 0, 0, "e39a2d", true]]
const MONTHS := ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]
const SEASON_COL := ["3f6b3a", "3c5f86", "9a5a26"]

var hud: Hud
var buttons: Array[Button] = []
var _card := Control.new()
var _title: Label
var _info: Label
var _note: Label
var _x: Button

func _init(h: Hud) -> void:
	hud = h
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.draw.connect(_paint)
	add_child(_card)
	_title = UiKit.bold(UiKit.label("الوقت والمواسم", 34, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER), 900)
	_info = UiKit.label("", 21, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	_note = UiKit.label("", 19, UiKit.DUST, HORIZONTAL_ALIGNMENT_CENTER)
	for l: Label in [_title, _info, _note]: _card.add_child(l)
	for n: int in WorldClock.DAY_LENGTHS:
		var b := UiKit.button(mins(n), false, 23)
		b.pressed.connect(pick.bind(n))
		_card.add_child(b); buttons.append(b)
	_x = UiKit.button("تمام", true, 25)
	_x.pressed.connect(close)
	_card.add_child(_x); buttons.append(_x)

static func mins(n: int) -> String: return HerdBook.count(n, "دقيقة", "دقيقتين", "دقايق", "دقيقة")
static func span(h: float) -> String:        # ساعات لعب ← زمن حقيقي بالسرعة المختارة
	var m := WorldClock.real_min(h)
	return mins(maxi(1, roundi(m))) if m < 90.0 else HerdBook.count(roundi(m / 60.0), "ساعة", "ساعتين", "ساعات", "ساعة")

func open() -> void:
	visible = true
	move_to_front()
	refresh(); _place()

func close() -> void: visible = false

func pick(n: int) -> void:
	WorldClock.set_day(n)
	Haptic.done()
	refresh()

func refresh() -> void:
	for i in WorldClock.DAY_LENGTHS.size(): UiKit.style(buttons[i], WorldClock.DAY_LENGTHS[i] == WorldClock.day_len)
	_info.text = "الساعة %s • %s • شهر %s" % [WorldClock.clock_text(), WorldClock.date_text(), MONTHS[int(WorldClock.month) % 12]]
	_note.text = "الموسم (4 أيام) بيمشي في %s، والسنة في %s. الجوع وزمن المشاوير ما بيسرّعو معاهو" % [span(96.0), span(288.0)]
	_card.queue_redraw()

## [بداية النمو، النضج، النهاية] بالساعات من أول السنة
static func when(i: int) -> Array:
	var c: Array = CROPS[i]
	if not c[5]: return [Groves._when(c[1]), Groves._when(c[2]), Groves._when(c[3])]
	var y := WorldClock.YEAR_DAYS * 24.0
	var s := Groves.season_at(0.0 if i == 0 else 150.0)
	return [minf(s["flower"], s["from"]) if i > 0 else 0.0, fposmod(s["from"], y), minf(y, s["to"])]

## [الكلام، ناضج هسه؟]
static func state(i: int) -> Array:
	var y := WorldClock.YEAR_DAYS * 24.0
	var now := fposmod(WorldClock.t, y)
	var w := when(i)
	if now >= w[1] and now < w[2]: return ["هسه! باقي %s" % _left(w[2] - now), true]
	return ["بعد %s" % _left(fposmod(w[1] - now, y)), false]
static func _left(h: float) -> String:
	return (HerdBook.count(maxi(1, ceili(h)), "ساعة", "ساعتين", "ساعات", "ساعة") if h < 24.0 else HerdBook.count(roundi(h / 24.0), "يوم", "يومين", "أيام", "يوم")) + " (%s)" % span(h)

func _place() -> void:
	var w := size.x - 2.0 * hud.SAFE_X
	_card.position = Vector2(hud.SAFE_X, 0); _card.size = Vector2(w, size.y)
	UiKit.seat(_card, _title, Rect2(0, 14, w, 54))
	UiKit.seat(_card, _info, Rect2(0, 72, w, 34))
	var n := WorldClock.DAY_LENGTHS.size()
	var bw := (w - PAD * 2.0 - (n - 1) * 12.0) / n
	for i in n: UiKit.put(_card, buttons[i], Rect2(w - PAD - bw - i * (bw + 12.0), 150, bw, 68))
	UiKit.seat(_card, _note, Rect2(PAD, 224, w - PAD * 2.0, 32))
	UiKit.put(_card, _x, Rect2((w - 300.0) * 0.5, size.y - hud.SAFE_Y - 66.0, 300, 62))
	_card.queue_redraw(); queue_redraw()

func _paint() -> void:
	var c := _card
	var w := c.size.x
	Pages.word(c, 800, Rect2(PAD, 0, w - PAD * 2.0, 1), 130.0, "اليوم كلو يكون كم دقيقة؟", 23, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var left := PAD + SIDE_W
	var right := w - PAD - NAME_W
	var y := WorldClock.YEAR_DAYS * 24.0
	var at := func(h: float) -> float: return lerpf(right, left, h / y)
	c.draw_style_box(UiKit.card(), Rect2(PAD - 10.0, TOP - 56.0, w - PAD * 2.0 + 20.0, 56.0 + ROW * CROPS.size() + 12.0))
	for s in 3:
		var r := Rect2(at.call((s + 1) * 96.0), TOP - 48.0, (right - left) / 3.0 - 3.0, 34.0)
		c.draw_rect(r, Color(str(SEASON_COL[s])))
		Pages.word(c, 800, r, r.position.y + 17.0, WorldClock.SEASONS[s], 20, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	for i in CROPS.size():
		var q: Array = CROPS[i]
		var o := TOP + i * ROW
		var col := Color(str(q[4]))
		var t := when(i)
		var st := state(i)
		Pages.word(c, 800, Rect2(right + 10.0, 0, NAME_W - 14.0, 1), o + 24.0, q[0], 21, UiKit.GOLD if st[1] else UiKit.SAND)
		c.draw_rect(Rect2(left, o + 8.0, right - left, 32.0), Color(0, 0, 0, 0.25))
		c.draw_rect(Rect2(at.call(t[1]), o + 15.0, at.call(t[0]) - at.call(t[1]), 18.0), Color(col, 0.35))
		c.draw_rect(Rect2(at.call(t[2]), o + 8.0, at.call(t[1]) - at.call(t[2]), 32.0), col)
		Pages.word(c, 800 if st[1] else 600, Rect2(PAD, 0, SIDE_W - 12.0, 1), o + 24.0, st[0], 19, UiKit.GREEN if st[1] else UiKit.DUST, HORIZONTAL_ALIGNMENT_LEFT)
	var x: float = at.call(fposmod(WorldClock.t, y))
	c.draw_line(Vector2(x, TOP - 52.0), Vector2(x, TOP + ROW * CROPS.size() + 6.0), Color.WHITE, 4.0)
	Pages.word(c, 600, Rect2(PAD, 0, w - PAD * 2.0, 1), TOP + ROW * CROPS.size() + 32.0, "الفاتح: بينمو • الغامق: بينضج • الخط الأبيض: هسه • بين القوسين: من زمنك الحقيقي. السمسم والذرة والصمغ للعلم، شغلهم لسه ما بدا", 17, UiKit.DUST, HORIZONTAL_ALIGNMENT_CENTER)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _title and visible: _place()

func _draw() -> void: UiKit.page(self, size)
