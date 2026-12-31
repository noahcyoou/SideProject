class_name BigMole
extends Enemy
## A huge mole. It gets ready, charges in a straight line, then has to rest.
## Step aside when it turns yellow, and hit it while it rests.

enum State { WALKING, GETTING_READY, CHARGING, RESTING }

const READY_COLOR: Color = Color(1.6, 1.5, 0.6)
const CHARGE_COLOR: Color = Color(1.5, 0.6, 0.5)
const REST_COLOR: Color = Color(0.6, 0.65, 0.8)

@export var charge_speed: float = 160.0
## It charges when you are closer than this.
@export var charge_distance: float = 80.0
@export var ready_seconds: float = 0.7
@export var charge_seconds: float = 0.7
@export var rest_seconds: float = 1.5

var state: State = State.WALKING
var time_left: float = 0.0
var charge_direction: Vector2 = Vector2.ZERO


func think(player: Player, delta: float) -> void:
	time_left -= delta
	match state:
		State.WALKING:
			sprite.modulate = Color.WHITE
			if player == null or not can_see(player):
				wander(delta)
			elif position.distance_to(player.position) < charge_distance:
				change_state(State.GETTING_READY, ready_seconds, READY_COLOR)
				# It aims now, so you can dodge.
				charge_direction = position.direction_to(player.position)
			else:
				chase(player.position)
		State.GETTING_READY:
			velocity = Vector2.ZERO
			if time_left <= 0.0:
				change_state(State.CHARGING, charge_seconds, CHARGE_COLOR)
		State.CHARGING:
			velocity = charge_direction * charge_speed
			# Hitting a wall stops it early.
			if time_left <= 0.0 or (time_left < charge_seconds - 0.1 and is_on_wall()):
				change_state(State.RESTING, rest_seconds, REST_COLOR)
		State.RESTING:
			velocity = Vector2.ZERO
			if time_left <= 0.0:
				state = State.WALKING


func change_state(new_state: State, seconds: float, color: Color) -> void:
	state = new_state
	time_left = seconds
	sprite.modulate = color
