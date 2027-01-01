class_name GunPose
extends SkeletonModifier3D
## مسكة السلاح فوق حركات المشي العادية (زي MotoPose للدركسون): صدرو بيلف على الهدف، ويدو اليمين في المقبض، والشمال تحت الماسورة.
## والوقعة كمان: الركب بتنتني والصدر بيرتخي لما يتضرب. بيشتغل مع أي شخصية (أسماء العظام واحدة)، ومن غير سلاح ما بيعمل شي.

const ARM_L := ["upperarm01.L", "lowerarm01.L", "wrist.L"]
const ARM_R := ["upperarm01.R", "lowerarm01.R", "wrist.R"]
const PALM := 0.088                      # من المعصم لنص الكف
const BLADE := -0.62                     # السلاح الطويل: كتفو الشمال قدام

var gun: Node3D
var id := ""
var k := 0.0                             # في يدو: 0..1
var aim := 0.0                           # مصوّب: 0..1
var dir := Vector3.FORWARD               # اتجاه التصويب في العالم
var load_k := 0.0                        # بيعمّر: 0..1..0
var kick := 0.0
var down := 0.0                          # وقع: 0..1
var run := 0.0                           # بيجري والسلاح في يدو
var tip := Vector3.ZERO                  # راس الماسورة في العالم
var _p := MotoPose.new()
var _fingers := {}

## السلاح بيتعلّق في الهيكل، ومكانو بيتحسب هنا
func wear(n: String) -> void:
	if n == id: return
	if gun: gun.queue_free(); gun = null
	id = n
	if n == "": return
	gun = (load("res://assets/weapons/%s.glb" % n) as PackedScene).instantiate()
	gun.visible = false
	get_parent().add_child(gun)
	for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false): m.visibility_range_end = 90.0

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null: return
	_p.k = 1.0
	if down > 0.0: _drop(sk)
	if gun: gun.visible = k > 0.35
	if k <= 0.0 or id == "" or gun == null: return
	var g: Dictionary = Arms.GUNS[id]
	var two: bool = g["two"]
	var d := (sk.global_basis.orthonormalized().inverse() * dir).normalized()
	var a := smoothstep(0.0, 1.0, aim) * k
	# الصدر: لفّة وميلان موزّعين على تلاتة فقرات
	var yaw := clampf(atan2(d.x, d.z) + (BLADE if two else -0.12), -1.55, 1.35) * a
	var tilt := asin(clampf(d.y, -0.9, 0.9))
	for b: String in ["spine04", "spine03", "spine02"]:
		_p._turn(sk, b, Basis(Vector3.UP, yaw / 3.0))
	var flat := Vector3(d.x, 0, d.z).normalized()
	var side := Vector3.UP.cross(flat)                              # شمالو
	if a > 0.01: _p._turn(sk, "spine02", Basis(side, -tilt * 0.45 * a + 0.05 * a))
	var sr := sk.get_bone_global_pose(sk.find_bone("upperarm01.R")).origin
	var sl := sk.get_bone_global_pose(sk.find_bone("upperarm01.L")).origin
	var mid := (sr + sl) * 0.5
	var s := sk.get_bone_global_rest(sk.find_bone("upperarm01.R")).origin.y / 1.495      # الشخصية أقصر: المسافات بتصغر
	# ---- التصويب
	var ab := Basis.looking_at(-d, Vector3.UP)                      # +z = الماسورة
	var ap := (sr.lerp(mid, 0.30) + ab * Vector3(0, 0.020, 0.075 + float(g["stock"])) * s) if two else (mid + ab * Vector3(-0.045, 0.085, 0.435) * s)
	# ---- شايلو ساكت: الطويل مايل قدام صدرو، والمسدس جنب فخدو
	var cb: Basis
	var cp: Vector3
	if two:
		cb = Basis.looking_at(-Vector3(0.80, lerpf(-0.34, 0.50, run), 0.50).normalized(), Vector3(0.25, 1, 0.1))
		cp = sr + Vector3(0.055, lerpf(-0.30, -0.36, run), 0.225) * s
	else:
		cb = Basis.looking_at(-Vector3(0.10, -0.80, 0.60).normalized(), Vector3(0, 0.6, 0.8))
		cp = sr + Vector3(-0.055, -0.44, 0.17) * s
	var q := Quaternion(cb.orthonormalized()).slerp(Quaternion(ab.orthonormalized()), a)
	var gb := Basis(q)
	var gp := cp.lerp(ap, a)
	gb = gb * Basis(Vector3.RIGHT, -kick * 2.6 * a + load_k * (0.35 if two else -0.45)) * Basis(Vector3.BACK, load_k * 0.35)
	gp += gb * Vector3(0, 0, -kick * 1.3) + Vector3(0, -0.07 * load_k, 0) * s
	gun.transform = Transform3D(gb.scaled(Vector3.ONE * lerpf(0.94, 1.0, s)), gp)
	# ---- اليد اليمين في المقبض: الكف شمال والأصابع لقدام
	var y := (gb * Vector3(0, -0.34, 1)).normalized()
	_hand(sk, ARM_R, gp + gb * Vector3(-0.012, -0.018, -0.030) * s, y, -gb.x, Vector3(-0.75, -0.9, -0.25), 1.0)
	# ---- والشمال: تحت الماسورة، أو ماسكة المسدس مع اليمين. ووقت التعمير بتنزل للجيب وترجع
	var lk := 1.0 if two else a
	if lk > 0.01:
		var at: Vector3 = gp + gb * ((g["fore"] as Vector3) + Vector3(0, -0.030, 0)) if two else gp + gb * Vector3(0.020, -0.045, 0.012)
		at = at.lerp(mid + Vector3(0.17, -0.42, 0.20) * s, load_k)
		var fy := (gb * (Vector3(-0.55, 0.10, 0.8) if two else Vector3(-0.35, -0.2, 0.9))).normalized()
		_hand(sk, ARM_L, at, fy, gb.y if two else -gb.x, Vector3(0.75, -1.0, -0.15), lk)
	# ---- الراس بيعاين في الهدف
	if a > 0.01:
		var h := sk.find_bone("head")
		var now := sk.get_bone_global_pose(h).basis.orthonormalized()
		var to := Basis.looking_at(-d, Vector3.UP) * (Basis(Vector3.BACK, -0.10) if two else Basis.IDENTITY)
		_p._set_basis(sk, h, Basis(Quaternion(now).slerp(Quaternion(to.orthonormalized()), a * 0.92)))
	tip = sk.global_transform * (gun.transform * (g["tip"] as Vector3))

