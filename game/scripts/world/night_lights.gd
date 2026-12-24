class_name NightLights
extends Node3D
## أنوار الليل حسب WorldClock: نار الفرقان، وفوانيس ولمبات كم بيت، والسوق والجوامع والمستشفى والأعمدة.
## كلها MultiMesh واحد (shaders/lamp_glow.gdshader) من أقرب الأنوار للاعب، وبيتبني من جديد لما يتحرّك أو الساعة تمشي.
## بالنهار الرسمة مقفولة خالص. أماكن الأنوار من DistrictBuilder.lamp() (meta "lamps" في كل بلاطة).
## وضوء حقيقي واحد (OmniLight3D من غير ظل) بيتنقل لأقرب نار أو لمبة، ومقفول في المستوى الخفيف.

var main: Node

enum {HOUSE, GATE, STALL, MOSQUE, MINARET, HOSPITAL, POLE, HUT}
const HOUSE_SHARE := 0.70                 # من البيوت، والباقي ضلمة
const MAX_CARDS := [70, 120, 180, 260]
const RANGE := [110.0, 150.0, 210.0, 280.0]
const DETAIL := [40.0, 60.0, 90.0, 120.0]  # أبعد من كده الوهج بس، من غير بقعة أرض وحيطة
const REAL_RANGE := 25.0
const STRIDE := 6
const AMBER := Color(1.0, 0.50, 0.16)       # فانوس
const WARM := Color(1.0, 0.72, 0.38)        # لمبة
const COOL := Color(0.80, 0.92, 1.0)        # نيون ولد

var cards := 0                            # كم بطاقة مرسومة هسه (للاختبار)
var real: OmniLight3D
var _mm := MultiMesh.new()
var _mi := MultiMeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _folk := MultiMeshInstance3D.new()    # ناس قاعدين حوالين النار بالليل
var _buf := PackedFloat32Array()
var _huts: Array[float] = []
var _fires: Array[Vector3] = []
var _t := 0.0
var _at := Vector2(1e9, 0)
var _hour := -1.0
var _tiles := 0
var _real_e := 0.0
var _near: Array = []                     # [بعد², x, y, z, هل نار] للضوء الحقيقي

func setup(m: Node) -> void:
	main = m
	var q := QuadMesh.new()
	_mat.shader = load("res://shaders/lamp_glow.gdshader")
	q.material = _mat
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true; _mm.use_custom_data = true
	_mm.mesh = q
	_mm.instance_count = MAX_CARDS[3]
	_mi.multimesh = _mm
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 250, 800))
	_mi.visible = false
	add_child(_mi)
	for c: Dictionary in WorldData.camps: _fires.append(Vector3(c["x"], WorldData.get_height(c["x"], c["z"]), c["z"]))
	# فوانيس كم قطية في الحِلَل
	for k: Vector2i in main.world.S["tukul"].cells:
		for it: Array in main.world.S["tukul"].cells[k]:
			var xf: Transform3D = it[0]
			var s := LifeClock.h01(roundi(xf.origin.x), roundi(xf.origin.z))
			if s > 0.3: continue
			var f := xf.basis.z.normalized()
			var p := xf.origin + f * 2.3 * xf.basis.z.length()
			_huts.append_array([p.x, p.y + 1.45, p.z, atan2(f.x, f.z), float(HUT), s / 0.3])
	_make_folk()
	real = OmniLight3D.new()
	real.shadow_enabled = false
	real.omni_range = 11.0
	real.omni_attenuation = 1.2
	real.light_specular = 0.0
	real.visible = false
	add_child(real)

## شوف main._warm_up. الضوء الحقيقي بيلمس كل المشهد عشان كل الخامات تتجهّز
func warm(on: bool) -> void:
	var c: Transform3D = main.cam.global_transform
	var front := c.origin - c.basis.z * 6.0
	real.visible = on and Quality.tier > Quality.LOW
	real.omni_range = 400.0 if on else 11.0
	real.light_energy = 0.01
	real.position = front
	_folk.visible = on
	_folk.position = front
	_folk.multimesh.visible_instance_count = 4
	_mi.visible = on
	if on:
		_buf.resize(_mm.instance_count * 20)
		cards = 0
		_card(Basis.from_scale(Vector3.ONE * 0.1), Vector3.ZERO, Color.WHITE, 0.0, 0.5, 0.0, 0.0)
		_mi.position = front
		_mm.buffer = _buf
		_mm.visible_instance_count = 1
	cards = 0; _hour = -1.0; _t = 0.0

func _make_folk() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = People.mesh("manSit")
	mm.instance_count = 4
	for i in 4:
		var a := 0.5 + i * 1.35                      # مكان الكفتيرة والراكوبة فاضي
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a - PI / 2), Vector3(cos(a), 0, sin(a)) * (2.0 + 0.2 * (i % 2))))
		var c := Color(str(People.ROBES[i * 2]))
		c.a = People.GROUP_A[People.FIRE]
		mm.set_instance_color(i, c)
	_folk.multimesh = mm
	_folk.material_override = People.mat()
	_folk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_folk.visible = false
	add_child(_folk)

