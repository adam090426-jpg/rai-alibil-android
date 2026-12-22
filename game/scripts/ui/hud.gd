class_name Hud
extends CanvasLayer
## الواجهة: شاشة البداية، الخريطة الصغيرة، اسم المكان، عدد إبلك، وأزرار التلفون والجويستيك.
## كل الكلام بالعربي. الخط Noto Sans Arabic المرفق مع اللعبة.

signal play_pressed

var started := false
var joy := Vector2.ZERO        # اتجاه الجويستيك (y لقدام)
var run_on := false
var jump_pressed := false
var mount_pressed := false
var player  # Player (للكاميرا والخريطة)
var touch := Quality.mobile()

## الهوامش الآمنة (النوتش وحواف التلفون المدوّرة) — بوحدات الواجهة (الارتفاع دايماً 720).
## أقل شي 44/18؛ في الويب بنقرأ safe-area-inset من الصفحة (window.kordofanSafe في index.html) ونزيد لو أكبر.
const SAFE_MIN_X := 44.0
const SAFE_MIN_Y := 18.0
var SAFE_X := SAFE_MIN_X
var SAFE_Y := SAFE_MIN_Y
const MAP_S := 168.0
const JOY_R := 78.0          # نصف قطر الجويستيك
const JOY_DEAD := 0.12       # منطقة ميتة في النص
const LOOK_DEAD := 7.0       # بكسلات لازم تتحرك قبل ما الكاميرا تلف (عشان اللمسة ما تهز الكاميرا)
const LOOK_SENS := 1.15
const LOOK_DAMP := 16.0      # نعومة لف الكاميرا (أكبر = أسرع استجابة)

var root: Control
var start_panel: Control
var loading_lbl: Label
var play_btn: Button
var place_lbl: Label
var info_lbl: Label
var fps_lbl: Label
var mount_btn: Button
var run_btn: Button
var jump_btn: Button
var minimap: Control
var map_world := Control.new()
var map_arrow := Control.new()
var map_frame := Control.new()
var map_mode := 0          # 0 صغيرة، 1 كل المنطقة، 2 مقرّبة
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
	font = WorldBuilder.ui_font()
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 24
	root = Control.new()
	root.theme = th
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	joy_draw = Control.new()
	joy_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	joy_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_draw.draw.connect(_draw_joy)
	root.add_child(joy_draw)

	minimap = Control.new()
	minimap.position = Vector2(SAFE_X, SAFE_Y)
	minimap.size = Vector2(MAP_S, MAP_S)
	minimap.clip_contents = true
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE if touch else Control.MOUSE_FILTER_STOP
	# 3 طبقات: map_world (الشوارع والأسماء، بتترسم مرة وبتتحرّك)، السهم (بيتحرّك ويلف بس)، والإطار
	for l: Control in [map_world, map_arrow, map_frame]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		minimap.add_child(l)
	map_world.draw.connect(_draw_map)
	map_arrow.draw.connect(_draw_map_arrow)
	map_frame.draw.connect(_draw_map_frame)
	minimap.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed): toggle_map())
	minimap.visible = false
	root.add_child(minimap)

	# ترتيب الشاشة (ما في حاجة بتغطي التانية):
	#   فوق-شمال: الخريطة، وتحتها الـ fps صغير     فوق-يمين: عدد الإبل
	#   فوق-نص (سطر تاني، تحت الشريط): اسم المكان (بيظهر ويختفي)
	#   تحت-شمال: الجويستيك                          تحت-يمين: جري، قفز، اركب
	place_lbl = _label(32, HORIZONTAL_ALIGNMENT_CENTER)
	_anchor(place_lbl, 0.5, 0.0, Rect2(-260, SAFE_Y + 62, 520, 48))
	place_lbl.modulate.a = 0
	info_lbl = _label(24, HORIZONTAL_ALIGNMENT_RIGHT)
	_anchor(info_lbl, 1.0, 0.0, Rect2(-SAFE_X - 220, SAFE_Y, 220, 36))
	fps_lbl = _label(14, HORIZONTAL_ALIGNMENT_LEFT)
	_anchor(fps_lbl, 0.0, 0.0, Rect2(SAFE_X + 2, SAFE_Y + MAP_S + 4, 200, 22))
	fps_lbl.modulate = Color(1, 1, 1, 0.55)

	# أزرار التلفون: قوس حوالين الإبهام اليمين (المكان بيتحدد في _layout)
	run_btn = _button("جري", Vector2.ZERO, Vector2(132, 132), true)
	run_btn.toggled.connect(func(on): run_on = on)
	jump_btn = _button("قفز", Vector2.ZERO, Vector2(104, 104))
	jump_btn.button_down.connect(func(): jump_pressed = true)
	mount_btn = _button("", Vector2.ZERO, Vector2(262, 84))
	mount_btn.button_down.connect(func(): mount_pressed = true)
	mount_btn.visible = false
	for b in [run_btn, jump_btn]: b.visible = false
	_read_safe_area()
	_layout()

	_build_start()

