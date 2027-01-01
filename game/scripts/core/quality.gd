class_name Quality
extends RefCounted
## مستوى الجودة: كل الأرقام اللي بتأثر على السرعة هنا في مكان واحد، جدول بأربع مستويات.
## MEDIUM = أرقام التلفون القديمة بالظبط، ULTRA = أرقام الكمبيوتر القديمة بالظبط.
## مين بيختار المستوى؟ GraphicsSettings (تخمين من الرام وكرت الشاشة، أو اختيار اللاعب).
## mobile() حاجة تانية: «هل ده تلفون باللمس؟» — الواجهة بتعتمد عليها، والمستوى ما بيغيّرها.
## للتجربة على الكمبيوتر:  godot --path game -- --mobile --tier=0   (--lean: خفيف شديد، --slow=6: جهاز أبطأ 6 مرات في بنا البلاطات)

enum {LOW, MEDIUM, HIGH, ULTRA}
const NAMES := ["خفيف", "متوسط", "عالي", "أعلى حاجة"]

static var _mobile := -1
static var _tier := -1

## المستوى الحالي 0..3. (التغيير وقت اللعب: GraphicsSettings.set_mode، ما من هنا مباشرة)
static var tier: int:
	get:
		if _tier < 0: _tier = GraphicsSettings.start_tier()
		return _tier
	set(x): _tier = clampi(x, LOW, ULTRA)

## مهم: نسخة الويب ما بتعرف نفسها «mobile» حتى لو فاتحة في تلفون — عشان كدا بنشوف web_android / web_ios واللمس.
static func mobile() -> bool:
	if _mobile < 0:
		var m := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") \
			or DisplayServer.is_touchscreen_available()
		if DebugShot.args.has("mobile"): m = true
		if DebugShot.args.has("desktop"): m = false
		_mobile = 1 if m else 0
	return _mobile == 1

## قيمتين بس: phone للمستويين الخفيف والمتوسط، و pc للفوق
static func v(phone, pc):
	return phone if tier <= MEDIUM else pc

# ------------------------------------------------------------------ الجدول:   خفيف، متوسط، عالي، أعلى حاجة
const FOG_END := [240.0, 320.0, 400.0, 480.0]
const LOAD_RADIUS := [320.0, 420.0, 540.0, 650.0]       # البلاطات حوالين اللاعب (لازم > FOG_END)
const FAR_TREES := [200.0, 260.0, 370.0, 480.0]
const TOWN_FAR := [150.0, 220.0, 9999.0, 9999.0]         # بيوت وحيطان المدينة: أبعد من كده الغبار مغطيها (بيتزاد عليها نص القطعة، حوالي 106 م)
const TREE_LOD := [32.0, 48.0, 72.0, 110.0]             # لحدي وين الشجرة المفصّلة (لازم أبعد من SHADOW_DISTANCE: البعيدة من غير ظل)
const COVER_RANGE := [20.0, 30.0, 40.0, 54.0]           # العشب الكثيف حوالين اللاعب (GroundCover)
const COVER_COUNT := [14, 24, 34, 46]                    # كم حزمة في مربع 6×6 متر
const GRASS_RANGE := [50.0, 80.0, 110.0, 140.0]
const SHRUB_RANGE := [100.0, 140.0, 185.0, 230.0]
const SMALL_PROPS := [45.0, 60.0, 85.0, 110.0]          # أزيار وعناقريب ومصاطب الأحياء
const PEOPLE_RANGE := [28.0, 42.0, 80.0, 110.0]         # ناس السوق والحيشان (بيتزاد عليها نص القطعة، حوالي 21 م)
const FUR_RANGE := [5.0, 9.0, 11.0, 14.0]               # الجمل البشاري: لحدي وين يظهر الشعر البارز وأعلى تفاصيل
const BUDGET_US := [2500, 3000, 4000, 5000]             # شغل البلاطات في الفريم
const SHADOW_DISTANCE := [0.0, 45.0, 70.0, 110.0]       # 0 = من غير ظل شمس (ظل دائري رخيص تحت الناس والحيوانات)
const GROUND_FADE_START := [15.0, 25.0, 30.0, 35.0]     # ملمس الأرض القريب
const GROUND_FADE_END := [60.0, 90.0, 115.0, 140.0]
const VEG := {
	"grass": [0.5, 0.8, 0.9, 1.0],
	"shrub": [0.45, 0.6, 0.8, 1.0],
	"tree": [0.55, 0.7, 0.85, 1.0],
	"scrub": [0.3, 0.5, 0.75, 1.0],
}
## سطور الـ 3D في التلفون: بنبدا من LINES_START، و main.gd بيطلع وينزل براهو حسب الفريمات. للتجربة: --lines=640
const LINES := [[432.0, 480.0], [540.0, 640.0, 720.0, 810.0, 900.0], [540.0, 640.0, 720.0, 810.0, 900.0, 1080.0], [720.0, 900.0, 1080.0, 1440.0]]
const LINES_START := [1, 2, 3, 2]

