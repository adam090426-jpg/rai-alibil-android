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
	_skin = BtnSkin.new(h.font)
	add_child(_skin)
	for a: Array in [["run", "جري", "run"], ["jump", "قفز", "jump"], ["act", "المكان", "shop"], ["mount", "ركوب", "camel"], ["gas", "بنزين", "gas"], ["brake", "فرامل", "brake"], ["mode", "عالي", "fast"], ["horn", "بوري", "horn"], ["hand", "يد", "hbrake"]]:
		var b := RoundBtn.new(a[1], a[2], PadLayout.D[a[0]])
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(b); _skin.add(b)
		ghosts[a[0]] = b
	_hint = UiKit.label("اسحب أي زرار للمكان البيريّحك", 24, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_color_override("font_outline_color", UiKit.INK)
	_hint.add_theme_constant_override("outline_size", 8)
	add_child(_hint)
	_card.add_theme_stylebox_override("panel", UiKit.box(Color(0.11, 0.06, 0.03, 0.97), UiKit.GOLD, 22))
	add_child(_card)
	for a: Array in [["large", "كبيرة"], ["medium", "وسط"], ["small", "صغيرة"], ["right", "يد يمين"], ["left", "يد شمال"], ["foot", "على رجليك"], ["moto", "فوق الموتر"], ["reset", "رجّع الأول"], ["done", "تمام"]]:
		var b := UiKit.button(a[1], a[0] == "done", 22)
		b.pressed.connect(_choose.bind(a[0]))
		_card.add_child(b)
		_opts[a[0]] = b
	resized.connect(func() -> void: if visible: arrange())

func open() -> void:
	mode = "moto" if hud.on_moto else "foot"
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
		"foot", "moto": mode = id
		_: PadLayout.size = id
	arrange()

func arrange() -> void:
	var vs := size
	var w := minf(660.0, vs.x - 2.0 * hud.SAFE_X)
	_card.size = Vector2(w, 158)
	_card.position = Vector2((vs.x - w) * 0.5, hud.SAFE_Y)
	# الصف الأول: الحجم واليد. التاني: على رجليك أو الموتر، ورجوع، وتمام
	var r1 := ["large", "medium", "small", "right", "left"]
	var r2 := ["foot", "moto", "reset", "done"]
	for row: Array in [[r1, 12.0], [r2, 84.0]]:
		var bw: float = (w - 32.0 - (row[0].size() - 1) * 10.0) / row[0].size()
		for i in row[0].size():
			var b: Button = _opts[row[0][i]]
			b.position = Vector2(w - 16.0 - bw - i * (bw + 10.0), row[1]); b.size = Vector2(bw, 62)
	for id: String in ["large", "medium", "small"]: UiKit.style(_opts[id], PadLayout.size == id)
	UiKit.style(_opts["right"], not PadLayout.left); UiKit.style(_opts["left"], PadLayout.left)
	UiKit.style(_opts["foot"], mode == "foot"); UiKit.style(_opts["moto"], mode == "moto")
	var hw := vs.x * 0.42 - hud.SAFE_X - 30.0
	_hint.size = Vector2(hw, 80)
	_hint.position = Vector2(vs.x - hud.SAFE_X - hw if PadLayout.left else hud.SAFE_X, vs.y * 0.46)
	_seat()
	queue_redraw()

func _seat() -> void:
	var at := PadLayout.place(mode, size, hud.SAFE_X, hud.SAFE_Y)
	for n: String in ghosts:
		var b: RoundBtn = ghosts[n]
		b.visible = at.has(n)
		if n == "mount": b.icon_name = "down" if mode == "moto" else "camel"; b.text = "انزل" if mode == "moto" else "اركب"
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

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.02, 0.01, 0.62))
	var a := PadLayout.area(size, hud.SAFE_X, hud.SAFE_Y, 0.0)
	var p := PadLayout.to_screen(a.position, size, hud.SAFE_X, hud.SAFE_Y)
	var q := PadLayout.to_screen(a.end, size, hud.SAFE_X, hud.SAFE_Y)
	draw_style_box(UiKit.box(Color(1, 0.9, 0.7, 0.05), Color(UiKit.GOLD, 0.45), 26), Rect2(p, Vector2.ZERO).expand(q))
	var j: Vector2 = hud._joy_rest()
	RoundBtn.disc(self, j, Hud.JOY_R, Color(1, 0.96, 0.86, 0.08), Color(1, 0.96, 0.86, 0.35))
	RoundBtn.disc(self, j, 33.0, Color(1, 0.96, 0.86, 0.3), Color(1, 0.96, 0.86, 0.3))
