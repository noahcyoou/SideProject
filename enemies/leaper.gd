class_name Leaper
extends Enemy
## The jumper. It crouches, then jumps to where you are standing.
## A red circle shows where it lands: get out of it, then drill it while it is tired.

enum State { WALKING, CROUCHING, JUMPING, TIRED }

@export var jump_distance: float = 110.0
@export var crouch_seconds: float = 0.5
@export var jump_seconds: float = 0.45
@export var tired_seconds: float = 1.0
## How close to the landing point it hurts you.
@export var landing_radius: float = 24.0

var state: State = State.WALKING
var time_left: float = 0.0
var landing_point: Vector2 = Vector2.ZERO


func think(player: Player, delta: float) -> void:
	time_left -= delta
	match state:
		State.WALKING:
			if player == null or not can_see(player):
				wander(delta)
			elif position.distance_to(player.position) < jump_distance:
				velocity = Vector2.ZERO
				change_state(State.CROUCHING, crouch_seconds, WARNING_COLOR)
			else:
				chase(player.position)
		State.CROUCHING:
			velocity = Vector2.ZERO
			if time_left <= 0.0:
				jump(player)
		State.JUMPING:
			# An arc: up, then down again.
			sprite.position.y = -28.0 * sin(PI * clampf(time_left / jump_seconds, 0.0, 1.0))
			if time_left <= 0.0:
				land(player)
		State.TIRED:
			velocity = Vector2.ZERO
			if time_left <= 0.0:
				change_state(State.WALKING, 0.0, Color.WHITE)
	queue_redraw()


func jump(player: Player) -> void:
	var target: Vector2 = player.position if player != null else position
	var way: Vector2 = (target - position).limit_length(jump_distance)
	landing_point = position + way
	velocity = way / jump_seconds
	knockback = Vector2.ZERO
	# You can't hit it, or bump into it, while it is in the air.
	collision_layer = 0
	change_state(State.JUMPING, jump_seconds, Color.WHITE)


func land(player: Player) -> void:
	velocity = Vector2.ZERO
	sprite.position.y = 0.0
	collision_layer = 2
	strike(player, position, landing_radius)
	change_state(State.TIRED, tired_seconds, TIRED_COLOR)


func recover() -> void:
	super()
	sprite.position.y = 0.0
	collision_layer = 2
	change_state(State.WALKING, 0.0, Color.WHITE)
	queue_redraw()


func change_state(new_state: State, seconds: float, color: Color) -> void:
	state = new_state
	time_left = seconds
	sprite.modulate = color


func _draw() -> void:
	if state == State.JUMPING:
		draw_circle(Vector2.ZERO, 8.0, Color(0.0, 0.0, 0.0, 0.5)) # Its shadow.
		draw_circle(landing_point - position, landing_radius, Color(1.0, 0.3, 0.2, 0.3))
	elif state == State.TIRED and time_left > tired_seconds - 0.15:
		draw_circle(Vector2.ZERO, landing_radius, Color(1.0, 0.9, 0.8, 0.8))
