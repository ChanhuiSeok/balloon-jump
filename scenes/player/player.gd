extends CharacterBody2D
class_name Player

# Tight platformer feel: variable jump, coyote time, jump buffer,
# acceleration/deceleration curves, snappier fall gravity, squash & stretch.
# Tune in the inspector — these defaults are a reasonable starting point.

@export_group("Run")
@export var max_run_speed: float = 140.0
@export var ground_accel: float = 1200.0
@export var ground_decel: float = 1500.0
@export var air_accel: float = 700.0
@export var air_decel: float = 400.0

@export_group("Jump")
@export var jump_velocity: float = -300.0
@export var jump_cut_multiplier: float = 0.45
@export var gravity: float = 900.0
@export var fall_gravity_mult: float = 1.4
@export var max_fall_speed: float = 480.0

@export_group("Forgiveness")
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.10

@export_group("Balloon Flight")
@export var flight_duration: float = 3.0
@export var flight_gravity: float = 220.0
@export var flight_max_fall_speed: float = 90.0
@export var flight_lift_velocity: float = -160.0
@export var flight_lift_accel: float = 700.0
@export var flight_blink_threshold: float = 1.0
@export var flight_blink_rate: float = 9.0

# Source sprites are "south-west" view, naturally facing left.
# Flip horizontally when moving right.
const _SPRITE_FACES_LEFT: bool = true
const BULLET_SCENE := preload("res://scenes/projectiles/bullet.tscn")
const JUMP_DUST_SCENE := preload("res://scenes/effects/jump_dust.tscn")
const ATTACK_FIRE_FRAME: int = 4
const FEET_OFFSET_Y: float = 14.0  # half of 28-tall collision rectangle

var _coyote_timer: float = 0.0
var _buffer_timer: float = 0.0
var _was_on_floor: bool = false
var _is_jumping: bool = false
var _facing: int = -1
var _dead: bool = false
var _squash_tween: Tween
var _attacking: bool = false
var _bullet_fired: bool = false
var _celebrating: bool = false
var _flight_timer: float = 0.0
var _flight_total: float = 0.0
var _normal_visual_pos: Vector2 = Vector2.ZERO
var _pre_move_velocity_y: float = 0.0
const _FLIGHT_VISUAL_OFFSET_Y: float = -19.0

@onready var visual: AnimatedSprite2D = $Visual
@onready var _base_scale: Vector2 = visual.scale

signal died
signal landed(fall_speed: float)
signal flight_started(duration: float)
signal flight_ended
signal flight_tick(remaining: float, total: float)


func _ready() -> void:
	add_to_group("player")
	if visual != null:
		_normal_visual_pos = visual.position
		visual.animation_finished.connect(_on_anim_finished)
		visual.frame_changed.connect(_on_visual_frame_changed)


func _physics_process(delta: float) -> void:
	if _dead:
		velocity = Vector2.ZERO
		return

	if _celebrating:
		_do_celebration(delta)
		return

	if _flight_timer > 0.0:
		_do_flight(delta)
		return

	var on_floor := is_on_floor()

	if on_floor:
		_coyote_timer = coyote_time
		if not _was_on_floor:
			_on_landed()
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	_buffer_timer = maxf(0.0, _buffer_timer - delta)

	if not _attacking and Input.is_action_just_pressed("attack"):
		_start_attack()

	if Input.is_action_just_pressed("jump"):
		_buffer_timer = jump_buffer_time

	if not on_floor:
		var g := gravity
		if velocity.y > 0.0:
			g *= fall_gravity_mult
		velocity.y = minf(velocity.y + g * delta, max_fall_speed)

	if _buffer_timer > 0.0 and _coyote_timer > 0.0 and not _attacking:
		_do_jump()

	if _is_jumping and not Input.is_action_pressed("jump") and velocity.y < 0.0:
		velocity.y *= jump_cut_multiplier
		_is_jumping = false

	# S.6 — air-attack: only freeze horizontal control when attacking on the
	# ground. In-air attacks keep their momentum so the player can shoot while
	# hopping over a mushroom.
	var dir := 0.0 if (_attacking and on_floor) else Input.get_axis("move_left", "move_right")
	var accel := ground_accel if on_floor else air_accel
	var decel := ground_decel if on_floor else air_decel
	if absf(dir) > 0.01:
		velocity.x = move_toward(velocity.x, dir * max_run_speed, accel * delta)
		_facing = int(signf(dir))
	else:
		velocity.x = move_toward(velocity.x, 0.0, decel * delta)

	_was_on_floor = on_floor
	_pre_move_velocity_y = velocity.y
	move_and_slide()

	_update_facing()
	_update_animation(on_floor)


func _do_jump() -> void:
	velocity.y = jump_velocity
	_is_jumping = true
	_coyote_timer = 0.0
	_buffer_timer = 0.0
	_squash(Vector2(0.85, 1.15), 0.16)
	AudioManager.play_jump()
	_spawn_effect(JUMP_DUST_SCENE, Vector2(0.0, FEET_OFFSET_Y))


func _on_landed() -> void:
	var fall_speed: float = maxf(0.0, _pre_move_velocity_y)
	landed.emit(fall_speed)
	_is_jumping = false
	_squash(Vector2(1.15, 0.85), 0.12)


