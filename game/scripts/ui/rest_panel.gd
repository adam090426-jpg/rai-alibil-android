class_name RestPanel
extends Control
## «ارتاح»: بتفتح من زرار القمر. النوم أو الانتظار لحدي وقت معيّن، والشاشة بتضلّم وترجع.
## وعلى سرير بيتو (core/homes.gd): بيختار كم ساعة، وبيرقد في السرير، والراحة بتزيد أسرع.

const H := 520.0
const PAD := 30.0
const HOURS := [5, 8, 10]
const TIMES := [["الفجر", 5.7, "sun", "4b6fa8"], ["الضهر", 12.0, "sun", "d9a441"], ["العصر", 15.5, "sun", "d2612e"], ["المغرب", 17.8, "moon", "7c3014"]]

var hud: Hud
var buttons: Array[Button] = []
var _card: Panel
var _title: Label
var _no: Button
var _time: Button
var _picks: Array[Button] = []
var _w := 1000.0                         # عرض اللوحة: بيصغر مع الشاشة
var _bed := Control.new()                # أزرار السرير
var _count: Label
var _go: Button
var home := {}                           # البيت النايم فيهو، أو {}
var hours := 8
var _info: Label
var _dark: ColorRect
var busy := false

func _init(h: Hud) -> void:
	hud = h
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_card = Panel.new()
	UiKit.dress(_card)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visibility_changed.connect(queue_redraw)
	_card.draw.connect(func() -> void: UiKit.pattern(_card, Vector2(PAD, 82), _w - PAD * 2.0))
	add_child(_card)
	_title = UiKit.bold(UiKit.label("", 35, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER), 900)
	_info = UiKit.label("", 21, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	_card.add_child(_title); _card.add_child(_info)
	for i in TIMES.size():
		var b := UiKit.button("", false, 27)
		b.set_meta("says", TIMES[i][0])
		b.pressed.connect(rest.bind(float(TIMES[i][1])))
		b.draw.connect(_draw_time.bind(b, TIMES[i]))
		_card.add_child(b)
		buttons.append(b)
	_make_bed()
	var no := UiKit.button("ما هسه", false, 26)
	no.pressed.connect(close)
	_card.add_child(no)
	buttons.append(no); _no = no
	_time = UiKit.icon(UiKit.button("سرعة الوقت والمواسم", false, 24), "clock", 32)
	_time.pressed.connect(func() -> void: close(); hud.open_time())
	_card.add_child(_time); buttons.append(_time)
	_dark = ColorRect.new()
	_dark.color = Color(0.02, 0.015, 0.03, 0.0)
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dark)

func open(house := {}) -> void:
	home = house
	_title.text = "ارتاح لحدي متين؟" if home.is_empty() else "تنوم كم ساعة؟"
	_bed.visible = not home.is_empty()
	for i in TIMES.size(): buttons[i].visible = home.is_empty()
	_set_hours(8 if WorldClock.is_night() or WorldClock.hour > 18.0 else 5)
	_info.text = "الساعة %s • %s" % [WorldClock.clock_text(), WorldClock.date_text()]
	visible = true
	_card.visible = true
	move_to_front()
	_place()

func close() -> void:
	if not busy: visible = false

## الصفحة مغطية الدنيا كلها. لما ينوم أو الشاشة تضلّم، الدنيا بترجع تترسم (main.gd)
func covers() -> bool: return visible and _card.visible

## كرت الوقت: دايرة بلون السما في الوقت داك
func _draw_time(b: Button, t: Array) -> void:
	var y := 3.0 if b.button_pressed or b.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED] else 0.0
	var c := Vector2(b.size.x * 0.5, 78.0 + y)
	var r := minf(52.0, b.size.x * 0.3)
	RoundBtn.disc(b, c, r, Color(str(t[3])), UiKit.GOLD, 4.0, 0.0)
	RoundBtn.icon(b, t[2], c, r * 1.2, UiKit.INK if t[0] == "الضهر" else UiKit.SAND)
	Pages.word(b, 800, Rect2(6, 0, b.size.x - 12.0, 1), 170.0 + y, t[0], 27, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)

