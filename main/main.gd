extends Node2D

# "@onready" waits until the scene is ready, then finds the child node named "Label".
@onready var label: Label = $Label
@onready var continue_button: Button = $Buttons/Continue
@onready var new_game_button: Button = $Buttons/NewGame

var asked_to_erase: bool = false


# Godot calls _ready() once, when this node and its children are ready.
func _ready() -> void:
	label.text = "I love Bacon"
	Settings.load_and_apply()
	continue_button.pressed.connect(_on_continue_pressed)
	new_game_button.pressed.connect(_on_new_game_pressed)
	show_buttons()


func show_buttons() -> void:
	continue_button.visible = GameState.has_save()
	if continue_button.visible:
		continue_button.grab_focus()
	else:
		new_game_button.grab_focus()


func _on_continue_pressed() -> void:
	if GameState.load_game():
		start()
	else:
		label.text = "Sorry, this save can't be read."
		show_buttons()


func _on_new_game_pressed() -> void:
	# Ask once before replacing an existing game.
	if GameState.has_save() and not asked_to_erase:
		asked_to_erase = true
		new_game_button.text = "Erase your save? Press again"
		return
	GameState.new_game()
	start()


func start() -> void:
	get_tree().change_scene_to_file("res://ship/ship.tscn")
