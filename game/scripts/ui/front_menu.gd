class_name FrontMenu
extends Control
## شاشات البداية: تحميل ← القائمة ← الشخصية ← مكان البداية ← اللعب. ومن القائمة: رحلاتي، وكيف تلعب، وحول اللعبة.
## الشكل من الرسمات المعتمدة (art/ui/design: load_*, menu, journeys, char, place, about, confirm).
## الخانة (SaveGame.slot) بتتحدد هنا: «مواصلة الرحلة» = خانة آخر رحلة، و«رحلة جديدة» = أول خانة فاضية. ما بنكتب فوق رحلة أبداً.
## الخلفية صورة من اللعبة نفسها (title_art.jpg)، والعالم ما بيترسم وراها (covers ← main.gd) عشان التلفون يرتاح.
## صفحة الشخصية بس فيها شباك على الدنيا الحقيقية. الأماكن من WorldData.start_places().

signal begin(place: Dictionary)
signal resume                       # «مواصلة الرحلة» من آخر حفظ (SaveGame)

## الشخصيات. لما نعمل شخصية جديدة: ضيف سطر هنا (وموديلها في Player.set_hero). locked = لسه ما اتعملت.
const CHARACTERS := [
	{"id": "shepherd", "name": "الراعي", "desc": "راعي إبل من كردفان. جلابية وصديري وعِمّة،\nوقطيع إبل بشارية مستنيهو في الفريق", "pic": "res://assets/ui/portrait_shepherd.png"},
	{"id": "young_man", "name": "الشاب", "desc": "شاب سوداني من أبو جبيهة. تيشيرت وجينز،\nوإبل أهلو مستنياهو في الفريق", "pic": "res://assets/ui/portrait_young_man.png"},
	{"id": "", "name": "قريباً", "locked": true},
]
const GROUPS := [["camp", "الفرقان"], ["town", "المدينة"], ["facility", "المرافق"], ["village", "القرى"]]
## أيقونة المكان من أول كلمة في سطرو التاني (WorldData.start_places ← sub)
const PLACE_ICONS := {"السوق الكبير": "shop", "سوق": "shop", "سوق مواشي": "camel", "موقف": "bus", "ملعب": "flag", "مسجد": "moon", "مدرسة": "book", "مستشفى": "plus", "مؤسسة": "flag"}
const TIPS := ["المس الخريطة الصغيرة عشان تفتح الخريطة الكبيرة", "لو عطشت، اشرب من الزير في بيت أهلك بلاش", "اضغط على وشك تشوف الأكل والموية والراحة كم"]
const SLOGAN := "أرضنا .. قصتنا .. لعبتنا"
## الحقوق: لازم تفضل ظاهرة (docs/CREDITS.md)
const CREDITS := [["map", "الخريطة", "© OpenStreetMap contributors (ODbL)"], ["home", "مباني المدينة", "Microsoft (ODbL)"], ["camel", "مجسم الجمل القديم", "Poly by Google (CC BY 3.0)"], ["robe", "أجسام الناس", "MakeHuman / MPFB (CC0)"], ["horn", "أصوات السوق", "Freesound (CC0)"]]
## صور كروت الرحلات (place_cards.jpg، 2×3): نوع المكان ← رقم الصورة
const CARD_PICS := {"home": 0, "market": 1, "village": 2, "orchard": 3, "town": 4, "land": 5}
const ART_PIC := "res://assets/ui/title_art.jpg"
const ART := Vector2(1600, 720)        # صورة القائمة بمقاس الرسمة، والراعي واقف عند HERO_X
const HERO_X := 555.0

enum {LOADING, TITLE, CHARACTER, PLACE, JOURNEYS, ABOUT}

var hud
var step := LOADING
var place := {}
var group := "camp"
var character := 0
var _pages := {}                      # كل صفحة بتتبني أول ما تتفتح
var _bar := 0.0
var _doing := "بنجهّز في كردفان..."
var _bar_lbl: Label
var _pct: Label
var _tip := randi() % 3
var _t := 0.0
var _spin := 0.0
var _art: TextureRect
var _map: Control
var _ring: Control
var _cards := {}
var _go: Button
var _place_info: Label
var _tabs := {}
var _chars: Array[Button] = []       # كروت الشخصيات
var _dels: Array[Button] = []        # زراير المسح في رحلاتي
var _vs := Vector2.ZERO
var _help: Control                   # صفحة كاملة فوق القائمة
var _upd_url := ""
var _upd_tag := ""
var _upd: Button
var _busy: Control
var _confirm: Ask                     # «تمسح الرحلة دي؟»
var _erase_n := 0
var _full := false                    # جا من «رحلة جديدة» والخانات مليانة
var _saves: Array[Dictionary] = []    # SaveGame.journeys()، بتتقري مرة لما الشاشة تجهز وبعد المسح
var _fov := 0.0                       # زاوية كاميرا اللعب، بنرجّعها بعد صفحة الشخصية

func _init(h) -> void:
	hud = h
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_art = TextureRect.new()
	_art.texture = _tex(ART_PIC)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	gui_input.connect(func(e: InputEvent) -> void:                       # سحب = لف الشخصية
		if step == CHARACTER and e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: _spin += e.relative.x * 0.01)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree() and visible: _rebuild()

func _rebuild() -> void:
	_vs = size
	for k: int in _pages.keys(): _drop(k)
	_cards.clear(); _tabs.clear(); _chars.clear(); _dels.clear()
	_art_place()
	show_step(step)

func _drop(k: int) -> void:
	if not _pages.has(k): return
	_pages[k].visible = false; _pages[k].queue_free()                    # مخفية: القديمة ما ترسم على خريطة الجديدة
	_pages.erase(k)

func _page() -> Control:
	var p := Control.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = _vs
	add_child(p)
	return p

func _sheet(text: String, ic: String, mid := false) -> Sheet:
	var s := Sheet.new(_vs, Vector2(hud.SAFE_X, hud.SAFE_Y), text, ic, mid)
	s.closed.connect(func() -> void: show_step(TITLE))
	add_child(s)
	return s

