class_name Hud
extends CanvasLayer
## الواجهة: شاشة البداية، الخريطة الصغيرة، اسم المكان، وأزرار التلفون والجويستيك. الركن الفوق شمال في hud_top.gd.
## كل الكلام بالعربي. الخط Noto Sans Arabic المرفق مع اللعبة.

signal play_pressed

var started := false
var joy := Vector2.ZERO        # اتجاه الجويستيك (y لقدام)
var run_on := false
var jump_pressed := false
var mount_pressed := false
# الموتر
var gas_on := false
var hand_on := false
var brake_on := false
var horn_on := false
var on_moto := false
var moto_hud: MotoHud
var player  # Player (للكاميرا والخريطة)
var touch := Quality.mobile()

## الهوامش الآمنة (النوتش وحواف التلفون المدوّرة) — بوحدات الواجهة (الارتفاع دايماً 720).
## أقل شي 44/18؛ في الويب بنقرأ safe-area-inset من الصفحة (window.kordofanSafe في index.html) ونزيد لو أكبر.
const SAFE_MIN_X := 44.0
const SAFE_MIN_Y := 18.0
var SAFE_X := SAFE_MIN_X
var SAFE_Y := SAFE_MIN_Y
const MAP_S := 184.0        # قطر الخريطة المدوّرة
const JOY_R := 78.0          # نصف قطر الجويستيك
const JOY_DEAD := 0.12       # منطقة ميتة في النص
const LOOK_DEAD := 7.0       # بكسلات لازم تتحرك قبل ما الكاميرا تلف (عشان اللمسة ما تهز الكاميرا)
const LOOK_SENS := 1.15
const LOOK_DAMP := 16.0      # نعومة لف الكاميرا (أكبر = أسرع استجابة)

var root: Control
var menu: FrontMenu        # شاشات البداية
var big: BigMap            # الخريطة الكبيرة
var guide := NavGuide.new() # الوجهة والدرب
var settings: SettingsPanel
var stuck: StuckHelp       # زرار «للشارع» لو المركبة انزنقت
var time_btn: RoundBtn     # الراحة والنوم
var rest: RestPanel
var time_panel: TimePanel
var life: Living            # القروش والمعيشة (main.gd بيوصّلها)
var life_panel: LifePanel
var phone: PhonePanel      # التلفون: المحفظة والإبل والأملاك والمكالمات
var talk_panel: TalkPanel
var phone_btn: RoundBtn    # بيخضرّ ويرن لو تاجر بيتصل (core/mango_trade.gd)
var top: HudTop            # الركن: الصورة والقروش والأكل والموية والراحة، وسطر المشوار، والساعة تحت الخريطة
var stats: Control         # = top.who
var needs: Control         # = top.needs
var act_btn: RoundBtn      # «خش الدكان»، «احلب الناقة»، «سلّم الأمانة»: حسب المكان
var set_btn: RoundBtn      # زرار الإعدادات وقت اللعب
var skin: BtnSkin          # بترسم كل الأزرار الدايرية مع بعض
var pad: PadEditor         # «رتّب الأزرار»
var coach: Coach           # دليل أول مرة
var quick: QuickPick       # الاختيار السريع بضغطة طويلة
var guide_bar: Control     # = top.job: سطر المشوار
var place_lbl: Toast                     # اسم المكان والرسايل
var fps_lbl: Label
var mount_btn: RoundBtn
var run_btn: RoundBtn
var jump_btn: RoundBtn
var fire_btn: RoundBtn         # السلاح (actors/gunfight.gd): بيظهرو لو عندو سلاح بس
var aim_btn: RoundBtn
var gun_btn: RoundBtn
var gun: GunHud
var armed := false             # السلاح في يدو
var minimap: Control
var map_world := Control.new()
var map_route := Control.new()  # الدرب
var map_marks := MapMarks.new(self) # الدكاكين الفاتحة، والشغل، والموتر
var map_herd := Control.new()   # نقاط إبلك
var map_camp := Control.new()   # أهلك برّه الخريطة: علامة على الحافة في اتجاههم
var map_pin := Control.new()    # دبوس الوجهة
var map_arrow := Control.new()
var map_frame := Control.new()
var map_north := Control.new()  # «ش»: بيلف حوالين الخريطة الصغيرة
var map_turn := 0.0             # لفّة الخريطة الصغيرة: القدامك فوق دايماً (الكبيرة: الشمال فوق)
var map_clip: ShaderMaterial   # بيقص الخريطة الصغيرة على دايرة
var map_mode := 0          # 0 صغيرة، 1 كبيرة (BigMap)
var map_tex: ImageTexture
var font: Font

# جويستيك
var joy_id := -1
var joy_base := Vector2.ZERO
var joy_knob := Vector2.ZERO
var look_ids := {}         # index → [نقطة البداية، اتفعّل؟]
var btn_ids := {}          # index → الزرار اللي الإصبع ده ضغطه (في التلفون الأزرار بتتعامل هنا، مش بالماوس المزيّف)
var _safe_t := 0.0
var look_acc := Vector2.ZERO
var _last_vs := Vector2.ZERO
var joy_draw: Control

var _place := ""
var _place_t := 0.0
var _place_hide := 0.0

