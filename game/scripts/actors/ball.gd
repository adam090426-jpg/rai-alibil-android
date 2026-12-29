class_name Ball
extends Node3D
## كورة الإستاد: أمشي عليها بتشوتها، والجري بيشوّت أقوى وأعلى. القون بينحسب، والكورة بترجع النص.
## شغالة بس لما تكون في الإستاد. العدد للجلسة دي بس (ما بيتحفظ).

const R := 0.15
const NEAR := 130.0
const G := 9.81
const GOAL_W := 3.66
const GOAL_H := 2.44
var main: Node
var f: Dictionary = {}                # الإستاد
var goals := 0
var kicks := 0
var v := Vector3.ZERO
var pos := Vector3.ZERO
var _on := false
var _told := false
var _cool := 0.0
var _back := 0.0                      # بعد كم ثانية ترجع النص
var _scored := false
var _was := Vector3.ZERO
var _mesh := MeshInstance3D.new()
var _shade := MeshInstance3D.new()

func setup(m: Node) -> void:
	main = m
	if WorldData.sports_fields.is_empty(): set_process(false); return
	f = WorldData.sports_fields[0]
	var s := SphereMesh.new(); s.radius = R; s.height = R * 2.0; s.radial_segments = 14; s.rings = 7
	_mesh.mesh = s; _mesh.material_override = _skin()
	add_child(_mesh)
	var q := PlaneMesh.new(); q.size = Vector2(0.44, 0.44)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _spot(); sm.albedo_color = Color(0, 0, 0, 0.5); sm.render_priority = 1
	_shade.mesh = q; _shade.material_override = sm; _shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shade)
	visible = false
	reset()

func _skin() -> StandardMaterial3D:
	var img := Image.create(64, 32, false, Image.FORMAT_RGB8)
	img.fill(Color("f2efe6"))
	for e: Vector2 in [Vector2(8, 8), Vector2(24, 24), Vector2(40, 8), Vector2(56, 24), Vector2(24, 4), Vector2(56, 4), Vector2(8, 27), Vector2(40, 27)]:
		for y in 32: for x in 64: if Vector2(minf(absf(x - e.x), 64.0 - absf(x - e.x)), y - e.y).length() < 4.3: img.set_pixel(x, y, Color("262320"))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img); m.roughness = 0.8
	return m

func _spot() -> GradientTexture2D:
	var g := Gradient.new(); g.set_color(0, Color.WHITE); g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new(); t.gradient = g; t.width = 32; t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	return t

func _local(p: Vector3) -> Vector2:
	var d := Vector2(p.x - float(f["x"]), p.z - float(f["z"]))
	var c := cos(float(f["ry"])); var s := sin(float(f["ry"]))
	return Vector2(d.x * c - d.y * s, d.x * s + d.y * c)

func reset() -> void:
	pos = Vector3(f["x"], 0, f["z"]); pos.y = WorldData.get_height(pos.x, pos.z) + R
	v = Vector3.ZERO; _back = 0.0; _scored = false; _was = pos
	_place(0.0)

func _process(dt: float) -> void:
	if main == null or main.player == null or not main.hud.started: return
	var me: Vector3 = main.player.pos
	var here := absf(me.x - float(f["x"])) < NEAR and absf(me.z - float(f["z"])) < NEAR
	if here != _on: _on = here; visible = here; reset()
	if _on and WorldClock.running: step(minf(dt, 0.05))

func step(dt: float) -> void:
	_cool = maxf(0.0, _cool - dt)
	_kick()
	if v.length_squared() > 0.0004 or pos.y > WorldData.get_height(pos.x, pos.z) + R + 0.01:
		var n := maxi(1, ceili(v.length() * dt / 0.12))
		for i in n: _move(dt / n)
	else: v = Vector3.ZERO
	var l := _local(pos)
	var p: Dictionary = f["pitch"]
	var out := absf(l.x) > float(p["w"]) * 0.5 + 8.0 or absf(l.y) > float(p["d"]) * 0.5 + 6.0
	if _back > 0.0:
		_back -= dt
		if _back <= 0.0: reset()
	elif out and v.length() < 1.0: _back = 5.0
	_place(dt)

