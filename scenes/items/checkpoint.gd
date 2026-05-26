extends Area2D

# Checkpoint: when a Player touches it for the first time, emits `activated`
# carrying itself. The flag sprite swaps from default to "on" on activation;
# the stage controller stores this as the next respawn point.

signal activated(checkpoint: Area2D)

const FLAG_DEFAULT := preload("res://assets/sprites/items/flag_default.png")
const FLAG_ON := preload("res://assets/sprites/items/flag_on.png")

@onready var sprite: Sprite2D = $Sprite

var _active: bool = false


func _ready() -> void:
	add_to_group("checkpoint")
	if sprite != null:
		sprite.texture = FLAG_DEFAULT
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _active or not body is Player:
		return
	_active = true
	if sprite != null:
		sprite.texture = FLAG_ON
	activated.emit(self)


func get_respawn_position() -> Vector2:
	# The checkpoint origin sits ~6 px above the platform top. Player body is
	# 32 tall (half = 16), so we need at least 10 more px of headroom to put
	# the player's feet ABOVE the platform top — otherwise they spawn inside
	# the one-way collision shape and fall straight through.
	return global_position + Vector2(0, -12)