func _ready() -> void:
	font = UiKit.font()
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 24
	root = Control.new()
	root.theme = th
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS      # الأيقونات محفوظة كبيرة وبتتصغّر
	add_child(root)
	skin = BtnSkin.new(UiKit.font(700))
	root.add_child(skin)

	joy_draw = Control.new()
	joy_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	joy_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_draw.draw.connect(_draw_joy)
	root.add_child(joy_draw)

	minimap = Control.new()
	minimap.position = _map_at()
	minimap.size = Vector2(MAP_S, MAP_S)
	minimap.clip_contents = true
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE if touch else Control.MOUSE_FILTER_STOP
	# 3 طبقات: map_world (الشوارع والأسماء، بتترسم مرة وبتتحرّك)، السهم (بيتحرّك ويلف بس)، والإطار
	map_clip = ShaderMaterial.new()
	map_clip.shader = load("res://shaders/map_round.gdshader")
	for l: Control in [map_world, map_route, map_marks, map_herd]: l.material = map_clip
	for l: Control in [map_world, map_route, map_marks, map_herd, map_north, map_camp, map_pin, map_arrow, map_frame]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		minimap.add_child(l)
	map_world.draw.connect(_draw_map)
	map_route.draw.connect(_draw_route)
	map_herd.draw.connect(_draw_herd)
	map_camp.draw.connect(func() -> void:
		map_camp.draw_colored_polygon(PackedVector2Array([_camp_dir * 19.0, _camp_dir.orthogonal() * 7.0 + _camp_dir * 9.0, _camp_dir.orthogonal() * -7.0 + _camp_dir * 9.0]), MapMarks.LEGEND[2][2])
		MapMarks.mark(map_camp, Vector2.ZERO, "home", MapMarks.LEGEND[2][2], 11.0))
	map_pin.draw.connect(func(): UiKit.pin(map_pin, Vector2.ZERO, 1.5 if map_mode == 1 else 0.95))
	map_arrow.draw.connect(_draw_map_arrow)
	map_frame.draw.connect(_draw_map_frame)
	map_north.draw.connect(func() -> void:
		RoundBtn.disc(map_north, Vector2.ZERO, 12.0, UiKit.DARK, UiKit.FILL, 2.0, 0.0)
		map_north.draw_string(font, Vector2(-11, 5), "ش", HORIZONTAL_ALIGNMENT_CENTER, 22, 13, UiKit.GOLD))
	minimap.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed): toggle_map())
	minimap.visible = false
	root.add_child(minimap)

	# ترتيب الشاشة زي الرسمة المعتمدة (art/ui/design/hud.jpg)، وما في حاجة بتغطي التانية:
	#   فوق-شمال: الركن (الصورة والقروش والشريط الرفيع)، وتحتو سطر المشوار     فوق-يمين: الخريطة المدوّرة وتحتها الساعة، وجنبها الأزرار الصغيرة
	#   فوق-نص (تحت الأزرار الصغيرة): اسم المكان (بيظهر ويختفي)
	#   تحت-شمال: الجويستيك                          تحت-يمين: فعل المكان في النص، وحواليهو الركوب والجري والقفز
	place_lbl = Toast.new()
	root.add_child(place_lbl)
	fps_lbl = _label(12, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.outline(fps_lbl, 5); fps_lbl.add_theme_color_override("font_color", UiKit.DUST)
	top = HudTop.new(self)
	root.add_child(top)
	gun = GunHud.new(self)
	root.add_child(gun); root.move_child(gun, 0)
	stats = top.who; needs = top.needs; guide_bar = top.job

	# أزرار التلفون: حوالين الإبهام اليمين (المكان والمقاس بيتحددو في _layout)
	run_btn = _button("جري", "run", 108, true)
	run_btn.toggled.connect(func(on): run_on = on)
	jump_btn = _button("قفز", "jump", 96)
	jump_btn.button_down.connect(func(): jump_pressed = true)
	mount_btn = _button("", "camel", 108)
	mount_btn.button_down.connect(func(): mount_pressed = true)
	mount_btn.visible = false
	act_btn = _button("", "hand", 128)
	act_btn.pressed.connect(func(): life.act())
	act_btn.kind = "act"
	act_btn.visible = false
	for b in [run_btn, jump_btn]: b.visible = false
	fire_btn = _button("اضرب", "gun", 128); fire_btn.kind = "stop"
	aim_btn = _button("صوّب", "aim", 96)
	gun_btn = _button("السلاح" if touch else "Q", "gun", 84)
	gun_btn.pressed.connect(func() -> void: player.fight.next())
	for b in [fire_btn, aim_btn, gun_btn]: b.visible = false
	moto_hud = MotoHud.new(self)
	root.add_child(moto_hud)
	_read_safe_area()
	_layout()
	moto_hud.show_for(false)

	root.move_child(minimap, -1)          # الخريطة الكبيرة فوق كل الأزرار
	big = BigMap.new(self)
	root.add_child(big)
	guide.changed.connect(func(): map_route.queue_redraw(); map_pin.queue_redraw(); big.refresh(); top.tick())
	guide.arrived.connect(func(n): _say(("وصلت، دي البوابة: " if guide.at_gate() else "وصلت: ") + n, "place"))
	set_btn = _button("إعدادات", "gear", TOP_D)
	set_btn.pressed.connect(open_settings)
	stuck = StuckHelp.new(self)
	time_btn = _button("راحة", "moon", TOP_D)
	time_btn.pressed.connect(open_rest.bind({}))
	phone_btn = _button("التلفون", "phone", TOP_D)
	phone_btn.pressed.connect(open_phone)
	for b: RoundBtn in [set_btn, time_btn, phone_btn]: b.caption = false; b.visible = false
	view_btn = _button("جوه" if touch else "V", "view", TOP_D)
	view_btn.visible = false
	view_btn.pressed.connect(next_view)
	_layout()
	coach = Coach.new(self)
	root.add_child(coach.ring()); root.add_child(coach)
	quick = QuickPick.new(self)
	root.move_child(skin, -1)
	root.add_child(quick)
	root.move_child(minimap, -1); root.move_child(big, -1)
	menu = FrontMenu.new(self)
	root.add_child(menu)
	settings = SettingsPanel.new(self)
	root.add_child(settings)
	rest = RestPanel.new(self)
	root.add_child(rest)
	time_panel = TimePanel.new(self)
	root.add_child(time_panel)
	life_panel = LifePanel.new(self)
	root.add_child(life_panel)
	phone = PhonePanel.new(self)
	root.add_child(phone)
	talk_panel = TalkPanel.new(self)
	root.add_child(talk_panel)
	pad = PadEditor.new(self)
	root.add_child(pad)
	settings.teach.connect(func() -> void:
		GraphicsSettings.set_coached(false)          # لو في القائمة: بيبدا مع الرحلة الجديدة
		settings.close()
		if started: coach.start())
	settings.arrange.connect(func() -> void: settings.close(); pad.open())
	settings.pad_set.connect(func() -> void: GraphicsSettings.save_pad(); pad_changed())
	var uc := UpdateCheck.new()            # زرار التحديث بيظهر بس لو GitHub فيه نسخة أحدث
	add_child(uc)
	uc.update_found.connect(menu.update_found)

## يرتّب الأزرار والكلام حسب الهوامش الآمنة الحالية
func _layout() -> void:
	var vs := root.get_viewport_rect().size
	var foot := PadLayout.place("ride" if _riding else ("arm" if armed else "foot"), vs, SAFE_X, SAFE_Y)
	var bike := PadLayout.place("moto", vs, SAFE_X, SAFE_Y)
	put_round(run_btn, foot["run"])
	if foot.has("jump"): put_round(jump_btn, foot["jump"])          # فوق الجمل ما في قفز
	if foot.has("gun"): put_round(gun_btn, foot["gun"])
	if foot.has("fire"): put_round(fire_btn, foot["fire"]); put_round(aim_btn, foot["aim"])
	put_round(act_btn, (bike if on_moto else foot)["act"])
	put_round(mount_btn, (bike if on_moto else foot)["mount"])
	if moto_hud: moto_hud.arrange(bike, vs)
	top.layout(vs)
	_top_row()
	seat_words()
	_anchor(fps_lbl, 0.0, 0.0, Rect2(_joy_rest().x - MAP_S * 0.5, vs.y - SAFE_Y - 16.0, MAP_S, 18))
	if map_mode == 0: minimap.position = _map_at()

## الخريطة الصغيرة فوق يمين
func _map_at() -> Vector2: return Vector2(root.get_viewport_rect().size.x - SAFE_X - MAP_S, SAFE_Y)

## الأزرار الصغيرة جنب الخريطة، من اليمين. الما ظاهر ما بيحجز مكان، ولو الشاشة ضيقة الباقي بينزل صف تاني
const TOP_D := 64.0
var bare := false          # ساحة السواقة: ما في خريطة، والصف الفوق حق لوحتها
func _top_row() -> void:
	if set_btn == null: return
	var o := Vector2(_map_at().x - 50.0, SAFE_Y + 32.0)
	if bare: o = Vector2(_map_at().x + MAP_S - 32.0, SAFE_Y + 148.0)
	elif player and player.inside: o.x = maxf(root.get_viewport_rect().size.x * 0.5 - 36.0, SAFE_X + HudTop.W + 276.0)      # جوه العربية: المراية الفوق بتفضل باينة
	var at := o
	for b: RoundBtn in [set_btn, time_btn, phone_btn, view_btn]:
		if not b.visible or b.get_parent() != root: continue
		if at.x - 42.0 < SAFE_X + HudTop.W: at = Vector2(o.x, at.y + 76.0)
		put_round(b, [at, TOP_D])
		at.x -= 76.0

## الفاضي في النص بين الركن والخريطة، تحت الأزرار الصغيرة
func mid_free() -> float: return root.get_viewport_rect().size.x - 2.0 * (SAFE_X + HudTop.WIDE)

## مكان اسم المكان والرسايل: في النص فوق. شاشة ضيقة: ينزل تحت الساعة (وتحت الأرقام لو مفتوحة) عشان ما يغطي حاجة
## والرسالة الطويلة تتلف على سطرين، عشان ما تدخل فوق الركن والخريطة
func seat_words() -> void:
	var free := mid_free()
	var wide := free >= 400.0
	var py := SAFE_Y + (72.0 if wide else (312.0 if top.box.visible else MAP_S + 58.0))
	var pw := minf(free, 760.0) if wide else root.get_viewport_rect().size.x - 2.0 * SAFE_X
	place_lbl.seat(root.get_viewport_rect().size.x * 0.5, py, pw)

## at = [المركز، القطر] من PadLayout.place
func put_round(b: RoundBtn, at: Array) -> void:
	var d := Vector2.ONE * float(at[1])
	b.custom_minimum_size = d
	_anchor(b, 0, 0, Rect2((at[0] as Vector2) - d * 0.5, d))

## بعد «رتّب الأزرار»
func pad_changed() -> void: _layout(); joy_draw.queue_redraw()

## في الويب: الهوامش الآمنة الحقيقية للتلفون (النوتش) من CSS env(safe-area-inset-*)
func _read_safe_area() -> void:
	SAFE_X = SAFE_MIN_X; SAFE_Y = SAFE_MIN_Y
	if not OS.has_feature("web"): return
	var r = JavaScriptBridge.eval("window.kordofanSafe ? window.kordofanSafe() : ''", true)
	if typeof(r) != TYPE_STRING or r == "": return
	var j = JSON.parse_string(r)
	if typeof(j) != TYPE_DICTIONARY or float(j.get("h", 0)) <= 0: return
	var w: float = float(j.get("w", 0)); var h: float = float(j["h"])
	var side := maxf(float(j["l"]), float(j["r"])); var tb := maxf(float(j["t"]), float(j["b"]))
	if touch and w > 0 and h > w:
		# التلفون بالطول واللعبة ملفوفة (main.gd): فوق/تحت الشاشة بقى جنب اللعبة
		var t := side; side = tb; tb = t; h = w
	var k: float = 720.0 / h                      # بكسل CSS → وحدات الواجهة
	SAFE_X = maxf(SAFE_MIN_X, side * k + 12.0)
	SAFE_Y = maxf(SAFE_MIN_Y, tb * k + 6.0)

## يثبّت عنصر على نقطة من الشاشة (ax, ay من 0 لـ 1) بإزاحة r
func _anchor(c: Control, ax: float, ay: float, r: Rect2) -> void:
	c.anchor_left = ax; c.anchor_right = ax; c.anchor_top = ay; c.anchor_bottom = ay
	c.offset_left = r.position.x; c.offset_top = r.position.y
	c.offset_right = r.position.x + r.size.x; c.offset_bottom = r.position.y + r.size.y

func _label(sz: int, align: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", UiKit.SAND)
	UiKit.outline(l)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l

func _button(text: String, ic: String, d: float, toggle := false) -> RoundBtn:
	var b := RoundBtn.new(text, ic, d)
	skin.add(b)
	b.toggle_mode = toggle
	if touch: b.mouse_filter = Control.MOUSE_FILTER_IGNORE   # الماوس المزيّف بيتبع الإصبع الأول بس — بنلمس بأنفسنا في _input
	root.add_child(b)
	return b

## شاشة التحميل: بنسيب فريمين عشان الشريط يترسم قبل الشغل التقيل
func loading(k: float, text: String) -> void:
	menu.progress(k, text)
	await get_tree().process_frame
	await get_tree().process_frame

## خطوة على خط التحميل: فريم واحد يترسم، وبعدو الشغل يكمّل
func loading_step(k: float, text := "") -> void:
	menu.progress(k, text)
	await get_tree().process_frame

func world_ready() -> void: menu.ready_to_play()

func start_game() -> void:
	for g in player.herd.goats: g["node"].visible = true
	menu.leave()
	started = true
	minimap.visible = true
	set_btn.visible = true
	time_btn.visible = true
	phone_btn.visible = true
	top.visible = true
	_top_row()
	joy_draw.queue_redraw()
	if touch:
		run_btn.visible = true; jump_btn.visible = true
	play_pressed.emit()

## وقت الإعدادات ما بنمسك اللمس: زراير اللوحة عادية، والماوس بيجيها من اللمس زي شاشات البداية
func open_settings() -> void:
	let_go()
	joy = Vector2.ZERO; joy_id = -1; look_ids.clear(); btn_ids.clear()
	joy_draw.queue_redraw()
	settings.in_game = started
	settings.lab_ok = not started                   # وسط الرحلة لا: الساحة بتقفل العالم كلو
	settings.open()

## الراحة: لازم يكون واقف على رجليهو
func open_rest(house := {}) -> void:
	if player.ride or player.on_moto or player.cur_speed() > 0.5: _say("انزل واقيف أول عشان ترتاح", "warn"); return
	let_go()
	joy = Vector2.ZERO; joy_id = -1; look_ids.clear(); btn_ids.clear()
	joy_draw.queue_redraw()
	rest.open(house)

## الوقت والمواسم: لمسة على الساعة، من أي مكان (سايق برضو)
func open_time() -> void:
	let_go()
	joy = Vector2.ZERO; joy_id = -1; look_ids.clear(); btn_ids.clear()
	joy_draw.queue_redraw()
	time_panel.open()

## المعيشة: st = المكان الواقف فيهو، أو {} للتلفون
func open_life(st: Dictionary) -> void:
	if st.is_empty(): open_phone(); return
	let_go()
	joy = Vector2.ZERO; joy_id = -1; look_ids.clear(); btn_ids.clear()
	joy_draw.queue_redraw()
	life_panel.life = life
	life_panel.open(st)

## التلفون. at = التطبيق البيفتح طوالي. لو في مكالمة مستنية، الزرار بيفتحها هي
func open_phone(at := "") -> void:
	_to_phone()
	if at == "" and not MangoTrade.calls().is_empty(): phone.ring_up()
	else: phone.open(at)

func _to_phone() -> void:
	let_go()
	joy = Vector2.ZERO; joy_id = -1; look_ids.clear(); btn_ids.clear()
	life_panel.close()
	phone.life = life; life_panel.life = life

## مكالمة تاجر مانجو: رنة، وزرار التلفون بيفضل أخضر لحدي ما ترد أو العرض ينتهي
var _ring: AudioStreamPlayer
func ring(t: String) -> void:
	if _ring == null:
		_ring = AudioStreamPlayer.new()
		_ring.stream = load("res://assets/sounds/ring.wav"); _ring.volume_db = -9.0
		add_child(_ring)
	_ring.play()
	Haptic.turn()
	_say(t, "good", "call")

func open_call(id := "") -> void:
	if MangoTrade.calls().is_empty(): return
	_to_phone(); phone.ring_up(id)

## الكلام مع شخصية معروفة (data/people.json)
func open_talk(id: String) -> void:
	let_go()
	joy = Vector2.ZERO; joy_id = -1; look_ids.clear(); btn_ids.clear()
	joy_draw.queue_redraw()
	talk_panel.open(life.talk, id)

func set_act_label(t: String, ic := "hand") -> void:
	act_btn.text = t + ("" if touch or t == "" else " F")
	act_btn.icon_name = ic
	act_btn.visible = t != "" and map_mode == 0

## زرار الرجوع (أندرويد): يقفل الخريطة، أو يرجع خطوة في القائمة، أو يطلع لو اتضغط مرتين
var _back_t := 0.0
func go_back() -> void:
	if pad.visible: pad.close(); return
	if quick.visible: quick.close(); return
	if settings.visible: settings.back(); return
	if time_panel.visible: time_panel.close(); return
	if rest.visible: rest.close(); return
	if phone.visible: phone.back(); return
	if life_panel.visible: life_panel.close(); return
	if talk_panel.visible: talk_panel.close(); return
	if map_mode == 1: close_map(); return
	if not started and menu.back(): return
	if not started or _back_t > 0.0: get_tree().quit(); return
	_back_t = 2.5
	_say("اضغط رجوع تاني عشان تطلع", "", "exit")

## جملة قصيرة في نص الشاشة (مكان اسم المكان)
func _say(t: String, kind := "", ic := "") -> void:
	place_lbl.say(t, kind, ic)
	_place_hide = 3.5; _place_t = 3.5

func set_mount_label(t: String, ic: String) -> void:
	mount_btn.text = t + ("" if touch or t == "" else " E")
	mount_btn.icon_name = ic
	mount_btn.kind = "brown" if on_moto else "go"
	mount_btn.visible = t != "" and map_mode == 0

## كل فريم من Player: أزرار الموتر والعدّاد بيظهرو بس وهو راكبو
func set_moto(on: bool, m: Motorbike) -> void:
	if on != on_moto:
		on_moto = on
		let_go()
		_layout()                         # زرار النزول وزرار الأمانة ليهم مكان تاني فوق الموتر
		if touch: run_btn.visible = not on and map_mode == 0
		moto_hud.show_for(on and map_mode == 0)
		joy = Vector2.ZERO; joy_id = -1; joy_draw.queue_redraw()
		time_btn.icon_name = "wheel" if on else "moon"             # وهو سايق ما بيرتاح: نفس الزرار بيبدّل طريقة التحكم
	if on: moto_hud.feed(m)
	var v := on and m is Car and (m as Car).has_inside() and map_mode == 0
	if v != view_btn.visible: view_btn.visible = v; _top_row()
	stuck.step(get_process_delta_time(), m if on and map_mode == 0 else null)

func let_go() -> void:
	gas_on = false; brake_on = false; horn_on = false; hand_on = false
	_hold = null
	if quick: quick.close()
	top.shut()
	moto_hud.release()
	if player and player.fight:
		player.fight.release()
		if not touch: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func jump_visible(v: bool) -> void:
	if touch: jump_btn.visible = v and map_mode == 0

func toggle_map() -> void:
	if map_mode == 1: close_map()
	else: open_map()

func open_map() -> void:
	let_go()
	map_mode = 1
	joy = Vector2.ZERO; joy_id = -1; look_ids.clear(); btn_ids.clear()      # نفك أي إصبع ماسك
	for b: RoundBtn in [jump_btn, mount_btn, act_btn, set_btn, time_btn, phone_btn, view_btn]: b.held = false
	big.open()
	_fit_map()

func close_map() -> void:
	map_mode = 0
	big.shut()
	_fit_map()

func _fit_map() -> void:
	var on := map_mode == 1
	var vs := root.get_viewport_rect().size
	if on: big.layout()
	minimap.size = big.win.size if on else Vector2(MAP_S, MAP_S)
	minimap.position = big.win.position if on else _map_at()
	map_arrow.queue_redraw()
	for c: Control in [fps_lbl, top, place_lbl, joy_draw, set_btn, time_btn, phone_btn]: c.visible = not on
	if on: act_btn.visible = false
	if touch: run_btn.visible = not on and not on_moto
	moto_hud.show_for(on_moto and not on)
	_top_row()
	map_pin.queue_redraw()

# ------------------------------------------------------------------ لمس: جويستيك + تدوير الكاميرا
func _joy_rest() -> Vector2:
	var vs := root.get_viewport_rect().size
	var x := SAFE_X + JOY_R + 40
	return Vector2(vs.x - x if PadLayout.left else x, vs.y - SAFE_Y - JOY_R - 40)

## الزرار (أو الخريطة) اللي تحت النقطة دي — في التلفون بس
func _hit(p: Vector2) -> Control:
	var best: Control = null
	var bd := 1e9
	for b: Control in moto_hud.buttons + [mount_btn, act_btn, jump_btn, run_btn, fire_btn, aim_btn, gun_btn, set_btn, time_btn, phone_btn, view_btn, stuck.btn]:
		if not b.is_visible_in_tree() or not b.get_global_rect().grow(6).has_point(p): continue
		var d := b.get_global_rect().get_center().distance_to(p) / b.size.x      # بين زرارين: الأقرب
		if d < bd: bd = d; best = b
	if best: return best
	if coach.visible and coach.skip.visible and coach.skip.get_global_rect().grow(8).has_point(p): return coach.skip
	if minimap.visible and minimap.get_global_rect().has_point(p): return minimap
	if gun.ammo.is_visible_in_tree() and gun.ammo.get_global_rect().grow(8).has_point(p): return gun.ammo
	return top.hit(p)

## الكاميرا: ورا العربية ولا في مقعد السواق (V في الكمبيوتر). الاختيار بيتحفظ مع الإعدادات
var view_btn: RoundBtn
func next_view() -> void:
	if not on_moto or not player.veh is Car or not (player.veh as Car).has_inside() or map_mode != 0: return
	GraphicsSettings.set_inside(not GraphicsSettings.inside)

func view_changed() -> void:
	if touch: view_btn.text = "برّه" if player.inside else "جوه"
	_top_row()
	moto_hud.dial.visible = not player.inside            # السرعة في الطبلون

## الغمضة بين المنظورين
var _lid: ColorRect
func blink(k: float) -> void:
	if _lid == null:
		if k <= 0.0: return
		_lid = ColorRect.new(); _lid.color = Color.BLACK
		_lid.set_anchors_preset(Control.PRESET_FULL_RECT); _lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(_lid); root.move_child(_lid, 0)
	_lid.visible = k > 0.0
	_lid.modulate.a = smoothstep(0.0, 0.9, k)

const CTL_NAMES := {"arrows": "أسهم", "wheel": "دركسون", "tilt": "ميزان (ميّل التلفون)", "buttons": "جويستيك وبنزين", "stick": "الجويستيك لوحدو"}
func next_ctl() -> void:
	var i := GraphicsSettings.CTLS.find(GraphicsSettings.moto_ctl)
	GraphicsSettings.set_moto_ctl(GraphicsSettings.CTLS[(i + 1) % GraphicsSettings.CTLS.size()])
	_say("التحكم: " + str(CTL_NAMES[GraphicsSettings.moto_ctl]), "", "wheel")

func _press(c: Control, down: bool) -> void:
	if c is RoundBtn and c != run_btn: (c as RoundBtn).held = down
	if moto_hud.press(c, down): pass
	elif c == run_btn:
		if down: run_btn.button_pressed = not run_btn.button_pressed; run_on = run_btn.button_pressed
	elif c == jump_btn:
		if down: jump_pressed = true
	elif c == mount_btn:
		if down: mount_pressed = true
	elif c == fire_btn: player.fight.trigger(down)
	elif c == aim_btn:
		if down: player.fight.set_aim(not player.fight.aim_on)
	elif c == gun_btn:
		if not down: player.fight.next()
	elif c == gun.ammo:
		if down: player.fight.reload()
	elif c == coach.skip:
		if not down: coach.stop()
	elif c == act_btn:
		if not down: life.act()           # لما الإصبع يترفع (زي الإعدادات)
	elif c == minimap:
		if down: toggle_map()
	elif c == set_btn:
		if not down: open_settings()      # لما الإصبع يترفع، عشان نفس اللمسة ما تضغط زرار في اللوحة
	elif c == stuck.btn:
		if not down: stuck.go()
	elif c == view_btn:
		if not down: next_view()
	elif c == time_btn:
		if not down: next_ctl() if on_moto and touch else open_rest()
	elif c == phone_btn:
		if not down: open_phone()
	elif c == top.who or c == top.box:
		if not down: top.toggle()          # الأرقام: كم فاضل وكم ناقص
	elif c == top.clock:
		if not down: open_time()

## الإصبع اتزحلق من البنزين للفرامل (أو العكس): الزرار الجديد هو البيشتغل. باقي الأزرار زي ما هي
func _swap_pedal(i: int, p: Vector2) -> void:
	var was: Control = btn_ids[i]
	if not on_moto or not was in [moto_hud.gas, moto_hud.brake]: return
	var to: Control = moto_hud.brake if was == moto_hud.gas else moto_hud.gas
	if not to.is_visible_in_tree() or was.get_global_rect().has_point(p) or not to.get_global_rect().grow(6).has_point(p): return
	btn_ids[i] = to
	if btn_ids.values().count(was) == 0: _press(was, false)        # ممكن يكون في إصبع تاني لسه عليهو
	_press(to, true)

## اللعبة مشت للخلفية وهو سايق (مكالمة مثلاً): كل الأزرار بتتفك، عشان البنزين ما يفضل ماسك لما يرجع
func drop_controls() -> void:
	if not on_moto: return
	let_go()
	joy = Vector2.ZERO; joy_id = -1; btn_ids.clear()
	joy_draw.queue_redraw()

func _input(e: InputEvent) -> void:
	if not started or settings.visible or rest.visible or time_panel.visible or life_panel.visible or phone.visible or talk_panel.visible or pad.visible: return
	if map_mode == 1:
		if e is InputEventScreenTouch: big.pointer(e.index, e.position, 1 if e.pressed else -1)
		elif e is InputEventScreenDrag: big.pointer(e.index, e.position, 0)
		elif e is InputEventMouse and e.device != InputEvent.DEVICE_ID_EMULATION:
			if e is InputEventMouseMotion: big.pointer(-1, e.position, 0)
			elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: big.pointer(-1, e.position, 1 if e.pressed else -1)
			elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: big.zoom(1.2, e.position)
			elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: big.zoom(1.0 / 1.2, e.position)
		elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE: close_map()
		else: return
		get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenTouch:
		var vs := root.get_viewport_rect().size
		if e.pressed:
			var jx: float = vs.x - e.position.x if PadLayout.left else e.position.x      # بُعد الإصبع من جهة الجويستيك
			var hit: Control = null
			if touch: hit = quick if quick.visible and quick.press(e.position) else _hit(e.position)
			if hit == act_btn or hit == top.who: _hold = hit; _hold_i = e.index; _hold_t = HOLD; _hold_p = e.position
			if hit:
				# إصبع على زرار: ما بيحرّك الكاميرا ولا الجويستيك لحدي ما يترفع
				btn_ids[e.index] = hit
				_fire_at = e.position
				_press(hit, true)
			elif on_moto and jx < vs.x * 0.42 and e.position.y > vs.y * 0.3 and moto_hud.grab(e.index, e.position): pass
			elif jx < vs.x * 0.42 and e.position.y > vs.y * 0.3 and joy_id == -1 and (not on_moto or moto_hud.uses_joy()):
				# الجويستيك بيظهر مكان الإصبع (بس جوه الشاشة)
				joy_id = e.index
				var edge := SAFE_X + JOY_R
				joy_base = Vector2(clampf(e.position.x, 0.0 if PadLayout.left else edge, vs.x - edge if PadLayout.left else vs.x), clampf(e.position.y, 0, vs.y - SAFE_Y - JOY_R))
				joy_knob = e.position; joy = Vector2.ZERO
			elif jx >= vs.x * 0.42 or e.position.y <= vs.y * 0.3 or (on_moto and not moto_hud.uses_joy()):
				look_ids[e.index] = [e.position, false]
		else:
			if btn_ids.get(e.index) == quick: quick.release(e.position); btn_ids.erase(e.index)
			elif btn_ids.has(e.index): _press(btn_ids[e.index], false); btn_ids.erase(e.index)
			moto_hud.let(e.index)
			if e.index == joy_id: joy_id = -1; joy = Vector2.ZERO
			look_ids.erase(e.index)
		joy_draw.queue_redraw()
	elif e is InputEventScreenDrag:
		if btn_ids.get(e.index) == quick: quick.move(e.position)
		if btn_ids.get(e.index) in [fire_btn, aim_btn]:          # إصبع الضرب بيلف الكاميرا كمان، زي ألعاب التصويب
			if _fire_at != Vector2.INF and e.position.distance_to(_fire_at) < LOOK_DEAD * 1.5: return
			_fire_at = Vector2.INF; look_acc += e.relative
			if player: player.manual_look()
			return
		if btn_ids.has(e.index): _swap_pedal(e.index, e.position); return
		if moto_hud.slide(e.index, e.position): return
		if e.index == joy_id:
			var d: Vector2 = e.position - joy_base
			if d.length() > JOY_R * 1.6: joy_base = e.position - d.normalized() * JOY_R * 1.6   # الأساس بيتبع الإصبع لو بعد كتير
			d = e.position - joy_base
			if d.length() > JOY_R: d = d.normalized() * JOY_R
			joy_knob = joy_base + d
			var v := d / JOY_R
			var m := v.length()
			v = Vector2.ZERO if m < JOY_DEAD else v / m * ((m - JOY_DEAD) / (1.0 - JOY_DEAD))
			joy = Vector2(v.x, -v.y)
			joy_draw.queue_redraw()
		elif look_ids.has(e.index):
			var L: Array = look_ids[e.index]
			if not L[1] and (e.position - L[0]).length() > LOOK_DEAD:
				L[1] = true
			if L[1]:
				look_acc += e.relative
				if player: player.manual_look()

var _fire_at := Vector2.INF

## من GunHud كل فريم: زرار السلاح لو عندو واحد، والضرب والتصويب والسلاح في يدو
var _arm_key := []
func arm_step() -> void:
	if player == null or player.fight == null or life == null: return
	var f: Gunfight = player.fight
	var can := started and map_mode == 0 and not on_moto and not _riding and not f.dead and not f.arms.list().is_empty()
	var key := [can, f.drawn and can, f.arms.cur(), f.aim_on]
	if key == _arm_key: return
	_arm_key = key
	armed = key[1]; PadLayout.has_gun = not f.arms.list().is_empty()
	gun_btn.visible = can
	if touch: gun_btn.text = "السلاح" if not armed else str(Arms.GUNS[f.arms.cur()]["short"])
	fire_btn.visible = armed and touch; aim_btn.visible = armed and touch
	if not fire_btn.visible: fire_btn.held = false
	aim_btn.kind = "lit" if f.aim_on else ""
	_layout()

## لف الكاميرا بالراحة: الحركة بتتجمع وتتطبق بالتدريج كل فريم
func _apply_look(dt: float) -> void:
	if look_acc == Vector2.ZERO or player == null: return
	var take := look_acc * (1.0 - exp(-dt * LOOK_DAMP))
	if look_acc.length() < 0.3: take = look_acc
	look_acc -= take
	player.look(take * LOOK_SENS)

func _draw_joy() -> void:
	if not touch or not started: return
	if on_moto and not moto_hud.uses_joy(): moto_hud.draw_steer(joy_draw); return
	var active := joy_id != -1
	var c := joy_base if active else _joy_rest()
	var k := joy_knob if active else c
	draw_stick(joy_draw, c, k, active)

## العصاية: قاعدة بنية بإطار، و4 أسهم، والراس. كلها من صورة الأيقونات (أمر رسم واحد)
static func draw_stick(on: Control, c: Vector2, k: Vector2, active := false) -> void:
	RoundBtn.disc(on, c, JOY_R, Color("2e241c"), UiKit.GOLD if active else UiKit.RIM, 4.0)
	for i in 4:
		on.draw_set_transform(c, i * PI / 2)
		RoundBtn.icon(on, "ar", Vector2(JOY_R - 14.0, 0), 17.0, UiKit.DUST)
	on.draw_set_transform(Vector2.ZERO)
	RoundBtn.disc(on, k, 36.0, Color("dcc99f") if active else Color("c9b48a"), Color("f3e3bc"))

# ------------------------------------------------------------------ الخريطة
## الخلفية صورة صغيرة (لون الأرض بس). الطرق والخيران بتترسم خطوط فوقها كل فريم — بالمقاس الحقيقي.
## الضغط على الخريطة بيفتح الكبيرة (BigMap): سحب وتقريب وتحديد وجهة.
const MAP_R := 160
const ROAD_COL := {"arterial": Color("f6dfb0"), "connector": Color("efd2a0"), "outskirt_track": Color("d9bb8a"), "town_street": Color("f1d6a8"), "lane": Color("e6c89a")}
const ROAD_PX := {"arterial": 3.2, "connector": 2.4, "outskirt_track": 1.6, "town_street": 1.2, "lane": 1.0}

func build_map() -> void:
	var W = WorldData
	var lo := Image.create(MAP_R, MAP_R, false, Image.FORMAT_RGB8)
	var sx: float = (W.max_x - W.min_x) / MAP_R
	var sz: float = (W.max_z - W.min_z) / MAP_R
	for y in MAP_R:
		for x in MAP_R:
			lo.set_pixel(x, y, W.map_color(W.min_x + (x + 0.5) * sx, W.min_z + (y + 0.5) * sz))
	lo.resize(MAP_R / 3, MAP_R / 3, Image.INTERPOLATE_LANCZOS)       # نعومة: ألوان الأرض بس، والدروب بتترسم فوقها
	lo.resize(MAP_R, MAP_R, Image.INTERPOLATE_CUBIC)
	map_tex = ImageTexture.create_from_image(lo)
	_build_plot_mesh()
	_build_road_mesh()
	_build_grove_mesh()

var plot_mesh: ArrayMesh
var road_mesh: ArrayMesh       # كل الشوارع بعرض الخريطة الصغيرة (MINI_PPM). الرسم خط خط كان بيعمل رجّة كل 143 متر
const MINI_PPM := 0.42

func _build_road_mesh() -> void:
	var v := PackedVector2Array()
	var cols := PackedColorArray()
	for r in WorldData.roads:
		var pts: PackedVector2Array = r["pts"]
		var hw := maxf(ROAD_PX[r["kind"]], float(r["hw"]) * 1.7 * MINI_PPM) * 0.5 / MINI_PPM
		var col: Color = ROAD_COL[r["kind"]]
		for i in pts.size() - 1:
			var d := (pts[i + 1] - pts[i]).normalized()
			var n := Vector2(-d.y, d.x) * hw
			var a := pts[i] - d * hw * (0.5 if i > 0 else 0.0)              # تراكب بسيط عشان الأركان ما تتفتح
			var b := pts[i + 1] + d * hw * (0.5 if i < pts.size() - 2 else 0.0)
			v.append_array(PackedVector2Array([a + n, b + n, b - n, a + n, b - n, a - n]))
			for q in 6: cols.append(col)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = cols
	road_mesh = ArrayMesh.new()
	road_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

var grove_mesh: ArrayMesh      # أرض الجناين خضرا (mesh واحد بإحداثيات العالم، مرة واحدة)
const GROVE_COL := Color(0.27, 0.42, 0.18)
func _build_grove_mesh() -> void:
	var v := PackedVector2Array()
	for e: Dictionary in WorldData.orchards:
		var poly: PackedVector2Array = e["poly"]
		for i in Geometry2D.triangulate_polygon(poly): v.append(poly[i])
	if v.is_empty(): return
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	grove_mesh = ArrayMesh.new()
	grove_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

var plot_rect := Rect2()

## كل الحيشان والسوق مربعات في mesh واحد بإحداثيات العالم (بيترسم بـ draw_set_transform)
func _build_plot_mesh() -> void:
	var W = WorldData
	var n: int = W.plots.size() / 6
	if n == 0: return
	var v := PackedVector2Array()
	var cl := PackedColorArray()
	plot_rect = Rect2(W.plots[0], W.plots[1], 0, 0)
	for j in n:
		var o := j * 6
		if W.plots[o + 5] < -1.5: continue            # حوش اتشال عشان السوق
		var px: float = W.plots[o]
		var pz: float = W.plots[o + 1]
		var co := cos(W.plots[o + 4])
		var si := sin(W.plots[o + 4])
		var hw: float = W.plots[o + 2] * 0.5
		var hd: float = W.plots[o + 3] * 0.5
		var q := []
		for e in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := Vector2(px + e.x * hw * co + e.y * hd * si, pz - e.x * hw * si + e.y * hd * co)
			q.append(p)
			plot_rect = plot_rect.expand(p)
		var col := Color(0.5, 0.3, 0.18) if W.plots[o + 5] >= 0.0 else Color(0.75, 0.55, 0.25)
		for i in [0, 1, 2, 0, 2, 3]:
			v.append(q[i]); cl.append(col)
	# المدارس والمستشفى والمرافق: الحوش ثم المباني
	for f in W.facilities:
		var fr := {"x": f["x"], "z": f["z"], "ry": f["ry"]}
		var parts: Array = [[0.0, 0.0, f["w"], f["d"], 0.0, Color(0.78, 0.68, 0.48)]]
		for b in f["blocks"]: parts.append([b[0], b[1], b[2], b[3], b[4], Color(0.45, 0.2, 0.14)])
		for part in parts:
			var c0 := cos(float(fr["ry"]))
			var s0 := sin(float(fr["ry"]))
			var o2 := Vector2(float(fr["x"]) + float(part[0]) * c0 + float(part[1]) * s0, float(fr["z"]) - float(part[0]) * s0 + float(part[1]) * c0)
			var c1 := cos(float(fr["ry"]) + float(part[4]))
			var s1 := sin(float(fr["ry"]) + float(part[4]))
			var q: Array[Vector2] = []
			for e: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
				var p := o2 + Vector2(e.x * float(part[2]) * c1 + e.y * float(part[3]) * s1, -e.x * float(part[2]) * s1 + e.y * float(part[3]) * c1)
				q.append(p)
				plot_rect = plot_rect.expand(p)
			for i: int in [0, 1, 2, 0, 2, 3]:
				v.append(q[i]); cl.append(part[5])
	# الملاعب: السور ثم الميدان
	for f in W.sports_fields:
		for part in [[float(f["w"]), float(f["d"]), Color(0.72, 0.6, 0.42)], [float(f["pitch"]["w"]), float(f["pitch"]["d"]), Color(0.36, 0.55, 0.36)]]:
			var fc := cos(float(f["ry"]))
			var fs := sin(float(f["ry"]))
			var q := []
			for e in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
				var p := Vector2(float(f["x"]) + e.x * part[0] * fc + e.y * part[1] * fs, float(f["z"]) - e.x * part[0] * fs + e.y * part[1] * fc)
				q.append(p)
				plot_rect = plot_rect.expand(p)
			for i in [0, 1, 2, 0, 2, 3]: v.append(q[i]); cl.append(part[2])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = cl
	plot_mesh = ArrayMesh.new()
	plot_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

## الوضع: [مركز الرؤية بالعالم، بكسل لكل متر]
func _map_view(_sz: Vector2) -> Array:
	return [big.c, big.ppm] if map_mode == 1 else [Vector2(player.pos.x, player.pos.z), MINI_PPM]

const MAP_MARGIN := 60.0       # بكسل زيادة حوالين الخريطة: بنعيد الرسم لما اللاعب يتحرّك أكتر منها
var _map_c := Vector2.ZERO     # مركز آخر رسمة (متر)
var _map_sz := Vector2.ZERO
var _map_drawn := -1.0         # مقياس الخريطة في آخر رسمة (-1 = لسه)

## كل فريم: بس نحرّك الطبقات. الرسم الكامل كان بياخد ~12 ملي ثانية في كل فريم جوه الأحياء
func _update_map() -> void:
	if map_tex == null or player == null or not minimap.visible: return
	var sz := minimap.size
	var v: Array = _map_view(sz)
	var c: Vector2 = v[0]
	var ppm: float = v[1]
	var off: Vector2 = (_map_c - c) * ppm
	if _map_drawn != ppm or _map_sz != sz or maxf(absf(off.x), absf(off.y)) > MAP_MARGIN:
		_map_drawn = ppm; _map_sz = sz; _map_c = c; off = Vector2.ZERO
		map_world.queue_redraw(); map_frame.queue_redraw(); map_route.queue_redraw(); map_marks.refresh(); map_herd.queue_redraw()
	# الطبقة بمقاسها الحقيقي (الخريطة + الهامش): لو مقاسها صفر، Godot بيخفيها كلها لما بدايتها تطلع من الشاشة
	var mini := map_mode == 0
	map_turn = player.yaw if mini and not GraphicsSettings.north_up else 0.0
	for l: Control in [map_world, map_route, map_marks, map_herd]:
		l.size = sz + Vector2.ONE * MAP_MARGIN * 2.0
		l.pivot_offset = l.size * 0.5 - off                       # بتلف حوالين مكانك
		l.rotation = map_turn
		l.position = off - Vector2.ONE * MAP_MARGIN
	map_marks.turned(map_turn)
	map_north.visible = mini
	map_north.position = sz * 0.5 + Vector2(0, 19.0 - sz.y * 0.5).rotated(map_turn)
	map_clip.set_shader_parameter("radius", sz.x * 0.5 - 3.0 if mini else 0.0)
	map_clip.set_shader_parameter("mid", minimap.position + sz * 0.5)
	_point_camp(c, ppm, sz, mini)
	map_pin.visible = guide.has_dest
	if guide.has_dest:                    # الوجهة برّه الخريطة الصغيرة: الدبوس بيقعد على الحافة في اتجاهها
		var q := ((guide.stop - c) * ppm).rotated(map_turn)
		var lim := sz / 2 - Vector2(16, 16)
		var k := minf(1.0, minf(lim.x / maxf(absf(q.x), 0.01), lim.y / maxf(absf(q.y), 0.01)))
		if mini: k = minf(1.0, (sz.x * 0.5 - 14.0) / maxf(q.length(), 0.01))
		map_pin.position = sz / 2 + q * k + (Vector2(0, 14) if k < 1.0 and q.y < 0.0 else Vector2.ZERO)
	map_arrow.position = sz / 2 + (Vector2(player.pos.x, player.pos.z) - c) * ppm
	map_arrow.rotation = PI - player.heading + map_turn

## الفريق: لو جوه الخريطة علامتو العادية بتظهر، ولو برّه علامة على الحافة بسهم عليهو
var _camp_dir := Vector2.UP
func _point_camp(c: Vector2, ppm: float, sz: Vector2, mini: bool) -> void:
	var v: Vector2 = (player.herd.home_pen() - c) * ppm
	var r := sz.x * 0.5
	map_camp.visible = mini and player.herd.home_pen() != Vector2.ZERO and v.length() > r - 6.0
	if not map_camp.visible: return
	var d := v.normalized().rotated(map_turn)
	map_camp.position = sz * 0.5 + d * (r - 21.0)
	if d.distance_to(_camp_dir) > 0.03: _camp_dir = d; map_camp.queue_redraw()

## نقطة لكل جمل من إبلك. الضايع ما بيبان: لازم تقص أثرو
var _herd_key := 0
func _herd_dots() -> PackedVector2Array:
	var out := PackedVector2Array()
	for cm: Camel in player.herd.camels:
		if cm.owner_id != "player" or cm.ridden or (life and life.book and life.book.stray.is_lost(cm)): continue
		out.append(Vector2(cm.position.x, cm.position.z))
	return out

func _draw_herd() -> void:
	if player == null or _map_drawn <= 0.0: return
	var o := map_herd.size * 0.5
	var r := 4.5 if map_mode == 1 else 3.6
	for p in _herd_dots():
		var q := o + (p - _map_c) * _map_drawn
		if not Rect2(Vector2.ZERO, map_herd.size).has_point(q): continue
		RoundBtn.disc(map_herd, q, r + 1.6, UiKit.GOLD, UiKit.DEEP, 1.6, 0.0)

func _draw_map() -> void:
	if map_tex == null or player == null: return
	var W = WorldData
	var ppm: float = _map_view(minimap.size)[1]
	var sz := minimap.size + Vector2.ONE * MAP_MARGIN * 2.0
	var minimap := map_world
	minimap.draw_rect(Rect2(Vector2.ZERO, sz), UiKit.PAGE)
	var c := _map_c
	var w2s := func(x: float, z: float) -> Vector2: return sz / 2 + (Vector2(x, z) - c) * ppm
	var view := Rect2(c - sz / 2 / ppm, sz / ppm).grow(30)
	var tl: Vector2 = w2s.call(W.min_x, W.min_z)
	minimap.draw_texture_rect(map_tex, Rect2(tl, Vector2(W.max_x - W.min_x, W.max_z - W.min_z) * ppm), false)
	var line := func(pts: PackedVector2Array, col: Color, w: float) -> void:
		var out := PackedVector2Array(); out.resize(pts.size())
		for i in pts.size(): out[i] = sz / 2 + (pts[i] - c) * ppm
		minimap.draw_polyline(out, col, w)
	var zoom := maxf(0.55, minf(1.0, ppm * 8.0))
	if grove_mesh and W.orchards.any(func(e: Dictionary) -> bool: return view.intersects(e["bb"])):
		minimap.draw_set_transform(sz / 2 - c * ppm, 0, Vector2(ppm, ppm))
		minimap.draw_mesh(grove_mesh, null, Transform2D.IDENTITY, GROVE_COL)
		minimap.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for k in W.khors:
		if view.intersects(_bbox(k)): line.call(k["pts"], Color("a9b9a8"), maxf(1.5, float(k["hw"]) * 2.0 * ppm))
	# المناطق السكنية والجناين (OSM) — حدود بس
	var ring := func(poly: PackedVector2Array, col: Color, w: float) -> void:
		var out := PackedVector2Array(); out.resize(poly.size() + 1)
		for i in poly.size(): out[i] = sz / 2 + (poly[i] - c) * ppm
		out[poly.size()] = out[0]
		minimap.draw_polyline(out, col, w)
	for e in W.orchards:
		if view.intersects(e["bb"]): ring.call(e["poly"], Color("88a95f"), 1.5)
	for e in W.res_polys:
		if view.intersects(e["bb"]): ring.call(e["poly"], Color("93573a"), 1.2)
	# حيشان الحي الأول (لما الخريطة مقرّبة) — mesh واحد محسوب مرة واحدة (رسمة واحدة في الفريم)
	if ppm >= 0.1 and plot_mesh != null and view.intersects(plot_rect):
		minimap.draw_set_transform(sz / 2 - c * ppm, 0, Vector2(ppm, ppm))
		minimap.draw_mesh(plot_mesh, null)
		minimap.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if ppm == MINI_PPM:
		minimap.draw_set_transform(sz / 2 - c * ppm, 0, Vector2(ppm, ppm))
		minimap.draw_mesh(road_mesh, null)
		minimap.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for r in (W.roads if ppm != MINI_PPM else []):
		if ppm < 0.055 and (r["kind"] == "town_street" or r["kind"] == "lane"): continue
		if r["kind"] == "lane" and ppm < 0.1: continue
		if view.intersects(_bbox(r)): line.call(r["pts"], ROAD_COL[r["kind"]], maxf(ROAD_PX[r["kind"]] * zoom, float(r["hw"]) * 1.7 * ppm))
	# بس الحاجات اللي جوه الشاشة (رسم الدواير غالي — 10 حفاير و 11 حلّة/فريق في الخريطة كلها)
	for h in W.hafirs:
		if not view.has_point(Vector2(h["x"], h["z"])): continue
		minimap.draw_circle(w2s.call(h["x"], h["z"]), maxf(2.0, float(h["r"]) * ppm), Color("4f7d8c"))
	for s in W.villages:
		if not view.has_point(Vector2(s["x"], s["z"])): continue
		var q: Vector2 = w2s.call(s["x"], s["z"])
		minimap.draw_circle(q, 5 * zoom, Color("fff1d6")); minimap.draw_circle(q, 3.6 * zoom, Color("7a3e1c"))
	for s in W.camps:
		if not view.has_point(Vector2(s["x"], s["z"])): continue
		var q: Vector2 = w2s.call(s["x"], s["z"])
		minimap.draw_circle(q, 5 * zoom, Color("3a1a08")); minimap.draw_circle(q, 3.6 * zoom, Color("e0a030") if s.get("home", false) else Color("c9b48a"))

## أسماء الأماكن. بتترسم في طبقة العلامات وفوقها: واضحة، وبتفضل معدولة والخريطة الصغيرة بتلف
func _map_names(on: Control, view: Rect2, ppm: float) -> void:
	var W = WorldData
	var sz := on.size
	var font: Font = UiKit.font(700) if map_mode == 1 else self.font
	var taken: Array[Rect2] = []                          # الكبيرة: الاسم المهم أول، والبيقع فوقو بيستنى لحدي ما تقرّب
	var lab := func(t: String, x: float, z: float, fs: int) -> void:
		if map_mode == 1:
			var bw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			var me := Rect2(Vector2(x, z) * ppm - Vector2(bw * 0.5, fs), Vector2(bw, fs * 1.3)).grow(2.0)
			for q in taken: if q.intersects(me): return
			taken.append(me)
		if not view.grow(200.0 / ppm).has_point(Vector2(x, z)): return
		on.draw_set_transform(sz / 2 + (Vector2(x, z) - _map_c) * ppm, -map_turn)
		var wdt := font.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		on.draw_string_outline(font, Vector2(-wdt / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, UiKit.DEEP)
		on.draw_string(font, Vector2(-wdt / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		on.draw_set_transform(Vector2.ZERO)
	var fs_big := 18 if map_mode > 0 else 15
	lab.call(W.town["short"], W.town["x"], float(W.town["z"]) - 120, fs_big + 4)
	if ppm >= 0.09:
		var big_one := map_mode == 1
		var fm := 16 if big_one else 14
		if big_one and not W.market.is_empty() and ppm >= 0.15: lab.call(W.market["name"], W.market["x"], float(W.market["z"]) + (36.0 / ppm if ppm < 0.3 else 0.0), 17)
		for s in W.settle: lab.call(s["name"], s["x"], float(s["z"]) - (25.0 / ppm if big_one else 22 / maxf(ppm, 0.05) * 0.4), fs_big)
		if big_one and ppm >= 0.3:
			for q: Dictionary in W.market_parts: if q["id"] == "market_hall": lab.call(q["name"], q["x"], q["z"], fm)
		if big_one: for s in W.stations: if ppm >= (0.15 if s["use"] == "bus" else 0.3): lab.call(s["name"], s["x"], float(s["z"]) + (-24.0 if s["use"] == "near" else 34.0) / ppm, fm)
		if ppm >= 0.15: lab.call(MangoTrade.SHADE_NAME, MangoTrade.SHADE.x, MangoTrade.SHADE.y + (34.0 if big_one else 26.0) / ppm, fm)
		if ppm >= 0.15:
			for f in W.sports_fields: lab.call(f["name"], f["x"], f["z"], fm)
			for f in W.facilities:
				if ppm >= (0.5 if f["source"] == "map_seen" and float(f["w"]) * float(f["d"]) < 1200.0 else 0.3) or (f["source"] != "map_seen" and f["kind"] in ["health", "livestock", "hq", "police", "prison", "base"]): lab.call(f["name"], f["x"], f["z"], fm - 1)
		if not big_one and not W.market.is_empty() and ppm >= 0.15: lab.call(W.market["name"], W.market["x"], W.market["z"], 14)
	else:
		for s in W.settle: lab.call(s["name"], s["x"], float(s["z"]) - 6 / maxf(ppm, 0.01), 13)

## الدرب على الخريطة: القدامك أصفر، والورا باهت
func _draw_route() -> void:
	if not guide.has_dest or guide.route.size() < 2: return
	var sz := map_route.size
	var done := PackedVector2Array()
	var todo := PackedVector2Array()
	var me := guide.point_at(guide.at)
	for i in guide.route.size():
		var q := sz / 2 + (guide.route[i] - _map_c) * _map_drawn
		if guide.cum[i] <= guide.at: done.append(q)
		else: todo.append(q)
	var m := sz / 2 + (me - _map_c) * _map_drawn
	done.append(m); todo.insert(0, m)
	var w := 7.0 if map_mode == 1 else 5.0
	if done.size() > 1: map_route.draw_polyline(done, Color("a08a62"), w * 0.6)
	if todo.size() > 1:
		map_route.draw_polyline(todo, UiKit.INK, w + 4.0)
		map_route.draw_polyline(todo, Color("ffd21a") if guide.state == NavGuide.OK else Color("ff8a4a"), w)

func _draw_map_arrow() -> void:
	if map_mode == 1:                      # زي «موقعك» في الدليل
		RoundBtn.disc(map_arrow, Vector2.ZERO, 18, MapMarks.ME_COL, Color.WHITE, 2.5, 2.0)
		RoundBtn.icon(map_arrow, "up", Vector2(0, -1), 25, Color.WHITE)
		return
	var pts := PackedVector2Array([Vector2(0, -14), Vector2(10, 10), Vector2(0, 5), Vector2(-10, 10)])
	map_arrow.draw_colored_polygon(pts, Color.WHITE)
	pts.append(pts[0])
	map_arrow.draw_polyline(pts, Color("7a2a0a"), 2.5)

var scale_w := 0.0            # طول خط المقياس في الكبيرة
func _draw_map_frame() -> void:
	if player == null: return
	var sz := minimap.size
	var ppm: float = _map_view(sz)[1]
	var minimap := map_frame
	if map_mode > 0:
		# مقياس رسم
		var km := 5000.0
		for q in [100.0, 200.0, 500.0, 1000.0, 2000.0]:
			if q * ppm > 90.0: km = q; break
		var y := sz.y - 24.0
		scale_w = km * ppm
		minimap.draw_rect(Rect2(SAFE_X - 2, y - 4.5, scale_w + 4, 9), UiKit.DEEP)
		minimap.draw_rect(Rect2(SAFE_X, y - 2.5, scale_w, 5), UiKit.SAND)
		minimap.draw_string_outline(font, Vector2(SAFE_X, y - 12), UiKit.dist(km), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, UiKit.DEEP)
		minimap.draw_string(font, Vector2(SAFE_X, y - 12), UiKit.dist(km), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiKit.SAND)
	# حقوق بيانات الخريطة — ظاهرة في كل أحجام الخريطة
	var cr := "© OpenStreetMap"
	var cfs := 15 if map_mode > 0 else 10
	var cw := font.get_string_size(cr, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	var cp := Vector2(SAFE_X + scale_w + 18.0, sz.y - 19.0) if map_mode > 0 else Vector2((sz.x - cw) * 0.5, sz.y - 24)
	minimap.draw_string_outline(font, cp, cr, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, 4, UiKit.DEEP)
	minimap.draw_string(font, cp, cr, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color.WHITE)
	if map_mode > 0: return
	var m := sz * 0.5
	minimap.draw_arc(m, m.x - 2.0, 0, TAU, 72, UiKit.DEEP, 4.0, true)
	minimap.draw_arc(m, m.x - 6.0, 0, TAU, 72, UiKit.FILL, 6.5, true)

## مستطيل حول الخط (محفوظ عشان ما نحسبه كل فريم)
func _bbox(item: Dictionary) -> Rect2:
	if not item.has("bbox"):
		var pts: PackedVector2Array = item["pts"]
		var r := Rect2(pts[0], Vector2.ZERO)
		for p in pts: r = r.expand(p)
		item["bbox"] = r
	return item["bbox"]

# ------------------------------------------------------------------ الضغطة الطويلة
const HOLD := 0.35
var _hold: Control
var _hold_i := -1
var _hold_t := 0.0
var _hold_p := Vector2.ZERO

func _holding(dt: float) -> void:
	if _hold == null: return
	if btn_ids.get(_hold_i) != _hold or not _hold.is_visible_in_tree(): _hold = null; return
	_hold_t -= dt
	if _hold_t > 0.0: return
	var c := _hold
	_hold = null
	var list := life.quick()
	if list.is_empty(): return                         # ما في شي نختارو: الضغطة بتفضل عادية
	if c is RoundBtn: (c as RoundBtn).held = false
	btn_ids[_hold_i] = quick
	top.shut()
	var r := c.get_global_rect()
	var at := Vector2(r.position.x, r.end.y + 12.0)               # تحت الركن
	if c == act_btn:                                               # جنب الأزرار من جوه، وما فوق الجويستيك
		var all := r
		for b: RoundBtn in [run_btn, jump_btn, mount_btn] + moto_hud.buttons: if b.is_visible_in_tree(): all = all.merge(b.get_global_rect())
		var joy_end := SAFE_X + 2.0 * JOY_R + 46.0
		at.y = r.end.y - 12.0 - QuickPick.tall(list)
		at.x = maxf(all.position.x - 32.0 - QuickPick.ROW.x, joy_end)
		if PadLayout.left: at.x = minf(all.end.x + 32.0, root.get_viewport_rect().size.x - joy_end - QuickPick.ROW.x)
	quick.open(list, at, r, _hold_p)
	Haptic.tap()

# ------------------------------------------------------------------ كل فريم
var _info_t := 0.0
var _riding := false
func _process(dt: float) -> void:
	if not started or player == null: return
	_apply_look(dt)
	_holding(dt)
	gun.step(dt)
	if (player.ride != null) != _riding: _riding = player.ride != null; _layout()          # فوق الجمل الجري هو الزرار الكبير
	var vs := root.get_viewport_rect().size
	if vs != _last_vs:          # لفّيت التلفون: نعيد ترتيب الخريطة والجويستيك
		_last_vs = vs
		_read_safe_area(); _layout()
		_fit_map()
		joy_draw.queue_redraw()
		coach.place()
	_safe_t -= dt
	if _safe_t <= 0:            # النوتش بيتغير لو لفّيت التلفون للجهة التانية (نفس المقاس)
		_safe_t = 2.0
		var ox := SAFE_X; var oy := SAFE_Y
		_read_safe_area()
		if ox != SAFE_X or oy != SAFE_Y: _layout(); joy_draw.queue_redraw()
	_update_map()
	_back_t -= dt
	if map_mode == 0: top.step(dt)
	_info_t -= dt
	if _info_t <= 0:            # 4 مرات في الثانية كفاية (تغيير النص في كل فريم غالي)
		_info_t = 0.25
		if guide.has_dest: map_route.queue_redraw()
		if map_mode == 1: big.refresh()
		fps_lbl.text = "%d fps  ·  %d, %d" % [Engine.get_frames_per_second(), player.pos.x, player.pos.z]
		top.tick()
		var ringing := "" if MangoTrade.calls().is_empty() else "go"
		if ringing != phone_btn.kind:
			phone_btn.kind = ringing; phone_btn.caption = ringing != ""; phone_btn.text = "بيرن" if ringing != "" else "التلفون"
			_top_row()
		map_marks.tick()
		var hk := hash(Array(_herd_dots()).map(func(p: Vector2) -> Vector2: return p.round()))
		if hk != _herd_key: _herd_key = hk; map_herd.queue_redraw()
	_place_t -= dt
	if _place_t <= 0:
		_place_t = 0.5
		var n: String = WorldData.place_name(player.pos.x, player.pos.z)
		if n != _place:
			_place = n; place_lbl.say(n, "place"); _place_hide = 3.5
	_place_hide -= dt
	if _place_hide <= 0.0: place_lbl.hush()
	place_lbl.tick(dt)
