extends Node
## WorldData (autoload): بيانات العالم من res://data/world.json + الارتفاعات + المسافات.
## أي نظام محتاج يعرف «الأرض هنا كيف؟» بيسأل هنا: get_height / road_dist / khor_dist / place_name ...
##
## الخريطة بالمقاس الحقيقي (1 وحدة = 1 متر، x شرق، z جنوب) — 18.6 × 18.6 كم حول أبو جبيهة.
## عشان كدا الأرض ما بتتحسب كلها مرة واحدة: بتتقسم «بلاطات» 300 م، وكل بلاطة بتتحسب لما نحتاجها
## (WorldBuilder بيبني البلاطات القريبة من اللاعب بس). المسافة للطرق والخيران بتتحسب من «شبكة مقاطع».

const TILE := 300.0          # ضلع البلاطة (متر)
const CELL := 5.0            # دقة شبكة الأرض
const TN := 60               # خلايا في ضلع البلاطة (TILE / CELL)
const TA := TN + 3           # نقاط الضلع مع «حاشية» خلية من كل جهة (للنورمال)
const SH := 64.0             # خلية شبكة المقاطع
const HASH_M := 60.0         # كل مقطع بيتسجّل في الخلايا لحد 60 م منه
const ROAD_R := 14.0         # أبعد مسافة من الطريق بتأثر في الأرض
const KHOR_R := 36.0
const BED := 6.0             # نص عرض «قاع» الخور المرجعي
const STREET_HW := 3.4       # نص عرض شارع المدينة (المرجع لكل الطرق)
const PLAY_MARGIN := 25.0    # اللاعب ما بيقرّب من حافة الخريطة أكتر من كدا
const CAM_MARGIN := 4.0      # والكاميرا جوه الحدود دايماً
const MAX_TILES := 220       # أقصى عدد بلاطات ارتفاع في الذاكرة

var data: Dictionary
var meta: Dictionary
var min_x := -800.0
var max_x := 800.0
var min_z := -800.0
var max_z := 800.0
var HALF := 800.0            # أكبر نص عرض (للفهرسة بس)
var sectors: Dictionary      # world.json.sectors (tools/build_settlements.js)
var town: Dictionary         # sectors.town_core — نقطة المدينة في OSM
var market_rows: Array = []  # توسعة السوق: صفوف (world/market_rows.gd)، وأجزاؤها بأسمائها
var market_parts: Array = []
var stations: Array = []     # المواقف التلاتة (tools/stations.js، world/station_yard.gd). دكاكينها بتدخل مع market_rows
var market: Dictionary       # sectors.market_district (مستطيل: x z w d ry)
var districts: Array = []    # الأحياء المفصّلة (rect + plots + lanes)
var facilities: Array = []   # مدارس ومباني عامة (مستطيل x z w d ry + blocks) — FacilityBuilder
var sports_fields: Array = [] # الملاعب (مستطيل: x z w d ry + pitch) — StadiumBuilder
var villages: Array = []     # الحِلَل الحقيقية (OSM)
var camps: Array = []        # فرقان الرحّل (على حواف الخيران)
var settle: Array = []       # الحِلَل + الفرقان
var jebels: Array = []       # فاضية لحدي ما يجي ارتفاع حقيقي (SRTM)
var hafirs: Array = []       # الحفاير
var fields: Array = []       # فاضية (المشاريع القديمة اتشالت)
var planted: Array = []      # الجناين المزروعة: من orchards، ومعاها plan و tracks (OrchardBuilder)
var orchards: Array = []     # [{name, poly: PackedVector2Array, bb: Rect2}]
var res_polys: Array = []    # [{poly, bb, core}]
# الحيشان: 6 أرقام لكل حوش = x z w d ry kind (local +z = جهة الباب/الشارع)
var plots := PackedFloat32Array()
var plot_h0 := PackedFloat32Array()   # ارتفاع أرض الحوش (مسطّحة)
var plot_hash := {}                   # Vector2i(خلية 16 م) → [رقم الحوش] (آخر رقم = السوق)
var plot_tiles := {}                  # بلاطة → [رقم الحوش]
const PH := 16.0
var roads: Array = []        # [{id, name, kind, hw, pts (خام), dense, cum, exit, exit_at}]
var khors: Array = []        # [{id, name, hw, pts, dense}]
var road_runs := {}          # بلاطة → [[رقم الطريق، أول نقطة، آخر نقطة]] من dense
var khor_runs := {}
var nav := AStar2D.new()
var nav_ids := {}            # id في world.json → رقم في AStar2D

# شبكة المقاطع
var rs_a := PackedVector2Array()
var rs_b := PackedVector2Array()
var rs_off := PackedFloat32Array()
var rs_road := PackedInt32Array()
var ks_a := PackedVector2Array()
var ks_b := PackedVector2Array()
var ks_off := PackedFloat32Array()
var ks_khor := PackedInt32Array()
var rhash := {}              # Vector2i → Array[int]
var khash := {}

var tiles := {}              # Vector2i → {h, rd, kd, o, t}
var _tick := 0
var rng := RandomNumberGenerator.new()
var built := false

var n_base: FastNoiseLite
var n_dune: FastNoiseLite
var n_rock: FastNoiseLite
var n_clay: FastNoiseLite
var n_qoz: FastNoiseLite
var n_qoz2: FastNoiseLite
var n_grass: FastNoiseLite
var n_green: FastNoiseLite
var n_dens: FastNoiseLite

# ألوان الأرض (sRGB)
const COL := {
	"clay": Color("7d5c44"), "clay_dark": Color("5c4434"), "qoz": Color("a65a30"), "qoz_sand": Color("c98a50"),
	"grass": Color("bfa255"), "green": Color("6c7b38"), "rock": Color("8d7d70"), "dust": Color("bca686"), "litter": Color("97805f"),
	"yard": Color("ad9e82"), "town": Color("9a8c72"), "mud": Color("6e523a"), "wet": Color("5f7a3a"),
	"khor": Color("dcb880"), "field": Color("5a4030"),
}

