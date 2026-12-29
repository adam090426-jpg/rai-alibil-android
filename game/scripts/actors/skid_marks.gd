class_name SkidMarks
extends MultiMeshInstance3D
## علامات عجل المركبة البيسوقها اللاعب لما تزحف أو تفرمل بقوة. رسمة واحدة، والقديمة بتتكتب فوقها.

const MAX := 180
const STEP := 0.4
const LIFE := 24.0                    # زي الشادر
var _i := 0
var _clock := 0.0
var _until := -1.0
var _last: Array[Vector3] = []
var _on := false
var _mat := ShaderMaterial.new()
var width := 0.17
var count := 0                        # للاختبار

func _init(w: float) -> void:
	width = w
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := PlaneMesh.new(); q.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = MAX
	for i in MAX: multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_mat.shader = load("res://shaders/skid_mark.gdshader")
	_mat.render_priority = 3                          # فوق شريط الطريق (2)
	material_override = _mat
	custom_aabb = AABB(Vector3(-1e4, -200, -1e4), Vector3(2e4, 600, 2e4))
	visible = false

## at: أماكن العجلات الورا على الأرض. k: القوة 0..1. tar: أسفلت
func feed(dt: float, at: Array[Vector3], k: float, tar: bool) -> void:
	_clock += dt
	if k < 0.12: _on = false
	else:
		if not _on or _last.size() != at.size(): _last = at.duplicate(); _on = true
		for j in at.size():
			var d := at[j] - _last[j]
			var l := d.length()
			if l < STEP: continue
			if l < 6.0: _add((at[j] + _last[j]) * 0.5, d / l, l, k, tar)
			_last[j] = at[j]
	visible = _clock < _until
	if visible:
		_mat.set_shader_parameter("clock", _clock)
		_mat.set_shader_parameter("dark", lerpf(0.25, 1.0, WorldClock.daylight))

func _add(p: Vector3, f: Vector3, l: float, k: float, tar: bool) -> void:
	var s := Vector3.UP.cross(f).normalized()
	multimesh.set_instance_transform(_i, Transform3D(Basis(s * width, Vector3.UP, f * (l + 0.06)), p + Vector3(0, 0.03, 0)))
	multimesh.set_instance_custom_data(_i, Color(_clock, k, 1.0 if tar else 0.0, 0))
	_i = (_i + 1) % MAX
	count += 1
	_until = _clock + LIFE
