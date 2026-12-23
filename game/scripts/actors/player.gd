class_name Player
extends Node3D
## الراعي (اللاعب): المشي والجري والقفز، ركوب الجمل والنزول، والكاميرا اللي بتتبعه.
## الإدخال بيجي من الكيبورد (PC) أو من Hud (جويستيك وأزرار التلفون).

const WALK := 5.5
const RUN := 11.5
## سرعات الجمل الحقيقية (1 وحدة = 1 م). الجويستيك: شوية → مشي هادئ، نصه → مشية سفر، للآخر → خبب.
## زرار «جري» / Shift → عدو.
const CAMEL_SLOW := 1.25        # مشي هادئ ~4.5 كم/س
const CAMEL_TRAVEL := 2.2       # مشية سفر ~8 كم/س
const CAMEL_TROT := 4.2         # خبب / هملجة ~15 كم/س
const CAMEL_GALLOP := 12.0      # عدو ~43 كم/س
const CAMEL_ACCEL := 2.4        # م/ث² (من الوقوف للعدو في ~5 ث)
const CAMEL_DECEL := 3.5
var ride_speed := 0.0
const JUMP_V := 7.0
const GRAVITY := 20.0

var human: ShepherdModel   # الموديل الجديد (Blender). القديم الإجرائي لسه في human.gd
var cam: Camera3D
var herd: Herd
var hud  # Hud

var pos := Vector3.ZERO
var vy := 0.0
var on_ground := true
var heading := PI
var speed := 0.0
var move_dir := Vector2.ZERO
var ride: Camel = null
var near_camel: Camel = null
var mount_t := 0.0
const MOUNT_DUR := 0.5
var _mt_from := Vector3.ZERO   # مكان الراعي لما بدا يركب/ينزل (عشان ينط بالراحة بدل ما «يتنقل»)
var _mt_t := 1.0
var ride_k := 0.0              # 0 ماشي، 1 راكب — بيتغير بالراحة (للكاميرا)

# الكاميرا
var yaw := PI * 0.25
var pitch := 0.24
var dist := 7.5
var _mouse_drag := false
## محاذاة الكاميرا وراه: بتبدأ بعد AUTO_GRACE ثانية من آخر سحب يدوي، بالراحة، ولما ماشي لقدام بس
## (لو ماشي على الجنب أو ناحية الكاميرا ما بتلف — عشان ما يلف في دوائر والجويستيك ما يتقلب).
## لو ما عجبتك: AUTO_ALIGN = false بيقفلها.
const AUTO_ALIGN := true
const AUTO_GRACE := 1.5
const AUTO_RAMP := 0.8          # ثواني لحدي ما توصل سرعتها الكاملة
const AUTO_RATE_WALK := 0.45    # راديان/ث
const AUTO_RATE_RIDE := 0.7
const AUTO_MAX_DIFF := 0.9      # ~50° — أكبر من كده ما بنلف
var _since_look := 99.0

func setup(camera: Camera3D, h: Herd, ui) -> void:
	cam = camera; herd = h; hud = ui
	human = ShepherdModel.new()
	add_child(human)

func place_at(x: float, z: float) -> void:
	pos = Vector3(x, WorldData.get_height(x, z), z)
	human.position = pos
	cam.position = pos + Vector3(6, 4, 6)
	herd.update(0.0, x, z)

## بداية من مكان مختار: نقطة فاضية (برّه الحيطان والخيران والحيشان)، وجمل من إبل الراعي واقف جنبها
func start_at(place: Dictionary) -> void:
	var c: Vector2 = place["pos"]
	var p := _free_near(c, 0.6)
	pos = Vector3(p.x, 0, p.y)
	if place["id"] != "home":
		for cm in herd.camels:
			if cm.owner_id != "player" or not cm.rideable: continue
			var q := _free_near(p + Vector2(2.6, 1.2), 1.3, 1.8)
			cm.position = Vector3(q.x, WorldData.get_height(q.x, q.y), q.y)
			cm.home = cm.position; cm.range_r = 1.5; cm.target = null; cm.wait = 40.0
			break
	place_at(p.x, p.y)
	yaw = atan2(p.x - c.x, p.y - c.y) if p.distance_to(c) > 3.0 else PI * 0.25
	heading = yaw + PI

