class_name LookPose
extends SkeletonModifier3D
## الراس بيلفّ على اللاعب فوق أي حركة. want = الزاوية المطلوبة (0 = قدام)، والراس بيمشي ليها بالراحة.

const MOST := 0.95                       # أكتر لفّة (54 درجة): بعدها الرقبة بتبقى غريبة
var want := 0.0
var now := 0.0

func _ready() -> void: active = false

func step(dt: float) -> void:
	now = lerpf(now, clampf(want, -MOST, MOST), 1.0 - exp(-dt * 4.0))
	active = absf(now) > 0.01 or absf(want) > 0.01

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null: return
	for part: Array in [["spine02", 0.18], ["neck02", 0.36], ["head", 0.46]]:
		var b := sk.find_bone(part[0])
		if b < 0: continue
		var p := sk.get_bone_global_pose(b)
		sk.set_bone_global_pose(b, Transform3D(Basis(Vector3.UP, now * float(part[1])) * p.basis, p.origin))
