class_name Camel
extends Node3D
## الجمل (هجين بسنام واحد). الموديل من art/animals/camel (Poly by Google، CC-BY 3.0 — شوف docs/CREDITS.md)
## متركّب عليه هيكل عظمي + حوية في Blender (scripts/build_camel.py). الحركة إجرائية هنا بالسرعة الحقيقية (م/ث):
##   مشي هادئ ~1.25 · مشية سفر ~2.2 → خطوة جانبية رباعية (الرجل الورا وبعدها القدام في نفس الجنب)
##   خبب / هملجة ~4.2 → «رهوان»: رجلين نفس الجنب مع بعض (زي الجمل الحقيقي)
##   جري ~12 → عدو رباعي بسرعة مع ميلان الجسم
## لو ملف الـ glb مافي، بنرجع للجمل الإجرائي القديم (مكعبات MeshKit).

const MODEL_PATH := "res://assets/animals/camel/Camel_Dromedary.glb"
const BLANKETS := ["b2342a", "2f5f9a", "2f7a46", "c98a1e"]
const COATS := [Color(1, 1, 1), Color(0.82, 0.68, 0.55), Color(1.05, 0.98, 0.9), Color(0.7, 0.55, 0.42)]
var leg_len := 1.08                   # من الكتف/الورك للأرض (م)
var freq_k := 1.0                     # خطوات أسرع/أبطأ للنوع ده

static var _scene: PackedScene
static var _scene_tried := false
static var _bodies: Array = []
static var _neck: Mesh
static var _leg: Mesh
static var _coat_mats := {}
static var _blanket_mats := {}

# --- الموديل الحقيقي
var model: Node3D
var skel: Skeleton3D
var seat: Node3D                      # نقطة القعدة فوق الحوية (للراكب)
var seat_local := Vector3(0, 2.9, -0.1)   # مكانها جوه الجمل (من الموديل)
var _bi := {}                         # اسم العظمة → رقمها
var _rest := {}                       # رقم العظمة → دوران الراحة
var phase := 0.0                      # 0..1 دورة الخطوة
var _v := 0.0                         # السرعة الحالية بعد النعومة (م/ث)
var _g := 0.0                         # نفسها بمقياس الجمل الحقيقي (شكل المشية، شوف Pace)

# --- الإجرائي القديم (احتياط)
var body: MeshInstance3D
var neck: Node3D
var legs: Array = []

# حالة التجوال/الركوب (بيستعملها Herd و Player)
var home := Vector3.ZERO
var range_r := 10.0
var speed := 1.0
var wait := 0.0
var target = null
var bob := 0.0
var gait := 0.0
var ridden := false:
	set(v):
		ridden = v
		_on_ridden(v)
var lag := 0.0           # وقت متجمّع من آخر حركة للعضام (Herd)
var skip := 0
var rideable := true     # الحوار ما بيتركب
var owner_id := "camp"   # "player" = جمل الراعي، "market" = معروض في سوق المواشي
var uid := -1            # رقم ثابت للجمل (دفتر القطيع والحفظ)
# يوم الجمل (Herd بيحسبو من الساعة، وما بيتحفظ)
var lie := 0.0           # 0 واقف .. 1 راقد
var want_lie := false
var graze := 0.0         # 0 راسو فوق .. 1 راسو في القش
var want_graze := false
var day_phase := -1
var placed := false      # في مكانو الصاح للساعة دي
var path: Array[Vector2] = []
var tired := 0.0                         # جنب النار بالليل ولسه ما برك، من كم ثانية
var stuck := 0.0
var camp := -1
var num := 0             # رقمو في الفريق
var day_k := 0.0
var mother: Camel = null   # الحوار المولود في اللعبة: بيمشي ورا أمو لحدي ما يتفرد (HerdBook بيربطهم)

static func _load_scene() -> PackedScene:
	if not _scene_tried:
		_scene_tried = true
		if ResourceLoader.exists(MODEL_PATH): _scene = load(MODEL_PATH)
	return _scene

func _init(variant: int = 0) -> void:
	var sc := _load_scene()
	if sc: _build_model(sc, variant)
	else: _build_procedural(variant)

func has_model() -> bool: return skel != null

