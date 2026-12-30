extends Node2D

# "@onready" waits until the scene is ready, then finds the child node named "Label".
@onready var label: Label = $Label


# Godot calls _ready() once, when this node and its children are ready.
func _ready() -> void:
	label.text = "I love Bacon"


# Godot calls this when a key or button is pressed and nothing else used it.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		get_tree().change_scene_to_file("res://ship/ship.tscn")
