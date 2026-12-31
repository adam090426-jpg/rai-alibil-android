class_name StuckHelp
extends RefCounted
## المركبة انزنقت: ماسك البنزين أو الفرامل وهي ما بتتحرك. بيظهر زرار بيرجّعها لأقرب شارع فاضي (R في الكمبيوتر).

const WAIT := 3.0                     # ثواني دوس من غير ما تمشي
const MOVED := 1.6
var hud
var btn: RoundBtn
var on := false
var _at := Vector3.ZERO
var _t := 0.0

func _init(h) -> void:
	hud = h
	btn = hud._button("للشارع" if hud.touch else "للشارع R", "car", 84)
	btn.visible = false; btn.kind = "act"
	btn.pressed.connect(go)

func layout() -> void:
	var y: float = hud.SAFE_Y + 158.0
	var d: Control = hud.moto_hud.dial
	if d.position.y < y + 84.0: y = maxf(y, d.position.y + d.size.y + 10.0)          # الشاشة الضيقة: العدّاد فوق في النص
	hud._anchor(btn, 0.5, 0.0, Rect2(-42, y, 84, 84))

func step(dt: float, m: Motorbike) -> void:
	var push: bool = hud.gas_on or hud.brake_on or absf(hud.joy.y) > 0.6
	if m == null or hud.player.herd._home < 0: _show(false); return            # نزل، أو في ساحة السواقة
	if m.position.distance_to(_at) > (MOVED if not on else 7.0): _at = m.position; _t = 0.0; _show(false)
	elif push and absf(m.v) < 3.0: _t += dt
	if _t > WAIT: _show(true)

func _show(v: bool) -> void:
	if not v: _t = 0.0
	if on == v: return
	on = v; btn.visible = v
	if v: layout(); hud._say("انزنقت؟ في زرار بيرجّعك للشارع", "", "car")

func go() -> void:
	if not on or hud.rest.busy: return
	var m: Motorbike = hud.player.veh
	var s := spot(m)
	if s.is_empty(): hud._say("ما لقينا شارع فاضي قريب", "warn"); return
	_show(false)
	hud.drop_controls()
	hud.rest.fade(func() -> void:
		if hud.player.veh != m or not hud.on_moto: return
		m.place(s["p"], s["h"])
		var pl = hud.player
		pl.pos = m.position; pl.heading = s["h"]; pl.yaw = float(s["h"]) + PI
		pl.cam.position = pl.pos + Vector3(-sin(s["h"]) * 7.0, 3.5, -cos(s["h"]) * 7.0)
		_at = m.position)

## أقرب نقطة في شارع والمركبة فيها فاضية من كل جهة: {p, h}. العربية ما بتختار زقاق إلا لو ما في غيرو
static func spot(m: Motorbike) -> Dictionary:
	var W := WorldData
	var me := Vector2(m.position.x, m.position.z)
	var cand: Array = []
	for i in W.rs_a.size():
		var a: Vector2 = W.rs_a[i]
		var b: Vector2 = W.rs_b[i]
		if minf(a.distance_squared_to(me), b.distance_squared_to(me)) > 160000.0: continue
		var kind: String = W.roads[W.rs_road[i]]["kind"]
		var p := Geometry2D.get_closest_point_to_segment(me, a, b)
		var d := p.distance_to(me) + (60.0 if m is Car and kind in ["lane", "cross_lane"] else 0.0)
		if d < 400.0: cand.append([d, i, p])
	cand.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for c: Array in cand.slice(0, 60):
		var a: Vector2 = W.rs_a[c[1]]
		var b: Vector2 = W.rs_b[c[1]]
		var dir := (b - a).normalized()
		if dir == Vector2.ZERO: continue
		if Vector2(sin(m.heading()), cos(m.heading())).dot(dir) < 0.0: dir = -dir
		var h := atan2(dir.x, dir.y)
		for s: float in [0.0, 4.0, -4.0, 8.0, -8.0]:
			var p: Vector2 = (c[2] as Vector2) + dir * s
			if W.seg_dist(p, a, b) > 0.1: continue
			if W.khor_dist(p.x, p.y) < W.BED or not _clear(m, p, h, dir): continue
			return {"p": p, "h": h}
	return {}

static func _clear(m: Motorbike, p: Vector2, h: float, dir: Vector2) -> bool:
	for s: float in [0.0, 3.0, 6.0]:                                  # وقدامها فاضي عشان تطلع
		var q := p + dir * s
		if not m._free_at(Vector3(q.x, 0, q.y), h): return false
	return true
