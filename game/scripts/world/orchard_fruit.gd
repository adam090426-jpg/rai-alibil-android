class_name OrchardFruit
extends RefCounted
## موسم الجناين: زهر ← ثمرة خضرا ← نضج ← ثمر واقع. الثمار مجسم براهو فوق الشجرة (shaders/fruit.gdshader)، والشكل كلو من الشهر:
## ما في شي بيتحفظ. كل شجرة توقيتها وصنفها من مكانها (of)، فالحصاد بعدين بيقدر يسأل عن حالتها بـ state().
## المانجو: موسم أساسي كل الشجر شايل فيهو (زهر نوفمبر–يناير، نضج أبريل–مايو)، وموسم خريف خفيف شديد في شهر 9: حوالي 20% من إنتاج الصيف (30% من الشجر، وكل واحدة شايلة تلتينها).
## الذروة، وشهر الخريف، والـ 20%: كلام صاحب اللعبة. ⚠ الجوافة والليمون، وقسمة الـ 20% على الشجر: تقدير مني، ما مؤكدة (docs/MANGO_RESEARCH.md).

const MAIN := Vector2(10.7, 6.4)         # بداية الزهر (شهر، 0 = أول يناير)، وطول الموسم بالشهور
const LIGHT := Vector2(4.95, 4.6)         # النضج في شهر 9
const LIGHT_PART := 0.30                 # نسبة الشجر البيشيل في الخريف
const GUAVA := Vector2(7.0, 7.0)
const SPREAD := 0.07                     # فرق شجرة من شجرة (زي spread في الشادر)
const FAR := [55.0, 75.0, 110.0, 130.0]         # البعيد (بطاقات)
const GROUND := [20.0, 30.0, 45.0, 55.0]       # الواقع في الأرض
const CH := {"hi": 37.5, "lo": 100.0, "fallen": 50.0, "guava": 50.0, "lemon": 50.0}      # مقاس القطعة: بيقسم البلاطة (300)، صغير للقريب عشان ما نحسب شجر بعيد
const NEAR_K := 0.55                     # الثمار المفصّلة لحدي وين (نسبة من Quality.tree_lod)
const GROUP := "orchard_fruit"

var B   # WorldBuilder
var mats := {}
var _phase := []         # حالة العرض الحالية: القطع بتتراجع لما تتغيّر بس
var _month := -1.0

func _init(builder) -> void:
	B = builder
	mats["hi"] = Looks.fruit("hi", 1)
	mats["lo"] = Looks.fruit("lo", -1)
	mats["fallen"] = Looks.fruit("fallen", 0)
	mats["guava"] = Looks.fruit("guava", 1)
	mats["lemon"] = Looks.fruit("lemon", 1)
	for k: String in mats:
		var m: ShaderMaterial = mats[k]
		m.set_shader_parameter("spread", SPREAD)
		if k == "guava": _paint(m, "7f9a4a", "d8cf6a", "e0c070")
		if k == "lemon": _paint(m, "5f8a34", "d9cf3c", "c9c440"); m.set_shader_parameter("spread", 0.13)
	refresh(true)

func _paint(m: ShaderMaterial, raw: String, a: String, b: String) -> void:
	m.set_shader_parameter("raw_col", Color(raw)); m.set_shader_parameter("ripe_a", Color(a)); m.set_shader_parameter("ripe_b", Color(b)); m.set_shader_parameter("wind_amp", 0.007)

# ------------------------------------------------------------------ التقويم
## عمر الموسم: 0 أول الزهر … 1 آخر ثمرة. قبل البداية بشوية سالب (عشان الشجرة البدرية)
static func age(month: float, c: Vector2) -> float:
	var x := fposmod(month - c.x, 12.0)
	return (x if x < 11.0 else x - 12.0) / c.y
static func cycle(month: float) -> Vector2: return Vector2(age(month, MAIN), age(month, LIGHT))

