class_name Motorbike
extends Node3D
## موتر GN125: المجسم والسواقة والغيارات والميلان والغبار والدخان والصوت.
## المجسم من art/vehicles/gn125 (قدام = +Z، شمال السواق = +X). السرعات من gn125_specs.json × BOOST.
## Player بيناديها: drive() كل فريم وهو راكب، و idle() وهو واقف.

const GLB := "res://assets/vehicles/gn125/GN125.glb"
## صاحب اللعبة طلب 20% فوق المواصفات، وبعدها 65% زيادة (Pace.K). كل السرعات والتسارع بتتضرب فيها.
const BOOST := 1.2 * Pace.K
const ROAD := 28.0 * BOOST        # الطرق الكبيرة ≈ 200 كم/س
const TRACK := 22.0 * BOOST       # دروب الأطراف وشوارع المدينة ≈ 157
const OPEN := 15.0 * BOOST        # الخلا ≈ 107
const LANE := 10.0 * BOOST        # الأزقة ≈ 71
const SAND := 7.0 * BOOST         # بطن الخور والحفير (ما في المواصفات)
const REVERSE := 1.5 * BOOST
const LOW_MAX := 12.0 * Pace.K    # السرعة الواطية: أول 3 غيارات ≈ 71 كم/س
const KINDS := {"arterial": ROAD, "connector": ROAD, "outskirt_track": TRACK, "town_street": TRACK, "lane": LANE, "cross_lane": LANE}
const ACCEL_START := 4.0 * BOOST
const ACCEL_TOP := 0.8 * BOOST
const BRAKE := 9.0 * BOOST
const COAST := 1.5 * Pace.K
const DRAG := 6.0 * Pace.K                 # لما الأرض تبقى أبطأ من سرعتك (طلعت من الشارع للتراب)
const WHEELBASE := 1.28
const STEER_SLOW := deg_to_rad(37.0)
const STEER_FAST := deg_to_rad(5.0)
const LEAN_MAX := deg_to_rad(34.0)
const TURN_G := 9.81 * 0.625 * 2.15 * Pace.K   # م/ث² على الجنب (ميلان 32° الحقيقي × 2.15: اللفّة أسرع وأضيق من الحقيقة عشان اللعب يبقى أسهل)
const WHEEL_R := 0.295
## GN125 الحقيقي: نسب الغيارات، والتخفيض الأول × الجنزير
const GEARS := [3.0, 1.857, 1.368, 1.095, 0.913]
const FINAL := 3.47 * 2.93 / BOOST      # أطول بنفس الزيادة عشان السرعة الجديدة تطلع بنفس لفات المكنة
const IDLE_RPM := 1400.0
const UP_RPM := 8200.0
const DOWN_RPM := 4300.0
const R := 0.42
## الأرض بتمسك العجل قدر شنو (كل ما تقل، الموتر بيزحلق أكتر في اللفّة)
const GRIP := {"road": 13.0, "dirt": 8.5, "wet": 6.2, "hand": 1.5}
const STEP := 0.25                # أطول خطوة قبل ما نشوف الحيطان (لازم أقل من نص عرض أي مركبة)
const SWING := 3.2                # راديان/ث: أسرع لفّة من خبطة في حيطة
const EASE := 4.0                 # م/ث: لو حاجة جات فوقو، بيطلع منها بالراحة وما بينط

# البيختلف من وسيلة للتانية (العربات: actors/car.gd)
var kind := "moto"
var label := "الموتر"
var icon := "moto"
var base := WHEELBASE
var wheel_r := WHEEL_R
var final := FINAL
var probes := [0.55, 0.0, -0.55]  # دواير الخبط على طولو
var rad := R
var rear := 0.75                  # بُعد العجلة الورا (الغبار)
var rev := REVERSE
var door := Vector2(0.95, 0.0)    # وين بينزل: شمال، قدام
var cam_back := 0.0
var cam_up := 0.0
var tone := 1.0                   # صوت المكنة
var turn_k := 1.0
var mend := false                 # إصلاحات العربات (docs/DRIVING_LAB_AR.md). false = السواقة القديمة، وهي المرجع في ساحة التجربة
var cargo_at := Vector3(0, 0.975, -0.62)
var fleet: Array[Motorbike] = []  # كل وسايل اللاعب (عشان ما يخشّو في بعض)

