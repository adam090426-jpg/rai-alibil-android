class_name BishariCamel
extends Camel
## الجمل البشاري: موديل خاص باللعبة (art/animals/bishari_camel). نفس حركة Camel، وزيادة عليها:
##   8 ألوان × أشكال (سنام/بطن/حجم) حسب رقم الجمل — نفس الرقم = نفس الشكل
##   السرج والرسن بيظهرو وقت الركوب بس · شعر بارز و 3 مستويات تفاصيل حسب البعد

const DIR := "res://assets/animals/Bishari_Camel/"
const FUR_SHADER := "res://shaders/bishari_fur.gdshader"
## الألوان الفاتحة بتحرق في شمس اللعبة، فبنغمّقها شوية
const TINTS := {"White": Color(0.80, 0.78, 0.75), "Yellow": Color(0.85, 0.84, 0.81), "Sandy": Color(0.90, 0.89, 0.87), "Pied": Color(0.86, 0.85, 0.83)}
const HIDES := ["White", "Yellow", "Sandy", "Red", "Brown", "Grey", "Black", "Pied"]
## size: الحجم كلو · hump: (عرض، ارتفاع، طول) · belly: (عرض، عمق) · head: الراس
const BUILDS := {
	"Normal": {"size": 1.0, "hump": Vector3(1, 1, 1), "belly": Vector2(1, 1), "head": 1.0},
	"BigHump": {"size": 1.0, "hump": Vector3(1.18, 1.42, 1.08), "belly": Vector2(1.03, 1.03), "head": 1.0},
	"LowHump": {"size": 0.98, "hump": Vector3(0.92, 0.45, 1.0), "belly": Vector2(0.98, 0.98), "head": 1.0},
	"Fat": {"size": 1.0, "hump": Vector3(1.25, 1.18, 1.12), "belly": Vector2(1.30, 1.18), "head": 1.0},
	"Lean": {"size": 0.98, "hump": Vector3(0.75, 0.62, 0.92), "belly": Vector2(0.80, 0.80), "head": 1.0},
	"Bull": {"size": 1.10, "hump": Vector3(1.12, 1.18, 1.05), "belly": Vector2(1.05, 1.0), "head": 1.05},
	"Cow": {"size": 0.93, "hump": Vector3(0.95, 0.9, 1.0), "belly": Vector2(1.04, 1.05), "head": 0.97},
	"Calf": {"size": 0.60, "hump": Vector3(0.8, 0.42, 0.9), "belly": Vector2(0.9, 0.84), "head": 1.18},
}
const HUMP_BASE := 1.72               # من وين بيبدا السنام (م)
const SEAT_Y := 2.13                  # نقطة القعدة في السنام العادي (م)
## عظام الرجل في الوقفة (قدام، فوق) بالمتر: من الورك للركبة، ومن الركبة للرسغ — من LEGS في 04_rig_export.py
const THIGH := {"F": Vector2(0.037, -0.865), "H": Vector2(-0.202, -0.775)}
const SHANK := {"F": Vector2(-0.017, -0.400), "H": Vector2(0.050, -0.510)}

static var _bishari: PackedScene
static var _mats := {}

var hide_name := "White"
var build_name := "Normal"
var size_k := 1.0
var _saddle: MeshInstance3D
var grown := 0.0                      # الحوار: 0 مولود، 1 كبر
var _seat0 := Vector3.ZERO
var _size0 := 1.0
var _hump_k := 1.0

static func available() -> bool: return ResourceLoader.exists(DIR + "Bishari_Camel.glb")

## number: رقم ثابت للجمل (اللون والشكل بيطلعو منو). hide/build: لو عايز تحددهم.
func _init(number: int = 0, hide := "", build := "") -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(number)
	size_k = r.randf_range(0.96, 1.04)
	var hump_k := r.randf_range(0.9, 1.1)
	var adults := BUILDS.keys().filter(func(k: String) -> bool: return k != "Calf")
	hide_name = HIDES[r.randi() % HIDES.size()]
	build_name = adults[r.randi() % adults.size()]
	if hide != "": hide_name = hide
	if build != "": build_name = build
	rideable = build_name != "Calf"
	if _bishari == null: _bishari = load(DIR + "Bishari_Camel.glb")
	model = _bishari.instantiate()
	add_child(model)
	_bind_skeleton()
	_dress()
	_seat0 = seat_local; _size0 = size_k; _hump_k = hump_k
	_shape()

