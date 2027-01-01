class_name Player
extends Node3D
## الراعي (اللاعب): المشي والجري والقفز، ركوب الجمل والنزول، والكاميرا اللي بتتبعه.
## الإدخال بيجي من الكيبورد (PC) أو من Hud (جويستيك وأزرار التلفون).

const WALK := 5.5
const RUN := 11.5
## سرعات الجمل: الحقيقية × Pace.K (صاحب اللعبة طلبها أسرع). الجويستيك: شوية → مشي هادئ، نصه → مشية سفر، للآخر → خبب.
## زرار «جري» / Shift → عدو.
const CAMEL_SLOW := 1.25 * Pace.K     # مشي هادئ ~7 كم/س
const CAMEL_TRAVEL := 2.2 * Pace.K    # مشية سفر ~13 كم/س
const CAMEL_TROT := 4.2 * Pace.K      # خبب / هملجة ~25 كم/س
const CAMEL_GALLOP := 12.0 * Pace.K   # عدو ~71 كم/س
const CAMEL_ACCEL := 2.4 * Pace.K        # م/ث² (من الوقوف للعدو في ~5 ث)
const CAMEL_DECEL := 3.5 * Pace.K
var ride_speed := 0.0
const JUMP_V := 7.0
const GRAVITY := 20.0

var traffic: Traffic
var fight: Gunfight            # السلاح وضرب النار (ساحة السواقة من غيرو). null أو ما في يدو سلاح: كل شي هنا زي ما كان
var fallen := false            # دمو خلص: واقع (gunfight.gd)
var human: ShepherdModel   # الموديل الجديد (Blender). القديم الإجرائي لسه في human.gd
var hero := ""             # الشخصية المختارة: id من FrontMenu.CHARACTERS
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
var moto: Motorbike             # موتر الراعي (واحد في العالم)
var fleet: Array[Motorbike] = []  # الموتر وعربياتو
var veh: Motorbike              # الراكبها هسه، أو أقرب واحدة
var on_moto := false            # سايق (موتر أو عربية)
var near_moto := false
var _key_turn := 0.0            # أسهم التلفون والكيبورد: الدركسون بيلف بالراحة
var _get_off := false           # طلب النزول وهو ماشي: بنفرمل أول
var mount_t := 0.0
const MOUNT_DUR := 0.5
var _mt_from := Vector3.ZERO   # مكان الراعي لما بدا يركب/ينزل (عشان ينط بالراحة بدل ما «يتنقل»)
var _mt_t := 1.0
var ride_k := 0.0              # 0 ماشي، 1 راكب — بيتغير بالراحة (للكاميرا)

var _lying := Transform3D()       # راقد في السرير (ui/rest_panel.gd)
var lying := false
var sitting := false              # قاعد على طرف السرير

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
	moto = Motorbike.new(h)
	add_child(moto)
	fleet = [moto]; moto.fleet = fleet; veh = moto
	set_hero(str(DebugShot.args.get("char", "shepherd")))

## عربية من عربياتو، أو null لو ما عندو
func car(k: String) -> Motorbike:
	for f in fleet: if f.kind == k: return f
	return null

## عربية جديدة (أو نفسها لو موجودة) في النقطة دي
func give_car(k: String, p: Vector2, ry: float) -> Motorbike:
	var c := car(k)
	if c == null:
		c = Car.new(herd, k)
		c.traffic = traffic; c.fleet = fleet
		add_child(c)
		fleet.append(c)
	c.place(p, ry)
	return c

func drop_car(k: String) -> void:
	var c := car(k)
	if c == null or c == moto: return
	if veh == c: veh = moto
	fleet.erase(c); c.queue_free()

## مكان فاضي لعربية جنب النقطة دي
func park_car(k: String, c: Vector2, from := 7.0) -> Motorbike:
	var q := _free_near(c, 2.4, from)
	var to := c - q
	return give_car(k, q, atan2(to.x, to.y) + PI * 0.5)

