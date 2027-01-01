class_name WorldBuilder
extends Node3D
## بيبني العالم المرئي كله من WorldData: الأرض، الطرق والشوارع، الخيران، الحي الأول والسوق (DistrictBuilder)،
## الحِلَل، الفرقان، الحفاير، الشجر، الصخور. ويسجّل العوائق في Collision.


var W  # WorldData (autoload)
var R := RandomNumberGenerator.new()
var S := {}            # اسم → Scatter
var Q := {}            # جودة حسب الجهاز
var exits: Array = []
var terrain_mat: Material
var road_mat: Material
var asphalt_mat: Material
var focus             # Player — البلاطات بتتبنى حواليه
var focus_xz := Vector2.ZERO
var live := {}        # بلاطة → Node3D
var collided := {}    # بلاطات عوائقها اتسجّلت
var building := false
var load_r := 650.0
var budget_us := 5000
var _stream_t := 0.0
var district: DistrictBuilder
var stadium: StadiumBuilder
var orchard: OrchardBuilder
var cover: GroundCover

func rr(a: float, b: float) -> float: return R.randf_range(a, b)
func rand() -> float: return R.randf()
func pick(a: Array): return a[R.randi() % a.size()]
func gh(x: float, z: float) -> float: return W.get_height(x, z)

## HSL «خطي» زي three.js (عشان الألوان تطلع زي النسخة الأولى)
static func lin_hsl(h: float, s: float, l: float) -> Color:
	var c := Color.from_hsv(h, 0, 0)
	# تحويل HSL → RGB
	var q := l * (1.0 + s) if l < 0.5 else l + s - l * s
	var p := 2.0 * l - q
	var f := func(t: float) -> float:
		t = fposmod(t, 1.0)
		if t < 1.0 / 6.0: return p + (q - p) * 6.0 * t
		if t < 0.5: return q
		if t < 2.0 / 3.0: return p + (q - p) * (2.0 / 3.0 - t) * 6.0
		return p
	c = Color(f.call(h + 1.0 / 3.0), f.call(h), f.call(h - 1.0 / 3.0))
	return c.linear_to_srgb()

func free_spot(x: float, z: float, road: float, vpad: float) -> bool:
	return W.in_play(x, z) and W.road_dist(x, z) > road and W.near_settlement(x, z, vpad) == null \
		and not W.in_hafir(x, z, 10.0) and not W.in_town(x, z, vpad) and W.field_at(x, z, 3.0) == null

# ================================================================== البناء
## الحاجات الثابتة (المدينة والحِلَل والفرقان...) بتتبني مرة واحدة.
## الأرض والطرق والشجر بتتبني «بلاطة بلاطة» حول اللاعب (_process) — العالم 18.6 كم ما بيتحمّل كله في التلفون.
## tick(من 0 لـ 1) = نَفَس لشاشة التحميل بين الخطوات (الخط يتملي، وأندرويد ما يفتكر اللعبة وقفت). ترتيب البناء والعشوائي زي ما هم
var _tick := Callable()
func _breathe(k: float) -> void:
	if _tick.is_valid(): await _tick.call(k)

func build(start: Vector2, tick := Callable()) -> void:
	_tick = tick
	set_process(false)                 # البلاطات ما تتحمّل والعالم نصّو مبني
	W = WorldData
	R.seed = 4242
	Collision.clear(); Walkers.reset()
	# الكثافة الأساسية (زي النسخة الأولى) × مستوى الجودة (Quality)
	Q = {"acacia": 1100.0 * Quality.veg_scale("tree"), "baobab": 150.0 * Quality.veg_scale("tree")}
	_read_quality()
	terrain_mat = Looks.terrain()
	road_mat = Looks.road(false)
	asphalt_mat = Looks.road(true)
	var far := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(60000, 60000)
	far.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color("c28a55"); fm.roughness = 1.0
	far.material_override = fm
	far.position.y = -30
	add_child(far)
	_make_scatters()
	await _breathe(0.1)
	district = DistrictBuilder.new(self)
	stadium = StadiumBuilder.new(self)
	orchard = OrchardBuilder.new(self)
	_build_signs()
	await _breathe(0.2)
	await _build_villages()
	await _build_camps()
	_build_fields()
	_build_jebel_rocks()
	for k in S: S[k].build(self)
	_build_water()
	set_water(WorldClock.water)
	# البلاطات اللي حول البداية (مرة واحدة قبل ما اللعبة تبدأ)
	focus_xz = start
	var near := _wanted(start, Quality.fog_end())
	for i in near.size():
		_build_tile(near[i], true)
		await _breathe(0.6 + 0.4 * (i + 1) / near.size())
	cover = GroundCover.new(self)
	add_child(cover)
	set_process(true)
	_tick = Callable()

func _read_quality() -> void:
	Q["grass"] = 9000.0 * Quality.veg_scale("grass")
	Q["shrub"] = 2400.0 * Quality.veg_scale("shrub")
	Q["scrub"] = 1.0 * Quality.veg_scale("scrub")
	Q["far"] = Quality.far_trees()
	load_r = Quality.load_radius()
	budget_us = Quality.budget_us()

## مستوى الجودة اتغيّر واللعبة شغالة: الأبعاد فوراً، والبلاطات بتتبني من جديد واحدة واحدة ورا الكواليس.
## عدد الشجر بيفضل زي ما بدا: عوائقو مسجّلة في Collision بأماكنها، ولو اتغيّر بيتحرّك الشجر من عوائقو.
func apply_quality() -> void:
	if S.is_empty(): return
	_read_quality()
	for k in S:
		var r := _range_of(k)
		if r > 0.0: S[k].set_range(r)
	S["shrub"].cast = Quality.shrub_shadows()
	S["thorn"].cast = Quality.shrub_shadows()
	if cover != null: cover.reset()

# ------------------------------------------------------------------ البلاطات (تحميل حسب مكان اللاعب)
func _tile_dist(k: Vector2i, p: Vector2) -> float:
	var o: Vector2 = W.tile_origin(k)
	var q := Vector2(clampf(p.x, o.x, o.x + WorldData.TILE), clampf(p.y, o.y, o.y + WorldData.TILE))
	return q.distance_to(p)

## البلاطات القريبة (أقرب أول). ممكن تطلع برّه الحدود شوية عشان الأفق ما يكون فاضي.
func _wanted(p: Vector2, r: float) -> Array:
	var c: Vector2i = W.tile_key(p.x, p.y)
	var n := int(ceil(r / WorldData.TILE)) + 1
	var nt: Vector2i = W.tile_count()
	var out := []
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var k := c + Vector2i(dx, dz)
			if k.x < -2 or k.y < -2 or k.x > nt.x + 1 or k.y > nt.y + 1: continue
			if _tile_dist(k, p) <= r: out.append(k)
	out.sort_custom(func(a, b): return _tile_dist(a, p) < _tile_dist(b, p))
	return out

## يبني كل البلاطات حول نقطة فوراً (للصور التجريبية والنقل المفاجئ)
var _hold := 0.0                      # بعد النقل بشوية: اللاعب ممكن لسه ما وصل، فما نمسح البنيناهو ليهو
## البيوت والحيطان حوالين النقطة جاهزة؟
func ready_at(p: Vector2, r := 30.0) -> bool:
	return _wanted(p, r).all(func(k: Vector2i) -> bool: return live.has(k) and live[k].get_meta("done", false))

func load_around(p: Vector2) -> void:
	focus_xz = p; _hold = 0.25
	while not _later.is_empty(): _pump(1 << 30)
	for k in _wanted(p, Q["far"]):
		if not live.has(k) or not live[k].get_meta("done", false): _build_tile(k, true)

var _last_xz := Vector2.ZERO
var _since_xz := 0.0
var _vel := Vector2.ZERO

func _process(dt: float) -> void:
	if orchard != null: orchard.fruit.pump()
	_pump(budget_us / 2 if building else budget_us)
	if focus != null: focus_xz = Vector2(focus.pos.x, focus.pos.z)
	var cam := get_viewport().get_camera_3d()
	if cam != null: RenderingServer.global_shader_parameter_set("w_eye", cam.global_position)
	_stream_t -= dt; _hold -= dt
	_since_xz += dt
	if _stream_t > 0.0 or _hold > 0.0 or W == null: return
	_stream_t = 0.25
	# السرعة: البلاطات القدام أول، ومن غير انتظار بيناتهم
	var vel := (focus_xz - _last_xz) / maxf(_since_xz, 0.001)
	if vel.length() > 80.0: vel = Vector2.ZERO           # نقل مفاجئ
	_vel = _vel.lerp(vel, 0.6)
	_last_xz = focus_xz; _since_xz = 0.0
	var quick := _vel.length() > 14.0
	budget_us = int(Quality.budget_us() * (1.6 if quick else 1.0))
	if quick: _stream_t = 0.06
	for k in live.keys():
		if k != _now and _tile_dist(k, focus_xz) > load_r + 200.0:
			live[k].queue_free(); live.erase(k)
	if building and not THREADS: return
	var near := _wanted(focus_xz, load_r)
	# بيوت ناقصة قريب من المدى البيترسم: شغل أكتر في الفريم لحدي ما نلحق
	if near.any(func(k: Vector2i) -> bool: return _tile_dist(k, focus_xz) < Quality.town_far() + 60.0 and (not live.has(k) or not live[k].get_meta("done", false))): budget_us = int(Quality.budget_us() * 2.4)
	if quick:
		# سريع: بنبدا البلاطات القدام بدري (أقل من مسافة المسح الفوق، فما بتتبني وتتمسح)
		for k in _wanted(focus_xz + (_vel * 3.0).limit_length(170.0), load_r): if not near.has(k): near.append(k)
		var to := focus_xz + _vel.limit_length(60.0) * 6.0
		var rank := func(q: Vector2i) -> float:
			var c: Vector2 = W.tile_origin(q) + Vector2.ONE * WorldData.TILE * 0.5
			return WorldData.seg_dist(c, focus_xz, to)
		near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return rank.call(a) < rank.call(b))
	if THREADS: _ahead(near)
	if building: _stream_t = 0.25; return
	for k in near:
		if not live.has(k):
			_build_tile(k, false)
			return
	for k in near:                    # القديمة بعد تغيير الجودة
		if int(live[k].get_meta("tier")) != Quality.key():
			_build_tile(k, false)
			return

