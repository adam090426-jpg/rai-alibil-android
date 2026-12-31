class_name TalkPanel
extends Control
## شاشة الحوار زي الرسمة art/ui/design/talk.jpg: وش المتكلم يمين واسمو في لافتة دهبية، وكلامو في النص، والاختيارات شمال. القواعد في core/talk.gd والكلام في data/people.json.

const H := 214.0
const FACES := {"um": 2, "bashir": 3}      # مكان الوش في faces.png (core/icon_maker.gd)
const PIC := {"um": UiKit.LEAF, "bashir": UiKit.FILL}
const SIDE := -0.75                      # الكاميرا من الجنب شوية عشان الاتنين يظهرو

var hud: Hud
var talk: Talk
var buttons: Array[Button] = []
var _card := Panel.new()
var _w := 1300.0
var _name: Label
var _say: Label
var _face := Control.new()
var _faces: Texture2D = load("res://assets/ui/faces.png")
var _got: Label
var _view := Vector3.ZERO                # زاوية ومسافة الكاميرا قبل الكلام: بترجع زي ما كانت

func _init(h: Hud) -> void:
	hud = h
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	UiKit.dress(_card)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	_card.add_child(_face)
	_name = UiKit.bold(UiKit.label("", 20, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER))
	var tag := UiKit.box(UiKit.FILL, UiKit.GOLD, 9, 3)
	tag.shadow_color = UiKit.DEEP; tag.shadow_size = 3
	_name.add_theme_stylebox_override("normal", tag)
	_card.add_child(_name)
	_say = UiKit.label("", 26)
	_say.add_theme_constant_override("line_spacing", LEAD)
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_card.add_child(_say)
	_got = UiKit.bold(UiKit.label("", 20, UiKit.GREEN), 700)
	_card.add_child(_got)
	for i in 3:
		var b := UiKit.icon(UiKit.tight(UiKit.button("", false, 23)), "talk", 26)
		b.pressed.connect(_pick.bind(i))
		_card.add_child(b)
		buttons.append(b)

func open(t: Talk, id: String) -> void:
	talk = t
	if not talk.start(id): return
	_clear(true)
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
	_clear(false)
	talk.stop()
	hud.player.cam.v_offset = 0.0
	hud.player.yaw = _view.x; hud.player.pitch = _view.y; hud.player.dist = _view.z

## أزرار اللعب بتختفي وقت الكلام، وبترجع زي ما كانت
var _was := {}
func _clear(on: bool) -> void:
	if on: for c: Control in ([hud.skin, hud.joy_draw] if _was.is_empty() else []): _was[c] = c.visible; c.visible = false
	else:
		for c: Control in _was: c.visible = _was[c]
		_was.clear()

## لو بعد (لوحة مفاتيح مثلاً): الكلام بيقيف
func _process(_dt: float) -> void:
	if visible and hud.life.main.folk.find(talk.who).at.distance_to(Vector2(hud.player.pos.x, hud.player.pos.z)) > 6.0: close()

func _pick(i: int) -> void:
	if talk.choose(i): _show()
	else:
		var g := talk.got
		close()
		if g != "": hud._say(g, "", "talk")

func _show() -> void:
	var p: Dictionary = Talk.people()[talk.who]
	_name.text = "%s • %s" % [p["name"], p["who"]]
	_face.queue_redraw()
	_say.text = talk.say
	_got.text = talk.got
	var n := talk.answers.size()
	var bw := 430.0 if _w > 1150.0 else 360.0
	var bh := 68.0 if n < 3 else 56.0
	var gap := 18.0 if n < 3 else 10.0
	for i in buttons.size():
		buttons[i].visible = i < n
		if i >= n: continue
		var t: String = talk.answers[i]["text"]
		var fs := 23
		while fs > 15 and Pages.wide(700, t, fs) > bw - 70.0: fs -= 1
		buttons[i].add_theme_font_size_override("font_size", fs)
		UiKit.say(buttons[i], t)
		UiKit.put(_card, buttons[i], Rect2(32, (H - n * bh - (n - 1) * gap) * 0.5 + i * (bh + gap), bw, bh))
	# الكلام بين الوش والاختيارات: الطويل بيصغر لحدي ما يدخل
	var r := Rect2(32 + bw + 28, 38, _w - 226.0 - (32 + bw + 28), H - 38.0 - (44.0 if talk.got != "" else 16.0))
	var fs := 27
	while fs > 17 and _tall(fs, r.size.x) > r.size.y: fs -= 1
	_say.add_theme_font_size_override("font_size", fs)
	_say.custom_minimum_size.x = r.size.x
	UiKit.put(_card, _say, r)
	UiKit.seat(_card, _got, Rect2(r.position.x, H - 48.0, r.size.x, 32))
	var nw := Pages.wide(800, _name.text, 20) + 44.0
	UiKit.seat(_card, _name, Rect2(_w - 226.0 - nw, -20, nw, 42))

const LEAD := -11
func _tall(fs: int, w: float) -> float:
	var f := _say.get_theme_font("font")
	var one := f.get_height(fs)
	return roundf(f.get_multiline_string_size(_say.text, HORIZONTAL_ALIGNMENT_RIGHT, w, fs).y / one) * (one + LEAD)

func _draw_face() -> void:
	if talk == null: return
	var c := _face.size * 0.5
	RoundBtn.disc(_face, c, c.x - 3.0, UiKit.BROWN, UiKit.GOLD, 5.0)
	var i: int = FACES.get(talk.who, -1)
	if i >= 0: _face.draw_texture_rect_region(_faces, Rect2(Vector2(8, 8), _face.size - Vector2(16, 16)), Rect2(i * 160.0, 0, 160, 160))
	else: RoundBtn.icon(_face, "talk", c, 80, UiKit.GOLD)

func _place() -> void:
	_w = clampf(size.x - 2.0 * hud.SAFE_X, 900.0, 1300.0)
	_card.size = Vector2(_w, H)
	var k := minf(1.0, (size.x - 40.0) / _w)  # في شاشة التابلت الضيقة بتصغر كلها عشان الاختيارات ما تطلع برّه
	_card.scale = Vector2.ONE * k
	_card.position = Vector2((size.x - _w * k) * 0.5, size.y - H * k - 20.0).round()
	UiKit.put(_card, _face, Rect2(_w - 206, (H - 184.0) * 0.5, 184, 184))
	if talk and talk.who != "" and visible: _show()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED: _place()
