class_name Car
extends Motorbike
## عربية اللاعب: اللاندكروزر الصالون والبوفالة أم صندوق. نفس سواقة الموتر بأرقام تانية.
## المجسم من art/vehicles/city/scripts/landcruiser.py (hero: كبينة فاضية من جوه عشان السواق يبان).

const SPECS := {
	"cruiser": {"name": "اللاندكروزر", "paint": "bda56f", "f": 1.38, "b": -1.35, "half": 2.42, "mid": 0.0, "seat": Vector3(0.36, 0.95, -0.08), "tip": Vector3(-0.60, 0.40, -2.3), "tail": Vector3(0, 0.98, -2.30), "cargo": Vector3(0.25, 0.70, -1.75)},
	"buffalo": {"name": "البوفالة", "paint": "f0eee8", "f": 1.50, "b": -1.68, "half": 2.72, "mid": -0.14, "seat": Vector3(0.36, 0.95, -0.18), "tip": Vector3(-0.60, 0.40, -2.6), "tail": Vector3(0, 0.66, -2.76), "cargo": Vector3(0.25, 0.86, -1.9)},
	# لوري التاجر (core/mango_run.gd): نفس مجسم عربات الشحن المليان، وأبطأ وأعرض. من برّه بس (ما ليهو مقصورة)
	"lorry": {"name": "لوري المانجو", "paint": "c23b2c", "f": 2.10, "b": -1.85, "half": 3.27, "mid": -0.28, "seat": Vector3(0.45, 1.36, 0.80), "tip": Vector3(-0.80, 0.50, -3.3), "tail": Vector3(0, 0.86, -3.58), "cargo": Vector3.ZERO,
		"mesh": "lorry_mango", "hw": 1.18, "r": 0.50, "pace": 0.55, "lamp": 1.26, "cam": Vector2(5.4, 1.5), "door": 1.95}}
const HALF_W := 0.92
const WHEEL := Vector3(0.36, 1.20, 0.44)      # مركز الدركسون
const PEDAL := Vector3(0.36, 0.62, 0.78)
## أسرع من الموتر في الخلا والرملة، وأبطأ في الأزقة
const OFF := 20.0 * Pace.K
const DEEP := 12.0 * Pace.K
const NARROW := 10.5 * Pace.K

var q: Dictionary
var hw := HALF_W
var _bodies: Array[MeshInstance3D] = []
var _up := 0.0                         # وش الشارع أعلى من الأرض حبة: المجسم بس بيطلع، والقيادة زي ما هي
var _roll := 0.0
var _nose := 0.0
var _was_v := 0.0
var _seat_at := Vector3.ZERO
## نموذج القيادة الجديد (car_physics.gd). null = السواقة الحالية. في المدينة لسه الحالية، والجديد في ساحة السواقة بس لحدي ما صاحب اللعبة يوافق
const NEW_MODEL := false
var phys: CarPhysics
var _here := 0.0
var cockpit: Cockpit              # بتتعمل أول مرة الكاميرا تدخل جوه

func _init(h: Herd, k: String) -> void:
	kind = k; q = SPECS[k]; mend = true
	super(h)
	use_physics(NEW_MODEL or DebugShot.args.has("newcar"))

func use_physics(on: bool) -> void:
	if on == (phys != null): return
	phys = CarPhysics.new(self) if on else null
	for b in _bodies: b.set_instance_shader_parameter("drop", Vector4.ZERO)
	_settle(1.0)

func drive(dt: float, gas: float, brake: float, turn: float, pull := 0.0) -> void:
	if phys: phys.drive(dt, gas, brake, turn, pull)
	else: super(dt, gas, brake, turn, pull)

func _bump(hit: Array, dt: float) -> void:
	if phys: phys.bumped(hit, dt)
	else: super(hit, dt)

func place(p: Vector2, ry: float) -> void:
	super(p, ry)
	if phys: phys.reset(); _settle(1.0)

func mount() -> void:
	super()
	if phys: phys.reset()

func dismount() -> void:
	super()
	if phys: phys.rest(0.001)