func _build(s: int) -> Control:
	match s:
		LOADING: return _loading_page()
		TITLE: return _title_page()
		CHARACTER: return _char_page()
		JOURNEYS: return _journeys_page()
		ABOUT: return _about_page()
	return _place_page() if WorldData.built else _page()

func show_step(s: int) -> void:
	step = s
	if not _pages.has(s): _pages[s] = _build(s)
	for k: int in _pages: _pages[k].visible = k == s
	_art.visible = s == LOADING or s == TITLE
	if hud.player:
		for g in hud.player.herd.goats:    # الغنم ما يقيف قدام الكاميرا وإنت بتختار
			g["node"].visible = s != CHARACTER or g["node"].position.distance_to(hud.player.pos) > 13.0
		_lens(s == CHARACTER)

## الصفحة مغطية الدنيا كلها: main.gd ما بيرسم العالم وراها. صفحة الشخصية فيها شباك عليهو
func covers() -> bool: return visible and step != CHARACTER

func back() -> bool:
	if _help and is_instance_valid(_help) and _help.visible: _help.visible = false; return true
	if _confirm and is_instance_valid(_confirm) and _confirm.visible: _confirm.visible = false; return true
	if step in [CHARACTER, JOURNEYS, ABOUT]: show_step(TITLE); return true
	if step == PLACE: show_step(CHARACTER); return true
	return false

## اللعب بدا: الصفحات وصورها بتتشال من الذاكرة (القائمة ما بترجع إلا بمشهد جديد)
func leave() -> void:
	_lens(false)
	visible = false; set_process(false)
	for k: int in _pages.keys(): _drop(k)
	_art.texture = null

## الصورة بتغطي الشاشة، والراعي بيقع في نص الجزء الفاضي شمال الزراير بأي مقاس
func _art_place() -> void:
	var k := maxf(_vs.x / ART.x, _vs.y / ART.y)
	_art.size = ART * k
	_art.pivot_offset = Vector2(HERO_X, 420.0) * k
	_art.position = Vector2(clampf((_vs.x - 490.0) * 0.5 - HERO_X * k, _vs.x - ART.x * k, 0.0), (_vs.y - ART.y * k) * 0.5)
	_art.scale = Vector2.ONE

