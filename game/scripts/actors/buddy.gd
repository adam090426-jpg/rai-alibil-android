class_name Buddy
extends RefCounted
## بشير بعد ما تعلّم: يمشي معاك، أو يحرس الإبل في مكان، أو يسوقها لأهلك. الأوامر من الحوار (data/people.json: "do").
## راجل: بيمشي على نفس دربك. راكب جمل: بيركب أقرب جمل من إبلك (Herd.boy). موتر أو عربية: بيركب معاك لو في محل.
## الحالة في life.buddy = {mode, x, z, ry, day, ids}:
##   home عند أهلو (folk.gd بيحركو) • with معاك • guard واقف في مكان • going راجع البيت (ids = الإبل السايقها)
## المغرب: لو هو حارس وانت بعيد، بيسوق الإبل المعاهو لأهلك براهو.

const ID := "bashir"
const MODES := ["home", "with", "guard", "going"]
const GAP := 2.3                        # وراك وانت ماشي
const GO := 3.3                         # من هنا يتحرك تاني
const TOP := 12.5                       # م/ث (اللاعب بيجري 11.5)
const BOARD := 7.0
const LEAVE := 45.0                     # سقت وخليتو: بيستناك مكانو
const LAG := 90.0                       # اتأخر: بيجي من وراك برّه الشاشة
const CAMEL := 40.0
const AROUND := 45.0                    # الإبل المعاهو
const FAR := 400.0

var life: Living
var up := ""                            # "" راجل • "veh" • "camel"
var veh: Motorbike
var cm: Camel
var at := Vector2.ZERO
var ry := 0.0
var v := 0.0
var _mode := "home"
var _fresh := false
var _me := Vector2.INF
var _way: Array[Vector2] = []           # الدرب الباقي لحدّك
var _stuck := 0.0
var _see_t := 0.0
var _open := false                      # الخط بيني وبينك فاضي
var _pick: Camel                        # الجمل الماشي يركبو
var _pick_t := 0.0
var _from := Vector3.ZERO               # بداية النطّة
var _hop := 1.0
var _last := -1                         # الجمل الركبتو انت آخر مرة
var _t := 0.0
var _foot := FootWay.new()               # الدرب بين الحيطان
var _far := PackedVector2Array()         # الشوارع لحدي البيت
var _far_i := 0
var _tries := 0
var _ask := 0.0
var _marks := {}

func _init(l: Living) -> void: life = l

static func fix(raw: Variant) -> Dictionary:
	var s := SaveGame._dict(raw)
	var m := SaveGame._str(s.get("mode"))
	for k: String in ["x", "z", "ry", "day"]: if not SaveGame._is_num(s.get(k)): m = ""
	if not m in MODES or m == "home": return {"mode": "home", "x": 0.0, "z": 0.0, "ry": 0.0, "day": 0, "ids": []}
	var ids := []
	if s.get("ids") is Array: for e: Variant in s["ids"]: if SaveGame._is_num(e) and ids.size() < 40: ids.append(int(e))
	var p := WorldData.clamp_play(Vector3(float(s["x"]), 0, float(s["z"])))
	return {"mode": m, "x": p.x, "z": p.z, "ry": wrapf(float(s["ry"]), -PI, PI), "day": int(clampf(float(s["day"]), 0.0, 1e7)), "ids": ids}

func st() -> Dictionary: return life.d()["buddy"]
func mode() -> String: return st()["mode"]
func one() -> Folk.One: return life.main.folk.find(ID) if life.main and life.main.get("folk") else null
func herd() -> Herd: return life.main.herd
func pl() -> Player: return life.main.player
## واقف معاك على رجليهو، ممكن تكلمو
func can_talk() -> bool: return _mode in ["with", "guard"] and up == ""

func _save(m: String, ids := []) -> void:
	life.d()["buddy"] = {"mode": m, "x": snappedf(at.x, 0.01), "z": snappedf(at.y, 0.01), "ry": snappedf(ry, 0.001), "day": Living.today(), "ids": ids}
	_mode = m

