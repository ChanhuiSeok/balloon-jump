extends Node2D

# Game shell:
# - Persistent player + camera + HUD + pause/stage-clear overlays.
# - Loads current stage from Globals.STAGE_PATHS into StageContainer.
# - Wires hazard / checkpoint / goal signals via groups.
# - Tracks per-run death count (from SaveManager.total_deaths).
# - Saves after each significant event.

@export var fall_kill_y: float = 420.0

@onready var player: Player = $Player
@onready var stage_container: Node2D = $StageContainer
@onready var stage_label: Label = $HUD/Root/TopBar/StagePanel/StageLabel
@onready var death_label: Label = $HUD/Root/TopBar/DeathPanel/DeathLabel
@onready var stage_clear: CanvasLayer = $StageClear
@onready var flight_gauge: Control = $HUD/Root/FlightGauge
@onready var flight_bar: ProgressBar = $HUD/Root/FlightGauge/HBox/VBox/Bar

var _respawn_position: Vector2
var _cleared: bool = false
var _current_stage: Node = null


func _ready() -> void:
	player.died.connect(_on_player_died)
	player.flight_started.connect(_on_flight_started)
	player.flight_ended.connect(_on_flight_ended)
	player.flight_tick.connect(_on_flight_tick)
	stage_clear.closed.connect(_on_stage_clear_closed)
	flight_gauge.visible = false
	_load_current_stage()
	_update_death_label()


func _on_flight_started(_duration: float) -> void:
	flight_gauge.visible = true
	flight_bar.value = 1.0
	AudioManager.play_flight_bgm()


func _on_flight_ended() -> void:
	flight_gauge.visible = false
	AudioManager.play_main_bgm()


func _on_flight_tick(remaining: float, total: float) -> void:
	if total <= 0.0:
		flight_bar.value = 0.0
		return
	flight_bar.value = clampf(remaining / total, 0.0, 1.0)


func _load_current_stage() -> void:
	_cleared = false
	if _current_stage:
		_current_stage.queue_free()
		_current_stage = null

	var path := Globals.get_current_stage_path()
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("Stage not found: %s" % path)
		return
	_current_stage = packed.instantiate()
	stage_container.add_child(_current_stage)

	var spawn := _current_stage.get_node_or_null("SpawnPoint") as Node2D
	_respawn_position = spawn.global_position if spawn else Vector2(120, 280)
	player.respawn_at(_respawn_position)

	for h in get_tree().get_nodes_in_group("hazard"):
		if h.has_signal("touched") and not h.touched.is_connected(_on_hazard_touched):
			h.touched.connect(_on_hazard_touched)
	for cp in get_tree().get_nodes_in_group("checkpoint"):
		if cp.has_signal("activated") and not cp.activated.is_connected(_on_checkpoint_activated):
			cp.activated.connect(_on_checkpoint_activated)
	for g in get_tree().get_nodes_in_group("goal"):
		if g.has_signal("reached") and not g.reached.is_connected(_on_goal_reached):
			g.reached.connect(_on_goal_reached)

	_update_stage_label()


func _process(_delta: float) -> void:
	if _cleared or player.is_dead():
		return
	if player.global_position.y > fall_kill_y:
		player.die()


func _on_player_died() -> void:
	SaveManager.increment_total_deaths()
	SaveManager.save_data()
	_update_death_label()
	var tween := create_tween()
	tween.tween_property(player, "modulate:a", 0.0, 0.18)
	tween.tween_interval(0.15)
	tween.tween_callback(func() -> void:
		player.respawn_at(_respawn_position)
		player.modulate.a = 1.0
	)


func _on_hazard_touched(_p: Player) -> void:
	if not _cleared and not player.is_dead():
		player.die()


# Called by chapter_1.gd when it spawns hazards / checkpoints at runtime so the
# game can hook up the same signals as for stage-initial group members.
func register_dynamic_node(node: Node) -> void:
	if node is Area2D:
		if node.has_signal("touched") and not node.touched.is_connected(_on_hazard_touched):
			node.touched.connect(_on_hazard_touched)
		if node.has_signal("activated") and not node.activated.is_connected(_on_checkpoint_activated):
			node.activated.connect(_on_checkpoint_activated)
		if node.has_signal("reached") and not node.reached.is_connected(_on_goal_reached):
			node.reached.connect(_on_goal_reached)
		if node.has_signal("collected") and not node.collected.is_connected(_on_balloon_collected):
			node.collected.connect(_on_balloon_collected)


func _on_balloon_collected(_pickup: Area2D) -> void:
	if _cleared or player == null or player.is_dead():
		return
	AudioManager.play_levelup()
	player.start_flight()


func _on_checkpoint_activated(cp: Node) -> void:
	if cp.has_method("get_respawn_position"):
		_respawn_position = cp.get_respawn_position()


func _on_goal_reached() -> void:
	if _cleared:
		return
	_cleared = true
	var chapter_num := Globals.current_stage_index + 1
	AudioManager.play_champion()
	player.celebrate()
	stage_clear.show_clear("STAGE %02d" % chapter_num, SaveManager.get_total_deaths())


func _on_stage_clear_closed() -> void:
	player.end_celebrate()
	if Globals.has_next_stage():
		Globals.advance_stage()
	else:
		Globals.reset_stages()
	SaveManager.save_data()
	_load_current_stage()


func _update_stage_label() -> void:
	var idx := Globals.current_stage_index + 1
	var total := Globals.STAGE_PATHS.size()
	if total > 1:
		stage_label.text = "STAGE %02d/%02d" % [idx, total]
	else:
		stage_label.text = "STAGE %02d" % idx


func _update_death_label() -> void:
	death_label.text = "DEATHS %04d" % SaveManager.get_total_deaths()
