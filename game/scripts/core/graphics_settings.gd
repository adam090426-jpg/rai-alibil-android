class_name GraphicsSettings
extends RefCounted
## إعدادات الرسوميات: بتعرف التلفون براها (الرام + كرت الشاشة)، وتختار المستوى والفريمات، وتحفظ اختيار اللاعب.
## الشاشة: ui/settings_panel.gd. الأرقام: quality.gd. التطبيق وقت اللعب: main.gd (apply_graphics).
##
## للتجربة:  --tier=0..3   --fps=30|60|90   --ram=4 --gpu="PowerVR GE8320" (تلفون مزيّف)   --hz=90   --adapt
## أي تشغيل بأوامر تجربة ما بيقرا ملف اللاعب ولا بيكتب فيه (إلا --cfg=مسار: ملف تجربة).

const PATH := "user://graphics.cfg"
const MODES := ["auto", "low", "medium", "high", "ultra"]
const FPS_CHOICES := [0, 30, 60, 90]          # 0 = تلقائي

static var mode := "auto"
static var fps := 0
static var ram_gb := 0.0                      # 0 = ما معروف
static var gpu := ""
static var model := ""
static var refresh := 60.0
## الاتعلّمناه من القياس في الوضع التلقائي (-1 / 0 = لسه)
static var learned_tier := -1
static var learned_fps := 0
static var learned_lean := false
static var frail := false                     # تلفون ضعيف: «خفيف» بيبقى «خفيف شديد» (Quality.lean)
static var told := ""                         # آخر اختيار ورّيناهو للاعب (main._tell_device)
const CTLS := ["arrows", "wheel", "tilt", "buttons", "stick"]
static var moto_ctl := "arrows"             # تحكم السواقة: الشرح في player._drive_moto
static var buzz := true                      # هزّة التلفون (core/haptic.gd)
## الصفحة التانية من الإعدادات. القيمة الأولى المكتوبة هنا = اللعبة زي ما كانت
const LEVELS := [0.0, 0.4, 1.0, 1.6]          # مقفول، واطي، عادي، عالي
static var people_vol := 2                    # أصوات الأماكن والناس (core/sounds.gd)
static var vehicle_vol := 2                   # أصوات المركبات
static var mute := false
static var bright_night := false              # ليل منوّر (world/day_sky.gd)
static var crowd := 1                         # زحمة الشوارع: 0 خفيفة، 1 عادية، 2 زحمة (traffic.gd و walkers.gd)
static var steer := 1                         # سرعة الدركسون: 0 هادي، 1 عادي، 2 سريع
static var inside := false                    # الكاميرا جوه العربية، في مقعد السواق (actors/cockpit.gd). ما من الرحلة، فما في ملف الحفظ
static var north_up := false                  # الخريطة الصغيرة: الشمال فوق طوالي، بدل ما تلف معاك
static func crowd_k() -> float: return [0.5, 1.0, 1.4][crowd] * (0.6 if cool.level >= 2 or Quality.lean() else 1.0)
static func steer_k() -> float: return [0.65, 1.0, 1.45][steer]
static var coached := false                   # شاف دليل أول مرة (ui/coach.gd)
static var on_change := Callable()            # main.gd: بيطبّق التغيير على اللعبة الشغالة
static var boot_tier := -1                    # المستوى اللي العالم اتبنى بيهو
static var _booted := false

# ------------------------------------------------------------------ التخمين
## المستوى المناسب من الرام (بالجيجا العشرية، 0 = ما معروف) واسم كرت الشاشة. دالة صافية عشان تتجرّب براها.
## ما بترجّع ULTRA أبداً: ده اختيار اللاعب بس.
static func guess(ram: float, gpu_name: String) -> int:
	var t := Quality.MEDIUM
	if ram > 0.0: t = Quality.LOW if ram <= 4.5 else (Quality.MEDIUM if ram <= 7.0 else Quality.HIGH)
	var g := gpu_name.to_lower()
	if g.contains("apple") and ram > 3.2: t = maxi(t, Quality.MEDIUM)      # الآيفون 4 جيجا كرتو قوي
	return mini(t, gpu_cap(g))

