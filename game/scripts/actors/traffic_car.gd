class_name TrafficCar
extends TrafficBike
## وسايل المدينة غير المواتر والجمال: كارو، ركشة، ركشة أبو صندوق، لوري، دفار، بوكس، صالون، إسعاف
## (المراحل 3–6 و 9 من docs/CITY_LIFE_PLAN.md). الموديلات من art/vehicles/city/scripts/vehicles.py عن طريق gen_city_tool.
## كل واحدة 2–3 رسمات: الجسم بعجلاتو (العجل بيلف في الشادر)، والسواق، والركاب.

const TRUCK := {"arterial": 13.0, "connector": 11.5, "outskirt_track": 7.5, "town_street": 6.0, "lane": 3.0}
const TUK := {"arterial": 9.5, "connector": 10.0, "outskirt_track": 7.0, "town_street": 7.0, "lane": 4.0}
const DONKEY := {"arterial": 2.5, "connector": 2.5, "outskirt_track": 2.2, "town_street": 2.2, "lane": 1.7}
const CAR := {"arterial": 15.5, "connector": 14.5, "outskirt_track": 9.5, "town_street": 8.5, "lane": 4.0}
const PAINTS := {
	"rickshaw": ["d8b021", "2f7d46", "2d62a8", "b8342a", "d8b021"], "trike": ["b8342a", "2d62a8", "2f7d46"],
	"lorry": ["c23b2c", "2f6fa8", "3a8a55", "d9a62a"], "daffar": ["e8e6df", "2f6fa8", "e8e6df", "4d8fb0"],
	"pickup": ["f0eee8", "f0eee8", "c9c2ae", "8d9499", "3d5570"], "sedan": ["f0eee8", "d9b534", "b9bec2", "7d2f2a", "d9b534", "51626e"],
	"cruiser": ["f0eee8", "c9b88c", "d8d2c0", "5c6b52", "8a3b30"], "buffalo": ["f0eee8", "c9b88c", "f0eee8", "6d7f8c", "b59f6c"]}
const AMB := {"arterial": 15.0, "connector": 16.0, "outskirt_track": 10.5, "town_street": 9.5, "lane": 5.0}
## mesh، نصف قطر العجل، محاور [قدام f، ورا f]، نص المسار، ركوب: السواق [القعدة، مكانو، بالقريب بس؟]، والمقاسات
const KINDS := {
	"karo": {"mesh": ["karo_sacks", "karo_sacks", "karo_water"], "r": 0.30, "ax": [1.1, -0.98], "track": 0.62, "top": DONKEY, "driver": ["rein", Vector3(0.0, 0.80, -0.20)], "crowd": 0.35,
		"half": 2.10, "wide": 0.68, "pull": 0.9, "wb": 1.0, "dust": -0.35},
	"rickshaw": {"mesh": ["rickshaw"], "r": 0.215, "ax": [1.12, -0.86], "track": 0.0, "top": TUK, "driver": ["tuk", Vector3(0, 0.63, 0.21)], "crowd": 0.6,
		"half": 1.3, "wide": 0.64, "pull": 1.5, "wb": 1.0, "dust": 0.45, "head": [Vector3(0, 0.77, 1.05)], "tail": [0.47, 0.56, -1.2]},
	"trike": {"mesh": ["trike"], "r": 0.28, "ax": [1.34, -1.02], "track": 0.0, "top": TUK, "driver": ["moto", Vector3(0, -0.10, 0.70)], "crowd": 0.4,
		"half": 1.75, "wide": 0.62, "pull": 1.4, "wb": 1.15, "dust": 0.5, "head": [Vector3(0, 0.80, 1.18)], "tail": [0.50, 0.50, -1.88]},
	"lorry": {"mesh": ["lorry"], "r": 0.50, "ax": [2.10, -1.85], "track": 0.93, "top": TRUCK, "driver": ["wheel", Vector3(0.45, 1.36, 0.84)], "crowd": 0.75,
		"half": 3.50, "wide": 1.2, "pull": 0.9, "wb": 1.95, "dust": 0.6, "head": [Vector3(0.80, 1.26, 3.0), Vector3(-0.80, 1.26, 3.0)], "tail": [0.85, 0.86, -3.58]},
	"daffar": {"mesh": ["daffar"], "r": 0.40, "ax": [1.62, -1.10], "track": 0.80, "top": TRUCK, "driver": ["wheel", Vector3(0.42, 1.12, 1.44)], "crowd": 0.5,
		"half": 2.55, "wide": 1.02, "pull": 1.1, "wb": 1.36, "dust": 0.55, "head": [Vector3(0.66, 0.98, 2.45), Vector3(-0.66, 0.98, 2.45)], "tail": [0.72, 0.72, -2.54]},
	"pickup": {"mesh": ["pickup"], "r": 0.375, "ax": [1.52, -1.38], "track": 0.76, "top": CAR,
		"half": 2.45, "wide": 0.92, "pull": 1.9, "wb": 1.45, "dust": 0.5, "head": [Vector3(0.66, 0.84, 2.3), Vector3(-0.66, 0.84, 2.3)], "tail": [0.76, 0.87, -2.46]},
	"sedan": {"mesh": ["sedan"], "r": 0.30, "ax": [1.28, -1.24], "track": 0.72, "top": CAR,
		"half": 2.15, "wide": 0.86, "pull": 1.9, "wb": 1.26, "dust": 0.4, "head": [Vector3(0.63, 0.66, 2.1), Vector3(-0.63, 0.66, 2.1)], "tail": [0.73, 0.69, -2.18]},
	"cruiser": {"mesh": ["cruiser"], "r": 0.40, "ax": [1.38, -1.35], "track": 0.72, "top": CAR,
		"half": 2.45, "wide": 0.92, "pull": 1.9, "wb": 1.37, "dust": 0.45, "head": [Vector3(0.55, 0.955, 2.26), Vector3(-0.55, 0.955, 2.26)], "tail": [0.70, 0.98, -2.32]},
	"buffalo": {"mesh": ["buffalo"], "r": 0.40, "ax": [1.50, -1.68], "track": 0.72, "top": CAR,
		"half": 2.85, "wide": 0.97, "pull": 1.9, "wb": 1.59, "dust": 0.5, "head": [Vector3(0.55, 0.955, 2.38), Vector3(-0.55, 0.955, 2.38)], "tail": [0.74, 0.66, -2.78]},
	"bus": {"mesh": ["bus"], "r": 0.48, "ax": [3.05, -2.75], "track": 0.98, "top": TRUCK,
		"half": 5.25, "wide": 1.2, "pull": 0.8, "wb": 2.9, "dust": 0.5, "head": [Vector3(0.88, 0.98, 5.2), Vector3(-0.88, 0.98, 5.2)], "tail": [0.98, 1.05, -5.16]},
	"ambulance": {"mesh": ["ambulance"], "r": 0.40, "ax": [1.55, -1.38], "track": 0.78, "top": AMB,
		"half": 2.45, "wide": 0.92, "pull": 2.0, "wb": 1.46, "dust": 0.3, "head": [Vector3(0.67, 0.96, 2.28), Vector3(-0.67, 0.96, 2.28)], "tail": [0.77, 0.99, -2.44]}}

