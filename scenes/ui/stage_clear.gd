extends CanvasLayer

# Stage-cleared celebratory overlay.
# Plays a confetti + bounce + color-cycle sequence over ~3 seconds.

signal closed

@onready var content: Control = $Content
@onready var vbox: VBoxContainer = $Content/VBox
@onready var title: Label = $Content/VBox/Title
@onready var stats: Label = $Content/VBox/Stats
@onready var confetti: CPUParticles2D = $Content/Confetti
@onready var sparkles: CPUParticles2D = $Content/Sparkles

const _COLOR_GOLD := Color(1.0, 0.86, 0.28, 1.0)
const _COLOR_BRIGHT := Color(1.0, 1.0, 0.55, 1.0)
const _COLOR_WHITE := Color(1.0, 1.0, 1.0, 1.0)


func _ready() -> void:
	visible = false
	content.modulate.a = 0.0
	vbox.scale = Vector2(0.4, 0.4)


func show_clear(stage_label: String, deaths_total: int) -> void:
	title.text = "* %s CLEARED! *" % stage_label.to_upper()
	title.modulate = _COLOR_GOLD
	stats.text = "TOTAL DEATHS  %04d" % deaths_total

	visible = true
	content.modulate.a = 0.0
	vbox.scale = Vector2(0.4, 0.4)

	confetti.emitting = true
	sparkles.emitting = true

	# Fade in.
	var fade_in := create_tween()
	fade_in.tween_property(content, "modulate:a", 1.0, 0.35)

	# Bounce VBox in.
	var bounce := create_tween()
	bounce.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bounce.tween_property(vbox, "scale", Vector2(1.25, 1.25), 0.45)
	bounce.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	bounce.tween_property(vbox, "scale", Vector2(1.0, 1.0), 0.2)

	# Color cycle on title.
	var color_cycle := create_tween()
	color_cycle.set_loops(4)
	color_cycle.tween_property(title, "modulate", _COLOR_BRIGHT, 0.35)
	color_cycle.tween_property(title, "modulate", _COLOR_GOLD, 0.35)

	# Gentle pulse during sustain.
	var pulse := create_tween()
	pulse.set_loops(3)
	pulse.tween_property(vbox, "scale", Vector2(1.06, 1.06), 0.45)
	pulse.tween_property(vbox, "scale", Vector2(1.0, 1.0), 0.45)

	# Main sequence: hold then fade out.
	var seq := create_tween()
	seq.tween_interval(2.7)
	seq.tween_callback(func() -> void:
		confetti.emitting = false
		sparkles.emitting = false
	)
	seq.tween_property(content, "modulate:a", 0.0, 0.35)
	seq.tween_callback(func() -> void:
		visible = false
		closed.emit()
	)