## أعلى مستوى يتحملو الكرت (الرام الكتيرة ما بتقوّي كرت ضعيف)
static func gpu_cap(gpu_name: String) -> int:
	var g := gpu_name.to_lower()
	var n := _number_after(g, "adreno")
	if n > 0:
		if n < 600 or n == 702: return Quality.LOW
		if n < 620: return Quality.MEDIUM
	if g.contains("powervr"):
		for k in ["ge8", "sgx", "rogue g6", "gx6"]: if g.contains(k): return Quality.LOW
		return Quality.MEDIUM
	if g.contains("mali"):
		for k in ["mali-t", "mali-4", "mali-g31", "mali-g51"]: if g.contains(k): return Quality.LOW
		for k in ["mali-g52", "mali-g57"]: if g.contains(k): return Quality.MEDIUM
	if g.contains("intel"): return Quality.MEDIUM                 # لابتوب بشاشة لمس
	return Quality.HIGH

static func _number_after(s: String, word: String) -> int:
	var i := s.find(word)
	if i < 0: return 0
	var d := ""
	for j in range(i + word.length(), s.length()):
		if s[j].is_valid_int(): d += s[j]
		elif d != "": break
	return int(d) if d != "" else 0

## الفريمات التلقائية
static func guess_fps(t: int, ram: float, hz: float) -> int:
	if t <= Quality.LOW: return 30
	if t >= Quality.HIGH and ram >= 11.0 and hz >= 89.0: return 90
	return 60

## تلفون ضعيف فعلاً (زي A12): رام 4 أو أقل مع كرت ضعيف، أو رام 3 مهما كان الكرت
static func weak(ram: float, gpu_name: String) -> bool:
	if ram <= 0.0 or gpu_name.to_lower().contains("apple"): return false
	return ram <= 3.2 or (ram <= 4.5 and gpu_cap(gpu_name) == Quality.LOW)

static func _look() -> void:
	frail = Quality.mobile() and (weak(ram_gb, gpu) or learned_lean or DebugShot.args.has("lean"))

# ------------------------------------------------------------------ البداية
static func boot() -> void:
	if _booted: return
	_booted = true
	var a: Dictionary = DebugShot.args
	var bytes := int(OS.get_memory_info().get("physical", -1))
	ram_gb = bytes / 1e9 if bytes > 0 else 0.0                    # الرام الحقيقية بس (الموسّعة من التخزين ما محسوبة)
	gpu = RenderingServer.get_video_adapter_name()
	model = OS.get_model_name()
	refresh = DisplayServer.screen_get_refresh_rate()
	if refresh <= 0.0: refresh = 60.0
	if a.has("ram"): ram_gb = float(a["ram"]); model = "test"
	if a.has("gpu"): gpu = a["gpu"]
	if a.has("hz"): refresh = float(a["hz"])
	if a.has("fps"): fps = int(a["fps"])
	if a.has("tier"): mode = MODES[clampi(int(a["tier"]), 0, 3) + 1]
	if a.is_empty() or a.has("cfg"): _load()
	_look()
	Sounds.apply()
	print("graphics: ram %.1f GB, gpu %s, %.0f Hz -> mode %s, tier %d, fps %d" % [ram_gb, gpu, refresh, mode, wanted_tier(), target_fps()])

static func start_tier() -> int:
	boot()
	boot_tier = wanted_tier()
	return boot_tier

static func _path() -> String: return DebugShot.args.get("cfg", PATH)

