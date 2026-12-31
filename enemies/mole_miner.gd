class_name MoleMiner
extends Enemy
## The thrower. It keeps its distance and throws three rocks at once.
## It turns yellow just before it throws. Slip between the rocks, or hide behind the walls.

## Sent for each rock it throws. The mine creates the rock.
signal threw_stone(where: Vector2, direction: Vector2, damage: int)

## It backs away when you are closer than this, and follows you when you are further than the other.
@export var too_close: float = 70.0
@export var too_far: float = 120.0
@export var seconds_between_throws: float = 2.2
@export var aim_seconds: float = 0.6
@export var stones: int = 3
## The angle between two rocks, in degrees.
@export var spread: float = 18.0

var time_until_throw: float = 1.0


func think(player: Player, delta: float) -> void:
	if player == null or not can_see(player):
		time_until_throw = maxf(time_until_throw, aim_seconds)
		sprite.modulate = Color.WHITE
		wander(delta)
		return

	time_until_throw -= delta
	if time_until_throw <= 0.0:
		time_until_throw = seconds_between_throws
		throw_stones(position.direction_to(player.position))
	if time_until_throw < aim_seconds:
		# Stand still while aiming.
		velocity = Vector2.ZERO
		sprite.modulate = WARNING_COLOR
		return

	sprite.modulate = Color.WHITE
	var distance: float = position.distance_to(player.position)
	if distance > too_far:
		chase(player.position)
	elif distance < too_close:
		velocity = player.position.direction_to(position) * chase_speed
	else:
		velocity = Vector2.ZERO


func recover() -> void:
	super()
	time_until_throw = 1.0


func throw_stones(direction: Vector2) -> void:
	for i: int in stones:
		# With three rocks: one to the left, one straight at you, one to the right.
		var angle: float = deg_to_rad(spread) * (i - (stones - 1) / 2.0)
		threw_stone.emit(position, direction.rotated(angle), damage)