## الراعي الجديد (herder_model.gd). للرجوع للقديم: OLD_HERDER = true، وللتجربة بس: --herder=old
const OLD_HERDER := false
static func herder() -> ShepherdModel: return ShepherdModel.new() if OLD_HERDER or DebugShot.args.get("herder", "") == "old" else HerderModel.new()

## يبدّل شكل اللاعب (من شاشة البداية أو الحفظة). ما بيتنادى وهو راكب
func set_hero(id: String) -> void:
	if id == hero: return
	var old := human
	human = YoungManModel.new() if id == "young_man" else herder()
	hero = "young_man" if id == "young_man" else "shepherd"
	moto.has_stick = hero == "shepherd" and not human is HerderModel      # الراعي الجديد ما عندو عصاية
	add_child(human)
	if old:
		human.transform = old.transform
		old.queue_free()

func place_at(x: float, z: float) -> void:
	pos = Vector3(x, WorldData.get_height(x, z), z)
	if lying: lying = false; sitting = false; human.rotation = Vector3.ZERO      # كان راقد: الجسم يقيف عدل، وإلا بيمشي وهو راقد
	human.position = pos
	cam.position = pos + Vector3(6, 4, 6)
	if not on_moto and not hud.started: park_moto(Vector2(x, z), heading)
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
	park_moto(p, heading)
	drop_car("buffalo"); park_car("cruiser", p)
	yaw = atan2(p.x - c.x, p.y - c.y) if p.distance_to(c) > 3.0 else PI * 0.25
	heading = yaw + PI

## الموتر واقف جنب النقطة دي في مكان فاضي
func park_moto(c: Vector2, ry: float) -> void:
	var q := _free_near(c, 0.9, 3.4)
	moto.place(q, ry + 0.6)

## السرعة الحالية (ماشي، فوق جمل، أو فوق موتر)
func cur_speed() -> float: return absf(veh.v) if on_moto else (ride_speed if ride else speed)

