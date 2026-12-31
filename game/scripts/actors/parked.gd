class_name Parked
extends Node3D
## الحاجات الواقفة في المدينة: مواتر قدام الدكاكين والمستشفى وقت الشغل، وحمير مربوطة في سوق المواشي والسوق والقرى.
## كلها ثابتة (ما في سواق ولا قرار)، 3 رسمات بالكتير، وأماكنها محسوبة من الخريطة: ما بتقفل شارع ولا باب ولا درب.

const SEE := 85.0
const MAX := [8, 10, 14, 18]          # مواتر حسب مستوى التلفون
const DONKEYS := [4, 6, 8, 10]
const CELL := Walkers.CELL

class Spot:
	var p: Vector2
	var h := 0.0
	var y := 0.0
	var donkey := false
	var seed := 0.0
	var shop := Vector2.INF           # الدكان بيفتح متين
	var kind := "shop"                # Walkers.pull
	var on := false

var main: Node
var spots: Array[Spot] = []           # القريبة هسه
var _cells := {}                      # خلية ← أماكنها (مرة واحدة)
var _areas := {}
var _herds: Array = []                # [مكان، نصف قطر، كم حمار، seed]
var _at := Vector2(1e9, 0)
var _t := 0.0
var _force := true
var _part := false
var _again := 0.0
var _mm: Array[MultiMeshInstance3D] = []
var _warm: MultiMeshInstance3D

