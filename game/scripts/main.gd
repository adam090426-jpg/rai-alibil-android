extends Node
## نقطة البداية: بيجهّز السماء والشمس والكاميرا، يبني العالم، ينزّل الحيوانات والراعي، ويوصّل الواجهة.

var world: WorldBuilder
var herd: Herd
var player: Player
var hud: Hud
var cam: Camera3D
## «المسرح»: اللعبة كلها بتترسم جوة SubViewport. لو التلفون واقف بالطول (زي جوة تطبيق Claude)
## بنلف المسرح 90 درجة عشان اللعبة تظهر بالعرض. Godot بيحوّل اللمس براه مع اللفّة.
var stage: SubViewport
var stage_box: SubViewportContainer
var rotated := false
## دقة الرسم في التلفون: بنبدا من النص، والتلفون القوي بيطلع والضعيف بينزل براهو حسب الفريمات
const LINES := [540.0, 640.0, 720.0, 810.0, 900.0]
var lines := 100000.0
var _lv := 2
var _top := 4
var _res_t := -8.0                    # أول 8 ثواني العالم لسه بيتحمّل، ما بنحكم عليها
var _res_n := 0
var _good := 0

func _ready() -> void:
	get_tree().quit_on_go_back = false
	if Quality.mobile(): lines = float(DebugShot.args.get("lines", LINES[_lv]))
	stage_box = SubViewportContainer.new()
	stage_box.stretch = false
	stage_box.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(stage_box)
	stage = SubViewport.new()
	stage.handle_input_locally = true
	stage.msaa_3d = Viewport.MSAA_2X if not OS.has_feature("web") else Viewport.MSAA_DISABLED
	stage_box.add_child(stage)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_setup_environment()
	cam = Camera3D.new()
	cam.fov = 62
	cam.near = 0.3
	cam.far = 1200
	stage.add_child(cam)
	hud = Hud.new()
	stage.add_child(hud)
	# نخلي شاشة التحميل تظهر قبل الشغل التقيل
	await get_tree().process_frame
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	WorldData.build()
	await hud.loading(0.35, "بنرسم الدروب والخيران...")
	var t1 := Time.get_ticks_msec()
	world = WorldBuilder.new()
	world.name = "World"
	stage.add_child(world)
	var start: Vector2 = WorldData.start_pos()
	world.build(start)
	var t2 := Time.get_ticks_msec()
	await hud.loading(0.85, "بنلمّ الإبل...")
	herd = Herd.new()
	stage.add_child(herd)
	herd.spawn()
	player = Player.new()
	stage.add_child(player)
	player.setup(cam, herd, hud)
	hud.player = player
	hud.guide.player = player
	stage.add_child(hud.guide)
	hud.menu.begin.connect(_begin)
	player.place_at(start.x, start.y)
	world.focus = player
	hud.build_map()
	print("data %d ms, world %d ms, total %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t0])
	hud.world_ready()
	DebugShot.on_world_ready(self)

## اللاعب اختار مكانو: نبني الأرض حواليهو وننزّلو فيها
func _begin(place: Dictionary) -> void:
	world.load_around(place["pos"])
	player.start_at(place)
	hud.start_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and hud: hud.go_back()      # زرار الرجوع في أندرويد

func _process(dt: float) -> void:
	if not Quality.mobile() or player == null or (not DebugShot.args.is_empty() and not DebugShot.args.has("adapt")): return
	_res_t += dt
	_res_n += 1
	if _res_t < 0.0: _res_n = 0
	if _res_t < 3.0: return
	var fps := _res_n / _res_t
	_res_t = 0.0; _res_n = 0
	if fps < maxf(30.0, float(DebugShot.args.get("adapt", "0"))) and _lv > 0:      # --adapt=100 بيجبرها تنزل (للتجربة)
		_lv -= 1; _top = _lv; _good = 0       # المستوى الفوق طلع تقيل: ما بنرجع ليهو
	elif fps > 54.0 and _lv < _top:
		_good += 1
		if _good < 3: return
		_lv += 1; _good = 0
	else:
		_good = 0
		return
	lines = LINES[_lv]
	print("render lines %d (%.0f fps)" % [int(lines), fps])
	_layout()

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	rotated = (Quality.mobile() or DebugShot.args.has("rot")) and vs.y > vs.x
	var w := vs.y if rotated else vs.x
	var h := vs.x if rotated else vs.y
	# دقة الرسم = بكسلات الشاشة الحقيقية × نسبة (أقل في التلفون عشان السرعة)
	var px := get_window().get_final_transform().get_scale().x
	var q := px * Quality.render_scale()
	q = minf(q, lines / h)                           # التلفون: عدد السطور حسب قوتو (الواجهة بتفضل حادة)
	stage.size = Vector2i(maxi(64, int(w * q)), maxi(64, int(h * q)))
	stage_box.size = Vector2(stage.size)
	stage_box.scale = Vector2(1.0 / q, 1.0 / q)
	# الواجهة دايماً مصممة على ارتفاع 720
	stage.size_2d_override = Vector2i(int(w * 720.0 / h), 720)
	stage.size_2d_override_stretch = true
	stage_box.rotation = PI / 2 if rotated else 0.0
	stage_box.position = Vector2(vs.x, 0) if rotated else Vector2.ZERO

func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = Looks.sky()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# إضاءة محيطة أقوى ودافية: الظل ما يبقى أسود أبداً
	env.ambient_light_color = Color("c9b49a")
	env.ambient_light_energy = 0.95
	env.ambient_light_sky_contribution = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	# توهّج خفيف حوالين الأماكن المنورة (الشمس، الحيطان البيضا)
	env.glow_enabled = Quality.glow()
	env.glow_intensity = 0.35
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# تدريج ألوان دافي (عصر كردفاني)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.04
	# غبار/هوا بعيد
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	# نفس لون أفق السما (sky.gdshader horizon_color) → آخر البلاطات بتدوب في السما بدون خط
	env.fog_light_color = Color(0.86, 0.81, 0.71)
	env.fog_light_energy = 1.0
	env.fog_depth_begin = 40
	env.fog_depth_end = Quality.fog_end()
	env.fog_depth_curve = 1.4
	env.fog_sky_affect = 0.35
	env.fog_sun_scatter = 0.25
	var we := WorldEnvironment.new(); we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff0da")
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.78                     # الظل ما بيقفل الضوء كله (زي الغبار في الجو)
	if Quality.mobile():
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_split_1 = 0.22
		sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = Quality.shadow_distance()
	sun.directional_shadow_fade_start = 0.75
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 1.5
	RenderingServer.directional_shadow_atlas_set_size(Quality.shadow_atlas(), true)
	sun.light_angular_distance = 1.0
	# شمس العصر: واطية شوية عشان الظلال تطول والضوء يبقى دافي
	sun.look_at_from_position(Vector3.ZERO, -Vector3(-0.6, 0.48, 0.45), Vector3.UP)
	stage.add_child(sun)
	# (ما في ضوء تاني: في GL Compatibility كل ضوء زيادة = رسم المشهد مرة تانية. الإضاءة المحيطة بتملا الظل)