func _free_near(c: Vector2, r: float, from := 0.0) -> Vector2:
	var W = WorldData
	for i in 700:
		var d := from + sqrt(float(i)) * 3.2
		var a := i * 2.39996
		var q := c + Vector2(cos(a), sin(a)) * d
		if not W.in_play(q.x, q.y) or W.khor_dist(q.x, q.y) < 14.0 or W.in_hafir(q.x, q.y, 3.0): continue
		if W.plot_at(q.x, q.y).z < 0.0 and not W.rect_sd(q.x, q.y, W.market) < 0.0 and W.station_at(q.x, q.y).is_empty(): continue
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
		if fight and fight.drawn and e.button_index == MOUSE_BUTTON_LEFT: fight.trigger(e.pressed); _mouse_drag = e.pressed or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT); return      # السلاح في يدو: الشمال يضرب واليمين يصوّب
		if fight and e.button_index == MOUSE_BUTTON_RIGHT and not hud.touch:
			fight.set_aim(e.pressed)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if e.pressed and fight.drawn else Input.MOUSE_MODE_VISIBLE
		if e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT: _mouse_drag = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: dist = maxf(3.5, dist * 0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: dist = minf(16.0, dist * 1.1)
	elif e is InputEventMouseMotion and _mouse_drag and e.device != InputEvent.DEVICE_ID_EMULATION:
		look(e.relative)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E: toggle_mount()
			KEY_F: if hud and hud.started and not hud.life_panel.visible and not hud.phone.visible and not hud.talk_panel.visible: hud.life.act()
			KEY_M: if hud: hud.toggle_map()
			KEY_R: if hud: hud.stuck.go()
			KEY_V: if hud: hud.next_view()
			KEY_Q: if fight and hud.started: fight.next()
			KEY_G: if fight: fight.reload()
			KEY_1, KEY_2, KEY_3: if fight and hud.started: fight.draw_gun(Arms.IDS[e.physical_keycode - KEY_1])
			KEY_SPACE: if hud: hud.jump_pressed = true
			KEY_SHIFT: if on_moto: veh.high = not veh.high

func manual_look() -> void:
	_since_look = 0.0

func look(rel: Vector2) -> void:
	_since_look = 0.0
	if inside:                                       # جوه العربية: بيلفّ راسو بس
		_eye_look = (_eye_look - Vector2(rel.x * 0.005, rel.y * 0.004)).clamp(Vector2(-1.3, -0.55), Vector2(1.3, 0.45))
		return
	yaw -= rel.x * 0.006
	if fight and fight.aiming: pitch = clampf(pitch + rel.y * 0.0026, -0.5, 0.9); yaw += rel.x * 0.0022; return      # مصوّب: أهدا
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
	if on_moto:
		if absf(veh.v) > 1.5: _get_off = true; return       # يفرمل ويقيف، وبعدها ينزل
		_leave_moto()
	elif ride:
		# النزول على الجنب اليمين للجمل
		var h := ride.rotation.y
		var side := Vector3(cos(h), 0, -sin(h))
		pos = ride.position - side * 1.8
		pos.y = WorldData.get_height(pos.x, pos.z)
		heading = h; vy = 0
		ride.ridden = false; ride.home = ride.position; ride.wait = randf_range(4, 9); ride.target = null
		ride = null; speed = 0
	elif near_moto:
		on_moto = true; near_moto = false; _get_off = false
		_key_turn = 0.0
		veh.mount()
		if hud: hud.run_on = false
	elif near_camel:
		ride = near_camel; ride.ridden = true; ride.target = null
		ride_speed = 0.0
		if hud: hud.run_on = false
	else: return
	mount_t = MOUNT_DUR
	_mt_from = human.position; _mt_t = 0.0
	show_cargo()

## الأمانة: على ضهرو وهو ماشي، وعلى الجمل أو ورا الموتر وهو راكب
func show_cargo() -> void: human.show_cargo(ride == null and not on_moto)

func _leave_moto() -> void:
	on_moto = false; _get_off = false
	veh.dismount()
	heading = veh.heading()
	var left := Vector3(cos(heading), 0, -sin(heading))
	var ahead := Vector3(sin(heading), 0, cos(heading)) * veh.door.y
	pos = veh.position + left * veh.door.x + ahead
	var free := Collision.collide(pos, 0.4)
	if free.distance_to(pos) > 0.3: pos = Collision.collide(veh.position - left * veh.door.x + ahead, 0.4)
	else: pos = free
	pos.y = WorldData.get_height(pos.x, pos.z)
	speed = 0.0; vy = 0.0; on_ground = true
	human.rotation = Vector3(0, heading, 0)
	human.set_moto(veh, 0.0)

## السواقة (موتر أو عربية). طرق التحكم في التلفون (GraphicsSettings.moto_ctl):
##   arrows:  سهمين كبار بالإبهام الشمال، والبنزين والفرامل ويد باليمين (زي GTA)
##   wheel:   دركسون بيتلف بالإصبع
##   tilt:    ميلان التلفون نفسو (الميزان)
##   buttons: الجويستيك يمين وشمال بس، والبنزين والفرامل أزرار باليد التانية
##   stick:   الجويستيك لوحدو: تمشي في الاتجاه البتأشر عليهو، وتسحبو لورا يفرمل
func _drive_moto(dt: float, inp: Vector2) -> void:
	var moto := veh
	var gas := 1.0 if hud.gas_on else 0.0
	var brake := 1.0 if hud.brake_on else 0.0
	var pull := 1.0 if hud.hand_on or Input.is_physical_key_pressed(KEY_SPACE) else 0.0
	var turn := 0.0
	var ctl: String = GraphicsSettings.moto_ctl if hud.touch else "keys"
	if ctl == "stick":
		var mag := minf(1.0, inp.length())
		if mag > 0.05:
			var diff := angle_difference(moto.heading(), yaw + PI - atan2(inp.x, inp.y))
			if absf(diff) > 2.2 and moto.v > 1.0: brake = maxf(brake, mag)
			elif absf(diff) > 2.2 and moto.v <= 1.0 and inp.y < -0.7: brake = maxf(brake, mag)
			else:
				gas = mag * lerpf(1.0, 0.35, clampf(absf(diff) / 1.6, 0.0, 1.0))
				# رخّيت الجويستيك: المكنة بتمسك أكتر من العادي، لأنو ما في زرار بنزين ترفع منو
				if brake <= 0.0 and moto.v > moto.limit * gas + 1.0: brake = clampf((moto.v - moto.limit * gas) / 8.0, 0.0, 0.45)
				turn = clampf(-diff * 2.3, -1.0, 1.0)
				turn = signf(turn) * lerpf(absf(turn), turn * turn, 0.5)       # وسطو هادي
	elif ctl in ["arrows", "keys"]:
		# ضغطة خفيفة = تعديل صغير، والضغطة الطويلة بتلف للآخر. ولما يفك، الدركسون بيرجع براهو
		var to: float = clampf(inp.x, -1.0, 1.0) if ctl == "keys" else hud.moto_hud.steer()
		var quick := lerpf(16.0, 9.0, clampf(moto.v / (26.0 * Pace.K), 0.0, 1.0))
		_key_turn = move_toward(_key_turn, to, dt * (18.0 * (GraphicsSettings.steer_k() if _key_turn == 0.0 else 1.0) if to == 0.0 or signf(to) != signf(_key_turn) else quick * GraphicsSettings.steer_k()))
		turn = _key_turn
		if ctl == "keys": gas = maxf(gas, maxf(0.0, inp.y)); brake = maxf(brake, maxf(0.0, -inp.y))
	elif ctl in ["wheel", "tilt"]: turn = hud.moto_hud.steer()
	else:
		# وسط الجويستيك هادي عشان التعديلات الصغيرة، والطرف للّفات
		turn = signf(inp.x) * lerpf(absf(inp.x), inp.x * inp.x, 0.5)
	if _get_off: gas = 0.0; brake = 1.0 if moto.v > 0.05 else 0.0
	if brake > 0.0: gas = 0.0
	if _get_off: pull = 0.0
	moto.sound.horn(hud.horn_on or Input.is_physical_key_pressed(KEY_H))
	moto.drive(dt, gas, brake, clampf(turn, -1.0, 1.0), pull)
	pos = moto.position; heading = moto.heading()
	human.global_transform.basis = moto.global_transform.basis
	human.animate(dt, 0.0, false, true)
	human.position = _mount_blend(moto.seat_position() - human.global_transform.basis * human.ride_hip_offset())
	human.set_moto(moto, ride_k, dt)
	if _get_off and absf(moto.v) <= 1.5: _get_off = false; toggle_mount()

## الركوب/النزول: الراعي بيتحرك في قوس من مكانه القديم للمكان الجديد بدل ما يتنقل فجأة
func _mount_blend(target: Vector3) -> Vector3:
	if _mt_t >= 1.0: return target
	var e := smoothstep(0.0, 1.0, _mt_t)
	return _mt_from.lerp(target, e) + Vector3(0, sin(_mt_t * PI) * 0.7, 0)

## السرير في بيتو: يرقد على ضهرو، وراسو على المخدة
func lie_down(h: Dictionary) -> void:
	var b := Homes.bed(h)
	var a: float = WorldData.plots[Homes.plot_of(h["id"]) * 6 + 4]
	var foot := b + Vector2(sin(a), cos(a)) * 0.88
	_lying = Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(foot.x, WorldData.get_height(b.x, b.y) + 0.74, foot.y))
	lying = true; speed = 0.0

