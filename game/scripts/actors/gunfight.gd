class_name Gunfight
extends Node3D
## ضرب النار كلو: سلاح اللاعب (يطلّعو، يصوّب، يضرب، يعمّر)، والطلقة وين وقعت، والبيقع ويختفي بعد شوية، والحرامية بتاعين التجربة، ودم اللاعب.
## الطلقة خط مستقيم (ما جسم بيطير): من نص الشاشة على الناس والحيطان (Collision.sight) والأرض، وبعدها من الماسورة عشان ما تعدّي من حيطة.
## القواعد: الأطفال وأهلو والبهايم ما بيتصابو. ما في بوليس ولا جيش: الحرامية ناس من الخيال.
## player.gd بينادي step() قبل الحركة و after() بعد الكاميرا. الأرقام في core/arms.gd.

const AIM_SPEED := 2.6                   # م/ث وهو مصوّب
const HOLD := 1.3                        # ضرب من غير ما يصوّب: بيفضل رافع السلاح كده
const LIE := 12.0                        # ثواني، وبعدها بيختفي
const MAX_BODIES := 8
const CHEST := 1.22

var main: Node
var arms: Arms
var pl: Player
# ---- سلاح اللاعب
var pose: GunPose
var _human: ShepherdModel
var drawn := false                       # طالع في يدو
var aim_on := false                      # زرار التصويب (أو يمين الماوس)
var fire_on := false
var _tap := false                        # ضغطة جديدة (المسدس والخرطوش: طلقة لكل ضغطة)
var aiming := false
var aim_k := 0.0                         # للكاميرا
var back := false                        # ماشي لورا وهو مصوّب
var _hold := 0.0
var _cool := 0.0
var _load := 0.0                         # باقي التعمير
var _bloom := 0.0
var lock: Object = null                  # البيصوّب عليهو (Bandit أو Walker)
var on_target := false                   # علامة التصويب فوق زول
var shots := 0; var hits := 0            # للاختبار
# ---- الوقعة والموت
var dead := false
var _fall_t := 0.0
var _fall_xf := Transform3D()

# ------------------------------------------------------------------ الواقفين: من بلاطات الناس الثابتين
class Still:
	var node: MultiMeshInstance3D
	var i := 0
	var key := ""
	var pos := Vector3.ZERO
	var yaw := 0.0
	var size := 1.0
	var g := 0
	var colour := Color.WHITE
var _still: Array[Still] = []
var _still_t := 0.0

class Body:
	var node: Node3D
	var mm: MultiMesh                    # ناس الشارع. null = شخصية كاملة (pose)
	var pose: GunPose
	var at := Transform3D()
	var fall := Vector3.BACK
	var flat := 1.45                     # لحدي وين بيميل
	var custom := Color()
	var t := 0.0
var bodies: Array[Body] = []
var bandits: Array[Bandit] = []
var _mats: Array[ShaderMaterial] = []

func setup(m: Node) -> void:
	main = m; pl = m.player; arms = m.life.arms
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/walkers.gdshader")
	mat.set_shader_parameter("atlas", load(People.DIR + "T_Town_People.png"))
	var tobe: ShaderMaterial = mat.duplicate(); tobe.set_shader_parameter("tobe_on", true)
	_mats = [mat, tobe]
	_make_fx()
	for i in Arms.SHOPS.size(): _board(Arms.SHOPS[i])

## لوحة صغيرة واقفة جنب باب المتجر: أيقونة السلاح بس
func _board(p: Vector2) -> void:
	var out := Vector2(0.370560, 0.928809)
	var at := p + Vector2(out.y, -out.x) * 1.7 - out * 0.1
	var k := MeshKit.new(3)
	for s: float in [1.0, -1.0]:
		k.box(Vector3(0.72, 1.05, 0.035), Color("4a2f1c"), MeshKit.T(Vector3(0, 0.54, s * 0.13), Vector3(-s * 0.22, 0, 0)))
		k.box(Vector3(0.62, 0.78, 0.01), Color("c9a25a"), MeshKit.T(Vector3(0, 0.60, s * 0.139), Vector3(-s * 0.22, 0, 0)))
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(); mi.material_override = MeshKit.material(); mi.visibility_range_end = 70.0
	add_child(mi)
	mi.transform = Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), Vector3(at.x, WorldData.get_height(at.x, at.y), at.y))
	for s: float in [1.0, -1.0]:
		var ic := Sprite3D.new()
		ic.texture = RoundBtn.tex("gun"); ic.pixel_size = 0.0042; ic.modulate = Color("2a1a10"); ic.shaded = true
		ic.visibility_range_end = 70.0
		mi.add_child(ic)
		ic.transform = Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI) * Basis(Vector3.RIGHT, -0.22), Vector3(0, 0.62, s * 0.148))

