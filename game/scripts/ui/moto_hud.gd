class_name MotoHud
extends Control
## أزرار الموتر (بنزين، فرامل، سرعة عالية/واطية، بوري) والعدّاد تحت في النص. hud.gd بيمسك اللمس وبينادي press().

var hud  # Hud
var buttons: Array[Control] = []
var gas: Button
var brake: Button
var mode: Button
var horn: Button
var _kmh := -1
var _gear := -1
var _high := true
var _m: Motorbike
var _ctl := ""
var dial := Control.new()

func _init(h) -> void:
	hud = h
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	gas = hud._button("بنزين", Vector2.ZERO, Vector2(132, 132))
	brake = hud._button("فرامل", Vector2.ZERO, Vector2(112, 112))
	mode = hud._button("عالي", Vector2.ZERO, Vector2(96, 96))
	horn = hud._button("بوري", Vector2.ZERO, Vector2(84, 84))
	for b: Button in [gas, brake, mode, horn]:
		b.get_parent().remove_child(b)
		add_child(b)
		buttons.append(b)
	mode.add_theme_font_size_override("font_size", 23); horn.add_theme_font_size_override("font_size", 21)
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.draw.connect(_draw_dial)
	add_child(dial)

func arrange(bx: float, by: float) -> void:
	var stick: bool = GraphicsSettings.moto_ctl == "stick"
	_ctl = GraphicsSettings.moto_ctl
	hud._anchor(gas, 1, 1, Rect2(bx - 132, by - 132, 132, 132))
	# من غير زرار بنزين، الفرامل بتاخد مكانو تحت الإبهام
	hud._anchor(brake, 1, 1, Rect2(bx - 132, by - 132, 132, 132) if stick else Rect2(bx - 132 - 126, by - 112 + 6, 112, 112))
	hud._anchor(mode, 1, 1, Rect2(bx - 376, by - 96 + 6, 96, 96))
	hud._anchor(horn, 1, 1, Rect2(bx - 370, by - 96 - 90, 84, 84))
	# في النص، ولو الشاشة قصيرة (تابلت) بيمشي شمال شوية بعيد من الأزرار
	var w: float = hud.root.get_viewport_rect().size.x
	hud._anchor(dial, 0.0, 1, Rect2(minf(w * 0.5, w + bx - 376 - 14 - 105) - 105, by - 74, 210, 88))

func show_for(on: bool) -> void:
	visible = on
	for b: Button in [gas, brake, mode, horn]: b.visible = hud.touch
	gas.visible = hud.touch and GraphicsSettings.moto_ctl == "buttons"

func feed(m: Motorbike) -> void:
	_m = m
	if _ctl != GraphicsSettings.moto_ctl:
		arrange(-hud.SAFE_X, -hud.SAFE_Y - 14); show_for(visible)
	var k := roundi(m.kmh())
	if k == _kmh and m.gear == _gear and m.high == _high: return       # ما نرسم إلا لو الرقم اتغيّر
	_kmh = k; _gear = m.gear; _high = m.high
	mode.text = "عالي" if m.high else "واطي"
	dial.queue_redraw()

func press(c: Control, down: bool) -> bool:
	if not buttons.has(c): return false
	if c == gas: hud.gas_on = down
	elif c == brake: hud.brake_on = down
	elif c == horn: hud.horn_on = down
	elif down and _m: _m.high = not _m.high
	c.modulate = Color(1, 0.8, 0.55) if down else Color.WHITE
	return true

func release() -> void:
	for b in buttons: b.modulate = Color.WHITE

func _draw_dial() -> void:
	if _m == null: return
	var w := dial.size.x
	dial.draw_style_box(UiKit.box(Color(0.1, 0.06, 0.03, 0.5), Color(1, 0.95, 0.85, 0.35), 18), Rect2(Vector2.ZERO, dial.size))
	dial.draw_string(hud.font, Vector2(0, 46), str(_kmh), HORIZONTAL_ALIGNMENT_CENTER, w, 42, Color(1, 0.95, 0.85))
	var t := "كم/س  •  غيار %d" % (_gear + 1) if _m.v >= -0.1 else "كم/س  •  لورا"
	dial.draw_string(hud.font, Vector2(0, 74), t, HORIZONTAL_ALIGNMENT_CENTER, w, 18, UiKit.GOLD if _high else UiKit.GREEN)
