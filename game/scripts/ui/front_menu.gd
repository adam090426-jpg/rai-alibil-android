class_name FrontMenu
extends Control
## شاشات البداية: تحميل → العنوان → اختيار الشخصية → اختيار مكان البداية → اللعب. و«رحلاتي» من العنوان.
## الخانة (SaveGame.slot) بتتحدد هنا: «كمّل» = خانة الرحلة، و«رحلة جديدة» = أول خانة فاضية. ما بنكتب فوق رحلة أبداً.
## ورا الشاشات العالم الحقيقي نفسه (كاميرا بتلف حوالين الفريق). الأماكن من WorldData.start_places().

signal begin(place: Dictionary)
signal resume                       # «كمّل» من آخر حفظ (SaveGame)

## الشخصيات. لما نعمل شخصية جديدة: ضيف سطر هنا (وموديلها في Player.set_hero). locked = لسه ما اتعملت.
const CHARACTERS := [
	{"id": "shepherd", "name": "الراعي", "desc": "راعي إبل من كردفان. جلابية وعِمّة وعصاية،\nوقطيع إبل بشارية مستنيهو في الفريق.", "pic": "res://assets/ui/portrait_shepherd.png"},
	{"id": "young_man", "name": "الشاب", "desc": "شاب سوداني من أبو جبيهة. تيشيرت وجينز،\nوإبل أهلو مستنياهو في الفريق.", "pic": "res://assets/ui/portrait_young_man.png"},
	{"id": "", "name": "قريباً", "locked": true},
]
const GROUPS := [["camp", "الفرقان"], ["town", "المدينة"], ["facility", "المرافق"], ["village", "القرى"]]

enum {LOADING, TITLE, CHARACTER, PLACE, JOURNEYS}

var hud
var step := LOADING
var place := {}
var group := "camp"
var character := 0
var _pages := {}
var _bar := 0.0
var _bar_lbl: Label
var _t := 0.0
var _spin := 0.0
var _art: TextureRect
var _map: Control
var _cards := {}
var _go: Button
var _place_info: Label
var _tabs := {}
var _chars: Array[Button] = []       # كروت الشخصيات
var _vs := Vector2.ZERO
var _help: Panel
var _upd_url := ""
var _upd: Button
var _busy: Label
var _confirm: Control                 # «تمسح الرحلة دي؟»
var _confirm_lbl: Label
var _erase_n := 0
var _full := false                    # جا من «رحلة جديدة» والخانات مليانة
var _saves: Array[Dictionary] = []    # SaveGame.journeys()، بتتقري مرة لما الشاشة تجهز وبعد المسح

func _init(h) -> void:
	hud = h
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_art = TextureRect.new()
	_art.texture = load("res://assets/ui/title_art.jpg") if ResourceLoader.exists("res://assets/ui/title_art.jpg") else null
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.show_behind_parent = true
	add_child(_art)
	gui_input.connect(func(e):                       # سحب = لف الشخصية
		if step == CHARACTER and e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: _spin += e.relative.x * 0.01)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree(): _rebuild()

func _rebuild() -> void:
	_vs = size
	for k in _pages: _pages[k].visible = false; _pages[k].queue_free()      # مخفية: القديمة ما ترسم على خريطة الجديدة
	_pages.clear(); _cards.clear(); _tabs.clear()
	_pages[LOADING] = _loading_page()
	_pages[TITLE] = _title_page()
	_pages[CHARACTER] = _char_page()
	_pages[JOURNEYS] = _journeys_page()
	_pages[PLACE] = _place_page() if WorldData.built else Control.new()
	if _pages[PLACE].get_parent() == null: add_child(_pages[PLACE])
	show_step(step)

func _page() -> Control:
	var p := Control.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = _vs
	add_child(p)
	return p

func show_step(s: int) -> void:
	step = s
	for k in _pages: _pages[k].visible = k == s
	_art.visible = s == LOADING
	if hud.player:                         # الغنم ما يقيف قدام الكاميرا وإنت بتختار
		for g in hud.player.herd.goats:
			g["node"].visible = s != CHARACTER or g["node"].position.distance_to(hud.player.pos) > 13.0
	queue_redraw()

