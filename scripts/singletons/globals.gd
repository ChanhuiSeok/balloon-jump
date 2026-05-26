extends Node

# Global game state. Populated as the game progresses through chapters/stages.
# Autoloaded as "Globals".

const STAGE_PATHS: Array[String] = [
	"res://scenes/stages/chapter1/chapter_1.tscn",
]

var current_stage_index: int = 0


func has_next_stage() -> bool:
	return current_stage_index + 1 < STAGE_PATHS.size()


func advance_stage() -> void:
	if has_next_stage():
		current_stage_index += 1


func reset_stages() -> void:
	current_stage_index = 0


func get_current_stage_path() -> String:
	var idx := clampi(current_stage_index, 0, STAGE_PATHS.size() - 1)
	return STAGE_PATHS[idx]
