class_name OrchardCrew
extends Node3D
## عمال الجناين في موسم المانجو: طاقم حوالين شجرة ناضجة. لقّاط على سلم، وزول بيلقّط من الأرض، ومرتين بيشيلو القفاف على راسهن للكوم،
## واتنين قاعدين يفرزو. الضهر بيقعدو يرتاحو، وفي المطر والليل ما في زول. برّه الموسم غفير واحد قاعد هنا وهناك.
## بيتعملو جنب اللاعب بس (MAX طواقم)، والمكان والشجرة من اليوم والقطعة: ما في شي محفوظ. الشكل من ناس المدينة (walk_*.res وmanSit وwomanSit).
## الطاقم ما بيظهر ولا بيختفي ولا بيغيّر شغلو قدام عين اللاعب (_hidden).

const MAX := [2, 3, 4, 5]                # طواقم حسب مستوى الجودة
const SEE := [62.0, 78.0, 95.0, 110.0]
const CELL := 60.0
const PART := 0.62                       # نسبة المربعات الفيها طاقم في الموسم الكبير
const PART_LIGHT := 0.18                 # الخريف (شهر 9): إنتاج خفيف شديد، 20% من الصيف
const KEEPER := 0.16                     # غفير برّه الموسم
const CANOPY := {"omango": 6.3, "omango2": 4.7}      # نص عرض الشجرة (× مقاسها)
const WALK := 1.0                        # م/ث، شايلة قفة
const STRIDE := 1.45
const WOMEN := 12
const RING := 3                          # نسخ الشايلات: بنكتب في واحدة والكرت بيرسم من التانية (نسخة واحدة = فريم سريع وفريم بطيء)
const QOFFA := "5e4524"

enum {OFF, WORK, REST, WATCH}

class Hand:
	var key := "man"                     # man / woman / youth / manSit / womanSit
	var p := Vector2.ZERO
	var y := 0.0
	var h := 0.0
	var lift := 0.0
	var size := 1.0
	var colour := Color.WHITE
	var seed := 0.0
	var pick := false                    # يدينو في الشجرة
	var phase := 0.0
	var amt := 0.0
	var load := 0
	var way: Array = []                  # الشايلة: [من الشجرة، للكوم]
	var s := 0.0
	var to_heap := false
	var wait := 0.0

class Crew:
	var k := Vector2i.ZERO
	var day := 0
	var state := OFF
	var tree := Vector2.ZERO
	var c := Vector2.ZERO                # الكوم
	var stack := Vector2.ZERO            # الكراتين المرصوصة
	var hands: Array[Hand] = []
	var props: Array = []                # [نوع، Transform3D]
	var dock: Array = []                 # أقرب مكان في الدرب تقيف فيهو عربية (MangoHaul): [الجنينة، النقطة]، -1 = ما في
	var truck: Variant = null            # العربية البتتشحن من الطاقم ده

var main: Node
var crews: Array[Crew] = []
var guests: Array[Crew] = []             # عتّالة المخزن (store_haul.gd): شيّالين بس، وما بيخصّو _plan
var _mm := {}
var _t := 0.0
var _last := Vector2.INF
var _dirty := true
var _buf := PackedFloat32Array()
var _turn := 0

func setup(m: Node) -> void:
	main = m
	_buf.resize(WOMEN * 20)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/walkers.gdshader")
	mat.set_shader_parameter("atlas", load(People.DIR + "T_Town_People.png"))
	for k: String in ["man", "youth"]: _add(k, WalkMesh.mesh(k), mat, true)
	for i in RING: _add("woman%d" % i, WalkMesh.mesh("woman"), mat, true)
	var porter := _porter()
	for i in RING: _add("porter%d" % i, porter, mat, true)
	for k: String in ["manSit", "womanSit"]: _add(k, People.mesh(k), People.mat(), false)
	for k: String in ["ladder", "qoffa", "heap", "carton", "stack"]: _add(k, call("_" + k), MeshKit.material(), false)
	apply_quality()