static func ss(e0: float, e1: float, x: float) -> float:
	var t: float = clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func _mk(seed_v: int, freq: float, oct: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = oct
	return n

static func f01(n: FastNoiseLite, x: float, z: float) -> float:
	return n.get_noise_2d(x, z) * 0.5 + 0.5

# ------------------------------------------------------------------ تحميل
func load_data() -> void:
	var f := FileAccess.open("res://data/world.json", FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())
	for k in ["meta", "bounds", "corridors", "zones_placeholder", "navigation"]:
		if not data.has(k): push_error("world.json: missing '%s' (run node tools/validate_world.js)" % k)
	meta = data["meta"]
	var b: Dictionary = data["bounds"]
	var s: float = meta["scaleMetersPerUnit"]
	if not is_equal_approx(s, 1.0):
		push_warning("world.json: scaleMetersPerUnit=%s — the game assumes metric units (1.0)" % s)
	min_x = b["minX"]; max_x = b["maxX"]; min_z = b["minZ"]; max_z = b["maxZ"]
	HALF = maxf(maxf(-min_x, max_x), maxf(-min_z, max_z))
	rng.seed = int(data["seed"])
	sectors = data.get("sectors", {})
	town = sectors.get("town_core", {"name": "أبو جبيهة", "short": "أبو جبيهة", "x": 0.0, "z": 0.0})
	market = sectors.get("market_district", {})
	market_rows = market.get("more", {}).get("rows", [])
	market_parts = market.get("more", {}).get("parts", [])
	stations = sectors.get("stations", {}).get("list", [])
	market_rows = market_rows.duplicate()
	for yd: Dictionary in stations: market_rows.append_array(yd["rows"])
	sports_fields = sectors.get("sports_fields", [])
	facilities = sectors.get("facilities", [])
	villages = sectors.get("villages", [])
	camps = sectors.get("nomad_camps", [])
	settle = villages + camps
	hafirs = sectors.get("water_basins", [])
	for d in sectors.get("districts", []):
		if d.get("detail", "") == "full": districts.append(d)
	for r in sectors.get("residential_sectors", []):
		var poly := _pts(r["polygon"])
		res_polys.append({"poly": poly, "bb": _rect_of(poly), "core": r.get("isTownCore", false)})
	for o in sectors.get("orchards", []):
		var poly := _pts(o["polygon"])
		orchards.append({"name": "جنينة", "poly": poly, "bb": _rect_of(poly)})
		if o.has("plan"):
			var e: Dictionary = orchards[-1]
			e["id"] = o["id"]; e["plan"] = o["plan"]
			e["tracks"] = (o["plan"]["tracks"] as Array).map(func(l: Array) -> PackedVector2Array: return _pts(l))
			_orchard_cells(e)
			planted.append(e)
	n_base = _mk(11, 0.0022, 4); n_dune = _mk(12, 0.02, 3); n_rock = _mk(13, 0.04, 3)
	n_clay = _mk(14, 0.006, 3); n_qoz = _mk(15, 0.003, 3); n_qoz2 = _mk(16, 0.01, 2)
	n_grass = _mk(17, 0.012, 3); n_green = _mk(18, 0.02, 2); n_dens = _mk(19, 0.006, 3)
	for v in settle: v["h0"] = base_height(v["x"], v["z"])
	for h in hafirs: h["h0"] = base_height(h["x"], h["z"])
	for sf in sports_fields: sf["h0"] = base_height(sf["x"], sf["z"])
	for fc in facilities: fc["h0"] = base_height(fc["x"], fc["z"])
	for d in districts:
		var r: Dictionary = d["rect"]
		r["h0"] = base_height(r["x"], r["z"])
		r["c"] = cos(float(r["ry"])); r["s"] = sin(float(r["ry"]))
	_hash_rects()
	for fc in facilities:                                    # مؤسسات الأحياء (2026-12-31): على مستوى أرض الحي حوالينها، والجيران ما بيميلوا
		if not fc["source"] in ["map_seen", "game_design"]: continue
		var dm := district_mask(fc["x"], fc["z"])
		fc["h0"] = lerpf(fc["h0"], dm.y, dm.x); fc["soft"] = true
	_load_plots()

## المدينة فيها حوالي 100 مربع: بدل ما نلفّ عليهم كلهم لكل نقطة، كل خلية (100 م) عندها قائمة القريبين بس
const RC := 100.0
var _dist_cells := {}        # Vector2i → [أحياء حافتها على بعد 30 م أو أقل من الخلية]
var _fac_cells := {}         # Vector2i → [مرافق وملاعب على بعد 50 م أو أقل]
const _NONE: Array = []

func _hash_rects() -> void:
	var put := func(cells: Dictionary, r: Dictionary, item: Dictionary, pad: float) -> void:
		var rad := Vector2(float(r["w"]), float(r["d"])).length() * 0.5 + pad
		for cj in range(floori((float(r["z"]) - rad) / RC), floori((float(r["z"]) + rad) / RC) + 1):
			for ci in range(floori((float(r["x"]) - rad) / RC), floori((float(r["x"]) + rad) / RC) + 1):
				if rect_sd((ci + 0.5) * RC, (cj + 0.5) * RC, r) > pad + RC * 0.71: continue
				var key := Vector2i(ci, cj)
				if not cells.has(key): cells[key] = []
				cells[key].append(item)
	for d in districts: put.call(_dist_cells, d["rect"], d, 30.0)
	for f in sports_fields + facilities: put.call(_fac_cells, f, f, 50.0)

func districts_near(x: float, z: float) -> Array: return _dist_cells.get(Vector2i(floori(x / RC), floori(z / RC)), _NONE)
func flats_near(x: float, z: float) -> Array: return _fac_cells.get(Vector2i(floori(x / RC), floori(z / RC)), _NONE)

## الحسابات الخفيفة بس (الارتفاعات بتتحسب بلاطة بلاطة بعدين). main.gd بيناديها.
func build() -> void:
	if built: return
	load_data()
	_build_roads()
	_build_khors()
	_build_nav()
	built = true

## مكان بداية اللاعب (جنب فريق أهله)
func start_pos() -> Vector2:
	var st: Dictionary = data["player_start"]
	var home: Dictionary = camps[int(st["camp"])]
	return Vector2(float(home["x"]) + st["offset"][0], float(home["z"]) + st["offset"][1])

## أماكن البداية (شاشة البداية) والأماكن المعروفة في الخريطة. كلها من world.json — ما في مكان مخترع.
var _places: Array = []
const FACILITY_KIND := {"school": "مدرسة", "health": "مستشفى", "mosque": "مسجد", "market": "سوق", "livestock": "سوق مواشي", "compound": "مؤسسة", "public": "مؤسسة", "hq": "المحلية", "police": "شرطة", "prison": "سجن", "base": "قاعدة"}
func start_places() -> Array:
	if not _places.is_empty(): return _places
	var tc := Vector2(market["x"], market["z"])
	var add := func(id: String, group: String, name_s: String, kind: String, p: Vector2) -> void:
		var d := p.distance_to(tc)
		var sub := kind if d < 2500.0 else "%s • %.1f كم من السوق" % [kind, d / 1000.0]
		_places.append({"id": id, "group": group, "name": name_s, "sub": sub, "pos": p})
	for c in camps:
		if c.get("home", false): add.call("home", "camp", c["name"], "فريق رحّل", start_pos())
	for i in camps.size():
		if not camps[i].get("home", false): add.call("camp_%d" % i, "camp", camps[i]["name"], "فريق رحّل", Vector2(camps[i]["x"], camps[i]["z"]))
	add.call("market", "town", market["name"], "السوق الكبير", tc)
	for s: Dictionary in stations: add.call(s["id"], "town", s["name"], "موقف", Vector2(s["x"], s["z"]))
	for f in sports_fields: add.call(f["id"], "town", f["name"], "ملعب", Vector2(f["x"], f["z"]))
	for f in facilities:
		if f["source"] == "user_confirmed": add.call(f["id"], "facility", f["name"], FACILITY_KIND.get(f["kind"], "مرفق"), Vector2(f["x"], f["z"]))
	for d in districts:
		if d["id"] == "district_5" or d.get("fill", false): continue            # حي السوق = السوق، والمربعات المكمّلة ما عندها اسم معروف
		add.call(d["id"], "town", str(d["name"]).get_slice(" — ", 0), str(d["name"]).get_slice(" — ", 1), Vector2(d["rect"]["x"], d["rect"]["z"]))
	for i in villages.size(): add.call("village_%d" % i, "village", villages[i]["name"], "قرية", Vector2(villages[i]["x"], villages[i]["z"]))
	return _places

static func _rect_of(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly: r = r.expand(p)
	return r

# ------------------------------------------------------------------ الحي المفصّل والحيشان
## سطح الحي: نخلّي 35% بس من تضاريس الأرض جوه الحي (الحيطان والشوارع ما تطلع ملتوية)
func _district_surface(x: float, z: float, r: Dictionary) -> float:
	var h0: float = r["h0"]
	return h0 + (base_height(x, z) - h0) * 0.35

## Vector2(وزن الحي 0..1 بحافة 25 م، الارتفاع المسطّح)
## الأحياء المتجاورة بتتشارك طريق في الحافة: بناخد متوسط موزون لأسطحها عشان الأرض ما يكون فيها درجة في الطريق
func district_mask(x: float, z: float) -> Vector2:
	var wmax := 0.0
	var sum := 0.0
	var acc := 0.0
	for d in districts_near(x, z):
		var r: Dictionary = d["rect"]
		var dx: float = x - float(r["x"])
		var dz: float = z - float(r["z"])
		var lx: float = dx * float(r["c"]) - dz * float(r["s"])
		var lz: float = dx * float(r["s"]) + dz * float(r["c"])
		var sd := maxf(absf(lx) - float(r["w"]) * 0.5, absf(lz) - float(r["d"]) * 0.5)
		if sd >= 25.0: continue
		var w := ss(25.0, 0.0, sd)
		# جوه الحي: الوزن بيزيد كل ما نبعد من الحافة، فالحي نفسه هو الغالب
		var pull := w * (1.0 + clampf(-sd, 0.0, 25.0) * 0.4)
		wmax = maxf(wmax, w)
		sum += pull
		acc += pull * _district_surface(x, z, r)
	return Vector2(wmax, acc / sum) if sum > 0.0 else Vector2.ZERO

## المسافة الموقّعة لحافة مستطيل (سالبة جوه)
## الزريبتين الجوه سوق المواشي: Vector3(x, z, نصف القطر). نفس حساب FacilityBuilder._livestock
var _pens: Array[Vector3] = []
func livestock_pens() -> Array[Vector3]:
	if _pens.is_empty():
		for f: Dictionary in facilities:
			if f["kind"] != "livestock": continue
			var hw := float(f["w"]) * 0.5
			var hd := float(f["d"]) * 0.5
			for q: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.45, 0.35)]:
				var l := Vector2(q.x * hw, q.y * hd)
				var ry: float = f["ry"]
				_pens.append(Vector3(float(f["x"]) + l.x * cos(ry) + l.y * sin(ry), float(f["z"]) - l.x * sin(ry) + l.y * cos(ry), minf(hw, hd) * 0.3))
	return _pens

