class_name Spikes
extends Area2D
## A trap in the floor. The tips show first, then the spikes come up.

const DOWN_SECONDS: float = 1.5
const WARNING_SECONDS: float = 0.5
const UP_SECONDS: float = 0.7

## Half hearts you lose when you stand on them.
@export var damage: int = 1

## Spikes next to each other share the same time, so they move together.
var time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D


func _physics_process(delta: float) -> void:
	time = fmod(time + delta, DOWN_SECONDS + WARNING_SECONDS + UP_SECONDS)
	# The picture has three frames: down, tips, up.
	sprite.frame = 0 if time < DOWN_SECONDS else (1 if time < DOWN_SECONDS + WARNING_SECONDS else 2)
	if sprite.frame == 2:
		for body: Node2D in get_overlapping_bodies():
			if body is Player:
				body.take_damage(damage, position)
