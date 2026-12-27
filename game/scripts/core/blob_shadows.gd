class_name BlobShadows
extends Node3D
## ظل دائري رخيص تحت الراعي والإبل والغنم في المستوى الخفيف (ظل الشمس مقفول).
## عُقد عادية مش MultiMesh: تحديث الـ MultiMesh كل فريم كلّف 1.5 ms (رفع بيانات لكرت الشاشة)، ودي ما بتكلّف شي يُذكر.

const MAX := 16
const RANGE := 35.0
const MAN := Vector2(1.5, 1.5)
const GOAT := Vector2(1.2, 2.0)
const CAMEL := Vector2(2.4, 4.2)
const MOTO := Vector2(1.1, 2.7)
const CAR := Vector2(2.6, 6.2)

var player: Player
var herd: Herd
var traffic: Traffic
var _pool: Array[MeshInstance3D] = []
var _near: Array[Node3D] = []
var _t := 0.0
var _mat: StandardMaterial3D

func _init(p: Player, h: Herd, t: Traffic) -> void:
	player = p; herd = h; traffic = t
	process_priority = 10                          # بعد ما اللاعب والقطيع يتحرّكو
	var pm := PlaneMesh.new(); pm.size = Vector2(1, 1)
	_mat = _material()
	pm.material = _mat
	for i in MAX:
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_pool.append(mi)

func _material() -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
			img.set_pixel(x, y, Color(1, 1, 1, 0.65 * (1.0 - smoothstep(0.15, 1.0, r))))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color("2a1206")
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.render_priority = 2                          # فوق شريط الطريق
	return m

## بالليل والغيم الظل أخف وأغمق لون (ما فيهو إضاءة، فالبني كان بيبان منوّر)
func _tint() -> void:
	var c := Color("020409").lerp(Color("2a1206"), WorldClock.daylight)
	c.a = lerpf(0.75, 1.0, WorldClock.daylight) * (1.0 - 0.55 * maxf(WorldClock.clouds, WorldClock.dust))
	if not c.is_equal_approx(_mat.albedo_color): _mat.albedo_color = c

## أقرب الحيوانات بس، والبحث عنها مرتين في الثانية
func _find() -> void:
	var c := player.human.position
	var all: Array[Node3D] = []
	for cm in herd.camels: all.append(cm)
	for f in player.fleet: all.append(f)
	all.append_array(traffic.bikes)
	for g in herd.goats: all.append(g["node"])
	_near = all.filter(func(n: Node3D) -> bool: return absf(n.position.x - c.x) < RANGE and absf(n.position.z - c.z) < RANGE)
	_near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.distance_squared_to(c) < b.position.distance_squared_to(c))
	if _near.size() > MAX - 1: _near.resize(MAX - 1)

func _process(dt: float) -> void:
	if not visible or player == null or player.human == null: return
	_t -= dt
	if _t <= 0.0: _t = 0.5; _find(); _tint()
	_put(_pool[0], player.human, MAN)
	_pool[0].visible = player.ride == null and not player.on_moto
	for i in MAX - 1:
		var mi := _pool[i + 1]
		mi.visible = i < _near.size() and is_instance_valid(_near[i]) and _near[i].visible
		if mi.visible: _put(mi, _near[i], CAMEL * _near[i].scale.x if _near[i] is Camel or _near[i] is TrafficCamel else (Vector2(_near[i].wide * 2.7, _near[i].half_len * 2.5) if _near[i] is TrafficCar else CAR if _near[i] is Car else (MOTO if _near[i] is Motorbike or _near[i] is TrafficBike else GOAT)))

## على الأرض نفسها وبميلها (لو الراعي ناطّي الظل بيفضل تحت)
func _put(mi: MeshInstance3D, o: Node3D, sz: Vector2) -> void:
	var p := o.position
	var h: float = WorldData.get_height(p.x, p.z)
	var up := Vector3(h - WorldData.get_height(p.x + 1.0, p.z), 1.0, h - WorldData.get_height(p.x, p.z + 1.0)).normalized()
	var x := up.cross(Vector3(o.basis.z.x, 0, o.basis.z.z)).normalized()
	mi.transform = Transform3D(Basis(x * sz.x, up, x.cross(up) * sz.y), Vector3(p.x, h, p.z) + up * 0.16)
