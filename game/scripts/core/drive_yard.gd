extends "res://scripts/main.gd"
## ساحة تجربة السواقة: مشهد براهو، فيهو نفس العربات والكاميرا وأزرار اللعبة، على أرض تجربة مسطّحة.
## ما فيهو خريطة كردفان ولا إبل ولا ناس ولا مرور ولا حفظ. الشرح: docs/DRIVING_LAB_AR.md
## الفتح: من شاشة البداية ← الإعدادات ← «ساحة السواقة»، أو:  godot --path game res://scenes/drive_yard.tscn
## الأرض والشوارع بتتختّ مؤقتاً في WorldData، ولما نطلع بترجع كل حاجة زي ما كانت.

const W := 600.0
const L := 1500.0
const LANE_X := 430.0             # مسار المخاريط والمطبات والطلعات
const PAD := Vector2(430, 200)    # الدواير
const WALLS := [[490.0, 15.0], [515.0, 30.0], [540.0, 45.0], [565.0, 90.0]]      # [x، الزاوية]
const WALL_Z := 460.0
const HILLS := [[900.0, 0.10, 50.0], [1060.0, 0.20, 50.0], [1220.0, 0.30, 30.0]]  # [بداية، الميل، طول الطلعة]
## [الاسم، المكان، الاتجاه]
const SPOTS := [
	["خط مستقيم", Vector2(150, 50), 0.0], ["شارع تراب", Vector2(220, 100), 0.0],
	["رملة", Vector2(290, 100), 0.0], ["الدواير", Vector2(450, 200), 0.0],
	["المخاريط", Vector2(LANE_X, 385), 0.0], ["المطبات", Vector2(LANE_X, 625), 0.0],
	["الطلعات", Vector2(LANE_X, 860), 0.0], ["حيطة 15°", Vector2(490, 370), 0.0],
	["حيطة 30°", Vector2(515, 370), 0.0], ["حيطة 45°", Vector2(540, 370), 0.0], ["حيطة قدامك", Vector2(565, 370), 0.0]]
const KINDS := ["cruiser", "buffalo", "moto"]
## الحاجات البنبدّلها في WorldData وبنرجّعها
const SWAP := ["min_x", "max_x", "min_z", "max_z", "HALF", "built", "town", "market", "districts", "facilities", "sports_fields", "villages", "camps",
	"settle", "jebels", "hafirs", "fields", "orchards", "res_polys", "plots", "plot_h0", "plot_hash", "plot_tiles", "roads", "khors", "road_runs", "khor_runs",
	"rs_a", "rs_b", "rs_off", "rs_road", "ks_a", "ks_b", "ks_off", "ks_khor", "rhash", "khash", "tiles", "_dist_cells", "_fac_cells"]

var meter := DriveMeter.new()
var panel: YardPanel
var spot := 0
var kind := "cruiser"
const MODELS := ["نموذج جديد", "نموذج حالي", "نموذج قديم"]
var model := 0                    # 0 النموذج الجديد (car_physics.gd)، 1 الحالي في اللعبة (المرحلة 1)، 2 قبل إصلاحات المرحلة 1
var ready_now := false
var _saved := {}
var _clock := 0.0

func _ready() -> void:
	_swap_world()
	get_tree().quit_on_go_back = false
	GraphicsSettings.boot()
	GraphicsSettings.on_change = apply_graphics
	for n: Node in [weather, night_lights, folk, life, places, parked, ball, meter_1m]: n.free()      # ما بنحتاجهم هنا
	stage_box = SubViewportContainer.new()
	stage_box.stretch = false
	stage_box.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(stage_box)
	stage = SubViewport.new()
	stage.handle_input_locally = true
	stage_box.add_child(stage)
	get_viewport().size_changed.connect(_layout)
	_setup_environment()
	apply_graphics()
	cam = Camera3D.new()
	cam.fov = 62; cam.near = 0.3; cam.far = 1200
	stage.add_child(cam)
	hud = Hud.new()
	stage.add_child(hud)
	await hud.loading(0.5, "بنجهّز ساحة السواقة...")
	_clock = WorldClock.t
	WorldClock.set_t(33.0)                      # صباح صافي وناشف
	_build_ground()
	herd = Herd.new(); stage.add_child(herd)      # فاضي: ما في إبل
	player = Player.new(); stage.add_child(player)
	player.setup(cam, herd, hud)
	hud.player = player; hud.guide.player = player
	stage.add_child(hud.guide)
	stage.add_child(day_sky); day_sky.setup(self)
	stage.add_child(traffic); stage.add_child(walkers)          # من غير setup: فاضيين وواقفين
	_apply_blobs()
	for k: String in ["cruiser", "buffalo"]: player.give_car(k, Vector2(60, 60), 0.0)
	panel = YardPanel.new(self)
	hud.root.add_child(panel)
	hud.root.move_child(panel, hud.menu.get_index())
	_start_hud()
	go(0)
	await get_tree().process_frame
	ready_now = true
	if DebugShot.args.has("yardshot"): _shots()