func back() -> bool:
	if _help and _help.visible: _help.visible = false; return true
	if _confirm and _confirm.visible: _confirm.visible = false; return true
	if step == CHARACTER or step == JOURNEYS: show_step(TITLE); return true
	if step == PLACE: show_step(CHARACTER); return true
	return false

# ------------------------------------------------------------------ التحميل
func progress(k: float, text: String) -> void:
	_bar = k
	if _bar_lbl: _bar_lbl.text = text
	queue_redraw()

func ready_to_play() -> void:
	place = WorldData.start_places()[0]
	step = TITLE
	_saves = SaveGame.journeys()
	_rebuild()

func _loading_page() -> Control:
	var p := _page()
	_brand(p)
	_bar_lbl = UiKit.label("بنجهّز في كردفان...", 24, UiKit.SAND, HORIZONTAL_ALIGNMENT_RIGHT)
	UiKit.put(p, _bar_lbl, Rect2(_vs.x - hud.SAFE_X - 520, _vs.y - 118, 520, 36))
	return p

func _brand(p: Control) -> void:
	var r: float = _vs.x - hud.SAFE_X
	UiKit.put(p, UiKit.bold(UiKit.label("كردفان", 104, UiKit.GOLD), hud.font, 1.1), Rect2(r - 520, 28, 520, 160))
	UiKit.put(p, UiKit.bold(UiKit.label("راعي الإبل", 38), hud.font, 0.4), Rect2(r - 520, 206, 520, 64))