## الصحيان: قاعد على طرف السرير وشّو لبرّه، وبعد شوية بيقيف (rest_panel بينادي get_up)
func sit_up(h: Dictionary) -> void:
	var b := Homes.bed(h)
	var s := Homes.bedside(h)
	var d := (s - b).normalized()
	var a := atan2(d.x, d.y)
	var edge := b + d * SIT_EDGE
	_lying = Transform3D(Basis(Vector3.UP, a), Vector3(edge.x, WorldData.get_height(b.x, b.y) + SIT_H, edge.y))
	lying = true; sitting = true; speed = 0.0
	pos = Vector3(s.x, WorldData.get_height(s.x, s.y), s.y)
	heading = a; yaw = a + PI
	cam.position = pos + Vector3(sin(yaw), 0.9, cos(yaw)) * 3.0

const SIT_EDGE := 0.42
const SIT_H := 0.6                # سطح السرير
## slow = قام من القعدة: الجسم بيتحرك بالراحة من طرف السرير لمكان وقفتو، والكاميرا زي ما هي
func get_up(h: Dictionary, slow := false) -> void:
	var p := Homes.bedside(h)
	if slow and sitting:
		_mt_from = human.position; _mt_t = 0.0
		lying = false; sitting = false
		human.rotation = Vector3(0, heading, 0)
		return
	place_at(p.x, p.y)
	heading = WorldData.plots[Homes.plot_of(h["id"]) * 6 + 4]
	yaw = heading + PI

