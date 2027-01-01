class_name DistrictBuilder
extends RefCounted
## الأحياء (كل المدينة) + السوق + أعمدة الكهربا.
## البيانات كلها من world.json: مكان الحيشان من sectors.districts[].plots، والأوض من بصمات المباني الحقيقية (W.plot_rooms).
## هنا بس بنحوّل كل «حوش» لمجسمات، حسب docs/ARCHITECTURE_REF.md:
##   حيطة ملبّسة أو طوب (أو سور قش في الأطراف)، باب حديد بين عمودين طوب، أوض بمقاسها الحقيقي لازقة في الحيطان
##   بسقف زنك مايل وبرندة لجوه الحوش (أو قطية/سقف قش/سقف مسطح)، نيمة أو مانجو، زير وعنقريب وراكوبة.
## بيتبني «بلاطة بلاطة» مع الأرض (نفس بلاطات الـ 300 م) — الحيشان اللي مركزها جوه البلاطة بس،
## وكل حاجة MultiMesh (Scatter). العوائق (Collision) بتتسجّل أول مرة البلاطة تتبني بس.
## نفس الحوش بيطلع نفس الشكل كل مرة (البذرة = رقم الحوش).

const KEYS := ["wall", "wmud", "wbrick", "trim", "shopFace", "pillar", "fence", "gate", "body", "zinc", "thatch", "tukul", "rakuba", "frontM", "frontS", "post",
	"neem", "mango", "heglig", "acaciaA", "doumA", "deleib", "zir", "angareb", "bench", "shops", "shopPair", "shopDoor", "shopOpen", "kiosk", "clothes",
	"goodsA", "goodsB", "meat", "veg", "heap", "sacks", "stallRoof", "stallPosts", "tank", "well", "mosque", "pole",
	"soukPair", "soukDoor", "souk0", "souk1", "souk2", "souk3", "souk4", "drape", "pots",      # باقي السوق (MarketBlocks)
	"hall", "gateBars", "window", "flag", "minaret", "dome", "trough", "stick", "bales", "cottonHeap", "yardGoat",
	"manStand", "manSit", "womanStand", "womanSit", "boyStand", "boySit", "girlStand", "girlSit", "shirtStand", "shirtSit", "capStand", "coatStand"]
const NO_SHADOW := ["shopFace", "wmud", "wbrick", "trim", "pillar", "gateBars", "window", "flag", "pole", "shopDoor", "shopOpen", "gate", "zir", "angareb", "bench", "stallPosts", "frontM", "frontS", "goodsA", "goodsB", "meat", "veg", "post", "soukPair"]
const SMALL := ["souk0", "souk1", "souk2", "souk3", "souk4", "drape", "pots", "zir", "angareb", "bench", "goodsA", "goodsB", "meat", "veg", "heap", "yardGoat"]          # تفاصيل ما بتتشاف من بعيد
const CLOSE := ["wmud", "wbrick", "trim", "shopFace"]       # شكل الحيطان والأوض القريب: قطع صغيرة عشان البعيد وورا الكاميرا ما يترسم
const DETAIL := ["soukDoor", "shopDoor", "shopOpen", "frontM", "frontS", "post", "gate", "pillar", "gateBars", "window"]    # أبواب وشبابيك وعيدان: أبعد شوية
const HEAVY := ["neem", "mango", "tukul", "thatch", "fence", "wall"]
const STALL_COLS := ["8f9aa0", "a8a08c", "c4b088", "7fa3b8", "b8aa8c", "9a8f78", "6f93a8", "e0d6c0", "b0704a"]
# الألوان من المرجع (2.2 و 2.3 و 2.4)
const WALL_COLS := ["c8ae88", "ba9067", "dcd0b4", "ab8a64", "c4a274", "96806a", "d2ba8e", "b69870", "d0c4a8"]
const GATE_MIX := ["7fa3b8", "7fa3b8", "7fa3b8", "7fa3b8", "8fb2c4", "4a4e52", "5a6064", "70777a", "4f8f5e", "4f8f5e", "6b4a35", "7a5640", "8a8478"]
const SHUTTERS := ["7fa3b8", "7fa3b8", "8fb2c4", "6f8f9f", "4f8f5e", "6b4a35", "8a8f90"]
const SKIRTS := ["7f9aa6", "8a5f4a", "6f8f78", "a89468", "7a7468"]      # دهان تحت الأوض (تصميم لعبة)
const SIGNS := ["2f6f8f", "8a3f34", "3f7a52", "c9a24a", "d8d2c0", "4a4f78"]      # يافطات فاضية: من غير أسماء (ما عندنا أسماء حقيقية)
const ZINC_NEW := "b0b9be"
const ZINC_OLD := "9fa09b"
const ZINC_RUST := "85695a"
const STRAW_COLS := ["ffffff", "ece4d4", "dcd6cc", "f4e6c4"]
const FENCE_COLS := ["aba38a", "b5ab8c", "9c927a", "a39474"]
## نسب السقوف (زنك، قش) حسب المنطقة: 0 وسط، 1 شمال، 2 أطراف. الباقي مسطح
const ROOF_SHARE := [[0.90, 0.95], [0.75, 0.995], [0.35, 1.0]]
const GATE_W := 2.8

var B   # WorldBuilder
var W   # WorldData
var facility: FacilityBuilder      # المدارس والمباني العامة: بتتضاف لنفس الـ MultiMesh بتاع البلاطة
var R := RandomNumberGenerator.new()
var P := RandomNumberGenerator.new()      # عشوائية الناس براها: عشان البيوت والعوائق ما تتحرك من مكانها
var _c := 1.0
var _s := 0.0
var _px := 0.0
var _pz := 0.0
var _ry := 0.0
var _rm: PackedFloat32Array      # أوض الحوش الحالي (lx, lz, w, d) × عدد
var _busy: Array[Vector3] = []   # (x, z محلي، نص قطر) عشان الحاجات ما تركب في بعض

## أماكن الأنوار في البلاطة: [x, y, z, اتجاه، نوع، بذرة] ورا بعض. NightLights بيقراها من meta "lamps"
var _lamps: Array[float] = []
var _seats: Array = []           # عناقريب ومصاطب فاضية: [المكان، الارتفاع، الاتجاه]
var _yard_doors: Array = []      # أبواب الأوض [المكان، الاتجاه] (عالم)

## مكان نور ممكن يولّع بالليل (الأنواع في NightLights)
func lamp(x: float, y: float, z: float, ry: float, kind: int, s: float) -> void:
	_lamps.append_array([x, y, z, ry, float(kind), s])

func _init(builder) -> void:
	B = builder
	W = WorldData
	facility = FacilityBuilder.new(builder)

func rr(a: float, b: float) -> float: return R.randf_range(a, b)
func gh(x: float, z: float) -> float: return W.get_height(x, z)
func pick(a: Array) -> Color: return Color(str(a[R.randi() % a.size()]))

## نقطة محلية في الحوش (x عرض الواجهة، z العمق، +z = جهة الشارع) → العالم
func _w(lx: float, lz: float) -> Vector2:
	return Vector2(_px + lx * _c + lz * _s, _pz - lx * _s + lz * _c)

func _frame(x: float, z: float, ry: float) -> void:
	_px = x; _pz = z; _c = cos(ry); _s = sin(ry); _ry = ry

## بُعد النقطة من حافة أقرب شارع/طريق (متر)
func _street_edge(p: Vector2) -> float:
	return W.road_dist(p.x, p.y) - WorldData.STREET_HW

## لوح زنك مايل: (x, y, z) = نص السطح، tilt موجبة = الوش (+z المحلي) أوطى. len = الطول مع الميلة
static func sheet(sc: Scatter, x: float, y: float, z: float, ry: float, tilt: float, w: float, len: float, col: Color) -> void:
	var c := cos(ry)
	var s := sin(ry)
	var ct := cos(tilt)
	var st := sin(tilt)
	var k := Vector2i(floori((x + WorldData.HALF) / sc.chunk), floori((z + WorldData.HALF) / sc.chunk))
	if not sc.cells.has(k): sc.cells[k] = []
	sc.cells[k].append([Transform3D(Vector3(c * w, 0, -s * w), Vector3(s * st, ct, c * st) * 0.09, Vector3(s * ct, -st, c * ct) * len, Vector3(x, y, z)), col])

func zinc_col(share_new := 0.40, share_rust := 0.15) -> Color:
	var r := R.randf()
	var c := Color(ZINC_NEW) if r < share_new else (Color(ZINC_RUST) if r > 1.0 - share_rust else Color(ZINC_OLD))
	return c * rr(0.92, 1.06)