# ------------------------------------------------------------------ اليد
func can_use() -> bool: return pl.ride == null and not pl.on_moto and not pl.lying and not dead and not pl.inside

## الزرار: يطلّعو، وبعدها السلاح البعدو، وبعد آخر واحد يدخّلو
func next() -> void:
	var l := arms.list()
	if l.is_empty() or not can_use(): return
	if not drawn: draw_gun(arms.cur()); return
	var i := l.find(arms.cur()) + 1
	if i >= l.size(): holster(); arms.st()["cur"] = l[0]
	else: draw_gun(l[i])

func draw_gun(id: String) -> void:
	if not arms.own(id) or not can_use(): return
	arms.st()["cur"] = id
	drawn = true; _load = 0.0; _cool = 0.3; lock = null; fire_on = false; _tap = false
	_still_t = 0.0

func holster() -> void: drawn = false; release()
func release() -> void: aim_on = false; fire_on = false; _tap = false; _hold = 0.0; lock = null

func trigger(on: bool) -> void:
	if on and not fire_on: _tap = true
	fire_on = on

func set_aim(on: bool) -> void:
	if on == aim_on or (on and not drawn): return
	aim_on = on
	if on: _pick_lock()
	else: lock = null

func reload() -> void:
	if not drawn or _load > 0.0: return
	var id := arms.cur()
	if not arms.can_load(id): return
	_load = Arms.GUNS[id]["reload"]
	_play("gun_reload", -7.0, 1.0 / (_load / 1.3))

## قبل الحركة
func step(dt: float) -> void:
	if pl.human != _human:
		_human = pl.human
		pose = GunPose.new(); _human.skel.add_child(pose)
	if drawn and (not can_use() or arms.cur() == ""): holster()
	if dead: return
	var want := arms.cur() if drawn else pose.id
	if pose.id != want:
		pose.k = move_toward(pose.k, 0.0, dt * 7.0)
		if pose.k <= 0.0: pose.wear(want)
	else: pose.k = move_toward(pose.k, 1.0 if drawn else 0.0, dt * 4.5)
	var ready := drawn and pose.id == arms.cur()
	_hold = maxf(0.0, _hold - dt)
	if ready and fire_on: _hold = HOLD
	aiming = ready and (aim_on or _hold > 0.0)
	aim_k = move_toward(aim_k, 1.0 if aiming else 0.0, dt * 4.5)
	pose.aim = move_toward(pose.aim, 1.0 if aiming and _load <= 0.0 or aiming and _load > 0.0 else 0.0, dt * 6.0)
	pose.run = move_toward(pose.run, 1.0 if pl.speed > 4.2 and not aiming else 0.0, dt * 4.0)
	pose.active = pose.k > 0.0 or pose.down > 0.0
	_cool -= dt
	_bloom = maxf(0.0, _bloom - dt * 0.09)
	pose.kick = lerpf(pose.kick, 0.0, 1.0 - exp(-dt * 14.0))
	if _load > 0.0:
		_load -= dt
		var all: float = Arms.GUNS[arms.cur()]["reload"]
		pose.load_k = smoothstep(0.0, 0.25, 1.0 - _load / all) * smoothstep(0.0, 0.25, _load / all)
		if _load <= 0.0: arms.load_gun(arms.cur())
	else: pose.load_k = move_toward(pose.load_k, 0.0, dt * 5.0)
	_still_t -= dt
	if drawn and _still_t <= 0.0: _still_t = 1.5; _find_still()

## وهو مصوّب: وين حوضو (رجليهو مع المشي، وصدرو مع الهدف). بيرجّع الاتجاه الجديد
func hips(dt: float, h: float) -> float:
	var look := pl.yaw + PI
	var want := look
	back = false
	if pl.speed > 0.5:
		var rel := angle_difference(look, atan2(pl.move_dir.x, pl.move_dir.y))
		if rel > 1.2 or rel < -2.0: back = true; rel = wrapf(rel + PI, -PI, PI)
		want = look + clampf(rel, -1.1, 0.45)
	return h + angle_difference(h, want) * (1.0 - exp(-dt * 11.0))

