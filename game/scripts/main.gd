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
## دقة الرسم (سطور الـ 3D) في التلفون: بتتبع هدف الفريمات (GraphicsSettings.Adapt)
const NO_LIMIT := 100000.0
const WINDOW := 3.0                   # ثواني القياس الواحد
var lines := NO_LIMIT
var adapt := GraphicsSettings.Adapt.new()
var env: Environment
var sun: DirectionalLight3D
var blobs: BlobShadows
var day_sky := DaySky.new()
var weather := Weather.new()
var night_lights := NightLights.new()
var traffic := Traffic.new()
var walkers := Walkers.new()
var crew := OrchardCrew.new()          # عمال الجناين في الموسم
var folk := Folk.new()                # الشخصيات المعروفة (data/people.json)
var life := Living.new()
var fight: Gunfight               # السلاح وضرب النار
var saver: Node                       # الحفظ التلقائي (SaveGame.AutoSaver)
var parked := Parked.new()           # مواتر واقفة وحمير مربوطة
var ball := Ball.new()               # كورة الإستاد
var meter_1m := PhoneMeter.new(self)  # «قيس التلفون»
var places := PlaceSounds.new()       # ونسة السوق والقرى
var _res_t := -8.0                    # أول 8 ثواني العالم لسه بيتحمّل، ما بنحكم عليها
var _res_n := 0
var _play_t := 0.0                    # كم ثانية لعب من البداية (التلفون لسه بارد؟)

