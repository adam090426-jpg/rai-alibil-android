class_name PhoneMeter
extends Node
## «قيس التلفون»: دقيقة لعب عادية، وبعدها سطر واحد فيهو الفريمات والوقفات والدقة والحرارة. بيتنسخ براهو عشان ترسلو.
## الأرقام بتفضل في التلفون: ما في حاجة بتترسل من اللعبة. القوائم والخريطة ما داخلة في القياس.

const LONG := 60.0
const HITCH := 0.1                    # فريم أطول من كدا = وقفة بتتحس
const HEAT := ["عادية", "دافي شوية", "سخن شوية", "سخن", "سخن شديد", "سخن شديد", "سخن شديد"]

var main: Node
var on := false
var t := 0.0
var line := ""
var _dts := PackedFloat32Array()
var _heat0 := -1

func _init(m: Node) -> void: main = m

func start() -> void:
	on = true; t = 0.0; _dts.clear()
	_heat0 = heat()
	main.hud.settings.close()
	main.hud._say("القياس بدا: العب دقيقة عادي", "", "clock")

func _process(dt: float) -> void: feed(dt)

func feed(dt: float) -> void:
	if not on or not WorldClock.running or dt > 2.0: return            # قائمة مفتوحة، أو رجع من الخلفية
	t += dt
	if t > 1.0: _dts.append(dt)                                        # أول ثانية: القائمة لسه بتتقفل
	if t >= LONG: finish()

func finish() -> void:
	on = false
	line = text(_dts, _heat0, heat())
	main.hud.settings.last_measure = line
	DisplayServer.clipboard_set(line)
	main.hud._say("القياس خلص واتنسخ. الصقو في رسالة، أو شوفو في الإعدادات")
	print("meter: ", line)

## المتوسط، وأبطأ 1% من الفريمات، والوقفات
static func stats(d: PackedFloat32Array) -> Dictionary:
	if d.is_empty(): return {"avg": 0.0, "low": 0.0, "hitches": 0, "worst": 0.0}
	var s := d.duplicate(); s.sort()
	var sum := 0.0
	var hitches := 0
	for x in s: sum += x; if x > HITCH: hitches += 1
	var n := maxi(1, s.size() / 100)
	var slow := 0.0
	for i in n: slow += s[s.size() - 1 - i]
	return {"avg": s.size() / sum, "low": n / slow, "hitches": hitches, "worst": s[s.size() - 1]}

func text(d: PackedFloat32Array, h0: int, h1: int) -> String:
	var s := stats(d)
	var p: Array[String] = ["قياس %s" % UpdateCheck.version_text()]
	if GraphicsSettings.model != "" and GraphicsSettings.model != "GenericDevice": p.append(GraphicsSettings.model)
	if GraphicsSettings.ram_text() != "": p.append("رام %s جيجا" % GraphicsSettings.ram_text())
	var goal := GraphicsSettings.target_fps()
	p.append("المستوى %s%s" % [Quality.NAMES[Quality.tier], ", الهدف %d" % goal if goal > 0 else ""])
	p.append("المتوسط %d فريم" % roundi(s["avg"]))
	p.append("أبطأ لحظات %d" % roundi(s["low"]))
	p.append("الوقفات %d%s" % [s["hitches"], " أطولها %.1f ث" % s["worst"] if s["hitches"] > 0 else ""])
	p.append("الدقة %d" % roundi(minf(main.lines, main._screen_lines())))
	if h1 >= 0: p.append("الحرارة %s" % HEAT[mini(h1, 6)] if h0 == h1 or h0 < 0 else "الحرارة من %s لـ %s" % [HEAT[mini(h0, 6)], HEAT[mini(h1, 6)]])
	p.append(WorldData.place_name(main.player.pos.x, main.player.pos.z))
	return " • ".join(p)

## حالة الحرارة من أندرويد (0 عادي … 6)، أو −1 لو ما معروفة: قبل أندرويد 10، أو كمبيوتر
static func heat() -> int:
	if DebugShot.args.has("heat"): return int(DebugShot.args["heat"])      # تلفون سخن مزيّف: --heat=2 --adapt
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"): return -1
	if int(OS.get_version().get_slice(".", 0)) < 10: return -1
	var rt: Object = Engine.get_singleton("AndroidRuntime")
	var ctx: Variant = rt.call("getApplicationContext")
	if ctx == null: return -1
	var pm: Variant = ctx.call("getSystemService", "power")
	if pm == null: return -1
	var v: Variant = pm.call("getCurrentThermalStatus")
	return int(v) if v is int else -1