var v := 0.0                      # م/ث، بالسالب ورا
var steer := 0.0                  # +1 يمين
var high := true                  # السرعة العالية / الواطية
var gear := 0
var rpm := 0.0
var ridden := false
var limit := OPEN
var hits := 0                     # خبطات قوية (للاختبار)
var shake := 0.0                  # هزة الكاميرا بعد الخبطة
var herd: Herd
var traffic: Traffic
var sound: MotoSound

var bar := 0.0                    # زاوية الدركسون البتبان
var _omega := 0.0
var _close: Array[Camel] = []
var _swing := 0.0                 # لفّة الخبطة، بتتوزّع على الفريمات
var _touch := 1.0                 # كم ثانية من آخر لمسة
var _lean := 0.0
var _slope := 0.0
var _gas := 0.0
var hand := 0.0                   # فرامل اليد
var slip := 0.0                   # الزحلقة: الفرق بين وشّو ومشيو
var _shift_t := 0.0
var _back_t := 0.0
var _road_t := 0.0
var _dusty := 1.0
var _spin := 0.0
var _model: Node3D
var _steers: Array = []           # [العقدة، الوضع الأصلي]
var _wheels: Array = []
var _stands: Array[Node3D] = []
var _stick: MeshInstance3D
var has_stick := true             # الشاب ما عندو عصاية
var _dust: MotoPuffs
var _smoke: MotoPuffs
var _lamp: DayHeadlight
var _brake := 0.0
var _seat: Node3D
var _tip: Node3D
var grips: Array[Node3D] = []     # شمال، يمين
var pegs: Array[Node3D] = []

func _init(h: Herd) -> void:
	herd = h
	_build()
	apply_quality()

func _build() -> void:
	_model = (load(GLB) as PackedScene).instantiate()
	add_child(_model)
	for n: String in ["Steer", "Steer_LOD1", "Steer_LOD2"]:
		var s: Node3D = _model.find_child(n, true, false)
		_steers.append([s, s.transform.basis])
	for w: Node in _model.find_children("GN_Wheel*", "Node3D", true, false):
		_wheels.append([w, (w as Node3D).transform.basis])
	for s: Node in _model.find_children("GN_Stand*", "Node3D", true, false): _stands.append(s as Node3D)
	_seat = _model.find_child("Seat_Rider", true, false)
	_tip = _model.find_child("Exhaust_Tip", true, false)
	for n: String in ["Grip_L", "Grip_R"]: grips.append(_model.find_child(n, true, false) as Node3D)
	for n: String in ["Peg_L", "Peg_R"]: pegs.append(_model.find_child(n, true, false) as Node3D)
	_paint()
	_make_stick()
	var few := Quality.tier == Quality.LOW
	_dust = MotoPuffs.new(20 if few else 28, {"life": 1.0, "size0": 0.5, "size1": 2.9, "rise": 0.9, "spread": 0.6, "tint": Color(0.95, 0.84, 0.68, 0.95)})
	_smoke = MotoPuffs.new(8 if few else 12, {"life": 1.0, "size0": 0.12, "size1": 0.85, "rise": 0.8, "spread": 0.08, "tint": Color(0.72, 0.71, 0.70, 0.75)})
	add_child(_dust); add_child(_smoke)
	_lamp = DayHeadlight.new(_local("Headlight", Vector3(0, 0.95, 0.75)), Vector3(0, 0.74, -0.98))
	add_child(_lamp)
	sound = MotoSound.new()
	add_child(sound)

## مكان نقطة من المجسم بالنسبة للموتر
func _local(n: String, other: Vector3) -> Vector3:
	var p := _model.find_child(n, true, false) as Node3D
	if p == null: return other
	var t := p.transform
	while p.get_parent() != self: p = p.get_parent() as Node3D; t = p.transform * t
	return t.origin

