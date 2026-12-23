class_name NavGuide
extends Node3D
## الدليل: وجهة + درب + «ماشي صاح ولا لا». زي GTA لكن بأثر خُف الجمل على الأرض وعمود نور فوق الوجهة.
## الواجهة (Hud) بترسم الدرب في الخريطة واللوحة الفوق من البيانات دي.

signal changed                      # وجهة جديدة / درب جديد / اتمسحت
signal arrived(name: String)

const PRINTS := 22
const GAP := 3.0                    # متر بين كل أثر والتاني
const ARRIVE := 16.0
const OFF := 38.0                   # بعيد من الدرب قدر ده = طلعت منو

enum {OK, BACK, OFF_ROUTE}

var player
var graph: RoadGraph
var has_dest := false
var dest := Vector2.ZERO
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
var _seg := 0
var _t := 0.0
var _wrong_t := 0.0
var _off_t := 0.0
var _prints: MultiMeshInstance3D
var _beacon: MeshInstance3D

func _ready() -> void:
	var q := PlaneMesh.new(); q.size = Vector2(1.15, 1.9)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = PRINTS
	_prints = MultiMeshInstance3D.new()
	_prints.multimesh = mm
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/trail.gdshader"); m.render_priority = 2
	_prints.material_override = m
	_prints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_prints.custom_aabb = AABB(Vector3(-20000, -500, -20000), Vector3(40000, 1000, 40000))
	add_child(_prints)
	var c := CylinderMesh.new()
	c.top_radius = 1.5; c.bottom_radius = 1.5; c.height = 70.0; c.radial_segments = 14; c.rings = 0; c.cap_top = false; c.cap_bottom = false
	_beacon = MeshInstance3D.new()
	_beacon.mesh = c
	var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/beacon.gdshader")
	_beacon.material_override = bm
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beacon)
	visible = false

func set_dest(p: Vector2, title: String) -> void:
	var c := WorldData.clamp_play(Vector3(p.x, 0, p.y))
	dest = Vector2(c.x, c.z); dest_name = title
	has_dest = true; reroutes = 0
	_make_route()

func clear() -> void:
	has_dest = false; visible = false
	route = PackedVector2Array(); cum = PackedFloat32Array()
	changed.emit()

func _here() -> Vector2: return Vector2(player.pos.x, player.pos.z)

func _make_route() -> void:
	if graph == null:
		graph = RoadGraph.new(); graph.build(WorldData)
	route = graph.path(WorldData, _here(), dest)
	cum = PackedFloat32Array(); cum.resize(route.size())
	for i in range(1, route.size()): cum[i] = cum[i - 1] + route[i].distance_to(route[i - 1])
	_seg = 0; at = 0.0; state = OK; _wrong_t = 0.0; _off_t = 0.0
	visible = true
	_track(); _lay_prints()
	changed.emit()

func total() -> float: return cum[cum.size() - 1] if cum.size() > 0 else 0.0

## نقطة على الدرب بعد s متر من بدايتو
func point_at(s: float) -> Vector2:
	if route.size() < 2: return dest
	s = clampf(s, 0.0, total())
	var i := clampi(cum.bsearch(s) - 1, 0, route.size() - 2)
	var l := cum[i + 1] - cum[i]
	return route[i].lerp(route[i + 1], (s - cum[i]) / l if l > 0.001 else 0.0)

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
			turn = 1 if an > 0.0 else -1
			turn_m = s + 14.0
			return
		s += 7.0

## النقطة اللي المؤشر بيأشّر عليها (قدامك على الدرب بشوية)
func aim() -> Vector2:
	return point_at(at + 16.0) if state != OFF_ROUTE else point_at(at)

func _process(dt: float) -> void:
	if not has_dest or player == null: return
	_t -= dt
	if _t > 0.0: return
	step(0.2)
	_t = 0.2

func step(dt: float) -> void:
	var p := _here()
	if p.distance_to(dest) < ARRIVE:
		var n := dest_name
		clear()
		arrived.emit(n)
		return
	_track()
	_find_turn()
	var sp: float = player.ride_speed if player.ride else player.speed
	var fwd := Vector2(sin(player.heading), cos(player.heading))
	var to := (point_at(at + 16.0) - p).normalized()
	_wrong_t = _wrong_t + dt if sp > 0.8 and fwd.dot(to) < -0.35 else 0.0
	_off_t = _off_t + dt if gap > OFF else 0.0
	state = OFF_ROUTE if _off_t > 0.0 else (BACK if _wrong_t > 1.2 else OK)
	if _off_t > 2.5:                      # طلعت من الدرب: نحسب درب جديد من مكانك
		reroutes += 1
		_make_route()
		return
	_lay_prints()

func _lay_prints() -> void:
	var W = WorldData
	var mm := _prints.multimesh
	var first := ceili((at + 3.0) / GAP)
	for i in PRINTS:
		var s := (first + i) * GAP
		if s > total() - 1.0:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -900, 0)))
			continue
		var a := point_at(s)
		var d := (point_at(s + 1.5) - point_at(s - 1.5)).normalized()
		a += Vector2(-d.y, d.x) * (0.42 if (first + i) % 2 == 0 else -0.42)
		var e := 0.8
		var n := Vector3(W.get_height(a.x - e, a.y) - W.get_height(a.x + e, a.y), 2.0 * e, W.get_height(a.x, a.y - e) - W.get_height(a.x, a.y + e)).normalized()
		var z := -Vector3(d.x, 0, d.y)            # قدام الأثر (−z) على اتجاه الدرب
		var x := n.cross(z).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(x, n, x.cross(n).normalized()), Vector3(a.x, W.get_height(a.x, a.y) + 0.2, a.y)))
		mm.set_instance_custom_data(i, Color(float(i), 1.0 if state == OK else 0.0, 0, 0))
	# عمود النور: لو الوجهة بعيدة بنجيبو أقرب في نفس الاتجاه عشان يبان
	var p := _here()
	var v := dest - p
	var b := dest if v.length() < 280.0 else p + v.normalized() * 280.0
	_beacon.position = Vector3(b.x, W.get_height(b.x, b.y) + 33.0, b.y)
	_beacon.scale = Vector3(1, 1, 1) * (1.0 if v.length() < 280.0 else 1.25)
