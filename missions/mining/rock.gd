class_name Rock
extends StaticBody2D
## One block of the mine. It can hold a material, or nothing.

## Sent when the rock breaks but your backpack is full.
signal dropped_item(item: ItemData, where: Vector2)

## The material inside. Empty means plain rock.
var item: ItemData = null
## The edges of the mine can't be broken.
var breakable: bool = true
var hits_left: float = 1.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var ore: Sprite2D = $Ore


func _ready() -> void:
	ore.visible = item != null
	if item != null:
		ore.modulate = item.color
		hits_left = item.hits
	if not breakable:
		sprite.modulate = Color(0.4, 0.4, 0.5)


func hit(power: float) -> void:
	if not breakable:
		return
	hits_left -= power
	if hits_left > 0.01:
		flash()
		return
	# With no room left, the material falls on the ground.
	if item != null and not GameState.add_to_backpack(item):
		dropped_item.emit(item, position)
	queue_free()


## An enemy broke it: the material always falls on the ground.
func smash() -> void:
	if item != null:
		dropped_item.emit(item, position)
	queue_free()


## Turns bright for a moment, so you can see that the hit worked.
func flash() -> void:
	modulate = Color(1.8, 1.8, 1.8)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.15)
