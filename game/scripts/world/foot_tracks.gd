class_name FootTracks
extends MultiMeshInstance3D
## أثر الجمل في الأرض: بنختّ القريب من اللاعب بس (أمر رسم واحد)

const COUNT := 110
const REACH := 40.0
var _at := Vector2.INF
var _n := -1

func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := PlaneMesh.new()
	q.size = Vector2(0.46, 0.50)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _print()
	m.albedo_color = Color(0.17, 0.10, 0.06, 0.92)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	q.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = q
	multimesh.instance_count = COUNT
	multimesh.visible_instance_count = 0

func clear() -> void: multimesh.visible_instance_count = 0; _at = Vector2.INF; visible = false

func show_near(p: PackedVector2Array, me: Vector2) -> void:
	if _at != Vector2.INF and _at.distance_to(me) < 4.0 and _n == p.size(): return
	_at = me; _n = p.size(); visible = true
	global_transform = Transform3D(Basis.IDENTITY, Vector3(me.x, 0, me.y))
	var k := 0
	for i in p.size() - 1:
		if k >= COUNT: break
		if absf(p[i].x - me.x) > REACH or absf(p[i].y - me.y) > REACH: continue
		var dir := (p[i + 1] - p[i]).normalized()
		var q := p[i] + dir.orthogonal() * (0.24 if i % 2 else -0.24)
		if Collision.collide(Vector3(q.x, 0, q.y), 0.15).distance_squared_to(Vector3(q.x, 0, q.y)) > 0.0001: continue
		# على ميل الأرض
		var h: float = WorldData.get_height(q.x, q.y)
		var up := Vector3(h - WorldData.get_height(q.x + 0.5, q.y), 0.5, h - WorldData.get_height(q.x, q.y + 0.5)).normalized()
		var f := Vector3(dir.x, 0, dir.y)
		var b := Basis(up.cross(f).normalized(), up, f)
		b.z = b.x.cross(up).normalized()
		multimesh.set_instance_transform(k, Transform3D(b, Vector3(q.x - me.x, h + 0.035, q.y - me.y)))
		k += 1
	multimesh.visible_instance_count = k
	custom_aabb = AABB(Vector3(-REACH, -200, -REACH), Vector3(REACH * 2.0, 1200, REACH * 2.0))

## خف الجمل: بيضاوي عريض، وقدامو ضفرين
static func _print() -> ImageTexture:
	var n := 48
	var im := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for x in n:
		for y in n:
			var u := (x + 0.5) / n * 2.0 - 1.0
			var v := (y + 0.5) / n * 2.0 - 1.0
			var pad := 1.0 - smoothstep(0.72, 0.95, Vector2(u / 0.88, (v + 0.10) / 0.86).length())
			var split := smoothstep(0.02, 0.13, absf(u)) if v > 0.05 else 1.0
			var toe := maxf(1.0 - smoothstep(0.6, 1.0, Vector2((absf(u) - 0.34) / 0.30, (v - 0.62) / 0.34).length()), 0.0)
			im.set_pixel(x, y, Color(1, 1, 1, maxf(pad * split * (0.72 + 0.28 * absf(u)), toe)))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)