## زي hud.start_game لكن من غير الخريطة والمحفظة والراحة
func _start_hud() -> void:
	var attic := Control.new()                    # الأزرار دي مخفية كلها، حتى لو اللعبة نوّرتها
	attic.visible = false
	hud.root.add_child(attic)
	for c: Control in [hud.mount_btn, hud.act_btn, hud.jump_btn, hud.run_btn, hud.wallet_btn, hud.stats, hud.needs, hud.fps_lbl, hud.minimap]: c.reparent(attic, false)
	hud.menu.visible = false; hud.menu.set_process(false)
	hud.started = true
	hud.set_btn.visible = true
	if not hud.touch: hud.time_btn.reparent(attic, false)
	hud.time_btn.visible = true                   # في التلفون: بيبدّل طريقة التحكم
	hud.joy_draw.queue_redraw()

func _exit_tree() -> void:
	for k: String in _saved: WorldData.set(k, _saved[k])
	Collision.clear()
	if ready_now: WorldClock.set_t(_clock)

func _process(dt: float) -> void:
	super(dt)
	WorldClock.running = false
	if ready_now and player.on_moto: meter.feed(dt, player.veh)

func _back() -> void:
	if hud.settings.visible or hud.pad.visible: hud.go_back()
	elif panel and panel.list.visible: panel.list.visible = false
	else: leave()

func leave() -> void: get_tree().change_scene_to_file("res://scenes/main.tscn")

# ------------------------------------------------------------------ العربية
func go(i: int) -> void:
	spot = i
	var m := player.car(kind)
	hud.drop_controls()
	if player.on_moto: player._leave_moto()
	for j in player.fleet.size(): if player.fleet[j] != m: player.fleet[j].place(Vector2(60 + j * 8.0, 60), 0.0)
	var at: Vector2 = SPOTS[i][1]
	var ry: float = SPOTS[i][2]
	player.pos = Vector3(at.x, WorldData.get_height(at.x, at.y), at.y)
	if m is Car: (m as Car).use_physics(model == 0); m.mend = model < 2
	m.place(at, ry); m.high = true; m._touch = 1.0
	player.veh = m; player.near_moto = true; player.mount_t = 0.0
	player.toggle_mount()
	player.mount_t = 0.0; player._mt_t = 1.0; player.ride_k = 1.0
	player.yaw = ry + PI; player.pitch = 0.24; player.dist = 7.5; player._since_look = 99.0
	player.cam.position = player.pos + Vector3(-sin(ry) * 9.0, 4.0, -cos(ry) * 9.0)
	meter.reset(m)
	hud._say(str(SPOTS[i][0]))

func next_car() -> void:
	kind = KINDS[(KINDS.find(kind) + 1) % KINDS.size()]
	meter.clear(); go(spot)

func next_model() -> void:
	model = (model + 1) % MODELS.size()
	meter.clear(); go(spot)

# ------------------------------------------------------------------ الأرض
func _swap_world() -> void:
	for k: String in SWAP: _saved[k] = WorldData.get(k)
	for k: String in SWAP:
		var v: Variant = _saved[k]
		match typeof(v):
			TYPE_ARRAY: WorldData.set(k, [])
			TYPE_DICTIONARY: WorldData.set(k, {})
			TYPE_PACKED_FLOAT32_ARRAY: WorldData.set(k, PackedFloat32Array())
			TYPE_PACKED_INT32_ARRAY: WorldData.set(k, PackedInt32Array())
			TYPE_PACKED_VECTOR2_ARRAY: WorldData.set(k, PackedVector2Array())
	WorldData.min_x = 0.0; WorldData.min_z = 0.0; WorldData.max_x = W; WorldData.max_z = L; WorldData.HALF = L * 0.5
	Collision.clear()
	WorldData._add_road("yard_main", "الخط المستقيم: أسفلت", "arterial", 6.0, PackedVector2Array([Vector2(150, 30), Vector2(150, L - 30)]))
	WorldData._add_road("yard_dirt", "شارع تراب", "town_street", 6.0, PackedVector2Array([Vector2(220, 80), Vector2(220, 900)]))
	WorldData._add_road("yard_pad", "الدواير", "arterial", 45.0, PackedVector2Array([PAD - Vector2(0, 1), PAD + Vector2(0, 1)]))
	WorldData._add_road("yard_lane", "مسار التجارب", "arterial", 6.0, PackedVector2Array([Vector2(LANE_X, 360), Vector2(LANE_X, 1420)]))
	var sand := PackedVector2Array([Vector2(290, 80), Vector2(290, 900)])
	WorldData.khors.append({"id": "yard_sand", "name": "رملة", "hw": 8.0, "pts": sand, "dense": sand})
	WorldData._hash_seg(WorldData.khash, 0, sand[0], sand[1])
	WorldData.ks_a = PackedVector2Array([sand[0]]); WorldData.ks_b = PackedVector2Array([sand[1]])
	WorldData.ks_off = PackedFloat32Array([8.0 - WorldData.BED]); WorldData.ks_khor = PackedInt32Array([0])
	var n: int = WorldData.TA
	for kz in int(L / WorldData.TILE):
		for kx in int(W / WorldData.TILE):
			var k := Vector2i(kx, kz)
			var o: Vector2 = WorldData.tile_origin(k) - Vector2.ONE * WorldData.CELL
			var h := PackedFloat32Array(); h.resize(n * n)
			for i in n: for j in n: h[i * n + j] = height(o.x + j * WorldData.CELL, o.y + i * WorldData.CELL)
			WorldData.tiles[k] = {"h": h, "o": o, "t": 0, "rd": PackedFloat32Array(), "kd": PackedFloat32Array()}

