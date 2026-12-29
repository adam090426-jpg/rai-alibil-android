class_name CarPhysics
extends RefCounted
## نموذج القيادة الجديد لعربية اللاعب (المرحلة 2، الجزء A). النموذج القديم في motorbike.gd و car.gd زي ما هو، وده بيشتغل بس لو car.phys فيهو قيمة.
## العربية جسم ليهو وزن: سرعة لقدام (vx)، وسرعة بالجنب (vy)، ولفّة (r). العجل القدّام والورا كل واحد بيمسك الأرض قدر وزنو ونوع الأرض.
##   سرعة واطية ورجوع لورا: اللفّة حوالين محور العجل الورا بالظبط (نموذج الدراجة الهندسي).
##   فوق كدا: قوى العجل هي البتلف العربية، فلو طلبت أكتر من المسكة بتزحف.
## التعليق: 4 زمبركات. الوش بينزل في الفرامل، والجسم بيميل في اللفّة، والعجل بيتبع المطبات.
## الاتجاهات: x شمال، z قدام، واللفّة الموجبة شمال (زي heading). كل القوى مقسومة على الوزن (م/ث²).
## ما بيستعمل محرك فيزيا ولا إضافات. الحيطان والناس بنفس الفحص القديم (car._move).

const G := 9.81
const H := 1.0 / 120.0            # أطول خطوة حساب: النتيجة واحدة في 30 و 60 فريم
const SHAPE := 1.4                # شكل منحنى العجل: بيوصل القمة، وبعدها بينزل شوية (الزحلقة)
const PEAK := 2.08                # tan(π/2 ÷ SHAPE)
const TRACK_X := 0.72             # نص المسافة بين العجل الشمال واليمين

## لكل عربية أرقامها. mass كيلو، power واط (فيها زيادة السرعة بتاعة اللعبة)، launch أقوى دفعة، top أقصى سرعة م/ث،
## cg مكان نص الوزن من نص العربية، tall ارتفاعو، lock أقصى لفّة للعجل، front/rear مسكة العجل، brake أقوى فرملة، bias نصيب الفرامل القدّام،
## awd نصيب العجل القدّام من الدفع، hz/damp الزمبركات، arb مانع الميلان، yaw تقل اللفّة، sand غرزها في الرملة، off سرعتها برّه الشوارع، hold مساعد الثبات
const SETS := {
	"cruiser": {"mass": 2450.0, "power": 285000.0, "launch": 6.6, "air": 0.00062, "top": 55.0, "cg": 0.06, "tall": 0.62, "lock": 34.0, "front": 0.98, "rear": 1.05,
		"brake": 12.5, "bias": 0.62, "awd": 0.40, "hz": 1.45, "damp": 0.55, "arb": 62.0, "yaw": 1.08, "sand": 1.0, "off": 1.0, "hold": 7.0, "rev": 8.2},
	"buffalo": {"mass": 2250.0, "power": 225000.0, "launch": 6.9, "air": 0.00072, "top": 49.0, "cg": 0.22, "tall": 0.66, "lock": 33.0, "front": 0.97, "rear": 0.99,
		"brake": 11.0, "bias": 0.68, "awd": 0.32, "hz": 1.75, "damp": 0.46, "arb": 52.0, "yaw": 1.12, "sand": 0.72, "off": 1.08, "hold": 5.0, "rev": 7.4}}

## grip المسكة، peak زاوية العجل العندها أقوى مسكة (درجة)، drag مقاومة الأرض م/ث²، wet المسكة لو مبلولة، bump خشونة بالمتر
const GROUND := {
	"road": {"grip": 1.45, "peak": 8.0, "drag": 0.15, "wet": 0.80, "bump": 0.0},
	"dirt": {"grip": 1.10, "peak": 11.0, "drag": 0.35, "wet": 0.68, "bump": 0.010},
	"open": {"grip": 0.96, "peak": 13.0, "drag": 0.70, "wet": 0.62, "bump": 0.018},
	"sand": {"grip": 0.74, "peak": 17.0, "drag": 2.40, "wet": 1.0, "bump": 0.012}}

