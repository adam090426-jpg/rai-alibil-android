class_name UpdateCheck
extends Node
## لمن اللعبة تفتح: بنسأل GitHub عن آخر Release في ريبو الـ APK.
## لو في نسخة أحدث فيها ملف APK، بنرسل update_found ← الشاشة الأولى بتوري زرار «في نسخة جديدة — نزّل».
## معلومات النسخة دي في data/build_info.json (الـ workflow بيكتبه في كل بناء).
## ملاحظة: لو الريبو Private، الـ API بيرجّع 404 وما بيظهر أي زرار (من غير أخطاء).

signal update_found(url: String, tag: String)

var info := {}

func _ready() -> void:
	info = read_info()
	var repo := str(info.get("repo", ""))
	if repo == "" or OS.has_feature("web"):
		return
	var http := HTTPRequest.new()
	http.timeout = 12.0
	add_child(http)
	http.request_completed.connect(_on_done.bind(http))
	var err := http.request("https://api.github.com/repos/%s/releases?per_page=5" % repo,
		["User-Agent: rai-alibil-game", "Accept: application/vnd.github+json"])
	if err != OK:
		http.queue_free()

static func read_info() -> Dictionary:
	var f := FileAccess.open("res://data/build_info.json", FileAccess.READ)
	if f == null:
		return {}
	var j = JSON.parse_string(f.get_as_text())
	return j if typeof(j) == TYPE_DICTIONARY else {}

## اسم النسخة للعرض في الشاشة الأولى
static func version_text() -> String:
	var i := read_info()
	return "نسخة %s" % str(i.get("version_name", "dev"))

func _on_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var list = JSON.parse_string(body.get_string_from_utf8())
	if typeof(list) != TYPE_ARRAY:
		return
	var mine_tag := str(info.get("tag", ""))
	var built := str(info.get("built_at", ""))
	for r in list:
		if typeof(r) != TYPE_DICTIONARY or r.get("draft", false):
			continue
		# أحدث Release (الـ API بيرتّبهم من الأحدث) — لازم يكون فيه APK جاهز
		var has_apk := false
		for a in r.get("assets", []):
			if str(a.get("name", "")).ends_with(".apk"):
				has_apk = true
		if not has_apk:
			continue
		var tag := str(r.get("tag_name", ""))
		var published := str(r.get("published_at", ""))   # ISO بتوقيت UTC ← المقارنة كنص بتنفع
		if tag != mine_tag and published > built:
			update_found.emit(str(r.get("html_url", "")), tag)
		return
