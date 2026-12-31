class_name NavGuide
extends Node3D
## الدليل: وجهة + درب + «ماشي صاح ولا لا». زي GTA: خط أصفر على الأرض قدامك وعمود نور فوق الوجهة.
## الدرب من WayFinder (الشوارع)، والقدامك بيتصلّح على الحيطان والشجر الحقيقي (_mend): الخط ما بيمر جوه حاجة.
## الواجهة (Hud) بترسم الدرب في الخريطة واللوحة الفوق من البيانات دي.

signal changed                      # وجهة جديدة / درب جديد / اتمسحت
signal arrived(name: String)

const GAP := 2.0                    # متر بين كل قطعة خط والتانية
const SEEN := [64.0, 120.0]         # طول الخط القدامك: ماشي، سايق
const HALF := [0.42, 0.85]          # نص عرضو
const ARRIVE := 16.0
const OFF := 26.0                   # بعيد من الدرب قدر ده = طلعت منو

enum {OK, BACK, OFF_ROUTE}

var player
var graph: RoadGraph                # شبكة الاحتياط لحدي ما WayFinder تجهز (أول مرة بس)
var ways: WayFinder
var has_dest := false
var dest := Vector2.ZERO
var into := false                   # حاجة بتتحرك (جمل، عربية): الدليل بيدخّلك من الباب لحدّها
var yard := -1                      # الوجهة جوه حوش أو مكان مسوّر (WayFinder.yard)
var goal := Vector2.ZERO            # الوجهة، أو أقرب شارع ليها لو حي أو قرية
var stop := Vector2.ZERO            # آخر الدرب: البوابة، أو الوجهة ذاتها
var dest_name := ""
var route := PackedVector2Array()
var cum := PackedFloat32Array()
var at := 0.0                       # وين وصلت على الدرب (متر من البداية)
var gap := 0.0                      # بُعدك من الدرب
var left_m := 0.0
var state := OK
var turn := 0                       # −1 شمال، 1 يمين، 0 طوالي
var turn_m := 0.0
var reroutes := 0
var wheels := false                 # الدرب ده محسوب لعربية أو موتر (شوارع أكتر، وخلا أقل)
var _buzzed := -INF                 # مكان اللفّة الاتهزّ ليها التلفون
var _seg := 0
var _t := 0.0
var _wrong_t := 0.0
var _task := -1                     # درب جديد وانت ماشي: بيتحسب في خيط عشان اللعبة ما تقيف
var _new := {}
var _off_t := 0.0
var _line: MeshInstance3D
var _strip := ArrayMesh.new()
var _laid := [-1.0, -1]             # الخط اترسم وين وبأي لون: ما بنعيدو لو واقف
var _foot := FootWay.new()          # بيلقى اللفّة حوالين الشجرة أو الحيطة، في خيط
var _cut := Vector3.ZERO            # القطعة البتتصلّح: من متر كم لمتر كم، والمحاولة
var _key := Vector2i.ZERO
var _tried := {}                    # مكان مسدود ← جرّبناهو كم مرة
var _mend_t := 0.0
var _beacon: MeshInstance3D

func _ready() -> void:
	_line = MeshInstance3D.new()
	_line.mesh = _strip
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/trail.gdshader"); m.render_priority = 2
	_line.material_override = m
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	var c := CylinderMesh.new()
	c.top_radius = 1.5; c.bottom_radius = 1.5; c.height = 70.0; c.radial_segments = 14; c.rings = 0; c.cap_top = false; c.cap_bottom = false
	_beacon = MeshInstance3D.new()
	_beacon.mesh = c
	var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/beacon.gdshader")
	_beacon.material_override = bm
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beacon)
	visible = false

func set_dest(p: Vector2, title: String, inside := false) -> void:
	var c := WorldData.clamp_play(Vector3(p.x, 0, p.y))
	dest = Vector2(c.x, c.z); dest_name = title
	has_dest = true; reroutes = 0; into = inside
	Homes.of_plot(-1)
	goal = dest
	yard = WayFinder.yard(dest)
	if yard >= 0 and not into and _area(dest): yard = -1; goal = _street(dest)      # حي أو قرية: أقرب شارع، ما باب بيت زول
	_make_route()

