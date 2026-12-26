class_name RestPanel
extends Control
## «ارتاح»: بتفتح من زرار الساعة. النوم أو الانتظار لحدي وقت معيّن، والشاشة بتضلّم وترجع.

const W := 620.0
const H := 430.0
const TIMES := [["الفجر", 5.7], ["الضهر", 12.0], ["العصر", 15.5], ["المغرب", 17.8]]

var hud: Hud
var buttons: Array[Button] = []
var _card: Panel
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
	UiKit.put(_card, UiKit.label("ارتاح لحدي متين؟", 34, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER), Rect2(0, 16, W, 54))
	_info = UiKit.label("", 22, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.put(_card, _info, Rect2(0, 74, W, 36))
	for i in TIMES.size():
		var b := UiKit.button(str(TIMES[i][0]), false, 28)
		b.pressed.connect(rest.bind(float(TIMES[i][1])))
		UiKit.put(_card, b, Rect2(W - 40 - 262 - (i % 2) * 278, 126 + (i / 2) * 92, 262, 78))
		buttons.append(b)
	var no := UiKit.button("ما هسه", false, 24)
	no.pressed.connect(close)
	UiKit.put(_card, no, Rect2(W / 2 - 110, H - 88, 220, 66))
	buttons.append(no)
	_dark = ColorRect.new()
	_dark.color = Color(0.02, 0.015, 0.03, 0.0)
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dark)

func open() -> void:
	_info.text = "الساعة %s • %s" % [WorldClock.clock_text(), WorldClock.date_text()]
	visible = true
	_card.visible = true
	move_to_front()
	_place()

func close() -> void:
	if not busy: visible = false

func rest(h: float) -> void:
	if busy: return
	busy = true
	_card.visible = false
	var tw := create_tween()
	tw.tween_property(_dark, "color:a", 1.0, 0.7)
	tw.tween_callback(func() -> void: hud.life.skipped(WorldClock.skip_to(h), 1))
	tw.tween_interval(0.5)
	tw.tween_property(_dark, "color:a", 0.0, 0.9)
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