## الشعار (logo.png: 1060×412، ومربع الرسمة بيبدا من (18,19) بمقاس النص)
static func logo(p: Control, at: Vector2, k: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/logo.png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return UiKit.put(p, t, Rect2(at - Vector2(18, 19) * k, Vector2(530, 206) * k))

func _logo_at() -> Vector2: return Vector2(minf(_vs.x - 520.0, _vs.x - hud.SAFE_X - 476.0), 34.0)

# ------------------------------------------------------------------ التحميل
func progress(k: float, text: String) -> void:
	_bar = k
	if text != "" and _doing != text: _doing = text; _tip += 1
	if _bar_lbl: _bar_lbl.text = _doing
	if _pct: _pct.text = "%d%%" % roundi(k * 100.0)
	if _pages.has(LOADING): _pages[LOADING].queue_redraw()

func ready_to_play() -> void:
	place = WorldData.start_places()[0]
	if _art.texture == null: _art.texture = _tex(ART_PIC)
	step = TITLE
	_saves = SaveGame.journeys()
	_bar_lbl = null; _pct = null
	_rebuild()

func _loading_page() -> Control:
	var p := _page()
	logo(p, _logo_at(), 0.98)
	var x: float = hud.SAFE_X + 40.0
	_pct = UiKit.bold(UiKit.label("%d%%" % roundi(_bar * 100.0), 34, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT), 900)
	UiKit.seat(p, _pct, Rect2(x, _vs.y - 186.0, 300, 48))
	_bar_lbl = UiKit.bold(UiKit.label(_doing, 25))
	UiKit.seat(p, _bar_lbl, Rect2(_vs.x - x - 620.0, _vs.y - 186.0, 620, 44))
	p.draw.connect(_draw_loading.bind(p))
	return p

## الخط بيتملي من اليمين زي الكتابة، والجمل واقف على طرفو
func _draw_loading(p: Control) -> void:
	var y := _vs.y - 212.0
	p.draw_rect(Rect2(0, y, _vs.x, 212), UiKit.DARK)
	p.draw_rect(Rect2(0, y, _vs.x, 3), UiKit.FILL)
	UiKit.pattern(p, Vector2(0, y + 3.0), _vs.x)
	var b := Rect2(hud.SAFE_X + 40.0, _vs.y - 116.0, _vs.x - (hud.SAFE_X + 40.0) * 2.0, 30)
	RoundBtn.pill(p, b.grow(3.0), UiKit.DEEP); RoundBtn.pill(p, b, UiKit.FILL); RoundBtn.pill(p, b.grow(-3.0), Color("22324e"))
	var f := maxf(18.0, (b.size.x - 12.0) * clampf(_bar, 0.0, 1.0))
	RoundBtn.pill(p, Rect2(b.end.x - 6.0 - f, b.position.y + 6.0, f, 18), UiKit.FILL)
	var at := Vector2(clampf(b.end.x - 6.0 - f, b.position.x + 28.0, b.end.x - 28.0), b.get_center().y)
	RoundBtn.disc(p, at, 34, UiKit.CARD, UiKit.GOLD)
	p.draw_set_transform(at, 0.0, Vector2(-1, 1))                          # وشو شمال، ناحية ما الخط ماشي
	RoundBtn.icon(p, "camel", Vector2.ZERO, 46, UiKit.SAND)
	p.draw_set_transform(Vector2.ZERO)
	var t: String = TIPS[_tip % TIPS.size()]
	var w := UiKit.font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	p.draw_string(UiKit.font(), Vector2(_vs.x * 0.5 - w * 0.5 - 16.0, _vs.y - 34.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiKit.DUST)
	RoundBtn.icon(p, "info", Vector2(_vs.x * 0.5 + w * 0.5 + 6.0, _vs.y - 41.0), 22, UiKit.GOLD)

# ------------------------------------------------------------------ القائمة
func _title_page() -> Control:
	var p := _page()
	logo(p, _logo_at(), 0.98)
	var w := 390.0
	var x: float = minf(_vs.x - 480.0, _vs.x - hud.SAFE_X - w - 6.0)
	var sv := _latest()
	var y := 240.0
	# الزرار الدهبي: في رحلة محفوظة بيكمّلها، وغير كده بيبدا الأولى
	var c := UiKit.lean(UiKit.button("", true, 30))
	if sv.is_empty():
		UiKit.lines(c, "ابدأ الرحلة", "", "play", 34)
		c.pressed.connect(_new_journey)
	else:
		UiKit.lines(c, "مواصلة الرحلة", _line(sv), "play")
		c.pressed.connect(func() -> void: _resume_slot(sv["slot"]))
	UiKit.put(p, c, Rect2(x, y, w, 80))
	y += 100.0
	if not sv.is_empty():
		_row(p, Rect2(x, y, w, 52), "رحلاتي", "pin", 25, func() -> void: _open_journeys(false))
		_row(p, Rect2(x, y + 66.0, w, 52), "رحلة جديدة", "plus", 25, _new_journey)
		y += 132.0
	_row(p, Rect2(x, y, w, 52), "الإعدادات", "gear", 25, func() -> void: hud.open_settings())
	y += 66.0
	_row(p, Rect2(x + 199.0, y, 191, 50), "كيف تلعب؟", "ask", 20, _open_help)
	_row(p, Rect2(x, y, 191, 50), "حول اللعبة", "info", 20, func() -> void: show_step(ABOUT))
	y += 64.0
	if not OS.has_feature("ios") and not OS.has_feature("web"):          # الاتنين ديل ما بيسمحوا للعبة تقفل نفسها
		_row(p, Rect2(x, y, w, 48), "خروج", "power", 23, func() -> void: get_tree().quit())
		y += 62.0
	UiKit.seat(p, UiKit.outline(UiKit.bold(UiKit.label(SLOGAN, 23, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))), Rect2(x, y - 4.0, w, 38))
	_upd = _row(p, Rect2(hud.SAFE_X + 6.0, _vs.y - 108.0, minf(430.0, x - hud.SAFE_X - 30.0), 52), "", "down", 21, func() -> void: OS.shell_open(_upd_url), "go")
	if _upd_url == "": _upd.visible = false
	else: update_found(_upd_url, _upd_tag)
	var cr := UiKit.label("© OpenStreetMap contributors  •  " + UpdateCheck.version_text(), 14, UiKit.SAND, HORIZONTAL_ALIGNMENT_LEFT)
	cr.text_direction = Control.TEXT_DIRECTION_LTR
	UiKit.seat(p, UiKit.outline(cr, 6), Rect2(hud.SAFE_X, _vs.y - 40.0, 420, 26))
	return p

func _row(p: Control, r: Rect2, text: String, ic: String, fs: int, f: Callable, kind := "") -> Button:
	var b := UiKit.lean(UiKit.icon(UiKit.button(text, false, fs, kind), ic, roundi(r.size.y * 0.5)))
	b.pressed.connect(f)
	return UiKit.put(p, b, r)

func _line(sv: Dictionary) -> String: return "%s • %s • لعبت %s" % [_hero(sv)["name"], str(sv["place"]).left(24), sv["play_text"]]

func _hero(sv: Dictionary) -> Dictionary:
	for c: Dictionary in CHARACTERS: if c["id"] != "" and c["id"] == sv["character"]: return c
	return CHARACTERS[0]                   # حفظات زمان ما فيها شخصية: كان في الراعي بس

## آخر رحلة اتلعبت، أو {}
func _latest() -> Dictionary:
	var best := {}
	for sv in _saves: if not sv.is_empty() and (best.is_empty() or sv["unix"] > best["unix"]): best = sv
	return best

## أول خانة فاضية، أو 0
func _free_slot() -> int:
	for i in _saves.size(): if _saves[i].is_empty(): return i + 1
	return 0 if not _saves.is_empty() else 1

func _new_journey() -> void:
	var n := _free_slot()
	if n == 0: _open_journeys(true)
	else: _new_in(n)

func _new_in(n: int) -> void:
	SaveGame.slot = n
	show_step(CHARACTER)

func update_found(url: String, tag: String) -> void:
	_upd_url = url; _upd_tag = tag
	if _upd == null or not is_instance_valid(_upd): return
	UiKit.say(_upd, "في نسخة جديدة %s، نزّلها" % tag.trim_prefix("native-v"))
	_upd.visible = true

## غطا «استنى» فوق أي شاشة: زي شاشة الشعار، وتحتو الكلام
func _wait_cover(t: String) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), UiKit.DARK)
		UiKit.pattern(c, Vector2.ZERO, c.size.x); UiKit.pattern(c, Vector2(0, c.size.y - 14.0), c.size.x))
	UiKit.put(self, c, Rect2(Vector2.ZERO, _vs))
	logo(c, Vector2(_vs.x * 0.5 - 282.0, 190.0), 1.2)
	UiKit.seat(c, UiKit.bold(UiKit.label(t, 32, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)), Rect2(0, 476, _vs.x, 60))
	return c

func _resume_slot(n: int) -> void:
	SaveGame.slot = n
	var c := _wait_cover("بنرجع لرحلتك...")
	await get_tree().process_frame
	await get_tree().process_frame
	resume.emit()
	c.queue_free()