# ------------------------------------------------------------------ الموديل
func _build_model(sc: PackedScene, variant: int) -> void:
	model = sc.instantiate()
	add_child(model)
	_bind_skeleton()
	var v := variant % 4
	var body_mi: MeshInstance3D = model.find_child("Camel_Body", true, false)
	if body_mi and v != 0:
		if not _coat_mats.has(v):
			var m: Material = body_mi.mesh.surface_get_material(0).duplicate()
			if m is BaseMaterial3D: (m as BaseMaterial3D).albedo_color = COATS[v]
			_coat_mats[v] = m
		body_mi.set_surface_override_material(0, _coat_mats[v])
	var bl: MeshInstance3D = model.find_child("Camel_Blanket", true, false)
	if bl:
		var k := variant % BLANKETS.size()
		if not _blanket_mats.has(k):
			var m2: Material = bl.mesh.surface_get_material(0).duplicate()
			if m2 is BaseMaterial3D: (m2 as BaseMaterial3D).albedo_color = Color(BLANKETS[k])
			_blanket_mats[k] = m2
		bl.set_surface_override_material(0, _blanket_mats[k])

func _bind_skeleton() -> void:
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in skel.get_bone_count():
		_bi[skel.get_bone_name(i)] = i
		_rest[i] = skel.get_bone_rest(i).basis.get_rotation_quaternion()
	seat = model.find_child("Seat", true, false)
	if seat:
		# العظمة Body في وضع الراحة × مكان الـ Seat جواها = مكان القعدة جوه الجمل
		seat_local = model.transform * skel.transform * (skel.get_bone_global_rest(_bi["Body"]) * seat.transform).origin

# --- نقاط بتغيّرها الأنواع التانية (BishariCamel)
func _on_ridden(_on: bool) -> void: pass

## p: مكان الرجل في دورتها (أقل من duty = على الأرض)
func _pose_leg(k: String, front: bool, p: float, duty: float, amp: float, knee: float, _stance_d: float, _gallop: float) -> void:
	var a := _swing(p, duty, amp, knee)
	var up := a.x
	var lo := a.y
	_rot("Leg_Upper." + k, Vector3.RIGHT, -up)
	_rot("Leg_Lower." + k, Vector3.RIGHT, lo if front else -lo)

## (زاوية الرجل لقدام، طية الركبة)
func _swing(p: float, duty: float, amp: float, knee: float) -> Vector2:
	if p < duty: return Vector2(lerpf(amp, -amp, p / duty), 0.0)     # على الأرض: من قدام لورا
	var q := (p - duty) / (1.0 - duty)                               # في الهوا: ترجع لقدام والركبة منطوية
	return Vector2(lerpf(-amp, amp, _ss(0.0, 1.0, q)), sin(q * PI) * knee)

func _body_height(bob_y: float, _gallop: float) -> float: return bob_y

## الرقاد والرعي: BishariCamel بس. true = الجمل راقد أو بيقوم، فما في خطوة
func _rest_step(_dt: float) -> bool: return false

## مكان القعدة في العالم (فوق الحوية) — بيتحرك مع هزّة الجسم
## (بنحسبها من مكان الجمل الحالي + هزّته، مش من الـ BoneAttachment اللي بيتأخر فريم — في الجري ده 20 سم)
func seat_position() -> Vector3:
	var bob_y := model.position.y if model else 0.0
	return to_global(seat_local + Vector3(0, bob_y, 0))

## تدوير عظمة حول محورها X المحلي (الأرجل بتتمرجح قدام/ورا)
func _rot(bone: String, ax: Vector3, a: float) -> void:
	var i: int = _bi.get(bone, -1)
	if i < 0: return
	skel.set_bone_pose_rotation(i, _rest[i] * Quaternion(ax, a))

static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

## دورة كل رجل: [بداية الدورة، نسبة الأرض (duty)] حسب نوع المشية، بنخلط بينهم بالسرعة
const W_OFF := {"HL": 0.0, "FL": 0.14, "HR": 0.5, "FR": 0.64}     # مشي رباعي جانبي
const P_OFF := {"HL": 0.0, "FL": 0.02, "HR": 0.5, "FR": 0.52}     # رهوان: نفس الجنب مع بعض
const G_OFF := {"FL": 0.0, "FR": 0.12, "HR": 0.45, "HL": 0.57}    # عدو

