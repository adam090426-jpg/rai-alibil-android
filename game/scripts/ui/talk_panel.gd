class_name TalkPanel
extends Control
## شاشة الحوار: الاسم والكلام يمين، والاختيارات شمال. القواعد في core/talk.gd والكلام في data/people.json.

const W := 1100.0
const H := 262.0
const SIDE := -0.75                      # الكاميرا من الجنب شوية عشان الاتنين يظهرو

var hud: Hud
var talk: Talk
var buttons: Array[Button] = []
var _card := Panel.new()
var _name: Label
var _say: Label
var _got: Label
var _view := Vector3.ZERO                # زاوية ومسافة الكاميرا قبل الكلام: بترجع زي ما كانت

func _init(h: Hud) -> void:
	hud = h
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_card.add_theme_stylebox_override("panel", UiKit.box(Color(0.11, 0.06, 0.03, 0.99), UiKit.GOLD, 22))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_card.size = Vector2(W, H)
	_name = UiKit.label("", 28, UiKit.GOLD)
	UiKit.put(_card, _name, Rect2(W - 30 - 560, 12, 560, 48))
	_say = UiKit.label("", 27)
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	UiKit.put(_card, _say, Rect2(W - 30 - 560, 70, 560, 140))
	_got = UiKit.label("", 21, UiKit.GREEN)
	UiKit.put(_card, _got, Rect2(W - 30 - 560, H - 46, 560, 36))
	for i in 3:
		var b := UiKit.button("", false, 24)
		b.pressed.connect(_pick.bind(i))
		UiKit.put(_card, b, Rect2(24, 20 + i * 76, 440, 68))
		buttons.append(b)

func open(t: Talk, id: String) -> void:
	talk = t
	if not talk.start(id): return
	visible = true
	move_to_front()
	_place()
	_show()
	var pl: Player = hud.player
	var o: Folk.One = hud.life.main.folk.find(id)
	var to := o.at - Vector2(pl.pos.x, pl.pos.z)
	_view = Vector3(pl.yaw, pl.pitch, pl.dist)
	pl.heading = atan2(to.x, to.y)
	pl.yaw = pl.heading + PI + SIDE; pl.pitch = 0.2; pl.dist = 4.4
	pl.cam.v_offset = -0.75                  # يطلعو فوق اللوحة

func close() -> void:
	if not visible: return
	visible = false
	talk.stop()
	hud.player.cam.v_offset = 0.0
	hud.player.yaw = _view.x; hud.player.pitch = _view.y; hud.player.dist = _view.z

## لو بعد (لوحة مفاتيح مثلاً): الكلام بيقيف
func _process(_dt: float) -> void:
	if visible and hud.life.main.folk.find(talk.who).at.distance_to(Vector2(hud.player.pos.x, hud.player.pos.z)) > 6.0: close()

func _pick(i: int) -> void:
	if talk.choose(i): _show()
	else:
		var g := talk.got
		close()
		if g != "": hud._say(g)

func _show() -> void:
	var p: Dictionary = Talk.people()[talk.who]
	_name.text = "%s • %s" % [p["name"], p["who"]]
	_say.text = talk.say
	_got.text = talk.got
	var n := talk.answers.size()
	for i in buttons.size():
		buttons[i].visible = i < n
		if i >= n: continue
		buttons[i].text = talk.answers[i]["text"]
		buttons[i].position.y = (H - n * 68.0 - (n - 1) * 8.0) * 0.5 + i * 76.0

func _place() -> void:
	_card.position = Vector2((size.x - W) * 0.5, size.y - H - 14.0).round()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED: _place()
