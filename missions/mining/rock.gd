class_name Rock
extends StaticBody2D
## One block of the mine. It can hold a material, or nothing.

## The material inside. Empty means plain rock.
var item: ItemData = null
## The edges of the mine can't be broken.
var breakable: bool = true
var hits_left: int = 1

@onready var sprite: Sprite2D = $Sprite2D
@onready var ore: Sprite2D = $Ore


func _ready() -> void:
	ore.visible = item != null
	if item != null:
		ore.modulate = item.color
		hits_left = item.hits
	if not breakable:
		sprite.modulate = Color(0.4, 0.4, 0.5)


func hit() -> void:
	if not breakable:
		return
	# Keep the material in the rock when there is no room for it.
	if item != null and GameState.is_backpack_full():
		return
	hits_left -= 1
	if hits_left > 0:
		flash()
		return
	if item != null:
		GameState.add_to_backpack(item)
	queue_free()


## Turns bright for a moment, so you can see that the hit worked.
func flash() -> void:
	modulate = Color(1.8, 1.8, 1.8)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.15)