# ------------------------------------------------------------------ الأوامر
func order(what: String) -> void:
	var o := one()
	if o == null: return
	if _mode == "home": at = o.at; ry = o.node.rotation.y
	match what:
		"follow": _way.clear(); _me = life._here(); _save("with")
		"guard":
			if herd().drive and life._here().distance_to(at) < AROUND: life.book.stop_drive()
			_stay()
		"home": _leave(camels())
	_free(true)

func _stay() -> void:
	_drop_ride(); v = 0.0; _way.clear()
	_save("guard")

## الإبل الواقفة معاهو برّه المراح
func camels() -> Array[Camel]:
	var out: Array[Camel] = []
	for c in life.book.mine():
		if not c.ridden and not life.book.at_home(c) and not life.book.stray.is_lost(c) and Vector2(c.position.x, c.position.z).distance_to(at) < AROUND: out.append(c)
	return out

func _leave(list: Array[Camel]) -> void:
	_drop_ride()
	if herd().drive:
		for c in list: if herd().drive.has(c): herd().drive.remove(c)
	_t = 0.0; _stuck = 0.0; _tries = 0; _ask = 0.0; _way.clear(); _foot.stop(); _far.clear()
	_save("going", list.map(func(c: Camel) -> int: return c.uid))
	if not list.is_empty() and not _by_home(at): herd().start_boy(list, at)

func _by_home(p: Vector2) -> bool: return one().spot.distance_to(p) < 60.0

## وصل: الإبل في المراح وهو في مكانو
func _done() -> void:
	herd().end_boy()
	for id: int in st()["ids"]:
		var c := life.book.find(id)
		if c and not c.ridden and not life.book.at_home(c): herd().go_home(c)
	_reset()

func _reset() -> void:
	_foot.stop(); _far.clear()
	_drop_ride()
	_save("home")
	_free(false)

func _free(on: bool) -> void:
	var o := one()
	if o == null: return
	o.free = on
	if not on: at = o.spot; ry = o.yaw; o.node.rotation = Vector3(0, ry, 0)
	else: o.node.rotation = Vector3(0, ry, 0)
	o.at = at
	if up == "": o.node.position = Vector3(at.x, WorldData.get_height(at.x, at.y), at.y)

## بعد رجوع حفظة أو رحلة جديدة
func sync() -> void:
	if one() == null: return
	_drop_ride(); _foot.stop(); _far.clear()
	herd().end_boy()
	var s := st()
	_mode = s["mode"]; v = 0.0; _way.clear(); _me = Vector2.INF; _hop = 1.0; _pick = null; _last = -1
	if _mode == "home": _free(false); return
	at = Vector2(s["x"], s["z"]); ry = s["ry"]
	_fresh = _mode == "with"
	_free(true)
	if _mode == "going": _done()

# ------------------------------------------------------------------ كل فريم (folk.gd)
func step(dt: float) -> void:
	var o := one()
	if o == null: return
	if mode() != _mode: sync()
	if _mode == "home": return
	if life.talk.who == ID: _still(o, dt); return
	_hop = minf(1.0, _hop + dt / 0.5)
	match _mode:
		"with": _with(dt)
		"guard": _guard()
		"going": _going(dt)
	if _mode == "home": return
	o.at = at
	_pose(o, dt)

