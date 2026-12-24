class_name LifeClock
extends RefCounted
## مواعيد الحياة: كلها دالة في WorldClock (الساعة والشهر) وأرقام ثابتة، فالنوم والحفظ بيشتغلو طوالي.
## المواعيد اختيارنا (ما في مصدر ليها في أبو جبيهة): مكتوبة في docs/PROGRESS.md

enum {PEN, GRAZE, REST, NIGHT}         # الحيوانات: في المراح، سارحة، مقيّلة، راقدة جنب النار

static var _m := -1.0
static var _half := 6.0

## نص طول النهار بالساعات (من الشروق لنص النهار) حسب الشهر
static func _half_day() -> float:
	var m: float = WorldClock.month
	if absf(m - _m) > 0.02:
		_m = m
		var decl := deg_to_rad(-23.44) * cos(TAU * (m / 12.0 + 10.0 / 365.0))
		var lat: float = WorldClock.LAT
		_half = acos((-0.0145 - sin(lat) * sin(decl)) / (cos(lat) * cos(decl))) * 12.0 / PI
	return _half
static func sunrise() -> float: return WorldClock.NOON - _half_day()
static func sunset() -> float: return WorldClock.NOON + _half_day()

## الوقت المستمر (للقفزات: النوم والتحميل)
static func now() -> float: return WorldClock.day * 24.0 + WorldClock.hour

static func h01(a: int, b := 0) -> float: return float(hash(a * 7919 + b * 104729 + 31) % 10007) / 10007.0

## k من 0 لـ 1 لكل حيوان، عشان ما يقومو كلهم في لحظة واحدة
static func herd_phase(k: float) -> int:
	var h: float = WorldClock.hour
	var up := sunrise() - 0.3 + 0.3 * k
	if h < up or h >= sunset() - 0.9 + 0.3 * k: return NIGHT
	# الخريف: ما بتسرح إلا الندى ينشف
	if h < up + (2.0 if WorldClock.season == WorldClock.KHARIF else 0.2): return PEN
	if h < 11.2 + 0.4 * k: return GRAZE
	if h < 14.5 + 0.4 * k: return REST
	if h < 15.8 + 0.4 * k: return PEN
	return GRAZE

static func dawn_prayer() -> bool: return WorldClock.hour > sunrise() - 1.4 and WorldClock.hour < sunrise() + 0.1
static func evening_prayers() -> bool: return WorldClock.hour > sunset() - 0.1 and WorldClock.hour < sunset() + 2.2

## القطوعات: المدينة مربعات 400 م، وكل 3 ساعات كل مربع ممكن يقطع براهو
static func power(x: float, z: float) -> bool:
	var slot := int(now() / 3.0)
	return h01(floori(x / 400.0) * 911 + floori(z / 400.0) * 37, slot) > 0.3