var car: Car
var s: Dictionary
var front := 0.0                  # بُعد المحور القدّام من نص الوزن
var back := 0.0                   # بُعد المحور الورا من نص الوزن
var vx := 0.0
var vy := 0.0
var r := 0.0
var wheel := 0.0                  # زاوية العجل القدّام (موجب شمال)
var surface := "road"
var grip := 1.45
var peak := 0.14
var drag := 0.15
var bump := 0.0
var tail := 0.0                   # زحف المحور الورا، بالراديان
var load_f := 0.0                 # الوزن على كل محور
var load_r := 0.0
var air := false                  # الأربع عجلات طايرة
var _gas := 0.0
var _brk := 0.0
var _pull := 0.0
var _push := 0.0                  # دفع المكنة بعد التنعيم
var _wrote := 0.0
var _down_t := 0.0
var _dist := 0.0
# التعليق
var _y := 0.0; var _yv := 0.0
var _p := 0.0; var _pv := 0.0     # الوش: موجب = لفوق
var _q := 0.0; var _qv := 0.0     # الجنب: موجب = الشمال فوق
var _g := [0.0, 0.0, 0.0, 0.0]    # الأرض تحت كل عجلة: قدام شمال، قدام يمين، ورا شمال، ورا يمين
var drop := Vector4.ZERO          # العجل نازل/طالع من الجسم
var _ax := 0.0
var _ay := 0.0
var calm := true                  # الزمبركات وقفت

func _init(c: Car) -> void:
	car = c; s = SETS[c.kind]
	front = float(c.q["f"]) - float(s["cg"])
	back = float(s["cg"]) - float(c.q["b"])
	reset()

func reset() -> void:
	vx = 0.0; vy = 0.0; r = 0.0; wheel = 0.0; tail = 0.0; _wrote = 0.0
	_gas = 0.0; _brk = 0.0; _pull = 0.0; _push = 0.0; _down_t = 0.0; _ax = 0.0; _ay = 0.0
	load_f = G * back / car.base; load_r = G * front / car.base
	_ground(0.0, true)

# ------------------------------------------------------------------ الفريم
func drive(dt: float, gas: float, brake: float, turn: float, pull: float) -> void:
	if car.v != _wrote: vx = car.v                # زول تاني غيّر السرعة (بداية، نزول، فحص)
	var fast := clampf(absf(vx) / 45.0, 0.0, 1.0)
	var home := signf(turn) != signf(car.steer) or absf(turn) < absf(car.steer)
	car.steer = move_toward(car.steer, turn, dt * (lerpf(14.0, 9.0, fast) if home else lerpf(12.0, 6.5, fast)))
	car.hand = pull if absf(vx) > 0.5 else 0.0
	_ground(dt)
	var top := _top(dt)
	car._shift_t = maxf(0.0, car._shift_t - dt)
	car._gas = 0.0 if car._shift_t > 0.0 else gas
	car._brake = brake
	car._gather(dt)
	var n := maxi(1, ceili(dt / H - 0.01))
	var h := dt / n
	# الحيطان بتتفحّص كل ربع متر، ما مع كل خطوة حساب (الفحص أغلى من الحساب)
	var owed := 0.0
	for i in n:
		_step(h, gas, brake, pull, top)
		owed += h
		if i == n - 1 or Vector2(vx, vy).length() * (owed + h) > Motorbike.STEP: _travel(owed); owed = 0.0
	_dist += absf(vx) * dt
	car.v = vx; _wrote = vx
	car.slip = tail; car._omega = r
	car._gearbox(dt)
	car._scatter_goats(dt)
	settle(dt)
	car._animate(dt)
	car._effects(dt)

## نوع الأرض ومسكتها. بتتغيّر في ربع ثانية، ما في خط
func _ground(dt: float, now := false) -> void:
	var l := Motorbike.ground_limit(car.position.x, car.position.z)
	surface = "road" if l >= Motorbike.ROAD else ("sand" if l == Motorbike.SAND else ("open" if l == Motorbike.OPEN else "dirt"))
	car._here = car.cap(l)
	var e: Dictionary = GROUND[surface]
	var k := 1.0 if now else 1.0 - exp(-dt * 9.0)
	grip = lerpf(grip, float(e["grip"]) * lerpf(1.0, e["wet"], WorldClock.wet), k)
	peak = lerpf(peak, deg_to_rad(e["peak"]), k)
	drag = lerpf(drag, float(e["drag"]) * (float(s["sand"]) if surface == "sand" else 1.0), k)
	bump = lerpf(bump, e["bump"], k)

