class_name Weather
extends Node3D
## المطر وهبوب الغبار حوالين الكاميرا حسب WorldClock، وصوت المطر والرعد، ومستوى موية الحفاير.
## الشكل: أسطوانة واحدة حوالين الكاميرا وخطوط بتنزل فيها (ما في جزيئات). ما في مطر = ما في رسم.
## الأرض المبلولة والبرك في الشادرات (w_wet). للتجربة: --rain=1 --dust=1 --flash=0.6

const H := 8.0
const NEAR_R := 4.0
const ROOF_R := 11.0                  # الكاميرا تحت سقف: المطر بيبعد لبرّه
const FALL := 9.0
const WIND := Vector3(-2.6, 0.0, 1.4)
const DIR := "res://assets/sounds/"

var main: Node
var rain_mi: MeshInstance3D
var dust_mi: MeshInstance3D
var _rain_mat: ShaderMaterial
var _dust_mat: ShaderMaterial
var _snd := {}
var _tick := 0.0
var _last := Vector3.ZERO
var _vel := Vector3.ZERO
var _roof := false
var _r := NEAR_R
var _next := 14.0                     # كم ثانية للبرق الجاي
var _flash := 0.0
var _thunder := -1.0

func setup(m: Node) -> void:
	main = m
	var mesh := _tube()
	_rain_mat = ShaderMaterial.new()
	_rain_mat.shader = load("res://shaders/weather_rain.gdshader")
	_rain_mat.set_shader_parameter("streaks", _streaks())
	_dust_mat = ShaderMaterial.new()
	_dust_mat.shader = load("res://shaders/weather_dust.gdshader")
	_dust_mat.set_shader_parameter("noise_tex", Looks.noise(3, 0.012))
	rain_mi = _layer(mesh, _rain_mat)
	dust_mi = _layer(mesh, _dust_mat)
	_slow()

## شوف main._warm_up
func warm(on: bool) -> void:
	for mi: MeshInstance3D in [rain_mi, dust_mi]:
		mi.visible = on
		if on: mi.global_transform = Transform3D(Basis.from_scale(Vector3(NEAR_R, 1.0, NEAR_R)), main.cam.global_position)
	_rain_mat.set_shader_parameter("amount", 1.0 if on else 0.0)
	_dust_mat.set_shader_parameter("amount", 1.0 if on else 0.0)

func _layer(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.ignore_occlusion_culling = true
	mi.sorting_offset = 100.0
	mi.visible = false
	add_child(mi)
	return mi

## أسطوانة نص قطرها 1، وراسها وقاعها مخروط (عشان المطر يبان لو الكاميرا بتعاين فوق أو تحت). UV.y بالمتر
func _tube() -> ArrayMesh:
	const SEG := 16
	var rings := [Vector2(0.12, -H), Vector2(1, -H * 0.45), Vector2(1, H * 0.45), Vector2(0.12, H)]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for r: Vector2 in rings:
		for i in SEG + 1:
			var a := TAU * i / SEG
			v.append(Vector3(cos(a) * r.x, r.y, sin(a) * r.x)); uv.append(Vector2(float(i) / SEG, r.y))
	for j in rings.size() - 1:
		for i in SEG:
			var a := j * (SEG + 1) + i
			idx.append_array([a, a + 1, a + SEG + 1, a + SEG + 1, a + 1, a + SEG + 2])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## خطوط المطر 128×256: الأحمر نقط كبيرة قليلة، الأخضر رفيعة كتيرة. بتتكرر من غير فاصل
func _streaks() -> ImageTexture:
	const SW := 128
	const SH := 256
	var g := RandomNumberGenerator.new(); g.seed = 31
	var b := PackedByteArray(); b.resize(SW * SH * 3)
	for k in 150:
		var big := k < 34
		var x := g.randi() % SW
		var y := g.randi() % SH
		var n := g.randi_range(34, 70) if big else g.randi_range(16, 40)
		var top := g.randf_range(120, 255)
		for i in n:
			var o := (((y + i) % SH) * SW + x) * 3 + (0 if big else 1)
			b[o] = maxi(b[o], int(top * sin(PI * pow(float(i) / n, 0.6))))
	var img := Image.create_from_data(SW, SH, false, Image.FORMAT_RGB8, b)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _process(dt: float) -> void:
	if main == null: return
	_tick -= dt
	if _tick <= 0.0: _tick = 0.25; _slow()
	var rain: float = WorldClock.rain
	var dust: float = WorldClock.dust
	rain_mi.visible = rain > 0.01
	dust_mi.visible = dust > 0.01
	var at: Vector3 = main.cam.global_position
	if rain_mi.visible or dust_mi.visible:
		var v := (at - _last) / maxf(dt, 0.001)
		_vel = _vel.lerp(v if v.length() < 60.0 else Vector3.ZERO, minf(1.0, dt * 4.0))
		_r = lerpf(_r, ROOF_R if _roof else NEAR_R, minf(1.0, dt * 3.0))
	_last = at
	if rain_mi.visible:
		# الميلان: الريح ناقص سرعتنا (الراكب بيشوف المطر جاي عليهو)
		var gust := 1.0 + 0.35 * sin(WorldClock.t * 23.0)
		var lean := ((WIND * gust - _vel) / FALL).limit_length(1.1)
		var up := Vector3(-lean.x, 1.0, -lean.z).normalized()
		var x := up.cross(Vector3.BACK).normalized()
		rain_mi.global_transform = Transform3D(Basis(x * _r, up, x.cross(up) * _r), at)
	if dust_mi.visible:
		var a := atan2(WIND.z, WIND.x)                       # نص الـ UV قدّام الريح
		dust_mi.global_transform = Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(_r * 1.5, 1.0, _r * 1.5)), at)
	_storm(dt, rain)
	_play("rain", rain, -9.0 if _roof else -6.0, dt)
	_play("wind", maxf(dust, rain * 0.25), -8.0, dt)

