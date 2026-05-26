extends Area2D
class_name Bullet

@export var speed: float = 320.0
@export var lifetime: float = 2.0

var _direction: int = 1
var _timer: float = 0.0

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	position.x += float(_direction) * speed * delta
	_timer += delta
	if _timer >= lifetime:
		queue_free()


func setup(direction: int) -> void:
	_direction = -1 if direction < 0 else 1
	if _sprite == null:
		await ready
	_sprite.flip_h = _direction < 0


func _on_area_entered(area: Area2D) -> void:
	if area.has_method("hit_by_bullet"):
		area.hit_by_bullet()
		AudioManager.play_hit()
		queue_free()
