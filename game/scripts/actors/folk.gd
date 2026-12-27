class_name Folk
extends Node3D
## الشخصيات المعروفة (data/people.json) واقفين في أماكنهم. حسابهم مرة في كم فريم، وبيظهرو بس لما اللاعب يكون قريب.
## model = مجسم كامل بحركة من folk_model.gd (بيتحمّل لما اللاعب يقرّب، وبيتفضّى لما يبعد). body = مجسم بسيط من world/people.gd للبعيد (اختياري).

const NEAR := 3.2                       # من هنا ممكن تتكلم
const SHOW := 130.0
const DROP := 260.0
const FINE := 45.0                      # أبعد من كده البسيط بيكفي (لو عندو)
const LOOK := 7.0                       # من هنا بيلفّ عليك

class One:
	var id := ""
	var p: Dictionary
	var at: Vector2
	var yaw := 0.0
	var node: Node3D
	var model: FolkModel
	var plain: Node3D
	var greeted := false
	var spot: Vector2                      # مكانو عند أهلو
	var free := false                      # Buddy بيحركو
	var col: Collision.Col

var main: Node
var all: Array[One] = []
var _t := 0.0

func setup(m: Node) -> void:
	main = m
	for id: String in Talk.people():
		var o := One.new()
		o.id = id; o.p = Talk.people()[id]
		var home := {}
		for c: Dictionary in WorldData.camps: if c.get("home", false): home = c
		if o.p["camp"] != "home" or home.is_empty(): continue
		var c := Vector2(home["x"], home["z"])
		o.at = c + Vector2(o.p["at"][0], o.p["at"][1])
		var look := c + Vector2(o.p["look_at"][0], o.p["look_at"][1]) - o.at
		o.yaw = atan2(look.x, look.y)
		o.spot = o.at
		o.node = Node3D.new()
		add_child(o.node)
		o.node.position = Vector3(o.at.x, WorldData.get_height(o.at.x, o.at.y), o.at.y)
		o.node.rotation.y = o.yaw
		if o.p.has("body"): _body(o)
		Collision.add_circle(o.at.x, o.at.y, 0.35)
		o.col = Collision.grid[Vector2i(floori(o.at.x / Collision.CG), floori(o.at.y / Collision.CG))][-1]
		all.append(o)
	tick(true)

func _body(o: One) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = People.mesh(o.p["body"])
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)))
	mm.set_instance_color(0, People.paint(Color(str(o.p["color"])), People.FIRE))          # FIRE = موجود دايماً، ونور النار على وشو بالليل
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = People.mat()
	mi.custom_aabb = AABB(Vector3(-0.8, 0, -0.8), Vector3(1.6, 2.0, 1.6))
	o.node.add_child(mi)
	o.plain = mi
	if o.p.get("mat", false):
		var k := MeshKit.new(5)
		k.box(Vector3(2.3, 0.03, 1.7), Color("b89a5e"), MeshKit.T(Vector3(0, 0.02, 0.1)))
		for x: float in [-0.95, -0.55, 0.55, 0.95]: k.box(Vector3(0.1, 0.034, 1.7), Color("9a3f2c"), MeshKit.T(Vector3(x, 0.021, 0.1)))
		var rug := MeshInstance3D.new()
		rug.mesh = k.commit()
		rug.material_override = Looks.surface(Color.WHITE, 0.4, 0.4, 0.0)
		o.node.add_child(rug)

## في مكانو هسه؟
func here(o: One) -> bool: return o.free or WorldClock.hour >= float(o.p["hours"][0]) and WorldClock.hour < float(o.p["hours"][1])

func find(id: String) -> One:
	for o in all: if o.id == id: return o
	return null

## أقرب شخص تقدر تكلمو من p، أو null
func near(p: Vector2, r := NEAR) -> One:
	var best: One = null
	for o in all:
		var q := o.at.distance_to(p)
		if q < r and here(o) and (not o.free or main.life.buddy.can_talk()): r = q; best = o
	return best

func _process(dt: float) -> void:
	if main == null: return
	_t -= dt
	if _t <= 0.0: _t = 0.3; tick()
	if main.hud.started and main.hud.life: main.life.buddy.step(dt)
	for o in all:
		if o.free or o.model == null or not o.node.visible: continue
		var to := Vector2(main.player.pos.x, main.player.pos.z) - o.at
		var close: bool = to.length() < LOOK and main.hud.started
		if not o.model.visible: continue
		if o.model.sits:
			o.model.look.want = wrapf(atan2(to.x, to.y) - o.yaw, -PI, PI) if close else 0.0
			if absf(o.model.look.want) > 2.2: o.model.look.want = 0.0           # وراها: ما بتلفّ رقبتها
			o.model.look.step(dt)
		else: o.node.rotation.y = rotate_toward(o.node.rotation.y, atan2(to.x, to.y) if close else o.yaw, dt * 2.6)
		o.model.talk(main.life.talk.who == o.id)
		if close and not o.greeted: o.greeted = true; o.model.greet()
		elif to.length() > 25.0: o.greeted = false
		o.model.animate(dt, 0.0)

func tick(now := false) -> void:
	var p := Vector2(main.player.pos.x, main.player.pos.z)
	for o in all:
		var far := o.at.distance_to(p)
		var on := here(o)
		o.col.roof = not on or o.free                     # roof = بتمشي تحتو: في الليل ما في زول
		o.node.visible = on and far < SHOW
		if not o.p.has("model"): continue
		if o.model and far > DROP: o.model.queue_free(); o.model = null
		elif o.model == null and far < SHOW + 60.0 and _ready_glb(FolkModel.GLBS[o.p["model"]], now):
			o.model = FolkModel.new(o.p["model"])
			o.model.scale = Vector3.ONE * float(o.p.get("scale", 1.0))
			o.node.add_child(o.model)
			if o.p.get("mat", false): o.model.position.y = 0.035          # فوق البرش
		if o.model: o.model.visible = o.plain == null or far < FINE
		if o.plain: o.plain.visible = o.model == null or not o.model.visible

## التحميل في خيط تاني عشان اللعبة ما تقيف. now = ورا شاشة التحميل
func _ready_glb(path: String, now: bool) -> bool:
	if now or ResourceLoader.has_cached(path): return true
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_LOADED: ResourceLoader.load_threaded_get(path); return true
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE: ResourceLoader.load_threaded_request(path)
	return false