## الخطوة: v = السرعة الحقيقية (م/ث). بتتنادى كل فريم من Herd أو Player.
func step(dt: float, v: float) -> void:
	_v = lerpf(_v, v, 1.0 - exp(-dt * 6.0))
	if _rest_step(dt): return
	var sp := _v
	# الراكب والمسوق أسرع من الجمل الحقيقي بـ Pace.K: شكل المشية من السرعة الأصلية (g)، والزيادة بتتقسم بين خطوة أسرع وخطوة أطول
	var pk := lerpf(1.0, Pace.K, _ss(1.5, 2.0 * Pace.K, sp))
	var g := sp / pk
	_g = g
	var pg := _ss(5.5, 8.5, g)                           # رهوان → عدو
	var freq := (0.55 + 0.12 * g) * freq_k * pow(pk, lerpf(0.95, 0.3, pg))      # خطوات/ث: 0.7 مشي، 1.05 خبب، 2 جري
	if sp > 0.05: phase = fposmod(phase + dt * freq, 1.0)
	gait = clampf(sp / 1.25, 0.0, 1.0)                   # 0 واقف → 1 ماشي (للإجرائي والراكب)
	if not skel:
		bob = phase * TAU * 2.0
		animate_gait(phase * TAU, gait * 0.6 + clampf((g - 2.0) / 8.0, 0, 0.5))
		return
	var wp := _ss(2.2, 3.6, g)                          # مشي → رهوان
	var duty := lerpf(lerpf(0.66, 0.5, wp), 0.36, pg)
	var stance_d := sp * duty / maxf(freq, 0.01)         # المسافة اللي الرجل بتمشيها على الأرض
	var amp := clampf(asin(clampf(stance_d / (2.0 * leg_len), 0.0, 0.95)), 0.0, 0.62) * gait
	var knee := lerpf(lerpf(0.55, 0.85, wp), 1.25, pg) * gait
	for k in ["FL", "FR", "HL", "HR"]:
		var off: float = lerpf(lerpf(W_OFF[k], P_OFF[k], wp), G_OFF[k], pg)
		var p := fposmod(phase - off, 1.0)
		_pose_leg(k, String(k).begins_with("F"), p, duty, amp, knee, stance_d, pg)
	# الجسم: هزّة لفوق (مرتين في الخطوة)، تمايل جانبي في الرهوان، ميلان قدام/ورا في العدو
	var ph2 := phase * TAU * 2.0
	var bob_y := _body_height((absf(sin(phase * TAU * 2.0)) - 0.5) * lerpf(0.035, 0.12, pg) * gait, pg)
	model.position.y = bob_y
	var roll := sin(phase * TAU) * 0.05 * wp * (1.0 - pg) * gait
	var pitch := sin(phase * TAU) * 0.07 * pg
	skel.set_bone_pose_rotation(_bi["Body"], _rest[_bi["Body"]] * Quaternion(Vector3.FORWARD, roll) * Quaternion(Vector3.RIGHT, pitch))
	# الرقبة بتتمرجح عكس الجسم، والراس بيفضل شبه ثابت
	_rot("Neck1", Vector3.RIGHT, sin(ph2) * 0.05 * gait + 0.12 * pg)
	_rot("Head", Vector3.RIGHT, -sin(ph2) * 0.04 * gait - 0.1 * pg)
	_rot("Tail", Vector3.RIGHT, sin(phase * TAU) * 0.15 * gait)
	bob = ph2

# ------------------------------------------------------------------ الإجرائي القديم (احتياط)
static func _meshes() -> void:
	if _bodies.is_empty():
		for b in BLANKETS: _bodies.append(Props.camel_body(Color(b)))
		_neck = Props.camel_neck()
		_leg = Props.camel_leg()

func _build_procedural(variant: int) -> void:
	_meshes()
	body = MeshInstance3D.new()
	body.mesh = _bodies[variant % _bodies.size()]
	body.material_override = MeshKit.material()
	add_child(body)
	neck = Node3D.new()
	neck.position = Vector3(0, 2.05, 0.75)
	var nm := MeshInstance3D.new(); nm.mesh = _neck; nm.material_override = MeshKit.material()
	neck.add_child(nm)
	add_child(neck)
	for p in [Vector2(0.28, 0.7), Vector2(-0.28, 0.7), Vector2(0.28, -0.7), Vector2(-0.28, -0.7)]:
		var leg := Node3D.new()
		leg.position = Vector3(p.x, 1.75, p.y)
		var lm := MeshInstance3D.new(); lm.mesh = _leg; lm.material_override = MeshKit.material()
		leg.add_child(lm)
		add_child(leg)
		legs.append(leg)

## مشية الجمل الإجرائي: الرجلين في نفس الجنب يتحركوا مع بعض
func animate_gait(ph: float, amount: float) -> void:
	if skel: return
	var a := sin(ph) * 0.5 * amount
	legs[0].rotation.x = a; legs[2].rotation.x = a
	legs[1].rotation.x = -a; legs[3].rotation.x = -a
	neck.rotation.x = sin(ph * 2) * 0.06 * amount
	body.rotation.z = sin(ph) * 0.03 * amount