## بعد الكاميرا: الاتجاه والضرب
func after(dt: float) -> void:
	if pose == null or dead: return
	if not drawn and pose.k <= 0.0: on_target = false; lock = null; return
	var cam := pl.cam
	var f := -cam.global_basis.z
	pose.dir = (cam.global_position + f * 45.0 - (pl.pos + Vector3(0, 1.45, 0))).normalized()
	_follow(dt)
	if not aiming: on_target = false; _tap = _tap and _hold > 0.0; return
	_aim_t -= dt
	if _aim_t <= 0.0: _aim_t = 0.1; on_target = not _near_ray(cam.global_position, f, 0.02).is_empty()
	var g: Dictionary = Arms.GUNS[arms.cur()]
	if (fire_on and g["auto"]) or _tap:
		if pose.k < 0.95 or pose.aim < 0.9 or _cool > 0.0 or _load > 0.0: return          # الضغطة بتستنى لحدي ما يرفعو
		_tap = false
		_shoot(g)
var _aim_t := 0.0

func _shoot(g: Dictionary) -> void:
	var id := arms.cur()
	_cool = g["every"]
	if not arms.spend(id):
		_play("gun_dry", -8.0)
		if arms.can_load(id): reload()
		else: fire_on = false; main.hud._say("الرصاص كمل. بتلقاهو في متجر السلاح", "warn", "ammo")
		return
	shots += 1
	var cam := pl.cam
	var f := -cam.global_basis.z
	var t0 := maxf(0.0, (pl.pos + Vector3(0, 1.4, 0) - cam.global_position).dot(f)) + 0.35
	var from := cam.global_position + f * t0
	var near := _near_ray(cam.global_position, f, 0.048 if main.hud.touch else 0.014)     # الإصبع ما بيدقّق: الطلقة بتميل شعرة على الهدف
	if not near.is_empty(): f = ((near[1] as Vector3) - from).normalized()
	for i in int(g["shots"]):
		var r: float = float(g["spread"]) * (1.0 if g["shots"] > 1 else 0.35 + pl.speed * 0.12) + _bloom
		var d := (f + cam.global_basis.x * randfn(0.0, r * 0.5) + cam.global_basis.y * randfn(0.0, r * 0.5)).normalized()
		_bullet(from, d, g, i < 3)
	_bloom = minf(0.035, _bloom + (0.006 if g["auto"] else 0.0))
	pose.kick = g["kick"]
	pl.pitch -= float(g["kick"]) * 0.32
	pl.yaw += randf_range(-0.2, 0.2) * float(g["kick"])
	_flash(pose.tip, f)
	_play(g["sound"], -4.0, randf_range(0.95, 1.05))
	Haptic.shot()
	noise(pl.pos)
	if arms.mag(id) == 0 and arms.can_load(id): _later_load = true
	main.hud.gun.fired()
var _later_load := false

func _bullet(from: Vector3, d: Vector3, g: Dictionary, show: bool) -> void:
	var h := trace(from, d, g["range"])
	var to: Vector3 = h["at"]
	var k := Collision.sight(pose.tip, to, 0.02)               # الماسورة نفسها ورا حيطة؟
	if k < 0.97 and pose.tip.distance_to(to) * (1.0 - k) > 0.35: h = {"at": pose.tip.lerp(to, k), "what": "wall"}; to = h["at"]
	if show: _tracer(pose.tip, to)
	match h["what"]:
		"wall": _puff(to - d * 0.06, Color("cbb694"), 0.30)
		"ground": _puff(to + Vector3(0, 0.05, 0), Color("b98e5c"), 0.42)
		"car": _puff(to - d * 0.05, Color("ffd890"), 0.16)
		"who":
			_puff(to - d * 0.05, Color("6e1712"), 0.20)
			hits += 1
			var far := clampf(1.25 - (pl.pos.distance_to(to)) / float(g["range"]) * 0.7, 0.45, 1.0)
			var died := _strike(h["ref"], float(g["dmg"]) * far * (2.4 if h["head"] else 1.0), d)
			main.hud.gun.hit(died)

# ------------------------------------------------------------------ الطلقة وين وقعت
## الممكن يتصابو: [المرجع، الرجلين، الطول، نص العرض، حرامي؟]
func targets() -> Array:
	var out := []
	for b in bandits: if b.hp > 0.0: out.append([b, b.position, 1.70, 0.30, true])
	for w: Walkers.Walker in main.walkers.list:
		if not is_kid(w): out.append([w, Vector3(w.pos.x, w.y, w.pos.y), 1.74 * w.size, 0.28, false])
	var h: float = WorldClock.hour
	var hot: bool = WorldClock.season == WorldClock.SAYF
	for s in _still:
		if is_instance_valid(s.node) and s.node.visible and People.present(s.g, People.seed_of(s.pos.x, s.pos.z), h, hot, WorldClock.rain): out.append([s, s.pos, (1.18 if s.key.ends_with("Sit") else 1.74) * s.size, 0.30, false])
	return out

