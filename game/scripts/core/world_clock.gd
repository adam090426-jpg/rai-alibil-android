extends Node
## ساعة العالم (autoload: WorldClock). رقم واحد بس (t = ساعات اللعبة من بداية الرحلة) ومنو بيطلع كل شي:
## الساعة، اليوم، الفصل، مكان الشمس والقمر، المطر والغبار، وخضرة الأرض. فالحفظ بيخزّن t وبس، والنتيجة نفسها كل مرة.
## الباقين بيقرو من هنا وما بيكتبو. الأرقام دي بتوصل للشادرات كلها كـ global uniform (project.godot ← shader_globals).
##   للتجربة: --time=18.5 --month=7.5 --rain=1 --dust=1 --clock (تمشي). من غيرها الاختبارات الوقت فيها واقف على FROZEN.

signal hour_changed(h: int)
signal season_changed(s: int)

enum {KHARIF, SHITA, SAYF}
const SEASONS := ["الخريف", "الشتا", "الصيف"]
## سرعة الوقت: يوم كامل 48 دقيقة، 36 منها نهار و 12 ليل (docs/GAME_DESIGN.md)
const NIGHT_FROM := 19.0
const NIGHT_TO := 5.0
const NIGHT_MIN := 12.0
const DAY_MIN := 36.0
const SEASON_DAYS := 4
const YEAR_DAYS := 12
## اليوم كلو كم دقيقة حقيقية: اللاعب بيختار (ui/time_panel.gd). 48 = العادي
const DAY_LENGTHS := [2, 5, 10, 20, 48, 90]
const DAY_USUAL := 48
## الشهر الحقيقي عند بداية كل فصل (0 = أول يناير). الخريف يونيو–أكتوبر، الشتا نوفمبر–فبراير، الصيف مارس–مايو
const MONTH_FROM := [5.0, 10.0, 14.0, 17.0]
const START_T := 24.0 + 6.5             # يوم 2 في الخريف، الصباح
## الشكل القديم للعبة: عصر أول الشتا. الاختبارات والصور واقفة عليهو
const FROZEN_HOUR := 15.4
const FROZEN_MONTH := 10.5
const LAT := deg_to_rad(11.45)
const NOON := 11.92                     # نص النهار الشمسي في أبو جبيهة (31.23 شرق، توقيت +2)

## لكل شهر، القيمة في نصو: يناير … ديسمبر
const GREEN := [0.18, 0.10, 0.04, 0.03, 0.15, 0.50, 0.85, 1.0, 1.0, 0.75, 0.42, 0.28]
const WATER := [0.62, 0.48, 0.34, 0.20, 0.15, 0.35, 0.70, 0.95, 1.0, 0.95, 0.85, 0.74]
const STORMS := [0.0, 0.0, 0.03, 0.08, 0.45, 0.70, 0.95, 1.1, 0.95, 0.65, 0.0, 0.0]   # مطرات في اليوم (على شكل أيام المطر في محطة رشاد)
const DUSTS := [0.05, 0.10, 0.35, 0.55, 0.75, 0.60, 0.25, 0.0, 0.0, 0.0, 0.0, 0.0]  # هبوب: أكترو مايو–يوليو

var t := START_T
var running := false                    # main.gd بيشغّلها وقت اللعب بس
var frozen := false
static var day_len := DAY_USUAL         # اختيار اللاعب، محفوظ مع الرحلة
var lag := 0.0                          # كم ساعة زادت من التسريع (calm)
# ---- محسوبة (قراية بس)
var hour := FROZEN_HOUR                 # 0..24
var day := 0                            # اليوم من بداية الرحلة
var season := SHITA
var month := FROZEN_MONTH               # 0..12 (0 = أول يناير)
var sun_dir := Vector3.UP               # ناحية الشمس (x شرق، y فوق، z جنوب)
var moon_dir := Vector3.DOWN
var moon_phase := 0.5                   # 0 = محاق، 0.5 = بدر
var daylight := 1.0                     # 0 ليل … 1 نهار (فجر ومغرب بينهم)
var lamps := 0.0                        # 0..1 الأنوار والنار ولّعت
var green := 0.4                        # خضرة الأرض
var water := 0.85                       # موية الحفاير
var rain := 0.0                         # المطر هسه
var clouds := 0.0                       # غيم المطرة (قبلها وبعدها)
var wet := 0.0                          # بلل الأرض، بينشف بعد المطرة
var dust := 0.0                         # هبوب الغبار
var _tick := 0.0
var _last_hour := -1
var _last_season := -1

