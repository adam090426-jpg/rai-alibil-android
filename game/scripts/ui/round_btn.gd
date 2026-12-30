class_name RoundBtn
extends TextureButton
## زرار دايري بأيقونة وكلام صغير. الزرار نفسو ما بيرسم شي: الرسم كلو في BtnSkin مرة واحدة لكل الأزرار.
## وهنا كمان صورة الأيقونات الواحدة (assets/ui/icons.png، بتتعمل من core/icon_maker.tscn -- --atlas).

const ATLAS_PATH := "res://assets/ui/icons.png"
## الترتيب ده هو مكان الأيقونة في الصورة. الجديدة بتنضاف في الآخر، وبعدها شغّل icon_maker
const NAMES := ["camel", "moto", "run", "jump", "gear", "moon", "wallet", "shop", "hand", "milk", "sack", "home", "gas", "brake", "horn", "fast", "slow", "down", "food", "drop", "bell", "robe", "star", "tea", "car", "wheel", "hbrake", "bed", "view", "mango", "bus"]
const CELL := 144                        # 128 أيقونة + 8 فاضي من كل جهة (عشان الصور المصغّرة ما تتخلط)
const COLS := 7
const DISC := Rect2(8, 8, 256, 256)      # دايرة بيضا مليانة
const RING := Rect2(280, 8, 256, 256)    # إطارها
const WHITE := Rect2(120, 120, 32, 32)   # نص الدايرة: مستطيلات من نفس الصورة
static var _atlas: Texture2D
static var _tex := {}

var skin: BtnSkin
var icon_name := "":
	set(v): if icon_name != v: icon_name = v; _dirty()
var text := "":
	set(v): if text != v: text = v; _dirty()
var caption := true:
	set(v): caption = v; _dirty()
var held := false:
	set(v): if held != v: held = v; _dirty()

static func atlas() -> Texture2D:
	if _atlas == null: _atlas = load(ATLAS_PATH)
	return _atlas

static func cell(n: String) -> Rect2:
	var i := NAMES.find(n)
	return Rect2(i % COLS * CELL + 8, 272 + i / COLS * CELL + 8, 128, 128)

## للشاشات العادية (TextureRect وغيرو)
static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		var a := AtlasTexture.new()
		a.atlas = atlas(); a.region = cell(n)
		_tex[n] = a
	return _tex[n]

static func icon(c: CanvasItem, n: String, at: Vector2, w: float, col: Color) -> void:
	c.draw_texture_rect_region(atlas(), Rect2(at - Vector2(w, w) * 0.5, Vector2(w, w)), cell(n), col)

static func disc(c: CanvasItem, at: Vector2, r: float, fill: Color, ring: Color) -> void:
	var q := Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0)
	c.draw_texture_rect_region(atlas(), q, DISC, fill)
	c.draw_texture_rect_region(atlas(), q, RING, ring)

static func bar(c: CanvasItem, r: Rect2, col: Color) -> void: c.draw_texture_rect_region(atlas(), r, WHITE, col)

## شريط أطرافو مدوّرة
static func pill(c: CanvasItem, r: Rect2, col: Color) -> void:
	var h := r.size.y * 0.5
	c.draw_texture_rect_region(atlas(), Rect2(r.position, Vector2(h, r.size.y)), Rect2(DISC.position, Vector2(128, 256)), col)
	bar(c, Rect2(r.position.x + h, r.position.y, r.size.x - h * 2.0, r.size.y), col)
	c.draw_texture_rect_region(atlas(), Rect2(r.end.x - h, r.position.y, h, r.size.y), Rect2(DISC.position + Vector2(128, 0), Vector2(128, 256)), col)

func _init(t: String, ic: String, d: float) -> void:
	text = t; icon_name = ic
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(d, d)
	size = custom_minimum_size
	toggled.connect(func(_on: bool) -> void: _dirty())
	visibility_changed.connect(_dirty)
	item_rect_changed.connect(_dirty)

func lit() -> bool: return held or (toggle_mode and button_pressed)
func _dirty() -> void: if skin: skin.queue_redraw()