# ------------------------------------------------------------------ كيف تلعب؟
func _open_help() -> void:
	if _help and is_instance_valid(_help): _help.queue_free()
	var s := Sheet.new(_vs, Vector2(hud.SAFE_X, hud.SAFE_Y), "كيف تلعب؟", "ask", true)
	s.mouse_filter = Control.MOUSE_FILTER_STOP                            # القائمة الوراها ما تنضغط
	s.closed.connect(func() -> void: s.visible = false)
	_pages[TITLE].add_child(s)
	_help = s
	var rows := [["run", "المشي", "اسحب إصبعك في النص الشمال"], ["cam", "الكاميرا", "اسحب في النص اليمين"], ["camel", "الركوب", "قرّب من جمل واضغط «اركب الجمل»"], ["map", "الخريطة", "المسها، واختار وجهتك"], ["pin", "الدرب", "اتبع أثر خُف الجمل المنوّر في الأرض"], ["coin", "القروش", "قرّب من دكان أو قرية، واضغط الزرار اليظهر ليك"]] if hud.touch \
		else [["run", "المشي", "WASD أو الأسهم، والجري Shift، والقفز Space"], ["cam", "الكاميرا", "اسحب بالماوس، والعجلة للتقريب"], ["camel", "الركوب", "قرّب من جمل واضغط E"], ["map", "الخريطة", "M، واضغط على وجهتك"], ["pin", "الدرب", "اتبع أثر خُف الجمل المنوّر في الأرض"], ["coin", "القروش", "قرّب من دكان أو قرية، واضغط F"]]
	var two: bool = s.body.size.x > 1000.0
	var w := (s.body.size.x - 20.0) * 0.5 if two else s.body.size.x
	var h := 128.0 if two else 66.0
	for i in rows.size():
		var at := Vector2(s.body.end.x - (w if not two or i % 2 == 0 else w * 2.0 + 20.0), s.body.position.y + (i / 2 * (h + 14.0) if two else i * (h + 7.0)))
		_info_card(s, Rect2(at, Vector2(w, h)), rows[i][0], rows[i][1], rows[i][2], 44 if two else 34, 25 if two else 20, 20 if two else 17)
	var ok := UiKit.button("تمام", true, 28)
	ok.pressed.connect(func() -> void: s.visible = false)
	UiKit.put(s, ok, Rect2(_vs.x * 0.5 - 170.0, s.body.end.y - 74.0, 340, 74))

## كرت بأيقونة وسطرين: عنوان وكلام
func _info_card(p: Control, r: Rect2, ic: String, a: String, b: String, d: int, fs: int, sfs: int, ltr := false) -> Panel:
	var c := Panel.new()
	c.add_theme_stylebox_override("panel", UiKit.card())
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(p, c, r)
	var x := d + 32.0
	c.draw.connect(func() -> void: RoundBtn.icon(c, ic, Vector2(r.size.x - 16.0 - d * 0.5, r.size.y * 0.5), d, UiKit.GOLD))
	UiKit.seat(c, UiKit.bold(UiKit.label(a, fs)), Rect2(14, r.size.y * 0.5 - fs * 1.45, r.size.x - 14.0 - x, fs * 1.5))
	var l := UiKit.label(b, sfs, UiKit.DUST)
	l.text_direction = Control.TEXT_DIRECTION_LTR if ltr else Control.TEXT_DIRECTION_RTL        # «WASD أو الأسهم»: أول حرف لاتيني كان بيقلب الجملة
	UiKit.seat(c, l, Rect2(14, r.size.y * 0.5 + 1.0, r.size.x - 14.0 - x, sfs * 1.6))
	return c

# ------------------------------------------------------------------ حول اللعبة
func _about_page() -> Control:
	var s := about_sheet()
	s.closed.connect(func() -> void: show_step(TITLE))
	add_child(s)
	return s

## نفس الصفحة للإعدادات وسط الرحلة (القائمة ذاتها بتكون اتقفلت)
func about_sheet() -> Sheet:
	var s := Sheet.new(hud.root.get_viewport_rect().size, Vector2(hud.SAFE_X, hud.SAFE_Y), "حول اللعبة", "info", true)
	var b := s.body
	var w := minf(760.0, b.size.x * 0.53)
	for i in CREDITS.size(): _info_card(s, Rect2(b.position.x + 6.0, b.position.y + 2.0 + i * 102.0, w, 88), CREDITS[i][0], CREDITS[i][1], CREDITS[i][2], 38, 22, 18 if w > 460.0 else 16, true)
	var rw := b.size.x - w - 36.0
	var k := minf(0.98, rw / 500.0)
	logo(s, Vector2(b.end.x - 470.0 * k - 16.0, b.position.y + 26.0), k)
	var at := func(l: Label, y: float, h: float) -> void: UiKit.seat(s, l, Rect2(b.end.x - rw, b.position.y + y, rw, h))
	at.call(UiKit.bold(UiKit.label("لعبة عالم مفتوح من أبو جبيهة", 24, UiKit.GOLD)), 256.0, 38.0)
	at.call(UiKit.label(UpdateCheck.version_text(), 21), 296.0, 34.0)
	var im := UiKit.label("المحلية والشرطة والسجن والقاعدة أماكن من خيال اللعبة", 17, UiKit.DUST)
	im.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; im.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	im.custom_minimum_size.x = rw
	at.call(im, 338.0, 60.0)
	at.call(UiKit.bold(UiKit.label(SLOGAN, 26, UiKit.GOLD)), 466.0, 42.0)
	return s

# ------------------------------------------------------------------ رحلاتي
func _open_journeys(full: bool) -> void:
	_full = full
	_drop(JOURNEYS)
	show_step(JOURNEYS)

func _journeys_page() -> Control:
	var s := _sheet("رحلاتي", "book")
	if _full: s.note("الخانات مليانة، امسح رحلة عشان تبدا جديدة", UiKit.WARN)
	elif _vs.x > 1100.0: s.note("عندك %d خانات، كل واحدة بقصتها وقروشها وإبلها" % _saves.size())
	_dels.clear()
	var b := s.body
	var n := maxi(1, _saves.size())
	var g := 20.0 if b.size.x > 1300.0 else 12.0
	var w := (b.size.x - g * (n - 1)) / n
	var last := _latest()
	for i in _saves.size():                # الأولى على اليمين
		var r := Rect2(b.end.x - (i + 1) * w - i * g, b.position.y + 2.0, w, 520)
		if _saves[i].is_empty(): _empty_card(s, r, i + 1)
		else: _journey_card(s, r, _saves[i], _saves[i]["slot"] == last["slot"])
	_confirm = Ask.new(_vs, "trash", "تمسح الرحلة دي؟", "ما بترجع تاني", "لا، خليها", "أيوه، امسحها")
	_confirm.yes.connect(_erase)
	s.add_child(_confirm)
	return s