func _ready() -> void:
	frozen = not _args().is_empty() and not _args().has("clock")
	refresh()

func _args() -> Dictionary: return DebugShot.args

func _process(dt: float) -> void:
	if running and not frozen:
		var h := minf(dt, 0.5) / 60.0 * rate(hour_of(t))
		t += h; lag += h * (1.0 - 1.0 / fast())
	_tick -= dt
	if _tick <= 0.0: _tick = 0.1 if fast() < 4.0 else 0.05; refresh()

## ساعات اللعبة في الدقيقة الحقيقية (الليل أسرع)
static func rate(h: float) -> float:
	var night := 24.0 - NIGHT_FROM + NIGHT_TO
	return (night / NIGHT_MIN if h >= NIGHT_FROM or h < NIGHT_TO else (24.0 - night) / DAY_MIN) * pace()

## كم مرة أسرع من العادي (0.5 = أبطأ)
static func pace() -> float: return float(DAY_USUAL) / day_len
static func fast() -> float: return maxf(1.0, pace())
## الساعات من غير التسريع: للمهلات والجوع والحاجات البتاخد زمن من إيد اللاعب (مشوار، زول مستنيك). النوم بيتحسب فيها.
## لو اللاعب ما سرّع: زي t بالظبط
func calm() -> float: return t - lag
## الزمن مشى عادي بين قرايتين؟ (أكبر من كده: نوم أو سفر أو حفظة تانية)
static func flowed(h: float) -> bool: return h < 0.2 * fast()
func set_day(n: int) -> void: day_len = n if DAY_LENGTHS.has(n) else DAY_USUAL
## كم دقيقة حقيقية في كم ساعة لعب (تقريباً)
static func real_min(h: float) -> float: return h / 24.0 * day_len

static func hour_of(x: float) -> float: return fposmod(x, 24.0)

## يقدّم الوقت لحدي الساعة دي (نوم أو انتظار). بيرجّع كم ساعة عدّت
func skip_to(h: float) -> float:
	var d := fposmod(h - hour_of(t), 24.0)
	if d < 0.05: d += 24.0
	t += d
	refresh()
	return d

func new_game() -> void: day_len = DAY_USUAL; lag = 0.0; t = START_T; refresh()

func set_t(v: float) -> void: t = maxf(0.0, v); refresh()

func year_day() -> int: return day % YEAR_DAYS
func season_day() -> int: return year_day() % SEASON_DAYS + 1
func is_night() -> bool: return daylight < 0.25
func clock_text() -> String: return text_at(hour)
static func text_at(h: float) -> String:
	var m := int(hour_of(h) * 60.0) / 10 * 10        # كل 10 دقايق، عشان النص ما يتغيّر كل شوية
	return "%d:%02d" % [m / 60, m % 60]
func date_text() -> String: return "%s • يوم %d" % [SEASONS[season], season_day()]
func part_text() -> String:
	var h := hour
	return "الليل" if h < 4.5 or h >= 19.5 else ("الفجر" if h < 6.3 else ("الصباح" if h < 11.0 else ("الضهر" if h < 15.0 else ("العصر" if h < 17.6 else "المغرب"))))

