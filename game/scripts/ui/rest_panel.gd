class_name RestPanel
extends Control
## «ارتاح»: بتفتح من زرار الساعة. النوم أو الانتظار لحدي وقت معيّن، والشاشة بتضلّم وترجع.
## وعلى سرير بيتو (core/homes.gd): بيختار كم ساعة، وبيرقد في السرير، والراحة بتزيد أسرع.

const W := 620.0
const H := 430.0
const HOURS := [5, 8, 10]
const TIMES := [["الفجر", 5.7], ["الضهر", 12.0], ["العصر", 15.5], ["المغرب", 17.8]]

var hud: Hud
var buttons: Array[Button] = []
var _card: Panel
var _title: Label
var _no: Button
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
	_card.add_theme_stylebox_override("panel", UiKit.box(Color(0.11, 0.06, 0.03, 0.97), UiKit.GOLD, 24))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_card.size = Vector2(W, H)
	_title = UiKit.label("", 34, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.put(_card, _title, Rect2(0, 16, W, 54))
	_info = UiKit.label("", 22, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.put(_card, _info, Rect2(0, 74, W, 36))
	for i in TIMES.size():
		var b := UiKit.button(str(TIMES[i][0]), false, 28)
		b.pressed.connect(rest.bind(float(TIMES[i][1])))
		UiKit.put(_card, b, Rect2(W - 40 - 262 - (i % 2) * 278, 126 + (i / 2) * 92, 262, 78))
		buttons.append(b)
	_make_bed()
	var no := UiKit.button("ما هسه", false, 24)
	no.pressed.connect(close)
	UiKit.put(_card, no, Rect2(W / 2 - 110, H - 88, 220, 66))
	buttons.append(no); _no = no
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
	_no.position.x = W / 2 - 110 if home.is_empty() else W - 40 - 180
	_no.size.x = 220 if home.is_empty() else 180
	_set_hours(8 if WorldClock.is_night() or WorldClock.hour > 18.0 else 5)
	_info.text = "الساعة %s • %s" % [WorldClock.clock_text(), WorldClock.date_text()]
	visible = true
	_card.visible = true
	move_to_front()
	_place()

func close() -> void:
	if not busy: visible = false

func _make_bed() -> void:
	_bed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(_card, _bed, Rect2(0, 0, W, H))
	for i in HOURS.size():
		var b := UiKit.button("%d ساعات" % HOURS[i], false, 26)
		b.pressed.connect(_set_hours.bind(HOURS[i]))
		UiKit.put(_bed, b, Rect2(W - 40 - 172 - i * 184, 122, 172, 70))
	_count = UiKit.label("", 30, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.put(_bed, _count, Rect2(130, 208, W - 260, 84))
	for q: Array in [["+", W - 40 - 78, 1], ["−", 40.0, -1]]:
		var b := UiKit.button(q[0], false, 40)
		b.pressed.connect(func() -> void: _set_hours(hours + q[2]))
		UiKit.put(_bed, b, Rect2(q[1], 210, 78, 78))
	_go = UiKit.button("نوم", true, 30)
	_go.pressed.connect(func() -> void: rest(fposmod(WorldClock.hour + hours, 24.0)))
	UiKit.put(_bed, _go, Rect2(40, H - 92, 340, 72))

func _set_hours(n: int) -> void:
	hours = clampi(n, 1, 12)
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
	hud._say("%s • %s" % [WorldClock.part_text(), WorldClock.date_text()])

func _place() -> void:
	_card.position = ((size - _card.size) * 0.5).round()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _card: _place()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.02, 0.01, 0.45))
