class_name FolkModel
extends YoungManModel
## مجسم شخصية من فريق أهلك (Blender: art/characters/mother_amna و brother_bashir، scripts/07 ثم 08). صورة واحدة 1024 ومجسم خفيف لكل واحد.
## القاعد (الأم) بيلفّ راسو بس، والواقف بيلفّ كلو (folk.gd).

const GLBS := {
	"amna": "res://assets/characters/mother_amna/Amna_Game.glb",
	"bashir": "res://assets/characters/brother_bashir/Bashir_Game.glb",
}
var kind := ""
var sits := false
var look: LookPose

func _init(k: String) -> void:
	kind = k
	super()

func _is_hero() -> bool: return false
func _path() -> String: return GLBS[kind]
func _cloth_uv() -> Rect2: return Rect2(0.5, 0.0, 0.5, 0.712) if kind == "bashir" else super()      # العراقي بس (الحرامية: bandit.gd)

func _setup() -> void:
	sits = not ap.has_animation("Walk")
	for a: String in ap.get_animation_list(): if a != "Salam": ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_play("Idle", 0.0)
	if sits: look = LookPose.new(); skel.add_child(look)

## بيتكلم مع اللاعب
func talk(on: bool) -> void:
	if not ap.has_animation("Talk"): return
	if on: _play("Talk", 0.45)
	elif cur == "Talk": _play("Idle", 0.6)

func animate(dt: float, speed: float, air := false, ride := false, gait := 0.0, phase := 0.0) -> void:
	if cur == "Talk": return
	super(dt, speed, air, ride, gait, phase)