func refresh() -> void:
	var a := _args()
	var x := t
	if frozen:
		x = float(a.get("time", FROZEN_HOUR))
		month = fposmod(float(a.get("month", FROZEN_MONTH)), 12.0)
		var m := month if month >= MONTH_FROM[0] else month + 12.0
		season = KHARIF if m < MONTH_FROM[1] else (SHITA if m < MONTH_FROM[2] else SAYF)
		day = 0
	else:
		day = int(x / 24.0)
		month = month_at(x)
		season = int(fposmod(x / 24.0, YEAR_DAYS) / SEASON_DAYS)
	hour = hour_of(x)
	sun_dir = sun_at(hour, month)
	moon_phase = 0.42 if frozen else fposmod(0.30 + x / 24.0 / 8.0, 1.0)       # دورة القمر 8 أيام لعب
	moon_dir = sun_at(hour - moon_phase * 24.0, fposmod(month + moon_phase * 12.0, 12.0))
	daylight = smoothstep(-0.13, 0.12, sun_dir.y)
	lamps = 1.0 - smoothstep(-0.04, 0.10, sun_dir.y)
	green = curve(GREEN, month)
	water = curve(WATER, month)
	if frozen:
		rain = float(a.get("rain", 0.0)); clouds = rain; wet = rain; dust = float(a.get("dust", 0.0))
	else: _weather(x)
	RenderingServer.global_shader_parameter_set("w_green", green)
	RenderingServer.global_shader_parameter_set("w_wet", wet)
	RenderingServer.global_shader_parameter_set("w_day", daylight)
	RenderingServer.global_shader_parameter_set("w_lamps", lamps)
	RenderingServer.global_shader_parameter_set("w_hour", hour)
	if int(hour) != _last_hour: _last_hour = int(hour); hour_changed.emit(_last_hour)
	if season != _last_season: _last_season = season; season_changed.emit(season)

## الشهر الحقيقي (0..12) في اللحظة دي: كل فصل 4 أيام لعب
static func month_at(x: float) -> float:
	var d := fposmod(x / 24.0, YEAR_DAYS) / SEASON_DAYS
	var s := int(d)
	return fposmod(lerpf(MONTH_FROM[s], MONTH_FROM[s + 1], d - s), 12.0)

static func curve(c: Array, m: float) -> float:
	var f := fposmod(m - 0.5, 12.0)
	var i := int(f) % 12
	return lerpf(c[i], c[(i + 1) % 12], f - floorf(f))

## مكان الشمس الحقيقي في سما أبو جبيهة
static func sun_at(h: float, m: float) -> Vector3:
	var decl := deg_to_rad(-23.44) * cos(TAU * (m / 12.0 + 10.0 / 365.0))
	var ha := (h - NOON) * PI / 12.0
	var up := sin(LAT) * sin(decl) + cos(LAT) * cos(decl) * cos(ha)
	var north := cos(LAT) * sin(decl) - sin(LAT) * cos(decl) * cos(ha)
	return Vector3(-cos(decl) * sin(ha), up, -north).normalized()

# ------------------------------------------------------------------ الجو: دالة في الوقت بس (نفس الساعة = نفس الجو)
static func _rnd(a: int, b: int) -> float: return float(hash(a * 7919 + b * 104729 + 17) % 10007) / 10007.0

## المطرات أو هبوب الغبار القريبة من x: [بداية، مدة]. اليوم مقسوم على 3
static func events(x: float, chances: Array, salt: int, back := 40.0) -> Array:
	var out := []
	for s in range(maxi(0, int((x - back) / 8.0)), int((x + 4.0) / 8.0) + 1):
		var at := s * 8.0 + _rnd(s, salt + 1) * 5.0
		if _rnd(s, salt) < curve(chances, month_at(at)) / 3.0: out.append([at, 1.0 + _rnd(s, salt + 2) * 1.6])
	return out

func _weather(x: float) -> void:
	rain = 0.0; clouds = 0.0; wet = 0.0; dust = 0.0
	for e: Array in events(x, STORMS, 11):
		var a: float = x - e[0]
		var n: float = e[1]
		rain = maxf(rain, smoothstep(0.0, 0.3, a) * (1.0 - smoothstep(n - 0.4, n, a)))
		clouds = maxf(clouds, smoothstep(-1.5, 0.0, a) * (1.0 - smoothstep(n, n + 1.5, a)))
		if a > 0.0: wet = maxf(wet, smoothstep(0.0, 0.5, a) * (1.0 - smoothstep(n + 1.0, n + 14.0, a)))
	for e: Array in events(x, DUSTS, 87, 10.0):
		var a: float = x - e[0]
		var n: float = e[1]
		dust = maxf(dust, smoothstep(0.0, 0.5, a) * (1.0 - smoothstep(n - 0.5, n, a)))
	dust *= 1.0 - rain
