extends Node
## godot --headless --path game res://scripts/core/load_probe.tscn   كم ملي ثانية بتاخد كل خطوة في تحميل بيانات العالم
func _ready() -> void:
	var t := Time.get_ticks_msec()
	var f := FileAccess.open("res://data/world.json", FileAccess.READ)
	var txt := f.get_as_text()
	var d: Variant = JSON.parse_string(txt)
	print("json parse %d ms (%d KB, ok %s)" % [Time.get_ticks_msec() - t, txt.length() / 1024, d is Dictionary])
	for step: String in ["load_data", "_build_roads", "_build_khors", "_build_nav"]:
		t = Time.get_ticks_msec()
		WorldData.call(step)
		print("%s %d ms" % [step, Time.get_ticks_msec() - t])
	t = Time.get_ticks_msec()
	WorldData._hash_rects(); print("  of which hash_rects %d ms" % (Time.get_ticks_msec() - t))
	print("memory %.0f MB" % (OS.get_static_memory_usage() / 1048576.0))
	get_tree().quit()
