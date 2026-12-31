class_name MoleMiner
extends Enemy
## An evil mole miner. It keeps its distance and throws stones at you.
## It turns yellow just before it throws, so you have time to step aside.

## Sent when it throws. The mine creates the stone.
signal threw_stone(where: Vector2, direction: Vector2)

const AIM_COLOR: Color = Color(1.6, 1.5, 0.6)

## It backs away when you are closer than this, and follows you when you are further than the other.
@export var too_close: float = 48.0
@export var too_far: float = 90.0
@export var seconds_between_throws: float = 2.0
@export var aim_seconds: float = 0.5

var time_until_throw: float = 1.0


# This replaces the same function of Enemy, so a mole thinks differently.
func think(player: Player, delta: float) -> void:
	if player == null or not can_see(player):
		time_until_throw = maxf(time_until_throw, aim_seconds)
		wander(delta)
		return

	time_until_throw -= delta
	if time_until_throw <= 0.0:
		time_until_throw = seconds_between_throws
		threw_stone.emit(position, position.direction_to(player.position))
	if time_until_throw < aim_seconds:
		# Stand still while aiming.
		velocity = Vector2.ZERO
		sprite.modulate = AIM_COLOR
		return

	sprite.modulate = Color.WHITE
	var distance: float = position.distance_to(player.position)
	if distance > too_far:
		chase(player.position)
	elif distance < too_close:
		velocity = player.position.direction_to(position) * chase_speed
	else:
		velocity = Vector2.ZERO
