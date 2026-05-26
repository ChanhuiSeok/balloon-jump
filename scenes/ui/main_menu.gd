extends Control

# Animated title screen.
# - Sky sprite is oversized vs the viewport so we can gently sway it on both
#   axes without ever exposing an edge. sky.png is a hand-painted non-tiling
#   image, so any seam-based scroll shows a visible discontinuity.
# - A demo character loops through idle / walk / jump / attack with random
#   action picks so the title screen showcases all the player's animations.

const DEMO_LEFT_X: float = -70.0
const DEMO_RIGHT_X: float = 70.0
const SKY_BASE: Vector2 = Vector2(-60.0, -50.0)
const SKY_SWAY_X: float = 28.0
const SKY_SWAY_Y: float = 22.0

@onready var start_button: Button = $UI/VBox/StartButton
@onready var continue_button: Button = $UI/VBox/ContinueButton
@onready var quit_button: Button = $UI/VBox/QuitButton
@onready var save_label: Label = $UI/SaveInfo
@onready var title_label: Label = $UI/TitleGroup/TitleLabel
@onready var demo_char: AnimatedSprite2D = $Demo/Character
@onready var sky: Sprite2D = $SkyRoot/Sky

var _title_tween: Tween
var _sky_t: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	start_button.pressed.connect(_on_start)
	continue_button.pressed.connect(_on_continue)
	quit_button.pressed.connect(_on_quit)
	_refresh_save_state()
	_start_title_bob()
	_start_demo_cycle()
	start_button.grab_focus()


func _process(delta: float) -> void:
	# Slow, edge-safe sway. Bound to integer pixels so the result snaps to the
	# pixel grid and doesn't shimmer.
	_sky_t += delta
	if sky != null:
		var dx := sin(_sky_t * 0.35) * SKY_SWAY_X
		var dy := sin(_sky_t * 0.22 + 1.2) * SKY_SWAY_Y
		sky.position = Vector2(roundi(SKY_BASE.x + dx), roundi(SKY_BASE.y + dy))


func _start_title_bob() -> void:
	if title_label == null:
		return
	var base := title_label.position
	_title_tween = create_tween().set_loops()
	_title_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_title_tween.tween_property(title_label, "position:y", base.y - 4.0, 1.4)
	_title_tween.tween_property(title_label, "position:y", base.y + 4.0, 1.4)


func _start_demo_cycle() -> void:
	if demo_char == null:
		return
	demo_char.play(&"idle")
	demo_char.position.x = 0.0
	_demo_loop()


func _demo_loop() -> void:
	if demo_char == null or not is_inside_tree():
		return
	await _demo_idle(_rng.randf_range(0.8, 1.6))
	if not is_inside_tree(): return
	await _pick_next_action()
	if not is_inside_tree(): return
	_demo_loop()


func _pick_next_action() -> void:
	# Weighted random pick: walk slightly favored, then jump, then attack.
	var roll := _rng.randf()
	if roll < 0.40:
		var target: float = DEMO_RIGHT_X if demo_char.position.x < 0.0 else DEMO_LEFT_X
		var dir: int = 1 if target > demo_char.position.x else -1
		await _demo_walk(target, dir)
	elif roll < 0.70:
		await _demo_jump()
	else:
		await _demo_attack()


func _demo_idle(duration: float) -> void:
	demo_char.play(&"idle")
	await get_tree().create_timer(duration).timeout


func _demo_walk(target_x: float, dir: int) -> void:
	demo_char.flip_h = (dir > 0)  # sprite faces left natively
	demo_char.play(&"walk")
	var dist := absf(target_x - demo_char.position.x)
	var dur: float = clampf(dist / 70.0, 0.4, 2.0)
	var t := create_tween()
	t.set_trans(Tween.TRANS_LINEAR)
	t.tween_property(demo_char, "position:x", target_x, dur)
	await t.finished


func _demo_jump() -> void:
	demo_char.play(&"jump")
	var base_y := demo_char.position.y
	var t := create_tween()
	t.set_trans(Tween.TRANS_QUAD)
	t.set_ease(Tween.EASE_OUT)
	t.tween_property(demo_char, "position:y", base_y - 42.0, 0.34)
	t.set_ease(Tween.EASE_IN)
	t.tween_property(demo_char, "position:y", base_y, 0.34)
	await t.finished
	demo_char.play(&"idle")


func _demo_attack() -> void:
	demo_char.play(&"attack")
	await demo_char.animation_finished
	demo_char.play(&"idle")


func _refresh_save_state() -> void:
	var has_save := SaveManager.has_save()
	continue_button.disabled = not has_save
	if has_save:
		save_label.text = "SAVE  STAGE %d   DEATHS %d" % [
			int(SaveManager.data.get("current_stage_index", 0)) + 1,
			SaveManager.get_total_deaths(),
		]
	else:
		save_label.text = "NO SAVE DATA"


func _on_start() -> void:
	SaveManager.reset()
	Globals.reset_stages()
	SaveManager.save_data()
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _on_continue() -> void:
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _on_quit() -> void:
	get_tree().quit()