## البلاطة نفسها + الجارات اللي حاجات البلاطة دي بتلمس أرضها
func _ground_needed(k: Vector2i) -> Array:
	var need := {k: true}
	var touch := func(x: float, z: float, r: float) -> void:
		for q: Vector2 in [Vector2(x - r, z - r), Vector2(x + r, z - r), Vector2(x - r, z + r), Vector2(x + r, z + r)]: need[W.tile_key(q.x, q.y)] = true
	for j: int in W.plot_tiles.get(k, []):
		touch.call(W.plots[j * 6], W.plots[j * 6 + 1], Vector2(W.plots[j * 6 + 2], W.plots[j * 6 + 3]).length() * 0.5 + 3.0)
	for f: Dictionary in district.facility.in_tile(k): touch.call(float(f["x"]), float(f["z"]), Vector2(float(f["w"]), float(f["d"])).length() * 0.5 + 3.0)
	for run: Array in W.khor_runs.get(k, []):
		for i in range(int(run[1]), int(run[2]) + 1, 4):
			var p: Vector2 = W.khors[run[0]]["dense"][i]
			touch.call(p.x, p.y, float(W.khors[run[0]]["hw"]) + 17.0)
	for run: Array in W.road_runs.get(k, []):
		for i in range(int(run[1]), int(run[2]) + 1, 2):
			var p: Vector2 = W.roads[run[0]]["dense"][i]
			touch.call(p.x, p.y, float(W.roads[run[0]]["hw"]) + 2.0)
	return need.keys()

## المتصفح من غير خيوط: بنوزّع الشغل على الفريمات زي زمان
static var THREADS := not OS.has_feature("web")

# ------------------------------------------------------------------ البنا ورا الكواليس
## الأرض (ارتفاع وألوان) والبيوت والشجر كلها بتتحسب في خيوط تانية، والخيط البيرسم بيعمل العُقد بس.
## والأرض بتاعت البلاطات الجاية بتتجهّز بدري (AHEAD)، فالعربية السريعة ما بتستنى.
const AHEAD := 3
var _jobs := {}                       # ارتفاع: بلاطة ← [رقم المهمة، النتيجة]
var _surfs := {}                      # سطح: بلاطة ← [رقم المهمة، النتيجة]
var _needs := {}
var _now := Vector2i(1 << 20, 0)      # البلاطة البتتبني هسه
var _work := -1                       # مهمة البيوت والشجر

func _done(id: int) -> bool:
	if not WorkerThreadPool.is_task_completed(id): return false
	WorkerThreadPool.wait_for_task_completion(id)
	return true

func _ground(q: Vector2i) -> void:
	if W.tiles.has(q) or _jobs.has(q): return
	var out := {}
	_jobs[q] = [WorkerThreadPool.add_task(W.tile_job.bind(q, out), false, "ground"), out]

func _poll() -> void:
	for q: Vector2i in _jobs.keys():
		if _done(_jobs[q][0]): W.tile_commit(_jobs[q][1]["st"]); _jobs.erase(q)

func _surface(k: Vector2i) -> void:
	if _surfs.has(k): return
	var sf := _surface_start(W.tile_data(k))
	_surfs[k] = [WorkerThreadPool.add_task(_surface_rows.bind(sf, WorldData.TN + 1), false, "surface"), sf]

func _need(k: Vector2i) -> Array:
	if not _needs.has(k):
		if _needs.size() > 200: _needs.clear()
		_needs[k] = _ground_needed(k)
	return _needs[k]

func _ahead(near: Array) -> void:
	_poll()
	var n := 0
	for k: Vector2i in near:
		if live.has(k) or k == _now: continue
		n += 1
		if n > AHEAD: break
		for q: Vector2i in _need(k): _ground(q)
		if W.tiles.has(k): _surface(k)
	for k: Vector2i in _surfs.keys():           # اللاعب غيّر اتجاهو
		if k != _now and not near.has(k) and _done(_surfs[k][0]): _surfs.erase(k)

## البيوت بتستعمل حاجات مشتركة (district): أي بنا فوري بينتظر المهمة تخلص أول
func _join() -> void:
	if _work >= 0: WorkerThreadPool.wait_for_task_completion(_work); _work = -1

func _exit_tree() -> void:
	_join()                                     # ما نقفل واللعبة لسه بتحسب
	for l: Dictionary in [_jobs, _surfs]:
		for e: Array in l.values(): WorkerThreadPool.wait_for_task_completion(e[0])
		l.clear()

func _wait_work() -> void:
	while _work >= 0:
		if _done(_work): _work = -1; return
		await get_tree().process_frame

func _place_job(k: Vector2i, out: Dictionary) -> void:
	out["roads"] = _tile_roads(k)
	_tile_vegetation(k, null, true, 0, out)
	if not district.has_any(k): return
	var L := district.scatters()
	district.place(k, L, out["col_on"], out)
	out["town"] = L
	if not out["rest"]: _bake_job(L)
func _bake_job(L: Dictionary) -> void:
	for key: String in L: L[key].bake()

func _tile_node(k: Vector2i, arr: Array) -> Node3D:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var node := Node3D.new()
	node.name = "Tile_%d_%d" % [k.x, k.y]
	node.set_meta("tier", Quality.key())
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = terrain_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	return node

func _build_async(k: Vector2i) -> void:
	building = true; _now = k; phase = "ground"
	var began := Time.get_ticks_usec()
	while true:
		_poll()
		var miss := _need(k).filter(func(q: Vector2i) -> bool: return not W.tiles.has(q))
		if miss.is_empty(): break
		for q: Vector2i in miss: _ground(q)
		await get_tree().process_frame
	_surface(k)
	_join()
	W.snap = {}
	for q: Vector2i in _need(k): var td: Dictionary = W.tile_data(q); W.snap[q] = {"h": td["h"], "o": td["o"]}
	var out := {"rec": [], "col_on": not collided.has(k), "rest": district.has_rest(k) or W.plot_tiles.get(k, []).any(func(j: Variant) -> bool: return not Homes.of_plot(int(j)).is_empty())}
	Collision.rec = out["rec"]
	_work = WorkerThreadPool.add_task(_place_job.bind(k, out), true, "houses")
	while not _done(_surfs[k][0]): await get_tree().process_frame
	var node := _tile_node(k, _surfs[k][1]["arr"])
	_surfs.erase(k)
	var fresh := not live.has(k)                # بلاطة جديدة: الأرض بتظهر طوالي والبيوت وراها. القديمة بتتبدّل لما الجديدة تخلص
	if fresh: add_child(node); live[k] = node
	phase = "houses"
	await _wait_work()
	var ok := func() -> bool: return live.get(k) == node if fresh else true      # نقل مفاجئ بناها قبلنا
	if ok.call(): await _fill_tile(k, node, out, ok)
	if not ok.call(): node.queue_free()
	else:
		node.set_meta("done", true)
		if not fresh:
			if live.has(k): live[k].queue_free()
			add_child(node); live[k] = node
	building = false; _now = Vector2i(1 << 20, 0); _stream_t = 0.0
	if W.sync_log: print("TILE %s ready after %.0f ms" % [k, (Time.get_ticks_usec() - began) / 1000.0])

