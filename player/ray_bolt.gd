class_name RayBolt
extends Area2D
## One shot of the raygun. It stops at the first enemy or rock.

@export var speed: float = 320.0
## How far it flies, in pixels. One tile is 16.
@export var reach: float = 150.0

var direction: Vector2 = Vector2.RIGHT
var power: float = 2.0
var flown: float = 0.0


func _ready() -> void:
	rotation = direction.angle()
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	flown += speed * delta
	if flown >= reach:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	# It starts next to you, and it only hits one thing.
	if body is Player or is_queued_for_deletion():
		return
	if body is Enemy:
		body.hit(direction, power)
	queue_free()