## أقصى سرعة هنا: حد الشارع القديم، مع حد العربية نفسها. لو طلعت من الشارع، بعد مهلة قصيرة
func _top(dt: float) -> float:
	var here := car._here * (float(s["off"]) if surface in ["open", "sand"] else 1.0)
	_down_t = 0.0 if here >= car.limit else _down_t + dt
	if here > car.limit: car.limit = move_toward(car.limit, here, dt * 41.0)
	elif _down_t > 0.35: car.limit = move_toward(car.limit, here, dt * 23.0)
	car._dusty = lerpf(car._dusty, 0.7 if surface == "road" else 1.0, minf(1.0, dt * 3.0))
	var top := minf(car.limit, s["top"])
	return top if car.high else minf(top, Motorbike.LOW_MAX)

# ------------------------------------------------------------------ القوى
## منحنى العجل: من -1 لـ 1. بيزيد مع الزاوية لحدي القمة، وبعدها بينزل شوية
func _tyre(a: float) -> float: return sin(SHAPE * atan(a * PEAK / peak))

func _step(h: float, gas: float, brake: float, pull: float, top: float) -> void:
	# الرجل ما بتدوس في لحظة: البنزين ربع ثانية، والفرامل أسرع
	_gas = move_toward(_gas, gas, h * (4.5 if gas > _gas else 9.0))
	_brk = move_toward(_brk, brake, h * (6.5 if brake > _brk else 12.0))
	_pull = move_toward(_pull, pull, h * 8.0)
	var speed := Vector2(vx, vy).length()
	_steer(h, speed)
	# ---- لقدام ولورا
	var want := 0.0                                # دفع المكنة
	var stop := 0.0                                # الفرامل (دايماً عكس الحركة)
	var low := 1.0 if car.high else 1.25
	if brake > 0.05 and vx <= 0.01:                # واقف وماسك الفرامل: بعد شوية بيرجع ورا
		car._back_t += h
		if car._back_t > 0.35: want = -3.6 * _brk * clampf((vx + float(s["rev"]) * brake) / 1.0, 0.0, 1.0)
	else:
		if brake <= 0.05: car._back_t = 0.0
		if vx < -0.3 and gas > 0.05: stop = 0.7 * _gas; want = _gas * float(s["launch"]) * 0.6
		elif gas > 0.02:
			var pw: float = float(s["power"]) / float(s["mass"])
			want = _gas * minf(float(s["launch"]) * low, pw / maxf(vx, 1.0)) * clampf((top * gas - vx) / 1.5, 0.0, 1.0)
			if car._shift_t > 0.0: want *= 0.15
		stop = maxf(stop, _brk)
	stop *= lerpf(0.5, 1.0, clampf(absf(vx) / 2.5, 0.0, 1.0))       # آخر الوقفة ناعمة
	_push = lerpf(_push, want, 1.0 - exp(-h * 22.0))
	var hold_f := grip * float(s["front"]) * load_f
	var hold_r := grip * float(s["rear"]) * load_r
	var awd: float = s["awd"] if car.high else 0.5
	var way := clampf(vx / 0.4, -1.0, 1.0)
	var fxf := _push * awd - way * stop * float(s["brake"]) * float(s["bias"])
	var fxr := _push * (1.0 - awd) - way * stop * float(s["brake"]) * (1.0 - float(s["bias"]))
	# العجل ما بيتقفل ولا بيلف فاضي كتير (زي ABS)، ووسط اللفّة بيخلّي مسكة للجنب
	var bend := absf(car.steer)
	fxf = clampf(fxf, -hold_f * lerpf(0.94, 0.70, bend), hold_f * lerpf(0.94, 0.70, bend))
	fxr = clampf(fxr, -hold_r * lerpf(0.88, 0.34, bend), hold_r * lerpf(0.88, 0.60, bend))
	if _pull > 0.0: fxr = lerpf(fxr, -way * hold_r * 0.62, _pull)
	# ---- بالجنب
	var live := smoothstep(2.0, 5.0, speed)        # 0 = لفّة هندسية حوالين المحور الورا، 1 = قوى العجل
	if vx < 0.0: live *= smoothstep(1.0, 3.0, absf(vy - r * back))
	var sx := maxf(absf(vx), 3.0)
	var dir := 1.0 if vx >= 0.0 else -1.0
	tail = atan2(vy - back * r, sx)
	var fyf := -_tyre(atan2(vy + front * r, sx) - wheel * dir) * sqrt(maxf(0.0, hold_f * hold_f - fxf * fxf))
	var fyr := -_tyre(tail) * sqrt(maxf(0.0, hold_r * hold_r - fxr * fxr)) * lerpf(1.0, 0.62, _pull)
	if car._touch < 0.12: fyf *= 0.3; fyr *= 0.3      # حاكّة في حيطة: بتمشي معاها، والعجل بيزحف
	var cw := cos(wheel); var sw := sin(wheel)
	var ax := fxf * cw + fxr - fyf * sw * live
	var ay := fyf * cw + fyr + fxf * sw
	# الهوا والأرض والمكنة بيبطّئوها، ولو أسرع من المكان بتهدا بالراحة
	var slow := drag + float(s["air"]) * vx * vx + (1.5 if gas <= 0.02 and stop <= 0.0 else 0.0)
	if vx > top + 0.3: slow += minf(5.5, (vx - top) * 0.45)
	if air: slow = 0.0
	ax -= way * slow
	# الطلعة والنزلة والميلان
	var gx := -G * sin(_p_ground()); var gy := -G * sin(_q_ground())
	if not air: ax += gx; ay += gy
	_ax = ax; _ay = ay * live + (1.0 - live) * r * vx
	var was := vx
	vx += (ax + r * vy * live) * h
	# واقفة وما في زول دايس: ما بتتدحرج براها
	if gas <= 0.02 and absf(_push) < 0.05 and (absf(vx) < 0.12 or was * vx <= 0.0): vx = 0.0; _ax = 0.0
	elif stop > 0.0 and gas <= 0.02 and was * vx < 0.0: vx = 0.0
	vy += (ay - r * vx) * h
	r += (front * (fyf * cw + fxf * sw) - back * fyr) / (front * back * float(s["yaw"])) * h
	# مساعد الثبات: لو لفّت أكتر من البيطلبو الدركسون أو البتقدر عليهو الأرض، بيرجّعها بالراحة. وفرامل اليد بتوقّفو
	var most := _spare() * 1.04 * G / maxf(absf(vx), 3.0)
	var ask := clampf(vx * tan(wheel) / car.base, -most, most)
	if absf(r) > absf(ask) or r * ask < 0.0: r = lerpf(r, ask, 1.0 - exp(-float(s["hold"]) * (1.0 - _pull * 0.95) * smoothstep(3.0, 12.0, absf(vx)) * (1.0 + absf(vx) / 30.0) * h))
	if live < 1.0:
		var geo := vx * tan(wheel) / car.base
		var lim := grip * G * 0.95 / maxf(absf(vx), 0.5)
		geo = clampf(geo, -lim, lim)
		var k := 1.0 - live
		r = lerpf(r, geo, k); vy = lerpf(vy, geo * back, k)

