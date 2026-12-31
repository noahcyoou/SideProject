class_name Enemy
extends CharacterBody2D
## A creature of the mine. It wanders around, and chases you when it sees you.
## Crawlers and mites use this script. The moles add their own think().

## Sent when you defeat it and it drops something. The mine decides what.
signal dropped_loot(where: Vector2)

const TILE: float = 16.0

@export var health: float = 3.0
## The chance that it drops a material. 0.6 means 6 times out of 10.
@export_range(0.0, 1.0) var drop_chance: float = 0.6
## How many materials it can drop. Each one has the chance above.
@export var drops: int = 1
## Half hearts you lose when it touches you.
@export var damage: int = 1
@export var wander_speed: float = 20.0
@export var chase_speed: float = 50.0
## How far it can see, in pixels. One tile is 16.
@export var sight: float = 100.0
## How hard your drill pushes it back.
@export var push: float = 160.0
## Some creatures live in groups.
@export var group_size: int = 1

var wander_direction: Vector2 = Vector2.ZERO
var time_until_turn: float = 0.0
## The push it gets when you hit it. It fades quickly.
var knockback: Vector2 = Vector2.ZERO

@onready var sprite: Sprite2D = $Sprite2D
@onready var sight_ray: RayCast2D = $SightRay
@onready var touch_area: Area2D = $TouchArea


func _physics_process(delta: float) -> void:
	# The player scene is in a group called "player", so enemies can find it.
	var player: Player = get_tree().get_first_node_in_group("player")
	think(player, delta)

	velocity += knockback
	knockback = knockback.move_toward(Vector2.ZERO, 500.0 * delta)
	move_and_slide()

	for body: Node2D in touch_area.get_overlapping_bodies():
		if body is Player:
			body.take_damage(damage, position)


## Decides where to go. Other enemies replace this function with their own.
func think(player: Player, delta: float) -> void:
	if player != null and can_see(player):
		chase(player.position)
		sprite.modulate = Color(1.0, 0.6, 0.6)
	else:
		wander(delta)
		sprite.modulate = Color.WHITE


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
