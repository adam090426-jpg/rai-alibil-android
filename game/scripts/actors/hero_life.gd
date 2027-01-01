class_name HeroLife
extends SkeletonModifier3D
## حياة صغيرة فوق حركات البطل: نَفَس وهو واقف (وبيلهت شوية بعد الجري)، وعيونو ترمش، وراسو يلف على الزول البيكلمو.
## بيشتغل بعد الحركة العادية وما بيغيّرها. واقف في العربية والموتر والجمل: القعدة هناك ثابتة عشان السرعة.
## الجفون: مجسم صغير على عضمة الراس، بيظهر وقت الرمشة بس (موديل الراعي ما فيهو عضام جفون).

const YAW := 1.1                         # أقصى لفّة للراس
var eye := Vector3(0.0300, 1.6940, 0.1296)       # نص العين الشمال في مجسم الـ glb (مقاس منو)، والتانية مراية
var eye_r := 0.0152
var lid := Color("5a3727")

var calm := 1.0                          # نَفَس الوقفة العادية (0 = الحركة نفسها فيها نَفَس، واللهتة بس من هنا)
var blinks := true                       # الشاب بيتنفس وبيرمش من حركتو نفسها: عندو لفّة الراس بس
var look_to := Vector3.INF               # نقطة في العالم، INF = ما في
var _still := 0.0                        # 0 ماشي، 1 واقف
var _want := 0.0
var _tired := 0.0
var _t := 0.0
var _turn := Vector2.ZERO                # لفّة، رفعة
var _next := 2.0
var _shut := 0.0
var _lids: Node3D
var _rnd := RandomNumberGenerator.new()      # براهو: ما يلخبط صدفة المرور والناس
var _p := MotoPose.new()

func setup(on_face: bool) -> void:
	blinks = on_face
	_p.k = 1.0
	if on_face: _make_lids()

## من animate كل فريم
func feed(dt: float, speed: float, on: bool) -> void:
	var busy := look_to != Vector3.INF or _turn.length_squared() > 0.0001 or (blinks and (speed < 0.4 or _still > 0.0))
	if (on and busy) != active: active = on and busy                 # ماشي وما بيعاين لزول: ما في حساب
	if not on:
		_still = 0.0; _turn = Vector2.ZERO
		if _lids: _lids.visible = false
		return
	_want = 1.0 if speed < 0.4 else 0.0
	_tired = minf(1.0, _tired + dt * 0.12) if speed > 7.0 else maxf(0.0, _tired - dt * 0.09)
	_still = move_toward(_still, _want, dt * 2.5)
	_t += dt * TAU * lerpf(0.24, 0.62, _tired)
	if not blinks or _lids == null: return
	_next -= dt
	if _next <= 0.0: _next = _rnd.randf_range(2.2, 6.0) if _rnd.randf() > 0.15 else 0.28; _shut = 0.13
	_shut -= dt
	_lids.visible = _shut > 0.0

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null: return
	var dt := get_process_delta_time()
	if blinks and _still > 0.01:
		var b := sin(_t) * _still * lerpf(0.016 * calm, 0.034, _tired)
		_p._turn(sk, "spine02", Basis(Vector3.RIGHT, -b))
		_p._turn(sk, "neck02", Basis(Vector3.RIGHT, b * 0.8))
		_p._turn(sk, "spine03", Basis(Vector3.UP, 0.018 * sin(_t * 0.31) * _still * calm))      # بيبدّل وقفتو
		for s: String in ["upperarm01.L", "upperarm01.R"]: _p._turn(sk, s, Basis(Vector3.BACK, (0.5 if s.ends_with("L") else -0.5) * b))
	var h := sk.find_bone("head")
	var want := Vector2.ZERO
	if look_to != Vector3.INF and h >= 0:
		var g := sk.global_transform
		var d := (g.basis.orthonormalized().inverse() * (look_to - g * sk.get_bone_global_pose(h).origin))
		var y := atan2(d.x, d.z)
		if absf(y) < 1.9 and d.length() < 6.0: want = Vector2(clampf(y, -YAW, YAW), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.35, 0.3))
	_turn = _turn.lerp(want, 1.0 - exp(-dt * 5.0))
	if _turn.length_squared() < 0.00002: return
	var side := Basis(Vector3.UP, _turn.x)
	var up := Basis(side * Vector3.RIGHT, -_turn.y)
	_p._turn(sk, "neck02", Basis(Vector3.UP, _turn.x * 0.42))
	_p._turn(sk, "head", up * Basis(Vector3.UP, _turn.x * 0.58))

func _make_lids() -> void:
	var sk := get_parent() as Skeleton3D
	var at := Transform3D.IDENTITY
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null: continue
		for k in mi.skin.get_bind_count():
			var i := mi.skin.get_bind_bone(k)
			if (sk.get_bone_name(i) if i >= 0 else str(mi.skin.get_bind_name(k))) == "head": at = mi.skin.get_bind_pose(k)
	if at == Transform3D.IDENTITY: return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [1.0, -1.0]:
		var c := eye * Vector3(s, 1, 1)
		for i in 6:
			for j in 4:
				for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					var a := lerpf(-1.15, 1.15, (i + q.x) / 6.0)
					var e := lerpf(-0.62, 0.62, (j + q.y) / 4.0)
					var n := Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e))
					st.set_normal(n); st.add_vertex(c + n * (eye_r + 0.0009))
	var m := StandardMaterial3D.new()
	m.albedo_color = lid; m.roughness = 0.7; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit(); mi.transform = at; mi.visible = false
	mi.visibility_range_end = 14.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var b := BoneAttachment3D.new(); b.bone_name = "head"
	sk.add_child(b); b.add_child(mi)
	_lids = mi
