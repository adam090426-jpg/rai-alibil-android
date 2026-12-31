class_name BtnSkin
extends Control
## بيرسم كل الأزرار الدايرية في طبقة واحدة: الدواير والأيقونات من صورة واحدة (أمر رسم واحد)، وبعدها الكلام.
## بيترسم من جديد لما زرار يتغيّر بس. الألوان من نوع الزرار (RoundBtn.LOOKS).

var font: Font
var list: Array[RoundBtn] = []

func _init(f: Font) -> void:
	font = f
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func add(b: RoundBtn) -> void: b.skin = self; list.append(b); queue_redraw()

func _draw() -> void:
	var o := global_position
	var words := {}                                  # مقاس الخط ← الأزرار، عشان كل مقاس يترسم مع بعض
	for b in list:
		if not b.is_visible_in_tree(): continue
		var d := b.size.x
		var at := b.global_position - o
		var cap := b.caption and b.text != ""
		var look: Array = RoundBtn.LOOKS["lit" if b.lit() else b.kind]
		if b.bars > 0: _pedal(b, at + b.size * 0.5, look, words); continue
		RoundBtn.disc(self, at + b.size * 0.5, d * 0.5, look[0], look[1])
		RoundBtn.icon(self, b.icon_name, at + Vector2(d * 0.5, d * (0.39 if cap else 0.5)), d * (0.47 if cap else 0.56), look[2])
		if not cap: continue
		var fs := 20 if d > 120.0 else 18
		while fs > 12 and font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > d * 0.76: fs -= 1
		_word(words, fs, at + Vector2(d * 0.06, d * 0.79), d * 0.88, b.text, look[2])
	for fs: int in words:
		for w: Array in words[fs]: draw_string(font, w[0], w[2], HORIZONTAL_ALIGNMENT_CENTER, w[1], fs, w[3])

func _word(words: Dictionary, fs: int, at: Vector2, w: float, t: String, col: Color) -> void:
	if not words.has(fs): words[fs] = []
	words[fs].append([at, w, t, col])

## الدواسة زي الرسمة (car.jpg): إطار دهبي وحرف غامق تحت، وخطوط، والكلام. المضغوطة بتنزل وبتولّع
func _pedal(b: RoundBtn, c: Vector2, look: Array, words: Dictionary) -> void:
	var k := b.size.x / b.base
	var on := b.lit()
	if on: c.y += 4.0 * k
	var r := Rect2(c - b.slab * k * 0.5, b.slab * k)
	RoundBtn.plate(self, Rect2(r.position - Vector2(3, 3), r.size + Vector2(6, 8.0 if on else 12.0)), 19.0 * k, UiKit.DEEP)
	RoundBtn.plate(self, r, 16.0 * k, look[1] if on else UiKit.FILL)
	RoundBtn.plate(self, r.grow(-4.0), 12.0 * k, look[0])
	var y := c.y - (b.bars * 16.0 + 25.0) * 0.5 * k
	var w := (r.size.x - 8.0) * 0.62
	for i in b.bars: RoundBtn.pill(self, Rect2(c.x - w * 0.5, y + i * 16.0 * k, w, 9.0 * k), UiKit.INK if on else UiKit.SAND)
	_word(words, 20, Vector2(r.position.x, y + (b.bars * 16.0 + 19.0) * k), r.size.x, b.text, look[2] if on else UiKit.SAND)
