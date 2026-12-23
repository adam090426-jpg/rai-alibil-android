class_name Herd
extends Node3D
## كل الحيوانات: إبل الفرقان (فيها إبل الراعي) وغنم الحِلَل. كل حيوان بيتجول حول «بيته».
## لاحقاً: هنا بنضيف الجوع والعطش والمرض والولادة وعدّ القطيع.

var camels: Array[Camel] = []
var goats: Array = []   # [{node, home, range, speed, wait, target, bob}]
var R := RandomNumberGenerator.new()

func rr(a: float, b: float) -> float: return R.randf_range(a, b)

func spawn() -> void:
	R.seed = 99
	var W = WorldData
	# الجمل القديم (Poly by Google) احتياط بس: لو ملف البشاري مافي، أو --oldcamels للمقارنة
	var old := not BishariCamel.available() or DebugShot.args.has("oldcamels")
	for c in W.camps:
		var pen: Dictionary = c["pen"]
		var n: int = c.get("camels", 5) if old else 0
		for i in n:
			var cm := Camel.new(R.randi())
			var s := rr(0.9, 1.1)
			cm.scale = Vector3(s, s, s)
			cm.position = Vector3(pen["x"] + rr(-8, 8), 0, pen["z"] + rr(-8, 8))
			cm.rotation.y = R.randf() * TAU
			cm.home = Vector3(pen["x"], 0, pen["z"])
			cm.range_r = pen["r"]
			cm.speed = rr(1.0, 1.45)          # مشي هادئ في المرعى (~1.25 م/ث)
			cm.wait = rr(0, 5)
			cm.bob = R.randf() * 6
			cm.owner_id = "player" if c.get("home", false) else "camp"
			add_child(cm)
			camels.append(cm)
	# الغنم
	var gm := Props.goat()
	var mats: Array = []
	for hex in ["f2ece0", "2a2420", "8a5a36", "d8c8a8"]:
		mats.append(Looks.surface(Color(hex), 0.7, 0.0, 0.0))
	var homes: Array = []
	for v in W.villages: homes.append([v["x"], v["z"], float(v["r"]) * 0.6, 6])
	for c in W.camps: homes.append([c["x"], c["z"], 16.0, c.get("goats", 8)])
	# غنم في كم حوش في الحي الأول (بتتجول جوه الحوش)
	for j in [3, 41, 97, 160, 222]:
		if j >= W.plot_count: continue
		homes.append([W.plots[j * 6], W.plots[j * 6 + 1], 5.0, 3])
	for h in homes:
		for i in int(h[3]):
			var mi := MeshInstance3D.new()
			mi.mesh = gm
			mi.material_override = mats[R.randi() % mats.size()]
			mi.position = Vector3(h[0] + rr(-h[2], h[2]) * 0.7, 0, h[1] + rr(-h[2], h[2]) * 0.7)
			add_child(mi)
			goats.append({"node": mi, "home": Vector3(h[0], 0, h[1]), "range": h[2], "speed": rr(1.2, 2), "wait": rr(0, 4), "target": null, "bob": R.randf() * 6})

	_spawn_bishari(old)

## كل إبل اللعبة بشارية (العدد من world.json: camels + bishari). ليها عشوائية براها عشان أماكن الباقين ما تتغيّر.
## إبل الراعي بتمشي على الألوان بالترتيب عشان يكون فيها تنوّع أكيد؛ وفي كل فريق حوار واحد.
func _spawn_bishari(old: bool) -> void:
	if not BishariCamel.available() or DebugShot.args.has("nobishari"): return   # --nobishari لقياس الأداء
	var B := RandomNumberGenerator.new()
	B.seed = 2412
	var camp_i := 0
	for c in WorldData.camps:
		var pen: Dictionary = c["pen"]
		var n: int = int(c.get("bishari", 0)) + (0 if old else int(c.get("camels", 0)))
		for i in n:
			var calf := i == n - 1 and n > 2
			var number := camp_i * 100 + i
			var hide: String = BishariCamel.HIDES[(camp_i * 3 + i * (3 if camp_i else 1)) % BishariCamel.HIDES.size()]
			var cm := BishariCamel.new(number, hide, "Calf" if calf else "")
			cm.scale = Vector3.ONE * cm.size_k
			var a := B.randf() * TAU
			var d := B.randf_range(4.0, 10.0)
			cm.position = Vector3(pen["x"] + cos(a) * d, 0, pen["z"] + sin(a) * d)
			cm.rotation.y = B.randf() * TAU
			cm.home = Vector3(pen["x"], 0, pen["z"])
			cm.range_r = pen["r"]
			cm.speed = B.randf_range(0.8, 1.0) if calf else B.randf_range(1.0, 1.45)
			cm.wait = B.randf_range(0, 5)
			cm.owner_id = "player" if c.get("home", false) else "camp"
			add_child(cm)
			camels.append(cm)
		camp_i += 1