func _fill_tile(k: Vector2i, node: Node3D, out: Dictionary, ok: Callable) -> void:
	var col_on: bool = out["col_on"] and not collided.has(k)
	if col_on: for c: Callable in out["rec"]: c.call()
	_road_nodes(node, out["roads"])
	var town: Dictionary = out.get("town", {})
	if out.has("lamps"): node.set_meta("lamps", out["lamps"])
	if out["rest"]:
		await get_tree().process_frame
		_join()
		await district.rest(k, node, town, col_on, out)
		_join()
		_work = WorkerThreadPool.add_task(_bake_job.bind(town), true, "bake")
		await _wait_work()
	stadium.build_tile(k, node, col_on)
	if orchard != null and not out["tufts"].is_empty(): orchard.tufts[k] = out["tufts"]
	phase = "houses"
	# الحيطان والسقوف والشجر أول. الناس والأزيار والتفاصيل بتبان من قريب بس: في الطابور (_pump)
	var t0 := Time.get_ticks_usec()
	var rest := []
	for L: Dictionary in [town, out["veg"]]:
		for key: String in L:
			var sc: Scatter = L[key]
			if sc.baked.is_empty(): continue
			if sc.max_dist < LATE: rest.append([sc, key]); continue
			for e: Array in sc.baked:
				if Time.get_ticks_usec() - t0 > budget_us:
					await get_tree().process_frame
					if not ok.call(): return
					t0 = Time.get_ticks_usec()
				sc.put(node, e)
			sc.baked = []
	phase = "orchard"
	await orchard.build_tile(k, node, col_on, false)
	collided[k] = true
	if not rest.is_empty(): _later[k] = [node, rest]

const LATE := 95.0                    # الحاجة البتختفي قبل كدا ما مستعجلة
var _later := {}                      # بلاطة ← [العقدة، [[Scatter، اسمو]…]]
## التفاصيل الباقية: الأقرب للاعب أول. us = كم شغل في الفريم
func _pump(us: int) -> void:
	if _later.is_empty(): return
	var t0 := Time.get_ticks_usec()
	var best := Vector2i.ZERO; var bd := INF
	for k: Vector2i in _later.keys():
		if not is_instance_valid(_later[k][0]) or _later[k][0].is_queued_for_deletion(): _later.erase(k); continue
		var d := _tile_dist(k, focus_xz)
		if d < bd: bd = d; best = k
	if bd == INF: return
	var node: Node3D = _later[best][0]
	var l: Array = _later[best][1]
	while not l.is_empty():
		var sc: Scatter = l[-1][0]
		while not sc.baked.is_empty():
			if Time.get_ticks_usec() - t0 > us: return
			sc.put(node, sc.baked.pop_front())
		if People.KEYS.has(l[-1][1]): People.tag(sc)
		l.pop_back()
	_later.erase(best)

## الحِلَل والفرقان والحفاير القريبة من البلاطة (عشان _soil ما تلفّ عليهم كلهم لكل نقطة)
func _soil_start(o: Vector2) -> Dictionary:
	var c := o + Vector2.ONE * WorldData.TILE * 0.5
	var near := func(l: Array) -> Array:
		return l.filter(func(e: Dictionary) -> bool: return Vector2(float(e["x"]), float(e["z"])).distance_to(c) < float(e["r"]) + 20.0 + WorldData.TILE * 0.75)
	var parts: Array = W.market_parts.filter(func(p: Dictionary) -> bool: return Vector2(float(p["x"]), float(p["z"])).distance_to(c) < maxf(float(p["w"]), float(p["d"])) * 0.6 + WorldData.TILE * 0.75)
	parts += W.stations.filter(func(p: Dictionary) -> bool: return Vector2(float(p["x"]), float(p["z"])).distance_to(c) < float(p["w"]) * 0.6 + WorldData.TILE * 0.75)
	return {"settle": near.call(W.settle), "hafirs": near.call(W.hafirs), "parts": parts}

## x = وين حشيش الخريف بيقوم (1 خلا، 0 تراب مدقوق)، y = عمق حوض الحفير (0..1، نفس معادلة الارتفاع)
func _soil(near: Dictionary, x: float, z: float) -> Vector2:
	var open: float = 1.0 - 0.6 * W.district_mask(x, z).x
	if not W.market.is_empty(): open *= WorldData.ss(0.0, 12.0, WorldData.rect_sd(x, z, W.market))
	for p: Dictionary in near["parts"]: open *= WorldData.ss(0.0, 5.0, WorldData.rect_sd(x, z, p))
	for f: Dictionary in W.flats_near(x, z): open *= 1.0 - 0.8 * WorldData.ss(8.0, 0.0, WorldData.rect_sd(x, z, f))
	for v: Dictionary in near["settle"]:
		var r: float = v["r"]
		open *= 1.0 - 0.92 * WorldData.ss(r * 0.8, r * 0.3, Vector2(x - float(v["x"]), z - float(v["z"])).length())
	var bowl := 0.0
	for h: Dictionary in near["hafirs"]:
		var hr: float = h["r"]
		bowl = maxf(bowl, WorldData.ss(hr + 14.0, hr * 0.35, Vector2(x - float(h["x"]), z - float(h["z"])).length()))
	return Vector2(open, bowl)

## سطح البلاطة: النقاط والألوان. _surface_rows بترجّع true لما تخلص (وبتنفع في خيط تاني)
func _surface_start(td: Dictionary) -> Dictionary:
	var n := (WorldData.TN + 1) * (WorldData.TN + 1)
	var v := PackedVector3Array(); v.resize(n)
	var nr := PackedVector3Array(); nr.resize(n)
	var c := PackedColorArray(); c.resize(n)
	var a := PackedVector2Array(); a.resize(n)
	var b := PackedVector2Array(); b.resize(n)
	return {"td": td, "row": 0, "v": v, "n": nr, "c": c, "a": a, "b": b}

func _surface_rows(sf: Dictionary, count: int) -> bool:
	# (قراية بس: بتشتغل في خيط تاني)
	var TA := WorldData.TA
	var N := WorldData.TN + 1
	var C := WorldData.CELL
	var td: Dictionary = sf["td"]
	var h: PackedFloat32Array = td["h"]
	var rd: PackedFloat32Array = td["rd"]
	var kd: PackedFloat32Array = td["kd"]
	var o: Vector2 = td["o"]
	var verts: PackedVector3Array = sf["v"]
	var nor: PackedVector3Array = sf["n"]
	var cols: PackedColorArray = sf["c"]
	var uv1: PackedVector2Array = sf["a"]
	var uv2: PackedVector2Array = sf["b"]
	var mask := [Vector4.ZERO]
	if not sf.has("soil"): sf["soil"] = _soil_start(o)
	var soil: Dictionary = sf["soil"]
	var r0: int = sf["row"]
	var r1 := mini(r0 + count, N)
	for i in range(r0, r1):
		var ai := i + 1
		var z := o.y + ai * C
		for j in N:
			var aj := j + 1
			var a := ai * TA + aj
			var x := o.x + aj * C
			verts[i * N + j] = Vector3(x, h[a], z)
			nor[i * N + j] = Vector3(h[a - 1] - h[a + 1], 2.0 * C, h[a - TA] - h[a + TA]).normalized()
			var co: Color = W.color_core(x, z, rd[a], kd[a], mask)
			var mk: Vector4 = mask[0]
			var so := _soil(soil, x, z)
			co.a = so.x
			cols[i * N + j] = co
			# UV.y: قاع الخور 0..1، ولحدي 2 في وسطو (الموية). سالب = حوض الحفير
			uv1[i * N + j] = Vector2(mk.x, -so.y if so.y > 0.0 else mk.y + WorldData.ss(7.0, 0.5, kd[a])); uv2[i * N + j] = Vector2(mk.z, mk.w)
	sf["v"] = verts; sf["n"] = nor; sf["c"] = cols; sf["a"] = uv1; sf["b"] = uv2
	sf["row"] = r1
	if r1 < N: return false
	var idx := PackedInt32Array(); idx.resize((N - 1) * (N - 1) * 6)
	var t := 0
	for i in N - 1:
		for j in N - 1:
			var a := i * N + j
			var b := (i + 1) * N + j
			var c := (i + 1) * N + j + 1
			var d := i * N + j + 1
			idx[t] = a; idx[t + 1] = d; idx[t + 2] = b
			idx[t + 3] = b; idx[t + 4] = d; idx[t + 5] = c
			t += 6
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = nor; arr[Mesh.ARRAY_COLOR] = cols; arr[Mesh.ARRAY_INDEX] = idx
	arr[Mesh.ARRAY_TEX_UV] = uv1; arr[Mesh.ARRAY_TEX_UV2] = uv2
	sf["arr"] = arr
	return true

## sync = true: كله مرة واحدة. false: بنوزّع الشغل على فريمات (budget_us في الفريم) عشان اللعبة ما تقيف.
var phase := ""      # آخر خطوة في بنا البلاطات (soak_test بيطبعها مع الفريمات البطيئة)

