class_name Cockpit
extends Node3D
## جوه عربية اللاعب: الطبلون، دركسون بيلف، عدادات، ومرايات. بتظهر بس والكاميرا في مقعد السواق (player.gd)، وبرّه العربية زي ما هي.
## كل رقم هنا من العربية ذاتها: السرعة kmh()، لفات المكنة هي نفس الرقم البيطلع منو صوتها، الغيار، النور، وفرامل اليد. ما في عداد وقود لأن اللعبة ما فيها وقود.
## المجسمات من core/cockpit_maker.gd. المرايات: كاميرا واحدة صغيرة ورا للتلاتة، في التلفونات القوية بس (LIVE_FROM).

const DIR := "res://assets/vehicles/cockpit/"
const KMH_MAX := 240.0
const RPM_MAX := 7000.0
const OWN := 2                                  # طبقة عربيتو وجسمو: كاميرا المرايات ما بتشوفهم
const LIVE_FROM := Quality.HIGH
const VIEW := Vector2i(512, 128)
const VIEW_W := 110.0                           # عرض نظر كاميرا المرايات (درجة)
const MIRROR_FAR := 90.0                        # بيشوفو ورا لحد كم متر
const EVERY := 4                                # صورة المراية كل كم فريم

var car: Car
var eye := Vector3(0.36, 1.58, 0.02)            # عين السواق في العربية
var live := false                               # المرايات فيها صورة
var _hero: Mesh
var _shell: Mesh
var _wheel := MeshInstance3D.new()
var _dial: ShaderMaterial
var _glass: ShaderMaterial
var _view: SubViewport
var _back: Camera3D
var _n := 0
var _shown := Vector4(-1, -1, -1, -1)

func _init(c: Car) -> void:
	car = c
	eye = (c.q["seat"] as Vector3) + Vector3(0, 0.63, 0.13)
	_hero = c._bodies[0].mesh
	_shell = load(DIR + "shell_%s.res" % c.kind)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/cockpit_trim.gdshader")      # جلد أسود وخشب ودهب، لكل العربيات
	mat.set_shader_parameter("trim", load(DIR + "trim.png"))
	var dash := MeshInstance3D.new()
	dash.mesh = load(DIR + "dash.res"); dash.material_override = mat
	_wheel.mesh = load(DIR + "wheel.res"); _wheel.material_override = mat
	add_child(dash); add_child(_wheel)
	_dial = ShaderMaterial.new(); _dial.shader = load("res://shaders/cockpit_dial.gdshader")
	_dial.set_shader_parameter("face", load(DIR + "dials.png"))
	_quad(CockpitPlan.DIALS, CockpitPlan.facing((eye - CockpitPlan.DIALS).normalized()), Vector2(0.372, 0.157), Rect2(0, 0, 1, 1), _dial)
	_glass = ShaderMaterial.new(); _glass.shader = load("res://shaders/cockpit_mirror.gdshader")
	var w := tan(deg_to_rad(VIEW_W * 0.5))
	var u := func(deg: float) -> float: return tan(deg_to_rad(deg)) / w * 0.5
	var asp := float(VIEW.x) / VIEW.y
	var mid: float = u.call(19.0) * 2.0
	_quad(CockpitPlan.MIRROR, CockpitPlan.mirror_basis(), Vector2(0.246, 0.064), Rect2(0.5 - mid * 0.5, 0.5 - mid * asp * 0.26 * 0.5, mid, mid * asp * 0.26), _glass)
	for x: float in [1.0, -1.0]:
		var o := Vector3(x * 0.97, 1.36, 0.862)
		var from: float = u.call(8.0)
		_quad(o, CockpitPlan.facing(Vector3(0, 0, -1)), Vector2(0.102, 0.168), Rect2(0.5 + from if x > 0.0 else 0.5 - from - 0.152, 0.0, 0.152, 1.0), _glass)
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false): m.layers = OWN; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false