# ------------------------------------------------------------------ العنوان
func _title_page() -> Control:
	var p := _page()
	_brand(p)
	var r: float = _vs.x - hud.SAFE_X
	var sv := _latest()
	var y := 330.0
	if not sv.is_empty():                  # في رحلة محفوظة: «كمّل» هو الزرار الكبير
		var c := UiKit.button("كمّل", true, 36)
		c.pressed.connect(func(): _resume_slot(sv["slot"]))
		UiKit.put(p, c, Rect2(r - 360, y, 360, 80))
		UiKit.put(p, UiKit.label("%s • %s • لعبت %s" % [_hero(sv)["name"], str(sv["place"]).left(22), sv["play_text"]], 17, Color(UiKit.SAND, 0.85), HORIZONTAL_ALIGNMENT_CENTER), Rect2(r - 360, y + 82, 360, 30))
		y += 122.0
	var b := UiKit.button("ابدأ الرحلة" if sv.is_empty() else "رحلة جديدة", sv.is_empty(), 36 if sv.is_empty() else 25)
	b.pressed.connect(_new_journey)
	if sv.is_empty(): UiKit.put(p, b, Rect2(r - 360, y, 360, 80))
	else:
		UiKit.put(p, b, Rect2(r - 174, y, 174, 62))
		var j := UiKit.button("رحلاتي", false, 25)
		j.pressed.connect(func(): _open_journeys(false))
		UiKit.put(p, j, Rect2(r - 360, y, 174, 62))
	y += 96.0 if sv.is_empty() else 76.0
	var h := UiKit.button("كيف تلعب؟", false, 23)
	h.pressed.connect(func(): _help.visible = true)
	UiKit.put(p, h, Rect2(r - 174, y, 174, 60))
	var st := UiKit.button("الإعدادات", false, 23)
	st.pressed.connect(func(): hud.open_settings())
	UiKit.put(p, st, Rect2(r - 360, y, 174, 60))
	y += 74.0
	_upd = UiKit.button("", false, 22)
	_upd.add_theme_color_override("font_color", UiKit.GOLD)
	_upd.pressed.connect(func(): OS.shell_open(_upd_url))
	UiKit.put(p, _upd, Rect2(r - 360, y, 360, 54))
	if _upd_url == "": _upd.visible = false
	else: update_found(_upd_url, _upd_tag)
	# ترخيص CC BY للجمل القديم (لسه في ملفات اللعبة) وحقوق الخريطة — لازم تفضل ظاهرة (docs/CREDITS.md)
	var cr := UiKit.label("Map: © OpenStreetMap contributors  •  Buildings: Microsoft (ODbL)  •  Camel model: Poly by Google (CC BY 3.0)", 14, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_LEFT)
	cr.add_theme_constant_override("outline_size", 5); cr.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02, 0.8))
	UiKit.put(p, cr, Rect2(hud.SAFE_X, _vs.y - hud.SAFE_Y - 26, 640, 24))
	var im := UiKit.label("المحلية والشرطة والسجن والقاعدة أماكن من خيال اللعبة", 14, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_LEFT)
	im.add_theme_constant_override("outline_size", 5); im.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02, 0.8))
	UiKit.put(p, im, Rect2(hud.SAFE_X, _vs.y - hud.SAFE_Y - 48, 640, 24))
	UiKit.put(p, UiKit.label(UpdateCheck.version_text(), 14, Color(1, 1, 1, 0.6)), Rect2(r - 360, _vs.y - hud.SAFE_Y - 26, 360, 24))
	_help = Panel.new()
	_help.add_theme_stylebox_override("panel", UiKit.box(Color(0.11, 0.06, 0.03, 0.96), UiKit.GOLD, 24))
	UiKit.put(p, _help, Rect2(_vs.x / 2 - 400, 100, 800, 520))
	UiKit.put(_help, UiKit.label("كيف تلعب؟", 38, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER), Rect2(0, 20, 800, 60))
	var lines := ["المشي: اسحب إصبعك في النص الشمال", "الكاميرا: اسحب في النص اليمين", "الركوب: قرّب من جمل واضغط «اركب الجمل»", "الخريطة: المسها، واختار وجهتك", "الدرب: اتبع أثر خُف الجمل المنوّر في الأرض", "القروش: قرّب من دكان أو قرية، واضغط الزرار اليظهر ليك"] if hud.touch \
		else ["المشي: WASD أو الأسهم، والجري Shift، والقفز Space", "الكاميرا: اسحب بالماوس، والعجلة للتقريب", "الركوب: قرّب من جمل واضغط E", "الخريطة: M، واضغط على وجهتك", "الدرب: اتبع أثر خُف الجمل المنوّر في الأرض", "القروش: قرّب من دكان أو قرية، واضغط F"]
	for i in lines.size(): UiKit.put(_help, UiKit.label(lines[i], 25), Rect2(40, 96 + i * 53, 720, 50))
	var ok := UiKit.button("تمام", true, 28)
	ok.pressed.connect(func(): _help.visible = false)
	UiKit.put(_help, ok, Rect2(290, 422, 220, 70))
	_help.visible = false
	return p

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

# ------------------------------------------------------------------ رحلاتي
func _open_journeys(full: bool) -> void:
	_full = full
	step = JOURNEYS
	_rebuild()