func _with(dt: float) -> void:
	var p := pl()
	var me := life._here()
	if p.ride: _last = p.ride.uid
	if life.d().get("hint_buddy") != true and up == "": life.d()["hint_buddy"] = true; life.main.hud._say("عشان تكلم بشير: قرّب منو، أو ضغطة طويلة", "", "talk")
	if _fresh or (_me != Vector2.INF and me.distance_to(_me) > 40.0): _arrive(me)
	_fresh = false
	_me = me
	_track(me)
	# نزلت: ينزل معاك
	if up == "veh" and (not p.on_moto or p.veh != veh): _get_off(Vector2(veh.position.x, veh.position.z), veh.heading(), 1.6 if veh is Car else 1.0)
	elif up == "camel":
		if not is_instance_valid(cm) or herd().boy_up != cm: _drop_ride()
		elif p.ride == null and (p.on_moto or at.distance_to(me) < 12.0): _get_off(Vector2(cm.position.x, cm.position.z), cm.rotation.y, 1.8)
		elif herd().boy_lost or at.distance_to(me) > LAG * 1.6 and not _seen(at): _behind(me)
	if up == "veh": at = Vector2(veh.position.x, veh.position.z); return
	if up == "camel": at = Vector2(cm.position.x, cm.position.z); return
	if p.on_moto: _to_vehicle(dt, me)
	elif p.ride: _to_camel(dt, me)
	else:
		_pick = null
		if at.distance_to(me) > 60.0 and not _seen(at): _behind(me)
		_follow(dt, me)
	# المسا جنب البيت: يدخل ينوم
	if up == "" and p.ride == null and not p.on_moto and _night() and _by_home(at): _leave([] as Array[Camel])

func _night() -> bool: return WorldClock.hour >= float(one().p["hours"][1]) or WorldClock.hour < float(one().p["hours"][0])

# ------------------------------------------------------------------ راجل
func _track(me: Vector2) -> void:
	if up != "": _way.clear(); return
	if _way.is_empty() or _way[-1].distance_to(me) > 1.0: _way.append(me)
	if _way.size() > 160: _way = _way.slice(-160)

func _follow(dt: float, me: Vector2) -> void:
	var d := at.distance_to(me)
	_see_t -= dt
	if _see_t <= 0.0:
		_see_t = 0.3
		_open = d < 14.0 and _clear_line(at, me)
	if _open and _way.size() > 1: _way = [me]
	while _way.size() > 1 and _way[0].distance_to(at) < 0.8: _way.pop_front()
	var left := d if _way.size() < 2 else maxf(d, at.distance_to(_way[0]) + _way.size())
	var want := clampf((left - GAP) * 1.7, 0.0, TOP) if left > (GAP if v > 0.1 else GO) else 0.0
	var to := _way[0] if not _way.is_empty() else me
	_walk(dt, to, want)
	if want <= 0.0 and d < 7.0 and d > 0.3: ry = rotate_toward(ry, atan2(me.x - at.x, me.y - at.y), dt * 3.0)
	if _foot.take() and not _foot.path.is_empty(): _way.assign(_foot.path)
	if _stuck > 1.2:
		_stuck = 0.0
		if d > 8.0 and not _seen(at): _behind(me)
		elif not _foot.busy(): _foot.plan(at, me)          # في حيطة بيناتكم: بيلقى الباب

func _walk(dt: float, to: Vector2, want: float) -> void:
	v = move_toward(v, want, dt * (14.0 if want > v else 22.0))
	if v < 0.05 or at.distance_to(to) < 0.05: return
	var dir := (to - at).normalized()
	ry = rotate_toward(ry, atan2(dir.x, dir.y), dt * 9.0)
	var go := minf(v * dt, at.distance_to(to))
	var from := at
	var n := maxi(1, ceili(go / 0.2))              # خطوات صغيرة: لو التلفون بطّأ ما بينط جوه الحيطة
	for i in n:
		var s := at + dir * go / n
		var q := Collision.collide_wide(Vector3(s.x, 0, s.y), 0.35)
		at = Vector2(q.x, q.z)
	var got := at - from
	_stuck = _stuck + dt if got.dot(dir) < go * 0.3 else maxf(0.0, _stuck - dt)
	if got.length() < go * 0.3: v = minf(v, 0.6)   # واقف قدام حيطة: رجليهو ما بيجروا في مكانهم

static func _clear_line(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 0.6))
	for i in range(1, n):
		var q := a.lerp(b, float(i) / n)
		var p := Vector3(q.x, 0, q.y)
		if Collision.collide(p, 0.33).distance_squared_to(p) > 1e-6 or WorldData.in_hafir(q.x, q.y, 0.5): return false
	return true