func _add(k: String, mesh: Mesh, mat: Material, custom: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = WOMEN if k[-1].is_valid_int() else 40
	mm.visible_instance_count = 1
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm; mi.material_override = mat; mi.visible = false
	add_child(mi); _mm[k] = mi

func apply_quality() -> void:
	for k: String in _mm: _mm[k].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Quality.shadows() and not (k in ["qoffa", "carton"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## جنينة اتشرت أو عمالها اتأجّرو: نحسب المكان تاني (الطواقم الموجودة بتتبدّل لما ما تكون شايفها)
func replan() -> void: _sites.clear(); _sites_for = Vector2i(-1, -1); _t = 0.0

func clear() -> void: crews.clear(); told.clear(); _sites.clear(); _last = Vector2.INF; _dirty = true

## ورا شاشة التحميل: واحد من كل نوع قدام الكاميرا (main._warm_up)
func warm(on: bool) -> void:
	var c: Transform3D = main.cam.global_transform
	var i := 0
	for mi: MultiMeshInstance3D in _mm.values():
		mi.visible = on
		mi.multimesh.visible_instance_count = 1
		mi.multimesh.custom_aabb = AABB(c.origin - Vector3.ONE * 60.0, Vector3.ONE * 120.0)
		mi.multimesh.set_instance_transform(0, Transform3D(Basis(), c.origin - c.basis.z * 9.0 + c.basis.x * (i - 3.5)))
		mi.multimesh.set_instance_color(0, Color.WHITE)
		i += 1
	_dirty = true

# ------------------------------------------------------------------ المجسمات
## سلم خشب 3 متر مسنود: رجلينو في z = 0، وراسو مايل على الشجرة (-z)
static func _ladder() -> ArrayMesh:
	var k := MeshKit.new(71)
	for x: float in [-0.24, 0.24]: k.cyl(0.03, 0.036, 3.2, 5, Color("7a5a38"), MeshKit.T(Vector3(x, 1.55, -0.31), Vector3(-0.2, 0, 0)), 0.06)
	for i in 8:
		var h := 0.25 + i * 0.37
		k.cyl(0.02, 0.02, 0.5, 4, Color("8d6b43"), MeshKit.T(Vector3(0, h, -h * 0.203), Vector3(0, 0, PI / 2)), 0.06)
	return k.commit()

## العتّال: زول بكرتونة مليانة على راسو (المفصل 10 في walkers.gdshader: بتختفي لما يكون فاضي)
static func _porter() -> ArrayMesh:
	var src := WalkMesh.mesh("man").surface_get_arrays(0)
	var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = src[Mesh.ARRAY_COLOR]; var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]; var u2: PackedVector2Array = src[Mesh.ARRAY_TEX_UV2]
	var ix: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var head := 0.0
	for p in v: head = maxf(head, p.y)
	var k := MeshKit.new(76)
	k.box(Vector3(0.50, 0.21, 0.34), Color("bf9f74"), MeshKit.T(Vector3(0, head + 0.10, 0.02)), 0.05)
	k.box(Vector3(0.505, 0.05, 0.345), Color("74955c"), MeshKit.T(Vector3(0, head + 0.23, 0.02)), 0.08)
	for i in 5: k.sphere(0.13, 5, 2, Color(["63834d", "74955c", "82a368"][i % 3]), MeshKit.T(Vector3(-0.16 + i * 0.08, head + 0.255, 0.02 + 0.06 * sin(i * 2.1))), 0.08)
	var add := k.commit().surface_get_arrays(0)
	var base := v.size()
	var av: PackedVector3Array = add[Mesh.ARRAY_VERTEX]
	for i in av.size():
		var q: Color = add[Mesh.ARRAY_COLOR][i]
		v.append(av[i]); n.append(add[Mesh.ARRAY_NORMAL][i]); c.append(Color(q.r, q.g, q.b, 1.0)); uv.append(Vector2(0.7207, 0.0234)); u2.append(Vector2(10.5, 0.0))
	if add[Mesh.ARRAY_INDEX] == null: for i in av.size(): ix.append(base + i)
	else: for i: int in add[Mesh.ARRAY_INDEX]: ix.append(base + i)
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = u2; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func _mango(k: MeshKit, at: Vector3, i: int) -> void:
	k.sphere(0.064, 5, 3, Color(["c9781a", "b9661a", "b08a24", "bd5418", "8c8a2c"][i % 5]), MeshKit.T(at, Vector3(i * 1.7, i * 2.3, i * 0.9), Vector3(1.0, 1.28, 0.92)), 0.05)

## قفة سعف مليانة مانجو
static func _qoffa() -> ArrayMesh:
	var k := MeshKit.new(72)
	k.lathe([Vector2(0.0, 0.01), Vector2(0.17, 0.02), Vector2(0.235, 0.12), Vector2(0.27, 0.27), Vector2(0.25, 0.28), Vector2(0.0, 0.22)], 11, Color("7d5f33"), Transform3D.IDENTITY, 0.1)
	k.torus(0.262, 0.016, Color(QOFFA), MeshKit.T(Vector3(0, 0.275, 0)), 11, 4)
	for s: float in [-1.0, 1.0]: k.torus(0.075, 0.012, Color(QOFFA), MeshKit.T(Vector3(s * 0.262, 0.31, 0), Vector3(PI / 2, 0, 0)), 8, 3)
	for i in 9: _mango(k, Vector3(sin(i * 2.4) * 0.17 * sqrt(i / 8.0), 0.285 + 0.05 * (1.0 - i / 8.0), cos(i * 2.4) * 0.17 * sqrt(i / 8.0)), i)
	return k.commit()

## كرتونة مفتوحة مليانة مانجو (المانجو بتتباع في الكراتين: كلام صاحب اللعبة، 2026-12-29)
static func _carton() -> ArrayMesh:
	var k := MeshKit.new(74)
	var card := Color("8a6238")
	k.box(Vector3(0.50, 0.02, 0.34), card, MeshKit.T(Vector3(0, 0.01, 0)))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.50, 0.26, 0.012), card, MeshKit.T(Vector3(0, 0.14, s * 0.17)), 0.04)
		k.box(Vector3(0.012, 0.26, 0.34), card, MeshKit.T(Vector3(s * 0.25, 0.14, 0)), 0.04)
		k.box(Vector3(0.50, 0.01, 0.16), Color("9c7346"), MeshKit.T(Vector3(0, 0.235, s * 0.236), Vector3(s * 0.55, 0, 0)), 0.04)      # الغطا مفتوح لبرّه
	k.box(Vector3(0.48, 0.02, 0.32), Color("8f5c1c"), MeshKit.T(Vector3(0, 0.19, 0)))
	for i in 12: _mango(k, Vector3(-0.18 + (i % 4) * 0.12, 0.235, -0.105 + (i / 4) * 0.105), i)
	return k.commit()