## خامة واحدة لكل الأجزاء. اللعبة ما فيها انعكاس سما، فالكروم الكامل بيطلع أسود: بنقلل المعدن
func _paint() -> void:
	var first: MeshInstance3D = _model.find_child("GN_Body", true, false)
	var m: StandardMaterial3D = first.mesh.surface_get_material(0).duplicate()
	m.metallic = 0.35
	m.metallic_specular = 0.6
	for mi: Node in _model.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = m
	_skin = m; _red = m.albedo_texture

var _skin: StandardMaterial3D
var _red: Texture2D
var _cargo: Node3D
var _cargo_kind := ""

## لون التنك والجنبات: صورة تانية بنفس الترتيب. "" = الأحمر الأصلي
func set_paint(path: String) -> void: _skin.albedo_texture = load(path) if path != "" else _red

func set_cargo(kind: String) -> void:
	if kind == _cargo_kind: return
	if _cargo: _cargo.queue_free(); _cargo = null
	_cargo_kind = kind
	if kind == "": return
	_cargo = Loads.node(kind)
	_cargo.position = cargo_at
	_cargo.scale = Vector3.ONE * 0.9
	_cargo.visible = ridden
	add_child(_cargo)

## العصاية مربوطة في الجنب وقت السواقة
func _make_stick() -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.014; c.bottom_radius = 0.018; c.height = 1.45; c.radial_segments = 5; c.rings = 1
	_stick = MeshInstance3D.new()
	_stick.mesh = c
	_stick.material_override = Looks.surface(Color("6b4426"), 0.8, 0.0, 0.0)
	_stick.position = Vector3(0.17, 0.70, -0.62)
	_stick.rotation = Vector3(PI / 2 - 0.05, 0, 0)
	_stick.visibility_range_end = 40.0
	_stick.visible = false
	add_child(_stick)

func apply_quality() -> void:
	var near := 0.0 if Quality.tier <= Quality.MEDIUM else 14.0       # الخفيف والمتوسط بيبدو من LOD1
	var ends := [near, 28.0 if Quality.tier <= Quality.MEDIUM else 45.0, Quality.fog_end()]
	for i in 3:
		var root: Node3D = _model.find_child("GN125" if i == 0 else "GN125_LOD%d" % i, true, false)
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			mi.visible = not (i == 0 and near == 0.0)
			mi.visibility_range_begin = 0.0 if i == 0 else ends[i - 1]
			mi.visibility_range_end = ends[i]
	for s in _stands: if s.name == "GN_Stand" and near == 0.0: s.visible = false

# ------------------------------------------------------------------ الأرض
## أقصى سرعة في النقطة دي: أسرع شارع إنت فوقو (عند التقاطع الزقاق ما بيبطّئك)
static func ground_limit(x: float, z: float) -> float:
	var W := WorldData
	var best := 0.0
	var l: Variant = W.rhash.get(Vector2i(floori(x / W.SH), floori(z / W.SH)))
	if l != null:
		var p := Vector2(x, z)
		for s: int in l:
			var k: float = KINDS.get(W.roads[W.rs_road[s]]["kind"], TRACK)
			if k > best and W.seg_dist(p, W.rs_a[s], W.rs_b[s]) - W.rs_off[s] < W.STREET_HW + 0.9: best = k
	if best > 0.0: return best
	if W.khor_dist(x, z) < W.BED or W.in_hafir(x, z, 0.0): return SAND
	return OPEN

## الحد في مكانو هسه (العربات أحسن من الموتر في الرملة والخلا)
func _limit() -> float: return ground_limit(position.x, position.z)

func kmh() -> float: return absf(v) * 3.6
func forward() -> Vector3: return Vector3(sin(rotation.y), 0, cos(rotation.y))
func heading() -> float: return _h
var _h := 0.0

func place(p: Vector2, ry: float) -> void:
	_h = ry; v = 0.0; steer = 0.0; _omega = 0.0; _swing = 0.0; _lean = 0.0; gear = 0; rpm = 0.0
	position = Vector3(p.x, 0, p.y)
	_settle(1.0)
	_dust.reset(position); _smoke.reset(position)

func mount() -> void:
	if _cargo: _cargo.visible = true
	ridden = true; v = 0.0; steer = 0.0; gear = 0; rpm = 0.0; _road_t = 0.0
	limit = _limit()
	slip = 0.0; hand = 0.0
	_dust.reset(position); _smoke.reset(position)
	sound.start()

