extends Node2D

# Game shell:
# - Persistent player + camera + HUD + pause/stage-clear overlays.
# - Loads current stage from Globals.STAGE_PATHS into StageContainer.
# - Wires hazard / checkpoint / goal signals via groups.
# - Tracks per-run death count (from SaveManager.total_deaths).
# - Saves after each significant event.

@export var fall_kill_y: float = 420.0

@onready var player: Player = $Player
@onready var camera: CameraJuice = $Player/Camera2D
@onready var stage_container: Node2D = $StageContainer
@onready var stage_label: Label = $HUD/Root/TopBar/StagePanel/StageLabel
@onready var altitude_label: Label = $HUD/Root/TopBar/AltitudePanel/AltitudeLabel
@onready var death_label: Label = $HUD/Root/TopBar/DeathPanel/DeathLabel
@onready var stage_clear: CanvasLayer = $StageClear
@onready var flight_gauge: Control = $HUD/Root/FlightGauge
@onready var flight_bar: ProgressBar = $HUD/Root/FlightGauge/HBox/VBox/Bar

var _respawn_position: Vector2
var _cleared: bool = false
var _current_stage: Node = null
var _altitude_origin_y: float = 0.0
var _last_altitude_m: int = -1


func _ready() -> void:
	player.died.connect(_on_player_died)
	player.flight_started.connect(_on_flight_started)
	player.flight_ended.connect(_on_flight_ended)
	player.flight_tick.connect(_on_flight_tick)
	stage_clear.closed.connect(_on_stage_clear_closed)
	camera.intro_finished.connect(_on_intro_finished)
	flight_gauge.visible = false
	_load_current_stage()
	_update_death_label()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		if Input.is_key_pressed(KEY_SHIFT):
			get_tree().reload_current_scene()
		else:
			respawn_at_last_checkpoint()
		get_viewport().set_input_as_handled()


func respawn_at_last_checkpoint() -> void:
	if _cleared:
		return
	player.respawn_at(_respawn_position)
	player.modulate.a = 1.0


func _shake(amplitude: float, duration: float) -> void:
	if camera != null and camera.has_method("shake"):
		camera.shake(amplitude, duration)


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
	_respawn_position = spawn.global_position if spawn else Vector2(130, 280)
	player.respawn_at(_respawn_position)
	_altitude_origin_y = _respawn_position.y
	_last_altitude_m = -1
	_update_altitude_label()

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
	_start_intro_sweep()


func _start_intro_sweep() -> void:
	if not _current_stage.has_method("get_estimated_summit_y"):
		return
	# Force-spawn all chunks now so the sweep reveals actual platforms instead
	# of empty sky. Normal progressive spawn would only fill in as the player
	# climbs.
	if _current_stage.has_method("spawn_all_chunks"):
		_current_stage.spawn_all_chunks()
	# Use the real goal position when available so the camera ends centered on
	# the flag, not just at a vertical estimate.
	var summit_pos := Vector2(player.global_position.x, _current_stage.get_estimated_summit_y())
	var goal := get_tree().get_first_node_in_group("goal")
	if goal != null:
		summit_pos = (goal as Node2D).global_position
	# Freeze player physics/input during the sweep so jumping mid-intro doesn't
	# send the player offscreen while the camera is panned away. Player will
	# resume falling toward the floor as soon as the sweep ends.
	player.set_physics_process(false)
	camera.play_intro_sweep(summit_pos, player.global_position)


func _on_intro_finished() -> void:
	player.set_physics_process(true)


func _process(_delta: float) -> void:
	if _cleared or player.is_dead():
		return
	_update_altitude_label()
	if player.global_position.y > fall_kill_y:
		player.die()


func _update_altitude_label() -> void:
	# Show the highest altitude reached this stage — falling back doesn't tick
	# the meter down, so the player keeps a visible "best in this run" anchor.
	var diff_px: float = _altitude_origin_y - player.global_position.y
	var m: int = int(maxf(0.0, diff_px / Globals.PX_PER_METER))
	if m <= _last_altitude_m:
		return
	_last_altitude_m = m
	altitude_label.text = "ALT %dm" % m


func _on_player_died() -> void:
	SaveManager.increment_total_deaths()
	SaveManager.save_data()
	_update_death_label()
	_shake(5.0, 0.28)
	Globals.hit_stop(0.05)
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
		if node.has_signal("destroyed") and not node.destroyed.is_connected(_on_mushroom_destroyed):
			node.destroyed.connect(_on_mushroom_destroyed)


func _on_mushroom_destroyed(_mushroom: Area2D) -> void:
	_shake(2.0, 0.14)
	Globals.hit_stop(0.04)


func _on_balloon_collected(_pickup: Area2D) -> void:
	if _cleared or player == null or player.is_dead():
		return
	AudioManager.play_levelup()
	_shake(1.5, 0.14)
	Globals.hit_stop(0.025)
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
	_shake(3.5, 0.4)
	Globals.hit_stop(0.05)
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