## الشجرة دي: r توقيتها (0 بدري … 1 متأخر)، g كم بتشيل في الخريف (0 = ما بتشيل)، b لون الصنف
static func of(p: Vector2) -> Color:
	var i := floori(p.x * 4.0)
	var j := floori(p.y * 4.0)
	var l := WorldData._hash(i + 311, j - 97)
	return Color(WorldData._hash(i + 17, j + 5), 0.0 if l > LIGHT_PART else 0.52 + l, WorldData._hash(i - 71, j + 213))

## حالة مانجو في المكان ده: {"stage": "" / "flower" / "green" / "ripe" / "falling"، "age", "much": 0..1 كم شايلة}
static func state(p: Vector2, month: float) -> Dictionary:
	var t := of(p)
	var c := cycle(month)
	var off := (t.r - 0.5) * 2.0 * SPREAD
	var u := c.x + off
	var much := 1.0
	if u < 0.0 or u > 1.14: u = c.y + off; much = t.g
	if much <= 0.0 or u < 0.0 or u > 1.0: return {"stage": "", "age": u, "much": 0.0}
	return {"stage": "flower" if u < 0.24 else ("green" if u < 0.70 else ("ripe" if u < 0.84 else "falling")), "age": u, "much": much * (1.0 - clampf((u - 0.80) / 0.20, 0.0, 1.0))}

# ------------------------------------------------------------------ البناء (مع بلاطة الجنينة)
## قطعة واحدة: أرقام MultiMesh جاهزة (20 رقم للنسخة: مكان، لون، بيانات). الشايلة في الخريف براها عشان تجي أول
class Cell:
	var light := PackedFloat32Array()
	var rest := PackedFloat32Array()

## out: قطع البلاطة دي [نوع المجسم، القطعة] → Cell (بتاعة المنادي، عشان بلاطتين ما يتلخبطو)
func add(out: Dictionary, key: String, p: Vector2, y: float, ry: float, s: float, sy: float) -> void:
	var t := of(p)
	var b := Basis(Vector3.UP, ry) * Basis.from_scale(Vector3(s, sy, s))
	var at := Vector3(p.x, y, p.y)
	if key == "guava" or key == "lemon": _put(out, key + "_fruit", b, at, t); return
	_put(out, key + "_fruit_hi", b, at, t)
	_put(out, key + "_fruit_lo", b, at, t)
	for n in 3:
		var a := (n + t.b) * TAU / 3.0
		var q := p + Vector2(cos(a), sin(a)) * s * (1.6 + 2.2 * fmod(t.r * 7.0 + n * 0.37, 1.0))
		# جوه بلاطة الشجرة: ارتفاع أرض الجارة بيتحسب كلو في فريم واحد (رجّة 100–200 مللي)
		var o: Vector2 = B.W.tile_origin(B.W.tile_key(p.x, p.y))
		q = q.clamp(o + Vector2.ONE * 0.1, o + Vector2.ONE * (WorldData.TILE - 0.1))
		_put(out, "mango_fallen", Basis(Vector3.UP, a * 5.0), Vector3(q.x, B.gh(q.x, q.y), q.y), t)

func _put(out: Dictionary, mesh: String, b: Basis, at: Vector3, t: Color) -> void:
	var ch: float = CH[_mat_of(mesh)]
	var k := [mesh, floori(at.x / ch), floori(at.z / ch)]
	var c: Cell = out.get(k)
	if c == null: c = Cell.new(); out[k] = c
	var x: float = at.x - (k[1] + 0.5) * ch
	var z: float = at.z - (k[2] + 0.5) * ch
	var row := PackedFloat32Array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, z, 1, 1, 1, 1, t.r, t.g, t.b, 1])      # من غير الأبيض لون الرؤوس بيطلع أسود
	if t.g > 0.0: c.light.append_array(row)
	else: c.rest.append_array(row)

static func _mat_of(mesh: String) -> String:
	return "fallen" if mesh == "mango_fallen" else ("hi" if mesh.ends_with("_hi") else ("lo" if mesh.ends_with("_lo") else mesh.get_slice("_", 0)))

var _queue: Array = []      # [بلاطة، مفتاح، Cell] منتظرة تتركب

