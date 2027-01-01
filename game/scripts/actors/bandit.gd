class_name Bandit
extends Node3D
## حرامي من الخيال (ملثّم) للتجربة: واقف مع جماعتو، ولما يشوفك أو يسمع طلقة بيتفرقو، يضربو كم طلقة ويبدّلو مكانهم.
## نفس مجسم بشير الخفيف بلبس تاني ولثام، ومن غير وجه. الحركة بالإيد: البعيد بيتحرك أقل مرات في الثانية.

const SEE := 48.0
const DMG := 7.0
const CLOTHS := ["fab078", "bdab8c", "db8552"]      # بتنضرب في اللون الأصلي: بيجي، وأخضر باهت، وبني

var fight: Gunfight
var model: FolkModel
var pose: GunPose
var hp := 100.0
var alert := false
var _goal := Vector2.INF
var _v := 0.0
var _wait := 0.0                         # لحدي الدفعة الجاية
var _burst := 0
var _next := 0.0
var _owed := 0.0
var _turn := 0
var _hit := 0.0

func _init(f: Gunfight, i: int) -> void:
	fight = f; _turn = i
	model = FolkModel.new("bashir")
	add_child(model)
	model.scale = Vector3.ONE * 1.1                       # راجل كبير
	model.ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.set_cloth(Color(CLOTHS[i % 3]))
	pose = GunPose.new(); model.skel.add_child(pose)
	pose.wear("rifle"); pose.k = 1.0
	_scarf(i)
	_wait = randf_range(0.6, 1.6)

## اللثام: لفّة على الراس وعلى الوش
func _scarf(i: int) -> void:
	var c := Color(["3a3f3a", "6b4a2e", "4a3a4a"][i % 3])
	var k := MeshKit.new(9)
	k.sphere(0.128, 10, 6, c, MeshKit.T(Vector3(0, 0.155, -0.012), Vector3(-0.25, 0, 0), Vector3(0.95, 0.72, 1.06)))
	k.sphere(0.112, 10, 6, c.darkened(0.12), MeshKit.T(Vector3(0, 0.020, 0.014), Vector3(0.15, 0, 0), Vector3(0.92, 0.72, 1.12)))
	k.torus(0.086, 0.040, c.lightened(0.05), MeshKit.T(Vector3(0, -0.060, -0.006)), 10, 5)
	var n := MeshInstance3D.new()
	n.mesh = k.commit(); n.material_override = MeshKit.material()
	var at := model.skel.get_bone_global_rest(model.skel.find_bone("head")).origin
	Loads.hang(model.skel, "head", n, Transform3D(Basis(), at))

func place(p: Vector2, yaw: float) -> void:
	position = Vector3(p.x, WorldData.get_height(p.x, p.y), p.y); rotation.y = yaw

func hurt(n: float, d: Vector3) -> bool:
	if hp <= 0.0: return true
	hp -= n; alert = true; _hit = 0.3
	if hp > 0.0: return false
	fight.fell(self, d)
	return true