# ------------------------------------------------------------------ في خيط تاني (world_builder._build_async)
func scatters() -> Dictionary:
	var L := {}
	for key: String in KEYS:
		var src: Scatter = B.S[key]
		# قطعة = البلاطة كلها (draw calls أقل)، والحاجات الصغيرة من غير ظل.
		# التقيل (مضلعات كتيرة) قطعته أصغر: البرّه الكاميرا أو البعيد من الظل ما بيترسم
		var ch := 60.0 if SMALL.has(key) else 100.0 if DETAIL.has(key) else (150.0 if HEAVY.has(key) or Quality.tier <= Quality.MEDIUM else WorldData.TILE)
		var far: float = src.max_dist
		if CLOSE.has(key): ch = 50.0; far = minf(far, Quality.small_props() * 0.8)
		elif SMALL.has(key): far = minf(far, Quality.small_props())
		elif DETAIL.has(key): ch = 60.0; far = minf(far, Quality.small_props() * 1.4)
		if People.KEYS.has(key): ch = 30.0 if Quality.tier > Quality.LOW else 45.0; far = Quality.people_range()      # الخفيف: رسمات أقل
		far = minf(far, Quality.town_far())
		L[key] = src.like(ch, far, src.cast and not NO_SHADOW.has(key))
	return L

## حيشان البلاطة كلها: أرقام بس، من غير عُقد. بيوت اللاعب بتفضل للخيط الأساسي (فيها عُقد)
func place(k: Vector2i, L: Dictionary, col_on: bool, out: Dictionary) -> void:
	var lamps: Array[float] = []
	_lamps = lamps
	var mine := []
	for j in W.plot_tiles.get(k, []):
		if Homes.of_plot(int(j)).is_empty(): _plot(int(j), L, col_on, null)
		else: mine.append(int(j))
	_poles(k, L, col_on)
	out["lamps"] = lamps; out["mine"] = mine

func has_any(k: Vector2i) -> bool: return not W.plot_tiles.get(k, []).is_empty() or has_rest(k)
func has_rest(k: Vector2i) -> bool:
	return (not W.market.is_empty() and W.tile_key(float(W.market["x"]), float(W.market["z"])) == k) or not facility.in_tile(k).is_empty() or not MarketRows.in_tile(k).is_empty() or not StationYard.in_tile(k).is_empty()

## الفاضل: السوق والمرافق والمواقف وبيوت اللاعب
func rest(k: Vector2i, node: Node3D, L: Dictionary, col_on: bool, out: Dictionary) -> void:
	var lamps: Array[float] = out["lamps"]
	_lamps = lamps
	if not W.market.is_empty() and W.tile_key(float(W.market["x"]), float(W.market["z"])) == k: _market(L, col_on)
	for f: Dictionary in facility.in_tile(k): facility.build(f, L, col_on, node); facility.sign_board(f, node)
	var t0 := Time.get_ticks_usec()
	for r: Dictionary in MarketRows.in_tile(k):
		if r["kind"] == "hall": await MarketHall.build(self, r, L, col_on, node, false)
		else: MarketRows.build(self, r, L, col_on)
		_lamps = lamps
		if Time.get_ticks_usec() - t0 > B.budget_us:
			await B.get_tree().process_frame
			_lamps = lamps; t0 = Time.get_ticks_usec()
	for s: Dictionary in StationYard.in_tile(k): StationYard.build(self, s, L, col_on, node)
	for j: int in out["mine"]: _plot(j, L, col_on, node)

# ------------------------------------------------------------------ بلاطة
func build_tile(k: Vector2i, node: Node3D, col_on: bool, sync: bool) -> void:
	var idx: Array = W.plot_tiles.get(k, [])
	var has_market: bool = not W.market.is_empty() and W.tile_key(float(W.market["x"]), float(W.market["z"])) == k
	var fac: Array = facility.in_tile(k)
	var rows := MarketRows.in_tile(k)
	var yards := StationYard.in_tile(k)
	if idx.is_empty() and not has_market and fac.is_empty() and rows.is_empty() and yards.is_empty(): return
	var t0 := Time.get_ticks_usec()
	var lamps: Array[float] = []
	_lamps = lamps
	node.set_meta("lamps", lamps)
	var L := scatters()
	var n := 0
	for j in idx:
		_plot(int(j), L, col_on, node)
		n += 1
		if not sync and (n & 3) == 0 and Time.get_ticks_usec() - t0 > B.budget_us:
			await B.get_tree().process_frame
			_lamps = lamps
			t0 = Time.get_ticks_usec()
	if has_market: _market(L, col_on)
	for f: Dictionary in fac:
		facility.build(f, L, col_on, node)
		facility.sign_board(f, node)
	for r: Dictionary in rows:
		if r["kind"] == "hall":
			await MarketHall.build(self, r, L, col_on, node, sync)
			_lamps = lamps; t0 = Time.get_ticks_usec()
		else: MarketRows.build(self, r, L, col_on)
		if not sync and Time.get_ticks_usec() - t0 > B.budget_us:
			await B.get_tree().process_frame
			_lamps = lamps; t0 = Time.get_ticks_usec()
	for s: Dictionary in yards: StationYard.build(self, s, L, col_on, node)
	_poles(k, L, col_on)
	for key: String in L:
		L[key].build(node)
		if People.KEYS.has(key): People.tag(L[key])
		if not sync and Time.get_ticks_usec() - t0 > B.budget_us:
			await B.get_tree().process_frame
			t0 = Time.get_ticks_usec()

# ------------------------------------------------------------------ الناس
## زول واحد (yaw = الجهة الببص عليها). solid: ما بتمشي جواهو. المكان بيعتمد على البذرة بس، ما على مستوى الجودة
func person(L: Dictionary, key: String, p: Vector2, y: float, yaw: float, solid := false, group := -1, cloth := "", size := 1.0) -> void:
	var cols: Array = People.ROBES if key.begins_with("man") else (People.TOBES if key.begins_with("woman") or key.begins_with("girl") else TrafficBike.SHIRTS)
	var s := P.randf_range(0.94, 1.05) * size
	var c := (Color(cloth) if cloth != "" else Color(str(cols[P.randi() % cols.size()]))) * P.randf_range(0.92, 1.05)
	if group < 0: group = People.YARD_SIT if key.ends_with("Sit") else People.YARD
	L[key].add(p.x, y, p.y, yaw + P.randf_range(-0.25, 0.25), s, s, People.paint(c, group))
	if solid: People.solid(p.x, p.y, 0.28, group)

# ------------------------------------------------------------------ الحوش
func _wall(L: Dictionary, a: Vector2, b: Vector2, H: float, col: Color, col_on: bool, straw := false) -> void:
	var len := a.distance_to(b)
	if len < 0.3: return
	var m := (a + b) * 0.5
	var ry := atan2(-(b.y - a.y), b.x - a.x)
	if straw:
		var n := maxi(1, roundi(len / 4.4))
		for i in n:
			var p := a.lerp(b, (i + 0.5) / n)
			L["fence"].add(p.x, gh(p.x, p.y) - 0.08, p.y, ry + rr(-0.035, 0.035), len / n / 3.96, H * rr(0.9, 1.1), col * rr(0.9, 1.06), 0, 0, 1.0)
	else:
		L["wall"].add(m.x, gh(m.x, m.y) - 0.25, m.y, ry, len + 0.3, H + 0.25, col, 0, 0, 0.3)
		wall_trim(L, a, b, gh(m.x, m.y) - 0.25, H + 0.25, col, _brick)
	if col_on: Collision.add_box(m.x, m.y, len * 0.5, 0.18, ry, H)

## شكل الحيطة القريب: راس وكعب، قطعة كل 4 م تقريباً فوق الصندوق الواحد البيترسم من بعيد.
## العشوائية من المكان ما من R، عشان الحيشان والعوائق ما تتحرك من محلها
static func wall_trim(L: Dictionary, a: Vector2, b: Vector2, y: float, h: float, col: Color, brick: bool) -> void:
	var len := a.distance_to(b)
	var ry := atan2(-(b.y - a.y), b.x - a.x)
	var n := maxi(1, roundi(len / (3.8 if brick else 4.4)))
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		var v := LifeClock.h01(int(p.x * 10.0), int(p.y * 10.0))
		if brick: L["wbrick"].add(p.x, y, p.y, ry, (len + 0.3) / n, h, col * (1.0 + (v - 0.5) * 0.05), 0, 0, 1.0)
		else: L["wmud"].add(p.x, y, p.y, ry + (PI if v > 0.5 else 0.0), (len + 0.3) / n, h * (0.985 + 0.035 * fmod(v * 7.0, 1.0)), col * (1.0 + (v - 0.5) * 0.09), 0, 0, 1.0)

## مكان الباب على واجهة الحوش (نفس حساب _plot)، لدليل الدرب. صف الدكاكين (4) ما عندو باب: نص الواجهة
static func gate_x(j: int) -> float:
	var w := WorldData.plots[j * 6 + 2]
	if int(WorldData.plots[j * 6 + 5]) == 4: return 0.0
	var data := WorldData.plot_rooms(j)
	if data.size() >= 2: return clampf(data[0], -w * 0.5 + GATE_W * 0.5 + 0.6, w * 0.5 - GATE_W * 0.5 - 0.6)
	var r := RandomNumberGenerator.new()
	r.seed = j * 7919 + 1301
	return r.randf_range(-w * 0.22, w * 0.22)