func dismount() -> void:
	if _cargo: _cargo.visible = false
	ridden = false; v = 0.0; steer = 0.0; rpm = 0.0; slip = 0.0; hand = 0.0
	sound.horn(false)
	_lamp.off()

# ------------------------------------------------------------------ السواقة
## gas و brake من 0 لـ 1، و turn من -1 (شمال) لـ +1 (يمين)، و pull فرامل اليد
func drive(dt: float, gas: float, brake: float, turn: float, pull := 0.0) -> void:
	hand = pull if absf(v) > 0.5 else 0.0
	# الدركسون بيلحق الإصبع طوالي، ومع السرعة العالية أهدى شوية
	var fast := clampf(absf(v) / ROAD, 0.0, 1.0)
	var back := signf(turn) != signf(steer) or absf(turn) < absf(steer)
	if mend: _bend(dt, turn)
	steer = move_toward(steer, turn, dt * (lerpf(16.0, 12.0, fast) * (GraphicsSettings.steer_k() if steer == 0.0 else 1.0) if back else lerpf(13.0, 8.0, fast) * GraphicsSettings.steer_k()))
	_brake = brake
	_speed(dt, gas, brake)
	var geo := v / base * tan(steer * lerpf(STEER_SLOW, STEER_FAST, smoothstep(0.0, 0.8, fast)))
	var grip := TURN_G * turn_k / maxf(absf(v), 1.0) * absf(steer) * lerpf(1.0, 1.75, hand) * (lerpf(1.0, BITE, smoothstep(8.0, 20.0, absf(v))) if mend else 1.0)
	_omega = -clampf(geo * lerpf(1.0, 1.5, hand), -grip, grip)
	_slide(dt)
	# خطوات صغيرة عشان ما ينط فوق حيطة رفيعة في فريم واحد
	var n := maxi(1, ceili(absf(v) * dt / STEP))
	_gather(dt)
	for i in n: _move(dt / n)
	_scatter_goats(dt)
	_settle(dt)
	_animate(dt)
	_effects(dt)

## لفّة العربية في السرعة: كانت بتاخد قوس كبير (50 متر على 90 كم/س). المسكة بتزيد مع السرعة (BITE)، وكل ما تمسك اللفّة
## العربية بتهدّي براها لحدي سرعة الناصية، زي زول بيرفع رجلو. الضغطة الخفيفة ما بتهدّيها. القياس: moto_test
const BITE := 1.55
const CORNER := 16.0              # م/ث ≈ 58 كم/س: تحتها ما في تهدية
const SCRUB := 15.0               # م/ث²
var _held := 0.0
func _bend(dt: float, turn: float) -> void:
	_held = move_toward(_held, 1.0 if absf(turn) > 0.55 else 0.0, dt * (2.8 if absf(turn) > 0.55 else 6.0))
	if v > CORNER: v = maxf(CORNER, v - SCRUB * smoothstep(0.35, 1.0, _held) * absf(steer) * dt)

## الإبل القريبة بس: نحسبها مرة في الفريم، ما مع كل خطوة
func _gather(dt: float) -> void:
	_close.clear()
	var reach := 8.0 + absf(v) * dt
	for c in herd.camels: if absf(c.position.x - position.x) < reach and absf(c.position.z - position.z) < reach: _close.append(c)

## العجل ما بيمشي وين وشّو بالظبط: في اللفّة بيزحلق شوية، ومع فرامل اليد كتير
func _slide(dt: float) -> void:
	var hold: float = lerpf(GRIP["dirt"], GRIP["road"], 1.0 if limit >= ROAD * 0.95 else 0.35)
	hold = lerpf(hold, GRIP["wet"], WorldClock.wet * 0.7)
	hold = lerpf(hold, GRIP["hand"], hand)
	slip = clampf((slip - _omega * dt) * exp(-hold * dt), -0.75, 0.75) if absf(v) > 1.0 else 0.0
	if v > 0.0: v = maxf(0.0, v - (absf(sin(slip)) * 7.0 + hand * 5.5) * Pace.K * dt)