func _build_tile(k: Vector2i, sync: bool) -> void:
	if THREADS and not sync: _build_async(k); return
	# الفوري (نقل مفاجئ) ما بيلمس building: كان بيقفلو والبنا التاني لسه شغال، فتبقى سلسلتين وكل بلاطة تتبني مرتين
	if sync: _join()
	else: building = true
	phase = "ground"
	var began := Time.get_ticks_usec()
	var t0 := Time.get_ticks_usec()
	var td: Dictionary
	# الأرض بتاعة البلاطة، ومعاها أي جارة بتركب فيها حيشان أو دروب من هنا. لو ما جهّزناها هنا
	# get_height بتحسبها كلها في فريم واحد (رجّة 170 مللي على اللابتوب)
	for q: Vector2i in _ground_needed(k):
		if _jobs.has(q): WorkerThreadPool.wait_for_task_completion(_jobs[q][0]); W.tile_commit(_jobs[q][1]["st"]); _jobs.erase(q)
		if W.tiles.has(q): continue
		var st: Dictionary = W.tile_prepare(q)
		while not W.tile_compute_rows(st, 1):
			if not sync and Time.get_ticks_usec() - t0 > budget_us:
				await get_tree().process_frame
				t0 = Time.get_ticks_usec()
		W.tile_commit(st)
	td = W.tile_data(k)
	# الألوان + المجسم
	var arr := []
	var sf := _surface_start(td)
	while not _surface_rows(sf, 1):
		if not sync and Time.get_ticks_usec() - t0 > budget_us:
			await get_tree().process_frame
			t0 = Time.get_ticks_usec()
	arr = sf["arr"]
	t0 = Time.get_ticks_usec()
	var node := _tile_node(k, arr)
	phase = "roads"
	_road_nodes(node, _tile_roads(k))
	var col_on := not collided.has(k)
	phase = "plants"
	await _tile_vegetation(k, node, sync, t0)
	phase = "houses"
	await district.build_tile(k, node, col_on, sync)
	stadium.build_tile(k, node, col_on)
	phase = "orchard"
	await orchard.build_tile(k, node, col_on, sync)
	if live.has(k):
		if k == _now: live[k].visible = false        # نص مبنية والبنا التاني لسه شغال فيها: هو البيمسحها
		else: live[k].queue_free()
	phase = "show"
	node.set_meta("done", true)
	add_child(node)
	live[k] = node
	if not sync: building = false
	if W.sync_log: print("TILE %s ready after %.0f ms" % [k, (Time.get_ticks_usec() - began) / 1000.0])

# ------------------------------------------------------------------ الطرق
## شريط الطريق جوه البلاطة: كل قطعة بتاخد نقطتها والنقطة البعدها (ما في فراغ ولا تكرار بين البلاطات)
func _tile_roads(k: Vector2i) -> Array:          # [[زلط؟، المجسم أرقام]…]
	var runs: Array = W.road_runs.get(k, [])
	var both := []
	for paved: bool in [false, true]:
		var mine := runs.filter(func(r: Array) -> bool: return (W.roads[r[0]]["kind"] == "arterial") == paved)
		if not mine.is_empty(): both.append([paved, _road_ribbon(k, mine, paved)])
	return both

func _road_nodes(node: Node3D, list: Array) -> void:
	if list.is_empty(): return
	var both := Node3D.new()
	both.name = "Roads"
	for e: Array in list:
		var mi := MeshInstance3D.new()
		mi.name = "Paved" if e[0] else "Dirt"
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[1])
		mi.mesh = mesh
		mi.material_override = asphalt_mat if e[0] else road_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		both.add_child(mi)
	node.add_child(both)

func _road_ribbon(k: Vector2i, runs: Array, paved: bool) -> Array:
	var o: Vector2 = W.tile_origin(k)
	var T := WorldData.TILE
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	# الزلط أعلى حبة، وفي نقاط زيادة في النص عشان الطريق يبقى مقبّب والأرض ما تطلع فوقو
	# كان 0.15 و0.12، فعجل العربات ورجلين الناس كانو غاطسين تحت وش الشارع. الأرض ما بتطلع فوق الشريط أكتر من 4 سنتي
	# (اتقاست في 28 ألف نقطة)، والباقي بيعملو road.gdshader: بيقرّب الشارع للكاميرا حبة في العمق بس
	var lift := 0.035 if paved else 0.03
	var cols := [1.0, 0.0, -1.0] if paved else [1.0, -1.0]
	var nc := cols.size()
	for run in runs:
		var road: Dictionary = W.roads[run[0]]
		var pts: PackedVector2Array = road["dense"]
		var cum: PackedFloat32Array = road["cum"]
		var HW: float = road["hw"]
		var i1: int = mini(run[2] + 1, pts.size() - 1)
		var cnt := 0
		for i in range(run[1], i1 + 1):
			var tg := (pts[mini(pts.size() - 1, i + 1)] - pts[maxi(0, i - 1)]).normalized()
			var nrm := Vector2(-tg.y, tg.x)
			var v := cum[i] / (4.0 * HW)      # الخامة 1:2 → تتكرر كل «ضعف العرض» (ما بتتمطط)
			for c: float in cols:
				var p := pts[i] + nrm * HW * c
				st.set_uv(Vector2(0.5 - c * 0.5, v)); st.set_uv2(Vector2(HW, 0)); st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(p.x, _gh_in(p, o, T) + lift + (0.02 if paved and c == 0.0 else 0.0), p.y))
			if cnt > 0:
				for c in nc - 1:
					var q := base + cnt * nc + c
					st.add_index(q - nc); st.add_index(q); st.add_index(q - nc + 1)
					st.add_index(q - nc + 1); st.add_index(q); st.add_index(q + 1)
			cnt += 1
		base += cnt * nc
	return st.commit_to_arrays()

## ارتفاع نقطة بعد ما نقرّبها لجوه البلاطة (عشان ما نحسب بلاطة جارة كاملة عشان 3 متر)
func _gh_in(p: Vector2, o: Vector2, T: float) -> float:
	return gh(clampf(p.x, o.x + 0.01, o.x + T - 0.01), clampf(p.y, o.y + 0.01, o.y + T - 0.01))

# ------------------------------------------------------------------ المجسمات الموزعة
## مجسم → كم متر زيادة على Quality.far_trees()
const FAR_PLUS := {"baobab": 60, "acaciaA": 40, "acaciaB": 40, "heglig": 40, "doumA": 60, "doumB": 60, "neem": 40, "rock": 80,
	"mango": 40, "omango": 60, "omango2": 60, "guava": -50, "lemon": -50, "deleib": 90, "tukul": 40, "thatch": 40, "wall": 40, "fence": 20, "body": 40, "hall": 60, "zinc": 40, "pole": 20,
	"rakuba": 10, "stallRoof": 30, "stallPosts": 10, "kiosk": 30, "clothes": 0, "sacks": -60,
	"mosque": 120, "minaret": 160, "dome": 120, "tank": 120, "shops": 40, "shopPair": 40, "soukPair": 40, "matHut": 40}

## كم النبات بيتغيّر مع الفصول (foliage.gdshader). النيم والمانجو والدوم والدليب خُضر طول السنة: ما في هنا
const SEASONS := {
	"grass": {"s_green": 0.75, "s_dry": 0.7, "s_size": 0.5, "s_drop": 0.55},
	"scrub": {"s_green": 0.70, "s_dry": 0.7, "s_size": 0.35, "s_drop": 0.45},
	"shrub": {"s_green": 0.35, "s_dry": 0.5, "s_size": 0.16, "s_drop": 0.10},
	"usher": {"s_green": 0.10, "s_dry": 0.15, "s_size": 0.10},
	"stubble": {"s_dry": 0.6},
	"acaciaA": {"s_green": 0.30, "s_dry": 0.38},
	"acaciaB": {"s_green": 0.28, "s_dry": 0.45},
	"heglig": {"s_green": 0.20, "s_dry": 0.15},
	"neem": {"s_green": 0.15, "s_dry": 0.08}, "mango": {"s_green": 0.10, "s_dry": 0.05},
	"omango": {"s_green": 0.10, "s_dry": 0.05}, "omango2": {"s_green": 0.10, "s_dry": 0.05}, "guava": {"s_green": 0.15, "s_dry": 0.10}, "lemon": {"s_green": 0.12, "s_dry": 0.06},
	"doumA": {"s_green": 0.12, "s_dry": 0.18}, "doumB": {"s_green": 0.12, "s_dry": 0.18}, "deleib": {"s_green": 0.10, "s_dry": 0.12},
	"baobab": {"s_green": 0.25, "s_dry": 0.4, "bare_at": Vector3(0, 7.2, 0)},
}

