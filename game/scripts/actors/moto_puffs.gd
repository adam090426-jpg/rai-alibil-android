class_name MotoPuffs
extends MeshInstance3D
## ذيل نفخات (غبار العجلة أو دخان العادم). الحساب كلو في moto_puff.gdshader، هنا بنسجّل مكان الموتر بس.

const STEP := 0.15
const N := 9
var hist := PackedVector4Array()
var _since := 0.0
var _clock := 0.0
var mat := ShaderMaterial.new()

func _init(count: int, params: Dictionary) -> void:
	hist.resize(N)
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var R := RandomNumberGenerator.new(); R.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var u2 := Vector2(float(i) / count, R.randf())
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(c); st.set_uv2(u2); st.add_vertex(Vector3(c.x, c.y, 0))
	mesh = st.commit()
	custom_aabb = AABB(Vector3(-45, -8, -45), Vector3(90, 20, 90))
	mat.shader = load("res://shaders/moto_puff.gdshader")
	mat.render_priority = 3
	for k: String in params: mat.set_shader_parameter(k, params[k])
	material_override = mat
	visible = false

func reset(p: Vector3) -> void:
	for i in N: hist[i] = Vector4(p.x, p.y, p.z, 0)
	visible = false

## p: مكان الطلوع هسه. k: القوة 0..1
func feed(dt: float, p: Vector3, k: float) -> void:
	_clock = fmod(_clock + dt, 600.0)
	_since += dt
	hist[0] = Vector4(p.x, p.y, p.z, k)
	if _since >= STEP:
		_since = fmod(_since, STEP)
		for i in range(N - 1, 1, -1): hist[i] = hist[i - 1]
		hist[1] = hist[0]
	var any := false
	for h in hist: if h.w > 0.01: any = true; break
	visible = any
	if not any: return
	global_position = p
	mat.set_shader_parameter("hist", hist)
	mat.set_shader_parameter("since", _since)
	mat.set_shader_parameter("clock", _clock)
	mat.set_shader_parameter("air", DaySky.air)
