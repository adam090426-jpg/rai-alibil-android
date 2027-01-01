class_name TrafficBike
extends Node3D
## موتر واحد من مواتر الناس: الشكل، والمشي على خط المشوار. القرار (وين ومتين) في traffic.gd.
## الحركة زي العربية الحقيقية: العجل القدّام هو البيمشي على الخط، والوراني بيتجرّ وراهو في اتجاه الجسم بس.
## يعني ما في زحّة بالجنب خالص: ما بيغيّر مكانو بالعرض إلا وهو ماشي ولافّي العجل. والرجوع لورا على نفس الأثر الجا بيهو (trail).

const DIR := "res://assets/vehicles/traffic/"
const TOP := {"arterial": 13.0, "connector": 14.0, "outskirt_track": 10.0, "town_street": 8.5, "lane": 5.0}      # م/ث، قبل Pace.K (بيتضرب في traffic.drive_line)
const GRIP := 2.4 * Pace.K                     # م/ث² في اللفّة (سواق عادي، ما سباق)
const SHIRTS := ["ffffff", "8fb0d8", "c86a5a", "7fae86", "e0c070", "5f6f86", "b890b8", "444a50"]
const ROBES := ["ffffff", "ffffff", "e6eef2", "d6e2ea", "e8dcc0", "cfd4d2", "bfc9b8"]

static var _res := {}
static var _glow_mat: ShaderMaterial
static var _glow_mesh: ArrayMesh

# --- مقاسات بتغيّرها الوسايل التانية (TrafficCamel)
var wb := 0.64                        # نص المسافة بين العجلتين (أو بين الرجلين)
var rad := 0.75                       # دايرتو للخبط
var half_len := 0.65                  # نص طولو، وعرضو لما اللاعب يلمسو
var wide := 0.42
var body_w := 0.62                    # بيخلي كم متر وهو فايت من حاجة
var nose := 1.0                       # بيقيف قبلها بكم متر
var pass_under := 2.6                 # بيفوت من الأبطأ من كده (جمل أو زول ماشي)
var lap := 0.45                       # مسارو: نص المسافة بين نص الشارع وطرفو تقريباً
var lane_max := 1.7
var pull := 1.9                       # م/ث²
var leans := true
var kind := "moto"
var cls := "moto"                      # النوع في حساب الأعداد (traffic.SLOTS)
var slow := false                     # جمل أو كارو: الباقين بيفوتوا منو
var pitch := 1.0                      # صوت المكنة: التقيلة أوطى
var loud := 1.0
var lod_k := 1.0                      # الكبير بيبقى بتفاصيلو لحدي أبعد
var siren := false                    # إسعاف في مشوار: الباقين بيفسحوا
var engine := true                    # ليهو صوت مكنة