static func rect_sd(x: float, z: float, r: Dictionary) -> float:
	var dx: float = x - float(r["x"])
	var dz: float = z - float(r["z"])
	var c := cos(float(r["ry"]))
	var s := sin(float(r["ry"]))
	return maxf(absf(dx * c - dz * s) - float(r["w"]) * 0.5, absf(dx * s + dz * c) - float(r["d"]) * 0.5)

var tall_plots := {}                  # رقم الحوش ← فيهو بيت طابقين
func _load_plots() -> void:
	var n := 0
	# infill_plots = البيوت في مكان السوق القديم: بتتحمّل بعد كل الأحياء عشان أرقام (وشكل) الحيشان القديمة ما تتغيّر
	var lists: Array = districts.map(func(d): return d["plots"]) + districts.map(func(d): return d.get("infill_plots", []))
	lists += villages.map(func(v): return v.get("plots", []))          # بيوت القرى آخر حاجة، برضو عشان الأرقام
	for l in lists: n += l.size()
	var has_m := not market.is_empty()
	plots.resize((n + (1 + market_rows.size() if has_m else 0) + stations.size()) * 6)
	# الأوض الحقيقية (بصمات المباني) لكل حوش: [باب_x, نمط المنطقة, lx, lz, w, d, ...]
	var room_lists: Array = districts.map(func(d): return d.get("rooms", [])) + districts.map(func(d): return d.get("infill_rooms", []))
	room_lists += villages.map(func(v): return v.get("rooms", []))
	_plot_rooms.resize(n)
	var q := 0
	for li in lists.size():
		for pi in lists[li].size():
			_plot_rooms[q] = PackedFloat32Array(room_lists[li][pi]) if pi < room_lists[li].size() else PackedFloat32Array()
			q += 1
	var i := 0
	for l in lists:
		for p in l:
			for k in 6: plots[i * 6 + k] = float(p[k])
			i += 1
	# حيشان اتشالت عشان السوق الحقيقي (market.more.cleared): رقمها محفوظ ونوعها −2، وما بتتبني ولا بتبان
	for cl: Dictionary in market.get("more", {}).get("cleared", []):
		var first := 0
		for d in districts:
			if d["id"] == cl["district"]: break
			first += d["plots"].size()
		for e in cl["plots"]: plots[(first + int(e)) * 6 + 5] = -2.0
	tall_plots.clear()                                       # بيوت طابقين شوية في أطراف السوق
	for cl: Dictionary in sectors.get("two_storey", {}).get("yards", []):
		var first := 0
		for d in districts:
			if d["id"] == cl["district"]: break
			first += d["plots"].size()
		for e in cl["plots"]: tall_plots[first + int(e)] = true
	if has_m:
		var m := [market["x"], market["z"], market["w"], market["d"], market["ry"], -1]
		for k in 6: plots[i * 6 + k] = float(m[k])
		for r: Dictionary in market_rows:                  # صفوف التوسعة بعدو: أرضها مستوية وبتبان في الخريطة، وما حيشان
			i += 1
			var one := [r["x"], r["z"], r["w"], r["d"], r["ry"], -1]
			for k in 6: plots[i * 6 + k] = float(one[k])
		i += 1
	for s: Dictionary in stations:                         # أرض الموقف مستوية وبتبان في الخريطة
		var one := [s["x"], s["z"], s["w"], s["d"], s["ry"], -1]
		for k in 6: plots[i * 6 + k] = float(one[k])
		i += 1
	var total := plots.size() / 6
	plot_h0.resize(total)
	for j in total:
		var x := plots[j * 6]
		var z := plots[j * 6 + 1]
		var dm := district_mask(x, z)
		plot_h0[j] = lerpf(base_height(x, z), dm.y, dm.x)
		if j > n:                                          # دكاكين الموقف على نفس مستوى أرضو
			var st := station_at(x, z)
			if not st.is_empty(): plot_h0[j] = lerpf(base_height(st["x"], st["z"]), district_mask(st["x"], st["z"]).y, district_mask(st["x"], st["z"]).x)
		if plots[j * 6 + 5] < -1.5: continue
		var rad := Vector2(plots[j * 6 + 2], plots[j * 6 + 3]).length() * 0.5 + 4.0
		for cj in range(floori((z - rad) / PH), floori((z + rad) / PH) + 1):
			for ci in range(floori((x - rad) / PH), floori((x + rad) / PH) + 1):
				var key := Vector2i(ci, cj)
				if not plot_hash.has(key): plot_hash[key] = []
				plot_hash[key].append(j)
		if plots[j * 6 + 5] >= 0.0:
			var tk := tile_key(x, z)
			if not plot_tiles.has(tk): plot_tiles[tk] = []
			plot_tiles[tk].append(j)
	plot_count = n