## يرتّب الأزرار والكلام حسب الهوامش الآمنة الحالية
func _layout() -> void:
	var bx := -SAFE_X
	var by := -SAFE_Y - 14
	_anchor(run_btn, 1, 1, Rect2(bx - 132, by - 132, 132, 132))
	_anchor(jump_btn, 1, 1, Rect2(bx - 132 - 118, by - 104 + 6, 104, 104))
	_anchor(mount_btn, 1, 1, Rect2(bx - 262, by - 132 - 20 - 84, 262, 84))
	_anchor(info_lbl, 1.0, 0.0, Rect2(-SAFE_X - 220, SAFE_Y, 220, 36))
	_anchor(fps_lbl, 0.0, 0.0, Rect2(SAFE_X + 2, SAFE_Y + MAP_S + 4, 200, 22))
	if map_mode == 0: minimap.position = Vector2(SAFE_X, SAFE_Y)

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
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.07, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l

func _button(text: String, pos: Vector2, sz: Vector2, toggle := false) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.position = pos; b.size = sz
	b.add_theme_font_size_override("font_size", 26)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.06, 0.03, 0.45)
	sb.set_corner_radius_all(int(sz.y / 2))
	sb.border_color = Color(1, 0.95, 0.85, 0.7); sb.set_border_width_all(3)
	var sp: StyleBoxFlat = sb.duplicate(); sp.bg_color = Color(0.85, 0.55, 0.2, 0.7)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sp)
	b.add_theme_stylebox_override("hover_pressed", sp)
	if touch: b.mouse_filter = Control.MOUSE_FILTER_IGNORE   # الماوس المزيّف بيتبع الإصبع الأول بس — بنلمس بأنفسنا في _input
	root.add_child(b)
	# الزر يتثبت في الركن تحت-يمين
	b.anchor_left = 1; b.anchor_right = 1; b.anchor_top = 1; b.anchor_bottom = 1
	b.offset_left = pos.x; b.offset_top = pos.y; b.offset_right = pos.x + sz.x; b.offset_bottom = pos.y + sz.y
	return b

