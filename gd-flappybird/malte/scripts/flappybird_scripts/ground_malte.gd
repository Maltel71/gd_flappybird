extends StaticBody2D

@onready var animation_player: AnimationPlayer = $AnimationPlayer

## Scroll faster as the pipes speed up (see difficulty.gd).
func _physics_process(_delta: float) -> void:
	if animation_player.is_playing():
		animation_player.speed_scale = Difficulty.speed_mult()

func _on_death_zone_body_entered(body: Node2D) -> void:
	if body is Player_Malte:
		body.die()