# ------------------------------------------------------------------ كل فريم
func _process(dt: float) -> void:
	if hud == null or not hud.started: return
	if lying:
		human.animate(dt, 0.0, false, sitting)
		human.transform = _lying
		if sitting: human.position -= _lying.basis * human.ride_hip_offset()
		_camera(dt, pos)
		return
	if fallen:
		human.animate(dt, 0.0)
		fight.fallen_step(dt)
		_camera(dt, pos)
		return
	if fight: fight.step(dt)
	var armed := fight != null and fight.aiming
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
	ride_k = move_toward(ride_k, 1.0 if ride or on_moto else 0.0, dt / 0.6)
	var sy := sin(yaw)
	var cy := cos(yaw)
	var m := Vector2(-sy * inp.y + cy * inp.x, -cy * inp.y - sy * inp.x)
	var ml := m.length()
	var P := pos

	if on_moto:
		_drive_moto(minf(dt, 0.1), inp)        # لو التلفون وقف لحظة، المركبة ما تنط لقدام
		hud.jump_pressed = false
		P = pos
	elif ride:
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
		c.step(dt, ride_speed)
		var cp := c.position
		var n := maxi(1, ceili(ride_speed * dt / 0.7))      # خطوات صغيرة: في العدو ما ينط فوق حيطة رفيعة
		for i in n:
			cp += Vector3(sin(c.rotation.y), 0, cos(c.rotation.y)) * ride_speed * dt / n
			cp = Collision.collide(traffic.push(cp, 1.0) if traffic else cp, 1.1)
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
		if armed: target_speed = minf(target_speed, Gunfight.AIM_SPEED * mag)
		speed = lerpf(speed, target_speed, 1.0 - exp(-dt * (7.0 if target_speed > speed else 10.0)))
		if ml > 0.01:
			m /= ml; move_dir = m
			if not armed: heading += angle_difference(heading, atan2(m.x, m.y)) * minf(1, dt * 13)
		if armed: heading = fight.hips(dt, heading)
		P.x += move_dir.x * speed * dt
		P.z += move_dir.y * speed * dt
		if traffic: P = traffic.push(P, 0.35)
		P = Collision.collide(P, 0.4)
		if mount_t <= 0.0: for f in fleet: P = f.shove(P, 0.4)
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
		if armed and fight.back: human.ap.speed_scale *= -1.0
	for f in fleet: if not on_moto or f != veh: f.idle(dt)

	herd.update(dt, P.x, P.z)      # القطيع بيتجول ويقعد على الأرض
	# البحث عن جمل قريب
	near_camel = null if ride or on_moto else herd.nearest_camel(P, 4.2)
	if not on_moto:
		var md := 1e9
		for f in fleet: if f.gap(P) < md: md = f.gap(P); veh = f
		near_moto = not ride and md < 2.4
		if near_moto and near_camel and Vector2(near_camel.position.x - P.x, near_camel.position.z - P.z).length() < md + 0.4: near_moto = false
	else: near_moto = false
	var far_one := ride == null and not on_moto and not near_moto and near_camel == null       # ما في شي يتركب: الزرار بينادي
	if hud.mount_pressed:
		hud.mount_pressed = false
		if not far_one: toggle_mount()
		elif is_instance_valid(hud.life.book.near_call): hud.life.book.call_camel(hud.life.book.near_call)
	hud.set_moto(on_moto, veh)
	if on_moto or ride: hud.set_mount_label("انزل", "down")
	elif near_moto: hud.set_mount_label("اركب " + veh.label, veh.icon)
	else: hud.set_mount_label(hud.life.book.ride_label(near_camel) if near_camel else hud.life.book.call_label(), "camel")
	hud.jump_visible(ride == null and not on_moto)

	_camera(dt, P)
	if fight: fight.after(dt)

