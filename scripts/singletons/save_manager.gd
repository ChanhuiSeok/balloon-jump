extends Node

# Persists progress to user://save.json.
# On startup: loads save (if any) and syncs into Globals.
# Game code calls save_data() after meaningful events (stage advance, death, etc).

const SAVE_PATH := "user://save.json"

var data: Dictionary = _default_data()


func _ready() -> void:
	if has_save():
		load_data()
		Globals.current_stage_index = int(data.get("current_stage_index", 0))


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_data() -> bool:
	# Pull live values from Globals before writing.
	data["current_stage_index"] = Globals.current_stage_index
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Save failed: cannot open %s" % SAVE_PATH)
		return false
	file.store_string(JSON.stringify(data))
	return true


func load_data() -> bool:
	if not has_save():
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var text := file.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("Save file invalid; ignoring")
		return false
	data = _default_data()
	for k in (parsed as Dictionary):
		data[k] = parsed[k]
	return true


func reset() -> void:
	data = _default_data()
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func increment_total_deaths() -> void:
	data["total_deaths"] = int(data.get("total_deaths", 0)) + 1


func get_total_deaths() -> int:
	return int(data.get("total_deaths", 0))


func _default_data() -> Dictionary:
	return {
		"current_stage_index": 0,
		"total_deaths": 0,
	}