var _plot_rooms: Array[PackedFloat32Array] = []

## أوض الحوش من بصمات المباني الحقيقية، بإحداثيات الحوش المحلية (+z = جهة الباب):
## [0] مكان الباب على الواجهة (x)، [1] نمط المنطقة (0 وسط، 1 شمال، 2 أطراف)، وبعدها كل أوضة: lx, lz, w, d
## فاضية = الحوش ما عنده بيانات (DistrictBuilder بيرجع للشكل القديم)
func plot_rooms(j: int) -> PackedFloat32Array:
	return _plot_rooms[j] if j < _plot_rooms.size() else PackedFloat32Array()

var plot_count := 0    # عدد الحيشان (من غير السوق)

## أقرب حوش/سوق للنقطة: Vector3(الوزن 0..1 للتسطيح، الارتفاع، المسافة الموقّعة للحافة)
func plot_at(x: float, z: float) -> Vector3:
	var l = plot_hash.get(Vector2i(floori(x / PH), floori(z / PH)))
	if l == null: return Vector3(0, 0, 1e9)
	var best := Vector3(0, 0, 1e9)
	for j in l:
		var o: int = j * 6
		var dx := x - plots[o]
		var dz := z - plots[o + 1]
		var c := cos(plots[o + 4])
		var s := sin(plots[o + 4])
		var sd := maxf(absf(dx * c - dz * s) - plots[o + 2] * 0.5, absf(dx * s + dz * c) - plots[o + 3] * 0.5)
		if sd < best.z: best = Vector3(ss(4.0, 1.0, sd), plot_h0[j], sd)
	return best

## جوه حي مفصّل أو السوق (للشجر والحشيش الطبيعي: ما بيطلع جوه البيوت)
func in_town(x: float, z: float, pad := 0.0) -> bool:
	for d in districts_near(x, z):
		if rect_sd(x, z, d["rect"]) < pad: return true
	for f in flats_near(x, z):
		if rect_sd(x, z, f) < pad + 2.0: return true
	if market_part(x, z, pad + 1.0) or not station_at(x, z, pad + 1.0).is_empty(): return true
	return village_at(x, z) != null and plot_at(x, z).z < pad

## جوه جزو من توسعة السوق؟
func market_part(x: float, z: float, pad := 0.0) -> bool:
	if market_parts.is_empty() or absf(x - market["x"]) > 340.0 or absf(z - market["z"]) > 340.0: return false
	for p: Dictionary in market_parts: if rect_sd(x, z, p) < pad: return true
	return false

## الموقف الفيهو النقطة، أو {}
func station_at(x: float, z: float, pad := 0.0) -> Dictionary:
	for s: Dictionary in stations:
		if absf(x - float(s["x"])) < 60.0 + pad and absf(z - float(s["z"])) < 60.0 + pad and rect_sd(x, z, s) < pad: return s
	return {}

## القرية العندها بيوت حقيقية والنقطة دي في حدودها
func village_at(x: float, z: float) -> Variant:
	for v in villages:
		var r: float = v.get("reach", 0.0)
		if r > 0.0 and absf(x - v["x"]) < r and absf(z - v["z"]) < r: return v
	return null

# ------------------------------------------------------------------ الإحداثيات الجغرافية
func _k() -> Vector2:
	var p: Dictionary = meta["projection"]
	var lat0 := deg_to_rad(float(meta["anchor"]["lat"]))
	return Vector2(deg_to_rad(1.0) * float(p["N0"]) * cos(lat0), deg_to_rad(1.0) * float(p["M0"]))

## lat/lon → وحدات العالم (نفس معادلة tools/geo.js)
func geo_to_world(lat: float, lon: float) -> Vector2:
	var a: Dictionary = meta["anchor"]
	var k := _k()
	return Vector2((lon - float(a["lon"])) * k.x, -(lat - float(a["lat"])) * k.y) / float(meta["scaleMetersPerUnit"])

## وحدات العالم → Vector2(lat, lon)
func world_to_geo(x: float, z: float) -> Vector2:
	var a: Dictionary = meta["anchor"]
	var s: float = meta["scaleMetersPerUnit"]
	var k := _k()
	return Vector2(float(a["lat"]) - z * s / k.y, float(a["lon"]) + x * s / k.x)

# ------------------------------------------------------------------ الحدود
func in_bounds(x: float, z: float, pad := 0.0) -> bool:
	return x > min_x + pad and x < max_x - pad and z > min_z + pad and z < max_z - pad
func in_play(x: float, z: float) -> bool: return in_bounds(x, z, PLAY_MARGIN)
func clamp_play(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, min_x + PLAY_MARGIN, max_x - PLAY_MARGIN), p.y, clampf(p.z, min_z + PLAY_MARGIN, max_z - PLAY_MARGIN))
## الكاميرا دايماً جوه world.json.bounds
func clamp_cam(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, min_x + CAM_MARGIN, max_x - CAM_MARGIN), p.y, clampf(p.z, min_z + CAM_MARGIN, max_z - CAM_MARGIN))

