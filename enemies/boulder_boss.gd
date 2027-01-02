class_name BoulderBoss
extends Enemy
## The mini boss of the last cave. It is covered in rock, so your drill does nothing.
## It throws four sprays: a big boulder with small ones around it. Then it is tired for a moment, and the weak spot on its
## back opens: run behind it and drill.

## Sent for each boulder. The mine creates it.
signal threw_boulder(where: Vector2, direction: Vector2, damage: int)
## Sent for each small boulder around the big one.
signal threw_small_boulder(where: Vector2, direction: Vector2, damage: int)
## Sent when it gets up again. The mine sends new small enemies.
signal called_helpers
## Sent when you beat it, to give you the rare material.
signal defeated(where: Vector2)

enum State { WALKING, AIMING, TIRED }

const ARMOR_COLOR: Color = Color(0.5, 0.5, 0.55)

## It gets tired after this many throws.
@export var throws: int = 4
## How long it holds the boulder above its head.
@export var aim_seconds: float = 0.75
## It stops following you this long before the throw. That is your chance to move.
@export var lock_seconds: float = 0.3
@export var seconds_between_throws: float = 0.55
## How long the weak spot stays open.
@export var tired_seconds: float = 3.8
## Below half health, aiming and walking take this much of the normal time.
@export var angry_time: float = 0.7
## It walks to you when you are further than this.
@export var too_far: float = 110.0
@export var boulder_speed: float = 190.0
## How many small boulders fly on each side of the big one.
@export var small_per_side: int = 2
## The angle between two boulders, in degrees. Far from the boss, you fit between them.
@export var spray_angle: float = 24.0
## Half hearts you lose when a small one hits you.
@export var small_damage: int = 1

var state: State = State.WALKING
var time_left: float = 1.0
var throws_left: int = 4
## Where it looks: up, down, left or right. Its back is on the other side.
var facing: Vector2 = Vector2.DOWN
var aim_direction: Vector2 = Vector2.DOWN

@onready var weak_spot: Sprite2D = $WeakSpot
@onready var held_boulder: Sprite2D = $HeldBoulder


func _ready() -> void:
	super()
	throws_left = throws
	look(Vector2.DOWN)


func grow_stronger() -> void:
	super()
	small_damage = roundi(small_damage * GameState.enemy_damage())


func think(player: Player, delta: float) -> void:
	if player == null:
		return
	time_left -= delta
	match state:
		State.WALKING:
			look(position.direction_to(player.position))
			velocity = Vector2.ZERO
			if position.distance_to(player.position) > too_far:
				chase(player.position)
				smash_rocks(delta)
			if time_left <= 0.0:
				change_state(State.AIMING, aim_seconds * pace(), WARNING_COLOR)
		State.AIMING:
			velocity = Vector2.ZERO
			if time_left > lock_seconds:
				aim_at(player)
			if time_left <= 0.0:
				throw_boulder()
		State.TIRED:
			velocity = Vector2.ZERO
			if time_left <= 0.0:
				throws_left = throws
				change_state(State.WALKING, seconds_between_throws, Color.WHITE)
				called_helpers.emit()
	show_weak_spot()
	queue_redraw()


## 1 is the normal speed. Less than 1 is faster.
func pace() -> float:
	return angry_time if health < full_health / 2.0 else 1.0


## It throws where you are going, not where you are. Keep changing direction!
func aim_at(player: Player) -> void:
	var travel: float = position.distance_to(player.position) / boulder_speed
	var target: Vector2 = player.position + player.velocity * (lock_seconds + travel)
	aim_direction = position.direction_to(target)
	look(aim_direction)


func throw_boulder() -> void:
	threw_boulder.emit(position + aim_direction * 20.0, aim_direction, damage)
	for direction: Vector2 in small_directions():
		threw_small_boulder.emit(position + direction * 20.0, direction, small_damage)
	throws_left -= 1
	if throws_left > 0:
		change_state(State.WALKING, seconds_between_throws * pace(), Color.WHITE)
	else:
		change_state(State.TIRED, tired_seconds, TIRED_COLOR)


## Like a shotgun: the same number of small boulders on both sides of the big one.
func small_directions() -> Array[Vector2]:
	var directions: Array[Vector2] = []
	for i: int in range(1, small_per_side + 1):
		directions.append(aim_direction.rotated(deg_to_rad(spray_angle * i)))
		directions.append(aim_direction.rotated(deg_to_rad(-spray_angle * i)))
	return directions


## Turns to the closest of the four directions.
func look(direction: Vector2) -> void:
	if absf(direction.x) > absf(direction.y):
		facing = Vector2(signf(direction.x), 0.0)
	else:
		facing = Vector2(0.0, signf(direction.y) if direction.y != 0.0 else 1.0)
	# The picture has three parts: front, back and side.
	sprite.frame = 2 if facing.x != 0.0 else (0 if facing.y > 0.0 else 1)
	sprite.flip_h = facing.x < 0.0


func is_exposed() -> bool:
	return state == State.TIRED


## True when something at this place is behind it.
func is_behind(where: Vector2) -> bool:
	return position.direction_to(where).dot(-facing) > 0.6


## Only the open weak spot can be hurt. Anywhere else, the drill slides on the rock.
func hit(direction: Vector2, power: float) -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	if not is_exposed() or player == null or not is_behind(player.position):
		modulate = ARMOR_COLOR
		create_tween().tween_property(self, "modulate", Color.WHITE, 0.12)
		return
	super(direction, power)
	if health < 0.01:
		defeated.emit(position)


func recover() -> void:
	super()
	throws_left = throws
	look(Vector2.DOWN)
	change_state(State.WALKING, 1.0, Color.WHITE)
	show_weak_spot()
	queue_redraw()


func change_state(new_state: State, seconds: float, color: Color) -> void:
	state = new_state
	time_left = seconds
	sprite.modulate = color
	held_boulder.visible = state == State.AIMING


func show_weak_spot() -> void:
	# From the front you only see it when it is open, sticking out over the shoulders.
	weak_spot.visible = is_exposed() or facing != Vector2.DOWN
	weak_spot.position = Vector2(0, 4) if facing == Vector2.UP else -facing * (28.0 if facing.y > 0.0 else 23.0)
	if is_exposed():
		# It beats like a heart. Near the end it beats faster.
		var beat: float = absf(sin(time_left * (14.0 if time_left < 1.0 else 7.0)))
		weak_spot.scale = Vector2.ONE * (1.1 + 0.5 * beat)
		weak_spot.modulate = Color.WHITE.lerp(Color(1.8, 1.8, 1.8), beat)
	else:
		weak_spot.scale = Vector2.ONE * 0.7
		weak_spot.modulate = Color(0.35, 0.3, 0.4)


func _draw() -> void:
	if state == State.AIMING:
		# The red paths show where the boulders will roll.
		var color: Color = Color(1.0, 0.3, 0.2, 0.3 if time_left <= lock_seconds else 0.13)
		draw_line(Vector2.ZERO, aim_direction * 420.0, color, 26.0)
		for direction: Vector2 in small_directions():
			draw_line(direction * 20.0, direction * 420.0, color, 10.0)
	elif is_exposed():
		# A glow on the ground: stand here.
		draw_circle(-facing * 38.0, 14.0, Color(1.0, 0.35, 0.7, 0.3))
	# Its health, above its head.
	draw_rect(Rect2(-30, -58, 60, 5), Color(0.05, 0.04, 0.08, 0.8))
	draw_rect(Rect2(-29, -57, 58.0 * clampf(health / full_health, 0.0, 1.0), 3), Color(0.9, 0.2, 0.3))
