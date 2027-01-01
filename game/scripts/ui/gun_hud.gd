class_name GunHud
extends Control
## حاجات السلاح على الشاشة: علامة التصويب، وعلامة الإصابة، وشريط الرصاص (لمسة عليهو = تعمير)، والحمرة لما تتضرب ومن وين جات.
## بترسم لما حاجة تتغيّر بس. الأزرار نفسها في hud.gd والدم حوالين الصورة في hud_top.gd.

const STRIP := Vector2(178, 46)
var hud: Hud
var ammo := Control.new()
var _red := TextureRect.new()
var _arrow := Control.new()
var _gap := 10.0
var _mark := 0.0
var _died := false
var _hurt := 0.0
var _from := Vector3.INF
var _key := []

func _init(h: Hud) -> void:
	hud = h
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	var t := GradientTexture2D.new()
	t.width = 128; t.height = 128; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.05, 0.5)
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.55, 1.0]); g.colors = PackedColorArray([Color(0.6, 0.02, 0.0, 0.0), Color(0.6, 0.02, 0.0, 0.0), Color(0.62, 0.03, 0.0, 0.85)])
	t.gradient = g
	_red.texture = t; _red.stretch_mode = TextureRect.STRETCH_SCALE; _red.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_red.set_anchors_preset(Control.PRESET_FULL_RECT); _red.mouse_filter = Control.MOUSE_FILTER_IGNORE; _red.visible = false
	add_child(_red)
	for c: Control in [ammo, _arrow]: c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.visible = false; add_child(c)
	ammo.size = STRIP
	ammo.draw.connect(_draw_ammo)
	_arrow.draw.connect(func() -> void: _arrow.draw_colored_polygon(PackedVector2Array([Vector2(0, -196), Vector2(30, -160), Vector2(0, -172), Vector2(-30, -160)]), Color(0.9, 0.12, 0.05, 0.9)))

func fired() -> void: _gap = 22.0
func hit(died: bool) -> void:
	_mark = 0.22; _died = died
	hud.player.fight._play("gun_hit", -9.0 if not died else -6.0, 1.0 if not died else 0.8)
func hurt(from: Vector3) -> void: _hurt = 1.0; _from = from

func step(dt: float) -> void:
	var f: Gunfight = hud.player.fight if hud.player else null
	if f == null: return
	hud.arm_step()
	var on := hud.map_mode == 0 and hud.started
	visible = on
	_mark = maxf(0.0, _mark - dt)
	_gap = lerpf(_gap, 9.0 + f.pl.speed * 1.6, 1.0 - exp(-dt * 9.0))
	var k := [f.aiming and on, roundi(_gap), _mark > 0.0, f.on_target, _died]
	if k != _key: _key = k; queue_redraw()
	# الحمرة: من الضربة، وبتفضل خفيفة لو دمو قليل
	_hurt = maxf(0.0, _hurt - dt * 1.3)
	var low := 0.0 if f.arms.hp() > 30.0 else 0.35 + 0.15 * sin(Time.get_ticks_msec() * 0.005)
	var a := maxf(_hurt * 0.62, low)
	_red.visible = a > 0.01
	if _red.visible: _red.modulate.a = a
	_arrow.visible = _hurt > 0.15 and _from != Vector3.INF
	if _arrow.visible:
		var d := _from - f.pl.pos
		_arrow.position = size * 0.5; _arrow.rotation = atan2(d.x, d.z) * -1.0 + f.pl.yaw + PI; _arrow.modulate.a = _hurt
	ammo.visible = f.drawn and on
	if ammo.visible:
		ammo.position = Vector2((size.x - STRIP.x) * 0.5, size.y - hud.SAFE_Y - STRIP.y)
		var id := f.arms.cur()
		var q := [id, f.arms.mag(id), f.arms.ammo(id), f._load > 0.0]
		if q != _ammo_key: _ammo_key = q; ammo.queue_redraw()
var _ammo_key := []

func _draw() -> void:
	var c := size * 0.5
	if _key.is_empty() or not _key[0]: return
	var col := Color("ff5a3c") if _key[3] else Color(1, 1, 1, 0.92)
	for i in 4:
		var v := Vector2.from_angle(i * PI * 0.5)
		draw_line(c + v * (_gap - 1.0), c + v * (_gap + 12.0), Color(0, 0, 0, 0.55), 5.0)
		draw_line(c + v * _gap, c + v * (_gap + 11.0), col, 2.5)
	draw_circle(c, 3.0, Color(0, 0, 0, 0.5)); draw_circle(c, 1.9, col)
	if _key[2]:
		for i in 4:
			var v := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
			draw_line(c + v * 13.0, c + v * 27.0, Color("ff3b22") if _died else Color.WHITE, 3.5)

func _draw_ammo() -> void:
	var f: Gunfight = hud.player.fight
	var id := f.arms.cur()
	if id == "": return
	ammo.draw_style_box(UiKit.strip(), Rect2(Vector2.ZERO, STRIP))
	RoundBtn.icon(ammo, "ammo", Vector2(26, 23), 26.0, UiKit.GOLD)
	var low: bool = f.arms.mag(id) <= int(Arms.GUNS[id]["mag"]) / 5
	if f._load > 0.0: ammo.draw_string(UiKit.font(700), Vector2(46, 30), "بيعمّر...", HORIZONTAL_ALIGNMENT_CENTER, 124, 19, UiKit.SAND); return
	ammo.draw_string(UiKit.font(800), Vector2(44, 32), str(f.arms.mag(id)), HORIZONTAL_ALIGNMENT_RIGHT, 52, 25, UiKit.WARN if low else Color.WHITE)
	ammo.draw_string(UiKit.font(600), Vector2(102, 31), "/ %d" % f.arms.ammo(id), HORIZONTAL_ALIGNMENT_LEFT, 70, 19, UiKit.DUST)
