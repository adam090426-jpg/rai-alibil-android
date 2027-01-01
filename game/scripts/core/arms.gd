class_name Arms
extends RefCounted
## السلاح والدم (طلب صاحب اللعبة 2027-01-01): شنو عندو، وكم طلقة، ودمو كم، ومتاجر السلاح. الضرب نفسو في actors/gunfight.gd.
## الحالة: SaveGame.session["life"]["arms"] = {own: [ids], mag: {id: في الخزنة}, ammo: {id: في الجيب}, cur: آخر سلاح، hp: 0..100}. مفتاح جديد بس، الحفظات القديمة بتشتغل.
## الأشكال والأسماء عامة، ما ماركات. الأسعار والأرقام تقديرية لحدي ما يأكدها صاحب اللعبة.

## dmg للطلقة الواحدة، every ثانية بين الطلقات، auto بيضرب والزرار مضغوط، spread زاوية التبعتر (راديان)، two يدين
const GUNS := {
	"pistol": {"name": "مسدس", "short": "مسدس", "price": 3500, "dmg": 34.0, "every": 0.26, "mag": 12, "range": 60.0, "shots": 1, "spread": 0.010, "auto": false, "two": false, "reload": 1.3, "kick": 0.020, "box": 24, "box_price": 120, "most": 120, "sound": "gun_pistol", "tip": Vector3(0, 0.050, 0.17)},
	"shotgun": {"name": "بندقية خرطوش", "short": "خرطوش", "price": 6000, "dmg": 17.0, "every": 0.90, "mag": 5, "range": 30.0, "shots": 7, "spread": 0.050, "auto": false, "two": true, "reload": 2.0, "kick": 0.050, "box": 10, "box_price": 150, "most": 50, "sound": "gun_shotgun", "stock": 0.36, "tip": Vector3(0, 0.046, 0.67), "fore": Vector3(0, 0.010, 0.27)},
	"rifle": {"name": "رشاش", "short": "رشاش", "price": 12000, "dmg": 26.0, "every": 0.115, "mag": 30, "range": 110.0, "shots": 1, "spread": 0.014, "auto": true, "two": true, "reload": 1.8, "kick": 0.014, "box": 60, "box_price": 260, "most": 240, "sound": "gun_rifle", "stock": 0.316, "tip": Vector3(0, 0.034, 0.64), "fore": Vector3(0, 0.012, 0.25)},
}
const IDS := ["pistol", "shotgun", "rifle"]
## متاجر السلاح: دكانين موجودين أصلاً في شوارع السوق (مكان الزبون قدام الباب). ما في مبنى جديد
const SHOPS: Array[Vector2] = [Vector2(-879.2191, 1467.599), Vector2(-982.3716, 1629.412)]
const SHOP_NAME := "متجر السلاح"
const HOURS := [7.0, 20.0]
const CARE := 150                        # علاج المستشفى
const REST_T := 7.0                      # ثواني من غير إصابة، وبعدها الدم بيرجع شوية
const REST_TO := 50.0                    # براهو بيرجع لحدي هنا، والباقي بالأكل والنوم

var life: Living
var _calm := 0.0

func _init(l: Living) -> void: life = l

static func fix(v: Variant) -> Dictionary:
	var raw := SaveGame._dict(v)
	var s := raw.duplicate(true)
	var own := []
	if raw.get("own") is Array: for e: Variant in raw["own"]: if e is String and GUNS.has(e) and not own.has(e): own.append(e)
	s["own"] = own
	var mag := SaveGame._dict(raw.get("mag")); var ammo := SaveGame._dict(raw.get("ammo"))
	s["mag"] = {}; s["ammo"] = {}
	for id: String in GUNS:
		s["mag"][id] = int(clampf(SaveGame._num(mag.get(id), 0.0), 0.0, GUNS[id]["mag"]))
		s["ammo"][id] = int(clampf(SaveGame._num(ammo.get(id), 0.0), 0.0, GUNS[id]["most"]))
	var cur := SaveGame._str(raw.get("cur"))
	s["cur"] = cur if own.has(cur) else ("" if own.is_empty() else own[0])
	s["hp"] = clampf(SaveGame._num(raw.get("hp"), 100.0), 0.0, 100.0)
	return s

func st() -> Dictionary: return life.d()["arms"]
func own(id: String) -> bool: return st()["own"].has(id)
func list() -> Array: return IDS.filter(func(id: String) -> bool: return own(id))
func cur() -> String: return st()["cur"]
func hp() -> float: return st()["hp"]
func mag(id: String) -> int: return st()["mag"][id]
func ammo(id: String) -> int: return st()["ammo"][id]

# ------------------------------------------------------------------ المتجر
static func shop_at(p: Vector2) -> bool: return SHOPS.any(func(q: Vector2) -> bool: return q.distance_to(p) < 1.0)
static func open_now() -> bool: return WorldClock.hour >= HOURS[0] and WorldClock.hour < HOURS[1]

## "" = تم
func buy(id: String) -> String:
	if own(id): return "عندك خلاص"
	var g: Dictionary = GUNS[id]
	if life.money() < g["price"]: return "ناقصك %s جنيه" % UiKit.num(g["price"] - life.money())
	life.add(-int(g["price"]), g["name"])
	st()["own"].append(id)
	st()["mag"][id] = g["mag"]; st()["cur"] = id
	life.changed.emit()
	return ""

func buy_ammo(id: String) -> String:
	if not own(id): return "اشتري السلاح أول"
	var g: Dictionary = GUNS[id]
	if ammo(id) >= g["most"]: return "شايل كفايتك"
	if not life.add(-int(g["box_price"]), "رصاص " + g["name"]): return "قروشك ما كفّت"
	st()["ammo"][id] = mini(g["most"], ammo(id) + g["box"])
	life.changed.emit()
	return ""

# ------------------------------------------------------------------ الرصاص
func spend(id: String) -> bool:
	if mag(id) <= 0: return false
	st()["mag"][id] -= 1
	return true

func can_load(id: String) -> bool: return mag(id) < GUNS[id]["mag"] and ammo(id) > 0
func load_gun(id: String) -> void:
	var n := mini(GUNS[id]["mag"] - mag(id), ammo(id))
	st()["mag"][id] += n; st()["ammo"][id] -= n

# ------------------------------------------------------------------ الدم
## true = خلص دمو
func hurt(n: float) -> bool:
	_calm = 0.0
	st()["hp"] = maxf(0.0, hp() - n)
	return hp() <= 0.0

func heal(n: float) -> void: st()["hp"] = minf(100.0, hp() + n)

func tick(dt: float) -> void:
	_calm += dt
	if _calm > REST_T and hp() > 0.0 and hp() < REST_TO: st()["hp"] = minf(REST_TO, hp() + 2.5 * dt)

## أقرب مكان علاج: المستشفى أو مركز طبي (الخريطة)
static func care(p: Vector2) -> Dictionary:
	var best := {}
	var bd := 1e9
	for f: Dictionary in WorldData.facilities:
		var d := p.distance_to(Vector2(f["x"], f["z"]))
		if f["kind"] == "health" and d < bd: bd = d; best = f
	return best