func _plot(j: int, L: Dictionary, col_on: bool, node: Node3D) -> void:
	var o := j * 6
	var w: float = W.plots[o + 2]
	var d: float = W.plots[o + 3]
	var ry: float = W.plots[o + 4]
	var kind := int(W.plots[o + 5])
	R.seed = j * 7919 + 1301
	P.seed = hash("people%d" % j)          # البذور المتتالية أول رقم فيها متشابه
	_frame(W.plots[o], W.plots[o + 1], ry)
	_j = j
	_brick = LifeClock.h01(j, 11) < 0.42
	var hw := w * 0.5
	var hd := d * 0.5
	var mine := Homes.of_plot(j)
	if not mine.is_empty(): HomeBuilder.build(self, mine, L, hw, hd, node, col_on); return
	var data: PackedFloat32Array = W.plot_rooms(j)
	var zone := 0
	var gx := rr(-w * 0.22, w * 0.22)
	_busy.clear(); _seats.clear(); _yard_doors.clear()
	if data.size() >= 2:
		gx = clampf(data[0], -hw + GATE_W * 0.5 + 0.6, hw - GATE_W * 0.5 - 0.6)
		zone = clampi(int(data[1]), 0, 2)
		_rm = data.slice(2)
	else:
		_rm = _made_up_rooms(hw, hd)
	var straw := zone == 2 and R.randf() < 0.75
	# الحيطة: كريمي وطين ملبّس ورمادي وطوب مصفر، والوردي نادر
	var wc := pick(WALL_COLS) * rr(0.92, 1.05)
	if R.randf() < 0.02: wc = Color("ac8c74")
	var H := rr(1.8, 2.2)
	if straw: wc = pick(FENCE_COLS); H = rr(1.45, 1.8)
	elif zone == 2: H = rr(1.5, 1.8)
	var BL := _w(-hw, -hd)
	var BR := _w(hw, -hd)
	var FR := _w(hw, hd)
	var FL := _w(-hw, hd)
	_wall(L, BL, BR, H, wc, col_on, straw)
	_wall(L, BL, FL, H, wc, col_on, straw)
	_wall(L, BR, FR, H, wc, col_on, straw)
	if kind == 4:
		# دكاكين على الشارع بدل الحيطة القدّامية. الأوض بتتقص ورا الدكاكين
		var sp := _w(0, hd - 5.3)
		_shop_row(L, sp.x, sp.y, ry, (w - 1.0) / 30.0, col_on)
		gx = 1e9
		_clip_front(hd - 8.3)
	else:
		_wall(L, FL, _w(gx - GATE_W * 0.5, hd), H, wc, col_on, straw)
		_wall(L, _w(gx + GATE_W * 0.5, hd), FR, H, wc, col_on, straw)
		_gate(L, gx, hd, H, wc, straw)
		if col_on: Walkers.add_door(_w(gx, hd), ry)
	# شوية بيوت بس فيها نور بالليل: لمبة أو فانوس قدام أوضة، وبعضها على الباب
	_lamp_seed = LifeClock.h01(j, 5)
	if gx < 1e8 and LifeClock.h01(j, 6) < 0.32:
		var gl := _w(gx + GATE_W * 0.5 + 0.16, hd + 0.3)
		lamp(gl.x, gh(gl.x, gl.y) + maxf(H, 1.95) + 0.2, gl.y, ry, NightLights.GATE, _lamp_seed)
	_tall = W.tall_plots.has(j)
	_rooms(L, hw, hd, zone, wc, col_on)
	_yard(L, hw, hd, gx, zone, col_on)
	if not _rm.is_empty(): _family(L, j, hw, hd, gx, col_on)

## باب حديد بضلفتين (فاتح لجوه شوية) بين عمودين طوب أعلى من الحيطة
func _gate(L: Dictionary, gx: float, hd: float, H: float, wc: Color, straw: bool) -> void:
	var g1 := _w(gx - GATE_W * 0.5, hd - 0.05)
	var g2 := _w(gx + GATE_W * 0.5, hd - 0.05)
	if straw:
		for g: Vector2 in [g1, g2]: L["post"].add(g.x, gh(g.x, g.y) - 0.1, g.y, _ry, 1.6, H + 0.5, Color("6e5a45"), 0, 0, 1.6)
		if R.randf() < 0.5: L["gate"].add(g1.x, gh(g1.x, g1.y), g1.y, _ry + rr(0.4, 1.4), 0.55, 0.72, Color(ZINC_OLD), 0, 0, 1.0)
		return
	var gc := pick(GATE_MIX)
	var pc := wc * 0.93 if R.randf() < 0.6 else Color("b39a72")
	for s: float in [-1.0, 1.0]:
		var p := _w(gx + s * (GATE_W * 0.5 + 0.16), hd)
		var py := gh(p.x, p.y) - 0.25
		var ph := maxf(H, 1.95) + 0.55
		L["pillar"].add(p.x, py, p.y, _ry, 0.42, ph, pc, 0, 0, 0.42)
		L["trim"].add(p.x, py, p.y, _ry, 0.52, 0.62, pc * 0.82, 0, 0, 0.52)
		L["trim"].add(p.x, py + ph - 0.2, p.y, _ry, 0.49, 0.07, pc * 0.95, 0, 0, 0.49)
		L["trim"].add(p.x, py + ph - 0.02, p.y, _ry, 0.56, 0.1, pc * 1.04, 0, 0, 0.56)
	var a1 := rr(0.0, 1.2) if R.randf() < 0.7 else 0.0
	var a2 := rr(0.0, 1.2) if R.randf() < 0.5 else 0.0
	L["gate"].add(g1.x, gh(g1.x, g1.y), g1.y, _ry + a1, 0.56, 1.0, gc, 0, 0, 1.0)
	L["gate"].add(g2.x, gh(g2.x, g2.y), g2.y, _ry + PI - a2, 0.56, 1.0, gc, 0, 0, 1.0)

## حوش من غير بيانات: بيت في الآخر وأوضة على الجنب (نفس توزيع النسخة القديمة)
func _made_up_rooms(hw: float, hd: float) -> PackedFloat32Array:
	var hx := rr(-(hw - 4.6), hw - 4.6)
	var out := PackedFloat32Array([hx, -hd + 3.7, 8.4, 6.6])
	if R.randf() < 0.75 and hd > 9.0:
		var sg := -signf(hx) if absf(hx) > 1.0 else 1.0
		out.append_array(PackedFloat32Array([sg * (hw - 2.3), rr(-hd + 9.6, hd - 5.6), 3.8, 4.4]))
	return out

func _clip_front(zmax: float) -> void:
	var out := PackedFloat32Array()
	for i in range(0, _rm.size() - 3, 4):
		var z0 := _rm[i + 1] - _rm[i + 3] * 0.5
		var z1 := minf(_rm[i + 1] + _rm[i + 3] * 0.5, zmax)
		if z1 - z0 >= 2.0: out.append_array(PackedFloat32Array([_rm[i], (z0 + z1) * 0.5, _rm[i + 2], z1 - z0]))
	_rm = out

## الجهة البتفتح عليها الأوضة: لجوه الحوش، ويا ريت من الضلع الطويل، وما تكون مسدودة بأوضة تانية. 0 = +z، 1 = +x، 2 = −z، 3 = −x
func _facing(i: int, hw: float, hd: float) -> int:
	var x := _rm[i]
	var z := _rm[i + 1]
	var w := _rm[i + 2] * 0.5
	var d := _rm[i + 3] * 0.5
	var gaps := [hd - z - d, hw - x - w, hd + z - d, hw + x - w]
	for q in range(0, _rm.size() - 3, 4):
		if q == i: continue
		var dx := _rm[q] - x
		var dz := _rm[q + 1] - z
		var w2 := _rm[q + 2] * 0.5
		var d2 := _rm[q + 3] * 0.5
		if absf(dx) < w + w2 - 0.4:
			var s := 0 if dz > 0.0 else 2
			gaps[s] = minf(gaps[s], maxf(absf(dz) - d - d2, 0.0))
		if absf(dz) < d + d2 - 0.4:
			var s := 1 if dx > 0.0 else 3
			gaps[s] = minf(gaps[s], maxf(absf(dx) - w - w2, 0.0))
	var best := 0
	var bs := -1e9
	for q in 4:
		var long_side: bool = (w >= d) == (q % 2 == 0)
		var sc: float = minf(gaps[q], 7.0) + (2.4 if long_side else 0.0) - (6.0 if gaps[q] < 1.2 else 0.0)
		if sc > bs: bs = sc; best = q
	return best