static func _load() -> void:
	var c := ConfigFile.new()
	if c.load(_path()) != OK: return
	var m := str(c.get_value("graphics", "mode", "auto"))
	mode = m if MODES.has(m) else "auto"
	var f := int(c.get_value("graphics", "fps", 0))
	fps = f if FPS_CHOICES.has(f) else 0
	var ct := str(c.get_value("controls", "drive", "arrows"))          # مفتاح جديد: التحكم القديم كان الكل حافظو
	moto_ctl = ct if CTLS.has(ct) else "arrows"
	buzz = c.get_value("controls", "buzz", true) != false
	coached = c.get_value("controls", "coached", false) is bool and c.get_value("controls", "coached", false)
	people_vol = _level(c, "sound", "people", 2, 3); vehicle_vol = _level(c, "sound", "vehicles", 2, 3)
	mute = c.get_value("sound", "mute", false) is bool and c.get_value("sound", "mute", false)
	bright_night = c.get_value("comfort", "bright_night", false) is bool and c.get_value("comfort", "bright_night", false)
	inside = c.get_value("comfort", "inside", false) is bool and c.get_value("comfort", "inside", false)
	north_up = c.get_value("comfort", "north_up", false) is bool and c.get_value("comfort", "north_up", false)
	crowd = _level(c, "comfort", "crowd", 1, 2); steer = _level(c, "comfort", "steer", 1, 2)
	PadLayout.read(c.get_value("controls", "size", "medium"), c.get_value("controls", "left", false), c.get_value("controls", "moved", {}))
	told = str(c.get_value("graphics", "told", ""))
	# المتعلّم بيتنسي مع كل نسخة جديدة من اللعبة (ممكن تكون بقت أخف)
	if str(c.get_value("learned", "version", "")) == UpdateCheck.version_text():
		learned_tier = clampi(int(c.get_value("learned", "tier", -1)), -1, Quality.HIGH)
		learned_fps = int(c.get_value("learned", "fps", 0))
		learned_lean = c.get_value("learned", "lean", false) is bool and c.get_value("learned", "lean", false)

static func _level(c: ConfigFile, a: String, k: String, def: int, top: int) -> int:
	var v: Variant = c.get_value(a, k, def)
	return clampi(int(v), 0, top) if v is int or v is float else def

static func _save() -> void:
	if not DebugShot.args.is_empty() and not DebugShot.args.has("cfg"): return
	var c := ConfigFile.new()
	c.set_value("graphics", "mode", mode)
	c.set_value("graphics", "fps", fps)
	c.set_value("learned", "version", UpdateCheck.version_text())
	c.set_value("learned", "tier", learned_tier)
	c.set_value("learned", "fps", learned_fps)
	c.set_value("learned", "lean", learned_lean)
	c.set_value("graphics", "told", told)
	c.set_value("controls", "drive", moto_ctl)
	c.set_value("controls", "buzz", buzz)
	c.set_value("controls", "coached", coached)
	for e: Array in [["sound", "people", people_vol], ["sound", "vehicles", vehicle_vol], ["sound", "mute", mute], ["comfort", "bright_night", bright_night],
			["comfort", "north_up", north_up], ["comfort", "inside", inside], ["comfort", "crowd", crowd], ["comfort", "steer", steer]]: c.set_value(e[0], e[1], e[2])
	c.set_value("controls", "size", PadLayout.size)
	c.set_value("controls", "left", PadLayout.left)
	c.set_value("controls", "moved", PadLayout.moved)
	c.save(_path())

# ------------------------------------------------------------------ المطلوب الآن
static func auto_tier() -> int:
	var a: Dictionary = DebugShot.args
	if not Quality.mobile(): return Quality.ULTRA
	if not a.is_empty() and not a.has("ram") and not a.has("gpu") and not a.has("adapt"): return Quality.MEDIUM      # اختبارات --mobile
	var t := guess(ram_gb, gpu)
	return mini(t, learned_tier) if learned_tier >= 0 else t

static func wanted_tier() -> int:
	return auto_tier() if mode == "auto" else MODES.find(mode) - 1

## سقف الفريمات. 0 = من غير سقف (كمبيوتر في التلقائي، والاختبارات)
static func target_fps() -> int:
	if fps > 0: return fps if cool.level < 3 else mini(fps, 30)      # اختيار اللاعب بنمشي عليهو، إلا لو التلفون سخن شديد
	var a: Dictionary = DebugShot.args
	if not Quality.mobile() or (not a.is_empty() and not a.has("ram") and not a.has("gpu") and not a.has("adapt")): return 0
	var t := guess_fps(wanted_tier(), ram_gb, refresh)
	if learned_fps > 0: t = mini(t, learned_fps)
	return mini(t, [90, soft_fps(refresh), 30, 30][cool.level])