func _dress() -> void:
	if not _mats.has(hide_name): _mats[hide_name] = _make_materials()
	for i in 3:
		var m: MeshInstance3D = model.find_child("Bishari_Camel_LOD%d" % i, true, false)
		m.material_override = _mats[hide_name][0]
	var fur: MeshInstance3D = model.find_child("Bishari_Camel_Fur", true, false)
	fur.material_override = _mats[hide_name][1]
	fur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_saddle = model.find_child("Bishari_Saddle", true, false)
	_saddle.visible = false
	apply_quality()

## أبعاد مستويات التفاصيل (بتتنادى تاني لو مستوى الجودة اتغيّر)
func apply_quality() -> void:
	var near := Quality.fur_range()
	var ends := [near, near * 2.5, Quality.fog_end()]
	for i in 3:
		var m: MeshInstance3D = model.find_child("Bishari_Camel_LOD%d" % i, true, false)
		m.visibility_range_begin = 0.0 if i == 0 else ends[i - 1]
		m.visibility_range_end = ends[i]
	(model.find_child("Bishari_Camel_Fur", true, false) as MeshInstance3D).visibility_range_end = near

func _make_materials() -> Array:
	var body_mi: MeshInstance3D = model.find_child("Bishari_Camel_LOD0", true, false)
	var hide_mat: StandardMaterial3D = body_mi.mesh.surface_get_material(0).duplicate()
	if hide_name != "White": hide_mat.albedo_texture = load(DIR + "textures/T_Bishari_BaseColor_%s.png" % hide_name)
	hide_mat.metallic_specular = 0.3
	hide_mat.albedo_color = TINTS.get(hide_name, Color.WHITE)
	var fur_mi: MeshInstance3D = model.find_child("Bishari_Camel_Fur", true, false)
	var fur := ShaderMaterial.new()
	fur.shader = load(FUR_SHADER)
	fur.set_shader_parameter("lock", (fur_mi.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
	fur.set_shader_parameter("coat", hide_mat.albedo_texture)
	fur.set_shader_parameter("tint", hide_mat.albedo_color)
	return [hide_mat, fur]

## الحوار بيكبر بالتدريج، ولما يكمّل بيبقى شكل كبير وبيتركب (core/herd_book.gd بينادي)
func set_build(build: String, k := 0.0) -> void:
	if build == build_name and is_equal_approx(k, grown): return
	build_name = build; grown = k
	rideable = build != "Calf"
	_shape()
	scale = Vector3.ONE * size_k

func _shape() -> void:
	var b: Dictionary = BUILDS[build_name]
	if build_name == "Calf" and grown > 0.0:
		var n: Dictionary = BUILDS["Normal"]
		b = {"size": lerpf(b["size"], 0.90, grown), "hump": (b["hump"] as Vector3).lerp(n["hump"], grown * 0.8), "belly": (b["belly"] as Vector2).lerp(n["belly"], grown), "head": lerpf(b["head"], 1.02, grown)}
	var h: Vector3 = b["hump"] * Vector3(1, _hump_k, 1)
	size_k = _size0 * float(b["size"])
	seat_local = _seat0
	leg_len = 1.28 * size_k
	freq_k = 1.45 / sqrt(size_k)          # الصغير خطوتو أسرع
	var belly: Vector2 = b["belly"]
	skel.set_bone_pose_scale(_bi["Hump"], h)
	skel.set_bone_pose_scale(_bi["Belly"], Vector3(belly.x, belly.y, 1))
	skel.set_bone_pose_scale(_bi["Head"], Vector3.ONE * float(b["head"]))
	seat_local += Vector3(0, 0.05, -0.14)              # في نص الفروة، ورا العمود القدامي
	seat_local.y += (SEAT_Y - HUMP_BASE) * (h.y - 1.0)

func _on_ridden(on: bool) -> void:
	if _saddle: _saddle.visible = on
	dress_up(on)

# ------------------------------------------------------------------ زينة وجرس وأمانة: على الجمل الراكبو اللاعب بس (Gear بيحدد)
static var wear := {"tassels": false, "bell": false, "cargo": ""}
const HANG := {"tassels": ["Body", Vector3(0, 1.66, -0.22)], "bell": ["Neck1", Vector3(0, 1.22, 0.80)], "cargo": ["Body", Vector3(0, 1.80, -0.72)]}
var _worn := {}

func dress_up(on: bool) -> void:
	for k: String in HANG:
		var kind: String = str(wear["cargo"]) if k == "cargo" else (k if wear[k] else "")
		if not on: kind = ""
		var had: Array = _worn.get(k, ["", null])
		if had[0] == kind: continue
		if had[1]: (had[1] as Node).get_parent().queue_free()
		if kind == "": _worn.erase(k); continue
		var at: Vector3 = HANG[k][1]
		if k == "tassels": at.y += 0.25 * (float(BUILDS[build_name]["hump"].y) - 1.0)
		var n := Loads.hang(skel, HANG[k][0], Loads.node(kind), Transform3D(Basis(), at))
		if k == "bell": n.add_child(CamelBell.new(self))
		_worn[k] = [kind, n]

## المشي والرهوان: بنحسب زوايا الورك والركبة من مكان الخف (IK)، فالخف بيثبت في الأرض وما بينزلق.
## في العدو بنرجع بالراحة لحركة Camel العادية.
func _pose_leg(k: String, front: bool, p: float, duty: float, amp: float, knee: float, stance_d: float, gallop: float) -> void:
	var a: Vector2 = THIGH["F" if front else "H"]
	var b: Vector2 = SHANK["F" if front else "H"]
	var half := minf(stance_d / size_k * 0.5, 0.80)
	var x := 0.0
	var y := _drop()
	if p < duty:
		x = lerpf(half, -half, p / duty)
	else:
		var q := (p - duty) / (1.0 - duty)
		x = lerpf(-half, half, _ss(0.0, 1.0, q))
		y += sin(q * PI) * lerpf(0.16, 0.30, clampf((_v - 1.2) / 3.0, 0.0, 1.0)) * gait
	if not front: x += 0.08 * gait                     # الرجل الورا بتشتغل قدام شوية تحت الجسم
	var t := a + b + Vector2(x, y)
	var la := a.length()
	var lb := b.length()
	var far := (la + lb) * 0.999
	t.x = clampf(t.x, -far * 0.8, far * 0.8)
	if t.length() > far: t.y = -sqrt(far * far - t.x * t.x)   # آخر الخطوة: الكعب بيترفع
	var bend := acos(clampf((t.length_squared() - la * la - lb * lb) / (2.0 * la * lb), -1.0, 1.0)) * (-1.0 if front else 1.0)
	var hip := _tilt(t) - atan2(lb * sin(bend), la + lb * cos(bend)) - _tilt(a)
	var fold := bend - (_tilt(b) - _tilt(a))
	var g := _swing(p, duty, amp, knee)
	hip = lerpf(hip, g.x, gallop)
	fold = lerpf(fold, -g.y if front else g.y, gallop)
	_rot("Leg_Upper." + k, Vector3.RIGHT, -hip)
	_rot("Leg_Lower." + k, Vector3.RIGHT, -fold)
	var air := 0.0 if p < duty else sin((p - duty) / (1.0 - duty) * PI)
	_rot("Leg_Foot." + k, Vector3.RIGHT, (hip + fold) * (1.0 - 0.5 * air))

## الجسم بينزل شوية في المشي عشان الرجل تصل قدام وورا
func _drop() -> float: return (0.07 + 0.05 * _ss(2.2, 4.0, _v)) * gait

## زاوية الخط من تحت لقدام
static func _tilt(v: Vector2) -> float: return atan2(v.x, -v.y)

func _body_height(bob_y: float, gallop: float) -> float:
	return lerpf(-_drop(), bob_y, gallop)

# ------------------------------------------------------------------ الرقاد (زي الجمل الحقيقي: يبرك بالقدام أول، وبعدو الورا)
## عضام الرجل في الوقفة (قدام، فوق) من LEGS في 04_rig_export.py، وميلها وهو بارك (راديان، موجب = لقدام)
const SEG := ["Leg_Upper.", "Leg_Mid.", "Leg_Lower.", "Leg_Foot."]
const BONES := {"F": [Vector2(0.015, -0.27), Vector2(0.022, -0.595), Vector2(-0.017, -0.40), Vector2(0.16, -0.125)],
	"H": [Vector2(0.105, -0.34), Vector2(-0.307, -0.435), Vector2(0.05, -0.51), Vector2(0.167, -0.125)]}
const COUCH := {"F": [-0.95, 1.30, -1.62, -1.75], "H": [1.25, -1.05, 1.52, 1.62]}
const HIP := {"F": 1.42, "H": 1.44}
const LIE_TIME := 2.4
const RISE_RIDDEN := 0.8              # لو الراعي ركب: بيقوم بسرعة

func _rest_step(dt: float) -> bool:
	if ridden: want_lie = false; want_graze = false
	var g := 1.0 if want_graze and _v < 0.3 else 0.0
	if graze != g:
		graze = move_toward(graze, g, dt / 1.6)
		if graze <= 0.0: for n: String in ["Neck2", "Neck3", "Neck4", "Head", "Jaw"]: _rot(n, Vector3.RIGHT, 0.0)
	var was := lie
	var to := 1.0 if want_lie else 0.0
	if lie != to: lie = move_toward(lie, to, dt / (RISE_RIDDEN if ridden else LIE_TIME))
	if lie <= 0.0:
		if was > 0.0: _couch(0.0)
		return false
	if lie != was: _couch(lie); bob += dt; return true
	bob += dt
	chew()
	return true

## اجترار: الحنك بيلف والراس بيتحرّك شوية (3 عضام بس)
func chew() -> void:
	var on := 1.0 if fposmod(bob * 0.05 + day_k, 1.0) < 0.7 else 0.0
	_rot("Jaw", Vector3(1, 0.5, 0).normalized(), (0.05 + 0.05 * sin(bob * 6.0)) * on)
	_rot("Neck1", Vector3.RIGHT, 0.04 * sin(bob * 0.5 + day_k * 6.0))
	_rot("Head", Vector3.UP, 0.25 * sin(bob * 0.21 + day_k * 9.0))

## k = 1 راقد في الأرض. الجسم بينزل على قدر ما الرجلين انطوت، فما بيغطس وما بيطير
func _couch(k: float) -> void:
	var drop := {}
	for f: String in ["F", "H"]:
		var kk := _ss(0.0, 0.7, k) if f == "F" else _ss(0.22, 1.0, k)
		var y := 0.0
		var deep := 0.0
		var prev := 0.0
		for i in 4:
			var b: Vector2 = BONES[f][i]
			var turn: float = (float(COUCH[f][i]) - _tilt(b)) * kk
			y += b.length() * cos(_tilt(b) + turn)
			deep = maxf(deep, y)
			for sd: String in ["L", "R"]: _rot(SEG[i] + f + sd, Vector3.RIGHT, -(turn - prev))
			prev = turn
		drop[f] = float(HIP[f]) - 0.03 - deep + 0.03 * kk
	var df: float = drop["F"] if k > 0.0 else 0.0
	var dh: float = drop["H"] if k > 0.0 else 0.0
	model.position.y = -(df * 0.56 + dh * 0.42) / 0.98
	model.rotation.x = atan((df - dh) / 0.98)
	for n: String in ["Jaw", "Head"]: _rot(n, Vector3.RIGHT, 0.0)
	_rot("Neck1", Vector3.RIGHT, maxf(model.rotation.x, 0.0) * 1.2)            # بيرفع رقبتو والقدام نازل

## راسو في القش وهو واقف (بعد ما step تخلص من الرقبة)
func step(dt: float, v: float) -> void:
	super.step(dt, v)
	if graze <= 0.0 or lie > 0.0: return
	var e := _ss(0.0, 1.0, graze)
	bob += dt
	_rot("Neck1", Vector3.RIGHT, GRAZE_NECK[0] * e)
	_rot("Neck2", Vector3.RIGHT, GRAZE_NECK[1] * e)
	_rot("Neck3", Vector3.RIGHT, GRAZE_NECK[2] * e)
	_rot("Neck4", Vector3.RIGHT, GRAZE_NECK[3] * e)
	_rot("Head", Vector3.RIGHT, (GRAZE_NECK[4] + 0.06 * sin(bob * 2.3)) * e)
	_rot("Jaw", Vector3.RIGHT, (0.06 + 0.06 * sin(bob * 7.0)) * e)
const GRAZE_NECK := [-0.62, -0.90, -0.64, -0.28, 0.95]