## كراتين مليانة مرصوصة، جاهزة للشحن: ما بتتقفل، ورق المانجو الأخضر (الصفق) فوقها (كلام صاحب اللعبة)
static func _stack() -> ArrayMesh:
	var k := MeshKit.new(75)
	for q: Array in [[-0.27, 0, 0.0, 0.03], [0.27, 0, 0.02, -0.04], [-0.25, 1, 0.01, -0.03], [0.28, 1, -0.01, 0.05], [0.02, 2, 0.0, 0.12]]:
		var t := MeshKit.T(Vector3(q[0], 0.14 + q[1] * 0.28, q[2]), Vector3(0, q[3], 0))
		k.box(Vector3(0.50, 0.26, 0.34), Color("8a6238"), t, 0.05)
		for s: float in [-1.0, 1.0]: k.box(Vector3(0.012, 0.012, 0.35), Color("5f4122"), t * MeshKit.T(Vector3(s * 0.12, 0.0, 0)))      # خط الطبقة
		var top: bool = q[1] == 2 or q[1] == 1
		for i in (30 if q[1] == 2 else (26 if top else 8)):
			var a: float = i * 2.39996 + q[0] * 9.0
			var r: float = sqrt((i + 0.5) / 30.0) if top else 1.0
			var at := Vector3(cos(a) * 0.23 * r, 0.14 + (0.035 * (1.0 - r) if top else 0.0), sin(a) * 0.155 * r)
			k.sphere(0.1, 4, 2, Color(["24481b", "2f5a22", "3b6b28", "1e3f18"][i % 4]), t * MeshKit.T(at, Vector3(0.25 * sin(i * 1.9), a * 1.7, 0.3 * cos(i * 2.7)), Vector3(1.2, 0.08, 0.40)), 0.08)
	return k.commit()

## كوم مانجو على برش سعف
static func _heap() -> ArrayMesh:
	var k := MeshKit.new(73)
	k.box(Vector3(2.5, 0.02, 1.9), Color("86693c"), MeshKit.T(Vector3(0, 0.02, 0)), 0.05)
	for z: float in [-0.9, 0.9]: k.box(Vector3(2.5, 0.024, 0.08), Color("6e2f20"), MeshKit.T(Vector3(0, 0.022, z)))
	k.sphere(0.62, 10, 3, Color("8f5c1c"), MeshKit.T(Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.0, 0.52, 0.85)), 0.1, true)
	for i in 46:
		var a := i * 2.39996
		var r := 0.72 * sqrt((i + 0.5) / 46.0)
		_mango(k, Vector3(cos(a) * r, 0.05 + 0.32 * sqrt(maxf(0.0, 1.0 - pow(r / 0.74, 2.0))), sin(a) * r * 0.85), i)
	return k.commit()

