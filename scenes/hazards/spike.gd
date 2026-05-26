extends Area2D

# Hazard: triggers `touched` when a Player body enters. Stage controller
# decides what to do (usually: call player.die()).

signal touched(player: Player)


func _ready() -> void:
	add_to_group("hazard")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		touched.emit(body)