## المكان ده حي أو قرية أو فريق (ما عندو بوابة)؟
static func _area(p: Vector2) -> bool:
	for s: Dictionary in WorldData.start_places():
		if s["group"] in ["village", "camp"] or str(s["id"]).begins_with("district"):
			if (s["pos"] as Vector2).distance_to(p) < 1.0: return true
	return false

static func _street(p: Vector2) -> Vector2:
	var s := RoadGraph.shared().star
	return s.get_point_position(s.get_closest_point(p))

func at_gate() -> bool: return yard >= 0 and not into
## اسم الوجهة في اللوحة: «بوابة المستشفى»، أو «باب بيت»
func title() -> String:
	if not at_gate(): return dest_name
	return ("بوابة " if yard >= WayFinder.MARKET else "باب بيت • ") + dest_name

func clear() -> void:
	_finish()
	has_dest = false; visible = false
	route = PackedVector2Array(); cum = PackedFloat32Array()
	changed.emit()

func _exit_tree() -> void: _finish(); _foot.stop(); WayFinder.close()

func _here() -> Vector2: return Vector2(player.pos.x, player.pos.z)

func _make_route() -> void:
	_finish()
	if graph == null: graph = RoadGraph.shared()
	wheels = player.on_moto
	ways = WayFinder.shared()
	if ways: _use(ways.find(_here(), goal, into, wheels)); return
	var to := goal
	if at_gate():
		for g: Array in WayFinder.gates(yard): if to == goal or (g[0] as Vector2).distance_to(_here()) < to.distance_to(_here()): to = g[0]
	_use(graph.path(WorldData, _here(), to))

func _finish() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	_foot.stop(); _tried.clear(); _mend_t = 0.0

## طلعت من الدرب: الجديد بيتحسب ورا، والقديم بيفضل لحدي ما يجهز
func _replan() -> void:
	if ways == null or _task >= 0: return
	var a := _here()
	wheels = player.on_moto
	var w := wheels
	_new = {"for": goal}
	var job := _new
	_foot.stop()
	_task = WorkerThreadPool.add_task(func() -> void: job["route"] = ways.find(a, job["for"], into, w), true, "way")

func _use(r: PackedVector2Array) -> void:
	route = r
	stop = route[-1]
	_measure()
	_buzzed = -INF
	_seg = 0; at = 0.0; state = OK; _wrong_t = 0.0; _off_t = 0.0
	visible = true
	_track(); _lay(true)
	changed.emit()

func _measure() -> void:
	cum = PackedFloat32Array(); cum.resize(route.size())
	for i in range(1, route.size()): cum[i] = cum[i - 1] + route[i].distance_to(route[i - 1])

func total() -> float: return cum[cum.size() - 1] if cum.size() > 0 else 0.0

## نقطة على الدرب بعد s متر من بدايتو
func point_at(s: float) -> Vector2:
	if route.size() < 2: return dest
	s = clampf(s, 0.0, total())
	var i := clampi(cum.bsearch(s) - 1, 0, route.size() - 2)
	var l := cum[i + 1] - cum[i]
	return route[i].lerp(route[i + 1], (s - cum[i]) / l if l > 0.001 else 0.0)

## الخط زي ما بيبان: الأركان مدوّرة شوية
func shown(s: float) -> Vector2:
	var k := 2.4 if wheels else 1.0
	k = minf(k, minf(s, total() - s))
	return point_at(s) if k < 0.1 else (point_at(s - k) + point_at(s) * 2.0 + point_at(s + k)) * 0.25

# ------------------------------------------------------------------ القدامك ما بيمر جوه حاجة
static func _hits(p: Vector2, r: float) -> bool:
	var a := Vector3(p.x, 0, p.y)
	return Collision.collide_wide(a, r).distance_squared_to(a) > 0.0004

func mending() -> bool: return _foot.busy()

