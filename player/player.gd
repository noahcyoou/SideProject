class_name Player
extends CharacterBody2D

signal health_changed
signal died

## After a hit, nothing can hurt you for this long.
@export var safe_seconds: float = 1.0

var facing: Vector2 = Vector2.DOWN
var time_until_next_hit: float = 0.0
var drill_size: float = 1.0
## Counted in half hearts.
var health: int = 1
var safe_time_left: float = 0.0
## The push you get when something hurts you. It fades quickly.
var knockback: Vector2 = Vector2.ZERO

@onready var mining_ray: RayCast2D = $MiningRay
@onready var sprite: Sprite2D = $Sprite2D
@onready var drill: Sprite2D = $Drill
@onready var attack_area: Area2D = $AttackArea


func _ready() -> void:
	health = GameState.max_health()
	# Each new version of the drill is bigger, and reaches a bit further.
	var version: int = GameState.upgrade_version(GameState.DRILL_POWER)
	drill_size = 1.0 + 0.5 * version
	drill.scale = Vector2.ONE * drill_size
	face(facing)


# Godot calls this about 60 times per second. "delta" is the time since the last call.
func _physics_process(delta: float) -> void:
	# get_vector() reads the four actions and gives one direction.
	# Its length is never more than 1, so diagonals are not faster.
	var direction: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# Your boots decide your speed, in pixels per second.
	velocity = direction * GameState.value_of(GameState.BOOTS) + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 600.0 * delta)
	move_and_slide()

	if direction != Vector2.ZERO:
		face(direction)

	# Blink while nothing can hurt you.
	safe_time_left = maxf(safe_time_left - delta, 0.0)
	modulate.a = 0.4 if fmod(safe_time_left, 0.2) > 0.1 else 1.0

	time_until_next_hit -= delta
	if Input.is_action_pressed("mine") and time_until_next_hit <= 0.0:
		# Adding, instead of setting, keeps the tiny bit of time left over.
		# Without it, a small speed upgrade would change nothing.
		time_until_next_hit = maxf(time_until_next_hit, -delta) + 1.0 / GameState.value_of(GameState.DRILL_SPEED)
		use_drill()


## Turns toward the closest of the four directions.
func face(direction: Vector2) -> void:
	if absf(direction.x) > absf(direction.y):
		facing = Vector2(signf(direction.x), 0.0)
	else:
		facing = Vector2(0.0, signf(direction.y))
	var extra: float = (drill_size - 1.0) * 8.0
	mining_ray.target_position = facing * (14.0 + extra)
	attack_area.position = facing * (12.0 + extra)
	drill.position = facing * (8.0 + extra / 2.0)
	drill.rotation = facing.angle()


## Hits what is in front of the player: enemies first, then rock.
func use_drill() -> void:
	var power: float = GameState.value_of(GameState.DRILL_POWER)
	var enemies: Array[Node2D] = attack_area.get_overlapping_bodies()
	if not enemies.is_empty():
		for enemy: Node2D in enemies:
			if enemy is Enemy:
				enemy.hit(facing, power)
		return

	mining_ray.force_raycast_update()
	var target: Object = mining_ray.get_collider()
	if target is Rock:
		target.hit(power)


## Gives health back, but never more than full. It is counted in half hearts.
func heal(amount: int) -> void:
	if health <= 0:
		return
	health = mini(health + amount, GameState.max_health())
	health_changed.emit()
	# A green flash shows that it worked.
	sprite.modulate = Color(0.4, 2.0, 0.6)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.6)


func take_damage(amount: int, from: Vector2) -> void:
	if safe_time_left > 0.0 or health <= 0:
		return
	health = maxi(health - amount, 0)
	safe_time_left = safe_seconds
	knockback = from.direction_to(position) * 180.0
	health_changed.emit()
	if health == 0:
		died.emit()
