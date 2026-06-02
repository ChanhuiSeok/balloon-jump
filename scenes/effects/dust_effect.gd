extends CPUParticles2D

# One-shot dust burst that auto-frees after its particles finish.
# Used for jump/land impact feedback. Configure visuals in the .tscn;
# this script only handles the lifecycle.


func _ready() -> void:
	one_shot = true
	emitting = true
	var t := lifetime + 0.3
	get_tree().create_timer(t).timeout.connect(queue_free)