func _ready() -> void:
	get_tree().quit_on_go_back = false
	GraphicsSettings.boot()
	GraphicsSettings.on_change = apply_graphics
	stage_box = SubViewportContainer.new()
	stage_box.stretch = false
	stage_box.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(stage_box)
	stage = SubViewport.new()
	stage.handle_input_locally = true
	stage.disable_3d = true            # شاشة التحميل صورة: الدنيا بتترسم أول مرة في _warm_up
	stage_box.add_child(stage)
	get_viewport().size_changed.connect(_layout)
	_setup_environment()
	apply_graphics()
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
	# الأرقام = نصيب كل خطوة من الزمن المقيوس (بيانات 0.6 ث، خريطة 0.3، عالم 3.8، إبل 0.7، مرور 0.7، والباقي)
	var t0 := Time.get_ticks_msec()
	WorldData.build()
	await hud.loading_step(0.09, "بنرسم الدروب والخيران...")
	hud.build_map()                    # من بيانات الخريطة بس
	await hud.loading_step(0.13)
	var t1 := Time.get_ticks_msec()
	Collision.clear()                  # رجع من رحلة: الحيطان القديمة لسه في الذاكرة
	world = WorldBuilder.new()
	world.name = "World"
	stage.add_child(world)
	var start: Vector2 = WorldData.start_pos()
	await world.build(start, func(k: float) -> void: await hud.loading_step(0.13 + 0.50 * k))
	var t2 := Time.get_ticks_msec()
	await hud.loading_step(0.63, "بنلمّ الإبل...")
	herd = Herd.new()
	stage.add_child(herd)
	herd.spawn()
	await hud.loading_step(0.72)
	player = Player.new()
	stage.add_child(player)
	player.setup(cam, herd, hud)
	hud.player = player
	hud.guide.player = player
	stage.add_child(hud.guide)
	hud.menu.begin.connect(_begin)
	hud.menu.resume.connect(_resume)
	hud.settings.lab.connect(_open_yard)
	saver = SaveGame.start_autosave(self)
	add_child(meter_1m)
	hud.settings.measure.connect(meter_1m.start)
	hud.settings.leave.connect(_to_start)
	player.place_at(start.x, start.y)
	world.focus = player
	player.set_process(false); world.set_process(false)       # لسه الباقي ما اتوصّل بيهم
	await hud.loading_step(0.75)
	for n: Node3D in [day_sky, weather, night_lights]:
		stage.add_child(n)
		n.setup(self)
	stage.add_child(traffic)
	traffic.setup(self)
	stage.add_child(walkers)
	walkers.setup(self)
	stage.add_child(crew)
	crew.setup(self)
	stage.add_child(parked)
	parked.setup(self)
	stage.add_child(ball)
	ball.setup(self)
	stage.add_child(folk)
	folk.setup(self)
	add_child(life)
	life.setup(self); hud.life = life
	fight = Gunfight.new()
	stage.add_child(fight)
	fight.setup(self); player.fight = fight
	add_child(places)
	places.setup(self)
	player.traffic = traffic; player.moto.traffic = traffic
	_apply_blobs()
	world.set_process(true)
	print("data %d ms, world %d ms, total %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t0])
	await hud.loading_step(0.92)
	await _warm_up()
	hud.world_ready()
	DebugShot.on_world_ready(self)

## أول ظهور لنور النار والمطر والغبار واللمبات بيجهّز شادرات (كان بيوقّف اللعبة 2.7 ثانية أول ليل).
## بنعرضهم كم فريم ورا شاشة التحميل. فحص: day_test --hitch
var warmed := false
func _warm_up() -> void:
	var t := Time.get_ticks_msec()
	stage.disable_3d = false
	WorldClock.set_process(false)
	for n: Node3D in [weather, night_lights]: n.set_process(false); n.warm(true)
	fight.warm(true); traffic.warm(true); walkers.warm(true); crew.warm(true); parked.warm(true)
	# الكرت بيجهّز الحاجة لما تتشاف فعلاً: نعمل ليل ممطر
	for k: Array in [["w_lamps", 1.0], ["w_hour", 20.0], ["w_wet", 1.0]]: RenderingServer.global_shader_parameter_set(k[0], k[1])
	# الإبل والغنم والموتر كمان: أول ما يظهروا قريبين كان في وقفة
	var show: Array[Node3D] = []
	for f in player.fleet: show.append(f)
	for c in herd.camels.slice(0, 2): show.append(c)
	for g: Dictionary in herd.goats.slice(0, 2): show.append(g["node"])
	var was: Array = []
	var ct := cam.global_transform
	player.set_process(false)
	for i in show.size():
		was.append([show[i].global_transform, show[i].visible])
		show[i].visible = true
		show[i].global_position = ct.origin - ct.basis.z * 7.0 + ct.basis.x * (i - 2) * 1.5
	for f in player.fleet: if f is Car: (f as Car).set_inside(true)       # المقصورة كمان، عشان أول ضغطة على «جوه» ما تعلّق
	hud.moto_hud.visible = true                                            # وعدّاد السرعة، تحت شاشة التحميل
	await get_tree().process_frame                                         # الفريم التقيل
	hud.menu.progress(1.0, "")
	for i in 3: await get_tree().process_frame
	hud.moto_hud.visible = false
	for f in player.fleet: if f is Car: (f as Car).set_inside(false)
	for i in show.size(): show[i].global_transform = was[i][0]; show[i].visible = was[i][1]
	player.set_process(true)
	for n: Node3D in [weather, night_lights]: n.warm(false); n.set_process(true)
	fight.warm(false); traffic.warm(false); walkers.warm(false); crew.warm(false); parked.warm(false)
	WorldClock.set_process(true); WorldClock.refresh()
	warmed = true
	print("warm up %d ms" % (Time.get_ticks_msec() - t))

## «اللعبة عرفت تلفونك»: مرة واحدة بس، بعد ما اللعب يبدا بشوية
func _tell_device() -> void:
	await get_tree().create_timer(4.0).timeout
	var t := GraphicsSettings.news()
	if t != "" and hud.started: hud._say(t, "", "phone"); hud._place_hide = 7.0

## اللاعب اختار مكانو: نبني الأرض حواليهو وننزّلو فيها
func _begin(place: Dictionary) -> void:
	SaveGame.new_game()
	life.buddy.sync()
	life.homes.refresh()
	world.load_around(place["pos"])
	player.start_at(place)
	hud.start_game()
	if not GraphicsSettings.coached and (DebugShot.args.is_empty() or DebugShot.args.has("coach")): hud.coach.start()
	_settle(); _tell_device()

## «ساحة السواقة» من الإعدادات، قبل ما الرحلة تبدا بس. بنستنى البلاطة البتتبني تخلص عشان نقفل العالم نضيف
func _open_yard() -> void:
	if hud.started: return
	world.set_process(false)
	while world.building: await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/drive_yard.tscn")

## «شاشة البداية» من الإعدادات: الرحلة بتتحفظ، والمشهد بيتفتح من جديد (زي ما اللعبة قفلت وفتحت)
func _to_start() -> void:
	if not hud.started: return
	var ok: bool = saver.save()
	if not ok and not SaveGame._blocked(): hud.settings.close(); hud._say("الحفظ ما نفع، جرّب تاني", "warn"); return
	hud.started = false
	world.set_process(false)
	while world.building: await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/main.tscn")

## «كمّل»: من آخر حفظ. لو الحفظة ما نفعت بنرجع للعنوان
func _resume() -> void:
	if SaveGame.restore(self, SaveGame.read()): hud.start_game(); _tell_device()
	else: hud.menu.ready_to_play()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and hud: _back()            # زرار الرجوع في أندرويد
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN]:
		_settle()                     # كان في الخلفية: ما بنقيس الزمن ده
		if hud and what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]: hud.drop_controls()