var _brick := false                   # حيطة الحوش الحالي طوب بأعمدة، ولا طين براس مدوّر
var _j := 0
var _lamp_seed := 1.0
func _room_lamp(v: Vector2, y: float, ry: float) -> void:
	if _lamp_seed > NightLights.HOUSE_SHARE: return
	var p := _loc(v)
	lamp(p.x, y + 2.3, p.y, ry, NightLights.HOUSE, _lamp_seed / NightLights.HOUSE_SHARE)
	_lamp_seed = 9.0                                   # نور واحد للبيت

var _tall := false                    # حوش فيهو بيت طابقين (sectors.two_storey)
func _rooms(L: Dictionary, hw: float, hd: float, zone: int, wc: Color, col_on: bool) -> void:
	var tall := -1
	if _tall:
		for i in range(0, _rm.size() - 3, 4):
			if minf(_rm[i + 2], _rm[i + 3]) >= 4.4 and (tall < 0 or _rm[i + 2] * _rm[i + 3] > _rm[tall + 2] * _rm[tall + 3]): tall = i
	var yard_zinc := zinc_col()
	var shut := pick(SHUTTERS)
	for i in range(0, _rm.size() - 3, 4):
		var lx := _rm[i]
		var lz := _rm[i + 1]
		var q := _facing(i, hw, hd)
		if i == tall and _rm[i + 2] >= _rm[i + 3] and hd - lz - _rm[i + 3] * 0.5 > 1.8: q = 0      # بيت الطابقين وشو على الشارع
		var fw := _rm[i + 2] if q % 2 == 0 else _rm[i + 3]      # عرض الوش
		var fd := _rm[i + 3] if q % 2 == 0 else _rm[i + 2]      # العمق
		var a := q * PI * 0.5
		var ry := _ry + a
		var fwd := Vector2(sin(a), cos(a))                       # جهة الوش (محلي)
		var side := Vector2(cos(a), -sin(a))
		var at := Vector2(lx, lz)
		var p := _w(lx, lz)
		var y := gh(p.x, p.y) - 0.12
		var col := wc if R.randf() < 0.45 else pick(WALL_COLS) * rr(0.94, 1.06)
		if R.randf() < 0.05: col = Color(["c9a24a", "9fb8c0", "c4b088"][R.randi() % 3])
		var big := maxf(fw, fd)
		var small := minf(fw, fd)
		var roof := R.randf()
		if i == tall:
			TwoStorey.draw(self, L, p, y, ry, fw, fd, col.lerp(Color("d2c4a0"), 0.45), shut, col_on)
			continue
		var is_straw: bool = roof >= ROOF_SHARE[zone][0] and roof < ROOF_SHARE[zone][1] and big < 6.9 and small > 2.6
		if is_straw:
			if big / small < 1.4 and R.randf() < (0.6 if zone == 2 else 0.35):        # قطية
				var s := clampf(small / 4.9, 0.72, 1.15)
				L["tukul"].add(p.x, y + 0.04, p.y, ry, s, s * rr(0.94, 1.08), Color(str(STRAW_COLS[R.randi() % 4])))
				if col_on: Collision.add_circle(p.x, p.y, 2.12 * s, 3.0 * s)
				continue
			var h := rr(1.9, 2.15)                                                      # أوضة بسقف قش
			L["wall"].add(p.x, y, p.y, ry, fw - 0.5, h, col, 0, 0, fd - 0.5)
			_skirt(L, i, p, y, ry, fw - 0.5, fd - 0.5, h - 0.1, col)
			var sy := rr(0.85, 1.1) * clampf(small / 4.2, 0.75, 1.3)
			L["thatch"].add(p.x, y + h - Props.THATCH_Y * sy, p.y, ry, fw / 4.7, sy, Color(str(STRAW_COLS[R.randi() % 4])), 0, 0, fd / 4.3)
			var dp := _loc(at + fwd * (fd * 0.5 - 0.25))
			L["frontS"].add(dp.x, y, dp.y, ry, 0.95, 0.9, shut, 0, 0, 1.0)
			_room_lamp(at + fwd * (fd * 0.5 - 0.25) + side * 0.8, y - 0.2, ry)
			if col_on: Collision.add_box(p.x, p.y, fw * 0.5 - 0.25, fd * 0.5 - 0.25, ry, h + 0.5)
			continue
		var zc := yard_zinc if R.randf() < 0.7 else zinc_col()
		if small > 8.4:                                                                # مبنى عريض: سقف بميلتين
			if fw < fd: ry += PI * 0.5
			gable(L, p.x, y, p.y, ry, big, small, 4.2, col, zc)
			var gp := _loc(at + fwd * (fd * 0.5))
			for u: float in [-0.25, 0.25]:
				var fp := _loc(at + fwd * (fd * 0.5) + side * fw * u)
				L["frontM"].add(fp.x, y, fp.y, _ry + a, 1, 1, shut)
			if col_on: Collision.add_box(p.x, p.y, big * 0.5, small * 0.5, ry, 3.9)
			continue
		if roof >= ROOF_SHARE[zone][1]:                                                 # خرسانة بسقف مسطح وساتر
			L["wall"].add(p.x, y, p.y, ry, fw, 3.0, col, 0, 0, fd)
			L["wall"].add(p.x, y + 2.95, p.y, ry, fw + 0.36, 0.28, col * 0.9, 0, 0, fd + 0.36)
			_skirt(L, i, p, y, ry, fw, fd, 3.0, col)
			for s: float in [-1.0, 1.0]:                                                 # الساتر
				var e1 := _loc(at + fwd * s * (fd * 0.5 + 0.08))
				var e2 := _loc(at + side * s * (fw * 0.5 + 0.08))
				L["wall"].add(e1.x, y + 3.2, e1.y, ry, fw + 0.36, 0.42, col, 0, 0, 0.2)
				L["wall"].add(e2.x, y + 3.2, e2.y, ry, 0.2, 0.42, col, 0, 0, fd)
				var e3 := _loc(at + side * s * fw * 0.3 - fwd * (fd * 0.5 + 0.35))           # مزاريب المطر
				L["trim"].add(e3.x, y + 3.1, e3.y, ry, 0.1, 0.08, Color("8f9498"), 0, 0, 0.6)
			_vents(L, at, fwd, side, fw, fd, y + 2.35, ry, col)
			_fronts(L, at + fwd * fd * 0.5, side, fw, y, ry, shut)
			_room_lamp(at + fwd * fd * 0.5, y + 0.2, ry)
			if col_on: Collision.add_box(p.x, p.y, fw * 0.5, fd * 0.5, ry, 3.25)
			continue
		# الزنك المايل، والبرندة لجوه الحوش لو الأوضة كبيرة
		var ver := 0.0
		if fw >= 7.0 and fd >= 4.4: ver = clampf(fd * 0.38, 1.7, 2.8)
		elif fw >= 4.4 and fd >= 5.2: ver = clampf(fd * 0.32, 1.6, 2.4)
		var bd := fd - ver
		var Hb := (3.15 if ver > 0.0 else rr(2.75, 3.0)) if small > 2.7 else rr(2.1, 2.4)
		var tan_a := Hb * 0.15 / bd
		var bp := _loc(at - fwd * (ver * 0.5))
		L["body"].add(bp.x, y, bp.y, ry, fw, Hb, col, 0, 0, bd)
		var tilt := atan(tan_a)
		_skirt(L, i, bp, y, ry, fw, bd, Hb * 0.85, col)
		if small > 2.7: _vents(L, at - fwd * (ver * 0.5), fwd, side, fw, bd, y + Hb * 0.72, ry, col)
		# لوح خشب تحت طرف الزنك قدّام وورا
		var wood := Color("5f4a36") if LifeClock.h01(_j, 40 + i) < 0.7 else shut * 0.8
		for s: float in [1.0, -1.0]:
			var ep := _loc(at + fwd * s * (fd * 0.5 + 0.25))
			L["trim"].add(ep.x, y + Hb - tan_a * (fd * 0.5 + s * (fd * 0.5 + 0.25)) - 0.13, ep.y, ry, fw + 0.42, 0.13, wood, 0, 0, 0.05)
		if ver > 0.0:
			# عروق البرندة: مرينة فوق العيدان، وعوارض نازلة مع ميلة السقف، ومصطبة تحت
			var fp := _loc(at + fwd * (fd * 0.5 - ver * 0.5))
			L["trim"].add(fp.x, y, fp.y, ry, fw, 0.19, Color("a08c6e"), 0, 0, ver)
			var gp := _loc(at + fwd * (fd * 0.5 - 0.12))
			L["trim"].add(gp.x, y + Hb - tan_a * (fd - 0.12) - 0.25, gp.y, ry, fw + 0.1, 0.12, wood, 0, 0, 0.1)
			var nb := maxi(3, roundi(fw / 1.3))
			for u in nb:
				var rp := _loc(at + fwd * (fd * 0.5 - ver * 0.5 + 0.1) + side * lerpf(-fw * 0.5 + 0.12, fw * 0.5 - 0.12, float(u) / (nb - 1)))
				sheet(L["trim"], rp.x, y + Hb - tan_a * (bd + ver * 0.5 + 0.1) - 0.13, rp.y, ry, tilt, 0.07, ver + 0.2, wood)
		sheet(L["zinc"], p.x, y + Hb - tan_a * fd * 0.5 + 0.05, p.y, ry, tilt, fw + 0.5, (fd + 0.6) / cos(tilt), zc)
		if small < 2.7:
			var dp := _loc(at + fwd * (fd * 0.5 - ver))
			L["frontS"].add(dp.x, y, dp.y, ry, 0.95, 0.88, shut, 0, 0, 1.0)
		else:
			_fronts(L, at + fwd * (fd * 0.5 - ver), side, fw, y, ry, shut)
			_room_lamp(at + fwd * (fd * 0.5 - ver), y + 0.1, ry)
		if ver > 0.0:
			var np := maxi(2, roundi(fw / 3.3) + 1)
			var ph := Hb - tan_a * (fd - 0.12)
			if col_on: Collision.add_roof(p.x, p.y, fw * 0.5 + 0.25, fd * 0.5 + 0.3, ry, ph, Hb + 0.1)
			for u in np:
				var pp := _loc(at + fwd * (fd * 0.5 - 0.12) + side * lerpf(-fw * 0.5 + 0.15, fw * 0.5 - 0.15, float(u) / (np - 1)))
				L["post"].add(pp.x, y, pp.y, ry, 1.0, ph, Color("6b5540"), 0, 0, 1.0)
				if col_on: Collision.add_circle(pp.x, pp.y, 0.08)
			if R.randf() < 0.45:
				var ap := _loc(at + fwd * (fd * 0.5 - ver * 0.5) + side * rr(-fw * 0.25, fw * 0.25))
				L["angareb"].add(ap.x, y + 0.1, ap.y, ry + rr(-0.1, 0.1))
				_seats.append([ap, y + 0.6, ry])
		if col_on: Collision.add_box(bp.x, bp.y, fw * 0.5, bd * 0.5, ry, Hb)
		if fw > 6.0 and R.randf() < 0.13:                                               # لوح شمسي
			var s0 := rr(-fw * 0.3, fw * 0.3)
			var sp := _loc(at - fwd * fd * 0.2 + side * s0)
			sheet(L["zinc"], sp.x, y + Hb - tan_a * fd * 0.3 + 0.22, sp.y, ry, tilt + 0.08, 1.9, 1.1, Color("1c2636"))