## برق خفيف (لمعة واحدة ناعمة كل نص دقيقة تقريباً، ما بترجف) وبعدو الرعد
func _storm(dt: float, rain: float) -> void:
	var fixed := float(DebugShot.args.get("flash", "0"))
	if fixed > 0.0: _flash = fixed
	elif rain > 0.55 and WorldClock.running:
		_next -= dt
		if _next <= 0.0:
			_next = randf_range(22.0, 55.0); _flash = 1.0; _thunder = randf_range(0.7, 3.2)
			_vol("thunder", -4.0 - _thunder * 3.0)
	else: _flash = 0.0
	if _flash > 0.0:
		_rain_mat.set_shader_parameter("flash", _flash if fixed > 0.0 else _flash * _flash * 0.8)
		if fixed <= 0.0: _flash = maxf(0.0, _flash - dt * 2.2)
		if _flash <= 0.0: _rain_mat.set_shader_parameter("flash", 0.0)
	if _thunder > 0.0:
		_thunder -= dt
		if _thunder <= 0.0: _player("thunder").play()

## 4 مرات في الثانية: ألوان السما للموية والمطر، مستوى الحفاير، وهل فوقنا سقف
func _slow() -> void:
	var c: Color = (main.env as Environment).fog_light_color          # day_sky.gd بيكتبو خطي جاهز
	var top := maxf(maxf(c.r, c.g), maxf(c.b, 0.001))
	var hue := Vector3(c.r, c.g, c.b) / top
	var sky := (hue * 0.5 + Vector3(0.42, 0.47, 0.52)) * 0.62
	for m: ShaderMaterial in [main.world.terrain_mat, main.world.road_mat, main.world.asphalt_mat, WorldBuilder.zinc_mat()] + main.world.ponds.map(func(p: MeshInstance3D) -> Material: return p.material_override): m.set_shader_parameter("sky_tint", sky)
	for m: ShaderMaterial in [main.world.terrain_mat] + main.world.ponds.map(func(p: MeshInstance3D) -> Material: return p.material_override): m.set_shader_parameter("rain", WorldClock.rain)
	main.world.set_water(WorldClock.water)
	if main.world.orchard != null: main.world.orchard.fruit.refresh()
	if WorldClock.rain <= 0.01 and WorldClock.dust <= 0.01: return
	var lum := c.get_luminance()
	_rain_mat.set_shader_parameter("tint", Vector3(c.r, c.g, c.b).lerp(Vector3.ONE * lum, 0.5))
	_rain_mat.set_shader_parameter("amount", WorldClock.rain)
	_dust_mat.set_shader_parameter("tint", Vector3(c.r, c.g, c.b).lerp(Vector3(1.22, 0.98, 0.72) * lum, 0.7))      # بني مغبّر، ما برتقالي
	_dust_mat.set_shader_parameter("amount", WorldClock.dust)
	_roof = _under_roof(main.cam.global_position)

## الكاميرا تحت مظلة أو برندة؟ (Collision.add_roof)
func _under_roof(p: Vector3) -> bool:
	var l: Variant = Collision.grid.get(Vector2i(floori(p.x / Collision.CG), floori(p.z / Collision.CG)))
	if l == null: return false
	for col: Collision.Col in l:
		if not col.roof: continue
		var dx := p.x - col.x
		var dz := p.z - col.z
		if absf(dx * col.c - dz * col.s) < col.hx and absf(dx * col.s + dz * col.c) < col.hz \
			and p.y < WorldData.get_height(col.x, col.z) + col.top: return true
	return false

# ------------------------------------------------------------------ الصوت (tools/build_rain_sound.js)
func _player(n: String) -> AudioStreamPlayer:
	if not _snd.has(n):
		var a := AudioStreamPlayer.new()
		var s: AudioStreamWAV = load(DIR + n + ".wav")
		if n != "thunder":
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
		a.stream = s
		a.volume_db = -60.0
		add_child(a)
		_snd[n] = a
	return _snd[n]

func _vol(n: String, db: float) -> void: _player(n).volume_db = db

func _play(n: String, k: float, db: float, dt: float) -> void:
	if not WorldClock.running: k = 0.0                       # القوائم والخريطة: سكوت
	if k < 0.01 and not _snd.has(n): return
	var a := _player(n)
	var want := db + linear_to_db(maxf(k, 0.001))
	a.volume_db = move_toward(a.volume_db, maxf(want, -60.0), dt * 40.0)
	if a.playing and a.volume_db <= -59.0: a.stop()
	elif not a.playing and k >= 0.01: a.play()