static func is_kid(w: Walkers.Walker) -> bool: return w.kind == 3 or w.size < 0.92 or (w.kind == 2 and w.why in ["school", "in_school", "yard"])

func trace(from: Vector3, d: Vector3, reach: float) -> Dictionary:
	var best := Collision.sight(from, from + d * reach, 0.02) * reach
	var out := {"what": "none" if best >= reach - 0.01 else "wall"}
	# الأرض
	if d.y < 0.12:
		var s := 0.0
		while s < best:
			var n := minf(s + 1.5, best)
			var p := from + d * n
			if p.y < WorldData.get_height(p.x, p.z):
				var lo := s
				for i in 5:
					var m := (lo + n) * 0.5
					var q := from + d * m
					if q.y < WorldData.get_height(q.x, q.z): n = m
					else: lo = m
				best = n; out = {"what": "ground"}
				break
			s = n
			if n >= best: break
	for v: Node3D in main.traffic.bikes + pl.fleet:
		var t := _box_hit(from, d, v)
		if t > 0.0 and t < best: best = t; out = {"what": "car"}
	for e: Array in targets():
		var t := _pole_hit(from, d, e[1], e[2], e[3])
		if t > 0.0 and t < best: best = t; out = {"what": "who", "ref": e[0], "head": from.y + d.y * t > (e[1] as Vector3).y + float(e[2]) - 0.27}
	out["at"] = from + d * best
	return out

## أسطوانة واقفة
static func _pole_hit(o: Vector3, d: Vector3, p: Vector3, h: float, r: float) -> float:
	var x := o.x - p.x; var z := o.z - p.z
	var a := d.x * d.x + d.z * d.z
	if a < 1e-6: return -1.0
	var b := x * d.x + z * d.z
	var c := x * x + z * z - r * r
	var q := b * b - a * c
	if q < 0.0: return -1.0
	var t := (-b - sqrt(q)) / a
	if t < 0.0: return -1.0
	var y := o.y + d.y * t - p.y
	return t if y > 0.0 and y < h else -1.0

static func _box_hit(o: Vector3, d: Vector3, v: Node3D) -> float:
	if v.position.distance_squared_to(o) > 16000.0: return -1.0
	var hl: float = v.half_len if v is TrafficBike else (2.2 if v is Car else 1.0)
	var hw: float = v.wide if v is TrafficBike else (0.9 if v is Car else 0.3)
	var big := hl > 1.3
	var i := v.global_transform.affine_inverse()
	var t: Variant = AABB(Vector3(-hw, 0.1, -hl), Vector3(hw * 2.0, 1.5 if big else 0.9, hl * 2.0)).intersects_ray(i * o, i.basis * d)
	return (v.global_transform * (t as Vector3)).distance_to(o) if t != null else -1.0

## أقرب زول لخط النظر: [المرجع، صدرو]. cone = راديان، وبيوسع للقريب. لازم يكون باين
func _near_ray(from: Vector3, f: Vector3, cone: float) -> Array:
	var best := []
	var ba := 1e9
	for e: Array in targets():
		var c: Vector3 = (e[1] as Vector3) + Vector3(0, minf(CHEST, float(e[2]) * 0.7), 0)
		var to := c - from
		var d := to.length()
		if d > float(Arms.GUNS[arms.cur()]["range"]) or to.dot(f) <= 0.0 or (e[1] as Vector3).distance_to(pl.pos) > 100.0: continue
		var a := f.angle_to(to / d) - 0.34 / maxf(d, 1.0)
		if a < cone and a < ba and Collision.sight(pl.pos + Vector3(0, 1.5, 0), c, 0.02) >= 0.99: ba = a; best = [e[0], c]
	return best

func _pick_lock() -> void:
	lock = null
	if not main.hud.touch: return
	var cam := pl.cam
	var f := -cam.global_basis.z
	f = Vector3(f.x, 0, f.z).normalized()
	var ba := 1e9
	for e: Array in targets():
		var to: Vector3 = (e[1] as Vector3) - pl.pos
		var d := to.length()
		if d > 60.0 or d < 1.0: continue
		to.y = 0.0
		var a := f.angle_to(to)
		if a > (0.60 if e[4] else 0.14) or a + d * 0.006 - (1.0 if e[4] else 0.0) > ba: continue
		if Collision.sight(pl.pos + Vector3(0, 1.5, 0), (e[1] as Vector3) + Vector3(0, CHEST, 0), 0.02) < 0.99: continue
		ba = a + d * 0.006 - (1.0 if e[4] else 0.0); lock = e[0]