var _moto_cam := false
const FOV := 62.0
const FOV_FAST := 74.0           # الصورة بتوسع مع السرعة
const MOTO_GRACE := 0.9
const CAM_IN := 30.0             # م/ث: أسرع قربة للكاميرا قدام حيطة وهو سايق
var _cam_far := Vector3.ZERO     # مكانها لو ما في حيطان
var _cam_out := Vector3.INF      # آخر مكان ختّيناها فيه (لو اتغيّر، يبقى القائمة أو البداية نقلتها)
var _cam_k := 1.0                # كم من المسافة فاضي قبل الحيطة

# ------------------------------------------------------------------ مقعد السواق
const FOV_EYE := 64.0
const DIP := 0.16                # نص زمن الغمضة بين المنظورين
var inside := false              # الكاميرا هسه جوه العربية
var _eye_look := Vector2.ZERO    # لفّة راسو: يمين/شمال، فوق/تحت
var _eye_tilt := Vector2.ZERO    # ميلان العربية بعد التنعيم: وشّها، جنبها
var _dip := 0.0                  # 1 ← 0 قبل التبديل، وبعدها 0 ← −1

func wants_inside() -> bool: return GraphicsSettings.inside and on_moto and veh is Car and (veh as Car).has_inside() and ride_k >= 1.0 and not lying

## التبديل: الكاميرا بتقرّب، الصورة بتغمّض لحظة، وبتفتح في المنظور التاني. نزل من العربية = تبديل طوالي
func _switch_view(dt: float) -> void:
	var want := wants_inside()
	if inside and not (on_moto and veh is Car): _enter(false); _dip = -0.001
	elif inside and ((veh as Car).cockpit == null or not (veh as Car).cockpit.visible or not human.first_person): inside = false; _enter(true)      # بدّل العربية (ساحة السواقة) أو الشخصية
	elif want != inside and _dip <= 0.0: _dip = 1.0
	if _dip > 0.0:
		_dip -= dt / DIP
		if _dip <= 0.0: _enter(want); _dip = -0.001
	elif _dip < 0.0:
		_dip -= dt / DIP
		if _dip <= -1.0: _dip = 0.0
	hud.blink(0.0 if _dip == 0.0 else 1.0 - absf(_dip))

func _enter(on: bool) -> void:
	if on == inside: return
	inside = on
	_eye_look = Vector2.ZERO
	for c in fleet: if c is Car: (c as Car).set_inside(on and c == veh)
	human.set_first_person(on)
	cam.near = 0.08 if on else 0.3
	if on: _eye_tilt = _tilt_of(veh); cam.fov = 56.0; _eye_camera(0.0)
	else:
		yaw = heading + PI; pitch = clampf(pitch, 0.05, 0.5); cam.fov = FOV - 6.0
		cam.position = pos + Vector3(sin(yaw) * cos(pitch) * dist, 2.0 + sin(pitch) * dist, cos(yaw) * cos(pitch) * dist)
	hud.view_changed()

static func _tilt_of(m: Node3D) -> Vector2: return Vector2(asin(clampf(m.global_basis.z.y, -0.9, 0.9)), asin(clampf(m.global_basis.x.y, -0.9, 0.9)))

