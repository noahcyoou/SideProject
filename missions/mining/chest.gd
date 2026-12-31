class_name Chest
extends InteractZone
## A treasure chest. It stays locked until every enemy of the cave is beaten.

const OPEN_PICTURE: Texture2D = preload("res://missions/mining/chest_open.png")
const LOCKED_COLOR: Color = Color(0.55, 0.5, 0.6)

## How many materials are inside.
var amount: int = 3
var is_locked: bool = true
var is_empty: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	super()
	sprite.modulate = LOCKED_COLOR
	prompt_label.text = "Locked: beat the enemies"


func unlock() -> void:
	is_locked = false
	sprite.modulate = Color.WHITE
	prompt_label.text = "E: Open"
	# A little hop, so you notice it.
	var hop: Tween = create_tween()
	hop.tween_property(sprite, "position:y", -10.0, 0.12)
	hop.tween_property(sprite, "position:y", 0.0, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func take_out() -> void:
	is_empty = true
	sprite.texture = OPEN_PICTURE
	prompt_label.hide()