func _make_bed() -> void:
	_bed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_bed)
	for i in HOURS.size():
		var b := UiKit.button("%d ساعات" % HOURS[i], false, 26)
		b.pressed.connect(_set_hours.bind(HOURS[i]))
		_bed.add_child(b); _picks.append(b)
	_count = UiKit.bold(UiKit.label("", 27, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER), 700)
	_count.add_theme_constant_override("line_spacing", -18)
	_count.add_theme_stylebox_override("normal", UiKit.strip(12, UiKit.LINE))
	_bed.add_child(_count)
	for q: Array in [["plus", 1], ["minus", -1]]:
		var b := UiKit.icon(UiKit.button(""), q[0], 40)
		b.pressed.connect(func() -> void: _set_hours(hours + q[1]))
		_bed.add_child(b); _picks.append(b)
	_go = UiKit.icon(UiKit.button("نوم", true, 29), "bed", 36)
	_go.pressed.connect(func() -> void: rest(fposmod(WorldClock.hour + hours, 24.0)))
	_bed.add_child(_go)

func _set_hours(n: int) -> void:
	hours = clampi(n, 1, 12)
	for i in HOURS.size(): UiKit.style(_picks[i], HOURS[i] == hours)
	_count.text = "%s\nبتصحى الساعة %s" % [HerdBook.count(hours, "ساعة", "ساعتين", "ساعات", "ساعة"), WorldClock.text_at(WorldClock.hour + hours)]

## الشاشة بتضلّم، نعمل الشغلة، وبعدها ترجع (الوصول السريع)
func fade(f: Callable) -> Tween:
	busy = true; visible = true; _card.visible = false
	move_to_front()
	var tw := create_tween()
	tw.tween_property(_dark, "color:a", 1.0, 0.45)
	tw.tween_callback(f)
	tw.tween_interval(0.45)
	tw.tween_property(_dark, "color:a", 0.0, 0.7)
	tw.tween_callback(func() -> void: busy = false; visible = false)
	return tw

func rest(h: float) -> void:
	if busy: return
	busy = true
	_card.visible = false
	var tw := create_tween()
	if not home.is_empty():                  # بيرقد في السرير قدامك، وبعدها الشاشة بتضلّم
		hud.player.lie_down(home)
		tw.tween_interval(1.4)
	tw.tween_property(_dark, "color:a", 1.0, 0.7)
	tw.tween_callback(func() -> void:
		hud.life.skipped(WorldClock.skip_to(h), 1 if home.is_empty() else 3)
		if not home.is_empty(): hud.player.sit_up(home))
	tw.tween_interval(0.5)
	tw.tween_property(_dark, "color:a", 0.0, 0.9)
	if not home.is_empty():                  # صحى قاعد على طرف السرير، وبعد شوية بيقيف
		tw.tween_interval(1.3)
		tw.tween_callback(hud.player.get_up.bind(home, true))
	await tw.finished
	busy = false
	visible = false
	hud._say("%s • %s" % [WorldClock.part_text(), WorldClock.date_text()], "", "clock")

func _place() -> void:
	_w = minf(1000.0, size.x - 2.0 * hud.SAFE_X)
	_card.size = Vector2(_w, H)
	_card.position = ((size - _card.size) * 0.5).round()
	_card.queue_redraw()
	UiKit.seat(_card, _title, Rect2(0, 18, _w, 60))
	UiKit.seat(_card, _info, Rect2(0, 104, _w, 36))
	var bw := (_w - PAD * 2.0 - 3 * 20.0) / 4.0
	for i in TIMES.size(): UiKit.put(_card, buttons[i], Rect2(_w - PAD - bw - i * (bw + 20.0), 156, bw, 214))
	var half := (_w - PAD * 2.0 - 20.0) * 0.5
	_time.visible = home.is_empty()
	UiKit.put(_card, _time, Rect2(_w - PAD - half, H - 108, half, 72))
	if home.is_empty(): UiKit.put(_card, _no, Rect2(PAD, H - 108, half, 72))
	else: UiKit.put(_card, _no, Rect2(PAD, H - 108, half, 72))
	UiKit.put(_card, _bed, Rect2(0, 0, _w, H)); _card.move_child(_bed, 0)
	bw = (_w - PAD * 2.0 - 2 * 20.0) / 3.0
	for i in HOURS.size(): UiKit.put(_bed, _picks[i], Rect2(_w - PAD - bw - i * (bw + 20.0), 156, bw, 78))
	UiKit.put(_bed, _picks[3], Rect2(_w - PAD - 104, 262, 104, 104)); UiKit.put(_bed, _picks[4], Rect2(PAD, 262, 104, 104))
	UiKit.put(_bed, _count, Rect2(PAD + 124, 262, _w - PAD * 2.0 - 248, 104))
	UiKit.put(_bed, _go, Rect2(_w - PAD - half, H - 108, half, 72))
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _card: _place()

## الصفحة لونها ثابت، إلا وقت الشاشة بتضلّم: الدنيا بتبان تحت
func _draw() -> void:
	if _card.visible: UiKit.page(self, size)
