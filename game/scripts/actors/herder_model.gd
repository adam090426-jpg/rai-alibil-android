class_name HerderModel
extends ShepherdModel
## الراعي الجديد بالزي السوداني (art/characters/herder_v3، نسخة اللعبة: scripts/10_to_game.js). من غير عصاية، ونسخة واحدة لكل الأجهزة.
## نفس واجهة ShepherdModel، فـ player.gd والموتر والجمل ما بيفرقوا بيناتهم. القديم لسه موجود: --herder=old، أو Player.OLD_HERDER.

const GLB := "res://assets/characters/herder_v3/Herder_v3.glb"
const ROBE_MASK := "res://assets/characters/herder_v3/T_Outfit_Robe_Mask.png"
const SOLE := 0.017                  # نعل الصندل تحت القدم
## [الحركة، سرعة الأرض فيها م/ث، بتبدا من، بترجع منها، أسرع لعب]. Stride = بين الجري الخفيف والسريع، لسرعة اللاعب العادية 5.5
const GAITS := [["Walk", 1.41, 0.3, 0.3, 1.6], ["Jog", 3.01, 2.0, 1.7, 1.6], ["Stride", 4.4, 4.0, 3.6, 1.6], ["Sprint", 6.57, 8.2, 7.6, 1.6]]
const BEARD_FAR := 3.2               # الشعر البارز بيكلّف 1 مللي على اللابتوب: من قريب بس، وأبعد من كده الدقن المرسومة في الجلد كفاية

var _gait_i := -1

func _path() -> String: return GLB

func _setup() -> void:
	_ride_anim = "Ride"
	for a: String in ["Idle", "Walk", "Jog", "Stride", "Sprint", "Ride"]: ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	model.position.y = SOLE
	for mi: MeshInstance3D in model.find_children("Herder_Beard*", "MeshInstance3D", true, false):
		mi.visibility_range_end = BEARD_FAR; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_play("Idle", 0.0)

## عيون الوش الجديد (مقاس من الـ glb). الوقفة فيها نَفَس من بلندر، فبنضيف اللهتة بعد الجري بس
func _life() -> void:
	alive.eye = Vector3(0.0267, 1.7466, 0.1347); alive.eye_r = 0.0139; alive.lid = Color("56362a"); alive.calm = 0.0
	alive.setup(true)

func _find_staff() -> void: pass

## يرفع يدو يسلّم (لما تختارو في شاشة البداية)
func greet() -> void: _play("Salam", 0.25)

func animate(dt: float, speed: float, air := false, ride := false, _g := 0.0, _ride_phase := 0.0) -> void:
	var rate := 1.0
	var was := _gait_i
	_gait_i = -1
	if ride: _play(_ride_anim, 0.35)
	elif air: _play("Air", 0.15)
	else:
		for i in GAITS.size():
			if speed > float(GAITS[i][3 if was >= i else 2]): _gait_i = i
		if _gait_i < 0:
			if cur != "Salam" or not ap.is_playing(): _play("Idle", 0.3)
		else:
			var g: Array = GAITS[_gait_i]
			_step(g[0], was >= 0)
			rate = clampf(speed / float(g[1]), 0.6, float(g[4]))
	ap.speed_scale = rate
	_feed(dt, speed, ride or air)

## من مشي لجري: الرجل تواصل من نفس مكانها في الخطوة (كل الدورات بتبدا بنفس الرجل)
func _step(a: String, moving: bool) -> void:
	if a == cur: return
	var at := ap.current_animation_position / ap.current_animation_length if moving and ap.is_playing() else 0.0
	_play(a, 0.2)
	if moving: ap.seek(at * ap.current_animation_length)

## لون الجلابية: قناع بيحدد الجلابية وأكمامها، والصديري والعمة والصندل زي ما هم
func set_cloth(c: Color) -> void:
	var mi: MeshInstance3D = model.find_child("Outfit_Game", true, false)
	if c == Color.WHITE: mi.set_surface_override_material(0, null); return
	var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
	if src == null: return                       # من غير كرت شاشة (اختبار headless)
	var m: StandardMaterial3D = src.duplicate()
	var dot := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	dot.fill(c)
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_mask = load(ROBE_MASK)
	m.detail_albedo = ImageTexture.create_from_image(dot)
	m.detail_normal = m.normal_texture
	mi.set_surface_override_material(0, m)