## palm = الاتجاه البتبصّ عليهو الكف. y = اتجاه الأصابع
func _hand(sk: Skeleton3D, arm: Array, at: Vector3, y: Vector3, palm: Vector3, pole: Vector3, w: float) -> void:
	_p.k = w
	var right: bool = arm == ARM_R
	palm = (palm - y * palm.dot(y)).normalized()
	_p._reach(sk, arm, at - y * PALM, pole)
	var x := -palm if right else palm
	var e := sk.find_bone(arm[2])
	_p.k = 1.0
	_p._set_basis(sk, e, sk.get_bone_global_pose(e).basis.orthonormalized().slerp(Basis(x, y, x.cross(y)).orthonormalized(), w))
	# الأصابع مقفولة على المقبض
	var tag := "R" if right else "L"
	if not _fingers.has(tag):
		var l := []
		for f in range(2, 6):
			for j in range(1, 4):
				var i := sk.find_bone("finger%d-%d.%s" % [f, j, tag])
				if i >= 0: l.append([i, [0.75, 1.05, 0.7][j - 1] * (0.35 if f == 2 and right and j == 1 else 1.0)])
		_fingers[tag] = l
	var axis := y.cross(palm).normalized()
	for f: Array in _fingers[tag]:
		var i: int = f[0]
		var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(rest, w))
		var b := sk.get_bone_global_pose(i).basis.orthonormalized()
		_p._set_basis(sk, i, Basis(axis, float(f[1]) * w) * b)

## الجسم مرتخي: ركبة منتنية، وصدرو ملفوف، ويدينو مفتوحة
func _drop(sk: Skeleton3D) -> void:
	var w := smoothstep(0.0, 1.0, down)
	_p._turn(sk, "upperleg01.L", Basis(Vector3.RIGHT, -0.55 * w) * Basis(Vector3.BACK, 0.18 * w))
	_p._turn(sk, "lowerleg01.L", Basis(Vector3.RIGHT, 1.15 * w))
	_p._turn(sk, "upperleg01.R", Basis(Vector3.BACK, -0.16 * w))
	_p._turn(sk, "lowerleg01.R", Basis(Vector3.RIGHT, 0.25 * w))
	_p._turn(sk, "spine03", Basis(Vector3.UP, 0.25 * w) * Basis(Vector3.RIGHT, -0.12 * w))
	_p._turn(sk, "head", Basis(Vector3.UP, 0.55 * w))
	_p.k = w
	var s := sk.get_bone_global_rest(sk.find_bone("upperarm01.R")).origin.y / 1.495
	for i in 2:
		var sh := sk.get_bone_global_pose(sk.find_bone([ARM_L, ARM_R][i][0])).origin
		_p._reach(sk, [ARM_L, ARM_R][i], sh + [Vector3(0.44, 0.10, -0.10), Vector3(-0.30, -0.38, -0.12)][i] * s, [Vector3(0.2, -0.3, -1), Vector3(-1, 0.2, -0.3)][i])
	_p.k = 1.0