## العين ثابتة في مكانها في الكبينة (فالطبلون ما بيهتز)، والراس بيلحق ميلان العربية بالراحة (فالمطبات ما بترجّ الصورة)
func _eye_camera(dt: float) -> void:
	var c := veh as Car
	_eye_tilt = _eye_tilt.lerp(_tilt_of(c), 1.0 - exp(-dt * 7.0))
	if not _mouse_drag and _since_look > MOTO_GRACE and absf(c.v) > 0.5: _eye_look = _eye_look.lerp(Vector2.ZERO, 1.0 - exp(-dt * 3.5))
	_eye_turn = lerpf(_eye_turn, -c.steer * 0.12 * smoothstep(1.0, 8.0, absf(c.v)), 1.0 - exp(-dt * 4.0))      # بيبصّ شوية جوه اللفّة
	yaw = c.heading() + PI                            # الجويستيك والخريطة الصغيرة بيمشوا على وش العربية
	cam.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _eye_tilt.x) * Basis(Vector3.BACK, -_eye_tilt.y) * Basis(Vector3.UP, _eye_look.x + _eye_turn) * Basis(Vector3.RIGHT, _eye_look.y - 0.16)
	cam.global_position = c.global_transform * c.cockpit.eye
	cam.fov = lerpf(cam.fov, FOV_EYE, 1.0 - exp(-dt * 7.0))
	_cam_out = cam.position
	if c.shake > 0.0: cam.rotate_object_local(Vector3.BACK, sin(Time.get_ticks_msec() * 0.04) * 0.010 * c.shake)
var _eye_turn := 0.0