## فريمات الراحة لما التلفون يدفا: قسمة صحيحة من سرعة الشاشة عشان الحركة تفضل متساوية (45 في شاشة 90، و40 في 120)
static func soft_fps(hz: float) -> int: return 48 if hz >= 140.0 else (40 if hz >= 115.0 else (45 if hz >= 85.0 else 30))

static func fps_options() -> Array:
	return FPS_CHOICES.filter(func(f: int) -> bool: return f < 90 or refresh >= 89.0)

# ------------------------------------------------------------------ اختيار اللاعب
static func set_mode(m: String) -> void:
	if not MODES.has(m): return
	mode = m; _chosen()

static func set_fps(f: int) -> void:
	if not fps_options().has(f): return
	fps = f; _chosen()

static func set_moto_ctl(m: String) -> void:
	moto_ctl = m; _save()

static func save_pad() -> void: _save()

static func set_coached(on: bool) -> void:
	if coached != on: coached = on; _save()

static func set_buzz(on: bool) -> void:
	buzz = on; _save()
	Haptic.tap()

static func set_people_vol(n: int) -> void: people_vol = n; _save(); Sounds.apply()
static func set_vehicle_vol(n: int) -> void: vehicle_vol = n; _save(); Sounds.apply()
static func set_mute(on: bool) -> void: mute = on; _save(); Sounds.apply()
static func set_bright_night(on: bool) -> void: bright_night = on; _save()
static func set_inside(on: bool) -> void: inside = on; _save()
static func set_north_up(on: bool) -> void: north_up = on; _save()
static func set_crowd(n: int) -> void: crowd = n; _save()
static func set_steer(n: int) -> void: steer = n; _save()

## «إعادة تعيين الإعدادات»: كل حاجة في شاشة الإعدادات زي أول مرة. الرحلات و«شاف الدليل» ما بيتلمسو
static func reset() -> void:
	mode = "auto"; fps = 0; moto_ctl = "arrows"; buzz = true
	people_vol = 2; vehicle_vol = 2; mute = false
	bright_night = false; crowd = 1; steer = 1; inside = false; north_up = false
	PadLayout.reset()
	Sounds.apply()
	_chosen()

static func _chosen() -> void:
	learned_tier = -1; learned_fps = 0; learned_lean = false        # اللاعب غيّر رأيو: نقيس من جديد
	_save(); _notify()

static func _notify() -> void:
	_look()
	Quality.tier = wanted_tier()
	if on_change.is_valid(): on_change.call()

## التلفون ما قادر حتى بأقل دقة: ننزل خطوة في الحاجات التلقائية بس. الفريمات أول (30 ثابتة أريح من 45 مهزوزة)
## وبعدها المستوى. remember = نحفظها للمرة الجاية (بس لو التلفون لسه بارد، عشان سخانة يوم واحد ما تثبت).
static func step_down(remember: bool) -> bool:
	var t := target_fps()
	if fps == 0 and t > 30: learned_fps = 60 if t > 60 else 30
	elif mode == "auto" and Quality.tier > Quality.LOW: learned_tier = Quality.tier - 1
	elif Quality.tier == Quality.LOW and not frail: learned_lean = true      # حتى لو اللاعب اختار «خفيف» براهو: دا أخف منو
	else: return false
	if remember: _save()
	_notify()
	return true

# ------------------------------------------------------------------ للشاشة
## حاجات اتبنت مع العالم وما بتتغيّر إلا لما اللعبة تفتح من جديد (كثافة الشجر وموديل الراعي)
static func needs_restart() -> bool: return boot_tier >= 0 and boot_tier != Quality.tier

static func describe() -> String:
	var parts: Array[String] = []
	var ram := ram_text()
	if Quality.mobile():
		parts.append("تلفونك %s" % model if model != "" and model != "GenericDevice" else "تلفونك")
	else: parts.append("جهازك كمبيوتر")
	if ram != "": parts.append("رام %s جيجا" % ram)
	parts.append("المستوى %s" % Quality.name_text())
	var f := target_fps()
	if f > 0: parts.append("%d فريم" % f)
	return "  •  ".join(parts)

