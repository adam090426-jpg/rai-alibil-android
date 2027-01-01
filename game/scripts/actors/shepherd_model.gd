class_name ShepherdModel
extends Node3D
## الراعي الكردفاني الحقيقي (موديل Blender من art/characters/kordofan_shepherd → export/Kordofan_Shepherd.glb).
## نفس واجهة Human القديم: position / rotation.y / animate(dt, speed, air, ride, gait, ride_phase)،
## عشان player.gd ما يتغير. الحركات جاية من الـ glb: Pose_Stand (وقفة)، Anim_Walk_Staff (مشي بالعصا)،
## Pose_Ride (راكب فوق الحوية، الرجلين على جنبي السنام)، Pose_Lead (نص خطوة — في النطّة).
## لو الموديل اتعدل في Blender: انسخ الـ glb الجديد في نفس المكان بس.

## نسختين: الكاملة للكمبيوتر، والخفيفة للتلفون (scripts/11_lite_mesh.py ثم 12_lite_glb.js بيعملوها من الكاملة).
const FULL := "res://assets/characters/kordofan_shepherd/Kordofan_Shepherd.glb"
const LITE := "res://assets/characters/kordofan_shepherd_lite/Kordofan_Shepherd_Lite.glb"
const WALK := "Anim_Walk_Staff"
const IDLE := "Pose_Stand"
const RIDE := "Pose_Ride"
const AIR := "Pose_Lead"
const RUN := "Run"                   # من ملف براهو (scripts/07_run.gd)، الـ glb ما اتلمس
const RUN_RES := "res://assets/characters/kordofan_shepherd/Run.res"
const RUN_GROUND := 3.4              # سرعة الأرض في دورة الجري (م/ث)
const RUN_ON := 6.4                  # المشي العادي 5.5 والجري 11.5 (player.gd)
const RUN_OFF := 5.9
const WALK_CYCLE := 32.0 / 24.0      # ثانية — الدورة في Blender 32 فريم
const ANIM_SPEED := 2.2              # سرعة اللعب (م/ث) اللي الدورة فيها بسرعتها العادية
const SEAT_DROP := 0.09              # من مفصل الورك (عظمة root) لنقطة القعدة تحت (عظام الجلوس)

var model: Node3D
var ap: AnimationPlayer
var cur := ""
var skel: Skeleton3D
var _root_bone := -1
var _ride_anim := RIDE
var moto: MotoPose              # يدين في الدركسون (بيتعمل أول مرة يركب الموتر)
var _staff: Array = []          # [MeshInstance3D، المجسم بالعصاية، المجسم من غيرها]


func _init() -> void:
	model = (load(_path()) as PackedScene).instantiate()
	add_child(model)
	ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	_root_bone = skel.find_bone("root")
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_setup()
	if not _is_hero(): return
	alive = HeroLife.new()
	skel.add_child(alive)
	_life()

func _life() -> void: alive.setup(ap.has_animation(WALK))

## نَفَس ورمشة ولفّة راس (hero_life.gd). gaze = نقطة يعاين ليها، INF = قدامو
var alive: HeroLife
func _is_hero() -> bool: return true          # أمو وبشير ما محتاجين (folk_model.gd)
func gaze(p: Vector3) -> void: if alive: alive.look_to = p
func _feed(dt: float, speed: float, off: bool) -> void:
	if alive: alive.feed(dt, speed, not off and not first_person and (moto == null or moto.k <= 0.0))

## الحاجات الخاصة بالشخصية دي (YoungManModel بيبدّل _path و _setup و animate و _find_staff)
func _path() -> String: return LITE if Quality.hero_lite() else FULL

func _setup() -> void:
	if not ap.has_animation(RIDE): _ride_anim = "Pose_Sit_Rest"   # glb قديم بدون Pose_Ride
	var walk := ap.get_animation(WALK)
	walk.loop_mode = Animation.LOOP_LINEAR
	walk.length = WALK_CYCLE                     # الفريم الأخير نسخة من الأول — بنشيله عشان اللفة تبقى ناعمة
	var lib := ap.get_animation_library("")
	if not lib.has_animation(RUN): lib.add_animation(RUN, load(RUN_RES))
	var bag := model.find_child("Shepherd_WaterBag", true, false)
	if bag: bag.visible = false                  # السعن بيتعلّق في الجمل بعدين
	_play(IDLE, 0.0)


func _play(anim: String, blend := 0.25) -> void:
	if anim == cur: return
	cur = anim
	ap.play(anim, blend)


func animate(dt: float, speed: float, air := false, ride := false, _gait := 0.0, _ride_phase := 0.0) -> void:
	if ride:
		_play(_ride_anim, 0.35)
	elif air:
		_play(AIR, 0.15)
	elif speed > (RUN_OFF if cur == RUN else RUN_ON):
		_play(RUN, 0.18)
	elif speed > 0.4:
		_play(WALK, 0.2)
	else:
		_play(IDLE, 0.3)
	ap.speed_scale = clampf(speed / ANIM_SPEED, 0.6, 2.6) if cur == WALK else (clampf(speed / RUN_GROUND, 1.0, 2.1) if cur == RUN else 1.0)
	_feed(dt, speed, ride or air)


## راكب الموتر: k من 0 لـ 1. العصاية بتختفي من يدو (مربوطة في الموتر)
var _moto_bar := 0.0
var _moto_settled := 0.0
var first_person := false       # الكاميرا في عيونو: راسو ما بيترسم، ويدينو بيلحقو الدركسون بدقة (player.gd)
func set_first_person(on: bool) -> void:
	if on == first_person: return
	first_person = on; _moto_settled = 0.0
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false): mi.layers = Cockpit.OWN if on else 1
	if moto: moto.lean = -0.42 if on else 0.16; moto.eyes = on
	if not on: _head(1.0)