func _empty_card(p: Control, r: Rect2, n: int) -> void:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(p, c, r)
	c.draw.connect(func() -> void:
		c.draw_style_box(UiKit.box(UiKit.DARK, Color.TRANSPARENT, 12), Rect2(Vector2.ZERO, r.size))
		UiKit.dashes(c, Rect2(Vector2.ZERO, r.size).grow(-1.0), 12.0, UiKit.LINE)
		RoundBtn.disc(c, Vector2(r.size.x * 0.5, 190), 59, UiKit.BROWN, UiKit.RIM)
		RoundBtn.icon(c, "plus", Vector2(r.size.x * 0.5, 190), 66, Color.WHITE))
	UiKit.seat(c, UiKit.bold(UiKit.label("خانة فاضية", 25, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)), Rect2(0, 266, r.size.x, 40))
	UiKit.seat(c, UiKit.label("رحلة جديدة من الأول", 18, UiKit.DUST, HORIZONTAL_ALIGNMENT_CENTER), Rect2(0, 304, r.size.x, 30))
	var m := 40.0 if r.size.x > 300.0 else 14.0
	var e := UiKit.icon(UiKit.button("ابدأ رحلة", false, 24), "play", 28)
	e.pressed.connect(func() -> void: _new_in(n))
	UiKit.put(c, e, Rect2(m, 436, r.size.x - m * 2.0, 62))

func _journey_card(p: Control, r: Rect2, sv: Dictionary, on: bool) -> void:
	var c := Panel.new()
	c.add_theme_stylebox_override("panel", UiKit.card(on))
	UiKit.put(p, c, r)
	var w := r.size.x
	var small := w < 240.0
	var ch := _hero(sv)
	var at := Rect2(14, 14, w - 28.0, 206) if not small else Rect2(10, 10, w - 20.0, 178)
	var pic := Control.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE; pic.clip_contents = true
	pic.draw.connect(_draw_card_pic.bind(pic, _tex("res://assets/ui/place_cards.jpg"), _card_pic(sv), _tex(ch["pic"])))
	UiKit.put(c, pic, at)
	var edge := Panel.new()
	var eb := UiKit.box(Color.TRANSPARENT, UiKit.LINE, 8); eb.draw_center = false
	edge.add_theme_stylebox_override("panel", eb); edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(c, edge, at.grow(1.0))
	if on:
		var tag := UiKit.bold(UiKit.label("آخر رحلة", 16, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER))
		tag.add_theme_stylebox_override("normal", UiKit.box(UiKit.FILL, Color.TRANSPARENT, 6))
		UiKit.seat(c, tag, Rect2(w - at.position.x - 110.0, at.position.y + 8.0, 102, 28))
	var y := at.end.y + 6.0
	UiKit.seat(c, UiKit.bold(UiKit.label(ch["name"], 29 if not small else 24, UiKit.GOLD)), Rect2(16, y, w - 34.0, 42))
	var pl := UiKit.label(str(sv["place"]), 21 if not small else 17)
	UiKit.fit(pl, w - 34.0)
	UiKit.seat(c, pl, Rect2(16, y + 40.0, w - 34.0, 34))
	# الوقت والإبل والقروش واليوم
	var bits := [["clock", _played(sv)], ["camel", "%d راس" % sv["camels"]]]
	if sv["money"] >= 0: bits.append(["coin", UiKit.num(sv["money"])])
	bits.append(["sun", _day(sv)])
	var cols := 1 if small else 2
	var c1 := (w - 34.0) * (1.0 if small else 0.55)        # العمود اليمين أعرض: القروش والساعات أرقامهم أطول
	for i in bits.size():
		var l := UiKit.label(bits[i][1], 16 if small else (19 if w > 300.0 else 18))
		var x := 16.0 if small or i % 2 == 1 else w - 18.0 - c1
		UiKit.seat(c, l, Rect2(x, y + 76.0 + (i / cols) * (32.0 if not small else 27.0), (c1 if i % cols == 0 else w - 34.0 - c1) - 31.0, 30))
		l.draw.connect(func() -> void: RoundBtn.icon(l, bits[i][0], Vector2(l.size.x + 19.5, l.size.y * 0.5), 23, UiKit.DUST))
	UiKit.seat(c, UiKit.label(("آخر مرة %s" % sv["date"]) if not small else str(sv["date"]), 16 if not small else 14, UiKit.DUST), Rect2(16, 398, w - 34.0, 28))
	var go := UiKit.icon(UiKit.button("كمّل", true, 27 if not small else 22), "play", 28 if not small else 22)
	go.pressed.connect(func() -> void: _resume_slot(sv["slot"]))
	var dw := 56.0 if not small else 46.0
	UiKit.put(c, go, Rect2(at.position.x + dw + 14.0, 436, w - at.position.x * 2.0 - dw - 14.0, 62))
	var del := UiKit.icon(UiKit.button("", false, 20, "stop"), "trash", 30)
	del.pressed.connect(func() -> void: _erase_n = sv["slot"]; _confirm.open(_line(sv)))
	UiKit.put(c, del, Rect2(at.position.x + 4.0, 436, dw, 62))
	_dels.append(del)

func _tex(path: String) -> Texture2D: return load(path) if ResourceLoader.exists(path) else null

## صورة المكان ورا، والشخصية قدامها من نصها لفوق
func _draw_card_pic(c: Control, t: Texture2D, n: int, who: Texture2D) -> void:
	if t:
		var cell := t.get_size() / Vector2(2, 3)
		var want := c.size.x / c.size.y
		var sz := Vector2(minf(cell.x, cell.y * want), minf(cell.y, cell.x / want))
		c.draw_texture_rect_region(t, Rect2(Vector2.ZERO, c.size), Rect2(Vector2(n % 2, n / 2) * cell + (cell - sz) * 0.5, sz))
	if who:
		var h := c.size.y
		c.draw_texture_rect(who, Rect2((c.size.x - h) * 0.5, 0, h, h), false)