# ------------------------------------------------------------------ الطرق والخيران
static func _pts(arr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in arr: out.append(Vector2(p[0], p[1]))
	return out

## نقاط كل step متر على الخط (بدون تنعيم — الشكل الحقيقي زي ما هو)
static func densify(pts: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var n := maxi(1, int(ceil(a.distance_to(b) / step)))
		for k in n: out.append(a.lerp(b, float(k) / n))
	out.append(pts[pts.size() - 1])
	return out

func _add_road(id: String, name_s: String, kind: String, hw: float, pts: PackedVector2Array, exit_s := "", exit_at := "") -> void:
	var dense := densify(pts, 4.0)
	var cum := PackedFloat32Array(); cum.resize(dense.size())
	for i in range(1, dense.size()): cum[i] = cum[i - 1] + dense[i].distance_to(dense[i - 1])
	var ri := roads.size()
	roads.append({"id": id, "name": name_s, "kind": kind, "hw": hw, "pts": pts, "dense": dense, "cum": cum, "exit": exit_s, "exit_at": exit_at})
	for i in pts.size() - 1:
		_hash_seg(rhash, rs_a.size(), pts[i], pts[i + 1])
		rs_a.append(pts[i]); rs_b.append(pts[i + 1]); rs_off.append(hw - STREET_HW); rs_road.append(ri)
	_runs(road_runs, ri, dense)

func _build_roads() -> void:
	# شوارع المدينة الحقيقية (OSM highway=residential) + أزقة الحي المفصّل (مستنتجة)
	for t in data.get("town_streets", []):
		_add_road(t["id"], "شارع في " + str(town["short"]), "town_street", float(t["widthUnits"]) * 0.5, _pts(t["points"]))
	for d in districts:
		for l in d.get("lanes", []):
			_add_road(l["id"], "زقاق في " + str(d["name"]).get_slice(" — ", 0), "lane", float(l["widthUnits"]) * 0.5, _pts(l["points"]))
	# الطرق الحقيقية (OpenStreetMap)
	for c in data["corridors"]:
		var hw: float = float(c["widthUnits"]) * 0.5
		_add_road(c["id"], c["name"], c["kind"], hw, _pts(c["points"]), c.get("exit", ""), c.get("exitAt", ""))
	for v in villages:                                   # دروب القرى (مستنتجة بين البيوت الحقيقية)
		for l in v.get("lanes", []): _add_road(l["id"], "درب في " + str(v["name"]), "lane", float(l["widthUnits"]) * 0.5, _pts(l["points"]))

func _build_khors() -> void:
	for w in data.get("water_courses", []):
		var pts := _pts(w["points"])
		var hw: float = float(w["widthUnits"]) * 0.5
		var ki := khors.size()
		var dense := densify(pts, 3.0)
		khors.append({"id": w["id"], "name": w["name"], "hw": hw, "pts": pts, "dense": dense})
		for i in pts.size() - 1:
			_hash_seg(khash, ks_a.size(), pts[i], pts[i + 1])
			ks_a.append(pts[i]); ks_b.append(pts[i + 1]); ks_off.append(hw - BED); ks_khor.append(ki)
		_runs(khor_runs, ki, dense)

func _hash_seg(h: Dictionary, idx: int, a: Vector2, b: Vector2) -> void:
	for j in range(floori((minf(a.y, b.y) - HASH_M) / SH), floori((maxf(a.y, b.y) + HASH_M) / SH) + 1):
		for i in range(floori((minf(a.x, b.x) - HASH_M) / SH), floori((maxf(a.x, b.x) + HASH_M) / SH) + 1):
			var k := Vector2i(i, j)
			if not h.has(k): h[k] = []
			h[k].append(idx)

## يقسم نقاط الخط على البلاطات: كل بلاطة بتعرف القطع اللي فيها
func _runs(runs: Dictionary, li: int, dense: PackedVector2Array) -> void:
	var start := 0
	var cur := tile_key(dense[0].x, dense[0].y)
	for i in range(1, dense.size() + 1):
		var k: Vector2i = tile_key(dense[i].x, dense[i].y) if i < dense.size() else Vector2i(1 << 30, 0)
		if k != cur:
			if not runs.has(cur): runs[cur] = []
			runs[cur].append([li, start, i - 1])
			start = i; cur = k

static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)

## Vector2(المسافة الفعلية — مطروح منها فرق العرض عن شارع المدينة، رقم الطريق)
func road_query(x: float, z: float) -> Vector2:
	var l = rhash.get(Vector2i(floori(x / SH), floori(z / SH)))
	if l == null: return Vector2(1e9, -1)
	var p := Vector2(x, z)
	var best := 1e9
	var bi := -1
	for s in l:
		var d := seg_dist(p, rs_a[s], rs_b[s]) - rs_off[s]
		if d < best: best = d; bi = rs_road[s]
	return Vector2(best, bi)

func khor_query(x: float, z: float) -> Vector2:
	var l = khash.get(Vector2i(floori(x / SH), floori(z / SH)))
	if l == null: return Vector2(1e9, -1)
	var p := Vector2(x, z)
	var best := 1e9
	var bi := -1
	for s in l:
		var d := seg_dist(p, ks_a[s], ks_b[s]) - ks_off[s]
		if d < best: best = d; bi = ks_khor[s]
	return Vector2(best, bi)

func road_dist(x: float, z: float) -> float: return road_query(x, z).x
func khor_dist(x: float, z: float) -> float: return khor_query(x, z).x
func road_name(x: float, z: float) -> String:
	var id := int(road_query(x, z).y)
	return roads[id]["name"] if id >= 0 else ""

# ------------------------------------------------------------------ شبكة التنقل (من الطرق بس)
func _build_nav() -> void:
	var n := 0
	for node in data["navigation"]["nodes"]:
		nav_ids[node["id"]] = n
		nav.add_point(n, Vector2(node["x"], node["z"]))
		n += 1
	for e in data["navigation"]["edges"]:
		var a: int = nav_ids[e["a"]]
		var b: int = nav_ids[e["b"]]
		if a != b and not nav.are_points_connected(a, b): nav.connect_points(a, b)

## أقصر طريق بالطرق بين نقطتين (بداية لنظام السفر والقوافل في المرحلة 2)
func nav_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if nav.get_point_count() == 0: return PackedVector2Array()
	return nav.get_point_path(nav.get_closest_point(from), nav.get_closest_point(to))

# ------------------------------------------------------------------ الارتفاع
func base_height(x: float, z: float) -> float:
	return (f01(n_base, x, z) - 0.5) * 22.0

## [ارتفاع الجبل المضاف، أقرب قرب لمركز جبل 0..1]
func jebel_info(x: float, z: float) -> Vector2:
	var add := 0.0
	var t := 0.0
	for j in jebels:
		var d := Vector2(x - j["x"], z - j["z"]).length()
		var r: float = j["r"]
		if d < r:
			var k := 1.0 - d / r
			add += float(j["h"]) * pow(ss(0.0, 1.0, k), 1.15) * (0.65 + 0.7 * f01(n_rock, x + float(j["x"]), z))
			t = max(t, k)
	return Vector2(add, t)

func field_at(x: float, z: float, pad := 0.0) -> Variant:
	for f in fields:
		var dx: float = x - f["x"]
		var dz: float = z - f["z"]
		var c := cos(float(f["ry"]))
		var s := sin(float(f["ry"]))
		var lx := dx * c - dz * s
		var lz := dx * s + dz * c
		if abs(lx) < float(f["w"]) / 2.0 + pad and abs(lz) < float(f["d"]) / 2.0 + pad: return f
	return null

func near_settlement(x: float, z: float, pad: float) -> Variant:
	for v in settle:
		if Vector2(x - v["x"], z - v["z"]).length() < float(v["r"]) + pad: return v
	return null

func in_hafir(x: float, z: float, pad: float) -> bool:
	return hafir_at(x, z, pad) != null

func hafir_at(x: float, z: float, pad: float) -> Variant:
	for h in hafirs:
		if Vector2(x - h["x"], z - h["z"]).length() < float(h["r"]) + pad: return h
	return null

## الجنينة المزروعة في النقطة دي (أو null). بيتندا من خيوط الأرض: قراية بس
func orchard_at(x: float, z: float) -> Variant:
	var c := Vector2i(floori(x / OC), floori(z / OC))
	for e: Dictionary in planted:
		var s: int = (e["in"] as Dictionary).get(c, 0)
		if s == 1 or (s == 2 and Geometry2D.is_point_in_polygon(Vector2(x, z), e["poly"])): return e
	return null
## الجنينة الكبيرة حدودها ودروبها كتيرة، والسؤال بيتكرر لكل نقطة أرض: بنجهّز مربعات (OC متر) مرة واحدة.
## in: 1 كلو جوه، 2 الحد قاطعو (نحسب بالظبط)، ما موجود = برّه. near: قطع الدروب الأقرب من TRACK_FAR للمربع
const OC := 64.0
const TRACK_FAR := 16.0
func _orchard_cells(e: Dictionary) -> void:
	var inside := {}
	var near := {}
	var poly: PackedVector2Array = e["poly"]
	for i in poly.size():
		for c in _cells_by(poly[i], poly[(i + 1) % poly.size()], 0.5): inside[c] = 2
	var bb: Rect2 = e["bb"]
	for i in range(floori(bb.position.x / OC), floori(bb.end.x / OC) + 1):
		for j in range(floori(bb.position.y / OC), floori(bb.end.y / OC) + 1):
			var c := Vector2i(i, j)
			if not inside.has(c) and Geometry2D.is_point_in_polygon((Vector2(c) + Vector2(0.5, 0.5)) * OC, poly): inside[c] = 1
	for l: PackedVector2Array in e["tracks"]:
		for i in l.size() - 1:
			for c in _cells_by(l[i], l[i + 1], TRACK_FAR):
				if not near.has(c): near[c] = PackedVector2Array()
				near[c].append(l[i]); near[c].append(l[i + 1])
	e["in"] = inside
	e["near"] = near
## كل المربعات القريبة من القطعة a-b بمسافة pad (زيادة شوية ما بتضر)
func _cells_by(a: Vector2, b: Vector2, pad: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := Rect2(a, Vector2.ZERO).expand(b).grow(pad)
	for i in range(floori(r.position.x / OC), floori(r.end.x / OC) + 1):
		for j in range(floori(r.position.y / OC), floori(r.end.y / OC) + 1):
			if seg_dist((Vector2(i, j) + Vector2(0.5, 0.5)) * OC, a, b) <= OC * 0.7072 + pad: out.append(Vector2i(i, j))
	return out
## كثافة الشجر: 0 فسحة، 1 مليان
func orchard_fill(x: float, z: float) -> float: return ss(0.30, 0.46, f01(n_grass, x + 900.0, z - 400.0))
## العشب بينبت هنا؟ جوه الجنينة: في الفسحات بس، وما في نص الدرب
func orchard_grass(x: float, z: float) -> bool:
	var e: Variant = orchard_at(x, z)
	return e == null or (orchard_fill(x, z) < 0.35 and orchard_track(e, x, z) > 2.6)
## البعد من نص أقرب درب جوه الجنينة (أبعد من TRACK_FAR: رقم كبير وخلاص)
func orchard_track(e: Dictionary, x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := 1e9
	var l: Variant = (e["near"] as Dictionary).get(Vector2i(floori(x / OC), floori(z / OC)))
	if l == null: return d
	for i in range(0, l.size(), 2): d = minf(d, seg_dist(p, l[i], l[i + 1]))
	return d

func in_poly_list(list: Array, x: float, z: float) -> Variant:
	var p := Vector2(x, z)
	for e in list:
		if e["bb"].has_point(p) and Geometry2D.is_point_in_polygon(p, e["poly"]): return e
	return null

## rd/kd = المسافة الفعلية للطريق والخور (من بلاطة أو من شبكة المقاطع)
func height_core(x: float, z: float, rd: float, kd: float) -> float:
	var b := base_height(x, z)
	var h := b + (f01(n_dune, x, z) - 0.5) * 3.0
	h += jebel_info(x, z).x
	h = lerpf(h, b, ss(9.0, 3.5, rd))
	var dm := district_mask(x, z)
	if dm.x > 0.0: h = lerpf(h, dm.y, dm.x)
	for v in settle:
		var d := Vector2(x - v["x"], z - v["z"]).length()
		var r: float = v["r"]
		if d < r + 35.0: h = lerpf(h, float(v["h0"]), ss(r + 35.0, r, d))
	if field_at(x, z, 10.0) != null: h = lerpf(h, b, 0.85)
	if kd < 30.0: h -= 3.4 * ss(17.0, 6.0, kd) + 0.6 * ss(30.0, 14.0, kd)
	# الحوش مسطّح (الحيطان والبيوت قاعدة على أرض مستوية)
	if dm.x > 0.0 or not market.is_empty():
		var pa := plot_at(x, z)
		if pa.x > 0.0: h = lerpf(h, pa.y, pa.x)
	for f in flats_near(x, z):                   # والمدارس والمستشفى والمرافق برضو، الإستاد أرضه مستوية، وبتنزل بالراحة لحدي الشارع
		var sd := rect_sd(x, z, f)
		if f.has("soft"): h = lerpf(h, float(f["h0"]), ss(14.0, 2.0, sd)) if sd < 14.0 else h
		elif sd < 45.0: h = lerpf(h, float(f["h0"]), ss(45.0, 6.0, sd))
	for hf in hafirs:
		var hd := Vector2(x - hf["x"], z - hf["z"]).length()
		var hr: float = hf["r"]
		if hd < hr + 14.0: h = lerpf(h, float(hf["h0"]) - 4.5, ss(hr + 14.0, hr * 0.35, hd))
	return h

func compute_height(x: float, z: float) -> float:
	return height_core(x, z, road_dist(x, z), khor_dist(x, z))

# ------------------------------------------------------------------ البلاطات
func tile_key(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x - min_x) / TILE), floori((z - min_z) / TILE))
func tile_origin(k: Vector2i) -> Vector2:
	return Vector2(min_x + k.x * TILE, min_z + k.y * TILE)
func tile_count() -> Vector2i:
	return Vector2i(ceili((max_x - min_x) / TILE), ceili((max_z - min_z) / TILE))

## الخطوة 1: مسافات الطرق والخيران لكل نقطة في البلاطة («ختم» المقاطع القريبة بس)
func tile_prepare(k: Vector2i) -> Dictionary:
	var o := tile_origin(k) - Vector2(CELL, CELL)      # أول نقطة في الحاشية
	var rd := PackedFloat32Array(); rd.resize(TA * TA); rd.fill(1e9)
	var kd := PackedFloat32Array(); kd.resize(TA * TA); kd.fill(1e9)
	_stamp(rd, o, rhash, rs_a, rs_b, rs_off, ROAD_R)
	_stamp(kd, o, khash, ks_a, ks_b, ks_off, KHOR_R)
	var h := PackedFloat32Array(); h.resize(TA * TA)
	return {"k": k, "o": o, "rd": rd, "kd": kd, "h": h, "row": 0}

## الخطوتين مع بعض، عشان تشتغل في خيط تاني: بتقرا بيانات ثابتة بس، والنتيجة نفسها
func tile_job(k: Vector2i, out: Dictionary) -> void:
	var st := tile_prepare(k)
	tile_compute_rows(st, TA)
	out["st"] = st

func _stamp(df: PackedFloat32Array, o: Vector2, h: Dictionary, A: PackedVector2Array, B: PackedVector2Array, OFF: PackedFloat32Array, R: float) -> void:
	var span := (TA - 1) * CELL
	var seen := {}
	for j in range(floori(o.y / SH), floori((o.y + span) / SH) + 1):
		for i in range(floori(o.x / SH), floori((o.x + span) / SH) + 1):
			var l = h.get(Vector2i(i, j))
			if l == null: continue
			for s in l:
				if seen.has(s): continue
				seen[s] = true
				var a := A[s]
				var b := B[s]
				var off: float = OFF[s]
				var rr := R + off
				var i0 := clampi(floori((minf(a.x, b.x) - rr - o.x) / CELL), 0, TA - 1)
				var i1 := clampi(ceili((maxf(a.x, b.x) + rr - o.x) / CELL), 0, TA - 1)
				var j0 := clampi(floori((minf(a.y, b.y) - rr - o.y) / CELL), 0, TA - 1)
				var j1 := clampi(ceili((maxf(a.y, b.y) + rr - o.y) / CELL), 0, TA - 1)
				for jj in range(j0, j1 + 1):
					var z := o.y + jj * CELL
					for ii in range(i0, i1 + 1):
						var d := seg_dist(Vector2(o.x + ii * CELL, z), a, b) - off
						var idx := jj * TA + ii
						if d < df[idx]: df[idx] = d

## الخطوة 2: الارتفاعات، n صفوف في المرة (عشان نقدر نوزّع الشغل على كذا فريم). بترجع true لما تخلص.
func tile_compute_rows(st: Dictionary, n: int) -> bool:
	var h: PackedFloat32Array = st["h"]
	var rd: PackedFloat32Array = st["rd"]
	var kd: PackedFloat32Array = st["kd"]
	var o: Vector2 = st["o"]
	var r0: int = st["row"]
	var r1 := mini(r0 + n, TA)
	for i in range(r0, r1):
		var z := o.y + i * CELL
		for j in TA:
			var idx := i * TA + j
			h[idx] = height_core(o.x + j * CELL, z, rd[idx], kd[idx])
	st["h"] = h
	st["row"] = r1
	return r1 >= TA

## الخطوة 3: نحفظها (لو اتحسبت قبل كدا من مكان تاني بنرجّع القديمة)
func tile_commit(st: Dictionary) -> Dictionary:
	var k: Vector2i = st["k"]
	if not tiles.has(k):
		tiles[k] = {"h": st["h"], "rd": st["rd"], "kd": st["kd"], "o": st["o"], "t": _tick}
		if tiles.size() > MAX_TILES: _evict()
	return tiles[k]

## كم بلاطة اتحسبت كلها في فريم واحد (رجّة). لازم تكون 0 وقت اللعب — soak_test بيراقبها
var sync_tiles := 0
var sync_us := 0
var sync_log := false

func tile_data(k: Vector2i) -> Dictionary:
	var t = tiles.get(k)
	if t == null:
		var t0 := Time.get_ticks_usec()
		var st := tile_prepare(k)
		tile_compute_rows(st, TA)
		t = tile_commit(st)
		if sync_log: print_stack()
		sync_tiles += 1; sync_us += Time.get_ticks_usec() - t0
	_tick += 1
	t["t"] = _tick
	return t

func _evict() -> void:
	var ks := tiles.keys()
	ks.sort_custom(func(a, b): return tiles[a]["t"] < tiles[b]["t"])
	for i in 40: tiles.erase(ks[i])

## الخيط البيبني البيوت ما بيلمس tiles (بتتغيّر تحتو): بيقرا من النسخة دي، وworld_builder بيجهّزها قبل ما يبدا
var snap := {}
var _main_id := OS.get_main_thread_id()

## ارتفاع الأرض عند أي نقطة (نفس تقسيم مثلثات شبكة الأرض)
func get_height(x: float, z: float) -> float:
	var t: Dictionary
	if OS.get_thread_caller_id() == _main_id: t = tile_data(tile_key(x, z))
	else:
		t = snap.get(tile_key(x, z), {})
		if t.is_empty(): return compute_height(x, z)
	var h: PackedFloat32Array = t["h"]
	var o: Vector2 = t["o"]
	var fx := (x - o.x) / CELL
	var fz := (z - o.y) / CELL
	var j := clampi(int(floor(fx)), 1, TN)
	var i := clampi(int(floor(fz)), 1, TN)
	var u := clampf(fx - j, 0.0, 1.0)
	var v := clampf(fz - i, 0.0, 1.0)
	var a := h[i * TA + j]
	var b := h[i * TA + j + 1]
	var c := h[(i + 1) * TA + j]
	var d := h[(i + 1) * TA + j + 1]
	if u + v <= 1.0: return a + (b - a) * u + (c - a) * v
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)