func _speed(dt: float, gas: float, brake: float) -> void:
	var here := _limit()
	# طلعت من الشارع: مهلة قصيرة، وبعدها بيهدا بالراحة
	_road_t = 0.0 if here >= limit else _road_t + dt
	if here > limit: limit = move_toward(limit, here, dt * 25.0 * Pace.K)
	elif _road_t > 0.35: limit = move_toward(limit, here, dt * 14.0 * Pace.K)
	_dusty = lerpf(_dusty, 0.7 if here >= ROAD else 1.0, minf(1.0, dt * 3.0))
	var top := limit if high else minf(limit, LOW_MAX)
	var want := top * gas
	_shift_t = maxf(0.0, _shift_t - dt)
	_gas = 0.0 if _shift_t > 0.0 else gas
	if brake > 0.05:
		if v > 0.05:
			v = maxf(0.0, v - BRAKE * brake * dt); _back_t = 0.0
		else:                       # واقف وماسك الفرامل: بعد شوية بيرجع ورا
			_back_t += dt
			if _back_t > 0.35: v = move_toward(v, -rev * brake, dt * rev * 1.1)
	elif v < 0.0:                   # لسه راجع لورا: البنزين بيوقّفو بسرعة عشان يمشي لقدام (في المرجع البنزين ما كان بيعمل حاجة)
		v = move_toward(v, 0.0, dt * (4.0 + (ACCEL_START * gas if mend else 0.0))); _back_t = 0.0
	elif v < want:
		_back_t = 0.0
		if _shift_t <= 0.0:
			var a := lerpf(ACCEL_START, ACCEL_TOP, clampf(v / ROAD, 0.0, 1.0)) * (1.0 if high else 0.8)
			a -= maxf(0.0, _slope) * 5.0          # الطلعة بتبطّئو
			v = minf(want, v + maxf(a, 0.4) * clampf((want - v) / 1.5, 0.15, 1.0) * dt)
	else:
		_back_t = 0.0
		v = maxf(want, v - (DRAG if v > top + 0.2 else COAST) * dt)
	_gearbox(dt)

func _gearbox(dt: float) -> void:
	var wheel_rpm := absf(v) / (TAU * wheel_r) * 60.0
	var r: float = wheel_rpm * GEARS[gear] * final
	var last := GEARS.size() - 1 if high else 2
	if _shift_t <= 0.0:
		# بنزين خفيف = بيغيّر بدري
		if r > lerpf(5600.0, UP_RPM, _gas) and gear < last: gear += 1; _shift_t = 0.16
		elif gear > 0 and (r < DOWN_RPM * 0.8 or gear > last): gear -= 1; _shift_t = 0.10
	var clutch := IDLE_RPM + _gas * 1900.0 if absf(v) < 4.0 else IDLE_RPM
	rpm = lerpf(rpm, maxf(r, clutch), 1.0 - exp(-dt * 12.0))

## الخطوة بتتقبل بس لو المركبة طلعت فاضية من الناحية التانية. لو ما لقت محل، بتقيف في مكانها القبل الخبطة: ما بتنط لمكان تاني أبداً.
func _move(dt: float) -> void:
	var p0 := position
	var h0 := _h
	var step := v * dt
	_h += _omega * dt + clampf(_swing, -SWING * dt, SWING * dt)
	_swing = 0.0; _touch += dt
	position += Vector3(sin(_h + slip), 0, cos(_h + slip)) * step
	var hit: Array = []
	if not _solve(hit):
		if _free_at(p0, h0):
			_h = h0; position = p0 + Vector3(sin(_h + slip), 0, cos(_h + slip)) * step
			if not _solve([]): position = p0
		elif hit.is_empty(): position = p0
	var moved := position - p0
	moved.y = 0.0
	position = p0 + moved.limit_length(absf(step) + EASE * dt)
	if not hit.is_empty(): _bump(hit, dt)
	position = WorldData.clamp_play(position)