func _seen(p: Vector2) -> bool:
	var c: Camera3D = pl().cam
	var w := Vector3(p.x, WorldData.get_height(p.x, p.y) + 1.2, p.y)
	return c.global_position.distance_to(w) < 130.0 and c.is_inside_tree() and c.is_position_in_frustum(w)

## اتأخر أو اتزنق: بيظهر ورا الكاميرا وبيلحقك من هناك
func _behind(me: Vector2) -> void:
	var y: float = pl().yaw
	var q := pl()._free_near(me + Vector2(sin(y), cos(y)) * (pl().dist + 12.0), 1.2)
	at = q; v = 0.0; _stuck = 0.0; _way = [me]
	if up == "camel": _put_camel(q, me)

## نقلة (وصول سريع أو حفظة)
func _arrive(me: Vector2) -> void:
	var p := pl()
	_way = [me]; v = 0.0; _pick = null
	if up == "veh" and p.on_moto and p.veh == veh: return
	if up == "camel" and p.ride and is_instance_valid(cm): _put_camel(p._free_near(me, 1.3, 5.0), me); return
	_drop_ride()
	at = _beside(me)
	if p.on_moto and _room(p.veh): _sit(p.veh); _hop = 1.0
	elif p.ride:
		var c := _camel()
		if c: _mount(c); _hop = 1.0

## مكان فاضي جنبك وانت شايفو: ما ورا الحيطة ولا في زنقة بين السرير والدولاب
func _beside(me: Vector2) -> Vector2:
	for r: float in [2.2, 1.6, 1.1, 0.8]:
		for i in 12:
			var q := me + Vector2.from_angle(i * TAU / 12.0 + 0.4) * r
			var p := Vector3(q.x, 0, q.y)
			if Collision.collide_wide(p, 0.4).distance_squared_to(p) < 1e-6 and _clear_line(me, q): return q
	return me

func _put_camel(q: Vector2, me: Vector2) -> void:
	cm.position = Vector3(q.x, WorldData.get_height(q.x, q.y), q.y)
	cm.home = cm.position
	cm.rotation.y = atan2(me.x - q.x, me.y - q.y)
	at = q
	herd().start_boy([cm] as Array[Camel], me, cm)

# ------------------------------------------------------------------ موتر وعربية
func _room(m: Motorbike) -> bool:
	if m is Car: return not (m.kind == "cruiser" and m._cargo_kind in ["kids", "patient"])
	return m._cargo_kind == ""

func _to_vehicle(dt: float, me: Vector2) -> void:
	var m := pl().veh
	var d := at.distance_to(me)
	if not _room(m): _wait("ما في محل لبشير. بيستناك هنا")
	elif d < BOARD: _sit(m)
	elif d > LEAVE: _wait("بشير بيستناك هناك")
	else: _follow(dt, me)

func _wait(say: String) -> void:
	_stay(); life.main.hud._say(say, "", "talk")

func _sit(m: Motorbike) -> void:
	_start_hop()
	veh = m; up = "veh"; _way.clear(); _pick = null

## [مقعد، [كفين]، [رجلين]] على العربية: MotoPose بيخت فيها يدينو ورجليهو
func _points(m: Motorbike) -> Array:
	if _marks.has(m) and is_instance_valid(_marks[m][0]): return _marks[m]
	var seat: Vector3
	var hands: Vector3
	var feet: Vector3
	if m is Car:
		var s: Vector3 = m.q["seat"]
		seat = Vector3(-s.x, s.y, s.z)
		hands = seat + Vector3(0.15, 0.15, 0.40); feet = seat + Vector3(0.11, -0.33, 0.80)
	else:
		seat = m._local("Seat_Passenger", Vector3(0, 0.82, -0.60))
		hands = m._local("Seat_Rider", Vector3(0, 0.75, -0.27)) + Vector3(0.21, 0.20, -0.02)
		feet = Vector3(0.20, 0.33, seat.z + 0.20)
	var nodes: Array[Node3D] = []
	for p: Vector3 in [seat, hands, hands * Vector3(-1, 1, 1), feet, feet * Vector3(-1, 1, 1)]:
		if m is Car and nodes.size() in [2, 4]: p.x = 2.0 * seat.x + p.x       # المراية حوالين المقعد، ما نص العربية
		var n := Node3D.new(); n.position = p; m.add_child(n); nodes.append(n)
	_marks[m] = [nodes[0], [nodes[1], nodes[2]] as Array[Node3D], [nodes[3], nodes[4]] as Array[Node3D]]
	return _marks[m]

