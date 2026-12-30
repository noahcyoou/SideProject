extends Node2D

# "@onready" waits until the scene is ready, then finds the child node named "Label".
@onready var label: Label = $Label


# Godot calls _ready() once, when this node and its children are ready.
func _ready() -> void:
	label.text = "I love Bacon"
