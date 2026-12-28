class_name MotoHud
extends Control
## أزرار الموتر (بنزين، فرامل، سرعة عالية/واطية، بوري) والعدّاد تحت في النص. hud.gd بيمسك اللمس وبينادي press().

var hud  # Hud
var buttons: Array[Control] = []
var gas: RoundBtn
var brake: RoundBtn
var mode: RoundBtn
var horn: RoundBtn
var hand: RoundBtn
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
	hand = hud._button("يد", "hbrake", 92)
	for b: RoundBtn in [gas, brake, mode, horn, hand]:
		b.get_parent().remove_child(b)
		add_child(b)
		buttons.append(b)
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.draw.connect(_draw_dial)
	add_child(dial)

## at = أماكن أزرار الموتر من PadLayout
func arrange(at: Dictionary, vs: Vector2) -> void:
	_ctl = GraphicsSettings.moto_ctl
	for n: String in ["gas", "brake", "mode", "horn", "hand"]: if at.has(n): hud.put_round(get(n), at[n])
	# العدّاد في النص، ولو في زرار تحت جنبو بيبعد منو (وما بيدخل في الجويستيك)
	var top: float = vs.y - hud.SAFE_Y - 14.0 - 96.0
	var c := vs.x * 0.5
	for n: String in at:
		var o: Vector2 = at[n][0]
		var r: float = at[n][1] * 0.5
		if o.y + r < top: continue
		c = maxf(c, o.x + r + 14.0 + 85.0) if PadLayout.left else minf(c, o.x - r - 14.0 - 85.0)
	_pads = PadLayout.steering(vs, hud.SAFE_X, hud.SAFE_Y)
	var edge: float = hud._joy_rest().x + 78.0 * (-1.0 if PadLayout.left else 1.0)
	if _ctl in ["arrows", "wheel"]: edge = (_pads[0] if PadLayout.left else _pads[1]).x + _pads[2] * 0.5 * (-1.0 if PadLayout.left else 1.0)
	elif _ctl == "tilt": edge = vs.x if PadLayout.left else 0.0
	var lim := edge - 95.0 if PadLayout.left else edge + 95.0
	if (c > lim) if PadLayout.left else (c < lim): c = vs.x * 0.5; top = hud.SAFE_Y + 76.0       # الشاشة ضيقة: العدّاد فوق في النص
	hud._anchor(dial, 0.0, 0.0, Rect2(c - 85.0, top, 170, 110))

func show_for(on: bool) -> void:
	visible = on
	for b: RoundBtn in [gas, brake, mode, horn, hand]: b.visible = hud.touch
	gas.visible = hud.touch and GraphicsSettings.moto_ctl != "stick"
	if not on: _free()

func feed(m: Motorbike) -> void:
	_m = m
	if _ctl != GraphicsSettings.moto_ctl:
		_free(); hud._layout(); show_for(visible); hud.joy_draw.queue_redraw()
	_wheel_back()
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
	elif c == hand: hud.hand_on = down
	elif down and _m: _m.high = not _m.high
	return true

func release() -> void:
	for b: RoundBtn in buttons: b.held = false
	_free()

# ------------------------------------------------------------------ التوجيه: أسهم، دركسون، ميزان
## الإصبع بيتمسك من أي مكان في الناحية دي (ما لازم يضغط على الرسمة بالظبط)، ويقدر ينزلق من سهم للتاني من غير ما يترفع.
const LOCK := 1.5                        # كم راديان لحدي ما الدركسون يقفل
const TILT_FULL := 19.0                  # درجات الميلان لأقصى لفّة
const TILT_DEAD := 1.8
static var fake_tilt := Vector3.ZERO     # للاختبار
var _pads: Array = [Vector2.ZERO, Vector2.ZERO, 0.0]
var _fingers := {}                       # إصبع ← مكانو
var _angle := 0.0                        # زاوية الدركسون
var _shown := 99.0

func uses_joy() -> bool: return GraphicsSettings.moto_ctl in ["buttons", "stick"]

func grab(i: int, p: Vector2) -> bool:
	if not GraphicsSettings.moto_ctl in ["arrows", "wheel"]: return false
	_fingers[i] = p
	hud.joy_draw.queue_redraw()
	return true

func slide(i: int, p: Vector2) -> bool:
	if not _fingers.has(i): return false
	if GraphicsSettings.moto_ctl == "wheel" and i == _fingers.keys()[0]:
		var c := _hub()
		if p.distance_to(c) > 18.0 and _fingers[i].distance_to(c) > 18.0:
			_angle = clampf(_angle + angle_difference((_fingers[i] - c).angle(), (p - c).angle()), -LOCK, LOCK)
	_fingers[i] = p
	hud.joy_draw.queue_redraw()
	return true