func _spawn_effect(scene: PackedScene, local_offset: Vector2) -> void:
	if scene == null:
		return
	var fx := scene.instantiate() as Node2D
	if fx == null:
		return
	fx.global_position = global_position + local_offset
	var parent := get_parent()
	if parent != null:
		parent.add_child(fx)


func _squash(target: Vector2, duration: float) -> void:
	if visual == null:
		return
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	visual.scale = target * _base_scale
	_squash_tween = create_tween()
	_squash_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(visual, "scale", _base_scale, duration)


func _update_facing() -> void:
	if visual == null:
		return
	# Sprite faces left natively; flip_h = true when facing right.
	if _facing > 0:
		visual.flip_h = _SPRITE_FACES_LEFT
	elif _facing < 0:
		visual.flip_h = not _SPRITE_FACES_LEFT


func _update_animation(on_floor: bool) -> void:
	if visual == null:
		return
	if _attacking:
		return
	var target_anim: StringName
	if not on_floor:
		target_anim = &"jump"
	elif absf(velocity.x) > 8.0:
		target_anim = &"walk"
	else:
		target_anim = &"idle"
	if visual.animation != target_anim:
		visual.play(target_anim)


func respawn_at(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	_is_jumping = false
	_dead = false
	_celebrating = false
	_attacking = false
	if _flight_timer > 0.0:
		_end_flight()


func is_flying() -> bool:
	return _flight_timer > 0.0


func start_flight(duration: float = -1.0) -> void:
	if _dead:
		return
	var dur := duration if duration > 0.0 else flight_duration
	_flight_timer = dur
	_flight_total = dur
	_attacking = false
	_is_jumping = false
	if velocity.y > 0.0:
		velocity.y = 0.0
	if visual != null:
		visual.position = Vector2(_normal_visual_pos.x, _FLIGHT_VISUAL_OFFSET_Y)
		if visual.animation != &"flight":
			visual.play(&"flight")
	flight_started.emit(dur)
	flight_tick.emit(_flight_timer, _flight_total)


func _end_flight() -> void:
	_flight_timer = 0.0
	_flight_total = 0.0
	if visual != null:
		visual.position = _normal_visual_pos
		visual.modulate.a = 1.0
	flight_ended.emit()


func _do_flight(delta: float) -> void:
	_flight_timer = maxf(0.0, _flight_timer - delta)
	flight_tick.emit(_flight_timer, _flight_total)

	if Input.is_action_pressed("jump"):
		velocity.y = move_toward(velocity.y, flight_lift_velocity, flight_lift_accel * delta)
	else:
		velocity.y = minf(velocity.y + flight_gravity * delta, flight_max_fall_speed)

	var dir := Input.get_axis("move_left", "move_right")
	if absf(dir) > 0.01:
		velocity.x = move_toward(velocity.x, dir * max_run_speed, air_accel * delta)
		_facing = int(signf(dir))
	else:
		velocity.x = move_toward(velocity.x, 0.0, air_decel * delta)

	move_and_slide()
	_update_facing()

	if visual != null:
		if visual.animation != &"flight":
			visual.play(&"flight")
		if _flight_timer < flight_blink_threshold:
			var t := Time.get_ticks_msec() / 1000.0
			var phase := sin(t * TAU * flight_blink_rate)
			visual.modulate.a = 0.45 if phase > 0.0 else 1.0
		else:
			visual.modulate.a = 1.0

	if _flight_timer <= 0.0:
		_end_flight()


func die() -> void:
	if _dead:
		return
	_dead = true
	velocity = Vector2.ZERO
	died.emit()


func is_dead() -> bool:
	return _dead


func get_facing() -> int:
	return _facing


func celebrate() -> void:
	_celebrating = true
	_attacking = false


func end_celebrate() -> void:
	_celebrating = false


func _do_celebration(delta: float) -> void:
	var on_floor := is_on_floor()
	if not on_floor:
		var g := gravity
		if velocity.y > 0.0:
			g *= fall_gravity_mult
		velocity.y = minf(velocity.y + g * delta, max_fall_speed)
	velocity.x = move_toward(velocity.x, 0.0, ground_decel * delta)
	if on_floor and velocity.y >= 0.0:
		velocity.y = jump_velocity
		_squash(Vector2(0.85, 1.15), 0.16)
		AudioManager.play_jump()
	move_and_slide()
	if visual != null:
		var anim: StringName = &"jump" if not is_on_floor() else &"idle"
		if visual.animation != anim:
			visual.play(anim)


func _start_attack() -> void:
	_attacking = true
	_bullet_fired = false
	if is_on_floor():
		velocity.x = 0.0
	if visual != null:
		visual.play(&"attack")


func _on_anim_finished() -> void:
	if visual != null and visual.animation == &"attack":
		_attacking = false


func _on_visual_frame_changed() -> void:
	if not _attacking or _bullet_fired or visual == null:
		return
	if visual.animation == &"attack" and visual.frame >= ATTACK_FIRE_FRAME:
		_fire_bullet()
		_bullet_fired = true


func _fire_bullet() -> void:
	var dir := _facing if _facing != 0 else 1
	var b: Bullet = BULLET_SCENE.instantiate()
	b.setup(dir)
	b.global_position = global_position + Vector2(float(dir) * 12.0, 1.0)
	get_parent().add_child(b)
	AudioManager.play_shoot()
