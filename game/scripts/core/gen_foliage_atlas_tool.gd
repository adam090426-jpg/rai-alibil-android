# godot --headless --path game --script res://scripts/core/gen_foliage_atlas_tool.gd
extends SceneTree
func _init() -> void:
	FoliageAtlas.save_png()
	quit()
