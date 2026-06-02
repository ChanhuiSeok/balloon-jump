extends Node

# Global game state. Populated as the game progresses through chapters/stages.
# Autoloaded as "Globals".

const STAGE_PATHS: Array[String] = [
	"res://scenes/stages/chapter1/chapter_1.tscn",
]

# World pixels per in-game "meter" — used by both the HUD altitude meter
# and the milestone band placement so both stay in sync.
const PX_PER_METER: float = 20.0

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


# Short engine-wide time freeze to punch up impacts (hits, deaths, pickups).
# Uses an unscaled timer so it returns to normal speed reliably.
func hit_stop(seconds: float = 0.06) -> void:
	if seconds <= 0.0:
		return
	Engine.time_scale = 0.05
	# create_timer(time, process_always, process_in_physics, ignore_time_scale)
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0