func _camera(dt: float, P: Vector3) -> void:
	_since_look += dt
	_switch_view(dt)
	if inside: _eye_camera(dt); return
	var moto := veh
	var fov := FOV - (8.0 * (1.0 - _dip) if _dip > 0.0 else 0.0)
	if on_moto:
		# ورا الموتر طوالي، وبتلف معاهو بالراحة. السحب باليد بيوقفها شوية
		fov = lerpf(FOV, FOV_FAST, smoothstep(6.0, Motorbike.ROAD, moto.v))
		if not _mouse_drag and _since_look > MOTO_GRACE and moto.v > 0.5:
			# وبتبصّ شوية جوه اللفّة، زي عين السواق
			yaw += angle_difference(yaw, heading + PI - moto.steer * 0.13 * smoothstep(3.0, 14.0, moto.v)) * (1.0 - exp(-dt * 3.8 * clampf(moto.v / 5.0, 0.2, 1.0) * minf(1.0, (_since_look - MOTO_GRACE) / 0.6)))
	var ak := smoothstep(0.0, 1.0, fight.aim_k) if fight else 0.0      # مصوّب: الكاميرا فوق كتفو اليمين
	if ak > 0.0 and ride_k <= 0.0: fov = lerpf(fov, 48.0, ak)
	cam.fov = lerpf(cam.fov, fov, 1.0 - exp(-dt * (4.0 if ak <= 0.0 else 9.0)))
	var mv := ride_speed if ride else speed   # سرعة الحركة الحالية (راكب أو ماشي)
	if AUTO_ALIGN and not on_moto and not _mouse_drag and _since_look > AUTO_GRACE and mv > 0.8 and ak <= 0.0:
		var behind := heading + PI                  # الكاميرا ورا الاتجاه اللي ماشي فيه
		var diff := angle_difference(yaw, behind)
		if absf(diff) < AUTO_MAX_DIFF:
			var w := clampf((_since_look - AUTO_GRACE) / AUTO_RAMP, 0.0, 1.0)
			var rate := (AUTO_RATE_RIDE if ride else AUTO_RATE_WALK) * w * clampf(mv / 5.0, 0.3, 1.0)
			yaw += clampf(diff, -rate * dt, rate * dt)
	var rk := smoothstep(0.0, 1.0, ride_k)
	# بتتغيّر بس لما ride_k تكون صفر، عشان ركوب الجمل ونزولو يفضلو زي ما هم
	if on_moto: _moto_cam = true
	elif ride or ride_k <= 0.0: _moto_cam = false
	if _moto_cam: rk *= 0.25       # الموتر واطي: الكاميرا أقرب من كاميرا الجمل
	var look_h := lerpf(1.6, 3.0, rk)
	if _moto_cam: look_h += moto.cam_up * ride_k
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var d := dist * (1.3 if aspect < 1 else 1.0) * lerpf(1.0, 1.45, rk)
	if _moto_cam: d += moto.cam_back * ride_k
	if on_moto: d = maxf(d * 0.7, d - moto.v * 0.11 / Pace.K)      # الكاميرا بتتأخر مع السرعة، فبنقرّبها بنفس القدر
	if ak > 0.0:
		d = lerpf(d, 2.3, ak); look_h += 0.06 * ak
		if fight.lock == null and _since_look > 0.6: pitch = lerpf(pitch, minf(pitch, 0.05), 1.0 - exp(-dt * 6.0))      # ما يصوّب في الأرض
	var cpch := cos(pitch)
	var look_at_p := Vector3(P.x, P.y + look_h, P.z)
	if ak > 0.0:
		var out := look_at_p + Vector3(cos(yaw), 0, -sin(yaw)) * 0.62 * ak
		look_at_p = look_at_p.lerp(out, Collision.sight(look_at_p, out, 0.25))
	var want := Vector3(look_at_p.x + sin(yaw) * cpch * d, P.y + look_h + sin(pitch) * d, look_at_p.z + cos(yaw) * cpch * d)
	want = WorldData.clamp_cam(want)   # الكاميرا ما بتطلع برّه حدود world.json
	# ما تدخل في الأرض: نشوف الأرض على طول الخط من الراعي للكاميرا ونرفعها لو في تلّة في النص
	for f in [0.35, 0.6, 0.8, 1.0]:
		var q: Vector3 = look_at_p.lerp(want, f)
		var lift: float = WorldData.get_height(q.x, q.z) + 0.7 - q.y
		if lift > 0: want.y += lift / f
	if cam.position != _cam_out: _cam_far = cam.position; _cam_k = 1.0
	_cam_far = _cam_far.lerp(want, 1.0 - exp(-dt * 10 * (Pace.K if on_moto or ride else 1.0 + 1.8 * ak)))      # الراكب أسرع: الكاميرا تلحقو بنفس المسافة
	_cam_far.y = maxf(_cam_far.y, WorldData.get_height(_cam_far.x, _cam_far.z) + 0.45)
	# الحيطان والبيوت: تقرّب منو طوالي عشان ما تدخل فيها، وترجع بعيد بالراحة. الزاوية والتحكم زي ما هم
	var k := Collision.sight(look_at_p, _cam_far, 0.45)
	# في المركبة الصورة بتقرّب بسرعة لكن من غير نطّة: زمان الخبطة كانت بتبان كأنها نقلت المركبة لمكان تاني
	if on_moto and dt < 0.5 and k < _cam_k: _cam_k = maxf(k, _cam_k - CAM_IN * dt / maxf(look_at_p.distance_to(_cam_far), 1.0))
	else: _cam_k = k if k < _cam_k else lerpf(_cam_k, k, 1.0 - exp(-dt * 4.0))
	var at := look_at_p.lerp(_cam_far, _cam_k)
	var aim := look_at_p
	# قربت شديد (ضهرو على الحيطة): تطلع فوق راسو وتبص لقدام، بدل ما تدخل في جسمو
	var near := lerpf(1.9, 3.2, rk)
	var short := near - at.distance_to(look_at_p)
	if _cam_k < 0.999 and short > 0.0 and ak < 0.5:
		var up := at + Vector3(0, short * 1.1, 0)
		at = at.lerp(up, Collision.sight(at, up, 0.3))
		aim -= Vector3(sin(yaw), 0, cos(yaw)) * short * 0.6
	cam.position = at
	_cam_out = cam.position
	cam.look_at(aim)
	if on_moto and moto.shake > 0.0:
		cam.rotate_object_local(Vector3.BACK, sin(Time.get_ticks_msec() * 0.05) * 0.03 * moto.shake)
