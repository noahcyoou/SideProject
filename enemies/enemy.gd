class_name Enemy
extends CharacterBody2D
## A creature of the mine. It wanders around, and chases you when it sees you.

## Sent when you defeat it and it drops something. The mine decides what.
signal dropped_loot(where: Vector2)

@export var health: int = 3
## The chance that it drops a material. 0.6 means 6 times out of 10.
@export_range(0.0, 1.0) var drop_chance: float = 0.6
## Half hearts you lose when it touches you.
@export var damage: int = 1
@export var wander_speed: float = 20.0
@export var chase_speed: float = 50.0
## How far it can see, in pixels. One tile is 16.
@export var sight: float = 100.0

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
	if player != null and can_see(player):
		velocity = position.direction_to(player.position) * chase_speed
		sprite.modulate = Color(1.0, 0.6, 0.6)
	else:
		wander(delta)
		sprite.modulate = Color.WHITE

	velocity += knockback
	knockback = knockback.move_toward(Vector2.ZERO, 500.0 * delta)
	move_and_slide()

	for body: Node2D in touch_area.get_overlapping_bodies():
		if body is Player:
			body.take_damage(damage, position)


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


func hit(direction: Vector2) -> void:
	health -= 1
	if health <= 0:
		if randf() < drop_chance:
			dropped_loot.emit(position)
		queue_free()
		return
	knockback = direction * 160.0
	modulate = Color(2.0, 2.0, 2.0)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.15)