## يطلّع المركبة من أي حاجة لمستها. hit بياخد [اتجاه الدفعة، مكانها على طول المركبة]. بيرجّع: بقت فاضية؟
func _solve(hit: Array) -> bool:
	var f := Vector3(sin(_h), 0, cos(_h))
	for k in 4:
		var any := false
		for i in probes.size():
			var s: float = probes[i if v >= 0.0 else probes.size() - 1 - i]
			var p := position + f * s
			var q := _push(p)
			var d := Vector3(q.x - p.x, 0, q.z - p.z)
			if d.length_squared() < 1e-6: continue
			position += d; any = true
			if k == 0: hit.append([d.normalized(), s])
		if not any: return true
	return false

func _free_at(p: Vector3, h: float) -> bool:
	var f := Vector3(sin(h), 0, cos(h))
	for s: float in probes: if _push(p + f * s).distance_squared_to(p + f * s) > 4e-4: return false
	return true

## الخبطة بتاخد من السرعة حسب زاويتها: بالجنب بينزلق، وفي النص بيقيف. والمركبة بتلف مع الحيطة بالراحة عشان ما تعلق فيها
func _bump(hit: Array, dt: float) -> void:
	var f := Vector3(sin(_h), 0, cos(_h))
	var fresh := _touch > 0.25
	for e: Array in hit:
		var nrm: Vector3 = e[0]
		var into := -nrm.dot(f) * signf(v)
		if into <= 0.0: continue
		var was := absf(v)
		v *= 1.0 - into * into * (1.0 if fresh else minf(1.0, dt * 14.0))
		if fresh and into > 0.85 and was > 4.0: v = -minf(1.2, was * 0.1) * signf(v)
		if was - absf(v) > 5.0:
			hits += 1
			shake = clampf(was / 20.0, 0.3, 1.0)
			sound.crash(was / 18.0)
		# لقدام الوش بيبعد من الحيطة، ولورا الضهر هو البيبعد
		if float(e[1]) * v > 0.0: _swing -= signf(v) * nrm.cross(f).y * (1.0 - into * 0.6) * SWING * dt * 2.0 * clampf(was / 6.0, 0.15, 1.0)
		_touch = 0.0

## الحيطان والشجر، ومعاهم الإبل
func _push(p: Vector3) -> Vector3:
	if traffic: p = traffic.push(p, rad)
	p = Collision.collide_wide(p, rad)
	for o in fleet: if o != self: p = o.shove(p, rad)
	for c in _close:
		var dx := p.x - c.position.x
		var dz := p.z - c.position.z
		var mn := rad + 0.95 * c.scale.x
		var d2 := dx * dx + dz * dz
		if d2 < mn * mn and d2 > 1e-6:
			var k := (mn - sqrt(d2)) / sqrt(d2)
			p.x += dx * k; p.z += dz * k
	return p

## كم متر من النقطة دي لحدي جسمو
func gap(p: Vector3) -> float: return maxf(0.0, Vector2(p.x - position.x, p.z - position.z).length() - 0.4)

## يبعد نقطة من جسمو (الراعي ما بيمشي جوه الموتر الواقف)
func shove(p: Vector3, r: float) -> Vector3:
	var d := Vector2(p.x - position.x, p.z - position.z)
	var mn := 0.35 + r
	if d.length() > mn or d.length() < 0.01: return p
	d = d.normalized() * mn
	return Vector3(position.x + d.x, p.y, position.z + d.y)

## الغنم بتجري من قدام الموتر
func _scatter_goats(dt: float) -> void:
	if absf(v) < 1.5: return
	var see := 7.0 + maxf(0.0, absf(v) - 20.0) * 0.3
	for g in herd.goats:
		var n: Node3D = g["node"]
		var d := Vector3(n.position.x - position.x, 0, n.position.z - position.z)
		if absf(d.x) > see or absf(d.z) > see: continue
		var ahead := d.dot(forward())
		var out := d - forward() * ahead
		if ahead < -1.0 or out.length() > 2.6: continue
		out = out.normalized() if out.length() > 0.05 else forward().cross(Vector3.UP)
		n.position += out * dt * (4.0 + absf(v) * 0.35)
		n.rotation.y = atan2(out.x, out.z)

