class_name DayHeadlight
extends Node3D
## فانوس الموتر بالليل: نور على الأرض قدّام (بيتبع ارتفاعها) ووهج صغير في الفانوس والاستوب.
## رسمتين بس ومن غير أي ضوء حقيقي (الضوء الحقيقي بيخلي بلاطة الأرض كلها تتحسب بيهو).

const COLS := 3
const ROWS := 6
const NEAR := 1.3
const FAR := 21.0
const W0 := 0.7
const W1 := 5.2

var _patch := MeshInstance3D.new()
var _glow := MeshInstance3D.new()
var _pm := ShaderMaterial.new()
var _gm := ShaderMaterial.new()
var _pts := PackedVector2Array()
var _h := PackedFloat32Array()
var _odd := false

## wide: نص المسافة بين الفانوسين (العربية)، و 0 = فانوس واحد في النص
func _init(head: Vector3, tail: Vector3, wide := 0.0) -> void:
	_h.resize(COLS * ROWS)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ROWS:
		var v := float(j) / (ROWS - 1)
		for i in COLS:
			var u := float(i) / (COLS - 1)
			var p := Vector2((u * 2.0 - 1.0) * lerpf(W0, W1, v), lerpf(NEAR, FAR, v * v * 0.5 + v * 0.5))
			_pts.append(p)
			st.set_uv(Vector2(u, (p.y - NEAR) / (FAR - NEAR))); st.set_uv2(Vector2(j * COLS + i, 0)); st.add_vertex(Vector3(p.x, 0, p.y))
	for j in ROWS - 1:
		for i in COLS - 1:
			var a := j * COLS + i
			for k: int in [a, a + 1, a + COLS, a + 1, a + COLS + 1, a + COLS]: st.add_index(k)
	_patch.mesh = st.commit()
	_pm.shader = load("res://shaders/day_headlight.gdshader")
	_pm.set_shader_parameter("ground_tex", load("res://assets/textures/detail_ground.png"))
	_pm.render_priority = 3
	_patch.material_override = _pm
	_patch.custom_aabb = AABB(Vector3(-W1, -6, 0), Vector3(W1 * 2.0, 12, FAR))
	_patch.top_level = true
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var all := []
	for x: float in ([0.0] if wide == 0.0 else [wide, -wide]):
		all.append([head + Vector3(x, 0, 0), 0.42, 1.0, Color(1.0, 0.86, 0.58)]); all.append([tail + Vector3(x, 0, 0), 0.26, -1.0, Color(1.0, 0.09, 0.03)])
	for q: Array in all:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_color(q[3]); st.set_uv(c); st.set_uv2(Vector2(q[1], q[2])); st.add_vertex(q[0])
	_glow.mesh = st.commit()
	_gm.shader = load("res://shaders/day_glow.gdshader")
	_gm.render_priority = 4
	_glow.material_override = _gm
	_glow.extra_cull_margin = 0.6
	for m: MeshInstance3D in [_patch, _glow]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	visible = false

func off() -> void: visible = false

## كل فريم والراعي راكب. ارتفاعات الأرض بتتقرا فريم وفريم (المسافة صغيرة)
func step(pos: Vector3, yaw: float, brake: float) -> void:
	var k := smoothstep(0.3, 0.65, WorldClock.lamps)
	var was := visible
	visible = k > 0.0
	if not visible: return
	var b := Basis(Vector3.UP, yaw)
	_patch.global_transform = Transform3D(b, pos)
	_odd = not _odd
	if _odd or not was:
		for i in _pts.size():
			var x := pos.x + b.x.x * _pts[i].x + b.z.x * _pts[i].y
			var z := pos.z + b.x.z * _pts[i].x + b.z.z * _pts[i].y
			_h[i] = WorldData.get_height(x, z) - pos.y
		_pm.set_shader_parameter("h", _h)
	_pm.set_shader_parameter("power", k)
	_gm.set_shader_parameter("power", k)
	_gm.set_shader_parameter("brake", brake)
