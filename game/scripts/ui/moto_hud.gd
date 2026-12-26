class_name MotoHud
extends Control
## أزرار الموتر (بنزين، فرامل، سرعة عالية/واطية، بوري) والعدّاد تحت في النص. hud.gd بيمسك اللمس وبينادي press().

var hud  # Hud
var buttons: Array[Control] = []
var gas: RoundBtn
var brake: RoundBtn
var mode: RoundBtn
var horn: RoundBtn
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
	gas = hud._button("بنزين", "gas", 128)
	brake = hud._button("فرامل", "brake", 112)
	mode = hud._button("عالي", "fast", 88)
	horn = hud._button("بوري", "horn", 78)
	for b: RoundBtn in [gas, brake, mode, horn]:
		b.get_parent().remove_child(b)
		add_child(b)
		buttons.append(b)
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.draw.connect(_draw_dial)
	add_child(dial)

## at = أماكن أزرار الموتر من PadLayout
func arrange(at: Dictionary, vs: Vector2) -> void:
	_ctl = GraphicsSettings.moto_ctl
	for n: String in ["gas", "brake", "mode", "horn"]: if at.has(n): hud.put_round(get(n), at[n])
	# العدّاد في النص، ولو في زرار تحت جنبو بيبعد منو (وما بيدخل في الجويستيك)
	var top: float = vs.y - hud.SAFE_Y - 14.0 - 96.0
	var c := vs.x * 0.5
	for n: String in at:
		var o: Vector2 = at[n][0]
		var r: float = at[n][1] * 0.5
		if o.y + r < top: continue
		c = maxf(c, o.x + r + 14.0 + 85.0) if PadLayout.left else minf(c, o.x - r - 14.0 - 85.0)
	var j: float = hud._joy_rest().x
	c = minf(c, j - 78.0 - 10.0 - 85.0) if PadLayout.left else maxf(c, j + 78.0 + 10.0 + 85.0)
	hud._anchor(dial, 0.0, 0.0, Rect2(c - 85.0, top, 170, 110))

func show_for(on: bool) -> void:
	visible = on
	for b: RoundBtn in [gas, brake, mode, horn]: b.visible = hud.touch
	gas.visible = hud.touch and GraphicsSettings.moto_ctl == "buttons"

func feed(m: Motorbike) -> void:
	_m = m
	if _ctl != GraphicsSettings.moto_ctl:
		hud._layout(); show_for(visible)
	var k := roundi(m.kmh())
	if k == _kmh and m.gear == _gear and m.high == _high: return       # ما نرسم إلا لو الرقم اتغيّر
	_kmh = k; _gear = m.gear; _high = m.high
	mode.text = "عالي" if m.high else "واطي"
	mode.icon_name = "fast" if m.high else "slow"
	dial.queue_redraw()

func press(c: Control, down: bool) -> bool:
	if not buttons.has(c): return false
	if c == gas: hud.gas_on = down
	elif c == brake: hud.brake_on = down
	elif c == horn: hud.horn_on = down
	elif down and _m: _m.high = not _m.high
	return true

func release() -> void:
	for b: RoundBtn in buttons: b.held = false

## عدّاد نص دايرة: القوس بيتملى مع السرعة، والرقم والغيار في النص
const DIAL_TOP := 130.0
func _draw_dial() -> void:
	if _m == null: return
	var o := Vector2(dial.size.x * 0.5, 88)
	var r := 78.0
	var k := clampf(_kmh / DIAL_TOP, 0.0, 1.0)
	var col := UiKit.GOLD if _high else UiKit.GREEN
	dial.draw_circle(o, r + 7, Color(0.07, 0.045, 0.03, 0.42), true, -1.0, true)
	dial.draw_arc(o, r, PI * 0.92, PI * 2.08, 48, Color(1, 0.96, 0.86, 0.22), 7, true)
	if k > 0.005: dial.draw_arc(o, r, PI * 0.92, PI * (0.92 + 1.16 * k), 48, col, 7, true)
	var ticks := PackedVector2Array()
	for i in 14:
		var v := Vector2.from_angle(PI * (0.92 + 1.16 * i / 13.0))
		ticks.append(o + v * (r - 9)); ticks.append(o + v * (r - (17 if i % 2 == 0 else 13)))
	dial.draw_multiline(ticks, Color(1, 0.96, 0.86, 0.6), 1.5, true)
	dial.draw_string(hud.font, Vector2(o.x - 60, 84), str(_kmh), HORIZONTAL_ALIGNMENT_CENTER, 120, 42, Color(1, 0.97, 0.9))
	dial.draw_string(hud.font, Vector2(o.x - 60, 104), "غيار %d" % (_gear + 1) if _m.v >= -0.1 else "لورا", HORIZONTAL_ALIGNMENT_CENTER, 120, 15, col)