## نوع المكان المحفوظ (بالاسم) ← صورتو
func _card_pic(sv: Dictionary) -> int:
	var n := str(sv["place"])
	var W := WorldData
	var kind := "land"
	if n == str(W.market.get("name", "")) or n == MangoTrade.SHADE_NAME or W.market_parts.any(func(q: Dictionary) -> bool: return q["name"] == n) or W.stations.any(func(q: Dictionary) -> bool: return q["name"] == n): kind = "market"
	elif W.camps.any(func(q: Dictionary) -> bool: return q["name"] == n): kind = "home"
	elif W.villages.any(func(q: Dictionary) -> bool: return q["name"] == n): kind = "village"
	elif n.contains("جنينة") or n.contains("الجناين"): kind = "orchard"
	elif n.contains(str(W.town.get("short", "أبو جبيهة"))): kind = "town"
	return CARD_PICS[kind]

func _played(sv: Dictionary) -> String:
	var m := int(minf(sv["play_time"], 3.6e8) / 60.0)
	return "%d دقيقة" % m if m < 60 else str(sv["play_text"])

## يوم الرحلة، من ساعة العالم المحفوظة
func _day(sv: Dictionary) -> String:
	var t: Variant = SaveGame.read(sv["slot"]).get("clock")
	return "يوم %d" % (int((float(t) if t is float or t is int else WorldClock.START_T) / 24.0) + 1)

func _erase() -> void:
	SaveGame.erase(_erase_n)
	_saves = SaveGame.journeys()
	_full = _full and _free_slot() == 0
	if _latest().is_empty(): step = TITLE
	_rebuild()

# ------------------------------------------------------------------ الشخصية
func _char_page() -> Control:
	var s := _sheet("اختار شخصيتك", "robe").with_back(back)
	var b := s.body
	var fw := clampf(b.size.x * 0.39, 280.0, 560.0)
	var win := Rect2(b.position.x, b.position.y, fw, 528)
	s.window = win.grow(-3.0)
	var edge := Panel.new()
	var eb := UiKit.box(Color.TRANSPARENT, UiKit.FILL, 10, 3); eb.draw_center = false
	edge.add_theme_stylebox_override("panel", eb); edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(s, edge, win)
	var x := win.end.x + 42.0 * clampf(b.size.x / 1434.0, 0.5, 1.0)
	var w := b.end.x - x
	var ch: Dictionary = CHARACTERS[character]
	UiKit.seat(s, UiKit.bold(UiKit.label(ch["name"], 42, UiKit.GOLD), 900), Rect2(x, b.position.y - 2.0, w, 60))
	# الوصف سطر واحد لو في مساحة، وغير كده سطرين
	var one := str(ch["desc"]).replace("\n", " ")
	var ls: PackedStringArray = [one] if UiKit.font().get_string_size(one, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x < w else PackedStringArray(str(ch["desc"]).split("\n"))
	for i in ls.size(): UiKit.seat(s, UiKit.label(ls[i], 21 if w > 440.0 else 19), Rect2(x, b.position.y + 57.0 + i * 30.0, w, 32))
	var top := b.position.y + (118.0 if ls.size() < 2 else 132.0)
	var h := minf(300.0, b.end.y - 110.0 - top)
	_chars.clear()
	var g := 22.0 if w > 700.0 else 12.0
	var cw := minf(254.0, (w - g * 2.0) / CHARACTERS.size())
	for i in CHARACTERS.size():
		var c: Dictionary = CHARACTERS[i]
		var locked: bool = c.get("locked", false)
		var k := UiKit.button("", false, 26, "picked" if i == character else "card")
		k.disabled = locked
		if locked: k.add_theme_stylebox_override("disabled", UiKit.plates("card")[0])
		_chars.append(k)
		UiKit.put(s, k, Rect2(b.end.x - cw - i * (cw + g), top, cw, h))
		var at := Rect2(12, 12, cw - 24.0, h - 80.0)
		var t := _tex(str(c.get("pic", "")))                          # ممسوكة هنا عشان ما تتشال قبل ما تترسم
		k.draw.connect(func() -> void:
			k.draw_style_box(UiKit.box(UiKit.DARK if locked else (UiKit.CLAY if i == character else Color("8c5a2c")), Color.TRANSPARENT, 8), at)
			if locked: RoundBtn.icon(k, "ask", at.get_center(), 118.0 * minf(1.0, cw / 220.0), UiKit.LINE); return
			if t == null: return
			var d := at.size.y * 1.06                                   # من نصو لفوق، والزيادة من الجنبين بتتقصّ
			var cut := minf(1.0, at.size.x / d)
			k.draw_texture_rect_region(t, Rect2(at.get_center().x - d * cut * 0.5, at.position.y, d * cut, at.size.y), Rect2(t.get_width() * (1.0 - cut) * 0.5, t.get_height() * (1.0 - at.size.y / d), t.get_width() * cut, t.get_height() * at.size.y / d)))
		if not locked: k.pressed.connect(func() -> void: _choose(i))
		UiKit.seat(k, UiKit.bold(UiKit.label(c["name"], 25, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)), Rect2(0, h - 62.0, cw, 46))
	var next := UiKit.button("التالي: مكان البداية", true, 28)
	next.pressed.connect(func() -> void: show_step(PLACE))
	UiKit.put(s, next, Rect2(x, b.end.y - 80.0, w, 74))
	return s

## الشخصية بتتبدّل قدامك طوالي
func _choose(i: int) -> void:
	character = i
	hud.player.set_hero(CHARACTERS[i]["id"])
	if hud.player.human is YoungManModel: (hud.player.human as YoungManModel).greet()
	elif hud.player.human is HerderModel: (hud.player.human as HerderModel).greet()
	_drop(CHARACTER)
	show_step(CHARACTER)

# ------------------------------------------------------------------ المكان
func _place_page() -> Control:
	var s := _sheet("تبدا من وين؟", "pin").with_back(back)
	var b := s.body
	_cards.clear(); _tabs.clear()
	var mw := clampf(b.size.x * 0.4185, 365.0, 600.0)
	var x := b.position.x + mw + 18.0
	var w := b.end.x - x
	var tw := (w - 12.0) / GROUPS.size()
	for i in GROUPS.size():
		var g: Array = GROUPS[i]
		var t := UiKit.button(g[1], false, 23 if w > 600.0 else 19, "card")
		t.pressed.connect(func() -> void: _pick_group(g[0]))
		UiKit.put(s, t, Rect2(b.end.x - (i + 1) * tw - i * 4.0, b.position.y, tw, 62))
		_tabs[g[0]] = t
	for g: Array in GROUPS:
		var list := WorldData.start_places().filter(func(q: Dictionary) -> bool: return q["group"] == g[0])
		var cols := 3 if list.size() > 8 and w > 760.0 else 2
		var rows := ceili(float(list.size()) / cols)
		var gap := 14.0 if rows < 4 else 8.0
		var h := minf(100.0, (320.0 - gap * (rows - 1)) / rows)
		var cw := (w - 12.0 * (cols - 1)) / cols
		for n in list.size():
			var q: Dictionary = list[n]
			var c := UiKit.button("", false, 26, "card")
			c.pressed.connect(func() -> void: _pick(q))
			UiKit.put(s, c, Rect2(b.end.x - (n % cols + 1) * cw - n % cols * 12.0, b.position.y + 88.0 + n / cols * (h + gap), cw, h))
			_place_card(c, q, cw, h)
			_cards[q["id"]] = [c, q, b.position.y + 88.0 + rows * (h + gap)]
	_place_info = UiKit.label("", 21, UiKit.GREEN)
	UiKit.seat(s, _place_info, Rect2(x + 4.0, b.position.y + 334.0, w - 8.0, 34))
	_go = UiKit.icon(UiKit.button("", true, 28), "play", 32)
	_go.pressed.connect(_start)
	UiKit.put(s, _go, Rect2(x, b.end.y - 80.0, w, 74))
	_map = Control.new()
	UiKit.put(s, _map, Rect2(b.position.x, b.position.y, mw, 528))
	_map.clip_contents = true
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _tap_map(e.position))
	_ring = Control.new()                                  # الدبوس وحلقتو بتتحرّك، فبتترسم براها من غير الخريطة
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(_map, _ring, Rect2(Vector2.ZERO, _map.size))
	_ring.draw.connect(_draw_ring)
	_busy = null
	_map_fit()
	_pick(place if not place.is_empty() else WorldData.start_places()[0])
	return s

