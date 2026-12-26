class_name HerdWater
extends RefCounted
## سقي الإبل من الحفير: كل جمل ليهو مكان على حافة الموية، بيمشي ليهو عدل، وينزّل راسو DRINK ثانية.
## البيتحرّكو بيهو: Herd.update. والمين والمتين: core/herd_book.gd (can_water)

const DRINK := 9.0
const GIVE_UP := 45.0
const APART := 3.0                    # بين الجمل والتاني على الحافة
const FEET := 1.35                    # مركز الجمل برّه الموية

class Member:
	var c: Camel
	var spot := Vector2.ZERO
	var t := 0.0
	var stuck := 0.0
	var at_water := false

var members: Array[Member] = []
var done: Array[Camel] = []           # خلصو: Herd بيشيلهم
var _o := Vector2.ZERO

func _init(list: Array[Camel], o: Vector2, r: float) -> void:
	_o = o
	var byang := []
	for c in list: byang.append([(Vector2(c.position.x, c.position.z) - o).angle(), c])
	byang.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# كل واحد أقرب حتة ليهو، وبنبعّدهم من بعض من غير ما يعدّو من قدام بعض
	var ring := r + FEET
	var gap := APART / ring
	var n := byang.size()
	for it in 40:
		var moved := false
		for i in n - 1:
			var d: float = byang[i + 1][0] - byang[i][0]
			if d < gap - 0.001: byang[i][0] -= (gap - d) * 0.5; byang[i + 1][0] += (gap - d) * 0.5; moved = true
		if n > 1:
			var d: float = byang[0][0] + TAU - byang[n - 1][0]
			if d < gap - 0.001: byang[n - 1][0] -= (gap - d) * 0.5; byang[0][0] += (gap - d) * 0.5; moved = true
		if not moved: break
	for e: Array in byang:
		var m := Member.new()
		m.c = e[1]
		m.spot = o + Vector2.from_angle(e[0]) * ring
		members.append(m)

func of(c: Camel) -> Member:
	for m in members: if m.c == c: return m
	return null
func has(c: Camel) -> bool: return of(c) != null
func remove(c: Camel) -> void: members.erase(of(c))

func step(m: Member, dt: float) -> float:
	var c := m.c
	c.want_lie = false
	m.t += dt
	if m.at_water:
		c.want_graze = true
		var a := _o - Vector2(c.position.x, c.position.z)
		c.rotation.y += clampf(angle_difference(c.rotation.y, atan2(a.x, a.y)), -1.4 * dt, 1.4 * dt)
		if m.t > DRINK: c.want_graze = false; done.append(c)
		return 0.0
	c.want_graze = false
	if c.lie > 0.0 or c.graze > 0.3: return 0.0
	var at := Vector2(c.position.x, c.position.z)
	var to := m.spot - at
	var d := to.length()
	if d < 0.35 or (m.stuck > 2.0 and d < 3.0): m.at_water = true; m.t = 0.0; return 0.0
	if m.t > GIVE_UP or m.stuck > 6.0: done.append(c); m.t = -1.0; return 0.0             # t سالب = ما شرب
	var v := clampf(d * 0.6, 0.7, 2.6)
	var dir := to / d
	var p := Collision.collide(Vector3(at.x + dir.x * v * dt, 0, at.y + dir.y * v * dt), 0.9)
	m.stuck = m.stuck + dt if (Vector2(p.x, p.z) - at).dot(dir) < v * dt * 0.35 else maxf(0.0, m.stuck - dt)
	c.position.x = p.x; c.position.z = p.z
	c.rotation.y += clampf(angle_difference(c.rotation.y, atan2(dir.x, dir.y)), -2.4 * dt, 2.4 * dt)
	return v
