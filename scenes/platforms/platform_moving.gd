extends AnimatableBody2D

# Oscillates between two extremes along `axis`, separated by 2*amplitude.
# Visual uses 4× ground2.png tiles (64 wide, matches the 64-wide collision)
# with an optional grass decoration on top. CharacterBody2D on top is carried.

@export var amplitude: float = 30.0
@export var axis: Vector2 = Vector2.RIGHT
@export var one_way_time: float = 2.0

const TILE_SMALL := preload("res://assets/sprites/platforms/ground2.png")
const DECO_GRASS := preload("res://assets/sprites/platforms/grass.png")

@onready var visual: Node2D = $Visual


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(position)
	_build_visual(rng)
	_start_motion()


func _build_visual(rng: RandomNumberGenerator) -> void:
	# 4× ground2.png matches the 64-wide collision exactly.
	for i in 4:
		_add_sprite(TILE_SMALL, Vector2(-24 + i * 16, 2))
	if rng.randf() < 0.6:
		_add_sprite(DECO_GRASS, Vector2(rng.randi_range(-20, 20), -10))


func _start_motion() -> void:
	var center := position
	var dir := axis.normalized()
	var pos_right := center + dir * amplitude
	var pos_left := center - dir * amplitude
	position = pos_right
	var tween := create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "position", pos_left, one_way_time)
	tween.tween_property(self, "position", pos_right, one_way_time)


func _add_sprite(tex: Texture2D, pos: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	visual.add_child(s)