func _journeys_page() -> Control:
	var p := _page()
	var r: float = _vs.x - hud.SAFE_X
	UiKit.put(p, UiKit.bold(UiKit.label("الخانات مليانة، امسح رحلة عشان تبدا جديدة" if _full else "رحلاتي", 28 if _full else 38, UiKit.GOLD), hud.font), Rect2(r - 640, hud.SAFE_Y - 6, 640, 62))
	var b := UiKit.button("رجوع", false, 24)
	b.pressed.connect(back)
	UiKit.put(p, b, Rect2(hud.SAFE_X, hud.SAFE_Y + 8, 140, 62))
	var h := minf(138.0, (_vs.y - 98.0 - hud.SAFE_Y) / maxf(1.0, _saves.size()) - 8.0)
	for i in _saves.size():
		var at := Rect2(r - 640, 98 + i * (h + 8.0), 640, h)
		if _saves[i].is_empty():
			var e := UiKit.button("خانة فاضية: ابدأ رحلة جديدة", false, 25)
			e.pressed.connect(func(): _new_in(i + 1))
			UiKit.put(p, e, at)
		else: _journey_card(p, at, _saves[i])
	_confirm = Control.new()                   # بيغطي الشاشة كلها عشان ما تنضغط رحلة وراهو
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.put(p, _confirm, Rect2(Vector2.ZERO, _vs))
	_confirm.draw.connect(func(): _confirm.draw_rect(Rect2(Vector2.ZERO, _vs), Color(0.05, 0.02, 0.01, 0.6)))
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", UiKit.box(Color(0.11, 0.06, 0.03, 0.97), UiKit.GOLD, 24))
	UiKit.put(_confirm, box, Rect2(_vs.x / 2 - 330, 210, 660, 290))
	UiKit.put(box, UiKit.label("تمسح الرحلة دي؟", 34, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER), Rect2(0, 18, 660, 60))
	_confirm_lbl = UiKit.label("", 22, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.put(box, _confirm_lbl, Rect2(0, 80, 660, 40))
	UiKit.put(box, UiKit.label("ما بترجع تاني", 22, UiKit.WARN, HORIZONTAL_ALIGNMENT_CENTER), Rect2(0, 120, 660, 40))
	var no := UiKit.button("لا، خليها", true, 26)
	no.pressed.connect(func(): _confirm.visible = false)
	UiKit.put(box, no, Rect2(346, 184, 260, 72))
	var yes := UiKit.button("أيوه، امسحها", false, 26)
	yes.pressed.connect(_erase)
	UiKit.put(box, yes, Rect2(54, 184, 260, 72))
	_confirm.visible = false
	return p

func _journey_card(p: Control, at: Rect2, sv: Dictionary) -> void:
	var c := Panel.new()
	c.add_theme_stylebox_override("panel", UiKit.box(Color(0.13, 0.07, 0.04, 0.86), UiKit.GOLD if sv == _latest() else Color(1, 0.9, 0.7, 0.45), 18))
	UiKit.put(p, c, at)
	var h := at.size.y
	var ch := _hero(sv)
	var t := TextureRect.new()
	t.texture = load(ch["pic"]) if ResourceLoader.exists(ch["pic"]) else null
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.put(c, t, Rect2(640 - 118, 8, 110, h - 16))
	var info := "لعبت %s • الإبل %d" % [sv["play_text"], sv["camels"]]
	if sv["money"] >= 0: info += " • %d جنيه" % sv["money"]
	UiKit.put(c, UiKit.label("%s • %s" % [ch["name"], str(sv["place"]).left(24)], 24), Rect2(164, h * 0.06, 344, h * 0.32))
	UiKit.put(c, UiKit.label(info, 18, Color(UiKit.SAND, 0.88)), Rect2(164, h * 0.38, 344, h * 0.26))
	UiKit.put(c, UiKit.label("آخر مرة %s" % sv["date"], 16, Color(UiKit.SAND, 0.65)), Rect2(164, h * 0.65, 344, h * 0.26))
	var go := UiKit.button("كمّل", true, 26)
	go.pressed.connect(func(): _resume_slot(sv["slot"]))
	UiKit.put(c, go, Rect2(14, 10, 140, h * 0.5 - 6))
	var del := UiKit.button("امسح", false, 20)
	del.pressed.connect(func():
		_erase_n = sv["slot"]
		_confirm_lbl.text = "%s • %s • لعبت %s" % [ch["name"], str(sv["place"]).left(24), sv["play_text"]]
		_confirm.visible = true)
	UiKit.put(c, del, Rect2(14, h * 0.5 + 12, 140, h * 0.5 - 22))

func _erase() -> void:
	SaveGame.erase(_erase_n)
	_saves = SaveGame.journeys()
	_full = _full and _free_slot() == 0
	if _latest().is_empty(): step = TITLE
	_rebuild()

func _resume_slot(n: int) -> void:
	SaveGame.slot = n
	_wait_cover("بنرجع لرحلتك...")
	await get_tree().process_frame
	await get_tree().process_frame
	resume.emit()

## غطا «استنى» فوق أي شاشة
func _wait_cover(t: String) -> void:
	var l := UiKit.label(t, 40, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_stylebox_override("normal", UiKit.box(Color(0.08, 0.04, 0.02, 0.96)))
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.put(_pages[step], l, Rect2(Vector2.ZERO, _vs))

var _upd_tag := ""
func update_found(url: String, tag: String) -> void:
	_upd_url = url; _upd_tag = tag
	if _upd == null: return
	_upd.text = "في نسخة جديدة %s — نزّلها" % tag.trim_prefix("native-v")
	_upd.visible = true

# ------------------------------------------------------------------ الشخصية
func _nav(p: Control, title: String, next: String, on_next: Callable) -> Button:
	var r: float = _vs.x - hud.SAFE_X
	UiKit.put(p, UiKit.bold(UiKit.label(title, 38, UiKit.GOLD), hud.font), Rect2(r - 560, hud.SAFE_Y - 6, 560, 62))
	var b := UiKit.button("رجوع", false, 24)
	b.pressed.connect(back)
	UiKit.put(p, b, Rect2(hud.SAFE_X, hud.SAFE_Y + 8, 140, 62))
	var n := UiKit.button(next, true, 30)
	n.pressed.connect(on_next)
	UiKit.put(p, n, Rect2(r - 400, _vs.y - hud.SAFE_Y - 88, 400, 78))
	return n

func _char_page() -> Control:
	var p := _page()
	_nav(p, "اختار شخصيتك", "التالي: مكان البداية", func(): show_step(PLACE))
	var r: float = _vs.x - hud.SAFE_X
	var ch: Dictionary = CHARACTERS[character]
	UiKit.put(p, UiKit.bold(UiKit.label(ch["name"], 36), hud.font, 0.6), Rect2(r - 560, 98, 560, 56))
	var ls: PackedStringArray = ch["desc"].split("\n")
	for i in ls.size(): UiKit.put(p, UiKit.label(ls[i], 22, Color(UiKit.SAND, 0.92)), Rect2(r - 560, 154 + i * 38, 560, 38))
	_chars.clear()
	for i in CHARACTERS.size():
		var c: Dictionary = CHARACTERS[i]
		var locked: bool = c.get("locked", false)
		var b := UiKit.button("", false)
		b.disabled = locked
		_chars.append(b)
		if i == character:
			var sb := UiKit.box(Color(0.35, 0.19, 0.08, 0.92), UiKit.GOLD, 18, 4)
			for k in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(k, sb)
		UiKit.put(p, b, Rect2(r - 176 - i * 192, 278, 176, 250))
		if locked:
			UiKit.put(b, UiKit.label("؟", 84, Color(UiKit.SAND, 0.28), HORIZONTAL_ALIGNMENT_CENTER), Rect2(0, 34, 176, 130))
		else:
			var t := TextureRect.new()
			t.texture = load(c["pic"]) if ResourceLoader.exists(c["pic"]) else null
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UiKit.put(b, t, Rect2(8, 8, 160, 184))
			b.pressed.connect(func(): _choose(i))
		UiKit.put(b, UiKit.label(c["name"], 24, Color(UiKit.SAND, 0.5) if locked else UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER), Rect2(0, 198, 176, 44))
	return p

## الشخصية بتتبدّل قدامك طوالي
func _choose(i: int) -> void:
	character = i
	hud.player.set_hero(CHARACTERS[i]["id"])
	if hud.player.human is YoungManModel: (hud.player.human as YoungManModel).greet()
	_rebuild()

# ------------------------------------------------------------------ المكان
func _place_page() -> Control:
	var p := _page()
	_go = _nav(p, "تبدا من وين؟", "", _start)
	var r: float = _vs.x - hud.SAFE_X
	for i in GROUPS.size():
		var g: Array = GROUPS[i]
		var b := UiKit.button(g[1], false, 25)
		b.pressed.connect(func(): _pick_group(g[0]))
		UiKit.put(p, b, Rect2(r - 133 - i * 141, 104, 133, 60))
		_tabs[g[0]] = b
	for g in GROUPS:
		var n := 0
		var many: bool = WorldData.start_places().filter(func(q): return q["group"] == g[0]).size() > 10
		var ch := 66.0 if many else 78.0            # أكتر من 5 صفوف: كروت أقصر عشان ما تركب في زر «ابدأ»
		for s in WorldData.start_places():
			if s["group"] != g[0]: continue
			var b := UiKit.button("", false)
			b.pressed.connect(func(): _pick(s))
			UiKit.put(p, b, Rect2(r - 272 - (n % 2) * 284, 176 + (n / 2) * (ch + (6.0 if many else 10.0)), 272, ch))
			UiKit.put(b, UiKit.label(s["name"], 24), Rect2(12, 2 if many else 6, 248, 38))
			UiKit.put(b, UiKit.label(s["sub"], 16, Color(UiKit.SAND, 0.7)), Rect2(12, 36 if many else 42, 248, 28))
			_cards[s["id"]] = [b, s]
			n += 1
	_map = Control.new()
	var ms := minf(_vs.y - 190.0, r - 580.0 - hud.SAFE_X)
	UiKit.put(p, _map, Rect2(hud.SAFE_X + maxf(0.0, (r - 580.0 - hud.SAFE_X - ms) * 0.5), 96, ms, ms))
	_map.clip_contents = true
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _tap_map(e.position))
	_place_info = UiKit.label("", 21, UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.put(p, _place_info, Rect2(_map.position.x, _map.position.y + ms + 8, ms, 40))
	_busy = UiKit.label("", 40, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_busy.add_theme_stylebox_override("normal", UiKit.box(Color(0.08, 0.04, 0.02, 0.94)))
	UiKit.put(p, _busy, Rect2(Vector2.ZERO, _vs))
	_busy.visible = false
	_pick(place if not place.is_empty() else WorldData.start_places()[0])
	return p

func _pick_group(g: String) -> void:
	for s in WorldData.start_places():
		if s["group"] == g: _pick(s); return

func _pick(s: Dictionary) -> void:
	place = s; group = s["group"]
	for g in _tabs: UiKit.style(_tabs[g], g == group)
	for id in _cards:
		var b: Button = _cards[id][0]
		b.visible = _cards[id][1]["group"] == group
		if id == s["id"]:
			var sb := UiKit.box(Color(0.42, 0.23, 0.09, 0.95), UiKit.GOLD, 16, 4)
			for k in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(k, sb)
		else: UiKit.style(b, false)
	_go.text = "ابدأ من " + str(s["name"])
	_go.add_theme_font_size_override("font_size", 30 if _go.text.length() < 22 else 25)
	_place_info.text = "إبلك هنا" if s["id"] == "home" else "جمل من إبلك بيستناك هناك"
	_map.queue_redraw()

func _map_k() -> float: return _map.size.x / (WorldData.max_x - WorldData.min_x)
func _on_map(w: Vector2) -> Vector2: return (w - Vector2(WorldData.min_x, WorldData.min_z)) * _map_k()

func _tap_map(p: Vector2) -> void:
	var best := {}
	var bd := 44.0
	for s in WorldData.start_places():
		var d := _on_map(s["pos"]).distance_to(p)
		if d < bd: bd = d; best = s
	if not best.is_empty(): _pick(best)

func _draw_map() -> void:
	var sz := _map.size
	if hud.map_tex: _map.draw_texture_rect(hud.map_tex, Rect2(Vector2.ZERO, sz), false)
	if hud.grove_mesh:
		_map.draw_set_transform(_on_map(Vector2.ZERO), 0, Vector2.ONE * _map_k())
		_map.draw_mesh(hud.grove_mesh, null, Transform2D.IDENTITY, Hud.GROVE_COL)
		_map.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for r in WorldData.roads:
		if r["kind"] == "lane" or r["kind"] == "town_street": continue
		var out := PackedVector2Array()
		for q in r["pts"]: out.append(_on_map(q))
		_map.draw_polyline(out, Color(Hud.ROAD_COL[r["kind"]], 0.8), 1.6 if r["kind"] == "arterial" else 1.0)
	for s in WorldData.start_places():
		var q := _on_map(s["pos"])
		if s["group"] == group and s["id"] != place["id"]:
			_map.draw_circle(q, 7, UiKit.INK); _map.draw_circle(q, 5, UiKit.SAND)
		elif s["group"] != group: _map.draw_circle(q, 3, Color(UiKit.SAND, 0.55))
	var at := _on_map(place["pos"])
	_map.draw_arc(at, 12.0 + 5.0 * sin(_t * 3.0), 0, TAU, 28, UiKit.GOLD, 2.0, true)
	UiKit.pin(_map, at, 1.35)
	_map.draw_string_outline(hud.font, Vector2(sz.x - 118, sz.y - 8), "© OpenStreetMap", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, UiKit.INK)
	_map.draw_string(hud.font, Vector2(sz.x - 118, sz.y - 8), "© OpenStreetMap", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.SAND)
	_map.draw_rect(Rect2(Vector2.ZERO, sz), Color(UiKit.GOLD, 0.8), false, 3)

func _start() -> void:
	if _busy.visible: return
	_busy.text = "ماشين على %s..." % place["name"]
	_busy.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	begin.emit(place)

# ------------------------------------------------------------------ الخلفية والكاميرا
func _draw() -> void:
	var w := _vs.x
	var h := _vs.y
	# تعتيم متدرّج من اليمين (مكان الكلام)
	var dark := Color(0.09, 0.045, 0.02, 0.0)
	var from := w * (0.36 if step != PLACE else 0.0)
	var full := Color(0.09, 0.045, 0.02, 0.88)
	draw_polygon(PackedVector2Array([Vector2(from, 0), Vector2(w, 0), Vector2(w, h), Vector2(from, h)]), PackedColorArray([dark if step != PLACE else Color(full, 0.7), full, full, dark if step != PLACE else Color(full, 0.7)]))
	var r: float = w - hud.SAFE_X
	if step == LOADING or step == TITLE:
		UiKit.pattern(self, Vector2(r - 360, 288), 360)
	else:
		UiKit.pattern(self, Vector2(r - 560, hud.SAFE_Y + 62), 560, 9.0, 0.8)
	if step == LOADING:
		var y := h - 70.0
		draw_style_box(UiKit.box(Color(0, 0, 0, 0.5), Color(UiKit.SAND, 0.4), 9), Rect2(r - 520, y, 520, 18))
		if _bar > 0.02: draw_style_box(UiKit.box(UiKit.GOLD, Color.TRANSPARENT, 7), Rect2(r - 517, y + 3, 514 * _bar, 12))

func _process(dt: float) -> void:
	_t += dt
	if hud.player == null or step == LOADING: return
	var pl = hud.player
	pl.herd.update(dt, pl.pos.x, pl.pos.z)          # القطيع بيتحرّك ورا الشاشة
	pl.human.animate(dt, 0.0)
	var cam: Camera3D = pl.cam
	var want: Vector3
	var look: Vector3
	if step == CHARACTER:
		var a := 0.8                                # الشمس على وشو
		var f := Vector3(sin(a), 0, cos(a))
		var side := Vector3(f.z, 0, -f.x)           # الراعي في النص الشمال من الشاشة
		pl.human.rotation.y = a + 0.35 + _spin + sin(_t * 0.4) * 0.25
		want = pl.pos + f * 4.3 + Vector3(0, 1.45, 0)
		look = pl.pos + Vector3(0, 1.02, 0) + side * 1.15
	else:
		var a := _t * 0.045 + 0.9
		var mid: Vector3 = pl.pos + Vector3(4, 0, -2)
		want = mid + Vector3(sin(a) * 19.0, 5.2, cos(a) * 19.0)
		look = mid + Vector3(0, 1.8, 0)
	want.y = maxf(want.y, WorldData.get_height(want.x, want.z) + 0.8)
	cam.position = cam.position.lerp(want, 1.0 - exp(-dt * 3.0))
	cam.look_at(look)
	if step == PLACE and Engine.get_process_frames() % 3 == 0: _map.queue_redraw()