## كعب الأوضة تحت (غامق، أو مدهون لون) وحزام تحت السقف. top = أوطى نقطة في راس الحيطة
func _skirt(L: Dictionary, i: int, p: Vector2, y: float, ry: float, w: float, d: float, top: float, col: Color) -> void:
	var v := LifeClock.h01(_j, 60 + i)
	var h := 0.42
	var c := col * 0.76
	if v < 0.36:                                                                     # دهان لحدي نص الشباك
		h = 1.0
		c = Color(SKIRTS[int(v / 0.36 * SKIRTS.size()) % SKIRTS.size()])
	L["trim"].add(p.x, y, p.y, ry, w + 0.07, h, c, 0, 0, d + 0.07)
	L["trim"].add(p.x, y + top - 0.2, p.y, ry, w + 0.06, 0.14, col * 1.06, 0, 0, d + 0.06)

## طاقات تهوية صغيرة فوق، في الجنبين والضهر، عشان الأوضة ما تبقى علبة صمّة
func _vents(L: Dictionary, at: Vector2, fwd: Vector2, side: Vector2, w: float, d: float, y: float, ry: float, col: Color) -> void:
	for e: Array in [[side, w * 0.5, d, fwd], [-side, w * 0.5, d, fwd], [-fwd, d * 0.5, w, side]]:
		var out: Vector2 = e[0]
		var along: Vector2 = e[3]
		var len: float = e[2]
		var n := 1 if len < 5.0 else 2
		var a := ry if out == -fwd else ry + PI * 0.5
		for q in n:
			var p := _loc(at + out * float(e[1]) + along * len * ((q + 0.5) / n - 0.5))
			L["trim"].add(p.x, y - 0.06, p.y, a, 0.62, 0.44, col * 1.08, 0, 0, 0.08)
			L["trim"].add(p.x, y, p.y, a, 0.46, 0.30, Color("2e2a26"), 0, 0, 0.11)

func _loc(v: Vector2) -> Vector2: return _w(v.x, v.y)

## أبواب وشبابيك بمقاس ثابت على الوش: واحد لكل 4–5 م
func _fronts(L: Dictionary, mid: Vector2, side: Vector2, fw: float, y: float, ry: float, col: Color) -> void:
	if fw < 3.2:
		var p := _loc(mid)
		L["frontS"].add(p.x, y, p.y, ry, 1, 1, col); _yard_doors.append([p, ry])
		return
	var n := clampi(int(fw / 4.2), 1, 4)
	for i in n:
		var p := _loc(mid + side * fw * ((i + 0.5) / n - 0.5))
		L["frontM"].add(p.x, y, p.y, ry, 1, 1, col)
		if i == 0: _yard_doors.append([_loc(mid + side * (fw * (0.5 / n - 0.5) + 0.55)), ry])

## مبنى طويل بسقف زنك بميلتين. w على طول القمة، H ارتفاع القمة
static func gable(L: Dictionary, x: float, y: float, z: float, ry: float, w: float, d: float, H: float, col: Color, zc: Color, eave := 0.45) -> void:
	L["hall"].add(x, y, z, ry, w, H, col, 0, 0, d)
	var rise := H * (1.0 - Props.HALL_WALL)
	var tilt := atan(rise / (d * 0.5))
	var run := d * 0.5 + eave
	for s: float in [1.0, -1.0]:
		var ryy := ry if s > 0.0 else ry + PI
		sheet(L["zinc"], x + sin(ryy) * run * 0.5, y + H - tan(tilt) * run * 0.5 + 0.06, z + cos(ryy) * run * 0.5, ryy, tilt, w + 0.8, run / cos(tilt) + 0.04, zc if s > 0.0 else zc * 0.96)

# ------------------------------------------------------------------ حاجات الحوش
func _free(x: float, z: float, r: float) -> bool:
	for i in range(0, _rm.size() - 3, 4):
		var dx := maxf(absf(x - _rm[i]) - _rm[i + 2] * 0.5, 0.0)
		var dz := maxf(absf(z - _rm[i + 1]) - _rm[i + 3] * 0.5, 0.0)
		if dx * dx + dz * dz < r * r: return false
	for b in _busy:
		if Vector2(x - b.x, z - b.y).length() < r + b.z: return false
	return true

func _yard(L: Dictionary, hw: float, hd: float, gx: float, zone: int, col_on: bool) -> void:
	var has_gate := gx < 1e8
	var rooms := _rm.size() / 4
	if has_gate: _busy.append(Vector3(gx, hd - 1.0, 1.8))      # الباب فاضي
	# راكوبة لو في مكان
	if R.randf() < (0.35 if rooms > 0 else 0.7):
		for t in 4:
			var kx := rr(-hw + 2.6, hw - 2.6)
			var kz := rr(-hd + 2.4, hd - 2.4)
			if not _free(kx, kz, 2.1): continue
			var kp := _w(kx, kz)
			L["rakuba"].add(kp.x, gh(kp.x, kp.y), kp.y, _ry, 1, rr(0.95, 1.05), Color(str(STRAW_COLS[R.randi() % 4])))
			_busy.append(Vector3(kx, kz, 2.3))
			var ap := _w(kx + rr(-0.6, 0.6), kz)
			L["angareb"].add(ap.x, gh(ap.x, ap.y), ap.y, _ry + rr(-0.2, 0.2))
			_seats.append([ap, gh(ap.x, ap.y) + 0.5, _ry])
			break
	# الأزيار: جوه جنب الباب، أو «سبيل» برّه الباب
	if has_gate and rooms > 0:
		var side := 2.6 if gx < 0.0 else -2.6      # أقل من 2.4 بيركب في فسحة الباب وما بيتخت
		if zone < 2 and R.randf() < 0.18:
			var zp := _w(gx + side, hd + 0.55)
			if _street_edge(zp) > 0.4:
				L["zir"].add(zp.x, gh(zp.x, zp.y), zp.y, _ry)
				if col_on: Collision.add_circle(zp.x, zp.y, 0.45)
		elif R.randf() < 0.8 and _free(gx + side, hd - 0.75, 0.6):
			var zp := _w(gx + side, hd - 0.75)
			L["zir"].add(zp.x, gh(zp.x, zp.y), zp.y, _ry + PI)
			_busy.append(Vector3(gx + side, hd - 0.75, 0.7))
			if col_on: Collision.add_circle(zp.x, zp.y, 0.45)
		if zone < 2 and R.randf() < 0.14:
			var bp := _w(gx - side * 1.15, hd + 0.5)
			if _street_edge(bp) > 0.3:
				L["bench"].add(bp.x, gh(bp.x, bp.y), bp.y, _ry)
				if P.randf() < 0.3: person(L, "manSit", bp, gh(bp.x, bp.y) + 0.48, _ry)
	# كوم طوب أحمر جنب الحيطة (بنا جديد)
	if R.randf() < 0.04 and _free(-hw + 1.6, 0.0, 1.2):
		var bp := _w(-hw + 1.2, 0.0)
		L["wall"].add(bp.x, gh(bp.x, bp.y) - 0.1, bp.y, _ry, 1.0, 1.0, Color("8a4a2c"), 0, 0, 2.0)
	# الشجر: 88% من الحيشان في الوسط والشمال، وأقل في الأطراف
	var share := 0.55 if zone == 2 else (0.88 if rooms > 0 else 0.6)
	var want := (2 if R.randf() < 0.16 else 1) if R.randf() < share else 0
	for t in 9:
		if want == 0: break
		var nx := rr(-hw + 1.8, hw - 1.8)
		var nz := rr(-hd + 1.8, hd - 1.8)
		if not _free(nx, nz, 1.1): continue
		want -= 1
		_busy.append(Vector3(nx, nz, 2.6))
		_tree(L, _w(nx, nz), zone, col_on)
	if rooms == 0 and has_gate: _lived_in(L, hw, hd, gx, col_on)
	# نيمة في الشارع قدّام الحوش
	if zone < 2 and R.randf() < 0.24:
		var sx := rr(-hw + 2.0, hw - 2.0)
		if absf(sx - gx) > 2.8:
			var sp := _w(sx, hd + rr(1.2, 1.8))
			if _street_edge(sp) > 0.8:
				L["neem"].add(sp.x, gh(sp.x, sp.y) - 0.1, sp.y, R.randf() * TAU, rr(0.8, 1.1))
				if col_on: Collision.add_circle(sp.x, sp.y, 0.4)

