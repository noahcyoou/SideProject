class_name Enemy
extends CharacterBody2D
## What every enemy has in common: health, sight, walking and loot.
## Each enemy has its own script that replaces think() with its own attack.
## Touching an enemy doesn't hurt. Its attacks do, and it always warns you first.

## Sent when you defeat it and it drops something. The mine decides what.
signal dropped_loot(where: Vector2)

const TILE: float = 16.0
## The colors that show what it is doing.
const WARNING_COLOR: Color = Color(1.8, 1.6, 0.6)
const TIRED_COLOR: Color = Color(0.6, 0.65, 0.8)

@export var health: float = 8.0
## The chance that it drops a material. 0.6 means 6 times out of 10.
@export_range(0.0, 1.0) var drop_chance: float = 1.0
## How many materials it can drop. Each one has the chance above.
@export var drops: int = 1
## Half hearts you lose when its attack hits you.
@export var damage: int = 2
@export var wander_speed: float = 20.0
@export var chase_speed: float = 50.0
## How far it can see, in pixels. One tile is 16.
@export var sight: float = 260.0
## How hard your drill pushes it back.
@export var push: float = 30.0
## For the strong ones: the time they need to break one rock.
@export var seconds_per_rock: float = 0.3

## The part of the mine it never leaves. An empty rectangle means anywhere.
var home: Rect2 = Rect2()
var wander_direction: Vector2 = Vector2.ZERO
var time_until_turn: float = 0.0
## The push it gets when you hit it. It fades quickly.
var knockback: Vector2 = Vector2.ZERO
var full_health: float = 0.0
var start_position: Vector2 = Vector2.ZERO
var smash_wait: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var sight_ray: RayCast2D = $SightRay


func _ready() -> void:
	full_health = health
	start_position = position


func _physics_process(delta: float) -> void:
	# The player scene is in a group called "player", so enemies can find it.
	var player: Player = get_tree().get_first_node_in_group("player")
	think(player, delta)

	velocity += knockback
	knockback = knockback.move_toward(Vector2.ZERO, 500.0 * delta)
	move_and_slide()
	if home.has_area():
		position = position.clamp(home.position, home.end)


## The better your raygun, the stronger they are. The mine calls this for each enemy.
func grow_stronger() -> void:
	health *= GameState.enemy_health()
	full_health = health
	chase_speed *= GameState.enemy_speed()
	damage = roundi(damage * GameState.enemy_damage())


## You left: it goes back to its place and gets its health back.
func recover() -> void:
	health = full_health
	position = start_position
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	sprite.modulate = Color.WHITE


## Decides what to do. Every enemy replaces this function with its own.
func think(player: Player, delta: float) -> void:
	if player != null and can_see(player):
		chase(player.position)
	else:
		wander(delta)


func chase(target: Vector2) -> void:
	var direction: Vector2 = position.direction_to(target)
	velocity = direction * chase_speed
	# A tunnel is only one tile wide. When a corner blocks the way,
	# move to the middle of the tile first, to fit through.
	if is_on_wall():
		var tile_middle: Vector2 = (position / TILE).floor() * TILE + Vector2(TILE, TILE) / 2.0
		var offset: Vector2 = tile_middle - position
		if absf(direction.x) > absf(direction.y) and absf(offset.y) > 0.5:
			velocity.y = signf(offset.y) * chase_speed
		elif absf(direction.y) > absf(direction.x) and absf(offset.x) > 0.5:
			velocity.x = signf(offset.x) * chase_speed


## Breaks the rocks it bumped into, one at a time.
func smash_rocks(delta: float) -> void:
	smash_wait -= delta
	if smash_wait > 0.0:
		return
	for i: int in get_slide_collision_count():
		var rock: Rock = get_slide_collision(i).get_collider() as Rock
		if rock != null and rock.breakable:
			rock.smash()
			smash_wait = seconds_per_rock
			return


func wander(delta: float) -> void:
	time_until_turn -= delta
	if time_until_turn <= 0.0:
		time_until_turn = randf_range(0.8, 2.0)
		wander_direction = [Vector2.ZERO, Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT].pick_random()
	velocity = wander_direction * wander_speed


## True when the player is close and no rock is in the way.
func can_see(player: Player) -> bool:
	if position.distance_to(player.position) > sight:
		return false
	sight_ray.target_position = player.position - position
	sight_ray.force_raycast_update()
	return sight_ray.get_collider() == player


## Hurts the player if they are inside this circle.
func strike(player: Player, center: Vector2, radius: float) -> void:
	if player != null and player.position.distance_to(center) < radius:
		player.take_damage(damage, position)


func hit(direction: Vector2, power: float) -> void:
	health -= power
	if health < 0.01:
		for i: int in drops:
			if randf() < drop_chance:
				# Side by side, so you can see them all.
				dropped_loot.emit(position + Vector2(8.0 * i - 4.0 * (drops - 1), 0.0))
		queue_free()
		return
	knockback = direction * push
	modulate = Color(2.0, 2.0, 2.0)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.15)
