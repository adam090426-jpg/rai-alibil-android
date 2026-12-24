class_name Looks
extends RefCounted
## الخامات والـ shaders المشتركة (الأرض، النباتات، السما). أي تحسين في الشكل العام يبدأ من هنا.

static var _cache := {}

## صورة ضوضاء متكررة بدون فواصل (للتفاصيل والسحب)
static func noise(seed_v: int, freq: float, size := 256, octaves := 4) -> NoiseTexture2D:
	var key := "n%d_%f_%d" % [seed_v, freq, size]
	if _cache.has(key): return _cache[key]
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	var t := NoiseTexture2D.new()
	t.width = size; t.height = size
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	_cache[key] = t
	return t

static func terrain() -> ShaderMaterial:
	if _cache.has("terrain"): return _cache["terrain"]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/terrain.gdshader")
	m.set_shader_parameter("noise_tex", noise(3, 0.012))
	m.set_shader_parameter("grain_tex", noise(5, 0.06, 256, 3))
	m.set_shader_parameter("ground_tex", load("res://assets/textures/detail_ground.png"))
	_cache["terrain"] = m
	apply_quality()
	return m

## أرقام المستوى في الخامات المشتركة (بتتنادى تاني لو اللاعب غيّر المستوى)
static func apply_quality() -> void:
	if not _cache.has("terrain"): return
	var m: ShaderMaterial = _cache["terrain"]
	m.set_shader_parameter("detail", Quality.terrain_detail())
	m.set_shader_parameter("fade_start", Quality.GROUND_FADE_START[Quality.tier])
	m.set_shader_parameter("fade_end", Quality.GROUND_FADE_END[Quality.tier])

static func road(tex: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/road.gdshader")
	m.set_shader_parameter("road_tex", tex)
	m.set_shader_parameter("ground_tex", load("res://assets/textures/detail_ground.png"))
	m.set_shader_parameter("grain_tex", noise(5, 0.06, 256, 3))
	m.render_priority = 1
	return m

## خامة البيوت والأدوات (surface.gdshader). tint/amount/grime: للون والملمس والتراب التحت
static func surface(tint := Color.WHITE, amount := 1.0, grime := 1.0, cracks := 1.0) -> ShaderMaterial:
	var key := "srf_%s_%f_%f_%f" % [tint.to_html(), amount, grime, cracks]
	if _cache.has(key): return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/surface.gdshader")
	m.set_shader_parameter("detail_tex", load("res://assets/textures/detail_wall.png"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("amount", amount)
	m.set_shader_parameter("grime", grime)
	m.set_shader_parameter("cracks", cracks)
	_cache[key] = m
	return m

## صورة الأوراق (FoliageAtlas). الـ PNG في assets/textures؛ لو مافي بتتعمل بالكود.
static func atlas() -> Texture2D:
	if _cache.has("atlas"): return _cache["atlas"]
	var img: Image
	var path := "res://assets/textures/foliage_atlas.png"
	if ResourceLoader.exists(path):
		img = (load(path) as Texture2D).get_image()
		if img.is_compressed(): img.decompress()
		img.generate_mipmaps()
	else:
		img = FoliageAtlas.generate()
	var t := ImageTexture.create_from_image(img)
	_cache["atlas"] = t
	return t

## wind: قوة الهوا • ao_h: الارتفاع (متر) اللي تحته بيكون في ظل خفيف
static func foliage(wind: float, ao_h: float, ao_min := 0.55) -> ShaderMaterial:
	var key := "fol_%f_%f_%f" % [wind, ao_h, ao_min]
	if _cache.has(key): return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("wind_amp", wind)
	m.set_shader_parameter("ao_height", ao_h)
	m.set_shader_parameter("ao_min", ao_min)
	m.set_shader_parameter("atlas", atlas())
	_cache[key] = m
	return m

static func sky() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sky.gdshader")
	m.set_shader_parameter("cloud_tex", noise(9, 0.008, 512, 5))
	return m