func step(dt: float) -> void:
	_owed += dt; _turn += 1
	var pl := fight.pl
	var to := Vector2(pl.pos.x - position.x, pl.pos.z - position.z)
	var d := to.length()
	if _turn % (1 if d < 18.0 else (2 if d < 45.0 else 4)) != 0: return
	dt = _owed; _owed = 0.0
	var eye := position + Vector3(0, 1.5, 0)
	var chest := pl.pos + Vector3(0, 1.15, 0)
	_look -= dt
	if _look <= 0.0: _look = 0.35; _sees = d < 75.0 and Collision.sight(eye, chest, 0.02) >= 0.99
	if not alert:
		if _sees and d < SEE and not fight.dead:
			for b in fight.bandits: b.alert = true
		_move(dt, rotation.y, 0.0)
		return
	if fight.dead: pose.aim = move_toward(pose.aim, 0.0, dt * 3.0); _move(dt, rotation.y, 0.0); return
	# المكان: على بعد 13–26 متر منك، وبيبدّلو كل شوية
	_hit = maxf(0.0, _hit - dt)
	_stay -= dt
	if _stay <= 0.0 and _burst == 0:
		_stay = randf_range(2.6, 5.0)
		var a := atan2(-to.x, -to.y) + randf_range(-0.8, 0.8)
		var g := Vector2(pl.pos.x, pl.pos.z) + Vector2(sin(a), cos(a)) * randf_range(13.0, 26.0)
		_goal = g if WorldData.in_play(g.x, g.y) else Vector2.INF
	var go := Vector2.ZERO
	if _goal != Vector2.INF:
		go = _goal - Vector2(position.x, position.z)
		if go.length() < 1.0: _goal = Vector2.INF; go = Vector2.ZERO
	var shooting := _burst > 0 or _wait < 0.45
	var speed := 0.0 if shooting or _hit > 0.0 or go == Vector2.ZERO else (3.9 if d > 30.0 or go.length() > 8.0 else 1.5)
	var face := atan2(to.x, to.y) if speed < 2.0 else atan2(go.x, go.y)
	if speed > 0.0:
		var n := go.normalized() * _v * dt
		var p := Collision.collide(Vector3(position.x + n.x, 0, position.z + n.y), 0.35)
		if Vector2(p.x - position.x, p.z - position.z).length() < n.length() * 0.3: _goal = Vector2.INF
		for o in fight.bandits:                       # ما يدخلو في بعض
			var q := Vector2(p.x - o.position.x, p.z - o.position.z)
			if o != self and q.length() < 0.9 and q.length() > 0.01: q = q.normalized() * 0.9; p.x = o.position.x + q.x; p.z = o.position.z + q.y
		position = Vector3(p.x, WorldData.get_height(p.x, p.z), p.z)
	pose.dir = (chest - eye).normalized()
	pose.aim = move_toward(pose.aim, 1.0 if speed < 2.0 else 0.0, dt * 4.0)
	pose.run = move_toward(pose.run, 1.0 if speed > 2.0 else 0.0, dt * 4.0)
	pose.kick = lerpf(pose.kick, 0.0, 1.0 - exp(-dt * 14.0))
	_move(dt, face, speed)
	# الضرب: دفعات قصيرة، وبتفوتو كتير
	_wait -= dt
	if _burst == 0 and _wait <= 0.0:
		if _sees and d < 60.0 and pose.aim > 0.9: _burst = randi_range(2, 4); _next = 0.0
		else: _wait = 0.4
	if _burst > 0:
		_next -= dt
		if _next <= 0.0:
			_next = 0.16; _burst -= 1; _shoot(d, chest)
			if _burst == 0: _wait = randf_range(1.5, 3.2)
var _look := 0.0
var _sees := false
var _stay := 0.0

static func chance(d: float, speed: float) -> float: return clampf(0.52 - d * 0.008 - speed * 0.025, 0.06, 0.5)

func _shoot(d: float, chest: Vector3) -> void:
	var hit := randf() < chance(d, fight.pl.cur_speed()) and _sees
	var side := (chest - position).cross(Vector3.UP).normalized()
	var at := chest if hit else chest + side * (randf_range(0.5, 1.3) * (1.0 if randf() < 0.5 else -1.0)) + Vector3(0, randf_range(-0.4, 0.7), 0)
	var tip := pose.tip if pose.tip.distance_to(position) < 4.0 else position + Vector3(0, 1.4, 0)
	var end := at if hit else tip + (at - tip) * 1.8
	fight._flash(tip, (at - tip).normalized())
	fight._tracer(tip, end)
	pose.kick = 0.014
	var a: AudioStreamPlayer3D = fight._boom[_turn % fight._boom.size()]
	a.position = tip; a.volume_db = 0.0; a.pitch_scale = randf_range(0.88, 0.98); a.play()
	if hit: fight.hurt_player(DMG, position)

func _move(dt: float, face: float, speed: float) -> void:
	_v = move_toward(_v, speed, dt * 9.0)
	rotation.y = rotate_toward(rotation.y, face, dt * 6.0)
	model.animate(dt, _v)
	model.ap.advance(dt)
