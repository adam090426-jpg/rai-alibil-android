class_name MotoPose
extends RefCounted
## يخت يدين الراعي في الدركسون ورجليهو في المساند (بعد حركة «راكب» العادية).
## القعدة ثابتة مع الموتر، فبتتحسب لما الدركسون يلف بس: كل حسبة بتخلي الكرت يجهّز مجسم الراعي من جديد (5 مللي على اللابتوب).
## عظمتين في كل طرف: فوق ← مفصل ← نهاية. بيشتغل في النسخة الكاملة والخفيفة لأن أسماء العظام واحدة.

var bike: Motorbike
var hands: Array[Node3D] = []     # الراكب ورا أو جنب السواق: نقاط تانية بدل الدركسون والمساند
var feet: Array[Node3D] = []
var eyes := false                # الكاميرا في عيونو: الكم راجع من الدركسون عشان يدو تبان
var lean := 0.16                # ميلان ضهرو لقدام (الكاميرا في عيونو: راجع على الكرسي)
var k := 0.0                    # 0..1 (بيدخل بالراحة مع الركوب)
const LIMBS := [
	["upperarm01.L", "lowerarm01.L", "wrist.L"], ["upperarm01.R", "lowerarm01.R", "wrist.R"],
	["upperleg01.L", "lowerleg01.L", "foot.L"], ["upperleg01.R", "lowerleg01.R", "foot.R"]]

func apply(sk: Skeleton3D) -> void:
	if k < 0.01: return
	_turn(sk, "spine04", Basis(Vector3.RIGHT, lean * k))
	_turn(sk, "neck02", Basis(Vector3.RIGHT, -0.10 * k))
	var inv := sk.global_transform.affine_inverse()
	var b := (inv.basis * bike.global_transform.basis).orthonormalized()      # محاور الموتر في فضاء الهيكل
	for i in 4:
		var left := i % 2 == 0
		var side := b.x * (1.0 if left else -1.0)
		var ends: Array[Node3D] = (bike.grips if hands.is_empty() else hands) if i < 2 else (bike.pegs if feet.is_empty() else feet)
		var t: Vector3 = inv * ends[i % 2].global_position
		var pole: Vector3
		if i < 2:
			t += -b.z * (0.13 if eyes else 0.075) + b.y * (0.01 if eyes else 0.035)
			pole = side * 0.55 - b.y * 0.8 - b.z * 0.35
		else:
			t += -b.z * 0.07 + b.y * 0.095
			pole = side * 0.30 + b.z * 1.0 + b.y * 0.5
		_reach(sk, LIMBS[i], t, pole)
		var e := sk.find_bone(LIMBS[i][2])
		var g := sk.get_bone_global_pose(e)
		var want: Basis
		if i < 2:                 # الكف لتحت والأصابع لقدام
			var y := (b.z + b.y * (0.25 if eyes else -0.35)).normalized()
			var z := -side
			want = Basis(y.cross(z).normalized(), y, z)
		else: want = b * sk.get_bone_global_rest(e).basis.orthonormalized()
		_set_basis(sk, e, g.basis.orthonormalized().slerp(want.orthonormalized(), k))

func _set_basis(sk: Skeleton3D, i: int, b: Basis) -> void:
	var p := sk.get_bone_parent(i)
	var pb := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(i, (pb.inverse() * b).get_rotation_quaternion())

func _turn(sk: Skeleton3D, bone: String, r: Basis) -> void:
	var i := sk.find_bone(bone)
	if i >= 0: _set_basis(sk, i, r * sk.get_bone_global_pose(i).basis.orthonormalized())

func _reach(sk: Skeleton3D, names: Array, target: Vector3, pole: Vector3) -> void:
	var u := sk.find_bone(names[0])
	var l := sk.find_bone(names[1])
	var e := sk.find_bone(names[2])
	var a := sk.get_bone_global_pose(u).origin
	var m := sk.get_bone_global_pose(l).origin
	var c := sk.get_bone_global_pose(e).origin
	var t := c.lerp(target, k)
	var la := a.distance_to(m)
	var lb := m.distance_to(c)
	var d := clampf(a.distance_to(t), 0.05, (la + lb) * 0.998)
	var dir := (t - a).normalized()
	var x := (la * la - lb * lb + d * d) / (2.0 * d)
	var h := sqrt(maxf(0.0, la * la - x * x))
	var now := (m - a) - dir * (m - a).dot(dir)
	var out := (pole - dir * pole.dot(dir)).normalized()
	out = now.normalized().lerp(out, k).normalized() if now.length() > 0.01 else out
	var m2 := a + dir * x + out * h
	_set_basis(sk, u, _between(m - a, m2 - a) * sk.get_bone_global_pose(u).basis.orthonormalized())
	var c1 := sk.get_bone_global_pose(e).origin
	_set_basis(sk, l, _between(c1 - m2, a + dir * d - m2) * sk.get_bone_global_pose(l).basis.orthonormalized())

static func _between(p: Vector3, q: Vector3) -> Basis:
	return Basis(Quaternion(p.normalized(), q.normalized()))