func _kick() -> void:
	var pl: Player = main.player
	if pl.on_moto or pl.lying or _cool > 0.0 or _scored: return
	var d := Vector2(pos.x - pl.pos.x, pos.z - pl.pos.z)
	var reach := 1.3 if pl.ride else 0.62
	var sp: float = pl.ride_speed if pl.ride else pl.speed
	if not _told and d.length() < 7.0 and not pl.ride:
		_told = true; main.hud._say("كورة! أمشي عليها بتشوتها، والجري بيشوّت بقوة")
	if d.length() > reach or sp < 0.4 or pos.y - pl.pos.y > 1.3: return
	var go := Vector2(sin(pl.heading), cos(pl.heading))
	if d.length() > 0.08 and d.normalized().dot(go) < -0.2: return           # الكورة وراو
	var run := smoothstep(3.0, 6.0, sp)
	var dir := (go * 0.8 + d.normalized() * 0.35).normalized()
	var pw := lerpf(sp + 2.4, sp * 1.5 + 7.5, run)
	v = Vector3(dir.x * pw, lerpf(0.7, 4.4, run), dir.y * pw)
	_cool = 0.45; kicks += 1
	if run > 0.5: Haptic.tap()

func _move(dt: float) -> void:
	_was = pos
	var ground := WorldData.get_height(pos.x, pos.z) + R
	var air := pos.y > ground + 0.02 or v.y > 0.3
	if air: v.y -= G * dt
	v.x *= exp(-dt * (0.12 if air else 0.75)); v.z *= exp(-dt * (0.12 if air else 0.75))
	if not air:
		var h := Vector2(v.x, v.z)
		h = h.move_toward(Vector2.ZERO, dt * 0.7)
		v.x = h.x; v.z = h.y
	pos += v * dt
	ground = WorldData.get_height(pos.x, pos.z) + R
	if pos.y < ground:
		pos.y = ground
		v.y = -v.y * 0.55 if v.y < -1.2 else 0.0
	_goal()
	if _scored: return
	# الحيطان والقوايم والمقاعد
	var q := Collision.collide(pos, R)
	var nrm := Vector2(q.x - pos.x, q.z - pos.z)
	if nrm.length() > 0.001 and pos.y < WorldData.get_height(q.x, q.z) + 2.4:
		pos.x = q.x; pos.z = q.z
		nrm = nrm.normalized()
		var into := Vector2(v.x, v.z).dot(nrm)
		if into < 0.0: v.x -= nrm.x * into * 1.55; v.z -= nrm.y * into * 1.55

func _goal() -> void:
	var l := _local(pos)
	var w := _local(_was)
	var pd: float = float(f["pitch"]["d"]) * 0.5
	if _scored:                              # جوه الشبكة
		if absf(l.y) > pd + 1.2: v.x = 0.0; v.z = 0.0
		return
	if absf(w.y) <= pd and absf(l.y) > pd and absf(l.x) < GOAL_W - R and pos.y - WorldData.get_height(pos.x, pos.z) < GOAL_H:
		_scored = true; goals += 1; _back = 3.5
		v *= 0.35
		main.hud._say("قوون! أهدافك: %d" % goals)
		Haptic.done()

func _place(dt: float) -> void:
	_mesh.position = pos
	var h := Vector3(v.x, 0, v.z)
	if dt > 0.0 and h.length() > 0.02: _mesh.basis = (Basis(Vector3.UP.cross(h).normalized(), h.length() * dt / R) * _mesh.basis).orthonormalized()
	var g := WorldData.get_height(pos.x, pos.z)
	_shade.position = Vector3(pos.x, g + 0.03, pos.z)
	_shade.scale = Vector3.ONE * lerpf(1.0, 1.7, clampf((pos.y - g) / 4.0, 0.0, 1.0))