func _back() -> void: hud.go_back()        # ساحة التجربة (core/drive_yard.gd) بترجع للعنوان بدل ما تقفل اللعبة

# ------------------------------------------------------------------ مستوى الرسوميات
## بيطبّق المستوى والفريمات الحاليين (في البداية، ولما اللاعب يغيّر من الإعدادات، ولما التلفون ما يقدر)
func apply_graphics() -> void:
	var fps := GraphicsSettings.target_fps()
	Engine.max_fps = fps
	stage.msaa_3d = Quality.msaa() as Viewport.MSAA
	env.glow_enabled = Quality.glow()
	sun.shadow_enabled = Quality.shadows()
	if sun.shadow_enabled:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if Quality.shadow_splits() else DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = Quality.shadow_distance()
	RenderingServer.directional_shadow_atlas_set_size(Quality.shadow_atlas(), true)
	day_sky.apply()                   # طاقة الضوء والمحيط والغبار حسب الساعة والمستوى
	Looks.apply_quality()
	if world: world.apply_quality()
	if herd:
		for c in herd.camels: if c is BishariCamel: (c as BishariCamel).apply_quality()
	if player: for f in player.fleet: f.apply_quality()
	traffic.apply_quality(); walkers.apply_quality()
	if crew.main: crew.apply_quality()
	if is_instance_valid(parked): parked.apply_quality()          # ساحة السواقة من غيرو
	_apply_blobs()
	if DebugShot.args.has("lines"): lines = float(DebugShot.args["lines"])
	elif Quality.mobile() or Quality.tier < Quality.ULTRA:
		adapt.setup(Quality.tier, _screen_lines(), GraphicsSettings.cool.level)
		lines = adapt.lines()
	else: lines = NO_LIMIT
	_settle()
	_layout()

func _apply_blobs() -> void:
	if player == null: return
	if blobs == null and not Quality.shadows():
		blobs = BlobShadows.new(player, herd, traffic)
		stage.add_child(blobs)
	if blobs: blobs.visible = not Quality.shadows()

func _screen_lines() -> float:
	var s := Vector2(get_window().size)
	return minf(s.x, s.y) if Quality.mobile() else s.y

## نبدا القياس من جديد بعد كم ثانية (تحميل، تغيير إعدادات، رجوع من الخلفية)
func _settle() -> void:
	_res_t = minf(_res_t, -4.0); _res_n = 0

