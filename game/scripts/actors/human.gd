class_name Human
extends Node3D
## شخصية الراعي: جسم بمفاصل (ورك، ركبة، كتف، كوع) + جلابية وعِمّة وشال وعصا.
## الحركة كلها «إجرائية» (بالكود): مشي، جري، قفز، وقوف، ركوب جمل.
## لما نجيب موديل حقيقي من Blender/Mixamo بنستبدل build() و animate() بس — الباقي ما بيتغير.

const COLORS := {
	"skin": "63402a", "robe": "f1ede4", "imma": "fbfaf6", "shawl": "e2d5b8",
	"shoe": "6e3f1d", "hair": "15100c", "stick": "6b4a2e", "dark": "120c08",
}

var hips: Node3D
var torso: Node3D
var head: Node3D
var skirt: Node3D
var legs: Array = []   # [{thigh, knee, foot}]
var arms: Array = []   # [{shoulder, elbow}]
var phase := 0.0
var t := 0.0

static var _robe_mat: StandardMaterial3D

func _init() -> void:
	_build()

static func col(k: String) -> Color: return Color(COLORS[k])

func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_order = EULER_ORDER_XYZ
	parent.add_child(n)
	return n

func _mesh(parent: Node3D, k: MeshKit, double_sided := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(true)
	if double_sided:
		if _robe_mat == null:
			_robe_mat = MeshKit.material().duplicate()
			_robe_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = _robe_mat
	else:
		mi.material_override = MeshKit.material()
	parent.add_child(mi)
	return mi

func _build() -> void:
	hips = _joint(self, Vector3(0, 0.95, 0))

	# ---- الأرجل: فخذ ← ركبة ← قدم (مركوب)
	for s in [1.0, -1.0]:
		var thigh := _joint(hips, Vector3(s * 0.1, 0, 0))
		var k := MeshKit.new(); k.cyl(0.065, 0.075, 0.45, 8, col("robe"), MeshKit.T(Vector3(0, -0.225, 0))); _mesh(thigh, k)
		var knee := _joint(thigh, Vector3(0, -0.45, 0))
		k = MeshKit.new(); k.cyl(0.045, 0.055, 0.42, 8, col("skin"), MeshKit.T(Vector3(0, -0.21, 0))); _mesh(knee, k)
		var foot := _joint(knee, Vector3(0, -0.42, 0))
		k = MeshKit.new()
		k.box(Vector3(0.1, 0.055, 0.22), col("shoe"), MeshKit.T(Vector3(0, -0.045, 0.045)))
		k.cone(0.05, 0.09, 6, col("shoe"), MeshKit.T(Vector3(0, -0.045, 0.19), Vector3(PI / 2, 0, 0)))
		_mesh(foot, k)
		legs.append({"thigh": thigh, "knee": knee, "foot": foot})

	# ---- الجلابية: الجزء التحت (يتحرك مع الأرجل)
	skirt = _joint(hips, Vector3.ZERO)
	skirt.scale = Vector3(1.12, 1, 1)
	var ks := MeshKit.new()
	ks.lathe([Vector2(0.31, -0.76), Vector2(0.3, -0.7), Vector2(0.275, -0.5), Vector2(0.24, -0.25), Vector2(0.215, 0), Vector2(0.2, 0.1)], 16, col("robe"))
	_mesh(skirt, ks, true)

	# ---- الجذع
	torso = _joint(hips, Vector3.ZERO)
	var kt := MeshKit.new()
	kt.lathe([Vector2(0.205, 0), Vector2(0.22, 0.15), Vector2(0.24, 0.33), Vector2(0.235, 0.45), Vector2(0.16, 0.53), Vector2(0.07, 0.565), Vector2(0.0, 0.57)], 16, col("robe"), MeshKit.T(Vector3.ZERO, Vector3.ZERO, Vector3(1.25, 1, 0.82)))
	kt.box(Vector3(0.04, 0.16, 0.01), Color("d9d3c6"), MeshKit.T(Vector3(0, 0.44, 0.2), Vector3(-0.25, 0, 0)))
	# الشال على الكتفين
	kt.torus(0.17, 0.045, col("shawl"), MeshKit.T(Vector3(0, 0.5, 0), Vector3(-0.25, 0, 0), Vector3(1.25, 1, 0.85)), 18, 6)
	kt.box(Vector3(0.09, 0.4, 0.02), col("shawl"), MeshKit.T(Vector3(0.13, 0.32, 0.19), Vector3(0, 0, -0.12)))
	# الرقبة
	kt.cyl(0.05, 0.058, 0.12, 8, col("skin"), MeshKit.T(Vector3(0, 0.6, 0.01)))
	_mesh(torso, kt)

	# ---- الرأس
	head = _joint(torso, Vector3(0, 0.73, 0.015))
	var kh := MeshKit.new()
	kh.sphere(0.112, 16, 10, col("skin"), MeshKit.T(Vector3.ZERO, Vector3.ZERO, Vector3(0.93, 1.13, 1.0)))
	kh.sphere(0.09, 12, 6, col("skin"), MeshKit.T(Vector3(0, -0.055, 0.02), Vector3.ZERO, Vector3(0.95, 0.8, 0.95)))
	# لحية قصيرة وشنب (جزء من كرة قدام الحنك بس)
	kh.sphere_part(0.092, 12, 8, PI / 2 - 0.85, 1.7, PI * 0.6, PI * 0.32, col("hair"), MeshKit.T(Vector3(0, -0.05, 0.028)))
	kh.box(Vector3(0.07, 0.014, 0.02), col("hair"), MeshKit.T(Vector3(0, -0.045, 0.1)))
	kh.cone(0.02, 0.05, 6, col("skin"), MeshKit.T(Vector3(0, -0.005, 0.115), Vector3(PI / 2, 0, 0)))
	for s in [1.0, -1.0]:
		kh.sphere(0.012, 6, 4, col("dark"), MeshKit.T(Vector3(s * 0.038, 0.025, 0.098)))
		kh.box(Vector3(0.04, 0.008, 0.01), col("hair"), MeshKit.T(Vector3(s * 0.04, 0.052, 0.1), Vector3(0, 0, s * 0.1)))
		kh.sphere(0.025, 6, 4, col("skin"), MeshKit.T(Vector3(s * 0.105, 0, 0), Vector3.ZERO, Vector3(0.5, 1, 0.8)))
	# العِمّة: لفّات + قبة + طرف متدلي
	for i in 3:
		kh.torus(0.114 - i * 0.012, 0.034, col("imma"), MeshKit.T(Vector3(0, 0.06 + i * 0.03, -0.005), Vector3(0.08 if i % 2 else -0.06, 0.05 if i % 2 else -0.05, 0)), 20, 8)
	kh.sphere(0.1, 14, 8, col("imma"), MeshKit.T(Vector3(0, 0.11, -0.005), Vector3.ZERO, Vector3(1.08, 0.55, 1.08)))
	kh.box(Vector3(0.07, 0.2, 0.02), col("imma"), MeshKit.T(Vector3(-0.07, -0.02, -0.1), Vector3(0.25, 0.4, 0.15)))
	_mesh(head, kh)

	# ---- الأيدي: كتف ← كوع ← كف
	for s in [1.0, -1.0]:
		var shoulder := _joint(torso, Vector3(s * 0.27, 0.47, 0))
		var k := MeshKit.new()
		k.sphere(0.068, 10, 6, col("robe"), MeshKit.T(Vector3(-s * 0.01, -0.01, 0), Vector3.ZERO, Vector3(1, 0.8, 1)))
		k.cyl(0.06, 0.075, 0.3, 8, col("robe"), MeshKit.T(Vector3(0, -0.15, 0)))
		_mesh(shoulder, k)
		var elbow := _joint(shoulder, Vector3(0, -0.3, 0))
		k = MeshKit.new()
		k.cyl(0.07, 0.06, 0.24, 8, col("robe"), MeshKit.T(Vector3(0, -0.12, 0)))
		k.cyl(0.035, 0.038, 0.06, 8, col("skin"), MeshKit.T(Vector3(0, -0.26, 0)))
		k.sphere(0.045, 8, 5, col("skin"), MeshKit.T(Vector3(0, -0.31, 0.005), Vector3.ZERO, Vector3(0.8, 1.15, 1)))
		_mesh(elbow, k)
		arms.append({"shoulder": shoulder, "elbow": elbow})
	# عصا الراعي في اليد اليمين
	var stick := _joint(arms[1]["elbow"], Vector3(0, -0.31, 0.01))
	stick.rotation.x = 0.15
	var kk := MeshKit.new()
	kk.cyl(0.016, 0.019, 1.35, 6, col("stick"), MeshKit.T(Vector3(0, -0.25, 0)))
	kk.torus(0.05, 0.016, col("stick"), MeshKit.T(Vector3(0.05, 0.42, 0), Vector3(PI / 2, 0, 0)), 10, 5)
	_mesh(stick, kk)

# ------------------------------------------------------------------ الحركة
## speed: سرعة المشي (م/ث) • air: في الهوا • ride: راكب جمل • gait/ride_phase: مشية الجمل
func animate(dt: float, speed: float, air := false, ride := false, gait := 0.0, ride_phase := 0.0) -> void:
	t += dt
	var k := 1.0 - exp(-dt * 16.0)
	var sp := 0.0 if ride else speed
	var move_w := clampf(sp / 5.0, 0, 1)
	var run_w := clampf((sp - 5.5) / 5.0, 0, 1)
	var stride := 1.15 + sp * 0.1
	if sp > 0.2: phase += dt * PI * sp / stride
	else: phase = lerpf(phase, round(phase / PI) * PI, k * 0.5)
	var sin_w := sin(phase)
	var cos_w := cos(phase)
	var breathe := sin(t * 2.2)

	var lean := 0.04 * move_w + 0.2 * run_w
	var bob := 0.0
	var hips_y := 0.95
	var hip_twist := sin_w * 0.12 * move_w
	var th := [0.0, 0.0]; var th_z := [0.0, 0.0]; var kn := [0.0, 0.0]; var ft := [0.0, 0.0]
	var ar := [0.0, 0.0]; var ar_z := [0.08, -0.08]; var el := [-0.12, -0.25]

	if ride:
		th = [-1.3, -1.3]; th_z = [0.42, -0.42]; kn = [1.45, 1.45]; ft = [-0.2, -0.2]
		ar = [-0.5, -0.55 + sin(ride_phase) * 0.08 * gait]; ar_z = [0.12, -0.12]; el = [-0.75, -0.7]
		lean = 0.05 + sin(ride_phase * 2) * 0.04 * gait
		hip_twist = sin(ride_phase) * 0.05 * gait
	elif air:
		th = [-0.75, -0.25]; kn = [1.1, 0.6]; ft = [0.2, 0.2]
		ar = [-0.5, -0.3]; ar_z = [0.45, -0.45]; el = [-0.5, -0.5]; lean = 0.1
	else:
		var A := 0.45 * move_w + 0.4 * run_w
		var B := 0.55 * move_w + 0.85 * run_w
		var AA := 0.3 * move_w + 0.55 * run_w
		for i in 2:
			var sg := 1.0 if i == 0 else -1.0
			var sw := sin_w * sg
			var cw := cos_w * sg
			th[i] = -sw * A
			kn[i] = maxf(0, cw) * B + 0.05
			ft[i] = maxf(0, -sw) * 0.3 * move_w - maxf(0, cw) * 0.2 * move_w
			ar[i] = sw * AA
		el = [-0.15 - 1.15 * run_w, -0.3 - 1.0 * run_w]
		bob = (absf(cos_w) - 0.5) * (0.04 * move_w + 0.06 * run_w)
		hips_y = 0.95 - 0.03 * run_w
		if sp < 0.2: ar[0] = 0.02 * breathe; ar[1] = -0.05

	hips.position.y = lerpf(hips.position.y, hips_y + bob, k)
	hips.rotation.y = lerpf(hips.rotation.y, hip_twist, k)
	torso.rotation.x = lerpf(torso.rotation.x, lean, k)
	torso.rotation.y = lerpf(torso.rotation.y, -hip_twist * 1.6, k)
	torso.scale = Vector3(1 + breathe * 0.008, 1, 1 + breathe * 0.012)
	head.rotation.x = lerpf(head.rotation.x, -lean * 0.6, k)
	for i in 2:
		var L: Dictionary = legs[i]
		L["thigh"].rotation.x = lerpf(L["thigh"].rotation.x, th[i], k)
		L["thigh"].rotation.z = lerpf(L["thigh"].rotation.z, th_z[i], k)
		L["knee"].rotation.x = lerpf(L["knee"].rotation.x, kn[i], k)
		L["foot"].rotation.x = lerpf(L["foot"].rotation.x, ft[i], k)
		var Ar: Dictionary = arms[i]
		Ar["shoulder"].rotation.x = lerpf(Ar["shoulder"].rotation.x, ar[i], k)
		Ar["shoulder"].rotation.z = lerpf(Ar["shoulder"].rotation.z, ar_z[i], k)
		Ar["elbow"].rotation.x = lerpf(Ar["elbow"].rotation.x, el[i], k)
	# الجلابية تتمدد مع الخطوة وتطير لورا وقت الجري، وتنفرش فوق الجمل
	skirt.scale.x = lerpf(skirt.scale.x, 1.9 if ride else 1.12, k)
	skirt.scale.y = lerpf(skirt.scale.y, 0.55 if ride else 1.0, k)
	skirt.scale.z = lerpf(skirt.scale.z, 1.4 if ride else 1.0 + absf(sin_w) * 0.14 * move_w + 0.08 * run_w, k)
	skirt.rotation.x = lerpf(skirt.rotation.x, 0.0 if ride else 0.12 * run_w + (-0.15 if air else 0.0), k)
