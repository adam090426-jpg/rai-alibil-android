class_name Quality
extends RefCounted
## مستوى الجودة: «تلفون» أو «كمبيوتر». كل الأرقام اللي بتأثر على السرعة هنا في مكان واحد.
## مهم: نسخة الويب ما بتعرف نفسها «mobile» حتى لو فاتحة في تلفون — عشان كدا بنشوف web_android / web_ios واللمس.
## للتجربة على الكمبيوتر:  godot --path game -- --mobile

static var _mobile := -1

static func mobile() -> bool:
	if _mobile < 0:
		var m := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") \
			or DisplayServer.is_touchscreen_available()
		if DebugShot.args.has("mobile"): m = true
		if DebugShot.args.has("desktop"): m = false
		_mobile = 1 if m else 0
	return _mobile == 1

static func v(phone, pc):
	return phone if mobile() else pc

# ------------------------------------------------------------------ الأرقام
static func render_max_h() -> int: return v(640, 100000)         # أقصى ارتفاع لرسم الـ 3D (بكسل حقيقي)
static func render_scale() -> float: return v(0.75, 1.0)
static func fog_end() -> float: return v(320.0, 480.0)
static func load_radius() -> float: return v(420.0, 650.0)       # البلاطات حوالين اللاعب (لازم > fog_end)
static func far_trees() -> float: return v(260.0, 480.0)
static func grass_range() -> float: return v(70.0, 140.0)
## الراعي: النسخة الخفيفة (33 عضمة، مجسم واحد) للتلفون. للمقارنة: --hero=full أو --hero=lite
static func hero_lite() -> bool:
	if DebugShot.args.has("hero"): return DebugShot.args["hero"] == "lite"
	return v(true, false)
static func fur_range() -> float: return v(9.0, 14.0)            # الجمل البشاري: لحدي وين يظهر الشعر البارز وأعلى تفاصيل
static func shrub_range() -> float: return v(140.0, 230.0)
static func small_props() -> float: return v(60.0, 110.0)        # أزيار وعناقريب ومصاطب الأحياء
static func budget_us() -> int: return v(3000, 5000)             # شغل البلاطات في الفريم
static func shadow_distance() -> float: return v(45.0, 110.0)
static func shadow_atlas() -> int: return v(1024, 2048)
static func terrain_detail() -> int: return v(0, 1)               # 1 = نورمال دقيقة + صخر ثلاثي الاتجاه
static func glow() -> bool: return v(false, true)
static func veg_scale(kind: String) -> float:
	match kind:
		"grass": return v(0.5, 1.0)
		"shrub": return v(0.6, 1.0)
		"tree": return v(0.7, 1.0)
		"scrub": return v(0.5, 1.0)
	return 1.0