# ------------------------------------------------------------------ وين ومتين
## شغل الساعة دي: من 6 ونص، وراحة الضهر، ولحدي قبل المغرب
static func shift(h: float, rain: float) -> int:
	if rain > 0.3 or h < 6.4 or h > 18.0: return OFF
	return REST if h > 11.6 and h < 14.9 else WORK

static func in_season(month: float) -> float:
	var c := OrchardFruit.cycle(month)
	if c.x > 0.62 and c.x < 1.0: return PART
	return PART_LIGHT if c.y > 0.62 and c.y < 1.0 else 0.0

## المربع k في اليوم ده: الشجرة البيشتغلو فيها [مكان، مقاس، نوع]، أو [] لو ما في شغل
func site(k: Vector2i, day: int, month: float) -> Array:
	var part := in_season(month)
	if part <= 0.0: return []
	var list := trees_in(k)
	if not Groves.mine().is_empty():                          # جنينة اللاعب: عمالو هو بس، لحدي ما يخلّصو
		var hired := {}
		for id: String in Groves.mine(): hired[id] = Groves.count(id, Groves.season())["busy"] or not Groves.mine()[id]["deal"].is_empty()      # أو عتّالة مستنيين عربية التاجر
		var plot := func(t: Array) -> Variant: return hired.get(str(OrchardOwners.at(t[0].x, t[0].y).get("id", "")))
		if list.any(func(t: Array) -> bool: return plot.call(t) == true): part = 1.0; list = list.filter(func(t: Array) -> bool: return plot.call(t) == true)
		else: list = list.filter(func(t: Array) -> bool: return plot.call(t) == null)
	if WorldData._hash(k.x * 13 + day * 7, k.y * 17 - day * 11) > part: return []
	var ts := []
	for t: Array in list: ts.append([WorldData._hash(int(t[0].x * 10.0) + day * 31, int(t[0].y * 10.0)), t])
	ts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var best := []
	for q: Array in ts:
		var by := _by_track(q[1][0])                          # جنب الدرب أحسن: العربية بتصل، والشيل أسهل
		if not by and not best.is_empty(): continue
		var st := OrchardFruit.state(q[1][0], month)
		if st["much"] < 0.2 or not (st["stage"] in ["ripe", "falling"]): continue
		best = q[1]
		if by: break
	return best

## نتيجة site محفوظة لليوم. من غيرها كل المربعات القريبة كانت بتتحسب كل نص ثانية (لحدي 24 ms في فريم واحد)
var _sites := {}
var _sites_for := Vector2i.ZERO
func _site(k: Vector2i) -> Array:
	var now := Vector2i(WorldClock.day, int(WorldClock.month * 8.0))
	if now != _sites_for: _sites_for = now; _sites.clear()
	if not _sites.has(k): _sites[k] = site(k, WorldClock.day, WorldClock.month)
	return _sites[k]

func _by_track(p: Vector2) -> bool:
	var e: Variant = WorldData.orchard_at(p.x, p.y)
	return e != null and WorldData.orchard_track(e, p.x, p.y) < 13.0

func trees_in(k: Vector2i) -> Array:
	var out := []
	var box := Rect2(Vector2(k) * CELL, Vector2.ONE * CELL)
	var a := WorldData.tile_key(box.position.x, box.position.y)
	var b := WorldData.tile_key(box.end.x, box.end.y)
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			for t: Array in main.world.orchard.mangoes.get(Vector2i(i, j), []): if box.has_point(t[0]): out.append(t)
	return out