func _free_near(c: Vector2, r: float, from := 0.0) -> Vector2:
	var W = WorldData
	for i in 700:
		var d := from + sqrt(float(i)) * 3.2
		var a := i * 2.39996
		var q := c + Vector2(cos(a), sin(a)) * d
		if not W.in_play(q.x, q.y) or W.khor_dist(q.x, q.y) < 14.0 or W.in_hafir(q.x, q.y, 3.0): continue
		if W.plot_at(q.x, q.y).z < 0.0 and not W.rect_sd(q.x, q.y, W.market) < 0.0: continue
		var ok := true
		for t in [Vector2.ZERO, Vector2(1.4, 0), Vector2(-1.4, 0), Vector2(0, 1.4), Vector2(0, -1.4)]:      # فسحة حواليهو
			var v := Vector3(q.x + t.x, 0, q.y + t.y)
			var w: Vector3 = Collision.collide(v, r)
			if Vector2(w.x - v.x, w.z - v.z).length() > 0.01: ok = false; break
		if ok: return q
	return c

# ------------------------------------------------------------------ إدخال الـ PC
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT: _mouse_drag = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: dist = maxf(3.5, dist * 0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: dist = minf(16.0, dist * 1.1)
	elif e is InputEventMouseMotion and _mouse_drag and e.device != InputEvent.DEVICE_ID_EMULATION:
		look(e.relative)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E: toggle_mount()
			KEY_M: if hud: hud.toggle_map()
			KEY_SPACE: if hud: hud.jump_pressed = true

func manual_look() -> void:
	_since_look = 0.0

func look(rel: Vector2) -> void:
	_since_look = 0.0
	yaw -= rel.x * 0.006
	pitch = clampf(pitch + rel.y * 0.004, -0.15, 1.2)

# ------------------------------------------------------------------ الركوب
## السرعة اللي الجمل عايز يوصلها حسب الجويستيك (mag 0..1) وزرار الجري
func _camel_target(mag: float, running: bool) -> float:
	if mag < 0.01: return 0.0
	if running: return lerpf(CAMEL_TROT, CAMEL_GALLOP, clampf((mag - 0.3) / 0.6, 0.0, 1.0))
	if mag < 0.35: return CAMEL_SLOW * mag / 0.35
	if mag < 0.7: return lerpf(CAMEL_SLOW, CAMEL_TRAVEL, (mag - 0.35) / 0.35)
	return lerpf(CAMEL_TRAVEL, CAMEL_TROT, (mag - 0.7) / 0.3)

func toggle_mount() -> void:
	if mount_t > 0: return
	if ride:
		# النزول على الجنب اليمين للجمل
		var h := ride.rotation.y
		var side := Vector3(cos(h), 0, -sin(h))
		pos = ride.position - side * 1.8
		pos.y = WorldData.get_height(pos.x, pos.z)
		heading = h; vy = 0
		ride.ridden = false; ride.home = ride.position; ride.wait = randf_range(4, 9); ride.target = null
		ride = null; speed = 0
	elif near_camel:
		ride = near_camel; ride.ridden = true; ride.target = null
		ride_speed = 0.0
		if hud: hud.run_on = false
	else: return
	mount_t = MOUNT_DUR
	_mt_from = human.position; _mt_t = 0.0

## الركوب/النزول: الراعي بيتحرك في قوس من مكانه القديم للمكان الجديد بدل ما يتنقل فجأة
func _mount_blend(target: Vector3) -> Vector3:
	if _mt_t >= 1.0: return target
	var e := smoothstep(0.0, 1.0, _mt_t)
	return _mt_from.lerp(target, e) + Vector3(0, sin(_mt_t * PI) * 0.7, 0)

# ------------------------------------------------------------------ كل فريم
func _process(dt: float) -> void:
	if hud == null or not hud.started: return
	var inp: Vector2 = hud.joy
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): inp.y += 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): inp.y -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): inp.x += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): inp.x -= 1
	var mag := minf(1.0, inp.length())
	var running: bool = hud.run_on or Input.is_physical_key_pressed(KEY_SHIFT)
	var target_speed := _camel_target(mag, running) if ride else (RUN if running else WALK) * mag
	mount_t = maxf(0, mount_t - dt)
	_mt_t = minf(1.0, _mt_t + dt / MOUNT_DUR)
	ride_k = move_toward(ride_k, 1.0 if ride else 0.0, dt / 0.6)
	var sy := sin(yaw)
	var cy := cos(yaw)
	var m := Vector2(-sy * inp.y + cy * inp.x, -cy * inp.y - sy * inp.x)
	var ml := m.length()
	var P := pos

	if ride:
		# التحكم في الجمل: يلف ببطء ويمشي في اتجاهه
		var c := ride
		var want := 0.0
		if ml > 0.01:
			m /= ml
			var diff := angle_difference(c.rotation.y, atan2(m.x, m.y))
			# كل ما أسرع كل ما يلف أبطأ (الجمل ما بيلف حاد وهو عادي)
			var turn := lerpf(3.0, 1.1, clampf(ride_speed / CAMEL_GALLOP, 0.0, 1.0))
			c.rotation.y += diff * minf(1, dt * turn)
			want = target_speed * maxf(0, cos(diff))
		ride_speed = move_toward(ride_speed, want, dt * (CAMEL_ACCEL if want > ride_speed else CAMEL_DECEL))
		c.position.x += sin(c.rotation.y) * ride_speed * dt
		c.position.z += cos(c.rotation.y) * ride_speed * dt
		c.step(dt, ride_speed)
		var cp := Collision.collide(c.position, 1.1)
		cp = WorldData.clamp_play(cp)
		cp.y = WorldData.get_height(cp.x, cp.z)
		c.position = cp
		hud.jump_pressed = false
		# الراكب فوق الحوية: الورك في نقطة القعدة
		human.rotation.y = c.rotation.y
		human.animate(dt, 0, false, true, c.gait, c.bob)
		human.position = _mount_blend(c.seat_position() - human.global_transform.basis * human.ride_hip_offset())
		pos = cp; heading = c.rotation.y
		P = cp
	else:
		# تسارع وتباطؤ ناعم
		speed = lerpf(speed, target_speed, 1.0 - exp(-dt * (7.0 if target_speed > speed else 10.0)))
		if ml > 0.01:
			m /= ml; move_dir = m
			heading += angle_difference(heading, atan2(m.x, m.y)) * minf(1, dt * 13)
		P.x += move_dir.x * speed * dt
		P.z += move_dir.y * speed * dt
		P = Collision.collide(P, 0.4)
		P = WorldData.clamp_play(P)
		var ground := WorldData.get_height(P.x, P.z)
		if hud.jump_pressed and on_ground: vy = JUMP_V; on_ground = false
		hud.jump_pressed = false
		vy -= GRAVITY * dt
		P.y += vy * dt
		if P.y <= ground: P.y = ground; vy = 0; on_ground = true
		elif on_ground and P.y - ground < 0.6: P.y = ground; vy = 0   # التصاق بالمنحدرات
		else: on_ground = false
		pos = P
		human.position = _mount_blend(P)
		human.rotation.y = heading
		human.animate(dt, speed, not on_ground and P.y - ground > 0.3)

	herd.update(dt, P.x, P.z)      # القطيع بيتجول ويقعد على الأرض
	# البحث عن جمل قريب
	near_camel = null if ride else herd.nearest_camel(P, 4.2)
	if hud.mount_pressed: hud.mount_pressed = false; toggle_mount()
	hud.set_mount_label("انزل من الجمل" if ride else ("اركب الجمل" if near_camel else ""))
	hud.jump_visible(ride == null)

	# الكاميرا
	_since_look += dt
	var mv := ride_speed if ride else speed   # سرعة الحركة الحالية (راكب أو ماشي)
	if AUTO_ALIGN and not _mouse_drag and _since_look > AUTO_GRACE and mv > 0.8:
		var behind := heading + PI                  # الكاميرا ورا الاتجاه اللي ماشي فيه
		var diff := angle_difference(yaw, behind)
		if absf(diff) < AUTO_MAX_DIFF:
			var w := clampf((_since_look - AUTO_GRACE) / AUTO_RAMP, 0.0, 1.0)
			var rate := (AUTO_RATE_RIDE if ride else AUTO_RATE_WALK) * w * clampf(mv / 5.0, 0.3, 1.0)
			yaw += clampf(diff, -rate * dt, rate * dt)
	var rk := smoothstep(0.0, 1.0, ride_k)
	var look_h := lerpf(1.6, 3.0, rk)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var d := dist * (1.3 if aspect < 1 else 1.0) * lerpf(1.0, 1.45, rk)
	var cpch := cos(pitch)
	var look_at_p := Vector3(P.x, P.y + look_h, P.z)
	var want := Vector3(P.x + sin(yaw) * cpch * d, P.y + look_h + sin(pitch) * d, P.z + cos(yaw) * cpch * d)
	want = WorldData.clamp_cam(want)   # الكاميرا ما بتطلع برّه حدود world.json
	# ما تدخل في الأرض: نشوف الأرض على طول الخط من الراعي للكاميرا ونرفعها لو في تلّة في النص
	for f in [0.35, 0.6, 0.8, 1.0]:
		var q: Vector3 = look_at_p.lerp(want, f)
		var lift: float = WorldData.get_height(q.x, q.z) + 0.7 - q.y
		if lift > 0: want.y += lift / f
	cam.position = cam.position.lerp(want, 1.0 - exp(-dt * 10))
	cam.position.y = maxf(cam.position.y, WorldData.get_height(cam.position.x, cam.position.z) + 0.45)
	cam.look_at(look_at_p)