# ------------------------------------------------------------------ المواعيد
## الساعة ورا نص الليل بتستمر: 25 = الواحدة صباحاً
static func _late_hour() -> float: return WorldClock.hour if WorldClock.hour > 12.0 else WorldClock.hour + 24.0

## النور ده والع هسه؟ s = بذرتو (0 لـ 1)، x و z عشان قطوعات الكهربا
static func lit(kind: int, s: float, x: float, z: float) -> bool:
	if WorldClock.lamps <= 0.0: return false
	var h := _late_hour()
	match kind:
		HOSPITAL: return true
		MOSQUE, MINARET: return LifeClock.dawn_prayer() or LifeClock.evening_prayers()
		STALL: return h < 20.2 + s * 1.0 and (s < 0.5 or LifeClock.power(x, z))
		POLE: return LifeClock.power(x, z)
	# بيوت: نصها فوانيس ما بتفرق معاها الكهربا. أغلبها بتطفي قبل 11، وتلتها بتولّع مع الفجر
	var u := fposmod(s * 17.0, 1.0)
	if kind != HUT and not lantern(s) and not LifeClock.power(x, z): return false
	if s < 0.05: return true
	if h > 28.6 + u: return s < 0.35
	return h < 21.0 + 2.5 * u * sqrt(u)

static func lantern(s: float) -> bool: return fposmod(s * 7.0, 1.0) < 0.5

# ------------------------------------------------------------------ كل فريم
func _process(dt: float) -> void:
	if main == null or main.player == null: return
	_t -= dt
	if _t <= 0.0:
		_t = 0.5
		People.tick(get_tree())
		_check()
	if real.visible: real.light_energy = _real_e * (0.88 + 0.12 * sin(Time.get_ticks_msec() * 0.011) * sin(Time.get_ticks_msec() * 0.0037))

func _check() -> void:
	var on: bool = WorldClock.lamps > 0.01
	if not on:
		if _mi.visible or real.visible or _folk.visible: _mi.visible = false; real.visible = false; _folk.visible = false
		cards = 0; _hour = -1.0
		return
	var env: Environment = main.env
	var far: float = minf(RANGE[Quality.tier], env.fog_depth_end * 0.9) if env else float(RANGE[Quality.tier])
	_mat.set_shader_parameter("fog", Vector2(far * 0.35, far))
	var p := Vector2(main.player.pos.x, main.player.pos.z)
	var live: int = main.world.live.size()
	if p.distance_to(_at) > 15.0 or absf(WorldClock.hour - _hour) > 0.08 or live != _tiles:
		_at = p; _hour = WorldClock.hour; _tiles = live
		_rebuild(p, far)
	_move_real(p)

func _rebuild(p: Vector2, far: float) -> void:
	var found: Array = []
	for i in _fires.size():
		var d := Vector2(_fires[i].x - p.x, _fires[i].z - p.y).length()
		if d < far: found.append([d * 0.1, -1, _fires[i].x, _fires[i].y, _fires[i].z, 0.0, 0.3])      # النار أول شي
	_scan(_huts, p, far, found)
	for k: Vector2i in main.world.live:
		var n: Node3D = main.world.live[k]
		if n == null or not is_instance_valid(n) or not n.has_meta("lamps"): continue
		_scan(n.get_meta("lamps"), p, far, found)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var cap: int = MAX_CARDS[Quality.tier]
	_buf.resize(_mm.instance_count * 20)
	cards = 0
	_near.clear()
	var o := Vector3(p.x, 0, p.y)
	for f: Array in found:
		if cards + 4 > cap: break
		_emit(f, o)
	_mi.position = o
	_mm.buffer = _buf
	_mm.visible_instance_count = cards
	_mi.visible = cards > 0

func _scan(L: Array, p: Vector2, far: float, out: Array) -> void:
	for i in range(0, L.size(), STRIDE):
		var dx: float = L[i] - p.x
		var dz: float = L[i + 2] - p.y
		if absf(dx) > far or absf(dz) > far: continue
		if not lit(int(L[i + 4]), L[i + 5], L[i], L[i + 2]): continue
		out.append([sqrt(dx * dx + dz * dz), int(L[i + 4]), L[i], L[i + 1], L[i + 2], L[i + 3], L[i + 5]])

func _card(b: Basis, at: Vector3, col: Color, type: float, s: float, start: float, flick: float) -> void:
	var i := cards * 20
	var v := [b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z, col.r, col.g, col.b, 1.0, type, s, start, flick]
	for q in 20: _buf[i + q] = v[q]
	cards += 1