## ناس البيت ده (People.family): كل واحد في مكان معقول، وبمواعيدو. والحوش بيتسجّل عند Walkers عشان في زول منهم ماشي
func _family(L: Dictionary, j: int, hw: float, hd: float, gx: float, col_on: bool) -> void:
	var spot := func(r: float) -> Vector2:
		for t in 14:
			var x := P.randf_range(-hw + 1.2, hw - 1.2)
			var z := P.randf_range(-hd + 1.2, hd - 1.2)
			if _free(x, z, r): return Vector2(x, z)
		return Vector2(1e9, 0)
	var seats := _seats.duplicate()
	var play: Vector2 = spot.call(1.7)
	if play.x < 1e8: _busy.append(Vector3(play.x, play.y, 1.4))
	var kids := 0
	for who: String in People.family(j):
		if who in ["boy", "girl", "toddler"]:
			var big := who != "toddler"
			var size := P.randf_range(0.82, 1.16) if big else P.randf_range(0.6, 0.72)
			var a := TAU * (kids * 0.27) + P.randf_range(-0.2, 0.2)
			kids += 1
			var q := play + Vector2(sin(a), cos(a)) * 0.95 if play.x < 1e8 else spot.call(0.45) as Vector2
			if q.x > 1e8: continue
			var g := _loc(q)
			var sit := P.randf() < (0.35 if big else 0.6)
			var key := "girl" if who == "girl" or (not big and P.randf() < 0.5) else "boy"
			person(L, key + ("Sit" if sit else "Stand"), g, gh(g.x, g.y), _ry + a + PI, false, People.TODDLER if not big else (People.KID if sit else People.KID_PLAY), "", size)
			continue
		var man := who in ["father", "grandpa"]
		var group := People.MOTHER if who == "mother" else (People.FATHER if who == "father" else People.ELDER)
		if who != "mother" and not seats.is_empty():
			var s: Array = seats.pop_back()
			person(L, "manSit" if man else "womanSit", s[0], s[1], s[2], false, group)
			continue
		var q: Vector2 = spot.call(0.75)
		if q.x > 1e8: continue
		_busy.append(Vector3(q.x, q.y, 0.7))
		var g := _loc(q)
		var stand := who == "mother" and P.randf() < 0.55
		var yaw := _ry + (atan2(play.x - q.x, play.y - q.y) if play.x < 1e8 else P.randf() * TAU)
		if not stand: L["wall"].add(g.x, gh(g.x, g.y) - 0.01, g.y, yaw, 1.7, 0.04, Color(str(["a8503c", "c4a868", "4f7f8a", "7a5a7a"][P.randi() % 4])), 0, 0, 1.15)      # برش
		person(L, "manSit" if man else ("womanStand" if stand else "womanSit"), g, gh(g.x, g.y) + (0.0 if stand else 0.03), yaw, false, group)
	if col_on and gx < 1e8 and not _yard_doors.is_empty():
		var free: Array[Vector2] = []
		for t in 6:
			var q: Vector2 = spot.call(0.55)
			if q.x < 1e8: free.append(_loc(q))
		if free.size() > 1: Walkers.add_yard(j, Vector2(_px, _pz), _yard_doors, free)

## حوش ما ليهو أوض في البيانات: ما بنخترع بيت، بنخت حياة بس — أزيار جنب الباب، وغنم مقيّلة وحوض
func _lived_in(L: Dictionary, hw: float, hd: float, gx: float, col_on: bool) -> void:
	var side := 2.6 if gx < 0.0 else -2.6      # أقل من 2.4 بيركب في فسحة الباب وما بيتخت
	if R.randf() < 0.55 and _free(gx + side, hd - 0.75, 0.6):
		var zp := _w(gx + side, hd - 0.75)
		L["zir"].add(zp.x, gh(zp.x, zp.y), zp.y, _ry + PI)
		_busy.append(Vector3(gx + side, hd - 0.75, 0.7))
		if col_on: Collision.add_circle(zp.x, zp.y, 0.45)
	if R.randf() > 0.6: return
	var cx := rr(-hw + 3.5, hw - 3.5)
	var cz := rr(-hd + 3.5, hd * 0.3)
	if _free(cx, cz, 1.0):
		var tp := _w(cx, cz)
		L["trough"].add(tp.x, gh(tp.x, tp.y), tp.y, _ry + rr(0, 3), 0.7)
		_busy.append(Vector3(cx, cz, 0.9))
		if col_on: Collision.add_circle(tp.x, tp.y, 0.7)
	for i in 2 + R.randi() % 4:
		var an := R.randf() * TAU
		var gxl := cx + cos(an) * rr(1.5, 3.2)
		var gz := cz + sin(an) * rr(1.5, 3.2)
		if not _free(gxl, gz, 0.5) or absf(gxl) > hw - 0.7 or absf(gz) > hd - 0.7: continue
		_busy.append(Vector3(gxl, gz, 0.5))
		var g := _w(gxl, gz)
		L["yardGoat"].add(g.x, gh(g.x, g.y) - (0.3 if R.randf() < 0.75 else 0.0), g.y, R.randf() * TAU, rr(0.8, 1.05), -1.0, Color(str(["f2ece0", "8a6a4a", "4a3c34", "c8b090"][R.randi() % 4])))

func _tree(L: Dictionary, p: Vector2, zone: int, col_on: bool) -> void:
	var r := R.randf()
	var key := "neem"
	var s := rr(0.8, 1.25)
	if zone == 2:
		key = "neem" if r < 0.4 else ("heglig" if r < 0.7 else "acaciaA")
		if key != "neem": s = rr(0.7, 1.0)
		else: s *= 0.85
	elif r > 0.985: key = "deleib"; s = rr(0.88, 1.12)
	elif r > 0.965: key = "doumA"; s = rr(0.7, 0.9)
	elif r > 0.90: key = "heglig"; s = rr(0.75, 1.0)
	elif r > 0.52: key = "mango"; s = rr(0.8, 1.3)
	L[key].add(p.x, gh(p.x, p.y) - 0.1, p.y, R.randf() * TAU, s, s * rr(0.92, 1.08), Color.WHITE * rr(0.9, 1.06))
	if col_on: Collision.add_circle(p.x, p.y, 0.45)