func _build() -> void:
	label = q["name"]; icon = "car"
	base = float(q["f"]) - float(q["b"]); wheel_r = q.get("r", 0.40); hw = q.get("hw", HALF_W); final = FINAL * wheel_r / WHEEL_R
	var m: float = q["mid"]
	probes = [m + float(q["half"]) - hw, m + 0.55, m - 0.55, m - float(q["half"]) + hw]
	rad = hw; rear = -float(q["b"]) + 0.3; rev = 5.0 * Pace.K; door = Vector2(q.get("door", 1.6), 0.15)
	cam_back = q.get("cam", Vector2(2.6, 0.35)).x; cam_up = q.get("cam", Vector2(2.6, 0.35)).y; tone = 0.6; turn_k = 0.92
	cargo_at = q["cargo"]
	for lod: String in ["hero", "near", "far"]:
		var b := MeshInstance3D.new()
		var shape: String = q.get("mesh", kind)
		b.mesh = load("res://assets/vehicles/traffic/city_%s_%s.res" % [shape, "near" if lod == "hero" and not has_inside() else lod])
		b.material_override = TrafficCar._body_mat(kind)
		b.set_instance_shader_parameter("paint", Color(str(q["paint"])))
		add_child(b); _bodies.append(b)
	for i in 4:
		var n := Node3D.new(); add_child(n)
		(grips if i < 2 else pegs).append(n)
		if i > 1: n.position = PEDAL + _shift() + Vector3(0.11 if i == 2 else -0.11, 0, 0)
	_seat = Node3D.new(); _seat.position = q["seat"]; add_child(_seat)
	_tip = Node3D.new(); _tip.position = q["tip"]; add_child(_tip)
	var few := Quality.tier == Quality.LOW
	_dust = MotoPuffs.new(22 if few else 32, {"life": 1.2, "size0": 0.8, "size1": 4.0, "rise": 1.0, "spread": 1.1, "tint": Color(0.95, 0.84, 0.68, 0.95)})
	_smoke = MotoPuffs.new(6 if few else 10, {"life": 1.0, "size0": 0.14, "size1": 0.95, "rise": 0.7, "spread": 0.08, "tint": Color(0.62, 0.61, 0.60, 0.7)})
	add_child(_dust); add_child(_smoke)
	_lamp = DayHeadlight.new(Vector3(0, q.get("lamp", 0.955), float(q["f"]) + 0.86), q["tail"], 0.55)
	add_child(_lamp)
	sound = MotoSound.new()
	add_child(sound)
	track_w = 0.21
	_hands()

## الكاميرا في مقعد السواق (player.gd). الشكل من برّه والسواقة ما بيتغيّروا
func has_inside() -> bool: return not q.has("mesh")

## المقعد بعيد كم من مقعد عربياتو (الدركسون والدواسات ماشين معاهو)
func _shift() -> Vector3: return Vector3(q["seat"]) - Vector3(0.36, 0.95, -0.08) if q.has("mesh") else Vector3.ZERO

func set_inside(on: bool) -> void:
	if not has_inside(): return
	if on == (cockpit != null and cockpit.visible): return
	if cockpit == null: cockpit = Cockpit.new(self); add_child(cockpit)
	cockpit.enter(on)
	_hands()

func lights_on() -> bool: return _lamp.visible

## زاوية اليدين. من جوه الدركسون بيلفّ أكتر (wheel_angle) وبيزحلق في يدينو، زي السواقة العادية، ويدو ما بتغطّي العدادات
func _hand_angle() -> float: return clampf(bar * 1.6, -0.45, 0.45) if cockpit and cockpit.visible else clampf(bar * 1.6, -0.7, 0.7)
func wheel_angle() -> float: return clampf(bar * 5.0, -2.1, 2.1)

## اليدين ماسكات الدركسون وبيلفّو معاهو
func _hands() -> void:
	var ax := Vector3(0, 0.51, -0.86)
	var up := Vector3.RIGHT.cross(ax).normalized()
	for i in 2:
		var a := (0.25 if i == 0 else PI - 0.25) - _hand_angle()
		grips[i].position = WHEEL + _shift() + (Vector3.RIGHT * cos(a) + up * sin(a)) * 0.185

func set_paint(_path: String) -> void: pass

