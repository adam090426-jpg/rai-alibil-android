class_name Haptic
extends RefCounted
## هزّة التلفون الخفيفة. بتتقفل من الإعدادات (GraphicsSettings.buzz). محتاجة permissions/vibrate في export_presets.cfg

static var count := 0                 # للاختبار

static func tap() -> void: _go(18, 0.45)
static func done() -> void: _go(45, 0.7)

static func shot() -> void: _go(22, 0.8)       # طلقة (actors/gunfight.gd)
static func turn() -> void: _go(70, 0.8)      # لفّة قريبة (ui/nav_guide.gd)

static func _go(ms: int, k: float) -> void:
	if not GraphicsSettings.buzz or not Quality.mobile(): return
	count += 1
	Input.vibrate_handheld(ms, k)