func _process(dt: float) -> void:
	WorldClock.running = hud != null and hud.started and hud.map_mode == 0 and not hud.settings.visible and not hud.rest.visible and not hud.time_panel.visible and not hud.life_panel.visible and not hud.phone.visible and not hud.talk_panel.visible
	_rest()
	if not Quality.mobile() or player == null or (not DebugShot.args.is_empty() and not DebugShot.args.has("adapt")): return
	if not hud.started or hud.map_mode > 0: return       # القوائم والخريطة ما بتقيس اللعب
	_play_t += dt
	_heat_t += dt
	if _heat_t >= HEAT_EVERY:
		if GraphicsSettings.cool.feed(PhoneMeter.heat(), _play_t, _heat_t): _cooler()
		_heat_t = 0.0
	if dt > 0.7: _settle(); return                       # وقفة تحميل أو رجوع للعبة، ما سرعة تلفون
	_res_t += dt
	if _res_t < 0.0: _res_n = 0; return
	_res_n += 1
	if _res_t < WINDOW: return
	var fps := _res_n / _res_t
	_res_t = 0.0; _res_n = 0
	var forced := float(DebugShot.args.get("adapt", "0"))
	if forced > 1.0: fps *= 30.0 / forced                # --adapt=100 بيجبرها تنزل (للتجربة)
	var target := GraphicsSettings.target_fps()
	# الشاشة نفسها ممكن تكون أبطأ من الهدف (توفير بطارية بينزّلها 48 أو 50): دي ما بطء في التلفون
	var hz := DisplayServer.screen_get_refresh_rate()
	var reach := mini(target, roundi(hz)) if hz >= 24.0 else target
	match adapt.feed(fps, reach):
		GraphicsSettings.Adapt.LINES:
			lines = adapt.lines()
			_settle_short()
			_layout()
			print("render lines %d (%.0f/%d fps)" % [int(lines), fps, target])
		GraphicsSettings.Adapt.TOO_SLOW:
			if GraphicsSettings.step_down(_play_t < 180.0):
				print("graphics step down: tier %d, %d fps (was %.0f/%d)" % [Quality.tier, GraphicsSettings.target_fps(), fps, target])

## الخريطة الكبيرة أو صفحة من القائمة مغطية الشاشة: ما في داعي نرسم العالم وراها. والقوائم في التلفون بـ 30 فريم
var _slow := false
func _rest() -> void:
	if hud == null or not warmed: return
	_freeze(hud.phone.visible)
	var map := hud.map_mode == 1
	var flat := map or hud.menu.covers() or hud.life_panel.covers() or hud.settings.visible or hud.rest.covers() or hud.time_panel.visible or _shot != null
	if stage.disable_3d != flat: stage.disable_3d = flat
	if not Quality.mobile() or (not DebugShot.args.is_empty() and not DebugShot.args.has("adapt")): return
	_still_map(map)
	if _slow == WorldClock.running:
		_slow = not WorldClock.running
		var f := GraphicsSettings.target_fps()
		Engine.max_fps = mini(f, 30) if _slow and f > 0 else f
		_settle_short()

## التلفون فاتح: الدنيا وراهو بتبقى صورة واقفة (آخر فريم)، وكرت الشاشة بيرتاح. لما يتقفل بترجع تتحرك
var _shot: TextureRect
var _shot_t := 0
func _freeze(on: bool) -> void:
	if not on:
		_shot_t = 0
		if _shot: _shot.queue_free(); _shot = null
		return
	if _shot and Vector2i(_shot.texture.get_size()) != stage.size: _shot.queue_free(); _shot = null; _shot_t = 0       # الشاشة اتغيّر مقاسها
	if _shot or DisplayServer.get_name() == "headless": return
	_shot_t += 1
	if _shot_t < 3: return                       # التلفون ذاتو لازم يكون اترسم والأزرار اختفت
	_shot = TextureRect.new()
	_shot.texture = ImageTexture.create_from_image(stage.get_texture().get_image())
	_shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shot.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.root.add_child(_shot); hud.root.move_child(_shot, 0)

## الخريطة الكبيرة فيها آلاف الخطوط (أتقل من العالم نفسو)، وهي غالباً واقفة: بتترسم مع اللمس والتحريك، وغير كدا 4 مرات في الثانية
var _still := false
var _touch_t := 0.0
var _paint_t := 0.0
var _map_key := 0
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventMouse or e is InputEventKey: _touch_t = 0.6

