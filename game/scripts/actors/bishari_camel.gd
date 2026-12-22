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
	_shape(hump_k)

func _dress() -> void:
	if not _mats.has(hide_name): _mats[hide_name] = _make_materials()
	var near := Quality.fur_range()
	var ends := [near, near * 2.5, 0.0]
	for i in 3:
		var m: MeshInstance3D = model.find_child("Bishari_Camel_LOD%d" % i, true, false)
		m.material_override = _mats[hide_name][0]
		m.visibility_range_begin = 0.0 if i == 0 else ends[i - 1]
		m.visibility_range_end = ends[i] if i < 2 else Quality.fog_end()
	var fur: MeshInstance3D = model.find_child("Bishari_Camel_Fur", true, false)
	fur.material_override = _mats[hide_name][1]
	fur.visibility_range_end = near
	fur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_saddle = model.find_child("Bishari_Saddle", true, false)
	_saddle.visible = false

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

func _shape(hump_k: float) -> void:
	var b: Dictionary = BUILDS[build_name]
	var h: Vector3 = b["hump"] * Vector3(1, hump_k, 1)
	size_k *= float(b["size"])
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
