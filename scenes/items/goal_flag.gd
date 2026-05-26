extends Area2D

# Goal: the top of the stage. Fires `reached` only when the player is actually
# STANDING on the summit platform (is_on_floor() is true while inside the goal
# area), so brushing past the flag mid-jump doesn't count as a clear. The flag
# sprite also swaps from default to "on" state when triggered.

signal reached

const FLAG_DEFAULT := preload("res://assets/sprites/items/flag_default.png")
const FLAG_ON := preload("res://assets/sprites/items/flag_on.png")

@onready var sprite: Sprite2D = $Sprite

var _reached: bool = false


func _ready() -> void:
	add_to_group("goal")


func _physics_process(_delta: float) -> void:
	if _reached:
		return
	for body in get_overlapping_bodies():
		var p := body as Player
		if p == null:
			continue
		if not p.is_on_floor():
			continue
		_trigger()
		return


func _trigger() -> void:
	if _reached:
		return
	_reached = true
	if sprite != null:
		sprite.texture = FLAG_ON
	reached.emit()