## العجل القدّام: كل ما تسرع، نفس الضغطة بتلفو أقل، لحدي أقوى مسكة في الأرض دي
func _steer(h: float, speed: float) -> void:
	var lock := deg_to_rad(s["lock"])
	var fit := minf(lock, atan(car.base * _spare() * G / maxf(vx * vx, 1.0)) + peak * 0.35)
	var to := -car.steer * fit
	# الضهر زحف: العجل القدّام بيبصّ مع اتجاه الحركة، زي السواق الشاطر
	if vx > 4.0:
		var over := absf(tail) - peak
		if over > 0.0: to += signf(tail) * over * 0.8
	to = clampf(to, -lock, lock)
	wheel = move_toward(wheel, to, h * maxf(fit, 0.08) * lerpf(9.0, 5.5, clampf(speed / 40.0, 0.0, 1.0)))

## المسكة الفاضلة للّف: الفرامل بتاخد نصيبها، عشان كدا الفرملة وسط اللفّة بتوسّعها
func _spare() -> float: return grip * 0.90 * lerpf(1.0, 0.62, _brk)

# ------------------------------------------------------------------ الحركة والخبط
## بنفس فحص الحيطان القديم: خطوات أقل من ربع متر، ومن غير نطّ
func _travel(h: float) -> void:
	var n := maxi(1, ceili(Vector2(vx, vy).length() * h / Motorbike.STEP))
	for i in n:
		var side := vy - r * float(s["cg"])          # السرعة عند نص المجسم
		var sp := Vector2(vx, side).length()
		var dir := 1.0 if vx >= 0.0 else -1.0
		car.v = sp * dir
		car.slip = atan2(side * dir, vx * dir) if sp > 0.01 else 0.0
		car._omega = r
		var p0 := car.position
		car._move(h / n)
		# لامس حاجة وما اتحرّك: السرعة ما تفضل مكتوبة وهو واقف
		if car._touch == 0.0 and Vector2(car.position.x - p0.x, car.position.z - p0.z).length() < sp * h / n * 0.25: vx *= 0.6; vy *= 0.6