func _tyres() -> Array[Vector3]:
	var f := forward()
	var s := Vector3(f.z, 0, -f.x) * 0.72
	var b := position + f * float(q["b"])
	var out: Array[Vector3] = []
	for p: Vector3 in [b + s, b - s]: out.append(Vector3(p.x, WorldData.get_height(p.x, p.z), p.z))
	return out

## الأمانة: في صندوق البوفالة، أو ورا في اللاندكروزر. والركّاب بيقعدو في مكانهم
func set_cargo(what: String) -> void:
	if what == _cargo_kind: return
	var crew := what.begins_with("riders")
	var hands := what.begins_with("hands")
	super(what if not what in ["kids", "patient"] and not crew and not hands else "")
	_cargo_kind = what
	var bed := kind == "buffalo"
	if what in ["kids", "patient"]:
		var at: Array = [Vector3(-0.42, 0.80, -1.15), Vector3(0.42, 0.80, -1.35), Vector3(-0.40, 0.80, -2.0)] if bed else [Vector3(-0.36, 0.78, -0.12), Vector3(0.34, 0.78, -1.0), Vector3(-0.36, 0.78, -1.0)]
		_cargo = Loads.riders(what, at if what == "kids" else at.slice(0, 2))
		add_child(_cargo)
	elif hands: _workers(int(what.trim_prefix("hands")))
	elif crew:                               # المقعد القدامي بيفضل لبشير
		var seats: Array = [Vector3(-0.42, 0.80, -1.15), Vector3(0.42, 0.80, -1.30), Vector3(0.40, 0.80, -2.0), Vector3(-0.42, 0.80, -1.95)] if bed else [Vector3(-0.46, 0.78, -1.0), Vector3(0.46, 0.78, -1.0), Vector3(0.0, 0.78, -1.06)]
		var n := mini(int(what.right(1)), seats.size())
		_cargo = Loads.crew((["manSit", "womanSit", "manSit", "manSit"] if bed else Loads.CREW).slice(0, n), seats.slice(0, n).map(func(p: Vector3) -> Transform3D: return Transform3D(Basis().scaled(Vector3.ONE * 0.92), p)))
		add_child(_cargo)
	elif what == "drum":
		_cargo.position = Vector3(0, 0.80, -1.55) if bed else Vector3(0, 0.72, -1.5)
		_cargo.scale = Vector3.ONE * (1.0 if bed else 0.62)
	elif what == "mango":
		_cargo.position = Vector3(0, 0.86, -1.72); _cargo.scale = Vector3.ONE
	if _cargo: _cargo.visible = true

## عمال الجنينة في البوفالة (كلام آدم: 10 في الضهرية و2 قدام جنب السواق). مقعد بشير آخر واحد بيتملي
const BED_MEN := 10
const CAB_MEN := 2
func _workers(n: int) -> void:
	var keys := []; var at := []
	for i in mini(n, BED_MEN + CAB_MEN):
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(side * 0.56, 0.80, -0.98 - 0.41 * (i / 2)); var ry := -side * PI * 0.5
		if i >= 8: p = Vector3(side * 0.02, 0.80, -1.22 if i == 8 else -2.12); ry = 0.12 * side
		if i >= BED_MEN: p = Vector3(0.0 if i == BED_MEN else -0.42, 0.88, -0.16); ry = 0.0
		keys.append("shirtSit" if i % 3 != 1 else "manSit")
		at.append(Transform3D(Basis(Vector3.UP, ry + 0.12 * sin(i * 2.3)).scaled(Vector3.ONE * (0.84 if i < BED_MEN else 0.78)), p))
	_cargo = Loads.crew(keys, at)
	for m: MultiMeshInstance3D in _cargo.get_children(): m.layers = Cockpit.OWN          # المرايات بتوري الشارع وراهم
	add_child(_cargo)

func apply_quality() -> void:
	var ends := [24.0 if Quality.tier <= Quality.MEDIUM else 40.0, 75.0, Quality.fog_end()]
	for i in 3:
		_bodies[i].visibility_range_begin = 0.0 if i == 0 else ends[i - 1]
		_bodies[i].visibility_range_end = ends[i]

func _limit() -> float: return cap(ground_limit(position.x, position.z))