func player_camels() -> int:
	var n := 0
	for c in camels: if c.owner_id == "player": n += 1
	return n

func nearest_camel(p: Vector3, max_d: float) -> Camel:
	var best: Camel = null
	var bd := max_d
	for c in camels:
		if not c.rideable: continue
		var d := Vector2(c.position.x - p.x, c.position.z - p.z).length()
		if d < bd: bd = d; best = c
	return best

## الجمل البشاري بيبعد بالراحة لو قرّب شديد من جمل تاني (عشان ما يدخلو في بعض)
func _keep_apart(c: Camel, dt: float) -> void:
	for o in camels:
		if o == c: continue
		var dx := c.position.x - o.position.x
		var dz := c.position.z - o.position.z
		var d2 := dx * dx + dz * dz
		if d2 > 6.25: continue
		var d := maxf(sqrt(d2), 0.05)
		var push := (2.5 - d) * minf(1.0, dt * 1.5)
		c.position.x += dx / d * push
		c.position.z += dz / d * push

## خطوة تجوال واحدة للجمل؛ يرجّع true لو ماشي
func _wander(c: Camel, dt: float) -> bool:
	if c.wait > 0:
		c.wait -= dt
		return false
	if c.target == null:
		var ang := R.randf() * TAU
		var d := R.randf() * c.range_r
		c.target = Vector3(c.home.x + cos(ang) * d, 0, c.home.z + sin(ang) * d)
	var tg: Vector3 = c.target
	var dx := tg.x - c.position.x
	var dz := tg.z - c.position.z
	var d := sqrt(dx * dx + dz * dz)
	if d < 0.5:
		c.target = null
		c.wait = rr(2, 8)
		return false
	c.position.x += dx / d * c.speed * dt
	c.position.z += dz / d * c.speed * dt
	c.rotation.y += angle_difference(c.rotation.y, atan2(dx, dz)) * minf(1, dt * 3)
	c.bob += dt * c.speed * 4
	return true

func update(dt: float, px: float, pz: float) -> void:
	var W = WorldData
	for c in camels:
		if c.ridden: continue
		if absf(c.position.x - px) > 200 or absf(c.position.z - pz) > 200: continue
		var moving := _wander(c, dt)
		if c is BishariCamel: _keep_apart(c, dt)
		# البعيد بنحرّك عضامو كل كم فريم (العين ما بتفرق، والتلفون بيرتاح)
		c.lag += dt
		c.skip -= 1
		if c.skip <= 0:
			var far := maxf(absf(c.position.x - px), absf(c.position.z - pz))
			c.skip = 1 if far < 18.0 else (3 if far < 60.0 else 6)
			c.step(c.lag, c.speed if moving else 0.0)
			c.lag = 0.0
		c.position.y = W.get_height(c.position.x, c.position.z)
	for g in goats:
		var n: Node3D = g["node"]
		if absf(n.position.x - px) > 200 or absf(n.position.z - pz) > 200: continue
		var moving := _wander_goat(n, g, dt)
		n.position.y = W.get_height(n.position.x, n.position.z) + (absf(sin(g["bob"])) * 0.06 if moving else 0.0)

func _wander_goat(n: Node3D, g: Dictionary, dt: float) -> bool:
	if g["wait"] > 0:
		g["wait"] -= dt
		return false
	if g["target"] == null:
		var ang := R.randf() * TAU
		var d := R.randf() * float(g["range"])
		var h: Vector3 = g["home"]
		g["target"] = Vector3(h.x + cos(ang) * d, 0, h.z + sin(ang) * d)
	var tg: Vector3 = g["target"]
	var dx := tg.x - n.position.x
	var dz := tg.z - n.position.z
	var d := sqrt(dx * dx + dz * dz)
	if d < 0.5:
		g["target"] = null
		g["wait"] = rr(2, 8)
		return false
	var sp: float = g["speed"]
	n.position.x += dx / d * sp * dt
	n.position.z += dz / d * sp * dt
	n.rotation.y += angle_difference(n.rotation.y, atan2(dx, dz)) * minf(1, dt * 3)
	g["bob"] += dt * sp * 4
	return true
