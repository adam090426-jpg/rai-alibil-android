class_name BtnSkin
extends Control
## بيرسم كل الأزرار الدايرية في طبقة واحدة: الدواير والأيقونات من صورة واحدة (أمر رسم واحد)، وبعدها الكلام.
## بيترسم من جديد لما زرار يتغيّر بس.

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
		var on := b.lit()
		var cap := b.caption and b.text != ""
		RoundBtn.disc(self, at + b.size * 0.5, d * 0.5, Color(UiKit.GOLD, 0.9) if on else Color(0.07, 0.045, 0.03, 0.46), Color(1, 0.96, 0.86, 0.95 if on else 0.46))
		RoundBtn.icon(self, b.icon_name, at + Vector2(d * 0.5, d * (0.40 if cap else 0.5)), d * (0.50 if cap else 0.54), UiKit.INK if on else Color(1, 0.97, 0.9, 0.96))
		if not cap: continue
		var fs := 20 if d > 135.0 else 18
		while fs > 12 and font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > d * 0.80: fs -= 2
		if not words.has(fs): words[fs] = []
		words[fs].append([at, d, b.text, on])
	for fs: int in words:
		for w: Array in words[fs]: draw_string(font, w[0] + Vector2(w[1] * 0.06, w[1] * 0.80), w[2], HORIZONTAL_ALIGNMENT_CENTER, w[1] * 0.88, fs, UiKit.INK if w[3] else Color(1, 0.97, 0.9, 0.96))