func _build(k: Vector2i, day: int, state: int, tree: Array) -> Crew:
	var w := Crew.new()
	w.k = k; w.day = day; w.state = state; w.tree = tree[0]
	var r := RandomNumberGenerator.new()
	r.seed = hash([k, day])
	var rad: float = CANOPY[tree[2]] * float(tree[1])
	# الشجر والقش القريب مرة واحدة (البحث لكل ناحية براها كان 4 ms)
	var near := PackedVector2Array()
	var tufts := PackedVector2Array()
	var ka := WorldData.tile_key(w.tree.x - 24.0, w.tree.y - 24.0)
	var kb := WorldData.tile_key(w.tree.x + 24.0, w.tree.y + 24.0)
	for i in range(ka.x, kb.x + 1):
		for j in range(ka.y, kb.y + 1):
			for t: Array in main.world.orchard.mangoes.get(Vector2i(i, j), []): if t[0].distance_squared_to(w.tree) < 576.0 and t[0] != w.tree: near.append(t[0])
			for t: Vector2 in main.world.orchard.tufts.get(Vector2i(i, j), PackedVector2Array()): if t.distance_squared_to(w.tree) < 196.0: tufts.append(t)
	# الناحية المفتوحة: أبعد نقطة من الشجر التاني والعوائق
	var a0 := 0.0; var open := -1.0; var off := r.randf() * TAU
	for i in 16:
		var a := off + TAU * i / 16.0
		var q := w.tree + _dir(a) * (rad + 1.4)
		var gap := 6.0
		for t in near: gap = minf(gap, q.distance_to(t) - 2.0)
		if _blocked(q, 1.6) or _blocked(w.tree + _dir(a + 0.75) * (rad + 0.3), 0.7) or _blocked(w.tree + _dir(a - 0.7) * (rad * 0.92), 0.6): gap = -1.0
		if gap > 1.1:
			for t in tufts: if t.distance_squared_to(q) < 5.8: gap = 1.05; break      # في القش لو ما في ناحية تانية بس
		if gap > open: open = gap; a0 = a
	if open < 1.0: return null
	w.c = w.tree + _dir(a0) * (rad + 1.4)
	if state == WATCH:
		_sit(w, r, w.tree + _dir(a0) * 1.5, w.c, true)
		return w
	w.props.append(["heap", _flat(w.c, a0 + PI / 2)])
	for i in 2: w.props.append(["carton", _at(w.c + _dir(a0 + 0.35 + i * 0.5) * (1.7 + 0.15 * r.randf()), a0 + r.randf_range(-0.5, 0.5))])
	w.stack = w.c + _dir(a0 - 0.55) * 1.95
	w.props.append(["stack", _at(w.stack, a0 + r.randf_range(-0.2, 0.2))])
	var side := _dir(a0 + PI / 2)
	var foot := w.tree + _dir(a0 + 0.75) * (rad + 0.55)
	w.props.append(["ladder", _at(foot, atan2(foot.x - w.tree.x, foot.y - w.tree.y))])
	w.props.append(["qoffa", _at(foot + side * 0.9, 1.0)])
	if state == REST:                                      # في الضل، ووشهم على بعض
		var shade := w.tree + _dir(a0) * rad * 0.56
		for i in 4: _sit(w, r, shade + _dir(a0 + 0.5 + i * TAU / 4.0) * 1.05, shade, i != 1)
		return w
	_sit(w, r, w.c + side * 1.55, w.c, false)
	_sit(w, r, w.c - side * 1.6, w.c, true)
	# على السلم: رجلينو في الدرجة، ووشو على الشجرة
	var up := _hand(w, r, "youth", foot - (foot - w.tree).normalized() * 0.08, w.tree)
	up.lift = 1.36; up.pick = true
	var low := _hand(w, r, "man", w.tree + _dir(a0 - 0.7) * (rad * 0.92), w.tree)
	low.pick = true
	w.props.append(["qoffa", _at(low.p + _dir(a0 - 0.7) * 0.55 - side * 0.5, 2.0)])
	for i in 2:
		var from: Vector2 = (foot + _dir(a0 + 0.75) * 0.9) if i == 0 else (low.p + _dir(a0 - 0.7) * 1.15)
		var g := _hand(w, r, "woman", from, w.c)
		g.way = [from, w.c + (from - w.c).normalized() * 1.95]
		g.s = r.randf(); g.to_heap = r.randf() < 0.5; g.load = 3 if g.to_heap else 0
	for i in 2:                                            # العتّالة: واقفين عند الكراتين لحدي ما تجي عربية
		var home := w.stack + _dir(a0 - 0.55 + (0.9 if i == 0 else -0.9)) * 0.95
		var g := _hand(w, r, "porter", home, w.stack)
		g.way = [home, home]; g.wait = i * 1.4
	return w

static func _dir(a: float) -> Vector2: return Vector2(sin(a), cos(a))
static func _blocked(p: Vector2, r: float) -> bool:
	var q := Collision.collide(Vector3(p.x, 0, p.y), r)
	return absf(q.x - p.x) + absf(q.z - p.y) > 0.03
static func _at(p: Vector2, ry: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, ry), Vector3(p.x, WorldData.get_height(p.x, p.y), p.y))

## زي _at، لكن مايل مع الأرض (البرش عريض)
static func _flat(p: Vector2, ry: float) -> Transform3D:
	var t := _at(p, ry)
	var up := Vector3(WorldData.get_height(p.x - 1.0, p.y) - WorldData.get_height(p.x + 1.0, p.y), 2.0, WorldData.get_height(p.x, p.y - 1.0) - WorldData.get_height(p.x, p.y + 1.0)).normalized()
	return Transform3D(Basis(Quaternion(Vector3.UP, up)) * t.basis, t.origin)