## بقعة ضوء راقدة على الأرض وبميلها
func _pool(x: float, z: float, o: Vector3, size: float, col: Color, s: float, start: float, flick: float) -> void:
	var W = WorldData
	var h: float = W.get_height(x, z)
	var up := Vector3(W.get_height(x - 1.5, z) - W.get_height(x + 1.5, z), 3.0, W.get_height(x, z - 1.5) - W.get_height(x, z + 1.5)).normalized()
	var bx := up.cross(Vector3.BACK).normalized()
	_card(Basis(bx * size, bx.cross(up) * -size, up), Vector3(x, h + 0.2, z) - o, col, 1.0, s, start, flick)

func _emit(f: Array, o: Vector3) -> void:
	var kind: int = f[1]
	var at := Vector3(f[2], f[3], f[4])
	var s: float = f[6]
	if kind < 0:
		for q in 2: _card(Basis.from_scale(Vector3(1.5 - q * 0.45, 1.5 - q * 0.5, 1)), at + Vector3(0, 0.1, 0) - o, Color.WHITE, 2.0, s + q * 0.37, 0.05, 0.3)
		_pool(at.x, at.z, o, 15.0, Color(0.42, 0.17, 0.045), s, 0.05, 0.28)
		_card(Basis.from_scale(Vector3.ONE * 4.5), at + Vector3(0, 0.7, 0) - o, Color(0.5, 0.18, 0.04) , 0.2, s, 0.05, 0.3)
		_near.append([at, true, s])
		return
	var lamp_col := AMBER if kind == HUT or ((kind == HOUSE or kind == STALL) and lantern(s)) else (COOL if kind == HOSPITAL or kind == MOSQUE or (kind != POLE and fposmod(s * 31.0, 1.0) < 0.35) else WARM)
	var power := 0.55 + 0.45 * fposmod(s * 13.0, 1.0)            # المولّد: واحدة قوية وواحدة تعبانة
	if kind == HOSPITAL or kind == MOSQUE: power = 0.95
	var start := 0.15 + 0.5 * fposmod(s * 5.0, 1.0)
	var fl := 0.18 if lamp_col == AMBER else 0.05
	var size: float = {HOUSE: 1.2, GATE: 1.5, STALL: 1.3, MOSQUE: 1.5, MINARET: 3.0, HOSPITAL: 1.6, POLE: 2.2, HUT: 1.1}[kind]
	if kind == MINARET: lamp_col = Color(0.55, 1.0, 0.70)
	_card(Basis.from_scale(Vector3.ONE * size), at - o, lamp_col * power * 1.15, 0.0, s, start, fl)
	if f[0] > float(DETAIL[Quality.tier]) or kind == MINARET: return
	var fwd := Vector3(sin(f[5]), 0, cos(f[5]))
	var dim := lamp_col * power * 0.5
	_pool(at.x + fwd.x * (0.0 if kind == POLE else 1.6), at.z + fwd.z * (0.0 if kind == POLE else 1.6), o, 9.0 if kind == POLE else 5.5, dim * 0.8, s, start, fl)
	if kind != POLE and kind != GATE and kind != STALL and kind != HUT:          # الحيطة ورا النور
		_card(Basis(fwd.cross(Vector3.UP) * -4.2, Vector3.UP * 3.0, fwd), at + fwd * 0.12 + Vector3(0, -0.6, 0) - o, dim, 1.0, s, start, fl)
	_near.append([at + fwd * 0.5, false, s])

## الضوء الحقيقي الواحد: أقرب نار أو لمبة. متوسط: النار بس، خفيف: مافي
func _move_real(p: Vector2) -> void:
	var best := REAL_RANGE
	var got: Array = []
	if Quality.tier > Quality.LOW:
		for e: Array in _near:
			if Quality.tier == Quality.MEDIUM and not e[1]: continue
			var a: Vector3 = e[0]
			var d := Vector2(a.x - p.x, a.z - p.y).length()
			if d < best: best = d; got = e
	real.visible = not got.is_empty()
	if got.is_empty(): _folk_at(p); return
	real.position = (got[0] as Vector3) + (Vector3(0, 1.1, 0) if got[1] else Vector3.ZERO)
	real.light_color = Color(1.0, 0.55, 0.22) if got[1] else Color(1.0, 0.75, 0.45)
	_real_e = (2.4 if got[1] else 1.0) * WorldClock.lamps * smoothstep(REAL_RANGE, REAL_RANGE * 0.7, best)
	_folk_at(p)

## أهل الفريق حوالين النار: عشا وشاي من المغرب لحدي 10 ونص
func _folk_at(p: Vector2) -> void:
	var h := WorldClock.hour
	var n := 0 if h < 17.0 or h > 22.5 or WorldClock.rain > 0.3 else (4 if h < 21.3 else 2)
	var i := -1
	for q in _fires.size(): if Vector2(_fires[q].x - p.x, _fires[q].z - p.y).length() < 90.0: i = q
	_folk.visible = n > 0 and i >= 0
	if _folk.visible: _folk.position = _fires[i]; _folk.multimesh.visible_instance_count = n
