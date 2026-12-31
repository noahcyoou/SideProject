class_name DeathScreen
extends Node2D
## What you see when you die: the mine goes dark, only you are left,
## and you read what you lost. Then you wake up on your ship.

## Sent when you press the button to continue.
signal finished

const FALL_SECONDS: float = 0.6
const DARK_SECONDS: float = 1.4
## The camera ends a bit above you, so the text fits over your body.
const CAMERA_OFFSET: Vector2 = Vector2(0, -80)

var can_continue: bool = false

@onready var darkness: ColorRect = $Darkness
@onready var words: CanvasLayer = $Words
@onready var title: Label = $Words/Title
@onready var lost_label: Label = $Words/Lost
@onready var worth_label: Label = $Words/Worth
@onready var hint: Label = $Words/Hint


## "lost" is what was in your backpack: material -> how many.
func play(player: Player, lost: Dictionary[ItemData, int]) -> void:
	write(lost)
	position = player.position
	# The darkness covers the mine, but not you.
	z_index = 9
	player.z_index = 10
	player.modulate = Color(1.0, 0.45, 0.45)

	# Let the camera leave the edges of the mine, without a jump.
	var camera: Camera2D = player.get_node("Camera2D")
	var center: Vector2 = camera.get_screen_center_position()
	camera.limit_left = -100000
	camera.limit_top = -100000
	camera.limit_right = 100000
	camera.limit_bottom = 100000
	camera.offset = center - player.position

	# A tween changes values smoothly over time. These four happen together.
	var fall: Tween = create_tween().set_parallel()
	fall.tween_property(player.get_node("Sprite2D"), "rotation", PI / 2.0, FALL_SECONDS).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	fall.tween_property(player.drill, "position", Vector2(16, 6), FALL_SECONDS)
	fall.tween_property(darkness, "color:a", 1.0, DARK_SECONDS)
	fall.tween_property(camera, "offset", CAMERA_OFFSET, DARK_SECONDS).set_trans(Tween.TRANS_SINE)
	await fall.finished

	# Then the words appear one after the other.
	words.show()
	var appear: Tween = create_tween()
	for label: Label in [title, lost_label, worth_label, hint]:
		label.modulate.a = 0.0
		appear.tween_property(label, "modulate:a", 1.0, 0.5)
	await appear.finished
	can_continue = true


func write(lost: Dictionary[ItemData, int]) -> void:
	var parts: PackedStringArray = []
	var worth: int = 0
	for item: ItemData in lost:
		parts.append("%s x%d" % [item.display_name, lost[item]])
		worth += item.price * lost[item]
	if parts.is_empty():
		lost_label.text = "Your backpack was empty."
		worth_label.text = ""
	else:
		lost_label.text = "You lost:  " + "   ".join(parts)
		worth_label.text = "Worth %d money. All of it is gone." % worth


func _unhandled_input(event: InputEvent) -> void:
	if can_continue and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		can_continue = false
		get_viewport().set_input_as_handled()
		finished.emit()