func _place_card(c: Button, q: Dictionary, w: float, h: float) -> void:
	var sub := str(q["sub"])
	var d := 42.0 if h > 90.0 and w > 260.0 else (30.0 if w > 230.0 or h > 90.0 else 0.0)
	var room := d + (30.0 if d > 0.0 else 14.0)
	var ic: String = PLACE_ICONS.get(sub.get_slice(" • ", 0), "home")
	if d > 0.0: c.draw.connect(func() -> void: RoundBtn.icon(c, ic, Vector2(w - 14.0 - d * 0.5, h * 0.5), d, UiKit.GOLD))
	var fs := 24 if h > 90.0 else (21 if h > 58.0 and w > 260.0 else 19)
	var a := UiKit.bold(UiKit.label(q["name"], fs), 700)
	UiKit.fit(a, w - 10.0 - room)
	if h > 58.0:
		UiKit.seat(c, a, Rect2(10, h * 0.5 - fs * 1.5, w - 10.0 - room, fs * 1.6))
		var l := UiKit.label(sub, 17 if h > 90.0 else 15, UiKit.DUST)
		l.clip_text = true
		UiKit.seat(c, l, Rect2(10, h * 0.5 + 2.0, w - 10.0 - room, 28))
	else: UiKit.seat(c, a, Rect2(10, 0, w - 10.0 - room, h))

func _pick_group(g: String) -> void:
	for s in WorldData.start_places():
		if s["group"] == g: _pick(s); return

func _pick(s: Dictionary) -> void:
	place = s; group = s["group"]
	for g: String in _tabs: UiKit.style(_tabs[g], g == group, "card")
	for id: String in _cards:
		var b: Button = _cards[id][0]
		b.visible = _cards[id][1]["group"] == group
		UiKit.style(b, false, "picked" if id == s["id"] else "card")
	_go.add_theme_font_size_override("font_size", 28 if str(s["name"]).length() < 16 else 23)
	UiKit.say(_go, "ابدأ من " + str(s["name"]))
	_place_info.text = "إبلك هنا" if s["id"] == "home" else "جمل من إبلك بيستناك هناك"
	_place_info.position.y = minf(_cards[s["id"]][2] + 4.0, _go.position.y - 42.0)
	_map.queue_redraw(); _ring.queue_redraw()

var _mk := 0.03                       # بكسل لكل متر
var _mo := Vector2.ZERO               # ركن الدنيا (min_x, min_z) على الخريطة
## الخريطة مليانة لحدي حدودها، وكل أماكن البداية باينة فيها (والدبوس فوقهم)
func _map_fit() -> void:
	var W := WorldData
	var world := Vector2(W.max_x - W.min_x, W.max_z - W.min_z)
	var lo := Vector2(1e9, 1e9)
	var hi := -lo
	for s: Dictionary in W.start_places(): lo = lo.min(s["pos"]); hi = hi.max(s["pos"])
	var room := (_map.size - Vector2(36, 66)) / (hi - lo)       # الشاشة الضيقة: الأماكن كلها أهم من ملو الخريطة
	_mk = minf(maxf(_map.size.x / world.x, _map.size.y / world.y), minf(room.x, room.y))
	var a := (lo - Vector2(W.min_x, W.min_z)) * _mk - Vector2(18, 60)
	var b := (hi - Vector2(W.min_x, W.min_z)) * _mk + Vector2(18, 6)
	for i in 2:
		var free := _map.size[i] - world[i] * _mk              # سالب = في حتة من الدنيا برّه الخريطة
		_mo[i] = clampf((_map.size[i] - a[i] - b[i]) * 0.5, minf(free, 0.0), maxf(free, 0.0))      # الأماكن في النص، والدنيا مالية الخريطة
		_mo[i] = maxf(minf(_mo[i], _map.size[i] - b[i]), -a[i])        # وكل مكان باين مع دبوسو، ولو زحّينا الدنيا شوية