## أول مرة (أو لو الاختيار اتغيّر): سطر واحد بيقول عرفنا تلفونك كيف واخترنا شنو. فاضي = ما في جديد
static func news() -> String:
	if not Quality.mobile() or mode != "auto": return ""
	var now := "%s|%d|%d" % [model, Quality.key(), target_fps()]
	if now == told: return ""
	told = now; _save()
	var r := ram_text()
	return "%sاخترنا ليك «%s»%s" % ["تلفونك رام %s جيجا: " % r if r != "" else "", Quality.name_text(), " و%d فريم" % target_fps() if target_fps() > 0 else ""]

static func ram_text() -> String:
	if ram_gb <= 0.0: return ""
	for n in [2, 3, 4, 6, 8, 12, 16, 24]: if ram_gb <= n * 1.04: return "%d" % n
	return "%d" % roundi(ram_gb)


static var cool := Cool.new()

## حرارة التلفون (PhoneMeter.heat: 0 عادي، 1 دافي، 2 سخن شوية، 3+ سخن، −1 ما معروفة) ← درجة التخفيف:
## 1 = فريمات أهدى، 2 = 30 فريم ودقة أقل وزحمة أخف، 3 = أقل دقة ومن غير ضل. لما يبرد بنرجع درجة كل 3 دقايق، لحدي 1 بس:
## التلفون الدفا مرة بـ 60 بيدفا تاني، فما بنتأرجح. حساب صافي عشان يتجرّب (extras_test --part=heat)
class Cool:
	const BLIND := 480.0                  # ما بنعرف الحرارة (أندرويد قديم): بعد 8 دقايق لعب بنهدّي براها
	const CALM := 180.0
	var level := 0
	var _calm := 0.0
	func feed(heat: int, played: float, dt: float) -> bool:
		var want := mini(heat, 3) if heat >= 0 else (1 if played > BLIND else 0)
		if want > level: level = want; _calm = 0.0; return true
		if want == level or level <= 1: _calm = 0.0; return false
		_calm += dt
		if _calm < CALM: return false
		_calm = 0.0; level -= 1
		return true

## بيقرر متين الدقة تنزل أو تطلع، من متوسط الفريمات في كل نافذة قياس (3 ثواني). حساب صافي من غير عُقد.
## بما إن الفريمات مسقوفة على الهدف، ما بنقدر نعرف «فاضل كم قوة»: بنجرّب درجة فوق، ولو ما نفعت بنرجع
## وبنستنى 3 أضعاف الزمن قبل التجربة الجاية. فما بيتأرجح، ولو التلفون سخن وبرد بيرجع بالراحة.
class Adapt:
	enum {STAY, LINES, TOO_SLOW}
	const SLOW := 0.85                    # أقل من كدا من الهدف = بطيء
	const FINE := 0.95
	## الدقة ما بتطلع فوق البداية (كانت بتطلع 720 ← 900 لحدي ما الكرت يشتغل بآخر قوتو طول الوقت، ودا كان بيسخّن التلفون)
	var levels: Array = [720.0]
	var lv := 0
	var top := 0
	var need := 4                         # كم نافذة كويسة قبل ما نجرّب درجة فوق
	var _bad := 0
	var _good := 0

	func lines() -> float: return levels[lv]

	## native = سطور الشاشة الحقيقية: الدرجات الفوقها ما ليها معنى
	func setup(tier: int, native: float, warm := 0) -> void:
		levels = Quality.lines(tier)
		lv = Quality.lines_start(tier)
		top = 0 if warm >= 3 else maxi(0, lv - (1 if warm == 2 else 0))      # القوة الفاضلة برودة وبطارية
		while top > 0 and float(levels[top - 1]) >= native: top -= 1
		lv = mini(lv, top)
		_bad = 0; _good = 0

	func feed(fps: float, target: int) -> int:
		var r := fps / (float(target) if target > 0 else 60.0)
		if r < SLOW:
			_good = 0
			_bad += 2 if r < 0.6 else 1
			if _bad < 2: return STAY      # نافذة واحدة ممكن تكون بلاطة بتتبني
			_bad = 0
			if lv == 0: return TOO_SLOW
			lv -= 1
			need = mini(need * 3, 400)
			return LINES
		_bad = 0
		if r < FINE: _good = 0; return STAY
		_good += 1
		if lv >= top or _good < need: return STAY
		_good = 0; lv += 1
		return LINES
