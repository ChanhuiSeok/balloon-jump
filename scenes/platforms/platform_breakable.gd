extends StaticBody2D

@export var crumble_delay: float = 0.45
@export var respawn_delay: float = 2.0

@onready var visual: Node2D = $Visual
@onready var shape_node: CollisionShape2D = $Shape
@onready var detector: Area2D = $LandDetector

var _crumbling: bool = false


func _ready() -> void:
	detector.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _crumbling:
		return
	var p := body as Player
	if p == null:
		return
	if p.velocity.y < 0.0:
		return
	if p.global_position.y > global_position.y - 16.0:
		return
	_start_crumble()


func _start_crumble() -> void:
	_crumbling = true
	_spawn_particles()

	var shake_count := int(crumble_delay / 0.08)
	var shake := create_tween()
	shake.set_loops(shake_count)
	shake.tween_property(visual, "position:x", 1.5, 0.04)
	shake.tween_property(visual, "position:x", -1.5, 0.04)

	var cycle := create_tween()
	cycle.tween_interval(crumble_delay)
	cycle.tween_callback(func() -> void: shape_node.set_deferred("disabled", true))
	cycle.tween_property(self, "modulate:a", 0.0, 0.15)
	cycle.tween_interval(respawn_delay)
	cycle.tween_property(self, "modulate:a", 1.0, 0.25)
	cycle.tween_callback(_finish_respawn)


func _finish_respawn() -> void:
	visual.position.x = 0.0
	shape_node.set_deferred("disabled", false)
	_crumbling = false


func _spawn_particles() -> void:
	var ps := CPUParticles2D.new()
	ps.amount = 18
	ps.lifetime = 0.55
	ps.one_shot = true
	ps.explosiveness = 1.0
	ps.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ps.emission_rect_extents = Vector2(22.0, 4.0)
	ps.direction = Vector2(0, -1)
	ps.spread = 70.0
	ps.initial_velocity_min = 60.0
	ps.initial_velocity_max = 140.0
	ps.gravity = Vector2(0, 320)
	ps.scale_amount_min = 1.5
	ps.scale_amount_max = 2.6
	ps.color = Color(0.78, 0.42, 0.30, 1.0)

	var parent := get_parent()
	if parent == null:
		return
	parent.add_child(ps)
	ps.global_position = global_position
	ps.emitting = true

	var t := create_tween()
	t.tween_interval(ps.lifetime + 0.2)
	t.tween_callback(ps.queue_free)