# ------------------------------------------------------------------ لون الأرض
## out[0] = نوع الأرض للـ shader (حشيش، قاع خور، تراب طريق، صخر) من 0 لـ 1. كل خيط بيدّي out بتاعو
var _mask := [Vector4.ZERO]

func color_core(x: float, z: float, rd: float, kd: float, out: Array = _mask) -> Color:
	var last_mask: Vector4
	var o: Color = COL["clay"].lerp(COL["clay_dark"], ss(0.4, 0.7, f01(n_clay, x - 20.0, z + 33.0)))
	var q := ss(0.56, 0.72, f01(n_qoz, x + 50.0, z + 50.0))
	if q > 0.0: o = o.lerp(COL["qoz"].lerp(COL["qoz_sand"], f01(n_qoz2, x, z)), q)
	var gm := ss(0.36, 0.62, f01(n_grass, x - 30.0, z + 80.0))
	o = o.lerp(COL["grass"], gm * 0.75)
	o = o.lerp(COL["green"], ss(0.58, 0.76, f01(n_green, x + 7.0, z - 9.0)) * 0.5)
	var rk := ss(0.12, 0.4, jebel_info(x, z).y)
	o = o.lerp(COL["rock"], rk)
	var pm := ss(10.0, 4.0, rd)
	var km := ss(13.0, 7.0, kd)
	last_mask = Vector4(gm * (1.0 - pm) * (1.0 - km), km, pm, rk)
	var dm := district_mask(x, z)
	if dm.x > 0.0:
		o = o.lerp(COL["town"], dm.x * 0.85)
		last_mask.x *= 1.0 - dm.x
		var pa := plot_at(x, z)
		if pa.z < 0.0: o = o.lerp(COL["yard"], 0.55)          # الحوش مكنوس (فاتح)
	elif not market.is_empty() and rect_sd(x, z, market) < 4.0:
		o = o.lerp(COL["dust"], 0.7)
	elif village_at(x, z) != null:
		var pa := plot_at(x, z)
		if pa.z < 5.0:
			o = o.lerp(COL["yard"], ss(5.0, 0.0, pa.z) * (0.75 if pa.z < 0.0 else 0.6))
			last_mask.x *= 1.0 - ss(5.0, 0.0, pa.z)
	for v in settle:
		var d := Vector2(x - v["x"], z - v["z"]).length()
		var r: float = v["r"]
		if d < r + 25.0: o = o.lerp(COL["yard"], ss(r + 25.0, r * 0.6, d) * 0.75)
	for f in flats_near(x, z):
		var sd := rect_sd(x, z, f)
		if sd < 8.0:
			o = o.lerp(COL["yard"], ss(8.0, 0.0, sd) * 0.8)
			last_mask.x *= 1.0 - ss(8.0, 0.0, sd)
	o = o.lerp(COL["dust"], ss(10.0, 4.0, rd) * 0.5)
	if field_at(x, z, 4.0) != null: o = o.lerp(COL["field"], 0.75)
	var orc: Variant = orchard_at(x, z)
	if orc != null:            # ورق ناشف تحت المانجو، والدرب تراب مدقوق
		var fl := orchard_fill(x, z)
		var tk := ss(4.2, 1.8, orchard_track(orc, x, z))
		o = o.lerp(COL["litter"], 0.25 + 0.45 * fl).lerp(COL["dust"], tk * 0.85)
		last_mask.x *= (1.0 - 0.9 * fl) * (1.0 - tk)
	if kd < 34.0:
		o = o.lerp(COL["green"], ss(34.0, 16.0, kd) * 0.45)
		o = o.lerp(COL["khor"], ss(13.0, 7.0, kd))
	for hf in hafirs:
		var hd := Vector2(x - hf["x"], z - hf["z"]).length()
		var hr: float = hf["r"]
		if hd < hr + 30.0:
			o = o.lerp(COL["wet"], ss(hr + 30.0, hr + 6.0, hd) * 0.7)
			o = o.lerp(COL["mud"], ss(hr + 8.0, hr * 0.8, hd))
	out[0] = last_mask
	var jit := 0.93 + _hash(int(floor(x * 0.7)), int(floor(z * 0.7))) * 0.13
	return Color(o.r * jit, o.g * jit, o.b * jit)