## الكاميرا بتلحق البيصوّب عليهو بالراحة، وسحب الإصبع بيفكّها
func _follow(dt: float) -> void:
	if lock == null: return
	if not aiming or not _alive(lock): lock = null; if aim_on: _pick_lock()
	if lock == null or pl._since_look < 0.35: return
	var p := _feet(lock) + Vector3(0, CHEST, 0)
	var d := (p - pl.cam.global_position).normalized()
	var k := 1.0 - exp(-dt * 8.0)
	pl.yaw += angle_difference(pl.yaw, atan2(-d.x, -d.z)) * k
	pl.pitch = lerpf(pl.pitch, clampf(-asin(d.y), -0.5, 0.9), k)

func _alive(o: Object) -> bool:
	if not is_instance_valid(o): return false
	if o is Bandit: return (o as Bandit).hp > 0.0
	if o is Walkers.Walker: return main.walkers.list.has(o)
	return _still.has(o)
func _feet(o: Object) -> Vector3:
	if o is Bandit: return (o as Bandit).position
	if o is Walkers.Walker: return Vector3((o as Walkers.Walker).pos.x, (o as Walkers.Walker).y, (o as Walkers.Walker).pos.y)
	return (o as Still).pos

# ------------------------------------------------------------------ اتصاب
## true = وقع
func _strike(o: Object, dmg: float, d: Vector3) -> bool:
	if o is Bandit: return (o as Bandit).hurt(dmg, d)
	# ناس المدينة: المسدس والرشاش بطلقة أو اتنين (بنلمّ الضرر في نفس الزول)
	var was: float = _wounds.get(o, 0.0) + dmg
	_wounds[o] = was
	if was < 34.0: return false
	_wounds.erase(o)
	if o is Walkers.Walker: _drop_walker(o, d)
	else: _drop_still(o, d)
	return true
var _wounds := {}

func _drop_walker(w: Walkers.Walker, d: Vector3) -> void:
	main.walkers.list.erase(w)
	_body(WalkMesh.KEYS[w.kind], Vector3(w.pos.x, w.y, w.pos.y), w.h, w.size, w.colour, w.seed, w.phase, d)

func _drop_still(s: Still, d: Vector3) -> void:
	_still.erase(s)
	var nums: PackedFloat32Array = s.node.get_meta("nums")
	for j: int in [0, 1, 2, 4, 5, 6, 8, 9, 10]: nums[s.i * 16 + j] = 0.0
	s.node.set_meta("nums", nums)
	s.node.multimesh.buffer = nums
	for i in range(People._solid.size() - 1, -1, -1):           # ومكانو بقى فاضي
		var col: Collision.Col = People._solid[i][0]
		if absf(col.x - s.pos.x) < 0.3 and absf(col.z - s.pos.z) < 0.3: col.roof = true; People._solid.remove_at(i)
	var key := "woman" if s.key.begins_with("woman") else ("man" if s.key.begins_with("man") else "youth")
	if s.key.ends_with("Sit"): _tip(s, d)
	else: _body(key, s.pos, s.yaw, s.size, s.colour, People.seed_of(s.pos.x, s.pos.z), 0.0, d)