# ------------------------------------------------------------------ جمل
func _camel() -> Camel:
	var best: Camel = null
	var bd := CAMEL
	for c in life.book.mine():
		if not c.rideable or c.ridden or life.book.stray.is_lost(c) or life.book.pregnant(c) or herd().calls.has(c) or (herd().water and herd().water.has(c)): continue
		var d := Vector2(c.position.x, c.position.z).distance_to(at)
		if d < bd: bd = d; best = c
	return best

func _to_camel(dt: float, me: Vector2) -> void:
	if _pick == null or not is_instance_valid(_pick) or _pick.ridden or _pick.owner_id != "player":
		_pick = _camel(); _pick_t = 0.0; _stuck = 0.0
		if _pick == null: _wait("ما في جمل قريب لبشير. بيستناك هنا"); return
	_pick_t += dt
	_pick.target = null; _pick.wait = maxf(_pick.wait, 1.0)
	var q := Vector2(_pick.position.x, _pick.position.z)
	var d := at.distance_to(q)
	_walk(dt, q, clampf(d * 2.0, 2.0, 8.5))
	if d < 2.4 or (_pick_t > 7.0 and (d < 6.0 or not _seen(at))): _mount(_pick)
	elif at.distance_to(me) > LAG and not _seen(at): _mount(_pick); _behind(me)

func _mount(c: Camel) -> void:
	_start_hop()
	cm = c; up = "camel"; _pick = null; _way.clear(); v = 0.0
	at = Vector2(c.position.x, c.position.z)
	herd().start_boy([c] as Array[Camel], life._here(), c)

func _start_hop() -> void:
	_from = one().node.position; _hop = 0.0

func _get_off(p: Vector2, h: float, out: float) -> void:
	var side := Vector2(cos(h), -sin(h)) * -out
	_start_hop()
	_drop_ride()
	var q := Collision.collide(Vector3(p.x + side.x, 0, p.y + side.y), 0.4)
	at = Vector2(q.x, q.z); ry = h; v = 0.0
	_way = [life._here()]

func _drop_ride() -> void:
	if up == "camel": herd().end_boy()
	if up == "veh":
		var m := one().model
		if m and is_instance_valid(veh): m.set_moto(veh, 0.0)
	up = ""; cm = null; veh = null; _pick = null

# ------------------------------------------------------------------ حارس، وراجع
func _guard() -> void:
	v = 0.0
	if life._here().distance_to(at) < FAR: return
	if WorldClock.hour < LifeClock.sunset() + 0.3 and Living.today() <= int(st()["day"]): return
	var list := camels().filter(func(c: Camel) -> bool: return c.uid != _last)       # جملك بيستناك
	var ids := list.map(func(c: Camel) -> int: return c.uid)
	_save("going", ids)
	_done()
	life.main.hud._say("المغرب جا. بشير " + ("ساق الإبل لأهلك" if not ids.is_empty() else "رجع لأهلك"))

func _going(dt: float) -> void:
	_t += dt
	var home := one().spot
	var d := life._here().distance_to(at)
	if at.distance_to(home) < 0.7 or herd().boy_lost or d > 160.0: _done(); return
	var shy := herd().boy.members.any(func(m: HerdDrive.Member) -> bool: return _seen(Vector2(m.c.position.x, m.c.position.z))) if herd().boy else false
	if _t > 4.0 and d > 30.0 and not shy and not _seen(at): _done(); return
	if _foot.take():
		_way.append_array(_foot.path)
		_tries = 0 if _foot.whole else _tries + 1
	if _stuck > 0.8: _stuck = 0.0; _way.clear(); _foot.stop(); _tries += 1
	while not _way.is_empty() and at.distance_to(_way[0]) < 0.25: _way.pop_front()
	# الحتة الجاية بتتحسب قبل ما يصل، عشان ما يقيف في النص
	if not _foot.busy() and _t >= _ask and _way.size() < 2 and (_way.is_empty() or at.distance_to(_way[0]) < 5.0): _next_leg(at if _way.is_empty() else _way[0], home)
	if _way.is_empty(): v = 0.0                     # بيفكّر، أو ما لقى درب: واقف عادي
	else: _walk(dt, _way[0], 2.4)
	herd().boy_at = at