func terrain_color(x: float, z: float) -> Color:
	return color_core(x, z, road_dist(x, z), khor_dist(x, z))

## لون مبسّط للخريطة (بدون طرق وخيران — بتترسم فوقه خطوط)
func map_color(x: float, z: float) -> Color:
	var o: Color = COL["clay"].lerp(COL["clay_dark"], ss(0.4, 0.7, f01(n_clay, x - 20.0, z + 33.0)))
	var q := ss(0.56, 0.72, f01(n_qoz, x + 50.0, z + 50.0))
	if q > 0.0: o = o.lerp(COL["qoz"], q)
	o = o.lerp(COL["grass"], ss(0.36, 0.62, f01(n_grass, x - 30.0, z + 80.0)) * 0.6)
	o = o.lerp(COL["rock"], ss(0.12, 0.4, jebel_info(x, z).y))
	var shade := 0.9 + base_height(x, z) * 0.008
	return Color(o.r * shade, o.g * shade, o.b * shade)

static func _hash(i: int, j: int) -> float:
	var h := (i * 374761393 + j * 668265263 + 1337) & 0xffffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
	h = h ^ (h >> 16)
	return float(h & 0xffffff) / 16777216.0

# ------------------------------------------------------------------ أسماء الأماكن
func place_name(x: float, z: float) -> String:
	if MangoTrade.at_shade(Vector2(x, z)): return MangoTrade.SHADE_NAME
	if not market.is_empty() and rect_sd(x, z, market) < 6.0: return market["name"]
	for p: Dictionary in market_parts: if rect_sd(x, z, p) < 3.0: return p["name"]
	var st := station_at(x, z, 2.0)
	if not st.is_empty(): return st["name"]
	for f in flats_near(x, z):
		if rect_sd(x, z, f) < 6.0: return f["name"]
	for d in districts_near(x, z):
		if rect_sd(x, z, d["rect"]) < 0.0: return str(d["name"]).get_slice(" — ", 0) + " — " + str(town["short"])
	for v in settle:
		if Vector2(x - v["x"], z - v["z"]).length() < float(v["r"]) + 12.0: return v["name"]
	var vl = village_at(x, z)
	if vl != null and (plot_at(x, z).z < 6.0 or road_query(x, z).x < 4.0): return vl["name"]
	var hf = hafir_at(x, z, 15.0)
	if hf != null: return hf["name"]
	var rp = in_poly_list(res_polys, x, z)
	if rp != null: return town["name"] if rp["core"] else "أطراف " + str(town["short"])
	if in_poly_list(orchards, x, z) != null:
		var own := OrchardOwners.at(x, z)
		if not own.is_empty() and Groves.owned(own["id"]): return Groves.title(own["id"])
		return own["name"] if not own.is_empty() else "الجناين"
	for j in jebels:
		if Vector2(x - j["x"], z - j["z"]).length() < float(j["r"]): return j["name"]
	var f = field_at(x, z)
	if f != null: return f["name"]
	var r := road_query(x, z)
	if r.x < 6.0: return roads[int(r.y)]["name"]
	var k := khor_query(x, z)
	if k.x < 15.0: return khors[int(k.y)]["name"]
	return "الخلاء"
