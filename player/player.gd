class_name Player
extends CharacterBody2D

## Speed in pixels per second.
@export var speed: float = 90.0
## Seconds between two hits while you hold the mine key.
@export var mining_delay: float = 0.25

var facing: Vector2 = Vector2.DOWN
var time_until_next_hit: float = 0.0

@onready var mining_ray: RayCast2D = $MiningRay
@onready var drill: Sprite2D = $Drill


# Godot calls this about 60 times per second. "delta" is the time since the last call.
func _physics_process(delta: float) -> void:
	# get_vector() reads the four actions and gives one direction.
	# Its length is never more than 1, so diagonals are not faster.
	var direction: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()

	if direction != Vector2.ZERO:
		face(direction)

	time_until_next_hit -= delta
	if Input.is_action_pressed("mine") and time_until_next_hit <= 0.0:
		time_until_next_hit = mining_delay
		mine()


## Turns toward the closest of the four directions.
func face(direction: Vector2) -> void:
	if absf(direction.x) > absf(direction.y):
		facing = Vector2(signf(direction.x), 0.0)
	else:
		facing = Vector2(0.0, signf(direction.y))
	mining_ray.target_position = facing * 14.0
	drill.position = facing * 8.0
	drill.rotation = facing.angle()


## Hits the rock in front of the player, if there is one.
func mine() -> void:
	mining_ray.force_raycast_update()
	var target: Object = mining_ray.get_collider()
	if target is Rock:
		target.hit()