var line := PackedVector2Array()      # خط المشوار (في مسار اليمين)
var cum := PackedFloat32Array()
var half := PackedFloat32Array()      # نص عرض الشارع عند كل نقطة
var top := PackedFloat32Array()
var s := 0.0                          # وين في الخط (متر)
var v := 0.0
var side := 0.0                       # زحزحة عن الخط (+ يمين) عشان يفوت من حاجة
var side_goal := 0.0
var nudge := Vector2.ZERO             # زحزحة من ركن حيطة
var nudge_goal := Vector2.ZERO
var gap := INF                        # فاضي قدامو كم متر
var cap := INF                        # سرعة اللفّة الجاية وآخر المشوار
var waiting := 0.0                    # واقف ورا حاجة من متين
var ghost := 0.0                      # بيتجاهل المواتر التانية شوية (فكّ زحمة)
var blocked_by_player := false
var stop_at := INF                    # محطة في نص المشوار (شحن المانجو)
var busy := false                     # واقف فيها هسه
var leaving := false                  # خلاص، يختفي أول ما ما يكون باين
var unseen := 0.0
var think := 0.0
var owed := 0.0                       # زمن لسه ما اتحرّكو (ورا الكاميرا)
var parked := false                   # باص واقف في الموقف: ما بيتحسب في الفريم
var near: Array[TrafficBike] = []     # القريبين منو (بيتجدد مع كل نظرة)، عشان الأجسام ما تدخل في بعض
var jam: TrafficBike = null           # منو الواقف في دربو
## أجسام ما بتتحسب في bikes: اللاعب (أو مركبتو) أول واحد، وبعدو عربياتو الواقفة. [النص، الاتجاه، نص الطول، نص العرض]
static var solids: Array = [[Vector2(1e9, 0), Vector2(0, 1), 0.45, 0.45]]
var rp := Vector2.ZERO                # محور العجل الوراني: ده مكان الجسم الحقيقي
var slope := 0.0                      # بيميل من الخط كم متر في كل متر ماشي
var slope_max := 0.42                 # أقصى ميلان (زي 23 درجة لفّة عجل)
var wheel := 0.0                      # زاوية العجل القدّام
var trail: Array = []                 # أثرو: [s, side, slope, nudge, rp, h, wheel] كل 0.3 متر
const TRAIL := 130
var braking := false                  # استوب
var back := 0.0                       # راجع لورا كم متر باقية عشان يفسح
var hold := 0.0                       # فسح، ومستني التاني يمر
var tried := 0.0                      # جرّبنا نفكّها قريب
var rv := 0.0                         # سرعة الرجوع
var detour := 0.0                     # زحزحة محسوبة عشان يفوت اللاعب الواقف
var detour_t := 0.0
var rounds := 0                       # كم مرة رجع عشان اللاعب، وبعدها بيستنى بس
var wedged := 0.0                     # في نفس الحتة من متين
var mark := 0.0
var thru := 0.0                       # آخر حل لو الزحمة ما انفكّت بأي طريقة: يمر من جوه (نادر)
var speed_k := 1.0                    # كل سواق وطبعو
var grip_k := 1.0                     # المستعجل (عربات المندوب ورا اللاعب) بياخد اللفّة أسرع
var brake := 1.2                      # م/ث² قبل المحطة
const STEP := 1.4
var path := PackedVector2Array()      # دربو من ضيلو لحدي قدّام (كل STEP متر)، للتقاطعات
var path_s := 0.0
var _seg := 0
var _spin := 0.0
var _lean := 0.0
var _h := 0.0
var _near: Array[MeshInstance3D] = []
var _far: Array[MeshInstance3D] = []
var _glow: MeshInstance3D

static func _r(n: String) -> Resource:
	if not _res.has(n): _res[n] = load(DIR + n)
	return _res[n]

static func _moto_mat(colour: String) -> ShaderMaterial:
	if not _res.has("m" + colour):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/traffic_moto.gdshader")
		m.set_shader_parameter("tex", load("res://assets/vehicles/gn125/GN125_T_GN125_BaseColor_Red.png") if colour == "Red" else _r("T_GN125_BaseColor_%s.png" % colour))
		m.set_shader_parameter("orm", load("res://assets/vehicles/gn125/GN125_T_GN125_ORM.png"))
		m.set_shader_parameter("axles", Vector4(0.298, 0.64, 0.292, -0.64))
		_res["m" + colour] = m
	return _res["m" + colour]

static func _rider_mat(who: String) -> ShaderMaterial:
	if not _res.has("r" + who):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/traffic_rider.gdshader")
		m.set_shader_parameter("tex", _r("T_Rider_Young.png" if who == "young" else "T_Rider_Herder.png"))
		m.set_shader_parameter("herder", 1.0 if who == "herder" else 0.0)
		_res["r" + who] = m
	return _res["r" + who]