func _hand(w: Crew, r: RandomNumberGenerator, key: String, p: Vector2, look: Vector2) -> Hand:
	var n := Hand.new()
	n.key = key; n.p = p; n.y = WorldData.get_height(p.x, p.y)
	n.h = atan2(look.x - p.x, look.y - p.y)
	n.size = r.randf_range(0.95, 1.04); n.seed = r.randf()
	var cols: Array = People.TOBES if key.begins_with("woman") else (TrafficBike.SHIRTS if key == "youth" else People.ROBES)
	n.colour = Color(cols[r.randi() % cols.size()])
	w.hands.append(n)
	return n

func _sit(w: Crew, r: RandomNumberGenerator, p: Vector2, look: Vector2, man: bool) -> void:
	var n := _hand(w, r, "manSit" if man else "womanSit", p, look)
	n.lift = 0.03
	n.colour = People.paint(n.colour, People.FIRE)          # FIRE = موجود دايماً (المواعيد هنا، ما في الشادر)

# ------------------------------------------------------------------ كل فريم
func _process(dt: float) -> void: tick(dt)

func tick(dt: float) -> void:
	if main == null or not main.warmed or main.world.orchard == null: return
	_t -= dt
	if _t <= 0.0: _t = 0.5; _plan()      # _plan ممكن يقصّر _t
	if crews.is_empty() and guests.is_empty() and not _dirty: return
	var pl := Vector2(main.player.pos.x, main.player.pos.z)
	for w: Crew in crews + guests:
		for n in w.hands:
			if n.key == "porter": _step_porter(w, n, dt, pl)
			else: _step(n, dt, pl)
	_draw_all()

func _plan() -> void:
	var c := Vector2(main.player.pos.x, main.player.pos.z)
	var jump := _last == Vector2.INF or c.distance_to(_last) > 40.0      # بداية أو نقل مفاجئ: ما في داعي نستنى
	_last = c
	_hello(c)
	var see: float = SEE[Quality.tier]
	var now := shift(WorldClock.hour, WorldClock.rain)
	for i in range(crews.size() - 1, -1, -1):
		var w := crews[i]
		var far := w.c.distance_to(c)
		if far > see + 14.0: crews.remove_at(i); _dirty = true; continue
		var want := now if w.state != WATCH else (OFF if now == OFF else WATCH)
		if (want != w.state or w.day != WorldClock.day) and (jump or _hidden(w.c, far)): crews.remove_at(i); _dirty = true
	var most: int = MAX[Quality.tier]
	if in_season(WorldClock.month) < PART: most = ceili(most * 0.5)      # الخريف خفيف، وبرّه الموسم غفير أو اتنين
	if now == OFF or WorldData.planted.is_empty() or crews.size() >= most: return
	var here := []
	for i in range(floori((c.x - see) / CELL), floori((c.x + see) / CELL) + 1):
		for j in range(floori((c.y - see) / CELL), floori((c.y + see) / CELL) + 1):
			var k := Vector2i(i, j)
			var mid := (Vector2(k) + Vector2.ONE * 0.5) * CELL
			if WorldData.orchard_at(mid.x, mid.y) == null or crews.any(func(w: Crew) -> bool: return w.k == k): continue
			here.append([mid.distance_to(c) - (30.0 if WorldData.orchard_track(WorldData.orchard_at(mid.x, mid.y), mid.x, mid.y) < 40.0 else 0.0), k])
	here.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var fresh := false
	for e: Array in here:
		if trees_in(e[1]).is_empty(): continue                  # البلاطة لسه ما اتبنت
		var state := now
		if not jump and not _sites.has(e[1]):                  # مربع جديد: واحد في المرة، والباقي بعد شوية
			if fresh: _t = 0.05; return
			fresh = true
		var tree := _site(e[1])
		if tree.is_empty():
			if WorldData._hash(e[1].x * 29, e[1].y * 41) > KEEPER: continue
			var ts := trees_in(e[1])
			if ts.is_empty(): continue
			state = WATCH; tree = ts[int(WorldData._hash(e[1].x, e[1].y * 3) * 0.999 * ts.size())]
		var far: float = (tree[0] as Vector2).distance_to(c)
		if far > see or not (jump or _hidden(tree[0], far)): continue
		var w := _build(e[1], WorldClock.day, state, tree)
		if w == null: continue
		crews.append(w); _dirty = true
		if crews.size() >= most or not jump: return      # طاقم واحد في المرة

