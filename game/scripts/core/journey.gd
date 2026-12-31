class_name Journey
extends RefCounted
## الوصول السريع: لأي مكان معروف وصلتو بنفسك قبل كده. الساعة بتتحرك كأنك مشيت الدرب، والجوع والعطش بيتحسبو.
## الراكبو بيمشي معاك (موتر، عربية، جمل). ما بينفع وانت شايل أمانة أو سايق إبل أو بتقص أثر، عشان المشوار يفضل مشوار.
## الحالة: life.been = [ids من WorldData.start_places()]

const NEAR := 70.0
const SPEED := {"foot": 6.0, "camel": 7.0 * Pace.K, "wheels": 10.0 * Pace.K}          # م/ث في المتوسط
const HOUR_S := 120.0

var life: Living
var busy := false
var _t := 0.0

func _init(l: Living) -> void: life = l

static func fix(v: Variant) -> Array:
	var out := []
	if v is Array: for e: Variant in v: if e is String and e.length() < 60 and not out.has(e) and out.size() < 200: out.append(e)
	return out

func been(id: String) -> bool: return life.d()["been"].has(id) or id == "home" or Homes.owned(id)

## مرة كل ثانيتين
func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 2.0
	var p := life._here()
	for s: Dictionary in WorldData.start_places():
		if p.distance_to(s["pos"]) < NEAR and not life.d()["been"].has(s["id"]): life.d()["been"].append(s["id"])

static func place_near(p: Vector2) -> Dictionary:
	for s: Dictionary in WorldData.start_places(): if p.distance_to(s["pos"]) < 1.0: return s
	return {}

func mode() -> String:
	var pl: Player = life.main.player
	return "wheels" if pl.on_moto else ("camel" if pl.ride else "foot")

func hours(m: float) -> float: return m / SPEED[mode()] / HOUR_S

## "" = ممكن
func block(dest: Vector2) -> String:
	var s := place_near(dest)
	if s.is_empty(): return "للأماكن المعروفة بس"
	if not been(s["id"]): return "أول مرة لازم تصلو بنفسك"
	if not life.job().is_empty() or life.errands.active(): return "شايل أمانة، أمش بيها"
	if life.main.herd.drive: return "سايق إبلك معاك"
	if life.search.active(): return "ماسك شغلة جمل الجيران"
	if life._here().distance_to(dest) < 250.0: return "المكان قريب"
	if life.main.player.cur_speed() > 1.5: return "أقيف أول"
	return ""

func go(dest: Vector2) -> void:
	if busy or block(dest) != "": return
	busy = true
	var hud: Hud = life.main.hud
	var h := hours(hud.guide.left_m if hud.guide.has_dest and hud.guide.dest.distance_to(dest) < 1.0 else life._here().distance_to(dest) * 1.25)
	var tw: Tween = hud.rest.fade(func() -> void: _arrive(dest, h))
	await tw.finished
	busy = false
	hud._say("وصلت %s • %s" % [place_near(dest).get("name", ""), WorldClock.clock_text()], "place")

func _arrive(dest: Vector2, h: float) -> void:
	var pl: Player = life.main.player
	var main: Node = life.main
	main.world.load_around(dest)
	var p := pl._free_near(dest, 1.4 if pl.on_moto or pl.ride else 0.6)
	if pl.on_moto: pl.veh.place(p, pl.veh.heading())
	elif pl.ride:
		pl.ride.position = Vector3(p.x, WorldData.get_height(p.x, p.y), p.y); pl.ride.home = pl.ride.position; pl.ride_speed = 0.0
	pl.place_at(p.x, p.y)
	main.traffic.clear(); main.walkers.clear()
	WorldClock.set_t(WorldClock.t + h)
	life.skipped(h, 0)
	life.main.hud.guide.clear()
	life.look()
