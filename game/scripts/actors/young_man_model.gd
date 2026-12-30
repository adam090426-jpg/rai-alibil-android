class_name YoungManModel
extends ShepherdModel
## الشاب السوداني (art/characters/sudanese_young_man، نسخة اللعبة: scripts/07_game_mesh.py ثم 08_game_glb.js).
## نفس واجهة الراعي بالظبط، فـ player.gd والموتر والجمل ما بيفرقوا بينهم. نسخة واحدة لكل الأجهزة (خفيفة).
## عندو جري حقيقي، ومن غير عصاية.

const GLB := "res://assets/characters/sudanese_young_man/Sudanese_Young_Man_Game.glb"
const WALK_MS := 1.43           # سرعة الأرض اللي الرجل ما بتتزحلق فيها (م/ث)
const RUN_MS := 4.2
const RUN_FROM := 2.6           # من هنا يجري، وتحت RUN_TO يرجع يمشي (فرق صغير عشان ما يتقلّب بيناتهم)
const RUN_TO := 2.1

func _path() -> String: return GLB

func _setup() -> void:
	_ride_anim = "Ride"
	for a: String in ["Idle", "Walk", "Run"]: ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_play("Idle", 0.0)

func _find_staff() -> void: pass
func _cloth_uv() -> Rect2: return Rect2(0.0, 0.0, 0.5, 0.422)         # التيشيرت بس

## يرفع يدو يسلّم (لما تختارو في شاشة البداية)
func greet() -> void: _play("Salam", 0.25)

func animate(dt: float, speed: float, air := false, ride := false, _gait := 0.0, _ride_phase := 0.0) -> void:
	var rate := 1.0
	if ride: _play(_ride_anim, 0.35)
	elif air: _play("Air", 0.15)
	elif speed > (RUN_TO if cur == "Run" else RUN_FROM):
		_play("Run", 0.2)
		rate = clampf(speed / RUN_MS, 0.7, 2.2)
	elif speed > 0.3:
		_play("Walk", 0.2)
		rate = clampf(speed / WALK_MS, 0.6, 1.9)
	elif cur != "Salam" or not ap.is_playing(): _play("Idle", 0.3)
	ap.speed_scale = rate
	_feed(dt, speed, ride or air)