func let(i: int) -> void:
	if _fingers.erase(i): hud.joy_draw.queue_redraw()

func _free() -> void: _fingers.clear(); _angle = 0.0
func _hub() -> Vector2: return (_pads[0] + _pads[1]) * 0.5

## لما الإصبع يترفع، الدركسون بيرجع للنص براهو
func _wheel_back() -> void:
	if _fingers.is_empty() and _angle != 0.0: _angle = move_toward(_angle, 0.0, get_process_delta_time() * 12.0); hud.joy_draw.queue_redraw()
	if _ctl == "tilt" and absf(steer() - _shown) > 0.03: _shown = steer(); hud.joy_draw.queue_redraw()

## -1 شمال، +1 يمين
func steer() -> float:
	match GraphicsSettings.moto_ctl:
		"arrows":
			var l := false
			var r := false
			for i: int in _fingers: if _fingers[i].x < _hub().x: l = true
			else: r = true
			return float(r) - float(l)
		"wheel":
			var a := _angle / LOCK
			return signf(a) * lerpf(absf(a), a * a, 0.35)
		"tilt":
			var g := fake_tilt if fake_tilt != Vector3.ZERO else Input.get_gravity()
			if g == Vector3.ZERO: g = Input.get_accelerometer()
			if g.length() < 1.0: return 0.0
			var d := rad_to_deg(atan2(g.x, Vector2(g.y, g.z).length()))
			var t := clampf((absf(d) - TILT_DEAD) / (TILT_FULL - TILT_DEAD), 0.0, 1.0)
			return signf(d) * lerpf(t, t * t, 0.3)
	return 0.0

## الرسم في نفس طبقة الجويستيك
func draw_steer(c: Control) -> void:
	var ink := Color(1, 0.96, 0.86)
	match GraphicsSettings.moto_ctl:
		"arrows":
			var s := steer()
			var both := _fingers.size() > 1 and s == 0.0
			for i in 2:
				var on := both or (s < 0.0 if i == 0 else s > 0.0)
				var r: float = _pads[2] * 0.5
				c.draw_circle(_pads[i], r, Color(0.93, 0.66, 0.24, 0.55) if on else Color(0.07, 0.045, 0.03, 0.34), true, -1.0, true)
				c.draw_arc(_pads[i], r, 0, TAU, 56, Color(ink, 0.9 if on else 0.42), 2.5, true)
				var x := (-1.0 if i == 0 else 1.0) * r
				c.draw_colored_polygon(PackedVector2Array([_pads[i] + Vector2(x * 0.50, 0), _pads[i] + Vector2(-x * 0.26, -r * 0.46), _pads[i] + Vector2(-x * 0.08, 0), _pads[i] + Vector2(-x * 0.26, r * 0.46)]), Color(ink, 0.95 if on else 0.75))
		"wheel":
			var o := _hub()
			var r: float = _pads[2] * 0.86
			c.draw_circle(o, r + 10, Color(0.07, 0.045, 0.03, 0.24), true, -1.0, true)
			c.draw_arc(o, r - 8, 0, TAU, 64, Color(ink, 0.8 if not _fingers.is_empty() else 0.5), 15, true)
			for k in 3: c.draw_line(o, o + Vector2.from_angle(_angle + [0.0, PI, PI / 2][k]) * (r - 14), Color(ink, 0.6), 13, true)
			c.draw_circle(o, r * 0.27, Color(ink, 0.75), true, -1.0, true)
			c.draw_arc(o, r - 8, _angle - PI / 2 - 0.13, _angle - PI / 2 + 0.13, 8, UiKit.GOLD, 17, true)
		"tilt":
			var o := _hub() + Vector2(0, _pads[2] * 0.2)
			var s := steer()
			c.draw_line(o - Vector2(110, 0), o + Vector2(110, 0), Color(0.07, 0.045, 0.03, 0.45), 14, true)
			c.draw_line(o, o + Vector2(110 * s, 0), Color(UiKit.GOLD, 0.8), 9, true)
			c.draw_circle(o + Vector2(110 * s, 0), 15, Color(ink, 0.9), true, -1.0, true)

## عدّاد نص دايرة: القوس بيتملى مع السرعة، والرقم والغيار في النص
const DIAL_TOP := 135.0 * Pace.K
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
