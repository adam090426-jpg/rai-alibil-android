class_name CockpitPlan
## أماكن المقصورة: بتستعملها actors/cockpit.gd، و core/cockpit_maker.gd وهو بيعمل المجسمات. (x شمال، y فوق، z قدام)
const EYE := Vector3(0.36, 1.58, 0.05)
const MIRROR := Vector3(0.13, 1.752, 0.56)       # أقرب للسواق شوية من النص، عشان ما تجي تحت كتابة القروش والساعة
const DIALS := Vector3(0.36, 1.236, 0.606)
const DIAL_A := deg_to_rad(140.0)
const DIAL_B := deg_to_rad(400.0)

static func mirror_basis() -> Basis: return facing(((EYE - MIRROR).normalized() + Vector3.FORWARD).normalized())

## n = الناحية البيتشاف منها. محور z بعيد من البيعاين، و x شمال العربية
static func facing(n: Vector3) -> Basis:
	var x := Vector3.UP.cross(-n).normalized()
	return Basis(x, (-n).cross(x), -n)