## القطع بتتركب بعد البلاطة تظهر، شوية في كل فريم (كلها مرة واحدة كانت بتوقف الصورة 50–60 مللي)
func hang(tile: Node3D, out: Dictionary, now: bool) -> void:
	for k: Array in out:
		if now: emit(tile, k, out[k])
		else: _queue.append([tile, k, out[k]])

func pump() -> void:
	var t0 := Time.get_ticks_usec()
	while not _queue.is_empty() and Time.get_ticks_usec() - t0 < 1000:
		var e: Array = _queue[0]
		if is_instance_valid(e[0]) and not e[0].is_inside_tree(): return      # بلاطتو لسه بتتبني
		_queue.pop_front()
		if is_instance_valid(e[0]) and not e[0].is_queued_for_deletion(): emit(e[0], e[1], e[2])

func emit(parent: Node3D, k: Array, cell: Cell) -> void:
	var kind := _mat_of(k[0])
	var ch: float = CH[kind]
	var light := cell.light.size() / 20
	cell.light.append_array(cell.rest)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = Looks.plant(k[0])
	mm.instance_count = cell.light.size() / 20
	mm.buffer = cell.light
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = Vector3((k[1] + 0.5) * ch, 0, (k[2] + 0.5) * ch)
	mi.material_override = mats[kind]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = (FAR[Quality.tier] if kind == "lo" else (GROUND[Quality.tier] if kind == "fallen" else Quality.tree_lod() * NEAR_K)) + ch * 0.71
	mi.set_meta("kind", kind)
	mi.set_meta("mesh", k[0])
	mi.set_meta("light", light)
	mi.add_to_group(GROUP)
	_show(mi)
	parent.add_child(mi)

## كم نسخة نرسم هسه: كلهم، ولا الخفيفة بس، ولا ولا واحدة
func _show(mi: MultiMeshInstance3D) -> void:
	var kind: String = mi.get_meta("kind")
	var c := cycle(_month)
	var n := -1
	if kind == "guava": n = -1 if c_in(age(_month, GUAVA), 0.0, 1.0) else 0
	elif kind != "lemon":
		var from := 0.70 if kind == "fallen" else 0.0
		var last := 1.14 if kind == "fallen" else 1.0
		var u := c.x
		if not c_in(u, from, last): u = c.y; n = int(mi.get_meta("light")) if c_in(u, from, last) else 0
		if n != 0 and kind != "fallen":
			var want := "both" if c_in(u, 0.20, 0.37) else ("bloom" if u < 0.20 else "fruit")
			if mi.get_meta("want", "") != want: mi.set_meta("want", want); mi.multimesh.mesh = Looks.plant(str(mi.get_meta("mesh")).replace("fruit", want))
	mi.visible = n != 0
	if n != 0: mi.multimesh.visible_instance_count = n      # ما نكتب 0 أبداً: القطعة ما كانت بترجع تظهر في موسمها
static func c_in(u: float, a: float, b: float) -> bool: return u > a - SPREAD - 0.01 and u < b + SPREAD + 0.01

## بيتندا كل شوية من weather.gd (الشهر بيمشي ببطء، فالشغل نادر)
func refresh(force := false) -> void:
	var m := WorldClock.month
	if not force and absf(m - _month) < 0.004: return
	_month = m
	var c := cycle(m)
	for k: String in ["hi", "lo", "fallen"]: mats[k].set_shader_parameter("cyc", c)
	mats["guava"].set_shader_parameter("cyc", Vector2(age(m, GUAVA), -1.0))
	mats["lemon"].set_shader_parameter("cyc", Vector2(0.70, -1.0))        # الليمون شايل طول السنة
	var now := [c_in(age(m, GUAVA), 0.0, 1.0)]
	for u: float in [c.x, c.y]: now.append_array([c_in(u, 0.0, 1.0), c_in(u, 0.70, 1.14), c_in(u, 0.20, 0.37), u < 0.20])
	if not force and now == _phase: return
	_phase = now
	if B.is_inside_tree(): for mi: MultiMeshInstance3D in B.get_tree().get_nodes_in_group(GROUP): _show(mi)