## الحتة الجاية من درب البيت: أول شي بوابة المكان الهو فيهو، وبعدها بالشوارع 30 متر 30 متر
func _next_leg(p: Vector2, home: Vector2) -> void:
	_ask = _t + 0.4 + minf(_tries, 6) * 0.5
	var y := WayFinder.yard(p)
	# مزنوق في مكان ما بيطلع منو: بنطلّعو لأقرب شارع لما ما تكون شايفو (أو بعد ~20 ثانية)
	if _tries >= 9 or _tries >= 3 and not _seen(at):
		at = WayFinder.gates(y)[0][0] if y >= 0 else NavGuide._street(p)
		_tries = 0; _way.clear(); _far.clear(); return
	if y >= 0 and y != WayFinder.yard(home):
		var gates := WayFinder.gates(y)
		gates.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).distance_to(p) < (b[0] as Vector2).distance_to(p))
		_foot.plan(p, gates[_tries % gates.size()][0]); _far.clear(); return
	if p.distance_to(home) < 45.0: _foot.plan(p, home); return
	if _far.is_empty():
		var w := WayFinder.shared()
		_far = w.find(p, home) if w else RoadGraph.shared().path(WorldData, p, home)
		_far_i = 0
	while _far_i < _far.size() - 1 and _far[_far_i].distance_to(p) < 30.0 + 8.0 * _tries: _far_i += 1
	var to := _far[_far_i]
	if to.distance_to(p) > 45.0: to = p + (to - p).limit_length(40.0 - 6.0 * (_tries % 5))      # خلا: خط طويل
	_foot.plan(p, to)

# ------------------------------------------------------------------ الشكل
func _still(o: Folk.One, dt: float) -> void:
	if up != "" or o.model == null: return
	var to := life._here() - at
	ry = rotate_toward(ry, atan2(to.x, to.y), dt * 4.0)
	o.node.rotation.y = ry
	o.model.animate(dt, 0.0)

func _pose(o: Folk.One, dt: float) -> void:
	var n := o.node
	var m := o.model
	if up == "veh":
		var pts := _points(veh)
		n.global_transform.basis = veh.global_transform.basis.orthonormalized()
		if m:
			if m.moto == null: m.moto = MotoPose.new()
			m.moto.hands = pts[1]; m.moto.feet = pts[2]
			m.animate(dt, 0.0, false, true)
			n.position = _arc((pts[0] as Node3D).global_position - m.global_transform.basis * m.ride_hip_offset())
			m.set_moto(veh, smoothstep(0.0, 1.0, _hop), dt)
		return
	if up == "camel":
		ry = cm.rotation.y
		n.rotation = Vector3(0, ry, 0)
		if m:
			m.animate(dt, 0.0, false, true, cm.gait, cm.bob)
			n.position = _arc(cm.seat_position() - m.global_transform.basis * m.ride_hip_offset())
		return
	if _mode == "guard":
		var to := life._here() - at
		ry = rotate_toward(ry, atan2(to.x, to.y) if to.length() < Folk.LOOK else float(st()["ry"]), dt * 2.6)
	n.rotation = Vector3(0, ry, 0)
	n.position = _arc(Vector3(at.x, WorldData.get_height(at.x, at.y), at.y))
	if m and n.visible: m.animate(dt, v)

func _arc(to: Vector3) -> Vector3:
	if _hop >= 1.0: return to
	return _from.lerp(to, smoothstep(0.0, 1.0, _hop)) + Vector3(0, sin(_hop * PI) * 0.6, 0)
