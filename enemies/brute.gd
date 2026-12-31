class_name Brute
extends Enemy
## The close fighter. It walks at you, raises its claws, then slashes in front of it.
## Rocks don't stop it: once it has seen you, it smashes through them.
## Step back when it turns yellow, and drill it while it is tired.

enum State { WALKING, WARNING, TIRED }

## It attacks when you are closer than this.
@export var attack_distance: float = 34.0
## The slash is a circle in front of it.
@export var slash_radius: float = 22.0
@export var warning_seconds: float = 0.55
@export var tired_seconds: float = 0.9
## It keeps coming for this long after it loses sight of you.
@export var memory_seconds: float = 4.0
@export var seconds_per_rock: float = 0.3

var state: State = State.WALKING
var time_left: float = 0.0
var slash_direction: Vector2 = Vector2.DOWN
var angry_left: float = 0.0
var smash_wait: float = 0.0


func think(player: Player, delta: float) -> void:
	time_left -= delta
	smash_wait -= delta
	match state:
		State.WALKING:
			walk(player, delta)
		State.WARNING:
			velocity = Vector2.ZERO
			if time_left <= 0.0:
				strike(player, slash_center(), slash_radius)
				change_state(State.TIRED, tired_seconds, TIRED_COLOR)
		State.TIRED:
			velocity = Vector2.ZERO
			if time_left <= 0.0:
				change_state(State.WALKING, 0.0, Color.WHITE)
	queue_redraw()


func walk(player: Player, delta: float) -> void:
	var sees: bool = player != null and can_see(player)
	angry_left = memory_seconds if sees else angry_left - delta
	if player == null or angry_left <= 0.0:
		wander(delta)
		return
	if sees and position.distance_to(player.position) < attack_distance:
		# It aims now, so you have time to step away.
		slash_direction = position.direction_to(player.position)
		change_state(State.WARNING, warning_seconds, WARNING_COLOR)
		velocity = Vector2.ZERO
		return
	velocity = position.direction_to(player.position) * chase_speed
	smash_rocks()


## Breaks the rocks it bumped into, one at a time.
func smash_rocks() -> void:
	if smash_wait > 0.0:
		return
	for i: int in get_slide_collision_count():
		var rock: Rock = get_slide_collision(i).get_collider() as Rock
		if rock != null and rock.breakable:
			rock.smash()
			smash_wait = seconds_per_rock
			return


func recover() -> void:
	super()
	angry_left = 0.0
	change_state(State.WALKING, 0.0, Color.WHITE)
	queue_redraw()


func change_state(new_state: State, seconds: float, color: Color) -> void:
	state = new_state
	time_left = seconds
	sprite.modulate = color


func slash_center() -> Vector2:
	return position + slash_direction * 20.0


# Shows where the slash lands: a faint circle first, then a bright flash.
func _draw() -> void:
	if state == State.WARNING:
		draw_circle(slash_direction * 20.0, slash_radius, Color(1.0, 0.3, 0.2, 0.3))
	elif state == State.TIRED and time_left > tired_seconds - 0.15:
		draw_circle(slash_direction * 20.0, slash_radius, Color(1.0, 0.9, 0.8, 0.9))