# ------------------------------------------------------------------ أعمدة الكهربا
## عمود كل 45 م على الشوارع الكبيرة جوه المدينة (من غير أسلاك: السلك الرفيع بيرجف في الشاشة الصغيرة)
func _poles(k: Vector2i, L: Dictionary, col_on: bool) -> void:
	for run: Array in W.road_runs.get(k, []):
		var road: Dictionary = W.roads[run[0]]
		if road["kind"] != "arterial" and road["kind"] != "connector": continue
		var pts: PackedVector2Array = road["dense"]
		var cum: PackedFloat32Array = road["cum"]
		for i in range(maxi(int(run[1]), 1), int(run[2]) + 1):
			if floorf(cum[i] / 45.0) == floorf(cum[i - 1] / 45.0): continue
			var t := (pts[i] - pts[i - 1]).normalized()
			var p := pts[i] + Vector2(-t.y, t.x) * (float(road["hw"]) + 1.7)
			if not W.in_town(p.x, p.y, 0.0) or _street_edge(p) < 1.3 or W.plot_at(p.x, p.y).z < 0.4: continue
			var clear := true
			for f: Dictionary in W.facilities: if WorldData.rect_sd(p.x, p.y, f) < 1.0: clear = false
			for f: Dictionary in W.sports_fields: if WorldData.rect_sd(p.x, p.y, f) < 1.0: clear = false
			if not clear: continue
			L["pole"].add(p.x, gh(p.x, p.y) - 0.1, p.y, atan2(t.x, t.y))
			var ps := LifeClock.h01(roundi(p.x), roundi(p.y))
			if ps < 0.4: lamp(p.x - t.y * -0.5, gh(p.x, p.y) + 5.2, p.y - t.x * 0.5, atan2(t.x, t.y), NightLights.POLE, ps / 0.4)
			if col_on: Collision.add_circle(p.x, p.y, 0.16)

# ------------------------------------------------------------------ السوق
## صف دكاكين (30 م × sx) وفوقه سقف زنك ومظلة زنك
func _shop_row(L: Dictionary, x: float, z: float, ry: float, sx: float, col_on: bool) -> void:
	var y := gh(x, z) - 0.1
	L["shops"].add(x, y, z, ry, sx, 1, Color.WHITE, 0, 0, 1)
	var c := cos(ry)
	var s := sin(ry)
	sheet(L["zinc"], x - s * 0.2, y + 3.42, z - c * 0.2, ry, -0.05, 30.5 * sx, 5.2, zinc_col())
	var n := maxi(1, roundi(3.0 * sx))
	for i in n:                                          # المظلة قطع بألوان مختلفة
		var u := 30.4 * sx * ((i + 0.5) / n - 0.5)
		var off := 3.95
		sheet(L["zinc"], x + c * u + s * off, y + 2.88, z - s * u + c * off, ry, 0.12, 30.4 * sx / n - 0.05, 3.0, zinc_col(0.4, 0.25))
	for i in 6:
		var u := (-12.5 + i * 5.0) * sx
		var dc := Color(str(Props.SHOP_DOORS[i])) * rr(0.9, 1.08)
		var ls := LifeClock.h01(roundi(x + c * u), roundi(z - s * u))
		if ls < 0.25: lamp(x + c * u + s * 2.6, y + 2.45, z - s * u + c * 2.6, ry, NightLights.STALL, ls / 0.25)
		var door := Vector2(x + c * u + s * 2.53, z - s * u + c * 2.53)
		shop_front(L, door, ry, y, sx, 1.0, dc, Color(str(Props.SHOP_FRONTS[i])))
		if col_on: Walkers.add_shop(door, ry, 1.45, 0.12, true)
		if ls > 0.4 and ls < 0.72:                         # البايع جنب الباب
			var keep := P.state
			var tp := Vector2(x + c * (u + 1.62 * minf(sx, 1.0)) + s * 3.3, z - s * (u + 1.62 * minf(sx, 1.0)) + c * 3.3)
			person(L, "manStand" if ls < 0.62 else "manSit", tp, y + 0.22, ry, false, People.TRADER)
			P.state = keep
	if col_on: 
		Collision.add_box(x, z, 15.0 * sx, 2.6, ry, 3.4)
		Collision.add_roof(x + s * 3.95, z + c * 3.95, 15.2 * sx, 1.5, ry, 2.6, 3.0)

## محل كامل على فتحتو (HallShops.face): الباب، والبضاعة، والوش البارز. sx = مقاس العرض، sz = العمق
static func shop_front(L: Dictionary, door: Vector2, a: float, y: float, sx: float, tall: float, col: Color, front: Color, kind := -1, sz := 1.0) -> void:
	if kind < 0: kind = int(LifeClock.h01(roundi(door.x * 3.0), roundi(door.y * 3.0) + 5) * 4.99)
	col = col.lerp(Color("8a8a84"), 0.25)
	L["soukDoor"].add(door.x, y, door.y, a, sx, tall, col, 0, 0, 1)
	L["souk%d" % kind].add(door.x, y, door.y, a, sx, tall, col, 0, 0, sz)
	shop_face(L, door, a, y, sx, tall, front)

## البارز بس (القريب): كتفين وعتبة ودرجة، ويافطة مدهونة فوق أغلب المحلات
static func shop_face(L: Dictionary, door: Vector2, a: float, y: float, sx: float, tall: float, front: Color) -> void:
	L["shopFace"].add(door.x, y, door.y, a, sx, tall, front.lerp(Color("b4a684"), 0.35) * 1.04, 0, 0, 1)
	var v := LifeClock.h01(roundi(door.x * 5.0), roundi(door.y * 5.0))
	if v > 0.72: return
	var sign_col := Color(SIGNS[int(v / 0.72 * SIGNS.size()) % SIGNS.size()])
	L["trim"].add(door.x, y + 2.43 * tall, door.y, a, 2.9 * sx, 0.3, sign_col * 0.6, 0, 0, 0.1)
	L["trim"].add(door.x, y + 2.46 * tall, door.y, a, 2.78 * sx, 0.24, sign_col, 0, 0, 0.14)

## خشب المظلة تحت الزنك: 3 عوارض مع الميلة، ولوح على الطرف. at = نص المظلة، ys = ارتفاع سطحها، struts: سنادات للحيطة
static func awning_wood(L: Dictionary, at: Vector2, ys: float, a: float, tilt: float, w: float, len: float, struts := false) -> void:
	var out := Vector2(sin(a), cos(a))
	var along := Vector2(out.y, -out.x)
	var wood := Color("5f4a36")
	for u: float in [-0.46, 0.0, 0.46]:
		var p := at + along * u * w
		sheet(L["trim"], p.x, ys - 0.19, p.y, a, tilt, 0.07, len - 0.1, wood)
	var e := at + out * cos(tilt) * (len * 0.5 - 0.04)
	L["trim"].add(e.x, ys - sin(tilt) * len * 0.5 - 0.2, e.y, a, w - 0.05, 0.14, wood, 0, 0, 0.05)
	if struts:
		for u: float in [-0.46, 0.46]:
			var p := at + along * u * w - out * 0.13
			sheet(L["trim"], p.x, ys - 0.45, p.y, a, -0.32, 0.06, 1.25, wood)

