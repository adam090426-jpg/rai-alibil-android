class_name WhistlePose
extends SkeletonModifier3D
## الراعي بيرفع يدو الشمال على خشمو ويصفّر (العصاية في اليمين). بيشتغل فوق أي حركة، وبيقيف براهو بعد T ثانية.

const T := 1.35
var t := T
var _p := MotoPose.new()                # نفس حساب الدراع بتاع الدركسون
const ARM := ["upperarm01.L", "lowerarm01.L", "wrist.L"]

func _ready() -> void: active = false

func go() -> void: t = 0.0; active = true

func _process(dt: float) -> void:
	if not active: return
	t += dt
	if t >= T: active = false

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null: return
	var h := sk.find_bone("head")
	if h < 0 or sk.find_bone(ARM[2]) < 0: return
	_p.k = smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(T - 0.3, T, t))
	if _p.k < 0.01: return
	# اتجاه الراس من وضعو الأصلي (قدام = +Z في الموديل)
	var b := sk.get_bone_global_pose(h).basis.orthonormalized() * sk.get_bone_global_rest(h).basis.orthonormalized().inverse()
	var mouth := sk.get_bone_global_pose(h).origin + b * MOUTH
	var wrist := mouth + b * Vector3(0.075, -0.125, 0.075)
	_p._reach(sk, ARM, wrist, b * Vector3(0.75, -0.8, 0.25))
	var e := sk.find_bone(ARM[2])
	var y := (mouth - wrist).normalized()              # الأصابع على الخشم
	var z := (b * Vector3(1, 0, 0.3)).normalized()
	z = (z - y * z.dot(y)).normalized()
	_p._set_basis(sk, e, sk.get_bone_global_pose(e).basis.orthonormalized().slerp(Basis(y.cross(z), y, z).orthonormalized(), _p.k))
const MOUTH := Vector3(0.0, 0.008, 0.115)