## أول مرة تقرّب من عمال قطعة على رجليك: بيقولو ليك حقت منو
var told := {}
func _hello(c: Vector2) -> void:
	if main.player.on_moto or main.player.ride: return
	for w in crews:
		if w.state == WATCH or w.c.distance_squared_to(c) > 64.0: continue
		var own := OrchardOwners.at(w.tree.x, w.tree.y)
		if own.is_empty() or told.has(own["id"]): continue
		told[own["id"]] = true
		if Groves.owned(own["id"]): main.hud._say("العمال: حبابك يا صاحب الجنينة! الشغل ماشي تمام", "", "mango"); return
		main.hud._say("العمال: حبابك! دي %s، ساكن في %s" % [own["name"], str(own["where"]).get_slice(" — ", 0)], "", "mango")
		return

## اللاعب ما شايف المكان ده: بعيد بين الشجر، أو ورا الكاميرا
func _hidden(p: Vector2, far: float) -> bool:
	if far > SEE[Quality.tier] * 0.74: return true
	var cam: Transform3D = main.cam.global_transform
	return far > 14.0 and (p - Vector2(cam.origin.x, cam.origin.z)).normalized().dot(-Vector2(cam.basis.z.x, cam.basis.z.z).normalized()) < 0.1

func _step(n: Hand, dt: float, pl: Vector2) -> void:
	var d := n.p.distance_to(pl)
	if n.way.is_empty(): return
	var hello: bool = d < 4.5 and not main.player.on_moto      # بتقيف وتتلفت عليك. ما بترفع يدها: التوب بيتمدد مع اليد
	var len := (n.way[0] as Vector2).distance_to(n.way[1])
	n.wait -= dt
	var go := n.wait <= 0.0 and d > 1.5
	n.amt = move_toward(n.amt, 1.0 if go else 0.0, dt * 3.5)
	var a: Vector2 = n.way[0] if n.to_heap else n.way[1]
	var b: Vector2 = n.way[1] if n.to_heap else n.way[0]
	if go:
		var v := WALK * (1.0 if n.to_heap else 1.15) * dt
		n.s += v / maxf(len, 0.5); n.phase = fposmod(n.phase + v / STRIDE * TAU, TAU)
		if n.s >= 1.0:                                      # وصلت: بتفضّي أو بتملا، وبترجع
			n.s = 0.0; n.p = b; n.wait = 2.5 + n.seed * 2.0; n.to_heap = not n.to_heap; n.load = 3 if n.to_heap else 0
			return
		n.p = a.lerp(b, n.s); n.y = WorldData.get_height(n.p.x, n.p.y)
	var face := atan2(pl.x - n.p.x, pl.y - n.p.y) if hello and not go else (atan2(b.x - a.x, b.y - a.y) if go or n.wait < 0.6 else n.h)
	n.h = lerp_angle(n.h, face, minf(1.0, dt * 5.0))

## العتّال: في عربية واقفة تتشحن؟ بيشيل كرتونة ليها ويرجع بالتانية. ما في؟ بيرجع مكانو ويقيف
func _step_porter(w: Crew, n: Hand, dt: float, pl: Vector2) -> void:
	var t: TrafficCar = w.truck if is_instance_valid(w.truck) else null
	var on := t != null and t.busy
	n.wait -= dt
	var home: Vector2 = n.way[0]
	if not n.to_heap and n.p.distance_squared_to(home) < 0.04 and on and n.wait <= 0.0:      # to_heap = ماشي على العربية
		var f := t.forward()
		var rel := home - t.flat()
		var side := signf(rel.dot(t.right()))
		var along := clampf(rel.dot(f), -t.half_len, 0.3) - (0.0 if n.seed < 0.5 else 0.7)
		n.way[1] = t.flat() + f * along + t.right() * side * (t.wide + 0.62)
		n.to_heap = true; n.load = 4
	var goal: Vector2 = n.way[1] if n.to_heap else home
	var left := n.p.distance_to(goal)
	var go := left > 0.05 and n.wait <= 0.0 and n.p.distance_to(pl) > 1.3
	n.amt = move_toward(n.amt, 1.0 if go else 0.0, dt * 3.5)
	if go:
		var v := minf(WALK * (1.05 if n.to_heap else 1.3) * dt, left)
		n.p = n.p.move_toward(goal, v); n.phase = fposmod(n.phase + v / STRIDE * TAU, TAU); n.y = WorldData.get_height(n.p.x, n.p.y)
		if left - v < 0.05:
			n.wait = 1.6 + n.seed; n.load = 0; n.to_heap = false
	var look := goal if go else (pl if n.p.distance_to(pl) < 4.5 and n.wait <= 0.0 else (w.stack if n.p.distance_squared_to(home) < 0.04 else goal))
	if n.wait > 0.6 and t != null and n.p.distance_squared_to(home) > 0.04: look = t.flat()
	n.h = lerp_angle(n.h, atan2(look.x - n.p.x, look.y - n.p.y), minf(1.0, dt * 5.0))