## ارتفاع الأرض في نقاط الشبكة (كل 5 متر)
static func height(x: float, z: float) -> float:
	var dx := absf(x - LANE_X)
	if dx > 35.0: return 0.0
	if z > 655.0 and z < 850.0:                   # مطبات: موجة كل 10 متر، 12 سم وبعدها 25 سم
		return (0.12 if z < 750.0 else 0.25) * float(int(roundf(z / 5.0)) % 2) if dx <= 15.0 else 0.0
	for e: Array in HILLS:
		var top: float = e[1] * e[2]
		var d := z - float(e[0])
		if d > 0.0 and d < float(e[2]) * 2.0 + 20.0: return minf(top, minf(d, float(e[2]) * 2.0 + 20.0 - d) * float(e[1])) * clampf((35.0 - dx) / 20.0, 0.0, 1.0)
	return 0.0

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()

func _corner(x: float, z: float, up: float, col: Color) -> void:
	var y: float = WorldData.get_height(clampf(x, 0, W - 0.01), clampf(z, 0, L - 0.01))
	_v.append(Vector3(x, y + up, z)); _c.append(col); _uv.append(Vector2(x, z) / 10.0)
	_n.append(Vector3(height(x - 5, z) - height(x + 5, z), 10.0, height(x, z - 5) - height(x, z + 5)).normalized())

func _quad(x0: float, z0: float, x1: float, z1: float, up: float, col: Color) -> void:
	for p: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]: _corner(p.x, p.y, up, col)

## شريط بيتبع الأرض (كل 5 متر في المطبات والطلعات)
func _strip(x0: float, x1: float, z0: float, z1: float, up: float, col: Color) -> void:
	if absf((x0 + x1) * 0.5 - LANE_X) > 40.0: _quad(x0, z0, x1, z1, up, col); return
	var z := z0
	while z < z1 - 0.01:
		var e := minf(z1, (floorf(z / 5.0 + 0.001) + 1.0) * 5.0)
		_quad(x0, z, x1, e, up, col); z = e

func _ring(c: Vector2, r: float, w: float, up: float, col: Color) -> void:
	var n := 64
	for i in n:
		var a := Vector2.from_angle(TAU * i / n)
		var b := Vector2.from_angle(TAU * (i + 1) / n)
		for p: Vector2 in [c + a * r, c + a * (r + w), c + b * (r + w), c + a * r, c + b * (r + w), c + b * r]: _corner(p.x, p.y, up, col)

func _flush(mat: Material) -> void:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v; a[Mesh.ARRAY_NORMAL] = _n; a[Mesh.ARRAY_COLOR] = _c; a[Mesh.ARRAY_TEX_UV] = _uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mi := MeshInstance3D.new()
	mi.mesh = m; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(mi)
	_v = PackedVector3Array(); _n = PackedVector3Array(); _c = PackedColorArray(); _uv = PackedVector2Array()

