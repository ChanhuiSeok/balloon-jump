extends StaticBody2D

# Picks a random tile visual at _ready (seeded by position so the same platform
# looks the same every reload). Collision shape is resized to match the visual
# width so player landings feel honest.
#
# Styles:
#   A) one ground.png (48×16) — collision becomes 48 wide
#   B) 2-6 ground2.png (16×16) tiles stacked — collision becomes count×16 wide
# When `force_tile_count > 0`, builds a narrow staircase platform of that exact
# count and skips decoration.

const TILE_FULL := preload("res://assets/sprites/platforms/ground.png")
const TILE_SMALL := preload("res://assets/sprites/platforms/ground2.png")
const DECO_TREE := preload("res://assets/sprites/platforms/tree.png")
const DECO_GRASS := preload("res://assets/sprites/platforms/grass.png")

# When > 0, overrides the random tile-count style and forces exactly this many
# ground2 tiles. Used by the staircase spawner to make narrow precision platforms.
@export var force_tile_count: int = -1

var _collision_width: int = 80

@onready var visual: Node2D = $Visual
@onready var shape_node: CollisionShape2D = $Shape


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(position)
	_build_visual(rng)


func _build_visual(rng: RandomNumberGenerator) -> void:
	if force_tile_count > 0:
		_build_forced_narrow()
		# Wider forced platforms get decoration too (tree/grass on top).
		if force_tile_count >= 3:
			_maybe_add_decoration(rng)
		return

	_build_mid_screen_style(rng)
	_maybe_add_decoration(rng)


func _build_forced_narrow() -> void:
	var count := force_tile_count
	var start_x := -(count - 1) * 16.0 / 2.0
	for i in count:
		_add_sprite(TILE_SMALL, Vector2(start_x + i * 16, 2))
	_set_collision_width(count * 16)


func _build_mid_screen_style(rng: RandomNumberGenerator) -> void:
	if rng.randi() % 2 == 0:
		_add_sprite(TILE_FULL, Vector2(0, 2))
		_set_collision_width(48)
	else:
		var count := 2 + rng.randi() % 5  # 2,3,4,5,6
		var start_x := -(count - 1) * 16.0 / 2.0
		for i in count:
			_add_sprite(TILE_SMALL, Vector2(start_x + i * 16, 2))
		_set_collision_width(count * 16)


func _maybe_add_decoration(rng: RandomNumberGenerator) -> void:
	# Keep decoration inside the visible platform width so grass/trees don't
	# float in empty air on narrow platforms.
	var half_w := _collision_width / 2 - 4  # 4px margin from edge
	if half_w <= 0:
		return
	var roll := rng.randf()
	if roll < 0.3:
		var max_off: int = min(half_w, 12)
		# Tree sits in front of platforms / other props but behind flags (z=50).
		_add_sprite(DECO_TREE, Vector2(rng.randi_range(-max_off, max_off), -20), 20)
	elif roll < 0.6:
		var max_off: int = min(half_w, 18)
		_add_sprite(DECO_GRASS, Vector2(rng.randi_range(-max_off, max_off), -10))


func _add_sprite(tex: Texture2D, pos: Vector2, z: int = 0) -> void:
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	if z != 0:
		s.z_index = z
	visual.add_child(s)


func _set_collision_width(w: int) -> void:
	_collision_width = w
	var rect := RectangleShape2D.new()
	rect.size = Vector2(w, 12)
	shape_node.shape = rect
