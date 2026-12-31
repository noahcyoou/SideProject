class_name Stone
extends Area2D
## A stone thrown by a mole miner. It breaks on you or on the rocks.

@export var speed: float = 130.0
@export var damage: int = 2

var direction: Vector2 = Vector2.RIGHT


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	rotation += 10.0 * delta


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		body.take_damage(damage, position)
	queue_free()
