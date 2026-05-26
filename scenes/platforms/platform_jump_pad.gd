extends StaticBody2D

@export var launch_velocity: float = -500.0

@onready var detector: Area2D = $LaunchDetector
@onready var visual: Node2D = $Visual
@onready var sprite: AnimatedSprite2D = $Visual/Sprite


func _ready() -> void:
	detector.body_entered.connect(_on_body_entered)
	if sprite != null:
		sprite.animation_finished.connect(_on_anim_finished)


func _on_body_entered(body: Node2D) -> void:
	var p := body as Player
	if p == null:
		return
	if p.velocity.y < 0.0:
		return
	if p.global_position.y > global_position.y - 16.0:
		return
	p.velocity.y = launch_velocity
	_play_active()
	AudioManager.play_jump()


func _play_active() -> void:
	if sprite != null:
		sprite.play(&"active")
	var tw := create_tween()
	tw.tween_property(visual, "scale", Vector2(1.12, 0.88), 0.06)
	tw.tween_property(visual, "scale", Vector2(1.0, 1.0), 0.14)


func _on_anim_finished() -> void:
	if sprite != null and sprite.animation == &"active":
		sprite.play(&"idle")
