extends ColorRect
## A window in the ship. The sun crosses it while your shop is open,
## so you can guess how much time is left.

const DAWN: Color = Color(0.55, 0.35, 0.45)
const NOON: Color = Color(0.4, 0.65, 0.9)
const DUSK: Color = Color(0.6, 0.28, 0.25)
const NIGHT: Color = Color(0.05, 0.05, 0.15)

@export var shop: Shop

@onready var sun: Sprite2D = $Sun
@onready var stars: Node2D = $Stars


func _process(_delta: float) -> void:
	# After the shop closes, it stays night until you sleep.
	var is_night: bool = not shop.is_open and not GameState.can_open_shop and GameState.can_sleep
	sun.visible = not is_night
	stars.visible = is_night
	if is_night:
		color = NIGHT
		return

	var progress: float = shop.day_progress() if shop.is_open else 0.0
	sun.position.x = lerpf(14.0, size.x - 14.0, progress)
	# sin() goes up then down, like the path of the sun.
	sun.position.y = size.y - 4.0 - sin(progress * PI) * (size.y - 14.0)

	if progress < 0.5:
		color = DAWN.lerp(NOON, minf(progress * 4.0, 1.0))
	else:
		color = NOON.lerp(DUSK, maxf(progress * 4.0 - 3.0, 0.0))