## الخبطة: السرعة الداخلة في الحيطة بتروح، والماشية معاها بتفضل. hit: [اتجاه الدفعة، مكانها على طول العربية]
func bumped(hit: Array, dt: float) -> void:
	var f := Vector3(sin(car._h), 0, cos(car._h))
	var l := Vector3(f.z, 0, -f.x)
	var fresh := car._touch > 0.25
	for e: Array in hit:
		var nrm: Vector3 = e[0]
		var vel := f * vx + l * vy
		var into := -vel.dot(nrm)
		if into <= 0.0: continue
		vel += nrm * into * (1.12 if fresh and into > 4.0 else 1.0)
		var along := vel - nrm * vel.dot(nrm)
		vel -= along.normalized() * minf(along.length(), into * 0.12)       # حكّة الحيطة
		vx = vel.dot(f); vy = vel.dot(l)
		if into > 5.0:
			car.hits += 1
			car.shake = clampf(into / 18.0, 0.25, 1.0)
			car.sound.crash(into / 16.0)
			_pv -= into * 0.05 * signf(float(e[1]))
		r *= 0.6
		# الوش بيلف مع الحيطة بالراحة عشان ما يعلق فيها
		var sq := clampf(into / maxf(vel.length() + into, 0.1), 0.0, 1.0)
		if float(e[1]) * (vx if absf(vx) > 0.1 else car.v) > 0.0: car._swing -= signf(car.v) * nrm.cross(f).y * (1.0 - sq * 0.6) * Motorbike.SWING * dt * 2.0 * clampf(into + absf(vx), 0.9, 6.0) / 6.0
		car._touch = 0.0

# ------------------------------------------------------------------ التعليق
func _p_ground() -> float: return atan((_g[0] + _g[1] - _g[2] - _g[3]) * 0.5 / car.base)
func _q_ground() -> float: return atan((_g[0] + _g[2] - _g[1] - _g[3]) * 0.5 / (TRACK_X * 2.0))

func _sample() -> Array:
	var f := Vector3(sin(car._h), 0, cos(car._h))
	var l := Vector3(f.z, 0, -f.x) * TRACK_X
	var a := car.position + f * float(car.q["f"])
	var b := car.position + f * float(car.q["b"])
	var out := [WorldData.get_height(a.x + l.x, a.z + l.z), WorldData.get_height(a.x - l.x, a.z - l.z), WorldData.get_height(b.x + l.x, b.z + l.z), WorldData.get_height(b.x - l.x, b.z - l.z)]
	# خشونة الأرض: صغيرة، وبتختفي لما تقيف
	if bump > 0.001 and absf(vx) > 0.5:
		var k := bump * minf(1.0, absf(vx) / 6.0)
		for i in 4:
			var d := _dist - (car.base if i > 1 else 0.0) + (i % 2) * 7.3
			out[i] += k * (sin(d * 1.9) * 0.6 + sin(d * 3.7 + 1.1) * 0.4)
	return out