func setup(m: Node) -> void:
	main = m
	main.traffic.parked = self
	for f: Dictionary in WorldData.facilities: if f["kind"] == "livestock": _herds.append([Vector2(f["x"], f["z"]), minf(f["w"], f["d"]) * 0.44, 5, hash(f["id"])])
	if not WorldData.market.is_empty(): _herds.append([Vector2(WorldData.market["x"], WorldData.market["z"]), minf(WorldData.market["w"], WorldData.market["d"]) * 0.5 + 12.0, 3, 77])
	for v: Dictionary in WorldData.villages: _herds.append([Vector2(v["x"], v["z"]), float(v["r"]) * 0.75, 3, hash(v["name"])])
	var dm := ShaderMaterial.new(); dm.shader = load("res://shaders/donkey.gdshader")
	for e: Array in [["res://assets/vehicles/traffic/moto_near.res", TrafficBike._moto_mat("Red")], ["res://assets/vehicles/traffic/moto_near.res", TrafficBike._moto_mat("Black")], ["res://assets/animals/donkey_near.res", dm]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true
		mm.mesh = load(e[0]); mm.instance_count = 20; mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm; mi.material_override = e[1]
		add_child(mi); _mm.append(mi)
	apply_quality()

func apply_quality() -> void:
	if _mm.is_empty(): return
	var l := "far" if Quality.tier <= Quality.MEDIUM else "near"
	for i in 3:
		_mm[i].multimesh.mesh = load("res://assets/vehicles/traffic/moto_%s.res" % l if i < 2 else "res://assets/animals/donkey_%s.res" % l)
		_mm[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Quality.shadows() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func warm(on: bool) -> void:
	var c: Transform3D = main.cam.global_transform
	for i in 3:
		var mm := _mm[i].multimesh
		mm.visible_instance_count = 1 if on else 0
		mm.set_instance_color(0, Color.WHITE)
		mm.custom_aabb = AABB(c.origin - Vector3.ONE * 60.0, Vector3.ONE * 120.0)
		mm.set_instance_transform(0, Transform3D(Basis(), c.origin - c.basis.z * 9.0 + c.basis.x * (i - 1.0) * 2.0))
	if on:                                                # وسايل المواقف (world/station_yard.gd): الشادر يجهز ورا التحميل
		var one := MultiMesh.new()
		one.transform_format = MultiMesh.TRANSFORM_3D; one.use_colors = true; one.use_custom_data = true
		one.mesh = load(StationYard.DIR + "rickshaw_far.res"); one.instance_count = 1
		one.set_instance_transform(0, Transform3D(Basis(), c.origin - c.basis.z * 9.0 + c.basis.y * 2.0))
		_warm = MultiMeshInstance3D.new()
		_warm.multimesh = one; _warm.material_override = StationYard.mat()
		add_child(_warm)
	elif _warm: _warm.queue_free(); _warm = null

func _process(dt: float) -> void:
	if main == null or main.player == null or not main.hud.started: return
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	tick()

func tick() -> void:
	var c := Vector2(main.player.pos.x, main.player.pos.z)
	if c.distance_to(_at) > 120.0: _force = true
	_again -= 0.5
	if c.distance_to(_at) > 12.0 or (_part and _again <= 0.0): _scan(c)
	var changed := false
	for s in spots:
		var want := open(s)
		if want == s.on: continue
		# ما بيظهر ولا بيختفي قدام عينك
		if not _force and s.p.distance_to(c) < 70.0 and main.traffic.seen(Vector3(s.p.x, s.y, s.p.y)): continue
		if want and not _force and s.p.distance_to(c) < 4.0: continue
		s.on = want; changed = true
	if changed or _force: _draw()
	_force = false

func open(s: Spot) -> bool:
	if s.donkey: return true
	if s.kind == "shop":
		if s.shop != Vector2.INF and not People.shop_open(People.seed_of(s.shop.x, s.shop.y), WorldClock.hour): return false
		return Walkers.pull("shop", WorldClock.hour) > 0.8
	return Walkers.pull(s.kind, WorldClock.hour) > 0.9

func _ready_at(p: Vector2) -> bool: return main.world.collided.has(WorldData.tile_key(p.x, p.y))

func _scan(c: Vector2) -> void:
	var was := {}
	for s in spots: if s.on: was[s] = true
	var all: Array[Spot] = []
	var o := Vector2i((c / CELL).floor())
	var whole := true
	for x in range(-2, 3):
		for y in range(-2, 3):
			var k := o + Vector2i(x, y)
			if not _cells.has(k):
				var mid := (Vector2(k) + Vector2(0.5, 0.5)) * CELL
				if not Walkers.shops.has(k): continue
				if not _ready_at(mid): whole = false; continue
				_cells[k] = _shop_spots(k)
			all.append_array(_cells[k])
	for a: Walkers.Area in main.walkers.areas:
		if a.gate == null or a.dist(c) > SEE: continue
		if not _areas.has(a.id):
			if not _ready_at(a.gate.p): whole = false; continue
			_areas[a.id] = _gate_spots(a)
		all.append_array(_areas[a.id])
	for i in _herds.size():
		var h: Array = _herds[i]
		if (h[0] as Vector2).distance_to(c) > SEE + float(h[1]): continue
		if not _areas.has(i):
			if not _ready_at(h[0]): whole = false; continue
			_areas[i] = _tied(h)
		all.append_array(_areas[i])
	all = all.filter(func(s: Spot) -> bool: return s.p.distance_to(c) < SEE + 15.0)
	all.sort_custom(func(a: Spot, b: Spot) -> bool: return a.p.distance_squared_to(c) < b.p.distance_squared_to(c))
	var n := [MAX[Quality.tier], DONKEYS[Quality.tier]]
	spots.clear()
	for s in all:
		var j := int(s.donkey)
		if n[j] <= 0: s.on = false; continue
		n[j] -= 1
		spots.append(s)
	for s: Spot in was: if not spots.has(s): s.on = false
	_at = c; _part = not whole; _again = 2.0          # في حتة حيطانها لسه ما جهزت: نعيد بعد شوية
	_draw()

## فاضي: ما في حيطة ولا شارع ولا خور، وما قدام باب
static func vacant(p: Vector2, r: float, road := 0.5) -> bool:
	var q := Collision.collide(Vector3(p.x, 0, p.y), r)
	if absf(q.x - p.x) + absf(q.z - p.y) > 0.01: return false
	if WorldData.road_query(p.x, p.y).x < WorldData.STREET_HW + road: return false
	return WorldData.khor_dist(p.x, p.y) > WorldData.BED and not WorldData.in_hafir(p.x, p.y, 2.0)

static func _by_door(p: Vector2, r: float) -> bool:
	var o := Vector2i((p / CELL).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for d: Dictionary in [Walkers.doors, Walkers.shops]:
				for e: Walkers.End in d.get(o + Vector2i(x, y), []): if e.p.distance_to(p) < r: return true
	return false

func _shop_spots(k: Vector2i) -> Array:
	var out: Array = []
	for e: Walkers.End in Walkers.shops.get(k, []):
		var sd := People.seed_of(e.p.x, e.p.y)
		if fposmod(sd * 17.3, 1.0) > 0.45 or MarketHall.inside(e.p): continue
		var r := Vector2(-e.out.y, e.out.x)
		for m: float in [2.0, -2.0, 2.8, -2.8]:
			var p := e.p + r * m - e.out * 0.35
			if not (vacant(p - r * 0.5, 0.5) and vacant(p + r * 0.5, 0.5)) or _by_door(p, 1.35) or out.any(func(s: Spot) -> bool: return s.p.distance_to(p) < 2.2): continue
			var s := Spot.new()
			s.p = p; s.shop = e.shop; s.seed = sd
			s.h = atan2(r.x, r.y) + (0.35 if m > 0.0 else PI - 0.35) + (sd - 0.5) * 0.3
			s.y = WorldData.get_height(p.x, p.y)
			out.append(s); break
	return out

func _gate_spots(a: Walkers.Area) -> Array:
	var out: Array = []
	if not a.kind in ["health", "public", "hq", "school", "market"]: return out
	var g := a.gate
	var r := Vector2(-g.out.y, g.out.x)
	for m: float in [5.2, 6.5, 7.8, -5.2, -6.5]:
		var p := g.p + r * m + g.out * 1.5
		if not (vacant(p - g.out * 0.6, 0.45) and vacant(p + g.out * 0.6, 0.45)) or _by_door(p, 1.35): continue
		var s := Spot.new()
		s.p = p; s.seed = People.seed_of(p.x, p.y); s.kind = a.kind if a.kind != "market" else "shop"
		s.h = atan2(-g.out.x, -g.out.y) + (s.seed - 0.5) * 0.25
		s.y = WorldData.get_height(p.x, p.y)
		out.append(s)
	return out.slice(0, 4 if a.kind == "health" else 2)

## حمير مربوطة: جنب حيطة أو زريبة، بعيد من الدرب
func _tied(h: Array) -> Array:
	var out: Array = []
	var R := RandomNumberGenerator.new(); R.seed = h[3]
	for t in 160:
		if out.size() >= int(h[2]): break
		var p: Vector2 = (h[0] as Vector2) + Vector2.from_angle(R.randf() * TAU) * float(h[1]) * sqrt(R.randf_range(0.15, 1.0))
		var a := R.randf() * TAU
		if not _ready_at(p) or not vacant(p, 1.9, 2.0) or _by_door(p, 3.5): continue
		var q := Collision.collide(Vector3(p.x, 0, p.y), 5.0)
		if t < 110 and absf(q.x - p.x) + absf(q.z - p.y) < 0.05: continue          # جنبو حاجة، ما في نص الميدان
		if out.any(func(s: Spot) -> bool: return s.p.distance_to(p) < 4.0): continue
		var s := Spot.new()
		s.p = p; s.h = a; s.donkey = true; s.seed = R.randf(); s.y = WorldData.get_height(p.x, p.y)
		out.append(s)
	return out

func _draw() -> void:
	var n := [0, 0, 0]
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := -lo
	for s in spots:
		if not s.on: continue
		var i := 2 if s.donkey else int(fposmod(s.seed * 31.0, 1.0) > 0.4)
		if n[i] >= 20: continue
		var b := Basis(Vector3.UP, s.h)
		if s.donkey: b = b.scaled(Vector3.ONE * lerpf(0.94, 1.08, fposmod(s.seed * 3.1, 1.0)))
		else: b = b * Basis(Vector3.BACK, -deg_to_rad(8.0))              # على الركيزة
		var at := Vector3(s.p.x, s.y, s.p.y)
		var mm := _mm[i].multimesh
		mm.set_instance_transform(n[i], Transform3D(b, at))
		mm.set_instance_custom_data(n[i], Color(s.seed, 0, 0, 0))
		mm.set_instance_color(n[i], Color.WHITE)
		n[i] += 1
		lo = lo.min(at); hi = hi.max(at)
	for i in 3:
		_mm[i].multimesh.visible_instance_count = n[i]
		_mm[i].multimesh.custom_aabb = AABB(lo - Vector3(3, 2, 3), hi - lo + Vector3(6, 5, 6)) if n[i] > 0 else AABB()

## اللاعب والمركبات ما بيدخلوا فيهم
func push(p: Vector3, r: float) -> Vector3:
	for s in spots:
		if not s.on: continue
		var dx := p.x - s.p.x
		var dz := p.z - s.p.y
		if absf(dx) > 3.0 or absf(dz) > 3.0: continue
		var f := Vector2(sin(s.h), cos(s.h))
		var l := 0.65
		var k := clampf(dx * f.x + dz * f.y, -l, l)
		var e := Vector2(dx - f.x * k, dz - f.y * k)
		var mn := r + (0.27 if s.donkey else 0.33)
		var d := e.length()
		if d >= mn: continue
		if d < 0.01: e = Vector2(f.y, -f.x); d = 1.0
		p.x = s.p.x + f.x * k + e.x / d * mn
		p.z = s.p.y + f.y * k + e.y / d * mn
	return p
