class_name RoundBtn
extends TextureButton
## زرار دايري بأيقونة وكلام صغير. الزرار نفسو ما بيرسم شي: الرسم كلو في BtnSkin مرة واحدة لكل الأزرار.
## وهنا كمان صورة الأيقونات الواحدة (assets/ui/icons.png، بتتعمل من core/icon_maker.tscn -- --atlas).

const ATLAS_PATH := "res://assets/ui/icons.png"
## الترتيب ده هو مكان الأيقونة في الصورة. الجديدة بتنضاف في الآخر، وبعدها شغّل icon_maker
const NAMES := ["camel", "moto", "run", "jump", "gear", "moon", "wallet", "shop", "hand", "milk", "sack", "home", "gas", "brake", "horn", "fast", "slow", "down", "food", "drop", "bell", "robe", "star", "tea", "car", "wheel", "hbrake", "bed", "view", "mango", "bus",
	"dia", "play", "book", "plus", "minus", "ask", "info", "power", "exit", "x", "check", "pin", "lt", "gt", "al", "ar", "screen", "pad", "cam", "trash", "pen", "coin", "bang", "up", "clock", "map", "sun", "turn", "reset", "globe", "flag", "phone", "call", "talk", "box", "gun", "aim", "ammo", "heart"]
## نوع الزرار ← [اللون، الإطار، الأيقونة والكلام]. lit = مضغوط أو شغّال
const LOOKS := {
	"": [UiKit.DARK, UiKit.RIM, Color.WHITE], "act": [UiKit.FILL, UiKit.SAND, UiKit.INK], "go": [UiKit.LEAF, UiKit.RIM, Color.WHITE],
	"stop": [UiKit.CLAY, UiKit.RIM, Color.WHITE], "brown": [UiKit.BROWN, UiKit.RIM, Color.WHITE], "off": [UiKit.OFF, Color("8b8574"), UiKit.MUTE],
	"lit": [UiKit.GOLD, Color.WHITE, UiKit.INK],
}
const CELL := 144                        # 128 أيقونة + 8 فاضي من كل جهة (عشان الصور المصغّرة ما تتخلط)
const COLS := 7
const DISC := Rect2(8, 8, 256, 256)      # دايرة بيضا مليانة
const RING := Rect2(280, 8, 256, 256)    # إطار رفيع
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
var kind := "":
	set(v): if kind != v: kind = v; _dirty()
var held := false:
	set(v): if held != v: held = v; _dirty()
## دواسة (بنزين وفرامل): مستطيل بخطوط بدل الدايرة. مكان اللمس بيفضل زي ما هو (مقاس الزرار)
var bars := 0
var slab := Vector2.ZERO                 # المقاس لما الزرار يكون base
var base := 1.0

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

static func dot(c: CanvasItem, at: Vector2, r: float, col: Color) -> void: c.draw_texture_rect_region(atlas(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), DISC, col)

## دايرة مليانة: حد غامق برّه (edge)، وبعدو الإطار (w)، وبعدو اللون
static func disc(c: CanvasItem, at: Vector2, r: float, fill: Color, ring: Color, w := 3.0, edge := 3.0) -> void:
	if edge > 0.0: dot(c, at, r + edge, UiKit.DEEP)
	dot(c, at, r, ring); dot(c, at, r - w, fill)

static func bar(c: CanvasItem, r: Rect2, col: Color) -> void: c.draw_texture_rect_region(atlas(), r, WHITE, col)

## شريط أطرافو مدوّرة
static func pill(c: CanvasItem, r: Rect2, col: Color) -> void:
	var h := r.size.y * 0.5
	c.draw_texture_rect_region(atlas(), Rect2(r.position, Vector2(h, r.size.y)), Rect2(DISC.position, Vector2(128, 256)), col)
	bar(c, Rect2(r.position.x + h, r.position.y, r.size.x - h * 2.0, r.size.y), col)
	c.draw_texture_rect_region(atlas(), Rect2(r.end.x - h, r.position.y, h, r.size.y), Rect2(DISC.position + Vector2(128, 0), Vector2(128, 256)), col)

## مستطيل أركانو مدوّرة: 4 أرباع دايرة، والباقي من نصها
static func plate(c: CanvasItem, r: Rect2, q: float, col: Color) -> void:
	var s := Vector2(q, q)
	for i in 4:
		var e := Vector2(i % 2, i / 2)
		c.draw_texture_rect_region(atlas(), Rect2(r.position + (r.size - s) * e, s), Rect2(DISC.position + e * 128.0, Vector2(128, 128)), col)
	bar(c, Rect2(r.position.x + q, r.position.y, r.size.x - q * 2.0, r.size.y), col)
	for x: float in [r.position.x, r.end.x - q]: bar(c, Rect2(x, r.position.y + q, q, r.size.y - q * 2.0), col)

## عارضة طرفها ناعم حتى لو ملفوفة (حتة من نص الدايرة)
static func strut(c: CanvasItem, r: Rect2, col: Color) -> void: c.draw_texture_rect_region(atlas(), r, Rect2(DISC.position + Vector2(116, 0), Vector2(24, 256)), col)

func _init(t: String, ic: String, d: float) -> void:
	text = t; icon_name = ic; base = d
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(d, d)
	size = custom_minimum_size
	toggled.connect(func(_on: bool) -> void: _dirty())
	visibility_changed.connect(_dirty)
	item_rect_changed.connect(_dirty)

func lit() -> bool: return held or (toggle_mode and button_pressed)
func _dirty() -> void: if skin: skin.queue_redraw()
