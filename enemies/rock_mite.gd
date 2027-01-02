class_name RockMite
extends Enemy
## The small helper of the boulder boss. It runs to you, flashes, then dashes in a straight line.
## It is weak, but it keeps you busy while the boss aims.

enum State { RISING, WALKING, WARNING, DASHING, TIRED }

@export var dash_distance: float = 52.0
@export var warning_seconds: float = 0.55
@export var dash_seconds: float = 0.25
@export var tired_seconds: float = 0.9
## How long it takes to climb out of the ground.
@export var rise_seconds: float = 0.8
## How close it must be to hurt you, during its dash.
@export var bite_reach: float = 13.0

var state: State = State.WALKING
var time_left: float = 0.0
var dash_direction: Vector2 = Vector2.ZERO


func think(player: Player, delta: float) -> void:
	time_left -= delta
	velocity = Vector2.ZERO
	match state:
		State.RISING:
			sprite.scale = Vector2.ONE * clampf(1.0 - time_left / rise_seconds, 0.1, 1.0)
			if time_left <= 0.0:
				collision_layer = 2
				change_state(State.WALKING, 0.0, Color.WHITE)
		State.WALKING:
			if player == null or not can_see(player):
				wander(delta)
			elif position.distance_to(player.position) < dash_distance * 0.8:
				dash_direction = position.direction_to(player.position)
				change_state(State.WARNING, warning_seconds, WARNING_COLOR)
			else:
				chase(player.position)
		State.WARNING:
			if time_left <= 0.0:
				change_state(State.DASHING, dash_seconds, Color.WHITE)
		State.DASHING:
			velocity = dash_direction * dash_distance / dash_seconds
			strike(player, position, bite_reach)
			if time_left <= 0.0:
				change_state(State.TIRED, tired_seconds, TIRED_COLOR)
		State.TIRED:
			if time_left <= 0.0:
				change_state(State.WALKING, 0.0, Color.WHITE)
	if velocity.x != 0.0:
		sprite.flip_h = velocity.x < 0.0
	queue_redraw()


## The boss called it: it climbs out of the ground. You can't hit it yet.
func rise() -> void:
	collision_layer = 0
	sprite.scale = Vector2.ONE * 0.1
	change_state(State.RISING, rise_seconds, Color.WHITE)


## The boss is beaten: it falls apart.
func crumble() -> void:
	set_physics_process(false)
	collision_layer = 0
	var tween: Tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ZERO, 0.25)
	tween.tween_callback(queue_free)


func recover() -> void:
	super()
	sprite.scale = Vector2.ONE
	collision_layer = 2
	change_state(State.WALKING, 0.0, Color.WHITE)
	queue_redraw()


func change_state(new_state: State, seconds: float, color: Color) -> void:
	state = new_state
	time_left = seconds
	sprite.modulate = color


func _draw() -> void:
	if state == State.RISING:
		draw_circle(Vector2.ZERO, 12.0, Color(1.0, 0.3, 0.2, 0.3))
	elif state == State.WARNING:
		# The red line shows where it will dash.
		draw_line(Vector2.ZERO, dash_direction * dash_distance, Color(1.0, 0.3, 0.2, 0.35), 10.0)