## الجسم على زمبركاتو. dt ≥ 1 = ختّها على الأرض طوالي
func settle(dt: float) -> void:
	var to := _sample()
	# اتنقلت لمكان تاني (بداية، حدود الخريطة): تتختّ على الأرض، ما تقع من فوق
	if dt >= 1.0 or absf(to[0] + to[3] - _g[0] - _g[3]) * 0.5 > 1.0 + absf(vx) * dt:
		_g = to
		_p = _p_ground(); _q = _q_ground(); _pv = 0.0; _qv = 0.0; _yv = 0.0
		_y = (to[0] + to[1] + to[2] + to[3]) * 0.25 + _mid() * _p
		drop = Vector4.ZERO; air = false; calm = true
		load_f = G * back / car.base; load_r = G * front / car.base
		_pose(); return
	var w := TAU * float(s["hz"])
	var k := w * w * 0.25
	var c := 2.0 * float(s["damp"]) * w * 0.25
	var ky := front * back
	var kx := 0.52
	var n := maxi(1, ceili(dt / H - 0.01))
	var h := dt / n
	var rate := []; for i in 4: rate.append(clampf((to[i] - _g[i]) / dt, -9.0, 9.0))
	var rest_f := G * back / car.base * 0.5
	var rest_r := G * front / car.base * 0.5
	var push_p := _ax * float(s["tall"]) / ky if not air else 0.0
	var push_q := _ay * float(s["tall"]) / kx if not air else 0.0
	var sf := 0.0; var sr := 0.0
	for j in n:
		var up := -G; var tp := push_p; var tq := push_q
		sf = 0.0; sr = 0.0
		var gq := 0.0
		for i in 4:
			_g[i] += rate[i] * h
			var z := front if i < 2 else -back
			var x := TRACK_X if i % 2 == 0 else -TRACK_X
			var gap: float = _g[i] - (_y + z * _p + x * _q)
			var f := maxf(0.0, (rest_f if i < 2 else rest_r) + k * gap + c * (rate[i] - (_yv + z * _pv + x * _qv)))
			f = minf(f, G * 1.6)
			up += f; tp += f * z / ky; tq += f * x / kx
			gq += _g[i] * (0.25 / x)
			if i < 2: sf += f
			else: sr += f
		air = sf + sr < 0.4
		if not air: tq += (gq - _q) * float(s["arb"]) / kx - (_qv) * 5.0
		_yv += up * h; _y += _yv * h
		_pv += tp * h; _p += _pv * h
		_qv += tq * h; _q += _qv * h
	_g = to
	# آخر الزمبرك: الجسم ما بينزل في الأرض
	var pg := _p_ground(); var qg := _q_ground()
	var floor_y: float = (to[0] + to[1] + to[2] + to[3]) * 0.25 + _mid() * pg
	if _y < floor_y - 0.17: _y = floor_y - 0.17; _yv = maxf(_yv, (rate[0] + rate[1] + rate[2] + rate[3]) * 0.25)
	if absf(_p - pg) > 0.2: _p = pg + signf(_p - pg) * 0.2; _pv *= 0.5
	if absf(_q - qg) > 0.16: _q = qg + signf(_q - qg) * 0.16; _qv *= 0.5
	load_f = lerpf(load_f, minf(sf, G * 1.3), 0.6); load_r = lerpf(load_r, minf(sr, G * 1.3), 0.6)
	for i in 4:
		var z := front if i < 2 else -back
		drop[i] = clampf(to[i] - (_y + z * _p + (TRACK_X if i % 2 == 0 else -TRACK_X) * _q), -0.13, 0.17)
	calm = absf(_yv) + absf(_pv) + absf(_qv) < 0.004 and absf(_y - floor_y) < 0.004
	_pose()

## نص الوزن قدام نص المحورين قدر شنو
func _mid() -> float: return (back - front) * 0.5

func _pose() -> void:
	car.position.y = _y - float(s["cg"]) * _p
	car.basis = Basis(Vector3.UP, car._h) * Basis(Vector3.RIGHT, -_p) * Basis(Vector3.BACK, _q)

## النازل من العربية: توقف مكانها والزمبركات تهدا
func rest(dt: float) -> void:
	vx = 0.0; vy = 0.0; r = 0.0; _wrote = 0.0; _ax = 0.0; _ay = 0.0; tail = 0.0; _push = 0.0
	settle(dt)
