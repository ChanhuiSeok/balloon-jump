extends Area2D

# Stationary mushroom hazard. Same touched signal as Spike — stage controller
# will treat it as a death trigger.

const HIT_EFFECT_SCENE := preload("res://scenes/effects/hit_effect.tscn")

signal touched(player: Player)
signal destroyed(mushroom: Area2D)

var _dying: bool = false


func _ready() -> void:
	add_to_group("hazard")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _dying:
		return
	if body is Player:
		touched.emit(body)


func hit_by_bullet() -> void:
	if _dying:
		return
	_dying = true
	var fx := HIT_EFFECT_SCENE.instantiate()
	fx.global_position = global_position
	get_parent().add_child(fx)
	$Shape.set_deferred("disabled", true)
	destroyed.emit(self)
	var tween := create_tween()
	tween.tween_property($Visual, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)