var d: Dictionary
var steer := 0.0
var _stop := 0.0
var _nod := 0.0
var _was_v := 0.0
var state := ""                       # الإسعاف: in راجعة، park في الحوش، out مارقة لحالة
var rest := 0.0
## كراتين المانجو (mango_haul.gd): -1 عربية عادية، 0 فاضية جاية تشيل، 1 مليانة. load_s = زمن الشحن
var load := -1.0
var load_s := 40.0
var _bodies: Array[MeshInstance3D] = []
static var _glows := {}

func _init(seed_v: int, k: String, cartons := -1.0) -> void:
	kind = k; d = KINDS[k]; load = cartons
	super(seed_v)

static func _body_mat(k: String) -> ShaderMaterial:
	if not _res.has("v" + k):
		var m := ShaderMaterial.new()
		var q: Dictionary = KINDS[k]
		m.shader = load("res://shaders/traffic_vehicle.gdshader")
		m.set_shader_parameter("axles", Vector4(q["r"], q["ax"][0], q["r"], q["ax"][1]))
		m.set_shader_parameter("track", q["track"])
		m.set_shader_parameter("dust", q["dust"])
		_res["v" + k] = m
	return _res["v" + k]

static func _crowd_mat() -> ShaderMaterial:
	if not _res.has("crowd"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/traffic_people.gdshader")
		_res["crowd"] = m
	return _res["crowd"]

func _build(rng: RandomNumberGenerator) -> void:
	half_len = d["half"]; wide = d["wide"]; wb = d["wb"]; pull = d["pull"]
	rad = maxf(wide + 0.2, 0.8); body_w = wide + 0.2; nose = half_len + 0.5; leans = false
	slope_max = {"lorry": 0.34, "daffar": 0.36, "bus": 0.28}.get(kind, 0.42)
	pass_under = 0.5 if kind == "karo" else (1.0 if kind in ["lorry", "daffar", "bus"] else 2.6)
	lane_max = 2.6 if kind in ["lorry", "daffar"] else 2.2
	engine = kind != "karo"; slow = kind == "karo"
	lod_k = 1.0 + half_len * 0.18
	pitch = {"lorry": 0.55, "daffar": 0.66, "bus": 0.5, "rickshaw": 1.2, "trike": 1.05}.get(kind, 0.8)
	loud = 1.7 if kind in ["lorry", "daffar", "bus"] else 0.9
	speed_k = rng.randf_range(0.88, 1.08)
	var body: String = d["mesh"][rng.randi() % d["mesh"].size()]
	var paint := Color(str(PAINTS[kind][rng.randi() % PAINTS[kind].size()])) if PAINTS.has(kind) else Color.WHITE
	if load >= 0.0: body = kind + "_mango"
	for far in [false, true]:
		var out := _far if far else _near
		var b := _mesh("city_%s_%s.res" % [body, "far" if far else "near"], _body_mat(kind))
		if load >= 0.0: b.set_instance_shader_parameter("load", load)
		b.set_instance_shader_parameter("paint", paint)
		out.append(b); _bodies.append(b)
	if d.has("driver"):
		var who := "herder" if rng.randf() < (0.7 if kind == "karo" else 0.35) else "young"
		var pal: Array = ROBES if who == "herder" else SHIRTS
		var cloth := Color(str(pal[rng.randi() % pal.size()]))
		var skin := rng.randf_range(0.8, 1.25)
		var pose: String = "rider_" if d["driver"][0] == "moto" else "driver_%s_" % d["driver"][0]
		for far in [false, true]:
			var m := _mesh(pose + who + ("_far.res" if far else "_near.res"), _rider_mat(who))
			m.position = d["driver"][1]
			m.set_instance_shader_parameter("cloth", cloth); m.set_instance_shader_parameter("skin", skin)
			(_far if far else _near).append(m)
		if who == "young":
			_near.append(_mesh(pose + "young_hair.res", _hair_mat()))
			_near[-1].position = d["driver"][1]
	if rng.randf() < float(d.get("crowd", 0.0)) and body != "karo_water" and load < 0.0:
		for far in [false, true]: (_far if far else _near).append(_mesh("crowd_%s.res" % kind, _crowd_mat()))
	_glow = MeshInstance3D.new()
	if _glow_mesh == null: _make_glow()
	if d.has("head"): _glow.mesh = _glow_for(kind)
	_glow.material_override = _glow_mat
	_glow.extra_cull_margin = 0.6
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.visible = false
	add_child(_glow)

func set_paint(c: Color) -> void:
	for b in _bodies: b.set_instance_shader_parameter("paint", c)

## واقفة تشحن: الكراتين بتزيد لحدي ما تتملي، وبعدها تمشي
func _fill(dt: float) -> void:
	busy = v < 0.2 and stop_at - s < 1.5
	if not busy: return
	load = minf(1.0, load + dt / load_s)
	for b in _bodies: b.set_instance_shader_parameter("load", load)
	if load >= 1.0: busy = false; stop_at = INF

static func _glow_for(k: String) -> ArrayMesh:
	if not _glows.has(k):
		var q: Dictionary = KINDS[k]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var all := []
		for h: Vector3 in q["head"]: all.append([h, 0.46, 1.0, Color(1.0, 0.86, 0.58)])
		for x: float in [1.0, -1.0]: all.append([Vector3(q["tail"][0] * x, q["tail"][1], q["tail"][2]), 0.24, -1.0, Color(1.0, 0.09, 0.03)])
		for g: Array in all:
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				st.set_color(g[3]); st.set_uv(c); st.set_uv2(Vector2(g[1], g[2])); st.add_vertex(g[0])
		_glows[k] = st.commit()
	return _glows[k]

## الجسم بينزل وشّو مع الفرامل وبيميل لبرّه في اللفّة (بسيط)
func _dip(k: float) -> float:
	var a := clampf((v - _was_v) / maxf(k, 0.004), -6.0, 3.0) if k < 1.0 else 0.0
	_was_v = v
	_nod = lerpf(_nod, -a * 0.0022, 1.0 - exp(-k * 5.0)) if k < 1.0 else 0.0
	return _nod

func _tilt(k: float, rate: float) -> float: return clampf(v * rate / maxf(k, 0.004) * 0.0035, -0.022, 0.022) if kind != "karo" else 0.0

func _anim(dt: float, lamps: float) -> void:
	if stop_at < INF and load >= 0.0: _fill(dt)
	_spin = fposmod(_spin + rolled * (1.0 / float(d["r"]) - 1.0 / 0.295), TAU)      # الأب بيلف بعجلة الموتر
	steer = lerpf(steer, wheel, 1.0 - exp(-dt * 9.0))      # نفس زاوية العجل البتمشي بيها فعلاً
	_stop = move_toward(_stop, 1.0 if braking else 0.0, dt * 8.0)
	for b in _bodies:
		b.set_instance_shader_parameter("spin", _spin)
		if d["track"] >= 0.0 and kind != "karo": b.set_instance_shader_parameter("steer", steer)
		else: b.set_instance_shader_parameter("walk", smoothstep(0.0, 0.7, v))
		if engine: b.set_instance_shader_parameter("stop", _stop)
		if kind == "ambulance": b.set_instance_shader_parameter("siren", 1.0 if siren else 0.0)
	_glow.visible = lamps > 0.3 and d.has("head") and state != "park"