## اللاعب ما بيدخل في زول ولا في الكوم (Walkers.push بينادي)
func push(p: Vector3, r: float) -> Vector3:
	for w in guests: for n in w.hands: p = _out(p, n.p, r + 0.24)
	for w in crews:
		if absf(p.x - w.c.x) > 22.0 or absf(p.z - w.c.y) > 22.0: continue
		if w.state != WATCH: p = _out(_out(p, w.c, r + 0.75), w.stack, r + 0.45)
		for n in w.hands: p = _out(p, n.p, r + (0.34 if n.key.ends_with("Sit") else 0.24))
	return p
static func _out(p: Vector3, c: Vector2, m: float) -> Vector3:
	var d := Vector2(p.x, p.z) - c
	if d.length_squared() >= m * m: return p
	var q := c + (d.normalized() if d.length_squared() > 0.0001 else Vector2.RIGHT) * m
	return Vector3(q.x, p.y, q.y)

## الواقفين والقاعدين والقفاف ثابتين: بيتكتبو مرة لما الطواقم تتغير. الشايلات بس في كل فريم، وبمصفوفة واحدة
## (الكتابة زول زول في كل فريم كانت بتكلف 5-8 ms في الكرت الضعيف)
func _draw_all() -> void:
	if _dirty: _draw_still()
	_turn = (_turn + 1) % RING
	_draw_moving("woman")
	_draw_moving("porter")

func _draw_moving(key: String) -> void:
	var i := 0
	for w: Crew in crews + guests:
		for n in w.hands:
			if n.key != key or i >= WOMEN: continue
			var c := cos(n.h) * n.size
			var s := sin(n.h) * n.size
			var o := i * 20
			_buf[o] = c; _buf[o + 2] = s; _buf[o + 3] = n.p.x
			_buf[o + 5] = n.size; _buf[o + 7] = n.y + n.lift
			_buf[o + 8] = -s; _buf[o + 10] = c; _buf[o + 11] = n.p.y
			_buf[o + 12] = n.colour.r; _buf[o + 13] = n.colour.g; _buf[o + 14] = n.colour.b; _buf[o + 15] = n.colour.a
			_buf[o + 16] = n.phase; _buf[o + 17] = n.amt; _buf[o + 18] = n.seed; _buf[o + 19] = n.load
			i += 1
	for r in RING: _show(key + str(r), i if r == _turn else 0)
	if i > 0: _mm[key + str(_turn)].multimesh.buffer = _buf

func _draw_still() -> void:
	_dirty = false
	var at := {}
	for k: String in _mm: at[k] = 0
	for w in crews:
		for n in w.hands:
			if n.key == "woman" or n.key == "porter": continue
			var i: int = at[n.key]
			var mm: MultiMesh = _mm[n.key].multimesh
			if i >= mm.instance_count: continue
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, n.h).scaled(Vector3.ONE * n.size), Vector3(n.p.x, n.y + n.lift, n.p.y)))
			mm.set_instance_color(i, n.colour)
			if mm.use_custom_data: mm.set_instance_custom_data(i, Color(0.0, -2.0 if n.pick else 0.0, n.seed, 0.0))
			at[n.key] = i + 1
		for q: Array in w.props:
			var i: int = at[q[0]]
			var mm: MultiMesh = _mm[q[0]].multimesh
			if i >= mm.instance_count: continue
			mm.set_instance_transform(i, q[1]); mm.set_instance_color(i, Color.WHITE)
			at[q[0]] = i + 1
	for k: String in _mm: if not k[-1].is_valid_int(): _show(k, at[k])

func _show(k: String, n: int) -> void:
	var mi: MultiMeshInstance3D = _mm[k]
	mi.visible = n > 0
	if n > 0 and mi.multimesh.visible_instance_count != n: mi.multimesh.visible_instance_count = n
	if n > 0:
		var o := (main.player.pos as Vector3).snapped(Vector3.ONE * 32.0)      # الصندوق يمشي مع اللاعب خطوة خطوة
		var box := AABB(o - Vector3(190, 60, 190), Vector3(380, 120, 380))
		if mi.multimesh.custom_aabb != box: mi.multimesh.custom_aabb = box
