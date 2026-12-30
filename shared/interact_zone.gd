class_name InteractZone
extends Area2D
## A spot where the player can press E to do something.

## Sent when the player presses E here.
signal used

@export var prompt: String = "E: Use"

var player_is_here: bool = false

@onready var prompt_label: Label = $Prompt


func _ready() -> void:
	prompt_label.text = prompt
	prompt_label.hide()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if player_is_here and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		used.emit()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		player_is_here = true
		prompt_label.show()


func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		player_is_here = false
		prompt_label.hide()