func _make_scatters() -> void:
	S = {
		"baobab": _tree("baobab", "tebeldi", 0.003),
		"acaciaA": _tree("acaciaA", "talh", 0.008),
		"acaciaB": _tree("acaciaB", "hashab", 0.009),
		"heglig": _tree("heglig", "heglig", 0.006),
		"doumA": _tree("doumA", "doum", 0.005),
		"doumB": _tree("doumB", "doum2", 0.005),
		"neem": _tree("neem", "neem", 0.005),
		"shrub": Scatter.new(Looks.plant("kitir"), 200, Quality.shrub_range(), Quality.shrub_shadows(), Looks.foliage("shrub", 0.02)),
		"usher": Scatter.new(Looks.plant("usher"), 200, Quality.shrub_range(), Quality.shrub_shadows(), Looks.foliage("usher", 0.02)),
		"grass": Scatter.new(Looks.plant("tuft_tall"), 110, Quality.grass_range(), false, Looks.foliage("grass", 0.10)),
		"scrub": Scatter.new(Looks.plant("tuft_tall"), 110, Quality.grass_range() + 30.0, false, Looks.foliage("scrub", 0.08)),
		"rock": Scatter.new(Props.rock(), 400, _range_of("rock"), true),
		"tukul": Scatter.new(Props.tukul(), 400, _range_of("tukul"), true, Looks.straw(true)),
		"rakuba": Scatter.new(Props.rakuba(), 400, _range_of("rakuba"), true, Looks.straw(false)),
		"stallRoof": Scatter.new(Props.stall_roof(), 400, _range_of("stallRoof"), true, Looks.surface(Color.WHITE, 0.8, 0.0, 0.0)),
		"stallPosts": Scatter.new(Props.stall_posts(), 400, _range_of("stallPosts"), true),
		"stick": Scatter.new(Props.stick(), 200, 220, true),
		"well": Scatter.new(Props.well(), 400, 300, true),
		"wall": Scatter.new(Props.unit_box(), 400, _range_of("wall"), true),
		"wmud": Scatter.new(Props.wall_mud(), 150, 170, false),
		"wbrick": Scatter.new(Props.wall_brick(), 150, 170, false),
		"trim": Scatter.new(Props.unit_box(), 150, 170, false, Looks.surface(Color.WHITE, 1.0, 0.0)),
		"pillar": Scatter.new(Props.unit_box(), 150, 200, false),
		"gate": Scatter.new(Props.gate(), 400, 300, true),
		"mango": _tree("mango", "mango", 0.004),
		"omango": _orchard_tree("omango", 0.0022),
		"omango2": _orchard_tree("omango2", 0.003),
		"guava": _orchard_tree("guava", 0.007),
		"lemon": _orchard_tree("lemon", 0.007),
		"deleib": _tree("deleib", "deleib", 0.0015),
		"body": Scatter.new(Props.body(), 400, _range_of("body"), true),
		"hall": Scatter.new(Props.hall(), 400, _range_of("hall"), true),
		"zinc": Scatter.new(Props.zinc_sheet(), 400, _range_of("zinc"), true, zinc_mat()),
		"thatch": Scatter.new(Props.thatch(), 400, _range_of("thatch"), true, Looks.straw(true)),
		"fence": Scatter.new(Props.fence(), 400, _range_of("fence"), true, Looks.straw(false)),
		"frontM": Scatter.new(Props.front_m(), 150, 170, false),
		"frontS": Scatter.new(Props.front_s(), 150, 170, false),
		"window": Scatter.new(Props.window(), 150, 170, false),
		"post": Scatter.new(Props.post(), 150, 170, false),
		"pole": Scatter.new(Props.power_pole(), 400, _range_of("pole"), false),
		"gateBars": Scatter.new(Props.gate_bars(), 150, 200, false),
		"flag": Scatter.new(Props.flagpole(), 400, 300, false),
		"minaret": Scatter.new(Props.minaret(), 400, _range_of("minaret"), true),
		"dome": Scatter.new(Props.dome(), 400, _range_of("dome"), true),
		"shopFace": Scatter.new(HallShops.mesh("trim"), 150, 170, false),
		"shopPair": Scatter.new(HallShops.mesh("wide"), 400, _range_of("shopPair"), true),
		"shopDoor": Scatter.new(Props.shop_door(), 150, 170, false),
		"shopOpen": Scatter.new(Props.shop_open(), 150, 170, false, Props.shop_open_mat()),
		"soukPair": Scatter.new(HallShops.mesh("pair"), 400, _range_of("soukPair"), false),
		"soukDoor": Scatter.new(HallShops.mesh("door"), 150, 170, false, HallShops.mat(true)),
		"drape": Scatter.new(Props.drape(), 150, 90, false, Looks.surface(Color.WHITE, 0.6, 0.0, 0.0)),
		"pots": Scatter.new(Props.pots(), 150, 90, false),
		"kiosk": Scatter.new(Props.kiosk(), 400, _range_of("kiosk"), true),
		"clothes": Scatter.new(Props.clothes(), 150, _range_of("clothes"), true, Looks.surface(Color.WHITE, 0.6, 0.0, 0.0)),
		"bales": Scatter.new(Props.bales(), 150, 200, true),
		"cottonHeap": Scatter.new(Props.cotton_heap(), 150, 200, true),
		"yardGoat": Scatter.new(Props.goat(), 150, 90, true),
		"manStand": Scatter.new(People.mesh("manStand"), 40, 110, true, People.mat()),
		"manSit": Scatter.new(People.mesh("manSit"), 40, 110, true, People.mat()),
		"womanStand": Scatter.new(People.mesh("womanStand"), 40, 110, true, People.mat()),
		"womanSit": Scatter.new(People.mesh("womanSit"), 40, 110, true, People.mat()),
		"boyStand": Scatter.new(People.mesh("boyStand"), 40, 110, true, People.mat()),
		"boySit": Scatter.new(People.mesh("boySit"), 40, 110, true, People.mat()),
		"girlStand": Scatter.new(People.mesh("girlStand"), 40, 110, true, People.mat()),
		"girlSit": Scatter.new(People.mesh("girlSit"), 40, 110, true, People.mat()),
		"shirtStand": Scatter.new(People.mesh("shirtStand"), 40, 110, true, People.mat()),
		"shirtSit": Scatter.new(People.mesh("shirtSit"), 40, 110, true, People.mat()),
		"capStand": Scatter.new(People.mesh("capStand"), 40, 110, true, People.mat()),
		"coatStand": Scatter.new(People.mesh("coatStand"), 40, 110, true, People.mat()),
		"goodsA": Scatter.new(Props.goods("spice"), 150, 90, false),
		"goodsB": Scatter.new(Props.goods("mango"), 150, 90, false),
		"meat": Scatter.new(Props.meat(), 150, 90, false),
		"veg": Scatter.new(Props.veg(), 150, 90, false),
		"heap": Scatter.new(Props.grain_heap(), 150, 110, true),
		"sacks": Scatter.new(Props.sacks(), 150, _range_of("sacks"), true),
		"zir": Scatter.new(Props.zir_stand(), 150, 110, true),
		"angareb": Scatter.new(Props.angareb(), 150, 90, false),
		"bench": Scatter.new(Props.bench(), 150, 90, false),
		"mosque": Scatter.new(Props.mosque(), 400, _range_of("mosque"), true),
		"tank": Scatter.new(Props.tank(), 400, _range_of("tank"), true),
		"shops": Scatter.new(Props.shops(), 400, _range_of("shops"), true),
		"matHut": Scatter.new(Props.mat_hut(), 400, _range_of("matHut"), true, Looks.straw(false)),
		"stubble": Scatter.new(Looks.plant("tuft_fine"), 120, 170, false, Looks.foliage("stubble", 0.05)),
		"sesame": Scatter.new(Props.sesame(), 200, 320, true),
		"trough": Scatter.new(Props.trough(), 400, 250, true),
		"fire": Scatter.new(Props.fire(), 400, 200),
	}
	for w: int in MarketHall.SHOPS: S["souk%d" % w] = Scatter.new(HallShops.mesh(str(w)), 150, 90, false, HallShops.mat(false))
	# شوك الزريبة ميّت: نفس الشجيرة بخامة ما بتخضر
	S["thorn"] = Scatter.new(Looks.plant("thorn"), 200, Quality.shrub_range(), Quality.shrub_shadows(), Looks.foliage("thorn", 0.01))
	for k: String in SEASONS:
		for p: String in SEASONS[k]:
			for m: ShaderMaterial in [S[k].mat, S[k].hi_mat]: if m != null: m.set_shader_parameter(p, SEASONS[k][p])

## شجرة بنسختين: قريبة وبعيدة
func _tree(key: String, mesh: String, wind: float) -> Scatter:
	var s := Scatter.new(Looks.plant(mesh + "_lo"), 400, _range_of(key), true, Looks.foliage(key, wind, 1.0, -1))
	s.hi = Looks.plant(mesh + "_hi"); s.hi_mat = Looks.foliage(key, wind, 1.0, 1)
	return s

const ORCHARD_LOD := 0.7
## شجر الجناين: صورتو براها (art/nature/scripts/orchard_cards.py)، والورق بين الكاميرا واللاعب بيختفي
func _orchard_tree(key: String, wind: float) -> Scatter:
	var s := _tree(key, key, wind)
	for m: ShaderMaterial in [s.mat, s.hi_mat]:
		m.set_shader_parameter("atlas", load("res://assets/nature/orchard_atlas.png"))
		m.set_shader_parameter("near_cut", 9.0)
		m.set_meta("lod_k", ORCHARD_LOD)
		m.set_shader_parameter("lod_at", Quality.tree_lod() * ORCHARD_LOD)
	s.hi_k = ORCHARD_LOD
	return s

## خامة الزنك المموّج (كل السقوف والمظلات)
static var _zinc: ShaderMaterial
static func zinc_mat() -> ShaderMaterial:
	if _zinc == null:
		_zinc = ShaderMaterial.new()
		_zinc.shader = load("res://shaders/zinc.gdshader")
		_zinc.set_shader_parameter("detail_tex", load("res://assets/textures/detail_wall.png"))
		_zinc.set_shader_parameter("photo_tex", load("res://assets/nature/walls.png"))
	return _zinc

## الأبعاد المربوطة بمستوى الجودة. -1 = بُعد ثابت
func _range_of(k: String) -> float:
	if FAR_PLUS.has(k): return float(Q["far"]) + float(FAR_PLUS[k])
	match k:
		"shrub", "thorn", "usher": return Quality.shrub_range()
		"grass": return Quality.grass_range()
		"scrub": return Quality.grass_range() + 30.0
	return -1.0