func _mat(tex: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 1.0; m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _build_ground() -> void:
	# الأرض: مربعات كبيرة، وفي المطبات والطلعات كل 5 متر
	var sandy := Color("c79f6c")
	for z in range(-300, int(L) + 300, 25):
		var near := z >= 650 and z < 1325
		if z % 100 == 0 or near:
			var step := 25 if near else 100
			if near and z % 100 != 0 and z < 700: _quad(-300, z, 395, z + 25, 0, sandy); _quad(465, z, W + 300, z + 25, 0, sandy)
			elif near: _quad(-300, z, 395, z + 25, 0, sandy); _quad(465, z, W + 300, z + 25, 0, sandy)
			elif z != 600: _quad(-300, z, W + 300, z + step, 0, sandy)
	_quad(-300, 600, W + 300, 650, 0, sandy)
	_quad(-300, 1325, W + 300, 1400, 0, sandy)
	for z in range(650, 1325, 5): for x in range(395, 465, 5): _quad(x, z, x + 5, z + 5, 0, sandy)
	_flush(_mat(_grid_tex()))
	# المسارات والعلامات
	var tar := Color("4b4a4c")
	var white := Color("efe9da")
	_strip(144, 156, 30, L - 30, 0.05, tar)
	_strip(214, 226, 80, 900, 0.05, Color("a87a4c"))
	_strip(282, 298, 80, 900, 0.05, Color("ecd29a"))
	_strip(LANE_X - 6, LANE_X + 6, 360, 1420, 0.05, tar)
	_ring(PAD, 0.0, 45.0, 0.05, tar)
	for z in range(40, int(L) - 40, 12): _strip(149.9, 150.1, z, z + 5, 0.09, white)
	for z in range(370, 1410, 12): _strip(LANE_X - 0.1, LANE_X + 0.1, z, minf(z + 5, 1410), 0.09, white)
	for z in range(100, int(L) - 40, 50): _strip(144, 156, z, z + 0.4, 0.09, white)
	for r: float in [10.0, 20.0, 30.0, 40.0]: _ring(PAD, r - 0.12, 0.24, 0.09, UiKit.GOLD)
	for e: Array in WALLS: _strip(float(e[0]) - 0.1, float(e[0]) + 0.1, 380, WALL_Z, 0.06, white)
	_flush(_mat())
	for z in range(100, int(L) - 40, 100): _sign("%d" % (z - 50), Vector3(158, 1.6, z))
	for e: Array in HILLS: _sign("%d%%" % roundi(float(e[1]) * 100.0), Vector3(LANE_X + 9, 2.2, float(e[0]) - 6.0))
	for r: int in [10, 20, 30, 40]: _sign("%d" % r, Vector3(PAD.x + r, 0.7, PAD.y), 0.7)
	for e: Array in WALLS: _wall(e[0], e[1])
	_cones()

## خامة فيها مربعات كل 10 متر، عشان السرعة تتحسّ
func _grid_tex() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new(); r.seed = 7
	for y in 128:
		for x in 128:
			var g := 0.93 + r.randf() * 0.07
			if x < 1 or y < 1: g = 0.78
			img.set_pixel(x, y, Color(g, g, g))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _sign(t: String, at: Vector3, k := 1.0) -> void:
	var l := Label3D.new()
	l.text = t; l.font = WorldBuilder.ui_font(); l.font_size = 96; l.outline_size = 24
	l.pixel_size = 0.012 * k
	l.modulate = Color.WHITE; l.outline_modulate = Color(0.15, 0.07, 0.02)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.visibility_range_end = 160.0
	l.position = at + Vector3(0, WorldData.get_height(clampf(at.x, 1, W - 1), at.z), 0)
	stage.add_child(l)

func _wall(x: float, deg: float) -> void:
	var a := deg_to_rad(deg)
	var b := BoxMesh.new(); b.size = Vector3(0.6, 1.8, 24.0)
	var m := StandardMaterial3D.new(); m.albedo_color = Color("c8553a"); m.roughness = 1.0
	b.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = b; mi.position = Vector3(x, 0.9, WALL_Z); mi.rotation.y = a
	stage.add_child(mi)
	Collision.add_box(x, WALL_Z, 0.3, 12.0, a, 1.8)
	_sign("%d°" % roundi(deg), Vector3(x, 3.2, WALL_Z), 2.0)

## 10 مخاريط كل 20 متر: للعين بس، ما بتوقّف العربية
func _cones() -> void:
	var c := CylinderMesh.new(); c.top_radius = 0.04; c.bottom_radius = 0.24; c.height = 0.8; c.radial_segments = 10; c.rings = 1
	var m := StandardMaterial3D.new(); m.albedo_color = Color("ff7a1f"); m.roughness = 1.0
	c.material = m
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = c; mm.instance_count = 10
	for i in 10: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(LANE_X, 0.4, 420.0 + i * 20.0)))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
	stage.add_child(mi)

## صور للمراجعة:  --yardshot=<فولدر>
func _shots() -> void:
	var dir := str(DebugShot.args["yardshot"])
	for i in SPOTS.size():
		go(i)
		for f in 40: await get_tree().process_frame
		if i == 0: hud.gas_on = true
		for f in 60 if i == 0 else 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/yard_%d.png" % [dir, i])
	get_tree().quit()
