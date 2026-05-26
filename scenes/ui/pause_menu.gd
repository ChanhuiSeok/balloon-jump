extends CanvasLayer

# Pause overlay. Listens for "pause" action globally and toggles itself.
# Stays processing during pause via PROCESS_MODE_ALWAYS.

@onready var resume_button: Button = $Root/Panel/VBox/ResumeButton
@onready var restart_button: Button = $Root/Panel/VBox/RestartButton
@onready var menu_button: Button = $Root/Panel/VBox/MenuButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	resume_button.pressed.connect(_resume)
	restart_button.pressed.connect(_restart_stage)
	menu_button.pressed.connect(_to_main_menu)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible:
			_resume()
		else:
			_open()
		get_viewport().set_input_as_handled()


func _open() -> void:
	visible = true
	get_tree().paused = true


func _resume() -> void:
	visible = false
	get_tree().paused = false


func _restart_stage() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _to_main_menu() -> void:
	get_tree().paused = false
	SaveManager.save_data()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
