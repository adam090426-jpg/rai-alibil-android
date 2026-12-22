class_name ShepherdModel
extends Node3D
## الراعي الكردفاني الحقيقي (موديل Blender من art/characters/kordofan_shepherd → export/Kordofan_Shepherd.glb).
## نفس واجهة Human القديم: position / rotation.y / animate(dt, speed, air, ride, gait, ride_phase)،
## عشان player.gd ما يتغير. الحركات جاية من الـ glb: Pose_Stand (وقفة)، Anim_Walk_Staff (مشي بالعصا)،
## Pose_Ride (راكب فوق الحوية، الرجلين على جنبي السنام)، Pose_Lead (نص خطوة — في النطّة).
## لو الموديل اتعدل في Blender: انسخ الـ glb الجديد في نفس المكان بس.

## نسختين: الكاملة للكمبيوتر، والخفيفة للتلفون (scripts/11_lite_mesh.py ثم 12_lite_glb.js بيعملوها من الكاملة).
const FULL := "res://assets/characters/kordofan_shepherd/Kordofan_Shepherd.glb"
const LITE := "res://assets/characters/kordofan_shepherd_lite/Kordofan_Shepherd_Lite.glb"
const WALK := "Anim_Walk_Staff"
const IDLE := "Pose_Stand"
const RIDE := "Pose_Ride"
const AIR := "Pose_Lead"
const WALK_CYCLE := 32.0 / 24.0      # ثانية — الدورة في Blender 32 فريم
const ANIM_SPEED := 2.2              # سرعة اللعب (م/ث) اللي الدورة فيها بسرعتها العادية
const SEAT_DROP := 0.09              # من مفصل الورك (عظمة root) لنقطة القعدة تحت (عظام الجلوس)

var model: Node3D
var ap: AnimationPlayer
var cur := ""
var skel: Skeleton3D
var _root_bone := -1
var _ride_anim := RIDE


func _init() -> void:
	model = (load(LITE if Quality.hero_lite() else FULL) as PackedScene).instantiate()
	add_child(model)
	ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	_root_bone = skel.find_bone("root")
	if not ap.has_animation(RIDE): _ride_anim = "Pose_Sit_Rest"   # glb قديم بدون Pose_Ride
	var walk := ap.get_animation(WALK)
	walk.loop_mode = Animation.LOOP_LINEAR
	walk.length = WALK_CYCLE                     # الفريم الأخير نسخة من الأول — بنشيله عشان اللفة تبقى ناعمة
	var bag := model.find_child("Shepherd_WaterBag", true, false)
	if bag: bag.visible = false                  # السعن بيتعلّق في الجمل بعدين
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_play(IDLE, 0.0)


func _play(anim: String, blend := 0.25) -> void:
	if anim == cur: return
	cur = anim
	ap.play(anim, blend)


func animate(dt: float, speed: float, air := false, ride := false, _gait := 0.0, _ride_phase := 0.0) -> void:
	if ride:
		_play(_ride_anim, 0.35)
	elif air:
		_play(AIR, 0.15)
	elif speed > 0.4:
		_play(WALK, 0.2)
	else:
		_play(IDLE, 0.3)
	ap.speed_scale = clampf(speed / ANIM_SPEED, 0.6, 2.6) if cur == WALK else 1.0


## من أصل الموديل (بين الرجلين) لنقطة القعدة، بإحداثيات الراعي — عشان Player يحط النقطة دي فوق الحوية
func ride_hip_offset() -> Vector3:
	if _root_bone < 0: return Vector3(0, 0.93, 0)
	var p := skel.global_transform * skel.get_bone_global_pose(_root_bone).origin
	return global_transform.affine_inverse() * p - Vector3(0, SEAT_DROP, 0)