func _build_start() -> void:
	start_panel = ColorRect.new()
	start_panel.color = Color(0.12, 0.06, 0.03, 0.86)
	start_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(start_panel)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	box.custom_minimum_size = Vector2(760, 0)
	box.position = Vector2(-380, -200)
	start_panel.add_child(box)
	var title := Label.new(); title.text = "كردفان"; title.add_theme_font_size_override("font_size", 84)
	title.add_theme_color_override("font_color", Color("f2c46a")); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new(); sub.text = "راعي الإبل — من أبو جبيهة"; sub.add_theme_font_size_override("font_size", 30)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	loading_lbl = Label.new(); loading_lbl.text = "بنبني في العالم..."; loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(loading_lbl)
	play_btn = Button.new(); play_btn.text = "  ابدأ الرحلة  "; play_btn.add_theme_font_size_override("font_size", 36)
	play_btn.visible = false; play_btn.focus_mode = Control.FOCUS_NONE
	play_btn.pressed.connect(start_game)
	box.add_child(play_btn)
	var help := Label.new()
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 20)
	help.modulate = Color(1, 1, 1, 0.8)
	help.text = "اسحب في النص الشمال للمشي • اسحب في اليمين عشان تلف الكاميرا\nقرّب من جمل واضغط «اركب الجمل» • اضغط الخريطة عشان تكبر" if touch \
		else "WASD أو الأسهم للمشي • Shift للجري • Space للقفز • E لركوب الجمل\nاسحب بالماوس عشان تلف الكاميرا • العجلة للتقريب • M للخريطة"
	box.add_child(help)
	var credit := Label.new()   # ترخيص CC BY للجمل — لازم يفضل ظاهر (docs/CREDITS.md)
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credit.add_theme_font_size_override("font_size", 14)
	credit.modulate = Color(1, 1, 1, 0.55)
	credit.text = "Camel model: Poly by Google (CC BY 3.0) • Map: © OpenStreetMap contributors"
	box.add_child(credit)
	var ver := Label.new()
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.add_theme_font_size_override("font_size", 14)
	ver.modulate = Color(1, 1, 1, 0.45)
	ver.text = UpdateCheck.version_text()
	box.add_child(ver)
	# زرار التحديث: بيظهر بس لو GitHub فيه Release أحدث (scripts/core/update_check.gd)
	var upd_btn := Button.new()
	upd_btn.text = "  في نسخة جديدة — نزّل  "
	upd_btn.add_theme_font_size_override("font_size", 24)
	upd_btn.add_theme_color_override("font_color", Color("f2c46a"))
	upd_btn.focus_mode = Control.FOCUS_NONE
	upd_btn.visible = false
	start_panel.add_child(upd_btn)    # فوق في النص (برّه الصندوق عشان ما يدفّر الكلام لتحت)
	_anchor(upd_btn, 0.5, 0.0, Rect2(-260, SAFE_Y + 10, 520, 56))
	var uc := UpdateCheck.new()
	add_child(uc)
	uc.update_found.connect(func(url: String, tag: String):
		upd_btn.text = "  في نسخة جديدة %s — نزّل  " % tag.trim_prefix("native-v")
		upd_btn.visible = true
		upd_btn.pressed.connect(func(): OS.shell_open(url)))

func world_ready() -> void:
	loading_lbl.visible = false
	play_btn.visible = true

func start_game() -> void:
	start_panel.visible = false
	started = true
	minimap.visible = true
	joy_draw.queue_redraw()
	if touch:
		run_btn.visible = true; jump_btn.visible = true
	play_pressed.emit()

func set_mount_label(t: String) -> void:
	if mount_btn.text != t:
		mount_btn.text = t + ("" if touch or t == "" else "  (E)")
		mount_btn.visible = t != ""

func jump_visible(v: bool) -> void:
	if touch: jump_btn.visible = v

func toggle_map() -> void:
	map_mode = (map_mode + 1) % 3
	var vs := root.get_viewport_rect().size
	if map_mode > 0:
		var s := minf(minf(vs.y - 2 * SAFE_Y - 24, vs.x - 2 * SAFE_X), 620.0)
		minimap.size = Vector2(s, s); minimap.position = Vector2((vs.x - s) / 2, (vs.y - s) / 2)
	else:
		minimap.size = Vector2(MAP_S, MAP_S); minimap.position = Vector2(SAFE_X, SAFE_Y)
	fps_lbl.visible = map_mode == 0

# ------------------------------------------------------------------ لمس: جويستيك + تدوير الكاميرا
func _joy_rest() -> Vector2:
	var vs := root.get_viewport_rect().size
	return Vector2(SAFE_X + JOY_R + 40, vs.y - SAFE_Y - JOY_R - 40)

## الزرار (أو الخريطة) اللي تحت النقطة دي — في التلفون بس
func _hit(p: Vector2) -> Control:
	for b in [mount_btn, jump_btn, run_btn]:
		if b.visible and b.get_global_rect().grow(6).has_point(p): return b
	if minimap.visible and minimap.get_global_rect().has_point(p): return minimap
	return null

