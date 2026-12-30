class_name Pickup
extends Area2D
## A material on the ground. Walk over it to pick it up.

var item: ItemData = null

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	sprite.modulate = item.color
	body_entered.connect(_on_body_entered)

	# Float up and down forever, so you notice it.
	var tween: Tween = create_tween().set_loops()
	tween.tween_property(sprite, "position:y", -3.0, 0.4)
	tween.tween_property(sprite, "position:y", 0.0, 0.4)


func _on_body_entered(body: Node2D) -> void:
	# When the backpack is full, it stays on the ground.
	if body is Player and GameState.add_to_backpack(item):
		queue_free()