## «خفيف شديد»: تلفون 4 جيجا بكرت ضعيف (GraphicsSettings.frail). نفس الخفيف، لكن المدى أقصر والناس أقل
## (المدينة هي الأتقل: كل متر زيادة في المدى بيوت وحيطان أكتر)
static func lean() -> bool: return tier == LOW and GraphicsSettings.frail
static func _l(small: float, usual: float) -> float: return small if lean() else usual
## رقم المستوى للبلاطات: لو اتغيّر بتتبني من جديد
static func key() -> int: return tier * 2 + int(lean())
static func name_text() -> String: return "خفيف شديد" if lean() else NAMES[tier]
static func lines(t: int) -> Array: return [360.0] + LINES[t] if t == LOW and GraphicsSettings.frail else LINES[t]
static func lines_start(t: int) -> int: return LINES_START[t]          # الخفيف شديد: 432 سطر، وممكن تنزل 360

static func render_scale() -> float: return 1.0
static func fog_end() -> float: return _l(200.0, FOG_END[tier])
static func load_radius() -> float: return _l(280.0, LOAD_RADIUS[tier])
static func far_trees() -> float: return _l(160.0, FAR_TREES[tier])
static func town_far() -> float: return _l(115.0, TOWN_FAR[tier])
static func grass_range() -> float: return _l(36.0, GRASS_RANGE[tier])
static func tree_lod() -> float: return TREE_LOD[tier]
static func cover_range() -> float: return _l(14.0, COVER_RANGE[tier])
static func cover_count() -> int: return 9 if lean() else COVER_COUNT[tier]
static func shrub_range() -> float: return _l(75.0, SHRUB_RANGE[tier])
static func small_props() -> float: return _l(32.0, SMALL_PROPS[tier])
static func people_range() -> float: return _l(20.0, PEOPLE_RANGE[tier])
static func fur_range() -> float: return FUR_RANGE[tier]
static func budget_us() -> int: return int(BUDGET_US[tier] / float(DebugShot.args.get("slow", "1")))
static func msaa() -> int:
	return Viewport.MSAA_DISABLED if tier == LOW or OS.has_feature("web") else Viewport.MSAA_2X
static func shadows() -> bool: return tier > LOW and GraphicsSettings.cool.level < 3
static func shadow_distance() -> float: return SHADOW_DISTANCE[tier]
static func shadow_splits() -> bool: return tier == ULTRA
static func shadow_atlas() -> int: return 2048 if shadows() else 256
static func shrub_shadows() -> bool: return tier == ULTRA
static func terrain_detail() -> int: return v(0, 1)               # 1 = نورمال دقيقة + صخر ثلاثي الاتجاه
static func glow() -> bool: return tier == ULTRA
static func veg_scale(kind: String) -> float: return VEG[kind][tier] if VEG.has(kind) else 1.0
## الراعي: النسخة الخفيفة (33 عضمة، مجسم واحد) للتلفون. للمقارنة: --hero=full أو --hero=lite
static func hero_lite() -> bool:
	if DebugShot.args.has("hero"): return DebugShot.args["hero"] == "lite"
	return tier < ULTRA