func _on_map(w: Vector2) -> Vector2: return (w - Vector2(WorldData.min_x, WorldData.min_z)) * _mk + _mo

func _tap_map(p: Vector2) -> void:
	var best := {}
	var bd := 44.0
	for s in WorldData.start_places():
		var d := _on_map(s["pos"]).distance_to(p)
		if d < bd: bd = d; best = s
	if not best.is_empty(): _pick(best)

func _draw_map() -> void:
	var sz := _map.size
	_map.draw_rect(Rect2(Vector2.ZERO, sz), Color("7d6440"))
	if hud.map_tex:
		var all := Vector2(WorldData.max_x - WorldData.min_x, WorldData.max_z - WorldData.min_z) * _mk
		_map.draw_texture_rect(hud.map_tex, Rect2(_mo, all), false)
		if _mo.y > 0.5:                                      # فوق حد الدنيا (مكان راس الدبوس): نفس الأرض معكوسة، بدل شريط فاضي
			var th: float = hud.map_tex.get_height() * _mo.y / all.y
			_map.draw_texture_rect_region(hud.map_tex, Rect2(_mo.x, 0, all.x, -_mo.y), Rect2(0, 0, hud.map_tex.get_width(), th))
	if hud.grove_mesh:
		_map.draw_set_transform(_on_map(Vector2.ZERO), 0, Vector2.ONE * _mk)
		_map.draw_mesh(hud.grove_mesh, null, Transform2D.IDENTITY, Hud.GROVE_COL)
		_map.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for r in WorldData.roads:
		if r["kind"] == "lane" or r["kind"] == "town_street": continue
		var out := PackedVector2Array()
		for q in r["pts"]: out.append(_on_map(q))
		_map.draw_polyline(out, Hud.ROAD_COL[r["kind"]], 1.6 if r["kind"] == "arterial" else 1.0)
	for s in WorldData.start_places():
		var q := _on_map(s["pos"])
		if s["group"] == group and s["id"] != place["id"]:
			RoundBtn.dot(_map, q, 8, UiKit.INK); RoundBtn.dot(_map, q, 5.5, UiKit.SAND)
		elif s["group"] != group: RoundBtn.dot(_map, q, 3.5, Color("c9b48a"))
	_map.draw_string_outline(hud.font, Vector2(10, sz.y - 10), "© OpenStreetMap", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, UiKit.INK)
	_map.draw_string(hud.font, Vector2(10, sz.y - 10), "© OpenStreetMap", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.SAND)

func _draw_ring() -> void:
	var at := _on_map(place["pos"])
	_ring.draw_arc(at, 12.0 + 5.0 * sin(_t * 3.0), 0, TAU, 28, UiKit.GOLD, 2.0, true)
	UiKit.pin(_ring, at, 1.35)
	_ring.draw_rect(Rect2(Vector2.ZERO, _ring.size), UiKit.FILL, false, 6)

func _start() -> void:
	if _busy: return
	_busy = _wait_cover("ماشين على %s..." % place["name"])
	await get_tree().process_frame
	await get_tree().process_frame
	begin.emit(place)
	if is_instance_valid(_busy): _busy.queue_free()
	_busy = null

# ------------------------------------------------------------------ الكاميرا في شباك الشخصية
const LENS := 34.0                    # زاوية ضيقة: وشو ما يتمطّ وهو واقف في طرف الشاشة
func _lens(on: bool) -> void:
	var cam: Camera3D = hud.player.cam if hud.player else null
	if cam == null: return
	if on and _fov == 0.0: _fov = cam.fov; cam.fov = LENS; _look(1.0)
	elif not on and _fov > 0.0: cam.fov = _fov; _fov = 0.0

func _process(dt: float) -> void:
	_t += dt
	if step == TITLE: _art.scale = Vector2.ONE * (1.015 - 0.015 * cos(_t * 0.12))       # الصورة بتقرّب بالراحة شديد
	if hud.player == null or step == LOADING: return
	if step == PLACE and Engine.get_process_frames() % 3 == 0: _ring.queue_redraw()
	if step != CHARACTER: return
	var pl = hud.player
	pl.herd.update(dt, pl.pos.x, pl.pos.z)          # القطيع بيتحرّك في الشباك
	pl.human.animate(dt, 0.0)
	_look(1.0 - exp(-dt * 3.0))

## الشخصية واقفة في نص الشباك بأي مقاس شاشة، والشمس على وشها
func _look(k: float) -> void:
	var pl = hud.player
	var cam: Camera3D = pl.cam
	var a := 0.8
	var f := Vector3(sin(a), 0, cos(a))
	var side := Vector3(f.z, 0, -f.x)
	var win: Rect2 = (_pages[CHARACTER] as Sheet).window
	var tall := 2.12 * _vs.y / win.size.y                     # كم متر باين من فوق لتحت في الشاشة كلها
	var far := tall * 0.5 / tan(deg_to_rad(LENS * 0.5))
	var per := tall / _vs.y                                   # متر لكل بكسل
	var off := (_vs.x * 0.5 - win.get_center().x) * per
	var up := (win.get_center().y - _vs.y * 0.5) * per
	pl.human.rotation.y = a + 0.35 + _spin + sin(_t * 0.4) * 0.25
	var look: Vector3 = pl.pos + Vector3(0, 0.99 + up, 0) + side * off
	var want: Vector3 = look + f * far + Vector3(0, 0.12, 0)
	want.y = maxf(want.y, WorldData.get_height(want.x, want.z) + 0.5)
	cam.position = cam.position.lerp(want, k)
	cam.look_at(look)
