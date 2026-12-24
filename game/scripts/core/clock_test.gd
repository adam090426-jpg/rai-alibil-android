extends Node
## فحص ساعة العالم: godot --headless --path game res://scripts/core/clock_test.tscn -- --clock
var _fails := 0
func ok(name: String, c: bool, extra := "") -> void:
	if not c: _fails += 1
	print("%s  %s   %s" % ["PASS" if c else "FAIL", name, extra])

func _rise(m: float, from: float, to: float) -> float:
	var up := WorldClock.sun_at(to, m).y > 0.0
	for i in 40:
		var c := (from + to) * 0.5
		if (WorldClock.sun_at(c, m).y > -0.0145) == up: to = c
		else: from = c
	return to

func _ready() -> void:
	var C := WorldClock
	if DebugShot.args.has("salts"):          # نختار بذرة الجو: هبوب ومطرات أول 3 سنين
		for salt in range(71, 95):
			var out := ""
			for y in 3:
				out += " | "
				for e: Array in C.events((y + 1) * 288.0, C.DUSTS, salt, 288.0): out += "d%d h%d, " % [int(fposmod(e[0] / 24.0, 12.0)), int(fposmod(e[0], 24.0))]
			print(salt, out)
		get_tree().quit(); return
	for m: float in [5.7, 11.7, 2.7]:
		var a := _rise(m, 3.0, 9.0); var b := _rise(m, 15.0, 21.0)
		b = 2.0 * C.NOON - a if b > 20.9 else b
		print("month %.1f  sunrise %.2f  sunset %.2f  noon height %.0f deg" % [m, a, 2.0 * C.NOON - a, rad_to_deg(asin(C.sun_at(C.NOON, m).y))])
		ok("sunrise between 5 and 7", a > 5.0 and a < 7.0)
	ok("sun rises in the east", C.sun_at(7.0, 2.7).x > 0.8)
	ok("sun sets in the west", C.sun_at(17.0, 2.7).x < -0.8)
	var mins := 0.0; var h := 0.0
	while h < 24.0: mins += 0.01 / C.rate(h); h += 0.01
	ok("a day is 48 minutes", absf(mins - 48.0) < 0.2, "%.2f" % mins)
	# سنة كاملة
	var n := [0, 0, 0]; var steps := 0; var was := false; var storms := [0, 0, 0]; var wet_h := [0.0, 0.0, 0.0]; var dusts := [0.0, 0.0, 0.0]
	var jump := 0.0; var pg := -1.0
	for i in 12 * 24 * 10:
		C.set_t(i * 0.1)
		n[C.season] += 1
		if C.rain > 0.5 and not was: storms[C.season] += 1
		was = C.rain > 0.5
		wet_h[C.season] += C.wet * 0.1; dusts[C.season] += C.dust * 0.1
		if pg >= 0.0: jump = maxf(jump, absf(C.green - pg))
		pg = C.green; steps += 1
	ok("three equal seasons", n[0] == n[1] and n[1] == n[2], str(n))
	ok("rain falls in kharif", storms[0] >= 3, "storms %s  wet hours %s  dust hours %s" % [storms, wet_h, dusts])
	ok("no rain in winter", storms[1] == 0)
	ok("green changes smoothly", jump < 0.01, "%.4f" % jump)
	C.set_t(24.0 * 12 * 7 + 5.0); var r0: float = C.rain + C.wet + C.clouds
	C.set_t(3.0); C.set_t(24.0 * 12 * 7 + 5.0)
	ok("same time gives the same weather", r0 == C.rain + C.wet + C.clouds)
	C.set_t(20.0); var d: float = C.skip_to(6.0)
	ok("sleep to six", absf(d - 10.0) < 0.001 and absf(C.hour - 6.0) < 0.001 and C.day == 1)
	C.set_t(23.0); ok("night is night", C.is_night() and C.lamps == 1.0)
	C.set_t(12.0); ok("noon is day", C.daylight == 1.0 and C.lamps == 0.0)
	C.new_game(); print("start: %s  %s  green %.2f water %.2f month %.1f" % [C.clock_text(), C.date_text(), C.green, C.water, C.month])
	print("CLOCKTEST DONE  fails=%d" % _fails)
	get_tree().quit(1 if _fails else 0)