func _head(k: float) -> void:
	var i := neck_bone()
	if i >= 0: skel.set_bone_pose_scale(i, Vector3.ONE * k)

## الهيكل الخفيف عضماتو أقل
func neck_bone() -> int:
	for n: String in ["neck01", "neck02", "neck03", "head"]:
		var i := skel.find_bone(n)
		if i >= 0: return i
	return -1

func set_moto(bike: Motorbike, k: float, dt := 0.0) -> void:
	if moto == null:
		if k <= 0.0: return
		moto = MotoPose.new()
		_find_staff()
	var on := k > 0.0
	if on != (ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL):
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if on else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		for s: Array in _staff: (s[0] as MeshInstance3D).mesh = s[2] if on else s[1]
		if not on: skel.reset_bone_poses(); _moto_settled = 0.0      # الحركة الجاية تكتب من الأول
	moto.bike = bike
	moto.k = k
	if not on: return
	# الحركة بتمشي بإيدنا: القعدة العادية أول، وفوقها اليدين والرجلين. وبعد ما يركب، بس لما الدركسون يلف
	if k >= 1.0 and _moto_settled > 0.4 and absf(bike.bar - _moto_bar) < (0.004 if first_person else 0.025): return
	_moto_settled = _moto_settled + dt if k >= 1.0 else 0.0
	_moto_bar = bike.bar
	ap.advance(dt)
	moto.apply(skel)
	if first_person: _head(0.001)

## النسخة الكاملة: العصاية مجسم براها. الخفيفة: كل شي مجسم واحد، فبنعمل نسخة من غير مثلثات العصاية (مكانها معروف في الـ UV)
const STAFF_UV := Rect2(0.727, 0.69, 0.018, 0.15)
func _find_staff() -> void:
	var own: MeshInstance3D = model.find_child("Shepherd_Staff", true, false)
	if own: _staff.append([own, own.mesh, ArrayMesh.new()]); return
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.get_parent() is BoneAttachment3D: continue         # الأمانة على ضهرو
		var arr := mi.mesh.surface_get_arrays(0)
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for i in range(0, idx.size(), 3):
			if STAFF_UV.has_point(uv[idx[i]]) or STAFF_UV.has_point(uv[idx[i + 1]]) or STAFF_UV.has_point(uv[idx[i + 2]]): continue
			keep.append(idx[i]); keep.append(idx[i + 1]); keep.append(idx[i + 2])
		arr[Mesh.ARRAY_INDEX] = keep
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, mi.mesh.surface_get_material(0))
		_staff.append([mi, mi.mesh, am])


## لون اللبس (أبيض = الأصلي). النسخة الكاملة لبسها خامة براها، والباقين جزو من صورة واحدة: بنضرب اللون في الجزو ده بس
const CLOTH_UV := Rect2(0.0, 0.0, 0.5, 1.0)
func _cloth_uv() -> Rect2: return CLOTH_UV

func set_cloth(c: Color) -> void:
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.get_parent() is BoneAttachment3D: continue
		var whole := mi.name.contains("Clothes")
		if not whole and model.find_child("*Clothes*", true, false) != null: continue
		if c == Color.WHITE: mi.set_surface_override_material(0, null); continue
		var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
		if src == null: continue                 # من غير كرت شاشة (اختبار headless)
		var m: StandardMaterial3D = src.duplicate()
		if whole: m.albedo_color = c
		else:
			var im := Image.create(64, 64, false, Image.FORMAT_L8)
			var r := _cloth_uv()
			im.fill_rect(Rect2i(Vector2i(r.position * 64.0), Vector2i(r.size * 64.0)), Color.WHITE)
			var dot := Image.create(4, 4, false, Image.FORMAT_RGBA8)
			dot.fill(c)
			m.detail_enabled = true
			m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
			m.detail_mask = ImageTexture.create_from_image(im)
			m.detail_albedo = ImageTexture.create_from_image(dot)
			m.detail_normal = m.normal_texture
		mi.set_surface_override_material(0, m)

## الأمانة على ضهرو وهو ماشي
var _cargo: Node3D
var _cargo_kind := ""
func set_cargo(kind: String) -> void:
	if kind == _cargo_kind: return
	if _cargo: _cargo.get_parent().queue_free(); _cargo = null
	_cargo_kind = kind
	if kind != "": _cargo = Loads.hang(skel, "spine02", Loads.node(kind), Transform3D(Basis.from_scale(Vector3.ONE * 0.82), Vector3(0, 1.30, -0.235)))

## يصفّر لي جملو
var _whistle: WhistlePose
func whistle() -> void:
	if moto != null and moto.k > 0.0: return
	if _whistle == null: _whistle = WhistlePose.new(); skel.add_child(_whistle)
	_whistle.go()

func show_cargo(v: bool) -> void:
	if _cargo: _cargo.visible = v

## من أصل الموديل (بين الرجلين) لنقطة القعدة، بإحداثيات الراعي — عشان Player يحط النقطة دي فوق الحوية
func ride_hip_offset() -> Vector3:
	if _root_bone < 0: return Vector3(0, 0.93, 0)
	var p := skel.global_transform * skel.get_bone_global_pose(_root_bone).origin
	return global_transform.affine_inverse() * p - Vector3(0, SEAT_DROP, 0)