func _one(mesh: Mesh, mat: Material, xf: Transform3D, colour: Color, custom: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = custom
	mm.mesh = mesh; mm.instance_count = 1
	mm.set_instance_transform(0, xf); mm.set_instance_color(0, colour)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm; mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Quality.shadows() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _body(key: String, p: Vector3, yaw: float, size: float, colour: Color, seed: float, phase: float, d: Vector3) -> void:
	var b := Body.new()
	var mi := _one(WalkMesh.mesh(key), _mats[1 if key == "woman" else 0], Transform3D(Basis().scaled(Vector3.ONE * size), Vector3.ZERO), Color(colour, 1.0), true)
	b.node = mi; b.mm = mi.multimesh
	b.custom = Color(phase, 0.0, seed, 0.0)
	_lay(b, p, yaw, d)

## القاعد: بيميل على جنبو بشكلو
func _tip(s: Still, d: Vector3) -> void:
	var b := Body.new()
	b.node = _one(People.mesh(s.key), People.mat(), Transform3D(Basis().scaled(Vector3.ONE * s.size), Vector3.ZERO), People.paint(s.colour, People.GUARD), false)
	b.flat = 1.25
	_lay(b, s.pos, s.yaw, d)

func _lay(b: Body, p: Vector3, yaw: float, d: Vector3) -> void:
	var face := Vector3(sin(yaw), 0, cos(yaw))
	b.fall = face if d.dot(face) > 0.0 else -face              # مع اتجاه الطلقة: على وشو أو على ضهرو
	b.at = Transform3D(Basis(Vector3.UP, yaw), p)
	bodies.append(b)
	while bodies.size() > MAX_BODIES: bodies.pop_front().node.queue_free()
	_lie(b, 0.0)

## الوقعة: الركب الأول، وبعدها بيميل بسرعة بتزيد، ونطّة صغيرة على الأرض، وفي الآخر بينزل في الأرض ويختفي
static func fall_at(t: float) -> float:
	var k := clampf(t / 0.62, 0.0, 1.0)
	return pow(k, 2.3) - 0.05 * sin(clampf((t - 0.62) / 0.22, 0.0, 1.0) * PI)
func _lie(b: Body, dt: float) -> void:
	var was := b.t
	b.t += dt
	if was > 1.1 and b.t < LIE: return
	var k := fall_at(b.t)
	var knees := smoothstep(0.0, 0.5, b.t)
	if b.mm: b.mm.set_instance_custom_data(0, Color(b.custom.r, -3.0 - 0.99 * knees, b.custom.b, 0.0))
	elif b.pose: b.pose.down = knees; b.pose.k = move_toward(b.pose.k, 0.0, dt * 5.0)
	var o := b.at.origin + Vector3(0, 0.11 * k - maxf(0.0, b.t - LIE) * 0.45, 0) - b.fall * 0.25 * k
	b.node.transform = Transform3D(Basis(Vector3.UP.cross(b.fall), b.flat * k) * b.at.basis, o)

func _find_still() -> void:
	_still.clear()
	for n: MultiMeshInstance3D in get_tree().get_nodes_in_group(People.NODES):
		if not n.has_meta("nums") or Vector2(n.position.x - pl.pos.x, n.position.z - pl.pos.z).length() > 130.0: continue
		var key := n.multimesh.mesh.resource_path.get_file().get_basename()
		if key.begins_with("boy") or key.begins_with("girl"): continue
		var a: PackedFloat32Array = n.get_meta("nums")
		for i in a.size() / 16:
			var o := i * 16
			var p := Vector3(a[o + 3], a[o + 7], a[o + 11]) + n.position
			if absf(p.x - pl.pos.x) > 80.0 or absf(p.z - pl.pos.z) > 80.0: continue
			var size := Vector3(a[o + 1], a[o + 5], a[o + 9]).length()
			if size < 0.92: continue                            # طفل، أو اختفى
			var c := Color(a[o + 12], a[o + 13], a[o + 14], a[o + 15])
			var g := People.group_of(c)
			if g in [People.KID, People.KID_PLAY, People.TODDLER, People.LINE, People.CLASS, People.BREAK, People.BREAK_PLAY]: continue
			var s := Still.new()
			s.node = n; s.i = i; s.key = key; s.pos = p; s.size = size; s.g = g
			s.yaw = atan2(a[o + 2], a[o + 10]); s.colour = Color(absf(c.r), absf(c.g), absf(c.b))
			_still.append(s)

## صوت الطلقة: الناس بيجرو، والحرامية بينتبهو
func noise(p: Vector3) -> void:
	main.walkers.scare(Vector2(p.x, p.z), 55.0)
	for b in bandits: if b.position.distance_to(p) < 90.0: b.alert = true

# ------------------------------------------------------------------ اللاعب اتضرب
func hurt_player(n: float, from: Vector3) -> void:
	if dead or pl.lying or main.hud.rest.visible: return
	var over := arms.hurt(n)
	_play("gun_hurt", -5.0, randf_range(0.9, 1.1))
	Haptic.tap()
	main.hud.gun.hurt(from)
	main.hud.top.tick()
	if over: die(from)

func die(from: Vector3) -> void:
	if dead: return
	release(); drawn = false; aiming = false
	if pl.on_moto: pl.veh.v = 0.0; pl._leave_moto()
	elif pl.ride: pl.mount_t = 0.0; pl.toggle_mount()
	dead = true
	pl.fallen = true; pl.speed = 0.0; _fall_t = 0.0
	var d := pl.pos - from
	var face := Vector3(sin(pl.heading), 0, cos(pl.heading))
	_fall_dir = face if d.dot(face) > 0.0 else -face
	_fall_xf = Transform3D(Basis(Vector3.UP, pl.heading), pl.pos)
	main.hud.let_go()
	main.hud.joy = Vector2.ZERO
	if pose: pose.active = true
	await get_tree().create_timer(2.6).timeout
	while main.hud.rest.busy: await get_tree().process_frame
	await main.hud.rest.fade(_wake).finished
	main.hud._say(_bill, "", "heart")
var _fall_dir := Vector3.BACK
var _bill := ""

func fallen_step(dt: float) -> void:
	_fall_t += dt
	var k := fall_at(_fall_t)
	if pose: pose.down = smoothstep(0.0, 0.5, _fall_t); pose.k = move_toward(pose.k, 0.0, dt * 5.0); pose.aim = 0.0
	aim_k = move_toward(aim_k, 0.0, dt * 4.0)
	pl.human.transform = Transform3D(Basis(Vector3.UP.cross(_fall_dir), 1.45 * k) * _fall_xf.basis, _fall_xf.origin + Vector3(0, 0.11 * k, 0))

## الصحيان: أقرب مكان علاج، بعد كم ساعة، والعلاج من قروشو
func _wake() -> void:
	end_trial()
	if main.herd.drive: main.life.book.stop_drive()
	var f := Arms.care(Vector2(pl.pos.x, pl.pos.z))
	dead = false; pl.fallen = false; aim_k = 0.0
	if pose: pose.down = 0.0; pose.k = 0.0; pose.active = false
	pl.human.rotation = Vector3.ZERO
	arms.st()["hp"] = 100.0
	var pay := mini(Arms.CARE, main.life.money())
	if pay > 0: main.life.add(-pay, "علاج")
	_bill = "صحيت في %s. العلاج %d جنيه" % [f.get("name", "المستشفى"), pay]
	main.life.journey._arrive(Vector2(f["x"], f["z"]) if not f.is_empty() else Vector2(pl.pos.x, pl.pos.z), 0.0)
	WorldClock.set_t(WorldClock.t + 5.0)
	main.life.skipped(5.0, 1)
	main.hud.top.tick()

# ------------------------------------------------------------------ التجربة: حرامية في الخلا
const CAMP := Vector2(100, 1080)         # خلا فاضي شرق المدينة: أقرب شارع أو بيت أو جنينة على بعد 130 متر
const GANG := 3
var trial := ""                          # "" | "go" ماشي ليهم | "on" ظهرو
var left := 0

func start_trial() -> void:
	end_trial()
	trial = "go"
	main.hud.guide.set_dest(CAMP, "الحرامية")

func end_trial() -> void:
	trial = ""; left = 0
	for b in bandits: b.queue_free()
	bandits.clear()

func _trial() -> void:
	if trial == "": return
	var d := Vector2(pl.pos.x, pl.pos.z).distance_to(CAMP)
	if trial == "go" and d < 150.0 and main.folk._ready_glb(FolkModel.GLBS["bashir"], DisplayServer.get_name() == "headless"): _spawn()
	elif trial == "on" and d > 320.0: end_trial(); main.hud._say("بعدت من الحرامية", "", "gun")
	elif trial == "on" and left <= 0: trial = ""; main.hud._say("خلّصت عليهم كلهم", "good", "gun")

func _spawn() -> void:
	trial = "on"; left = GANG
	main.hud.guide.clear()                     # وصل: الخط الأصفر ما يزحم الضرب
	for i in GANG:
		var p := pl._free_near(CAMP + Vector2.from_angle(i * TAU / GANG + 0.5) * 4.0, 0.5)
		var b := Bandit.new(self, i)
		add_child(b)
		b.place(p, atan2(CAMP.x - p.x, CAMP.y - p.y))
		bandits.append(b)

func fell(b: Bandit, d: Vector3) -> void:
	bandits.erase(b); left -= 1
	for o in bandits: o.alert = true
	var x := Body.new()
	x.node = b; x.pose = b.pose
	_lay(x, b.position, b.rotation.y, d)

# ------------------------------------------------------------------ كل فريم: الواقعين واللمعات
func _process(dt: float) -> void:
	if main == null or not main.hud.started: return
	dt = minf(dt, 0.1)
	_fx(dt)
	if not running(): return
	for i in range(bodies.size() - 1, -1, -1):
		var b := bodies[i]
		_lie(b, dt)
		if b.t > LIE + 1.4: b.node.queue_free(); bodies.remove_at(i)
	_trial()
	for b in bandits.duplicate(): b.step(dt)
	if _later_load and _cool <= 0.0: _later_load = false; reload()

## القوائم مفتوحة: كل شي واقف
func running() -> bool: return WorldClock.running or still_ok
var still_ok := false                    # للاختبار (الساعة واقفة)

# ------------------------------------------------------------------ لمعة وخط ودخان وصوت
var _flashes: Array = []; var _lines: Array = []; var _puffs: Array = []
var _snd := {}
var _boom: Array[AudioStreamPlayer3D] = []
var _n := 0

func _make_fx() -> void:
	var soft := GradientTexture2D.new()
	soft.width = 64; soft.height = 64; soft.fill = GradientTexture2D.FILL_RADIAL; soft.fill_from = Vector2(0.5, 0.5); soft.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new(); gr.offsets = PackedFloat32Array([0.0, 0.35, 1.0]); gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	soft.gradient = gr
	for i in 4:
		var s := Sprite3D.new()
		s.texture = soft; s.billboard = BaseMaterial3D.BILLBOARD_ENABLED; s.pixel_size = 0.0075; s.modulate = Color("ffd27a")
		_flashes.append([s, 0.0]); add_child(s); s.visible = false
	for i in 12:
		var s := Sprite3D.new()
		s.texture = soft; s.billboard = BaseMaterial3D.BILLBOARD_ENABLED; s.pixel_size = 0.01
		_puffs.append([s, 0.0, Color.WHITE, 0.3]); add_child(s); s.visible = false
	var box := BoxMesh.new(); box.size = Vector3(0.022, 0.022, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(1.0, 0.86, 0.5, 0.75); m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	box.material = m
	for i in 8:
		var t := MeshInstance3D.new()
		t.mesh = box; t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lines.append([t, 0.0, Vector3.ZERO, Vector3.ZERO]); add_child(t); t.visible = false
	for n: String in ["gun_pistol", "gun_shotgun", "gun_rifle", "gun_dry", "gun_reload", "gun_hurt", "gun_hit"]:
		var a := AudioStreamPlayer.new(); a.stream = load("res://assets/sounds/%s.wav" % n); a.max_polyphony = 4
		add_child(a); _snd[n] = a
	for i in 3:
		var a := AudioStreamPlayer3D.new(); a.stream = load("res://assets/sounds/gun_rifle.wav"); a.unit_size = 18.0; a.max_distance = 260.0; a.max_polyphony = 3
		add_child(a); _boom.append(a)

## ورا شاشة التحميل: أول طلقة ما تعلّق
func warm(on: bool) -> void:
	var c := pl.cam.global_transform
	for l: Array in [_flashes, _puffs, _lines]: (l[0][0] as Node3D).visible = on; (l[0][0] as Node3D).position = c.origin - c.basis.z * 6.0

func _play(n: String, db: float, pitch := 1.0) -> void:
	var a: AudioStreamPlayer = _snd[n]
	a.volume_db = db; a.pitch_scale = pitch; a.play()

func _take(l: Array) -> Array: _n += 1; return l[_n % l.size()]
func _flash(p: Vector3, d: Vector3) -> void:
	var e := _take(_flashes); e[1] = 0.05
	(e[0] as Sprite3D).position = p + d * 0.10; (e[0] as Sprite3D).visible = true; (e[0] as Sprite3D).scale = Vector3.ONE * randf_range(0.8, 1.2)
func _tracer(a: Vector3, b: Vector3) -> void:
	var e := _take(_lines); e[1] = 0.0001; e[2] = a; e[3] = b
func _puff(p: Vector3, c: Color, r: float) -> void:
	var e := _take(_puffs); e[1] = 0.0001; e[2] = c; e[3] = r
	(e[0] as Sprite3D).position = p

func _fx(dt: float) -> void:
	for e: Array in _flashes:
		if e[1] > 0.0: e[1] -= dt; if e[1] <= 0.0: (e[0] as Node3D).visible = false
	for e: Array in _lines:                            # خط قصير بيجري على الدرب
		if e[1] <= 0.0: continue
		var a: Vector3 = e[2]; var b: Vector3 = e[3]
		var all := a.distance_to(b)
		var s := float(e[1]) * 260.0
		var t: Node3D = e[0]
		e[1] += dt
		if s > all or all < 0.5: e[1] = 0.0; t.visible = false; continue
		var p := a.lerp(b, s / all); var q := a.lerp(b, minf(1.0, (s + 7.0) / all))
		t.visible = true
		t.look_at_from_position((p + q) * 0.5, q + Vector3(0, 0.0001, 0), Vector3.UP if absf((q - p).normalized().y) < 0.98 else Vector3.RIGHT)
		t.scale.z = maxf(0.05, p.distance_to(q))
	for e: Array in _puffs:
		if e[1] <= 0.0: continue
		e[1] += dt
		var s: Sprite3D = e[0]
		var k := float(e[1]) / 0.45
		s.visible = k < 1.0
		if k >= 1.0: e[1] = 0.0; continue
		s.scale = Vector3.ONE * float(e[3]) * (1.0 + k * 1.8); s.modulate = Color(e[2] as Color, 0.85 * (1.0 - k))
		s.position.y += dt * 0.35