func _market(L: Dictionary, col_on: bool) -> void:
	var m: Dictionary = W.market
	var mw: float = m["w"]
	var md: float = m["d"]
	var mry: float = m["ry"]
	R.seed = 777
	_frame(float(m["x"]), float(m["z"]), mry)
	var hw := mw * 0.5
	var hd := md * 0.5
	# صفوف الدكاكين على الجهتين الطوال، وشّها لجوه
	var n := int((mw - 24.0) / 31.0)
	for side: float in [-1.0, 1.0]:
		for i in n:
			var lx := (i - (n - 1) * 0.5) * 33.0
			var sp := _w(lx, side * (hd - 3.2))
			_shop_row(L, sp.x, sp.y, mry if side < 0 else mry + PI, 1.0, col_on)
	# صف في الجهة الغربية القصيرة
	var wp := _w(-(hw - 3.2), 0)
	_shop_row(L, wp.x, wp.y, mry + PI * 0.5, 1.0, col_on)
	# الجامع في الجهة التانية، وشّه للسوق
	var mp := _w(hw - 12.0, 0)
	var mo_ry := mry - PI * 0.5
	L["mosque"].add(mp.x, gh(mp.x, mp.y) - 0.1, mp.y, mo_ry)
	for u: float in [-4.2, 0.0, 4.2]:
		var q := mp + Vector2(sin(mo_ry), cos(mo_ry)) * 7.6 + Vector2(cos(mo_ry), -sin(mo_ry)) * u
		lamp(q.x, gh(mp.x, mp.y) + 3.7, q.y, mo_ry, NightLights.MOSQUE, 0.5)
	var mt := mp + Vector2(6.3 * cos(mo_ry) + 6.3 * sin(mo_ry), -6.3 * sin(mo_ry) + 6.3 * cos(mo_ry))
	lamp(mt.x, gh(mp.x, mp.y) + 15.6, mt.y, mo_ry, NightLights.MINARET, 0.5)
	if col_on:
		Collision.add_box(mp.x, mp.y, 7.6, 7.6, mo_ry, 5.6)
		var mn := mp + Vector2(6.3 * cos(mo_ry) + 6.3 * sin(mo_ry), -6.3 * sin(mo_ry) + 6.3 * cos(mo_ry))
		Collision.add_box(mn.x, mn.y, 1.35, 1.35, mo_ry, 12.0)
	# الفرشات (رواكيب صغيرة) في النص — مكانها ثابت (tools/check_market.js)
	R.seed = 777
	P.seed = 778
	var lx := -hw + 26.0
	while lx < hw - 26.0:
		for row: float in [-9.0, -3.0, 3.0, 9.0]:
			if R.randf() < 0.15: continue
			var sp := _w(lx, row)
			var sry := mry if row > 0 else mry + PI
			L["stallPosts"].add(sp.x, gh(sp.x, sp.y), sp.y, sry)
			L["stallRoof"].add(sp.x, gh(sp.x, sp.y), sp.y, sry, 1, 1, Color(str(STALL_COLS[R.randi() % STALL_COLS.size()])))
			var ls := LifeClock.h01(roundi(lx * 10.0), int(row))
			if ls < 0.42: lamp(sp.x, gh(sp.x, sp.y) + 1.6, sp.y, sry, NightLights.STALL, ls / 0.42)
			if P.randf() < 0.6:
				var f := Vector2(sin(sry), cos(sry))
				var who := sp - f * 0.15 + Vector2(f.y, -f.x) * P.randf_range(-0.8, 0.8)
				person(L, "manStand" if P.randf() < 0.55 else "womanStand", who, gh(who.x, who.y), sry, col_on, People.TRADER)
				if col_on: Walkers.add_shop(sp, sry, 1.75)
				if P.randf() < 0.3:
					var buy := sp + f * 1.65 + Vector2(f.y, -f.x) * P.randf_range(-0.6, 0.6)
					person(L, "manStand" if P.randf() < 0.6 else "womanStand", buy, gh(buy.x, buy.y), sry + PI, col_on, People.BUYER)
		lx += 5.6
	_market_block(L, hw, col_on)
	# صهريج الموية وبير ونيم في الساحة الغربية
	var tp := _w(-hw + 15.0, -7.0)
	L["tank"].add(tp.x, gh(tp.x, tp.y), tp.y, mry)
	if col_on:
		for q: Vector2 in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(-1.6, 1.6), Vector2(1.6, 1.6)]:
			var cp := tp + Vector2(q.x * cos(mry) + q.y * sin(mry), -q.x * sin(mry) + q.y * cos(mry))
			Collision.add_circle(cp.x, cp.y, 0.3)
	var bw := _w(-hw + 15.0, 9.0)
	L["well"].add(bw.x, gh(bw.x, bw.y), bw.y, mry + 0.4)
	if col_on: Collision.add_circle(bw.x, bw.y, 1.4)
	for i in 8:
		var a := i / 8.0 * TAU + 0.3
		var np := _w(-hw + 15.0 + cos(a) * 12.0, sin(a) * 15.0)
		L["neem"].add(np.x, gh(np.x, np.y) - 0.1, np.y, R.randf() * TAU, rr(0.95, 1.2))
		if col_on: Collision.add_circle(np.x, np.y, 0.5)

## الكتلة المسقوفة بالزنك بين الفرشات والدكاكين (في الجهتين):
##   |z| 21.7–27.3 دكاكين ضهر لضهر، |z| 14.4–16.8 أكشاك وحبال هدوم. الممرات بينها 4 م وأكتر، ومعابر عند x = ±16.5 قصاد فتحات الصفوف البرّه
func _market_block(L: Dictionary, hw: float, col_on: bool) -> void:
	var y := gh(_px, _pz)
	for side: float in [-1.0, 1.0]:
		var flip := _ry if side > 0.0 else _ry + PI
		for seg: Vector2 in [Vector2(-41.0, -18.6), Vector2(-14.4, 14.4), Vector2(18.6, 43.0)]:
			var n := int((seg.y - seg.x) / 4.8)
			var step := (seg.y - seg.x) / n
			for i in n:
				var x := seg.x + (i + 0.5) * step
				var p := _w(x, side * 24.5)
				var sx := step / 5.0
				var tall := rr(0.95, 1.06)
				var fc := Color(str(Props.SHOP_FRONTS[R.randi() % 6])) * rr(0.95, 1.08)
				L["shopPair"].add(p.x, y - 0.08, p.y, flip, sx, tall, fc, 0, 0, 1.0)
				for s: float in [0.0, PI]:
					var ry := flip + s
					var dc := Color(str(Props.SHOP_DOORS[R.randi() % 6])) * rr(0.9, 1.08)
					var h := rr(0.0, 0.12)
					sheet(L["zinc"], p.x + sin(ry) * 1.95, y + 3.0 + h, p.y + cos(ry) * 1.95, ry, 0.235, step + 0.1, 4.05, zinc_col(0.4, 0.2))
					awning_wood(L, Vector2(p.x + sin(ry) * 3.35, p.y + cos(ry) * 3.35), y + 3.0 + h - tan(0.235) * 1.4, ry, 0.235, step, 1.15)
					var door := Vector2(p.x + sin(ry) * 2.81, p.y + cos(ry) * 2.81)
					shop_front(L, door, ry, y - 0.08, sx, tall, dc, fc)
					if col_on: Walkers.add_shop(door, ry, 1.0, 0.0, true)
					if LifeClock.h01(roundi(door.x), roundi(door.y)) < 0.24:
						var keep := P.state
						person(L, "manStand", door + Vector2(cos(ry), -sin(ry)) * -1.5 + Vector2(sin(ry), cos(ry)) * 0.45, y, ry, false, People.TRADER)
						P.state = keep
			var c := _w((seg.x + seg.y) * 0.5, side * 24.5)
			if col_on:
				Collision.add_box(c.x, c.y, (seg.y - seg.x) * 0.5, 2.85, _ry, 3.4)
				Collision.add_roof(c.x, c.y, (seg.y - seg.x) * 0.5, 3.9, _ry, 2.5, 3.4)
			# عيدان المظلات على طرف الممر
			for i in n + 1:
				for z: float in [20.8, 28.2]:
					var pp := _w(lerpf(seg.x + 0.1, seg.y - 0.1, float(i) / n), side * z)
					L["post"].add(pp.x, y, pp.y, _ry, 1, 2.52, Color("6b5540"), 0, 0, 1.0)
			# الأكشاك: وشّها للفرشات أو للممر
			var kx := seg.x + 1.4
			while kx < seg.y - 1.2:
				var r := R.randf()
				var ry := _ry + (PI if (R.randf() < 0.5) == (side > 0.0) else 0.0)
				var kp := _w(kx, side * 15.6)
				if r < 0.68:
					L["kiosk"].add(kp.x, y - 0.05, kp.y, ry, 1, rr(0.95, 1.08), Color(str(["8fb2c4", "d8d4c8", "a8604a", "a8a08c", "7fa3b8", "8a9a80"][R.randi() % 6])))
					sheet(L["zinc"], kp.x + sin(ry) * 0.35, y + 2.36, kp.y + cos(ry) * 0.35, ry, 0.1, 2.75, 3.1, zinc_col(0.5, 0.2))
					if col_on: Collision.add_box(kp.x, kp.y, 1.1, 1.0, ry, 2.5)
					kx += 3.0
				elif r < 0.86:
					L["clothes"].add(kp.x, y, kp.y, _ry)
					if col_on: Collision.add_box(kp.x, kp.y, 1.7, 0.15, _ry)
					kx += 4.4
				else:
					L["sacks"].add(kp.x, y, kp.y, _ry + rr(-0.2, 0.2))
					if col_on: Collision.add_box(kp.x, kp.y, 1.1, 0.6, _ry)
					kx += 3.2
			# الفرش على الأرض في حافة الممر (ما بتقفل المشي)
			var gx := seg.x + 2.0
			while gx < seg.y - 1.0:
				var gz := 19.9 if R.randf() < 0.6 else 29.2
				var gp := _w(gx, side * gz)
				L["goodsA" if R.randf() < 0.5 else "goodsB"].add(gp.x, y, gp.y, _ry + (PI if R.randf() < 0.5 else 0.0) + rr(-0.08, 0.08), rr(0.85, 1.05))
				if P.randf() < 0.65:            # البايع قاعد ورا الفرش، ضهرو للدكان
					var hp := _w(gx + P.randf_range(-0.3, 0.3), side * (gz + (1.15 if gz < 24.0 else -1.15)))
					person(L, "womanSit" if P.randf() < 0.6 else "manSit", hp, y, _ry + (PI if (side > 0.0) == (gz < 24.0) else 0.0), false, People.TRADER)
				gx += rr(2.6, 5.0)
	# ساحة المحاصيل: رصّات شوالات عند طرف الساحة الغربية
	for q: Vector2 in [Vector2(-hw + 21.0, -21.5), Vector2(-hw + 17.5, -23.0), Vector2(-hw + 20.0, -25.5), Vector2(-hw + 21.0, 22.0), Vector2(-hw + 17.0, 24.0)]:
		var sp := _w(q.x, q.y)
		L["sacks"].add(sp.x, y, sp.y, _ry + rr(-0.6, 0.6), rr(1.0, 1.25))
		if col_on: Collision.add_circle(sp.x, sp.y, 0.95)