func _still_map(map: bool) -> void:
	var dt := get_process_delta_time()
	_touch_t -= dt; _paint_t -= dt
	var key := hash([hud.big.c, hud.big.ppm, stage.size]) if map else 0
	if key != _map_key: _map_key = key; _touch_t = maxf(_touch_t, 0.3)
	var still := map and _touch_t <= 0.0
	if still != _still:
		_still = still
		stage.render_target_update_mode = SubViewport.UPDATE_DISABLED if still else SubViewport.UPDATE_WHEN_VISIBLE
	if still and _paint_t <= 0.0: _paint_t = 0.25; stage.render_target_update_mode = SubViewport.UPDATE_ONCE

## التلفون دفا أو برد: نغيّر الفريمات والدقة والضل بس، من غير ما نعيد بناء حاجة
const HEAT_EVERY := 15.0
var _heat_t := 0.0
func _cooler() -> void:
	Engine.max_fps = GraphicsSettings.target_fps()
	sun.shadow_enabled = Quality.shadows()
	_apply_blobs()
	if not DebugShot.args.has("lines"): adapt.setup(Quality.tier, _screen_lines(), GraphicsSettings.cool.level); lines = adapt.lines()
	day_sky.apply()
	_settle(); _layout()
	print("heat: level %d, %d fps, %d lines" % [GraphicsSettings.cool.level, Engine.max_fps, int(lines)])

func _settle_short() -> void:
	_res_t = -0.5; _res_n = 0

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	rotated = (Quality.mobile() or DebugShot.args.has("rot")) and vs.y > vs.x
	var w := vs.y if rotated else vs.x
	var h := vs.x if rotated else vs.y
	# دقة الرسم = بكسلات الشاشة الحقيقية × نسبة (أقل في التلفون عشان السرعة)
	var px := get_window().get_final_transform().get_scale().x
	var q := px * Quality.render_scale()
	# التلفون: عدد سطور الـ 3D حسب قوتو، والواجهة والكتابة بتفضل بدقة الشاشة (لحدي 1080)
	if lines < NO_LIMIT: q = minf(q, maxf(1080.0, lines) / h)
	stage.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	stage.scaling_3d_scale = clampf(lines / (h * q), 0.25, 1.0)
	stage.size = Vector2i(maxi(64, int(w * q)), maxi(64, int(h * q)))
	stage_box.size = Vector2(stage.size)
	stage_box.scale = Vector2(1.0 / q, 1.0 / q)
	# الواجهة دايماً مصممة على ارتفاع 720
	stage.size_2d_override = Vector2i(int(w * 720.0 / h), 720)
	stage.size_2d_override_stretch = true
	stage_box.rotation = PI / 2 if rotated else 0.0
	stage_box.position = Vector2(vs.x, 0) if rotated else Vector2.ZERO

func _setup_environment() -> void:
	env = Environment.new()
	var sky := Sky.new()
	sky.sky_material = Looks.sky()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# لون ثابت ما من السما: لو من السما، Godot بيعيد حساب radiance مع كل حركة سحاب (غالي في التلفون)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# FILMIC: ضل شفاف وألوان نضيفة. AgX كان بيخلي الصورة كلها بني مغبّش (كلام صاحب اللعبة 2026-12-31)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	env.tonemap_exposure = 1.15
	# توهّج خفيف حوالين الأماكن المنورة (الشمس، الحيطان البيضا)
	env.glow_intensity = 0.35
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# تدريج ألوان دافي (عصر كردفاني)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.02
	# غبار/هوا بعيد
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	# (لونو وبعدو من day_sky.gd، والسما بتحسب غبارها براها في sky.gdshader)
	env.fog_light_energy = 1.0
	env.fog_depth_curve = 1.4
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.25
	var we := WorldEnvironment.new(); we.environment = env
	stage.add_child(we)
	sun = DirectionalLight3D.new()
	# (تشغيل الظل ونوعو وبعدو، والتوهّج، وآخر الغبار: في apply_graphics حسب المستوى)
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.75
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 1.0
	stage.add_child(sun)
	day_sky.attach(env, sun)          # مكان الشمس والقمر واللون والقوة: scripts/world/day_sky.gd
	# (ما في ضوء تاني: في GL Compatibility كل ضوء زيادة = رسم المشهد مرة تانية. الإضاءة المحيطة بتملا الظل)
