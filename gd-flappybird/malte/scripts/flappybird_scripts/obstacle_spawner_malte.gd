extends Node2D

@onready var spawn_timer: Timer = $SpawnTimer
var obstacle_scene: PackedScene = preload("uid://wttmgqmk6eqx") # obstacle_malte.tscn
@onready var base_wait_time: float = spawn_timer.wait_time
## Full gap height range, up and down from the spawner.
const HEIGHT_RANGE := 297.0

func _on_spawn_timer_timeout() -> void:
	var obstacle = obstacle_scene.instantiate()
	add_child(obstacle)
	obstacle.position.y = Difficulty.next_height(get_tree()) * HEIGHT_RANGE
	## Spawn faster as the pipes speed up (see difficulty.gd). Spacing is
	## kept as-is here (1.0): these pipes are already close together.
	spawn_timer.wait_time = Difficulty.spawn_wait(base_wait_time, 1.0)

func start() -> void:
	spawn_timer.start()
	
func stop() -> void:
	spawn_timer.stop()