## الحيطان والشجر معروفين لما بلاطتهم تتبني، فبنفحص القريب بس. لو الخط داخل في حاجة بنلف حواليها
func _mend(dt: float) -> void:
	if _task >= 0: return
	if _foot.busy():
		if _foot.take(): _splice()
		return
	_mend_t -= dt
	if _mend_t > 0.0: return
	var r := 1.0 if wheels else 0.45
	var end := minf(total() - 0.4, at + SEEN[int(wheels)])
	var a := -1.0
	var b := 0.0
	var s := at + 0.4
	while s < end:
		if _hits(shown(s), r):
			if a < 0.0:
				_key = Vector2i((point_at(s) / 3.0).floor())
				if int(_tried.get(_key, 0)) >= 3: s += 3.0; continue
				a = s
			b = s
		elif a >= 0.0 and s - b > 9.0: break
		s += 0.7
	if a < 0.0: _mend_t = 0.8; return
	a = maxf(at, a - 5.0); b = minf(total(), b + 5.0)
	for i in 14: if a > at and _hits(point_at(a), r): a = maxf(at, a - 1.0)
	for i in 14: if b < total() and _hits(point_at(b), r): b = minf(total(), b + 1.0)
	var n := int(_tried.get(_key, 0))
	_tried[_key] = n + 1
	_cut = Vector3(a, b, n)
	_foot.rad = [1.35, 1.05, 0.5][n] if wheels else [0.75, 0.55, 0.38][n]
	_foot.plan(point_at(a), point_at(b))

func _splice() -> void:
	var p := PackedVector2Array(_foot.path)
	if p.is_empty() or (not _foot.whole and _cut.y < total() - 0.5): return
	if RoadGraph.length(p) > (_cut.y - _cut.x) * 3.0 + 40.0: return
	var out := PackedVector2Array()
	for i in route.size(): if cum[i] < _cut.x - 0.05: out.append(route[i])
	out.append(point_at(_cut.x)); out.append_array(p)
	for i in route.size(): if cum[i] > _cut.y + 0.05: out.append(route[i])
	if out[-1].distance_to(stop) > 0.05 and not _hits(stop, 0.3): out.append(stop)
	route = out
	_measure()
	_track(); _lay(true)
	changed.emit()

## وين إنت على الدرب: بنفتّش قدام وورا شوية، ولو بعيد بنفتّش كلو
func _track() -> void:
	var p := _here()
	gap = INF
	for wide in [false, true]:
		var a := 0 if wide else maxi(0, _seg - 3)
		var b := route.size() - 1 if wide else mini(route.size() - 1, _seg + 14)
		for i in range(a, b):
			var q := Geometry2D.get_closest_point_to_segment(p, route[i], route[i + 1])
			var d := q.distance_to(p)
			if d < gap - 0.01: gap = d; _seg = i; at = cum[i] + q.distance_to(route[i])
		if gap < OFF: break
	left_m = total() - at + gap

func _find_turn() -> void:
	turn = 0; turn_m = 0.0
	var s := 0.0
	while s < 160.0 and at + s + 30.0 < total():
		var a := point_at(at + s)
		var b := point_at(at + s + 14.0)
		var c := point_at(at + s + 28.0)
		var an := (b - a).angle_to(c - b)
		if absf(an) > 0.6:
			# تعريجة صغيرة وبترجع؟ ما بنقول «لف يمين» إلا لو الدرب كلو ماشي يمين فعلاً
			var m := at + s + 14.0
			var all := (point_at(m - 6.0) - point_at(m - 26.0)).angle_to(point_at(m + 26.0) - point_at(m + 6.0)) if at + s >= 12.0 else an
			if absf(all) > 0.35 and signf(all) == signf(an):
				turn = 1 if an > 0.0 else -1
				turn_m = s + 14.0
				return
		s += 7.0

## هزّة خفيفة قبل اللفّة بـ 30 متر (ومع السرعة العالية أبدر، عشان تلحق تفرمل). مرة واحدة لكل لفّة
const WARN_M := 30.0
func _warn(sp: float) -> void:
	if turn == 0 or sp < 1.0 or turn_m > maxf(WARN_M, sp * 1.8) or absf(at + turn_m - _buzzed) < 24.0: return
	_buzzed = at + turn_m
	Haptic.turn()

