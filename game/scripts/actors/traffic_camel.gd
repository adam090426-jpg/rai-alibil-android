class_name TrafficCamel
extends TrafficBike
## زول من الأرياف راكب جملو، جاي السوق أو راجع (المرحلة 2 من docs/CITY_LIFE_PLAN.md).
## نفس الجمل البشاري بتاع اللعبة، ومشيتو مخبوزة في صورة (gen_traffic_tool)، فكل جمل رسمتين ومن غير عضام.

const HIDES := ["White", "Sandy", "Yellow", "Red", "Brown"]
const STRIDE := 1.684                 # كم متر في دورة المشي (بيطبعها gen_traffic_tool)
const PACE := {"arterial": 2.0, "connector": 2.0, "outskirt_track": 2.0, "town_street": 1.8, "lane": 1.6}      # م/ث

var _phase := 0.0
var _walk := 0.0
var _riders: Array[MeshInstance3D] = []

static func _camel_mat(hide_name: String, l: String) -> ShaderMaterial:
	var k := "c" + hide_name + l
	if not _res.has(k):
		var m := ShaderMaterial.new()
		var d := BishariCamel.DIR
		m.shader = load("res://shaders/traffic_camel.gdshader")
		m.set_shader_parameter("tex", load(d + "Bishari_Camel_T_Bishari_BaseColor_White.png" if hide_name == "White" else d + "textures/T_Bishari_BaseColor_%s.png" % hide_name))
		m.set_shader_parameter("saddle", load(d + "Bishari_Camel_T_Bishari_Saddle.png"))
		m.set_shader_parameter("tint", BishariCamel.TINTS.get(hide_name, Color.WHITE) * (Color(0.86, 0.85, 0.83) if hide_name == "White" else Color.WHITE))
		m.set_shader_parameter("hi", _r("camel_%s_hi.res" % l))
		m.set_shader_parameter("lo", _r("camel_%s_lo.res" % l))
		_res[k] = m
	return _res[k]

func _build(rng: RandomNumberGenerator) -> void:
	slope_max = 0.9; wb = 0.5; rad = 1.15; half_len = 1.15; wide = 0.55; body_w = 0.8; nose = 1.9
	pass_under = 0.5; lane_max = 2.4; pull = 0.8; leans = false; engine = false; slow = true; kind = "camel"
	var hide_name: String = HIDES[rng.randi() % HIDES.size()]
	var who := "herder" if rng.randf() < 0.75 else "young"
	var pal: Array = ROBES if who == "herder" else SHIRTS
	var cloth := Color(str(pal[rng.randi() % pal.size()]))
	speed_k = rng.randf_range(0.85, 1.1)
	_phase = rng.randf()
	for far in [false, true]:
		var out := _far if far else _near
		var l := "far" if far else "near"
		out.append(_mesh("camel_%s.res" % l, _camel_mat(hide_name, l)))
		var r := _mesh("camel_rider_%s_%s.res" % [who, l], _rider_mat(who))
		r.set_instance_shader_parameter("cloth", cloth)
		r.set_instance_shader_parameter("skin", rng.randf_range(0.8, 1.25))
		out.append(r); _riders.append(r)
	if who == "young":
		_near.append(_mesh("camel_rider_young_hair.res", _hair_mat()))
		_riders.append(_near[-1])

func _anim(dt: float, _lamps: float) -> void:
	_phase = fposmod(_phase + v * dt / STRIDE, 1.0)
	_walk = move_toward(_walk, smoothstep(0.0, 0.9, v), dt * 2.0)
	for mi: MeshInstance3D in [_near[0], _far[0]]:
		mi.set_instance_shader_parameter("phase", _phase)
		mi.set_instance_shader_parameter("walk", _walk)
	# الراكب بيتمايل مع كل خطوة
	var y := -0.07 * _walk
	var sway := sin(_phase * TAU * 2.0) * 0.022 * _walk
	for r in _riders:
		r.position = Vector3(0.0, y, -1.9 * sway)
		r.rotation = Vector3(sway, 0.0, sin(_phase * TAU) * 0.012 * _walk)