func cap(l: float) -> float:
	return (OFF if l == OPEN else (DEEP if l == SAND else minf(l, NARROW) if l == LANE else l)) * float(q.get("pace", 1.0))

## أقرب نقطة من صندوق العربية
func _local2(p: Vector3) -> Vector2:
	var d := Vector2(p.x - position.x, p.z - position.z)
	return Vector2(d.x * cos(_h) - d.y * sin(_h), d.x * sin(_h) + d.y * cos(_h) - float(q["mid"]))

func gap(p: Vector3) -> float:
	var l := _local2(p).abs() - Vector2(hw, q["half"])
	return l.max(Vector2.ZERO).length()

func shove(p: Vector3, r: float) -> Vector3:
	var l := _local2(p)
	var e := Vector2(hw + r, float(q["half"]) + r)
	if absf(l.x) >= e.x or absf(l.y) >= e.y: return p
	if e.x - absf(l.x) < e.y - absf(l.y): l.x = e.x * (1.0 if l.x >= 0.0 else -1.0)
	else: l.y = e.y * (1.0 if l.y >= 0.0 else -1.0)
	l.y += float(q["mid"])
	return Vector3(position.x + l.x * cos(_h) + l.y * sin(_h), p.y, position.z - l.x * sin(_h) + l.y * cos(_h))

## الأربع عجلات على الأرض، والجسم بيميل في اللفّة وبينزل وشّو مع الفرامل
func _settle(dt: float) -> void:
	if phys: phys.settle(dt); return
	var f := Vector3(sin(_h), 0, cos(_h))
	var s := Vector3(f.z, 0, -f.x) * 0.72
	var a := position + f * float(q["f"])
	var b := position + f * float(q["b"])
	var h := [WorldData.get_height(a.x + s.x, a.z + s.z), WorldData.get_height(a.x - s.x, a.z - s.z), WorldData.get_height(b.x + s.x, b.z + s.z), WorldData.get_height(b.x - s.x, b.z - s.z)]
	var k := 1.0 if dt >= 1.0 else 1.0 - exp(-dt * 11.0)
	_slope = lerpf(_slope, (h[0] + h[1] - h[2] - h[3]) * 0.5 / base, k)
	_roll = lerpf(_roll, (h[0] + h[2] - h[1] - h[3]) * 0.5 / 1.44, k)
	position.y = (h[0] + h[1] + h[2] + h[3]) * 0.25
	var push := clampf((v - _was_v) / maxf(dt, 0.001), -12.0, 8.0) if dt < 1.0 else 0.0
	_was_v = v
	_nose = lerpf(_nose, -push * 0.0045, 1.0 - exp(-dt * 6.0))
	_lean = lerpf(_lean, clampf(v * _omega * 0.0062, -0.07, 0.07), 1.0 - exp(-dt * 5.0))
	basis = Basis(Vector3.UP, _h) * Basis(Vector3.RIGHT, -atan(_slope) + _nose) * Basis(Vector3.BACK, atan(_roll) + _lean)

func _animate(dt: float) -> void:
	_spin = fmod(_spin + v * dt / wheel_r * (1.0 - hand * 0.9), TAU)
	shake = maxf(0.0, shake - dt * 2.5)
	bar = -steer * lerpf(STEER_SLOW, STEER_FAST * 1.6, clampf(absf(v) / 16.0, 0.0, 1.0))
	if phys:
		bar = phys.wheel
		for b in _bodies: b.set_instance_shader_parameter("drop", phys.drop)
	_up = move_toward(_up, 0.03 if WorldData.road_query(position.x, position.z).x < 0.0 else 0.0, dt * 0.1)
	for b in _bodies:
		b.position.y = _up
		b.set_instance_shader_parameter("spin", _spin); b.set_instance_shader_parameter("steer", bar)
	_hands()
	if cockpit and cockpit.visible: cockpit.update()

func idle(dt: float) -> void:
	if phys and not phys.calm:
		phys.rest(dt); _animate(dt)
	if sound._gain > 0.0 or _dust.visible or _smoke.visible or absf(_lean) > 0.004:
		_gas = 0.0; steer = 0.0; _omega = 0.0
		_settle(dt); _animate(dt); _effects(dt)
