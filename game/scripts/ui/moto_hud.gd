class_name MotoHud
extends Control
## أزرار السواقة (بنزين، فرامل، سرعة عالية/واطية، بوري) والعدّاد تحت في النص، زي الرسمة art/ui/design/car.jpg. hud.gd بيمسك اللمس وبينادي press().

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
var _face := ColorRect.new()             # وش العدّاد: shaders/dial.gdshader
const DIAL := Vector2(190, 112)

func _init(h) -> void:
	hud = h
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	gas = hud._button("بنزين", "gas", 128)
	brake = hud._button("فرامل", "brake", 112)
	mode = hud._button("عالي", "fast", 88)
	horn = hud._button("بوري", "horn", 78)
	hand = hud._button("يد", "hbrake", 92)
	gas.kind = "go"; brake.kind = "stop"
	for a: Array in [[gas, "gas", 4], [brake, "brake", 3]]: a[0].bars = a[2]; a[0].slab = PadLayout.SLAB[a[1]]
	for b: RoundBtn in [gas, brake, mode, horn, hand]:
		b.get_parent().remove_child(b)
		add_child(b)
		buttons.append(b)
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.draw.connect(_draw_dial)
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/dial.gdshader")
	_face.material = m; _face.size = DIAL; _face.show_behind_parent = true
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.add_child(_face)
	add_child(dial)

## at = أماكن أزرار الموتر من PadLayout
func arrange(at: Dictionary, vs: Vector2) -> void:
	_ctl = GraphicsSettings.moto_ctl
	for n: String in ["gas", "brake", "mode", "horn", "hand"]: if at.has(n): hud.put_round(get(n), at[n])
	# العدّاد في النص، ولو في زرار تحت جنبو بيبعد منو (وما بيدخل في الجويستيك)
	var top: float = vs.y - hud.SAFE_Y - 102.0
	var half := DIAL.x * 0.5
	var c := vs.x * 0.5
	for n: String in at:
		var o: Vector2 = at[n][0]
		var r: float = at[n][1] * 0.5
		if o.y + r < top: continue
		c = maxf(c, o.x + r + 14.0 + half) if PadLayout.left else minf(c, o.x - r - 14.0 - half)
	_pads = PadLayout.steering(vs, hud.SAFE_X, hud.SAFE_Y)
	var edge: float = hud._joy_rest().x + 78.0 * (-1.0 if PadLayout.left else 1.0)
	if _ctl in ["arrows", "wheel"]: edge = (_pads[0] if PadLayout.left else _pads[1]).x + _pads[2] * 0.5 * (-1.0 if PadLayout.left else 1.0)
	elif _ctl == "tilt": edge = vs.x if PadLayout.left else 0.0
	var lim := edge - half if PadLayout.left else edge + half
	if (c > lim) if PadLayout.left else (c < lim): c = vs.x * 0.5; top = hud.SAFE_Y + 76.0       # الشاشة ضيقة: العدّاد فوق في النص
	hud._anchor(dial, 0.0, 0.0, Rect2(Vector2(c - half, top), DIAL))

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
	match GraphicsSettings.moto_ctl:
		"arrows":
			var s := steer()
			var both := _fingers.size() > 1 and s == 0.0
			for i in 2:
				var on := both or (s < 0.0 if i == 0 else s > 0.0)
				var r: float = _pads[2] * 0.5
				var look: Array = RoundBtn.LOOKS["lit" if on else ""]
				RoundBtn.disc(c, _pads[i], r, look[0], look[1], 4.0)
				RoundBtn.icon(c, ["al", "ar"][i], _pads[i], r * 1.1, look[2])
		"wheel":
			var o := _hub()
			var r: float = minf(_pads[2] * 0.86, c.size.y - o.y - 6.0)      # كان طرفو التحت بيطلع برّه الشاشة
			var gold := UiKit.GOLD if not _fingers.is_empty() else UiKit.FILL
			# دركسون أسود زي دركسون العربية من جوه: جلد بين خطين دهب، والشعار في النص
			c.draw_arc(o, r - 11, 0, TAU, 72, UiKit.DEEP, 28, true)
			c.draw_arc(o, r - 11, 0, TAU, 72, Color("201a16"), 22, true)
			for a: float in [0.0, PI, PI / 2]:
				c.draw_set_transform(o, _angle + a)
				for e: Array in [[14.0, UiKit.DEEP], [11.0, gold], [8.0, Color("201a16")]]: RoundBtn.strut(c, Rect2(r * 0.2, -e[0], r * 0.8 - 21.0, e[0] * 2.0), e[1])
			c.draw_set_transform(o, _angle)
			for e: float in [r, r - 20.0]: c.draw_texture_rect_region(RoundBtn.atlas(), Rect2(-e, -e, e * 2.0, e * 2.0), RoundBtn.RING, gold)
			RoundBtn.strut(c, Rect2(-10, -r + 3.0, 20, 16), UiKit.CLAY)      # فوق
			RoundBtn.disc(c, Vector2.ZERO, r * 0.29, UiKit.DARK, gold, 4.0)
			RoundBtn.icon(c, "camel", Vector2.ZERO, r * 0.40, gold)
			c.draw_set_transform(Vector2.ZERO)
		"tilt":
			var o := _hub() + Vector2(0, _pads[2] * 0.2)
			var s := steer()
			RoundBtn.pill(c, Rect2(o - Vector2(127, 13), Vector2(254, 26)), UiKit.DEEP)
			RoundBtn.pill(c, Rect2(o - Vector2(124, 10), Vector2(248, 20)), UiKit.RIM)
			RoundBtn.pill(c, Rect2(o - Vector2(121, 7), Vector2(242, 14)), UiKit.DARK)
			RoundBtn.bar(c, Rect2(o.x + minf(0.0, 110 * s), o.y - 5, absf(110 * s), 10), UiKit.FILL)
			RoundBtn.disc(c, o + Vector2(110 * s, 0), 17, Color("c9b48a"), Color("f3e3bc"))

## عدّاد نص دايرة: القوس بيتملى مع السرعة، والرقم والغيار في النص. الوش كلو رسمة واحدة، وهنا الكلام بس
const DIAL_TOP := 135.0 * Pace.K
func _draw_dial() -> void:
	if _m == null: return
	var m: ShaderMaterial = _face.material
	m.set_shader_parameter("k", clampf(_kmh / DIAL_TOP, 0.0, 1.0))
	m.set_shader_parameter("hot", UiKit.FILL if _high else UiKit.GREEN)
	dial.draw_string(UiKit.font(800), Vector2(35, 73), str(_kmh), HORIZONTAL_ALIGNMENT_CENTER, 120, 42, Color.WHITE)
	dial.draw_string(UiKit.font(700), Vector2(35, 95), "غيار %d" % (_gear + 1) if _m.v >= -0.1 else "لورا", HORIZONTAL_ALIGNMENT_CENTER, 120, 16, UiKit.GOLD if _high else UiKit.GREEN)