## النقطة اللي المؤشر بيأشّر عليها (قدامك على الدرب بشوية)
func aim() -> Vector2:
	return point_at(at + 16.0) if state != OFF_ROUTE else point_at(at)

func _process(dt: float) -> void:
	if not has_dest or player == null: return
	if ways == null and WayFinder.shared(): _make_route()          # الشبكة الجديدة جهزت
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_finish()
		if _new["for"] == goal: _use(_new["route"])
	_t -= dt
	if _t > 0.0: return
	step(0.2)
	_t = 0.2

## البوابة: لازم تكون قدامها. حاجة جوه حوش: لازم تدخل. غير كده 16 متر
func _there(p: Vector2) -> bool:
	if yard < 0: return p.distance_to(goal) < ARRIVE
	var inside := WayFinder.yard(p) == yard
	return p.distance_to(dest) < (ARRIVE if inside else 3.0) if into else inside or p.distance_to(stop) < 8.0

var _swap_t := 0.0
func step(dt: float) -> void:
	var p := _here()
	if _there(p):
		var n := dest_name
		arrived.emit(n)
		clear()
		return
	_track()
	_find_turn()
	var sp: float = player.cur_speed()
	var fwd := Vector2(sin(player.heading), cos(player.heading))
	var to := (point_at(at + 16.0) - p).normalized()
	_mend(dt)
	_wrong_t = _wrong_t + dt if sp > 0.8 and fwd.dot(to) < -0.35 else 0.0
	_off_t = _off_t + dt if gap > OFF else 0.0
	if gap < 15.0: _warn(sp)
	if player.on_moto != wheels and ways and _task < 0: _swap_t += dt
	else: _swap_t = 0.0
	if _swap_t > 0.8:                     # ركب عربية أو نزل منها: الدرب بيتحسب للطريقة الجديدة
		_swap_t = 0.0
		if is_processing(): _replan()
		else: _make_route(); return
	state = OFF_ROUTE if _off_t > 0.0 else (BACK if _wrong_t > 1.2 else OK)
	if _off_t > 1.4 or _wrong_t > 5.0:    # طلعت من الدرب: نحسب درب جديد من مكانك
		reroutes += 1
		_off_t = 0.0; _wrong_t = 0.0
		if ways and is_processing(): _replan()
		else: _make_route(); return
	_lay()

## الخط الأصفر: شريط لازق في الأرض، بيبدا من عندك وبيبهت في آخرو
func _lay(force := false) -> void:
	var W = WorldData
	if not force and absf(at - _laid[0]) < 0.4 and _laid[1] == state: return
	_laid = [at, state]
	var len: float = SEEN[int(wheels)]
	var half: float = HALF[int(wheels)]
	var end := minf(total() - 0.6, at + len)
	var from := ceili((at + 0.8) / GAP)
	var n := floori(end / GAP) - from + 1
	_strip.clear_surfaces()
	if n > 1:
		var v := PackedVector3Array(); var uv := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
		var good := 1.0 if state == OK else 0.0
		var line := PackedVector2Array()
		for i in n: line.append(shown((from + i) * GAP))
		for i in n:
			var s := (from + i) * GAP
			var p := line[i]
			var d := (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized()
			var side := Vector2(-d.y, d.x) * half
			var fade := smoothstep(0.0, 0.35, (at + len - s) / len)
			for k: float in [-1.0, 1.0]:
				var e := p + side * k
				v.append(Vector3(e.x, W.get_height(e.x, e.y) + 0.2, e.y))
				uv.append(Vector2(k, fmod(s, 3000.0))); c.append(Color(good, half, 0.0, fade))
			if i > 0: var o := i * 2; ix.append_array([o - 2, o - 1, o, o, o - 1, o + 1])
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = ix
		_strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# عمود النور: لو الوجهة بعيدة بنجيبو أقرب في نفس الاتجاه عشان يبان
	var p := _here()
	var v := stop - p
	var b := stop if v.length() < 280.0 else p + v.normalized() * 280.0
	_beacon.position = Vector3(b.x, W.get_height(b.x, b.y) + 33.0, b.y)
	_beacon.scale = Vector3(1, 1, 1) * (1.0 if v.length() < 280.0 else 1.25)