func _mud_col() -> Color: return lin_hsl(rr(0.06, 0.08), rr(0.35, 0.45), rr(0.2, 0.27))
func _tint() -> Color: return lin_hsl(0.08, 0.12, rr(0.86, 1.0))

func _single(mesh: Mesh, pos: Vector3, ry: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Looks.surface()
	mi.position = pos
	mi.rotation.y = ry
	add_child(mi)

# ------------------------------------------------------------------ المدينة
## لافتات: السوق، والطرق الحقيقية الطالعة من الخريطة
func _build_signs() -> void:
	var m: Dictionary = W.market
	if not m.is_empty():
		# لافتة السوق على أقرب شارع للجهة الطويلة
		var c := cos(float(m["ry"]))
		var s := sin(float(m["ry"]))
		var best := Vector3(0, 0, 1e9)
		for side in [-1.0, 1.0]:
			var lz: float = side * (float(m["d"]) * 0.5 + 2.0)
			var p := Vector2(float(m["x"]) + lz * s, float(m["z"]) + lz * c)
			var rd: float = W.road_dist(p.x, p.y)
			if rd < best.z: best = Vector3(p.x, p.y, rd)
		_sign(str(m["name"]), best.x, best.y, float(m["ry"]))      # موازية للسوق، مكتوبة من الجهتين
		# أجزاء التوسعة: لافتة في الراس القريب من الشارع، في خط صف الفرشات (الممرات فاضية)
		for part: Dictionary in W.market_parts:
			if part["name"] == m["name"] or part["id"] == "market_hall": continue      # السوق المسقوف لافتاتو على أبوابو (MarketHall)
			var u := 6.5 if part["id"] == "market_meat" else 0.0
			var near := Vector3(0, 0, 1e9)
			for side: float in [-1.0, 1.0]:
				var v: float = side * (float(part["d"]) * 0.5 - 0.5)
				var p := Vector2(float(part["x"]) + u * c + v * s, float(part["z"]) - u * s + v * c)
				var rd: float = W.road_dist(p.x, p.y)
				if rd < near.z: near = Vector3(p.x, p.y, rd)
			_sign(str(part["name"]), near.x, near.y, float(m["ry"]))
	# لافتات الطرق الحقيقية الطالعة من الخريطة (من اسم الطريق في OpenStreetMap)
	for road in W.roads:
		if road["exit"] == "": continue
		var pts: PackedVector2Array = road["dense"]
		var at_end: bool = road["exit_at"] != "start"
		var i := pts.size() - 1 if at_end else 0
		var step := -1 if at_end else 1
		while i > 0 and i < pts.size() - 1 and not W.in_bounds(pts[i].x, pts[i].y, WorldData.PLAY_MARGIN + 30): i += step
		var p := pts[i]
		var q := pts[clampi(i + step * 3, 0, pts.size() - 1)]
		var dv := (p - q).normalized()
		_sign("إلى " + str(road["exit"]), p.x - dv.y * (float(road["hw"]) + 2.0), p.y + dv.x * (float(road["hw"]) + 2.0), atan2(-dv.x, -dv.y))

static var _font: Font
static func ui_font() -> Font:
	if _font == null:
		# خط عربي مرفق مع اللعبة (المتصفح والتلفون ما بيقدروا يستعملوا خطوط الجهاز دايماً)
		var f: FontFile = load("res://assets/fonts/NotoSansArabic.ttf")
		var v := FontVariation.new()
		v.base_font = f
		v.variation_opentype = {"wght": 600}
		v.fallbacks = [ThemeDB.fallback_font]
		_font = v
	return _font

## لافتة طريق خضراء بالعربي
func _sign(text: String, x: float, z: float, ry: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, gh(x, z), z)
	root.rotation.y = ry
	add_child(root)
	var k := MeshKit.new(1)
	k.box(Vector3(3.2, 1.0, 0.08), Color("2f6a46"), MeshKit.T(Vector3(0, 2.4, 0)))
	k.box(Vector3(3.0, 0.82, 0.09), Color("f2ead8"), MeshKit.T(Vector3(0, 2.4, 0)))
	k.box(Vector3(2.9, 0.72, 0.1), Color("2f6a46"), MeshKit.T(Vector3(0, 2.4, 0)))
	for s in [-1.3, 1.3]: k.cyl(0.06, 0.06, 2.4, 5, Color("777777"), MeshKit.T(Vector3(s, 1.2, 0)))
	var mi := MeshInstance3D.new(); mi.mesh = k.commit(); mi.material_override = Looks.surface()
	root.add_child(mi)
	for side in [0.0, PI]:
		var lb := Label3D.new()
		lb.text = text
		lb.font = ui_font()
		lb.font_size = 96
		lb.pixel_size = 0.0045
		lb.outline_size = 0; lb.shaded = true
		lb.modulate = Color.WHITE
		lb.position = Vector3(0, 2.4, 0.06).rotated(Vector3.UP, side)
		lb.rotation.y = side
		lb.double_sided = false
		root.add_child(lb)

# ------------------------------------------------------------------ الحِلَل
func _build_villages() -> void:
	var done := 0.0
	for v in W.villages:
		var vx: float = v["x"]
		var vz: float = v["z"]
		var vr: float = v["r"]
		S["well"].add(vx + 3, gh(vx + 3, vz + 2), vz + 2, rand() * 6.28); Collision.add_circle(vx + 3, vz + 2, 1.4)
		for i in 3:
			for t in 30:
				var a := rand() * TAU
				var d := rr(10, 20)
				var x := vx + cos(a) * d
				var z := vz + sin(a) * d
				if W.road_dist(x, z) < 7: continue
				S["neem"].add(x, gh(x, z) - 0.1, z, rand() * 6.28, rr(0.85, 1.2)); Collision.add_circle(x, z, 0.5)
				break
		# قرية عندها بيوت حقيقية (بصمات المباني): DistrictBuilder بيبنيها. الدوران هنا بيفضل عشان باقي الدنيا ما يتغيّر شكلها
		var drawn: bool = not v.has("plots")
		var n_comp: int = max(4, int(round(vr / 9.0)))
		var placed: Array = []
		for kk in n_comp:
			for t in 60:
				var a := rand() * TAU
				var d := rr(vr * 0.45, vr * 0.9)
				var cx := vx + cos(a) * d
				var cz := vz + sin(a) * d
				var cr := rr(8, 11)
				if W.road_dist(cx, cz) < cr + 4.5 or W.khor_dist(cx, cz) < cr + 12: continue
				var clash := false
				for p in placed:
					if Vector2(p.x - cx, p.y - cz).length() < p.z + cr + 3: clash = true; break
				if clash: continue
				placed.append(Vector3(cx, cz, cr))
				var ent := atan2(vz - cz, vx - cx)
				var step := 0.42 / cr
				var s := 0.0
				while s < TAU:
					var diff := angle_difference(ent, s)
					if absf(diff) >= 2.2 / cr:
						var x := cx + cos(s) * cr
						var z := cz + sin(s) * cr
						var q := [rand() * 6, rr(0.75, 1.25), rr(0.75, 1.0), rr(-0.12, 0.12), rr(-0.12, 0.12)]
						if drawn: S["stick"].add(x, gh(x, z) - 0.1, z, q[0], 1, q[1], lin_hsl(0.08, 0.3, q[2]), q[3], q[4]); Collision.add_circle(x, z, 0.12)
					s += step
				var nh := 2 if rand() < 0.5 else 3
				for h in nh:
					var ha := ent + PI + (h - (nh - 1) / 2.0) * 1.25
					var hd := cr - 3.4
					var hx := cx + cos(ha) * hd
					var hz := cz + sin(ha) * hd
					var sc := rr(0.85, 1.08)
					var sy := sc * rr(0.92, 1.1)
					var tint := _tint()
					if drawn: S["tukul"].add(hx, gh(hx, hz) - 0.05, hz, atan2(cx - hx, cz - hz), sc, sy, tint); Collision.add_circle(hx, hz, 2.35 * sc, 3.0 * sc)
				if rand() < 0.7:
					var ra := ent + rr(-0.6, 0.6)
					var rx := cx + cos(ra) * 2.5
					var rz := cz + sin(ra) * 2.5
					if drawn: S["rakuba"].add(rx, gh(rx, rz), rz, ent)
				break
		done += 1.0; await _breathe(0.2 + 0.26 * done / W.villages.size())

# ------------------------------------------------------------------ فرقان الرحّل
func _build_camps() -> void:
	var done := 0.0
	for c in W.camps:
		var cx: float = c["x"]
		var cz: float = c["z"]
		S["fire"].add(cx, gh(cx, cz), cz, rand() * 6)
		var n: int = c.get("huts", 4)
		for i in n:
			var a := i / float(n) * TAU + 0.4
			var d := rr(10, 13)
			var x := cx + cos(a) * d
			var z := cz + sin(a) * d
			if W.road_dist(x, z) < 6: continue
			S["matHut"].add(x, gh(x, z) - 0.1, z, atan2(cx - x, cz - z), rr(0.85, 1.1), rr(0.9, 1.1), lin_hsl(0.09, 0.2, rr(0.8, 1.0)))
			Collision.add_circle(x, z, 2.5, 2.1)
		S["rakuba"].add(cx + 5, gh(cx + 5, cz - 4), cz - 4, 0.3)
		# المُراح: سياج شوك للإبل، في الاتجاه البعيد من الطرق
		var pa := 0.0
		var pb := -1.0
		for a in 8:
			var ang := a / 8.0 * TAU
			var dd: float = W.road_dist(cx + cos(ang) * 32, cz + sin(ang) * 32)
			if dd > pb: pb = dd; pa = ang
		var mx := cx + cos(pa) * 32
		var mz := cz + sin(pa) * 32
		var mr := 15.0
		var s := 0.0
		var thorn := [Color("8a6f4a"), Color("7a6040"), Color("96805a")]
		while s < TAU:
			if absf(angle_difference(PI, s)) >= 0.3:
				var x := mx + cos(s) * mr
				var z := mz + sin(s) * mr
				S["thorn"].add(x, gh(x, z) - 0.1, z, rand() * 6, rr(0.8, 1.2), rr(0.7, 1.0), pick(thorn))
				Collision.add_circle(x, z, 0.7)
			s += 0.13
		S["trough"].add(mx - 6, gh(mx - 6, mz - 6), mz - 6, 0.5)
		S["trough"].add(mx + 4, gh(mx + 4, mz + 7), mz + 7, -0.4)
		c["pen"] = {"x": mx, "z": mz, "r": mr - 3}
		done += 1.0; await _breathe(0.46 + 0.13 * done / W.camps.size())

# ------------------------------------------------------------------ المشاريع الزراعية
func _furrow_texture() -> ImageTexture:
	var img := Image.create(32, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 32:
			var r := 0.72 + 0.28 * pow(sin(y / 64.0 * TAU), 2)
			var n := 0.85 + WorldData._hash(x, y) * 0.3
			img.set_pixel(x, y, Color(112.0 / 255 * r * n, 82.0 / 255 * r * n, 58.0 / 255 * r * n))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_fields() -> void:
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = _furrow_texture()
	fm.roughness = 1.0
	fm.texture_repeat = true
	fm.render_priority = 1
	var stub_cols := [Color("d8c690"), Color("cbb47a"), Color("e0d2a0"), Color("bfa870")]
	var mobile := Quality.tier <= Quality.MEDIUM
	for f in W.fields:
		var fx: float = f["x"]
		var fz: float = f["z"]
		var fw: float = f["w"]
		var fd: float = f["d"]
		var c := cos(float(f["ry"]))
		var s := sin(float(f["ry"]))
		var to_w := func(lx: float, lz: float) -> Vector2: return Vector2(fx + lx * c + lz * s, fz - lx * s + lz * c)
		var nx := int(ceil(fw / 5.0))
		var nz := int(ceil(fd / 5.0))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for iz in nz + 1:
			for ix in nx + 1:
				var lx := -fw / 2 + fw * ix / nx
				var lz := -fd / 2 + fd * iz / nz
				var p: Vector2 = to_w.call(lx, lz)
				st.set_uv(Vector2((lx / fw + 0.5) * fw / 8.0, (lz / fd + 0.5) * fd / 2.4))
				st.add_vertex(Vector3(p.x, gh(p.x, p.y) + 0.1, p.y))
		for iz in nz:
			for ix in nx:
				var a := iz * (nx + 1) + ix
				var b := a + nx + 1
				st.add_index(a); st.add_index(a + 1); st.add_index(b)
				st.add_index(b); st.add_index(a + 1); st.add_index(b + 1)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = fm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if f["crop"] == "dura":
			var sx := 4.2 if mobile else 3.2
			var lz := -fd / 2 + 1.5
			while lz < fd / 2 - 1:
				var lx := -fw / 2 + 1.5
				while lx < fw / 2 - 1:
					if rand() >= 0.15:
						var p: Vector2 = to_w.call(lx + rr(-0.8, 0.8), lz)
						S["stubble"].add(p.x, gh(p.x, p.y), p.y, rand() * 6, rr(0.8, 1.3), rr(0.7, 1.3), pick(stub_cols))
					lx += sx
				lz += 2.4
		else:
			var lz := -fd / 2 + 6
			while lz < fd / 2 - 4:
				var lx := -fw / 2 + 6
				while lx < fw / 2 - 4:
					if rand() >= 0.2:
						var p: Vector2 = to_w.call(lx + rr(-1, 1), lz + rr(-1, 1))
						var sc := rr(0.85, 1.15)
						S["sesame"].add(p.x, gh(p.x, p.y) - 0.1, p.y, rand() * 6, sc, sc * rr(0.9, 1.1), lin_hsl(0.09, 0.2, rr(0.85, 1.0)))
						Collision.add_circle(p.x, p.y, 0.7 * sc)
					lx += 8
				lz += 9
		var rp: Vector2 = to_w.call(-fw / 2 - 5, -fd / 2 - 5)
		S["rakuba"].add(rp.x, gh(rp.x, rp.y), rp.y, float(f["ry"]))

# ------------------------------------------------------------------ النباتات والصخور (لكل بلاطة)
const ROCK_COLS := [Color("9a8a7c"), Color("8a7a6c"), Color("a39282"), Color("7c6e62"), Color("b09a86")]
const SHRUB_COLS := [Color(1, 1, 1), Color(0.88, 0.94, 0.86), Color(1.05, 0.98, 0.86), Color(0.94, 0.9, 0.8), Color(0.9, 1.0, 0.92)]
const GRASS_COLS := [Color(1, 1, 1), Color(1.06, 0.98, 0.84), Color(0.92, 0.94, 0.82), Color(0.86, 0.96, 0.76), Color(1.08, 0.96, 0.8), Color(0.96, 0.92, 0.8)]

## صخور الجبال (الجبال لسه legacy وكلها قريبة من المدينة) — مرة واحدة
func _build_jebel_rocks() -> void:
	for j in W.jebels:
		var jr: float = j["r"]
		var cnt := int(round(jr * 1.6))
		for k in cnt:
			var a := rand() * TAU
			var d := pow(rand(), 0.7) * jr * 0.92
			var x: float = j["x"] + cos(a) * d
			var z: float = j["z"] + sin(a) * d
			var kk := 1.0 - d / jr
			var s := rr(1.5, 3.5) + kk * rr(2, 7)
			S["rock"].add(x, gh(x, z) - s * 0.35, z, rand() * 6.28, s, s * rr(0.6, 0.95), pick(ROCK_COLS), rr(-0.3, 0.3), rr(-0.3, 0.3))
			Collision.add_circle(x, z, s * 0.85)

func _veg_free(x: float, z: float, road: float, vpad: float) -> bool:
	return W.road_dist(x, z) > road and W.near_settlement(x, z, vpad) == null \
		and not W.in_hafir(x, z, 10.0) and not W.in_town(x, z, vpad) and W.field_at(x, z, 3.0) == null \
		and W.orchard_at(x, z) == null

## الشجر والحشيش في بلاطة واحدة. الكثافة نفس النسخة الأولى (لكل متر مربع)، والبذرة من رقم البلاطة
## فالبلاطة بتطلع نفسها كل مرة. العوائق (Collision) بتتسجّل أول مرة بس.
## out موجود (خيط تاني): أرقام بس، والتسجيل والعُقد على الخيط الأساسي
func _tile_vegetation(k: Vector2i, node: Node3D, sync: bool, t0: int, out: Dictionary = {}) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash(k) ^ 0x5eed
	var o: Vector2 = W.tile_origin(k)
	var T := WorldData.TILE
	var col_on: bool = not collided.has(k) if node else out["col_on"]
	if node: collided[k] = true
	var L := {}
	for key in ["baobab", "acaciaA", "acaciaB", "heglig", "doumA", "doumB", "shrub", "usher", "grass", "scrub", "rock"]:
		var src: Scatter = S[key]
		var ch := 100.0 if key == "grass" or key == "scrub" else (150.0 if key == "shrub" or key == "usher" else T)
		L[key] = src.like(ch, src.max_dist, src.cast)
	var hsl := func(h: float, s: float, l0: float, l1: float) -> Color: return lin_hsl(h, s, g.randf_range(l0, l1))
	var area := T * T / (1380.0 * 1380.0)          # نسبة البلاطة من مساحة النسخة الأولى
	var tufts := PackedVector2Array()              # القش الطويل جوه الجناين: العمال ما بيفرشو فيهو (OrchardCrew)
	# الدوم على ضفاف الخيران الحقيقية
	for run in W.khor_runs.get(k, []):
		var K: PackedVector2Array = W.khors[run[0]]["dense"]
		var hw: float = W.khors[run[0]]["hw"]
		var i: int = run[1]
		while i <= run[2]:
			if g.randf() >= 0.45:
				var p := K[i]
				var q := K[min(K.size() - 1, i + 1)]
				var dv := (q - p).normalized()
				var side := 1.0 if g.randf() < 0.5 else -1.0
				var off := hw + g.randf_range(5, 16)
				var x := p.x - dv.y * off * side
				var z := p.y + dv.x * off * side
				if W.road_dist(x, z) >= 6 and not W.in_town(x, z, 5) and W.near_settlement(x, z, 5) == null:
					var sc := g.randf_range(0.8, 1.25)
					L["doumB" if g.randf() < 0.35 else "doumA"].add(x, gh(x, z) - 0.1, z, g.randf() * 6, sc, sc * g.randf_range(0.9, 1.1), hsl.call(0.15, 0.15, 0.85, 1.0))
					if col_on: Collision.add_circle(x, z, 0.35 * sc)
			i += 4
	# عدد المحاولات = العدد المطلوب ÷ نسبة القبول التقريبية في النسخة الأولى
	var jobs := [
		["baobab", int(round(Q["baobab"] * 0.6 * area * 1.2 + g.randf()))],
		["acacia", int(Q["acacia"] * 1.3 * area * 2.6)],
		["shrub", int(Q["shrub"] * area * 1.1)],
		["grass", int(Q["grass"] * 1.55 * area * 1.9)],
		["rock", int(400 * area * 1.1)],
		["scrub", int(900 * area * 1.6 * float(Q["scrub"])) if W.khor_runs.has(k) or W.road_runs.has(k) else 0],
	]
	var patch := Vector2.ZERO
	for job in jobs:
		for n in job[1]:
			if not sync and (n & 63) == 0 and Time.get_ticks_usec() - t0 > budget_us:
				await get_tree().process_frame
				t0 = Time.get_ticks_usec()
			var x := o.x + g.randf() * T
			var z := o.y + g.randf() * T
			# الحشيش بينبت بقع: كل 5 حزم حول نقطة واحدة، والوسط أكتف (نفس العدد)
			if job[0] == "grass":
				if n % 5 == 0: patch = Vector2(x, z)
				else:
					var pr := 0.6 + 5.5 * g.randf() * g.randf()
					var pa := g.randf() * TAU
					x = clampf(patch.x + cos(pa) * pr, o.x, o.x + T - 0.01); z = clampf(patch.y + sin(pa) * pr, o.y, o.y + T - 0.01)
			match job[0]:
				"baobab":
					if not _veg_free(x, z, 9, 12) or W.jebel_info(x, z).y > 0.2 or W.khor_dist(x, z) < 14: continue
					var s := g.randf_range(0.75, 1.45)
					L["baobab"].add(x, gh(x, z) - 0.2, z, g.randf() * 6.28, s, s * g.randf_range(0.9, 1.1), hsl.call(0.08, 0.1, 0.85, 1))
					if col_on: Collision.add_circle(x, z, 1.9 * s)
				"acacia":
					var kd: float = W.khor_dist(x, z)
					var dens := WorldData.ss(0.38, 0.66, WorldData.f01(W.n_dens, x, z)) * 0.9 + 0.05 + WorldData.ss(45, 15, kd) * 0.5
					if g.randf() > dens or kd < 10: continue
					if not _veg_free(x, z, 5.5, 8) or W.jebel_info(x, z).y > 0.55: continue
					var s := g.randf_range(0.7, 1.35)
					var r := g.randf()
					var key := "heglig" if r < 0.3 else ("acaciaA" if r < 0.65 else "acaciaB")
					L[key].add(x, gh(x, z) - 0.1, z, g.randf() * 6.28, s, s * g.randf_range(0.85, 1.15), hsl.call(0.15, 0.2, 0.8, 1.0), g.randf_range(-0.05, 0.05), g.randf_range(-0.05, 0.05))
					if col_on: Collision.add_circle(x, z, 0.35 * s)
				"shrub":
					if not _veg_free(x, z, 4.5, -10) or W.khor_dist(x, z) < 8: continue
					var s := g.randf_range(0.6, 1.4)
					L["usher" if hash(Vector2i(int(x), int(z))) % 5 == 0 else "shrub"].add(x, gh(x, z) - 0.05, z, g.randf() * 6.28, s, s * g.randf_range(0.7, 1.2), SHRUB_COLS[g.randi() % SHRUB_COLS.size()])
				"grass":
					if g.randf() > WorldData.ss(0.3, 0.6, WorldData.f01(W.n_grass, x - 30.0, z + 80.0)) + 0.1: continue
					if W.road_dist(x, z) < 3.8 or W.near_settlement(x, z, -12) != null or W.in_town(x, z, 0) \
						or W.field_at(x, z, 1) != null or W.in_hafir(x, z, 3) or W.khor_dist(x, z) < 7 or W.jebel_info(x, z).y > 0.45: continue
					var s := g.randf_range(0.7, 1.5)
					L["grass"].add(x, gh(x, z), z, g.randf() * 6.28, s, s * g.randf_range(0.8, 1.3), GRASS_COLS[g.randi() % GRASS_COLS.size()])
					if W.orchard_at(x, z) != null: tufts.append(Vector2(x, z))
				"scrub":
					# سقط وحشيش طويل على ضفاف الخيران وحواف الطرق بس
					var kd2: float = W.khor_dist(x, z)
					var rd2: float = W.road_dist(x, z)
					var near_k := kd2 > 6.0 and kd2 < 34.0
					var near_r := rd2 > 3.2 and rd2 < 9.0
					if not (near_k or near_r): continue
					if W.in_town(x, z, 0) or W.near_settlement(x, z, -8) != null or W.field_at(x, z, 1) != null: continue
					if g.randf() > (0.85 if near_k else 0.45): continue
					var s := g.randf_range(0.7, 1.4)
					L["scrub"].add(x, gh(x, z) - 0.05, z, g.randf() * 6.28, s, s * g.randf_range(0.8, 1.25), GRASS_COLS[g.randi() % GRASS_COLS.size()])
					if W.orchard_at(x, z) != null: tufts.append(Vector2(x, z))
				"rock":
					if not _veg_free(x, z, 5, 5): continue
					var s := g.randf_range(0.25, 0.9)
					L["rock"].add(x, gh(x, z) - s * 0.3, z, g.randf() * 6.28, s, s * 0.6, ROCK_COLS[g.randi() % ROCK_COLS.size()], g.randf_range(-0.3, 0.3), 0)
	if node == null:
		out["tufts"] = tufts; out["veg"] = L
		for key in L: L[key].bake()
		return
	if orchard != null and not tufts.is_empty(): orchard.tufts[k] = tufts
	for key in L: L[key].build(node)

# ------------------------------------------------------------------ موية الحفير
func _build_water() -> void:
	for h in W.hafirs: _hafir_water(h)

## مستوى الموية (WorldClock.water): القرص بينزل وبيصغر مع حوض الحفير. في آخر الصيف الصغار بينشفوا،
## وأكبر واحد (حفير فريق أهلك) بيفضل فيهو شوية. 0.85 = المستوى القديم (2.7 متر تحت الحافة)
var ponds: Array[MeshInstance3D] = []
var _pond_w := -1.0
func set_water(w: float) -> void:
	if absf(w - _pond_w) < 0.003: return
	_pond_w = w
	for i in ponds.size():
		var h: Dictionary = W.hafirs[i]
		var r: float = h["r"]
		var down := pond_depth(w, i == W.hafirs.find(_big_hafir()))
		# نص القطر من معادلة الحوض: ss(r + 14, r * 0.35, d) = down / 4.5
		var u := 0.5 - sin(asin(1.0 - 2.0 * clampf(down / 4.5, 0.0, 1.0)) / 3.0)
		var k := (lerpf(r + 14.0, r * 0.35, u) + 0.95) / (r * 0.95)
		ponds[i].visible = down < 4.45
		ponds[i].scale = Vector3(k, 1.0, k)
		ponds[i].position.y = float(h["h0"]) - down
		# الموية القليلة عكرة
		(ponds[i].material_override as ShaderMaterial).set_shader_parameter("murk", WorldData.ss(0.7, 0.2, w))
	terrain_mat.set_shader_parameter("pond", pond_depth(w, true) / 4.5)

## الموية كم متر تحت حافة الحفير (القاع 4.5)
static func pond_depth(w: float, big: bool) -> float:
	return minf(2.7 + (0.85 - w) * (1.95 if w > 0.85 else (2.15 if big else 2.6)), 4.5)

## نص قطر الموية في الحفير هسه. 0 = ناشف
static func shore(h: Dictionary) -> float:
	var down := pond_depth(WorldClock.water, h == _big_hafir())
	if down >= 4.45: return 0.0
	var r: float = h["r"]
	return lerpf(r + 14.0, r * 0.35, 0.5 - sin(asin(1.0 - 2.0 * clampf(down / 4.5, 0.0, 1.0)) / 3.0))

static func _big_hafir() -> Dictionary:
	var best: Dictionary = WorldData.hafirs[0]
	for h: Dictionary in WorldData.hafirs: if float(h["r"]) > float(best["r"]): best = h
	return best

func _hafir_water(h: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = float(h["r"]) * 0.95; cm.bottom_radius = cm.top_radius; cm.height = 0.05; cm.radial_segments = 40
	mi.mesh = cm
	mi.material_override = Looks.water(cm.top_radius)
	mi.position = Vector3(h["x"], float(h["h0"]) - 2.7, h["z"])
	add_child(mi)
	ponds.append(mi)