## الارتفاع والميل من الأرض تحت العجلتين
func _settle(dt: float) -> void:
	var f := Vector3(sin(_h), 0, cos(_h))
	var a := WorldData.get_height(position.x + f.x * 0.64, position.z + f.z * 0.64)
	var b := WorldData.get_height(position.x - f.x * 0.64, position.z - f.z * 0.64)
	var k := 1.0 if dt >= 1.0 else 1.0 - exp(-dt * 14.0)
	_slope = lerpf(_slope, (a - b) / WHEELBASE, k)
	position.y = (a + b) * 0.5
	var want := -deg_to_rad(7.0)           # واقف على الركيزة: مايل شمال
	if ridden: want = clampf(atan(-v * _omega / 9.81), -LEAN_MAX, LEAN_MAX)
	_lean = want if dt >= 1.0 else lerpf(_lean, want, 1.0 - exp(-dt * 7.0))
	basis = Basis(Vector3.UP, _h) * Basis(Vector3.RIGHT, -atan(_slope)) * Basis(Vector3.BACK, _lean)

func _animate(dt: float) -> void:
	_spin = fmod(_spin + v * dt / wheel_r, TAU)
	shake = maxf(0.0, shake - dt * 2.5)
	bar = -steer * lerpf(STEER_SLOW, STEER_FAST, clampf(absf(v) / 14.0, 0.0, 1.0))
	for s: Array in _steers: (s[0] as Node3D).transform.basis = (s[1] as Basis) * Basis(Vector3.UP, bar)
	for w: Array in _wheels: (w[0] as Node3D).transform.basis = (w[1] as Basis) * Basis(Vector3.RIGHT, _spin)
	for s in _stands: s.rotation.x = lerpf(s.rotation.x, PI * 0.45 if ridden else 0.0, minf(1.0, dt * 8.0))
	_stick.visible = ridden and has_stick

func _effects(dt: float) -> void:
	var back := position - forward() * rear
	var k := maxf(smoothstep(2.5, 11.0, absf(v)) * _dusty, minf(1.0, absf(slip) * 3.2))
	if ridden and _gas > 0.5 and v < 5.0 and v > 0.3: k = maxf(k, 0.45 * _dusty)      # لفّة العجلة في البداية
	k *= 1.0 - WorldClock.wet                  # الأرض المبلولة ما بتغبّر
	_dust.feed(dt, back + Vector3(0, 0.12, 0), k)
	var puff := 0.0
	if ridden: puff = lerpf(0.6, 1.0, _gas) * (1.0 - smoothstep(9.0, 22.0, absf(v)) * 0.75)
	_smoke.feed(dt, _tip.global_position if _tip.is_inside_tree() else position, puff)
	if ridden: _lamp.step(position, _h, _brake)
	var s := skid()
	if marks == null and s > 0.12: marks = SkidMarks.new(track_w); add_child(marks)
	if marks: marks.feed(dt, _tyres(), s, _here_tar())
	sound.step(dt, ridden, rpm * tone, _gas, v)
	sound.skid(dt, s, _here_tar())

# ---- علامات العجل وصوت الزحلقة (skid_marks.gd)
var marks: SkidMarks
var track_w := 0.10
func _here_tar() -> bool: return limit >= ROAD * 0.95
## قوة الزحلقة 0..1: زاحف بالجنب، فرامل يد، أو فرملة من سرعة عالية
func skid() -> float:
	if not ridden or v < 2.5: return 0.0
	var side := smoothstep(0.17, 0.42, absf(slip)) * smoothstep(3.0, 9.0, v)
	var stop := maxf(smoothstep(15.0, 27.0, v) * _brake * 0.85, smoothstep(3.0, 9.0, v) * hand)
	return maxf(side, stop) * (1.0 - 0.6 * WorldClock.wet)
## مكان العجلة الورا على الأرض
func _tyres() -> Array[Vector3]:
	var p := position - forward() * WHEELBASE * 0.5
	return [Vector3(p.x, WorldData.get_height(p.x, p.z), p.z)]

## واقف وما في زول راكبو: الركيزة تنزل والدخان يخلص
func idle(dt: float) -> void:
	if _lean > -deg_to_rad(6.9) or sound._gain > 0.0 or _dust.visible or _smoke.visible:
		_gas = 0.0; steer = 0.0; _omega = 0.0
		_settle(dt); _animate(dt); _effects(dt)

func seat_position() -> Vector3: return _seat.global_position
