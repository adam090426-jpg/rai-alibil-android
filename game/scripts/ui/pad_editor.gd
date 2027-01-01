class_name PadEditor
extends Control
## «رتّب الأزرار»: الحجم، واليد، وسحب أي زرار للمكان البيريّح. الحساب في core/pad_layout.gd.

signal closed

var hud: Hud
var mode := "foot"
var ghosts := {}                         # اسم ← زرار بيتسحب
var _skin: BtnSkin
var _card := Panel.new()
var _opts := {}                          # مفتاح ← زرار الاختيار
var _hint: Label
var _drag := ""
var _grab := Vector2.ZERO

func _init(h: Hud) -> void:
	hud = h
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_skin = BtnSkin.new(UiKit.font(700))
	add_child(_skin)
	for a: Array in [["run", "جري", "run"], ["jump", "قفز", "jump"], ["act", "المكان", "shop"], ["mount", "ركوب", "camel"], ["gas", "بنزين", "gas"], ["brake", "فرامل", "brake"], ["mode", "عالي", "fast"], ["horn", "بوري", "horn"], ["hand", "يد", "hbrake"], ["fire", "اضرب", "gun"], ["aim", "صوّب", "aim"], ["gun", "السلاح", "gun"]]:
		var b := RoundBtn.new(a[1], a[2], PadLayout.D[a[0]])
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(b); _skin.add(b)
		b.kind = {"act": "act", "gas": "go", "brake": "stop", "fire": "stop"}.get(a[0], "")
		if PadLayout.SLAB.has(a[0]): b.slab = PadLayout.SLAB[a[0]]; b.bars = 4 if a[0] == "gas" else 3
		ghosts[a[0]] = b
	_hint = UiKit.label("اسحب أي زرار للمكان البيريّحك", 21, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	_hint.add_theme_stylebox_override("normal", UiKit.strip(12))
	add_child(_hint)
	UiKit.dress(_card)
	add_child(_card)
	for a: Array in [["large", "كبيرة"], ["medium", "وسط"], ["small", "صغيرة"], ["right", "يد يمين"], ["left", "يد شمال"], ["foot", "على رجليك"], ["moto", "فوق الموتر"], ["arm", "بالسلاح"], ["reset", "رجّع الأول"], ["done", "تمام"]]:
		var b := UiKit.tight(UiKit.button(a[1], false, 21, "go" if a[0] == "done" else ""))
		if a[0] == "done": UiKit.icon(b, "check", 22)
		b.pressed.connect(_choose.bind(a[0]))
		_card.add_child(b)
		_opts[a[0]] = b
	resized.connect(func() -> void: if visible: arrange())

func open() -> void:
	mode = "moto" if hud.on_moto else ("arm" if hud.armed else "foot")
	visible = true
	hud.skin.visible = false; hud.joy_draw.visible = false; hud.moto_hud.dial.visible = false
	move_to_front()
	arrange()

func close() -> void:
	if not visible: return
	visible = false; _drag = ""
	hud.skin.visible = true; hud.joy_draw.visible = true; hud.moto_hud.dial.visible = not hud.player.inside
	GraphicsSettings.save_pad()
	hud.pad_changed()
	closed.emit()

func _choose(id: String) -> void:
	match id:
		"done": close(); return
		"reset": PadLayout.reset()
		"right", "left": PadLayout.left = id == "left"
		"foot", "moto", "arm": mode = id
		_: PadLayout.size = id
	arrange()

func arrange() -> void:
	var vs := size
	var w := minf(clampf(vs.x - 2.0 * (hud.SAFE_X + 286.0), 660.0, 940.0), vs.x - 2.0 * hud.SAFE_X)
	_card.size = Vector2(w, 134)
	_card.position = Vector2((vs.x - w) * 0.5, hud.SAFE_Y)
	# الصف الأول: الحجم واليد. التاني: على رجليك أو الموتر، ورجوع، وتمام
	var r1 := ["large", "medium", "small", "right", "left"]
	var r2 := ["foot", "moto", "arm", "reset", "done"] if PadLayout.has_gun else ["foot", "moto", "reset", "done"]
	_opts["arm"].visible = PadLayout.has_gun
	for row: Array in [[r1, 14.0], [r2, 72.0]]:
		var bw: float = (w - 36.0 - (row[0].size() - 1) * 14.0) / row[0].size()
		for i in row[0].size():
			var b: Button = _opts[row[0][i]]
			b.position = Vector2(w - 18.0 - bw - i * (bw + 14.0), row[1]); b.size = Vector2(bw, 46)
	for id: String in ["large", "medium", "small"]: UiKit.style(_opts[id], PadLayout.size == id)
	UiKit.style(_opts["right"], not PadLayout.left); UiKit.style(_opts["left"], PadLayout.left)
	UiKit.style(_opts["foot"], mode == "foot"); UiKit.style(_opts["moto"], mode == "moto"); UiKit.style(_opts["arm"], mode == "arm")
	var r := _frame()                      # الكلام على حد الإطار من فوق
	_hint.size = Vector2(_hint.get_minimum_size().x + 12.0, 44)
	_hint.position = Vector2(r.get_center().x - _hint.size.x * 0.5, maxf(r.position.y - _hint.size.y * 0.5, _card.position.y + _card.size.y + 10.0)).round()
	_seat()
	queue_redraw()

func _seat() -> void:
	var at := PadLayout.place(mode, size, hud.SAFE_X, hud.SAFE_Y)
	for n: String in ghosts:
		var b: RoundBtn = ghosts[n]
		b.visible = at.has(n)
		if n == "mount": b.icon_name = "down" if mode == "moto" else "camel"; b.text = "انزل" if mode == "moto" else "اركب"; b.kind = "brown" if mode == "moto" else "go"
		if n == "act": b.icon_name = "sack" if mode == "moto" else "shop"; b.text = "سلّم" if mode == "moto" else "المكان"
		if at.has(n) and n != _drag: hud.put_round(b, at[n])

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			for n: String in ghosts:
				var b: RoundBtn = ghosts[n]
				var c := b.position + b.size * 0.5
				if b.visible and c.distance_to(e.position) < b.size.x * 0.5 + 8.0: _drag = n; _grab = c - e.position; b.held = true
		elif _drag != "":
			var b: RoundBtn = ghosts[_drag]
			b.held = false
			PadLayout.drop(mode, _drag, b.position + b.size * 0.5, size, hud.SAFE_X, hud.SAFE_Y)
			_drag = ""
			_seat()
	elif e is InputEventMouseMotion and _drag != "":
		var b: RoundBtn = ghosts[_drag]
		b.position = ((e as InputEventMouseMotion).position + _grab).clamp(b.size * 0.5, size - b.size * 0.5) - b.size * 0.5

## المكان المسموح للأزرار
func _frame() -> Rect2:
	var a := PadLayout.area(size, hud.SAFE_X, hud.SAFE_Y, 0.0)
	return Rect2(PadLayout.to_screen(a.position, size, hud.SAFE_X, hud.SAFE_Y), Vector2.ZERO).expand(PadLayout.to_screen(a.end, size, hud.SAFE_X, hud.SAFE_Y))

func _draw() -> void:
	var r := _frame()
	var at := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	draw_rect(r, UiKit.DEEP, false, 5.0)
	for i in 4: draw_dashed_line(at[i], at[(i + 1) % 4], UiKit.GOLD, 3.0, 14.0)
	Hud.draw_stick(self, hud._joy_rest(), hud._joy_rest())