func _press(c: Control, down: bool) -> void:
	if c == run_btn:
		if down: run_btn.button_pressed = not run_btn.button_pressed; run_on = run_btn.button_pressed
	elif c == jump_btn:
		if down: jump_pressed = true
		jump_btn.modulate = Color(1, 0.8, 0.55) if down else Color.WHITE
	elif c == mount_btn:
		if down: mount_pressed = true
		mount_btn.modulate = Color(1, 0.8, 0.55) if down else Color.WHITE
	elif c == minimap:
		if down: toggle_map()

func _input(e: InputEvent) -> void:
	if not started: return
	if e is InputEventScreenTouch:
		var vs := root.get_viewport_rect().size
		if e.pressed:
			var hit := _hit(e.position) if touch else null
			if hit:
				# إصبع على زرار: ما بيحرّك الكاميرا ولا الجويستيك لحدي ما يترفع
				btn_ids[e.index] = hit
				_press(hit, true)
			elif e.position.x < vs.x * 0.42 and e.position.y > vs.y * 0.3 and joy_id == -1:
				# الجويستيك بيظهر مكان الإصبع (بس جوه الشاشة)
				joy_id = e.index
				joy_base = Vector2(clampf(e.position.x, SAFE_X + JOY_R, vs.x), clampf(e.position.y, 0, vs.y - SAFE_Y - JOY_R))
				joy_knob = e.position; joy = Vector2.ZERO
			elif e.position.x >= vs.x * 0.42 or e.position.y <= vs.y * 0.3:
				look_ids[e.index] = [e.position, false]
		else:
			if btn_ids.has(e.index): _press(btn_ids[e.index], false); btn_ids.erase(e.index)
			if e.index == joy_id: joy_id = -1; joy = Vector2.ZERO
			look_ids.erase(e.index)
		joy_draw.queue_redraw()
	elif e is InputEventScreenDrag:
		if btn_ids.has(e.index): return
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

## لف الكاميرا بالراحة: الحركة بتتجمع وتتطبق بالتدريج كل فريم
func _apply_look(dt: float) -> void:
	if look_acc == Vector2.ZERO or player == null: return
	var take := look_acc * (1.0 - exp(-dt * LOOK_DAMP))
	if look_acc.length() < 0.3: take = look_acc
	look_acc -= take
	player.look(take * LOOK_SENS)

func _draw_joy() -> void:
	if not touch or not started: return
	var active := joy_id != -1
	var c := joy_base if active else _joy_rest()
	var k := joy_knob if active else c
	joy_draw.draw_circle(c, JOY_R, Color(0.1, 0.06, 0.03, 0.22 if active else 0.12))
	joy_draw.draw_arc(c, JOY_R, 0, TAU, 48, Color(1, 0.95, 0.85, 0.55 if active else 0.28), 3, true)
	joy_draw.draw_circle(k, 32, Color(1, 0.95, 0.85, 0.6 if active else 0.3))

# ------------------------------------------------------------------ الخريطة
## الخلفية صورة صغيرة (لون الأرض بس). الطرق والخيران بتترسم خطوط فوقها كل فريم — بالمقاس الحقيقي.
## الضغط على الخريطة: صغيرة → كل المنطقة (18.6 كم) → مقرّبة حول الراعي (5 كم) → صغيرة.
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
	map_tex = ImageTexture.create_from_image(lo)
	_build_plot_mesh()

var plot_mesh: ArrayMesh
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
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = cl
	plot_mesh = ArrayMesh.new()
	plot_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

## الوضع: [مركز الرؤية بالعالم، بكسل لكل متر]
func _map_view(sz: Vector2) -> Array:
	var W = WorldData
	var p: Vector3 = player.pos
	match map_mode:
		1: return [Vector2((W.min_x + W.max_x) / 2, (W.min_z + W.max_z) / 2), sz.x / (W.max_x - W.min_x)]
		2: return [Vector2(p.x, p.z), sz.x / 5000.0]
	return [Vector2(p.x, p.z), 0.42]

const MAP_MARGIN := 60.0       # بكسل زيادة حوالين الخريطة: بنعيد الرسم لما اللاعب يتحرّك أكتر منها
var _map_c := Vector2.ZERO     # مركز آخر رسمة (متر)
var _map_sz := Vector2.ZERO
var _map_drawn := -1           # وضع الخريطة في آخر رسمة (-1 = لسه)