static func _hair_mat() -> ShaderMaterial:
	if not _res.has("hair"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/traffic_hair.gdshader")
		m.set_shader_parameter("tex", load("res://assets/characters/sudanese_young_man/T_SYM_Game_Hair.png"))
		_res["hair"] = m
	return _res["hair"]

func _init(seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	_build(rng)
	apply_quality()

func _build(rng: RandomNumberGenerator) -> void:
	var who := "herder" if rng.randf() < 0.5 else "young"
	var colour: String = ["Red", "Black", "Blue", "Black"][rng.randi() % 4]
	var pal: Array = ROBES if who == "herder" else SHIRTS
	var cloth := Color(str(pal[rng.randi() % pal.size()]))
	speed_k = rng.randf_range(0.8, 1.12)
	for far in [false, true]:
		var out := _far if far else _near
		var l := "far" if far else "near"
		out.append(_mesh("moto_%s.res" % l, _moto_mat(colour)))
		var r := _mesh("rider_%s_%s.res" % [who, l], _rider_mat(who))
		r.set_instance_shader_parameter("cloth", cloth)
		r.set_instance_shader_parameter("skin", rng.randf_range(0.8, 1.25))
		out.append(r)
	if who == "young": _near.append(_mesh("rider_young_hair.res", _hair_mat()))
	_glow = MeshInstance3D.new()
	if _glow_mesh == null: _make_glow()
	_glow.mesh = _glow_mesh
	_glow.material_override = _glow_mat
	_glow.extra_cull_margin = 0.6
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.visible = false
	add_child(_glow)

func _mesh(n: String, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _r(n)
	mi.material_override = m
	add_child(mi)
	return mi

## فانوس قدّام واستوب ورا، رسمة واحدة (زي DayHeadlight من غير بقعة الأرض)
static func _make_glow() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in [[Vector3(0, 0.95, 0.75), 0.42, 1.0, Color(1.0, 0.86, 0.58)], [Vector3(0, 0.74, -0.98), 0.26, -1.0, Color(1.0, 0.09, 0.03)]]:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_color(q[3]); st.set_uv(c); st.set_uv2(Vector2(q[1], q[2])); st.add_vertex(q[0])
	_glow_mesh = st.commit()
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = load("res://shaders/day_glow.gdshader")
	_glow_mat.render_priority = 4

func apply_quality() -> void:
	var cut := (14.0 if Quality.tier == Quality.LOW else (20.0 if Quality.tier <= Quality.MEDIUM else 32.0)) * lod_k
	for mi in _near: mi.visibility_range_end = cut
	for mi in _far:
		mi.visibility_range_begin = cut
		mi.visibility_range_end = Quality.fog_end()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Quality.tier >= Quality.HIGH else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ------------------------------------------------------------------ الخط
func set_line(p: PackedVector2Array, hw: PackedFloat32Array, tops: PackedFloat32Array, at := 0.0) -> void:
	line = p; half = hw; top = tops
	cum.resize(p.size())
	cum[0] = 0.0
	for i in range(1, p.size()): cum[i] = cum[i - 1] + p[i].distance_to(p[i - 1])
	var was := rp + forward() * wb * 2.0
	var h0 := forward()
	_seg = 0; v = 0.0; side = 0.0; side_goal = 0.0; slope = 0.0
	s = clampf(at, 0.0, length())
	# نفس العربية على خط جديد من نفس المكان: تكمّل من مكانها، ما تنط
	if is_inside_tree():
		var off := was - front(s, 0.0, Vector2.ZERO)
		var w := chord(s)
		if off.length() < 3.0 and h0.dot(w) > 0.7:
			s = clampf(s + off.dot(w), 0.0, length()); side = off.dot(Vector2(-w.y, w.x)); nudge = Vector2.ZERO
			for e: Array in trail: e[0] += s - _mark
			_mark = s; _seg = _find(s)
			return
	trail.clear(); nudge = Vector2.ZERO; wheel = 0.0
	var d := maxf(s - 12.0, 0.0)
	var c := chord(d)
	rp = front(d, 0.0, nudge) - c * wb * 2.0; _h = atan2(c.x, c.y)
	while d < s:                       # كأنو جا ماشي: الجسم في وضعو الصاح، وعندو أثر يرجع عليهو
		trail.append([d, 0.0, 0.0, nudge, rp, _h, 0.0])
		d = minf(d + 0.6, s)
		_roll(front(d, 0.0, nudge))
	_mark = s; _seg = _find(s)
	_place(1.0)

var _mark := 0.0                       # s بتاعة آخر أثر

## اتجاه الخط بين مكان المحورين
func chord(d: float) -> Vector2:
	var w := point(d + wb) - point(d - wb)
	return w.normalized() if w.length_squared() > 0.01 else dir_at(d)

## العجل القدّام وين لو كان في d من الخط بزحزحة sd
func front(d: float, sd: float, nd: Vector2) -> Vector2:
	var w := chord(d)
	return point(d + wb) + Vector2(-w.y, w.x) * sd + nd

## العجل القدّام مشى لـ f: الوراني بيتجرّ وراهو
func _roll(f: Vector2) -> void:
	var w := f - rp
	if w.length_squared() < 0.01: return
	w = w.normalized()
	rp = f - w * wb * 2.0; _h = atan2(w.x, w.y)

## الزحزحة بتتغيّر بالمشي بس، وبالراحة في السرعة. بيرجّع [side, slope] بعد go متر
func shifted(sd: float, sl: float, to: float, go: float) -> Array:
	var most := minf(slope_max, 1.8 / maxf(v, 0.5))
	var dq := bite()
	var e := to - sd
	sl = move_toward(sl, signf(e) * minf(most, minf(absf(e) * 0.6, sqrt(1.3 * dq * absf(e)))), dq * go)
	return [sd + sl * go, sl]

## العجل بيلف بسرعة قدر شنو (في كل متر)
func bite() -> float: return minf(slope_max * 0.8, 3.0 / maxf(v * v, 0.5))

## محتاج كم متر عشان يتزحزح المسافة دي
func shift_len(x: float) -> float:
	if x <= 0.0: return 0.0
	return maxf(x / (minf(slope_max, 1.8 / maxf(v, 0.5)) * 0.8), 2.2 * sqrt(x / bite()))

## كان وين لما كان في d من الخط (من أثرو). فاضي = أبعد من أثرو
func past(d: float) -> Array:
	var i := trail.size() - 1
	while i >= 0 and trail[i][0] > d: i -= 1
	if i < 0: return []
	var a: Array = trail[i]
	var b: Array = trail[i + 1] if i < trail.size() - 1 else [s, side, slope, nudge, rp, _h, wheel]
	var k := clampf((d - a[0]) / maxf(b[0] - a[0], 0.001), 0.0, 1.0)
	return [d, lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), a[3].lerp(b[3], k), a[4].lerp(b[4], k), lerp_angle(a[5], b[5], k), lerpf(a[6], b[6], k)]

## جسمو راجع لـ d: [النص، الاتجاه]
func past_pose(d: float) -> Array:
	var e := past(d)
	if e.is_empty(): return []
	var w := Vector2(sin(e[5]), cos(e[5]))
	return [e[4] + w * wb, w]

func length() -> float: return cum[cum.size() - 1]
func left() -> float: return length() - s
func flat() -> Vector2: return Vector2(position.x, position.z)
func forward() -> Vector2: return Vector2(sin(_h), cos(_h))
func right() -> Vector2: return Vector2(-cos(_h), sin(_h))
func half_here() -> float: return half[_seg]

func _find(d: float) -> int:
	var i := _seg
	while i < cum.size() - 2 and cum[i + 1] <= d: i += 1
	while i > 0 and cum[i] > d: i -= 1
	return i

func point(d: float) -> Vector2:
	var i := _find(d)
	var l := cum[i + 1] - cum[i]
	return line[i].lerp(line[i + 1], clampf((d - cum[i]) / maxf(l, 0.001), -2.0, 2.0) if d >= 0.0 and d <= length() else (0.0 if d < 0.0 else 1.0))

func dir_at(d: float) -> Vector2:
	var i := _find(clampf(d, 0.0, length()))
	return (line[i + 1] - line[i]).normalized()

# ------------------------------------------------------------------ كل فريم
## 3–8 مرات في الثانية: اللفّة الجاية بيهدا قبلها، وآخر المشوار بيقيف
func plan() -> void:
	cap = INF
	var look := 3.0 + v * 1.3
	var here := forward()
	for d: float in [look * 0.35, look * 0.7, look]:
		var a := absf(here.angle_to(dir_at(s + d)))
		if a > 0.12: cap = minf(cap, maxf(1.8, sqrt(GRIP * grip_k * maxf(d, 2.0) / a)))
	cap = minf(cap, sqrt(2.0 * 2.5 * Pace.K * maxf(left() - 0.5, 0.0)))
	if stop_at < INF: cap = minf(cap, sqrt(2.0 * brake * Pace.K * maxf(stop_at - s, 0.0)))

func trace_path() -> void:
	path_s = s - half_len
	var n := int((half_len * 2.0 + clampf(4.0 + v * v / (5.0 * Pace.K) + v * 1.2, 7.0, 28.0 * Pace.K)) / STEP) + 1
	path.resize(n)
	for k in n:
		var d := path_s + k * STEP
		var w := dir_at(d)
		path[k] = point(d) + Vector2(-w.y, w.x) * (side if d < s + half_len else side_goal)

func path_dir(k: int) -> Vector2: return dir_at(path_s + k * STEP)

func advance(dt: float) -> void:
	_seg = _find(s)
	var want := minf(top[_seg] * speed_k, cap)
	if back > 0.0 or hold > 0.0: want = 0.0; v = minf(v, 0.4)
	want = minf(want, sqrt(2.0 * 3.5 * Pace.K * maxf(gap - 0.8, 0.0)))
	if want < 0.25: want = 0.0
	var stop := clampf(v * v / (2.0 * maxf(gap - 0.8, 0.3)), 5.5 * Pace.K, 16.0)      # حاجة ظهرت قريب: فرملة طوارئ
	v = move_toward(v, want, dt * (pull * Pace.K if want > v else stop))
	rv = move_toward(rv, 1.5 if back > 0.0 else 0.0, dt * 1.6) if back > 0.0 else 0.0
	braking = v > want + 0.3 or (v < 0.2 and want <= 0.0)
	var ds := v * dt if back <= 0.0 else -minf(rv * dt, back)
	if thru > 0.0:
		thru = maxf(0.0, thru - dt)
		if thru <= 0.0 and near.any(func(o: TrafficBike) -> bool: return is_instance_valid(o) and apart(flat(), forward(), half_len, wide, o.flat(), o.forward(), o.half_len, o.wide) < 0.1): thru = 0.4      # لسه جوه بعض: يكمّلو
	if ds > 0.0: ds = _go(ds)
	elif ds < 0.0: ds = _reverse(-ds)
	gap -= v * dt                      # لحدي ما نفحص تاني
	_spin = fposmod(_spin + ds / 0.295, TAU); rolled = ds
	hold = maxf(0.0, hold - dt) if back <= 0.0 else hold
	tried = maxf(0.0, tried - dt); detour_t = maxf(0.0, detour_t - dt)
	ghost = maxf(0.0, ghost - dt)
	waiting = waiting + dt if v < 0.15 and gap < 4.0 else 0.0
	if absf(s - mark) > 5.0:
		if s > mark + 7.0: rounds = 0
		mark = s; wedged = 0.0
	elif v < 0.5 and (gap < 4.0 or hold > 0.0) and not blocked_by_player: wedged += dt

var rolled := 0.0                      # مشى كم في الفريم ده (سالب = راجع)

## لقدام. جسم في الدرب: يجرّب من غير ما يتزحزح، وإلا يقيف. بيرجّع مشى كم
func _go(ds: float) -> float:
	var s2 := minf(s + ds, length())
	ds = s2 - s
	var n2 := nudge.move_toward(nudge_goal, ds * 0.35)
	var f0 := rp + forward() * wb * 2.0
	for k in 2:
		var to := shifted(side, slope, side_goal if k == 0 else side, ds)
		var f := front(s2, to[0], n2 if k == 0 else nudge)
		var w := f - rp
		if w.length_squared() < 0.01: break
		w = w.normalized()
		if _stuck([f - w * wb, w]): continue
		if s > _mark + 0.3 or trail.is_empty():
			trail.append([s, side, slope, nudge, rp, _h, wheel]); _mark = s
			if trail.size() > TRAIL: trail.pop_front()
		s = s2; side = to[0]; slope = to[1]
		if k == 0: nudge = n2
		if f.distance_squared_to(f0) > 1e-6: wheel = clampf(-w.angle_to(f - f0), -0.7, 0.7)
		_roll(f)
		return ds
	v = 0.0; gap = minf(gap, 0.0)
	return 0.0

## لورا، على نفس الأثر
func _reverse(ds: float) -> float:
	var e := past(s - ds)
	var ok := not e.is_empty()
	if ok:
		var w := Vector2(sin(e[5]), cos(e[5]))
		ok = not _stuck([e[4] + w * wb, w])
	if not ok:                         # الرجعة اتقفلت: ما يفضل مستني ساكت
		hold = 0.0; v = 0.0; rv = 0.0; back = 0.0
		return 0.0
	while not trail.is_empty() and trail[-1][0] >= e[0]: trail.pop_back()
	s = e[0]; side = e[1]; slope = e[2]; nudge = e[3]; rp = e[4]; _h = e[5]; wheel = e[6]; _mark = s
	_seg = _find(s)
	back -= ds
	if back < 0.02: back = 0.0
	return -ds

## مكان الجسم لو كان في d من الخط، بنفس زحزحتو (تقدير لقدام): [النص، الاتجاه]
func pose(d: float, sd := INF) -> Array:
	var f := point(d + wb)
	var b := point(d - wb)
	var w := f - b
	w = w.normalized() if w.length_squared() > 0.01 else dir_at(d)
	return [(f + b) * 0.5 + Vector2(-w.y, w.x) * (side if sd == INF else sd) + nudge, w]

## الفاضي بين جسمين (سالب = داخلين في بعض). أبعد من كده ما بيهم
static func apart(c1: Vector2, d1: Vector2, l1: float, w1: float, c2: Vector2, d2: Vector2, l2: float, w2: float) -> float:
	var far := c1.distance_to(c2)
	if far > l1 + l2 + w1 + w2 + 1.0: return far
	var a := maxf(l1 - w1 * 0.6, 0.1); var b := maxf(l2 - w2 * 0.6, 0.1)      # كبسولة أطول شوية من الجسم، عشان أركانو تدخل فيها
	var q := Geometry2D.get_closest_points_between_segments(c1 - d1 * a, c1 + d1 * a, c2 - d2 * b, c2 + d2 * b)
	return q[0].distance_to(q[1]) - w1 - w2

const TOUCH := 0.08
const NOSE := 0.5                     # قدّام الجسم لازم يفضل فاضي
## الحركة دي بتقرّبو من جسم وهو لاصق فيهو؟ (البعيد مسموح، عشان اللاصقين يتفكّو)
func _bumps(now: Array) -> bool:
	var c := flat(); var f := forward()
	var n := NOSE * (0.5 if back <= 0.0 else -0.5)
	for o in near:
		if not is_instance_valid(o) or o.is_queued_for_deletion(): continue
		var g := apart(now[0] + now[1] * n, now[1], half_len + NOSE * 0.5, wide, o.flat(), o.forward(), o.half_len, o.wide)
		if g > TOUCH: continue
		if g < apart(c + f * n, f, half_len + NOSE * 0.5, wide, o.flat(), o.forward(), o.half_len, o.wide) - 0.0005: jam = o; return true
	return false

func _stuck(now: Array) -> bool: return _on_man(now) or (thru <= 0.0 and not near.is_empty() and _bumps(now))

## اللاعب وعربياتو: بطولها كلو، ما دايرة في النص
func _on_man(now: Array) -> bool:
	for m: Array in solids:
		var far: float = half_len + m[2] + 3.0
		if absf(position.x - m[0].x) > far or absf(position.z - m[0].y) > far: continue
		var k := 0.2 if back <= 0.0 else -0.2
		var g := apart(now[0] + now[1] * k, now[1], half_len + 0.2, wide, m[0], m[1], m[2], m[3])
		if g < 0.1 and g < apart(flat() + forward() * k, forward(), half_len + 0.2, wide, m[0], m[1], m[2], m[3]) - 0.0005: return true
	return false

var _drawn := 0.0
const ON_ROAD := 0.03                 # وش الشارع أعلى من الأرض (world_builder._road_ribbon)
func _place(k: float) -> void:
	var b := rp
	var f := rp + forward() * wb * 2.0
	var rate := angle_difference(_drawn, _h)
	_drawn = _h
	var ya := WorldData.get_height(f.x, f.y)
	var yb := WorldData.get_height(b.x, b.y)
	position = Vector3((f.x + b.x) * 0.5, (ya + yb) * 0.5 + ON_ROAD, (f.y + b.y) * 0.5)
	# الميلان من سرعة اللفّة (dt جاي في k)
	_lean = lerpf(_lean, _tilt(k, rate), 1.0 - exp(-k * 5.0)) if k < 1.0 else 0.0
	basis = Basis(Vector3.UP, _h) * Basis(Vector3.RIGHT, -atan2(ya - yb, wb * 2.0) + _dip(k)) * Basis(Vector3.BACK, _lean)

func _tilt(k: float, rate: float) -> float: return clampf(-v * rate / maxf(k, 0.004) / 9.81, -0.45, 0.45) if leans else 0.0
func _dip(_k: float) -> float: return 0.0

func step(dt: float, lamps: float) -> void:
	advance(dt)
	_place(dt)
	_anim(dt, lamps)

func _anim(_dt: float, lamps: float) -> void:
	for mi: MeshInstance3D in [_near[0], _far[0]]: mi.set_instance_shader_parameter("spin", _spin)
	_glow.visible = lamps > 0.3
