extends Area2D

# Balloon pickup: floats on a platform with sparkles. When the Player overlaps
# the body, emits `collected` and self-destructs after a brief pop tween.

signal collected(pickup: Area2D)

@onready var sprite: Sprite2D = $Sprite
@onready var sparkles: CPUParticles2D = $Sparkles

var _consumed: bool = false
var _hover_tween: Tween


func _ready() -> void:
	add_to_group("balloon_pickup")
	body_entered.connect(_on_body_entered)
	_start_hover()


func _start_hover() -> void:
	if sprite == null:
		return
	var base_y := sprite.position.y
	_hover_tween = create_tween().set_loops()
	_hover_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hover_tween.tween_property(sprite, "position:y", base_y - 2.0, 0.9)
	_hover_tween.tween_property(sprite, "position:y", base_y + 2.0, 0.9)


func _on_body_entered(body: Node2D) -> void:
	if _consumed or not body is Player:
		return
	_consumed = true
	collected.emit(self)
	_play_pop_and_free()


func _play_pop_and_free() -> void:
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	set_deferred("monitoring", false)
	if sparkles != null:
		sparkles.emitting = false
	var t := create_tween().set_parallel(true)
	t.tween_property(sprite, "scale", sprite.scale * 1.8, 0.18)
	t.tween_property(sprite, "modulate:a", 0.0, 0.18)
	t.chain().tween_callback(queue_free)