## كل فريم: بس نحرّك الطبقات. الرسم الكامل كان بياخد ~12 ملي ثانية في كل فريم جوه الأحياء
func _update_map() -> void:
	if map_tex == null or player == null or not minimap.visible: return
	var sz := minimap.size
	var v: Array = _map_view(sz)
	var c: Vector2 = v[0]
	var ppm: float = v[1]
	var off: Vector2 = (_map_c - c) * ppm
	if _map_drawn != map_mode or _map_sz != sz or maxf(absf(off.x), absf(off.y)) > MAP_MARGIN:
		_map_drawn = map_mode; _map_sz = sz; _map_c = c; off = Vector2.ZERO
		map_world.queue_redraw(); map_frame.queue_redraw()
	# الطبقة بمقاسها الحقيقي (الخريطة + الهامش): لو مقاسها صفر، Godot بيخفيها كلها لما بدايتها تطلع من الشاشة
	map_world.size = sz + Vector2.ONE * MAP_MARGIN * 2.0
	map_world.position = off - Vector2.ONE * MAP_MARGIN
	map_arrow.position = sz / 2 + (Vector2(player.pos.x, player.pos.z) - c) * ppm
	map_arrow.rotation = PI - player.heading

func _draw_map() -> void:
	if map_tex == null or player == null: return
	var W = WorldData
	var ppm: float = _map_view(minimap.size)[1]
	var sz := minimap.size + Vector2.ONE * MAP_MARGIN * 2.0
	var minimap := map_world
	minimap.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.1, 0.05, 0.02, 0.6))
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
	for k in W.khors:
		if view.intersects(_bbox(k)): line.call(k["pts"], Color("a9b9a8"), maxf(1.5, float(k["hw"]) * 2.0 * ppm))
	# المناطق السكنية والجناين (OSM) — حدود بس
	var ring := func(poly: PackedVector2Array, col: Color, w: float) -> void:
		var out := PackedVector2Array(); out.resize(poly.size() + 1)
		for i in poly.size(): out[i] = sz / 2 + (poly[i] - c) * ppm
		out[poly.size()] = out[0]
		minimap.draw_polyline(out, col, w)
	for e in W.orchards:
		if view.intersects(e["bb"]): ring.call(e["poly"], Color(0.42, 0.55, 0.3, 0.9), 1.5)
	for e in W.res_polys:
		if view.intersects(e["bb"]): ring.call(e["poly"], Color(0.55, 0.3, 0.18, 0.7), 1.2)
	# حيشان الحي الأول (لما الخريطة مقرّبة) — mesh واحد محسوب مرة واحدة (رسمة واحدة في الفريم)
	if ppm >= 0.1 and plot_mesh != null and view.intersects(plot_rect):
		minimap.draw_set_transform(sz / 2 - c * ppm, 0, Vector2(ppm, ppm))
		minimap.draw_mesh(plot_mesh, null)
		minimap.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for r in W.roads:
		if map_mode == 1 and (r["kind"] == "town_street" or r["kind"] == "lane"): continue
		if r["kind"] == "lane" and ppm < 0.1: continue
		if view.intersects(_bbox(r)): line.call(r["pts"], ROAD_COL[r["kind"]], ROAD_PX[r["kind"]] * zoom)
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
	var lab := func(t: String, x: float, z: float, fs: int) -> void:
		if not view.grow(200.0 / ppm).has_point(Vector2(x, z)): return
		var q: Vector2 = w2s.call(x, z)
		var wdt := font.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		minimap.draw_string_outline(font, q - Vector2(wdt / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.24, 0.1, 0.02, 0.9))
		minimap.draw_string(font, q - Vector2(wdt / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	var fs_big := 18 if map_mode > 0 else 15
	lab.call(W.town["short"], W.town["x"], float(W.town["z"]) - 120, fs_big + 4)
	if map_mode != 1:
		for s in W.settle: lab.call(s["name"], s["x"], float(s["z"]) - 22 / maxf(ppm, 0.05) * 0.4, fs_big)
		if not W.market.is_empty() and ppm >= 0.15: lab.call(W.market["name"], W.market["x"], W.market["z"], 14)
	else:
		for s in W.settle: lab.call(s["name"], s["x"], float(s["z"]) - 6 / maxf(ppm, 0.01), 13)

func _draw_map_arrow() -> void:
	var pts := PackedVector2Array([Vector2(0, -14), Vector2(10, 10), Vector2(0, 5), Vector2(-10, 10)])
	map_arrow.draw_colored_polygon(pts, Color.WHITE)
	pts.append(pts[0])
	map_arrow.draw_polyline(pts, Color("7a2a0a"), 2.5)

func _draw_map_frame() -> void:
	if player == null: return
	var sz := minimap.size
	var ppm: float = _map_view(sz)[1]
	var minimap := map_frame
	if map_mode > 0:
		# مقياس رسم + حقوق بيانات الخريطة
		var km := 1000.0 if map_mode == 2 else 5000.0
		var y := sz.y - 14
		minimap.draw_line(Vector2(14, y), Vector2(14 + km * ppm, y), Color.WHITE, 3)
		minimap.draw_string(font, Vector2(14, y - 6), "%d كم" % int(km / 1000), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	# حقوق بيانات الخريطة — ظاهرة في كل أحجام الخريطة
	var cr := "© OpenStreetMap"
	var cfs := 12 if map_mode > 0 else 10
	var cw := font.get_string_size(cr, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	var cp := Vector2(sz.x - cw - (10 if map_mode > 0 else 6), sz.y - (8 if map_mode > 0 else 5))
	minimap.draw_string_outline(font, cp, cr, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, 3, Color(0.15, 0.07, 0.02, 0.8))
	minimap.draw_string(font, cp, cr, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color(1, 1, 1, 0.85))
	minimap.draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 0.94, 0.82, 0.8), false, 3)

## مستطيل حول الخط (محفوظ عشان ما نحسبه كل فريم)
func _bbox(item: Dictionary) -> Rect2:
	if not item.has("bbox"):
		var pts: PackedVector2Array = item["pts"]
		var r := Rect2(pts[0], Vector2.ZERO)
		for p in pts: r = r.expand(p)
		item["bbox"] = r
	return item["bbox"]

# ------------------------------------------------------------------ كل فريم
var _info_t := 0.0
func _process(dt: float) -> void:
	if not started or player == null: return
	_apply_look(dt)
	var vs := root.get_viewport_rect().size
	if vs != _last_vs:          # لفّيت التلفون: نعيد ترتيب الخريطة والجويستيك
		_last_vs = vs
		_read_safe_area(); _layout()
		map_mode = (map_mode + 2) % 3; toggle_map()
		# شاشة ضيقة: اسم المكان ينزل تحت الخريطة عشان ما يغطيها
		var py := SAFE_Y + 62.0 if vs.x >= 2.0 * (SAFE_X + MAP_S) + 520.0 else SAFE_Y + MAP_S + 34.0
		place_lbl.offset_top = py; place_lbl.offset_bottom = py + 48
		joy_draw.queue_redraw()
	_safe_t -= dt
	if _safe_t <= 0:            # النوتش بيتغير لو لفّيت التلفون للجهة التانية (نفس المقاس)
		_safe_t = 2.0
		var ox := SAFE_X; var oy := SAFE_Y
		_read_safe_area()
		if ox != SAFE_X or oy != SAFE_Y: _layout(); joy_draw.queue_redraw()
	_update_map()
	_info_t -= dt
	if _info_t <= 0:            # 4 مرات في الثانية كفاية (تغيير النص في كل فريم غالي)
		_info_t = 0.25
		fps_lbl.text = "%d fps  ·  %d, %d" % [Engine.get_frames_per_second(), player.pos.x, player.pos.z]
		info_lbl.text = "إبلك: %d" % player.herd.player_camels()
	_place_t -= dt
	if _place_t <= 0:
		_place_t = 0.5
		var n: String = WorldData.place_name(player.pos.x, player.pos.z)
		if n != _place:
			_place = n; place_lbl.text = n; _place_hide = 3.5
	_place_hide -= dt
	place_lbl.modulate.a = lerpf(place_lbl.modulate.a, 1.0 if _place_hide > 0 else 0.0, minf(1, dt * 4))
