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
	m.set_shader_parameter("soil_tex", load("res://assets/nature/ground_soil.png"))
	m.set_shader_parameter("cover_tex", load("res://assets/nature/ground_cover.png"))
	_cache["terrain"] = m
	apply_quality()
	return m

## أرقام المستوى في الخامات المشتركة (بتتنادى تاني لو اللاعب غيّر المستوى)
static func apply_quality() -> void:
	for id: String in _cache: if id.begins_with("fol_"): _cache[id].set_shader_parameter("lod_at", Quality.tree_lod() * float(_cache[id].get_meta("lod_k", 1.0)))
	if not _cache.has("terrain"): return
	var m: ShaderMaterial = _cache["terrain"]
	m.set_shader_parameter("detail", Quality.terrain_detail())
	m.set_shader_parameter("fade_start", Quality.GROUND_FADE_START[Quality.tier])
	m.set_shader_parameter("fade_end", Quality.GROUND_FADE_END[Quality.tier])

## paved: زلط (الطرق الرئيسية) ولا ردمية
static func road(paved: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/road.gdshader")
	m.set_shader_parameter("soil_tex", load("res://assets/nature/ground_soil.png"))
	m.set_shader_parameter("asphalt_tex", load("res://assets/nature/asphalt.png"))
	m.set_shader_parameter("grain_tex", noise(5, 0.06, 256, 3))
	m.set_shader_parameter("paved", 1.0 if paved else 0.0)
	m.render_priority = 2 if paved else 1
	return m

static func water(radius: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	m.set_shader_parameter("noise_tex", noise(3, 0.012))
	m.set_shader_parameter("radius", radius)
	return m

## القش (القطاطي والسقوف والرواكيب): نفس خامة البيوت بصورة القش. cone: القش نازل من الراس
static func straw(cone: bool) -> ShaderMaterial:
	var key := "straw_%s" % cone
	if _cache.has(key): return _cache[key]
	var m: ShaderMaterial = surface(Color.WHITE, 1.0, 0.6, 0.0).duplicate()
	m.set_shader_parameter("photo", 2 if cone else 3)
	_cache[key] = m
	return m

## خامة البيوت والأدوات (surface.gdshader). tint/amount/grime: للون والملمس والتراب التحت
static func surface(tint := Color.WHITE, amount := 1.0, grime := 1.0, cracks := 1.0) -> ShaderMaterial:
	var key := "srf_%s_%f_%f_%f" % [tint.to_html(), amount, grime, cracks]
	if _cache.has(key): return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/surface.gdshader")
	m.set_shader_parameter("detail_tex", load("res://assets/textures/detail_wall.png"))
	m.set_shader_parameter("photo_tex", load("res://assets/nature/walls.png"))
	m.set_shader_parameter("photo", 1 if cracks > 0.0 else 0)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("amount", amount)
	m.set_shader_parameter("grime", grime)
	m.set_shader_parameter("cracks", cracks)
	_cache[key] = m
	return m

## النباتات (art/nature): مجسمات وصورة ورق مرسومة في Blender. مكان كل بطاقة في الأطلس (4×4):
const PLANTS := ["seyal_up", "seyal_pad", "neem", "heglig", "mango", "doum", "deleib", "tebeldi", "grass_tall", "grass_fine", "grass_green", "forb", "usher", "kitir", "twigs", "grass_short"]

static func plant(name: String) -> Mesh: return load("res://assets/nature/%s.res" % name)

## خامة نبات. key: اسم النوع (كل نوع ليهو خامتو عشان الفصول)، lod: 1 قريب، -1 بعيد، 0 من غير تبديل
static func foliage(key: String, wind: float, gain := 1.0, lod := 0) -> ShaderMaterial:
	var id := "fol_%s_%d" % [key, lod]
	if _cache.has(id): return _cache[id]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("wind_amp", wind)
	m.set_shader_parameter("gain", gain)
	m.set_shader_parameter("lod", lod)
	m.set_shader_parameter("lod_at", Quality.tree_lod())
	m.set_shader_parameter("atlas", load("res://assets/nature/nature_atlas.png"))
	m.set_shader_parameter("bark_tex", load("res://assets/nature/bark.png"))
	_cache[id] = m
	return m

## زهر وثمار الجناين (OrchardFruit). الاسم fol_: المسافة بتتغيّر مع المستوى زي الشجر
static func fruit(key: String, lod: int) -> ShaderMaterial:
	var id := "fol_fruit_" + key
	if _cache.has(id): return _cache[id]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fruit.gdshader")
	m.set_shader_parameter("atlas", load("res://assets/nature/fruit_atlas.png"))
	m.set_shader_parameter("lod", lod)
	m.set_meta("lod_k", OrchardFruit.NEAR_K)
	m.set_shader_parameter("lod_at", Quality.tree_lod() * OrchardFruit.NEAR_K)
	m.set_shader_parameter("near_cut", 9.0)
	_cache[id] = m
	return m

static func sky() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sky.gdshader")
	m.set_shader_parameter("cloud_tex", noise(9, 0.008, 512, 5))
	return m
