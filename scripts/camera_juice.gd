extends Camera2D
class_name CameraJuice

# Production-feel additions for the in-game Camera2D:
#   1. Look-ahead — offset slides toward the player's facing direction and
#      reacts to vertical velocity, so the player sees what they're moving
#      into instead of being centered.
#   2. Screen shake — additive offset noise on top of look-ahead. Decays
#      smoothly over `duration`. Multiple shake calls take the max.
#
# Attached to the Camera2D under Player in game.tscn. The camera is the
# player's child, so position follows automatically — we only drive offset.

@export var look_ahead_x: float = 8.0
@export var look_ahead_lerp_speed: float = 5.0
@export var look_ahead_fall_y: float = 5.0
@export var look_ahead_rise_y: float = -4.0
@export var shake_scale: float = 1.0
@export_group("Intro Sweep")
# Sweep duration scales with distance so the camera always reaches the actual
# summit, instead of capping at a fixed distance and leaving the player to
# wonder why they only saw an arbitrary mid-air spot.
@export var intro_sweep_pixels_per_second: float = 2600.0
@export var intro_min_sweep_time: float = 0.65
@export var intro_max_sweep_time: float = 1.4
@export var intro_hold_time: float = 0.3
@export var intro_return_time: float = 0.55
# Safety cap so a runaway summit position can't make the sweep absurdly long.
@export var intro_max_distance: float = 5000.0

var _target_offset: Vector2 = Vector2.ZERO
var _smooth_offset: Vector2 = Vector2.ZERO
var _shake_amp: float = 0.0
var _shake_duration: float = 0.0
var _shake_time: float = 0.0
var _shake_seed: float = 0.0
var _intro_offset_x: float = 0.0
var _intro_offset_y: float = 0.0
var _intro_active: bool = false

signal intro_finished

@onready var _player: Player = get_parent() as Player


func _process(delta: float) -> void:
	if _intro_active:
		offset = Vector2(_intro_offset_x, _intro_offset_y)
		return
	_update_look_ahead(delta)
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
	offset = _smooth_offset + _shake_offset()


func play_intro_sweep(summit_pos: Vector2, player_pos: Vector2) -> void:
	if _intro_active:
		return
	# Vertical: pan up by the full distance to the summit. Horizontal: lerp to
	# wherever the summit actually sits so the goal flag lands in the screen
	# center at the top of the sweep.
	var raw_dist_y: float = player_pos.y - summit_pos.y
	var dist_y: float = clampf(raw_dist_y, 0.0, intro_max_distance)
	if dist_y < 50.0:
		intro_finished.emit()
		return
	var off_x: float = summit_pos.x - player_pos.x
	var sweep_time: float = clampf(
		dist_y / intro_sweep_pixels_per_second,
		intro_min_sweep_time,
		intro_max_sweep_time,
	)
	_intro_active = true
	_intro_offset_x = 0.0
	_intro_offset_y = 0.0
	_smooth_offset = Vector2.ZERO
	_target_offset = Vector2.ZERO
	_run_intro_sweep(off_x, -dist_y, sweep_time)


func _run_intro_sweep(target_x: float, target_y: float, sweep_time: float) -> void:
	var pan_out := create_tween().set_parallel(true)
	pan_out.tween_property(self, "_intro_offset_x", target_x, sweep_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pan_out.tween_property(self, "_intro_offset_y", target_y, sweep_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await pan_out.finished
	if not _intro_active:
		return
	if intro_hold_time > 0.0:
		await get_tree().create_timer(intro_hold_time).timeout
	if not _intro_active:
		return
	var pan_back := create_tween().set_parallel(true)
	pan_back.tween_property(self, "_intro_offset_x", 0.0, intro_return_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	pan_back.tween_property(self, "_intro_offset_y", 0.0, intro_return_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await pan_back.finished
	_on_intro_done()


func _on_intro_done() -> void:
	_intro_active = false
	intro_finished.emit()


func _update_look_ahead(delta: float) -> void:
	var face_x := 0.0
	var vel_y := 0.0
	if _player != null and is_instance_valid(_player):
		face_x = float(_player.get_facing())
		vel_y = _player.velocity.y
	_target_offset.x = face_x * look_ahead_x
	if vel_y > 50.0:
		_target_offset.y = look_ahead_fall_y
	elif vel_y < -50.0:
		_target_offset.y = look_ahead_rise_y
	else:
		_target_offset.y = 0.0
	var t := clampf(look_ahead_lerp_speed * delta, 0.0, 1.0)
	_smooth_offset = _smooth_offset.lerp(_target_offset, t)


func shake(amplitude: float, duration: float) -> void:
	var scaled := amplitude * shake_scale
	if scaled <= 0.0 or duration <= 0.0:
		return
	# Take the stronger of current vs. incoming so chained events stack sensibly.
	if scaled > _shake_amp or _shake_time <= 0.0:
		_shake_amp = scaled
	if duration > _shake_time:
		_shake_duration = duration
		_shake_time = duration
	_shake_seed = randf() * 1000.0


func _shake_offset() -> Vector2:
	if _shake_time <= 0.0 or _shake_duration <= 0.0:
		return Vector2.ZERO
	var fade := _shake_time / _shake_duration
	var t := (_shake_duration - _shake_time) * 30.0
	var nx := sin(t * 13.7 + _shake_seed) * _shake_amp * fade
	var ny := sin(t * 17.3 + _shake_seed * 1.7) * _shake_amp * fade
	return Vector2(nx, ny)