## مستطيل: uv = الحتة من الصورة. الشمال في المراية هو شمال العربية
func _quad(at: Vector3, b: Basis, size: Vector2, uv: Rect2, mat: Material) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var k := p * 0.5 + Vector2(0.5, 0.5)
		# العدادات بتتقري من شمال السواق (x الكبيرة) لليمين، والمراية بالعكس: كاميرتها بتعاين لورا
		st.set_uv(Vector2(1.0 - k.x if mat == _dial else uv.position.x + uv.size.x * k.x, uv.position.y + uv.size.y * (1.0 - k.y)))
		st.set_uv2(Vector2(k.x, 1.0 - k.y))
		st.set_normal(Vector3.FORWARD)
		st.add_vertex(Vector3(p.x * size.x, p.y * size.y, 0) * 0.5)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit(); mi.material_override = mat; mi.transform = Transform3D(b, at)
	add_child(mi)

func enter(on: bool) -> void:
	visible = on
	car._bodies[0].mesh = _shell if on else _hero
	for b in car._bodies: b.layers = OWN if on else 1
	_set_live(on and _wants_live())
	_shown = Vector4(-1, -1, -1, -1)
	if on: update()

func _wants_live() -> bool: return (Quality.tier >= LIVE_FROM or DebugShot.args.has("mirrors")) and not DebugShot.args.has("nomirrors")

func _set_live(on: bool) -> void:
	live = on
	_glass.set_shader_parameter("live", 1.0 if live else 0.0)
	if live and _view == null: _mirrors()
	if _view and not live: _view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _mirrors() -> void:
	_view = SubViewport.new()
	_view.size = VIEW; _view.msaa_3d = Viewport.MSAA_DISABLED; _view.positional_shadow_atlas_size = 0
	_view.mesh_lod_threshold = 4.0; _view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.handle_input_locally = false; _view.gui_disable_input = true
	add_child(_view)
	_back = Camera3D.new()
	_back.keep_aspect = Camera3D.KEEP_WIDTH; _back.fov = VIEW_W
	_back.near = 0.4; _back.far = minf(Quality.fog_end(), MIRROR_FAR)
	_back.cull_mask = 0xFFFFF & ~OWN
	_view.add_child(_back)
	_back.current = true
	_glass.set_shader_parameter("view", _view.get_texture())

## زاوية الدركسون = زاوية اليدين
func update() -> void:
	var ax := Vector3(0, 0.51, -0.86).normalized()
	var up := Vector3.RIGHT.cross(ax)
	_wheel.transform = Transform3D(Basis(Vector3.RIGHT, up, -ax) * Basis(Vector3.BACK, -car.wheel_angle()), Car.WHEEL)
	var kmh := car.kmh()
	var n := roundi(kmh)
	var now := Vector4(roundf(kmh * 4.0), roundf(car.rpm * car.tone / 20.0), 10.0 if car.v < -0.1 and car.gear == 0 else car.gear + 1.0, (1.0 if car.lights_on() else 0.0) + (2.0 if car.hand > 0.0 else 0.0) + n * 4.0)
	if now != _shown:
		_shown = now
		_dial.set_shader_parameter("at", Vector2(lerpf(CockpitPlan.DIAL_A, CockpitPlan.DIAL_B, clampf(kmh / KMH_MAX, 0.0, 1.0)), lerpf(CockpitPlan.DIAL_A, CockpitPlan.DIAL_B, clampf(car.rpm * car.tone / RPM_MAX, 0.0, 1.0))))
		_dial.set_shader_parameter("num", Vector3i(n / 100 if n > 99 else -1, n / 10 % 10 if n > 9 else -1, n % 10))
		_dial.set_shader_parameter("gear", int(now.z))
		_dial.set_shader_parameter("lamp", Vector2(1.0 if car.lights_on() else 0.0, 1.0 if car.hand > 0.0 else 0.0))
	if live != _wants_live(): _set_live(not live)      # اللعبة خفّفت الرسم وهو سايق
	if not live: return
	_n += 1
	if _n % EVERY == 0:
		_back.global_transform = car.global_transform * Transform3D(Basis(), Vector3(0, 1.45, -0.4))      # الكاميرا بتعاين −z = ورا العربية
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
