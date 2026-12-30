class_name Customer
extends Node2D
## An alien who walks to your register, waits for you, then leaves.

## Sent when the customer reaches the register.
signal arrived
## Sent when nobody served them in time.
signal gave_up
## Sent when they are out of the ship.
signal left

enum State { WALKING_IN, WAITING, TALKING, WALKING_OUT }

@export var speed: float = 70.0
## How long they wait at the register, in seconds.
@export var patience: float = 15.0

var species: SpeciesData = null
## The material they want to buy, or null.
var wanted: ItemData = null
## What they ask you to find, or null.
var request: CustomerRequest = null

var state: State = State.WALKING_IN
var register_position: Vector2 = Vector2.ZERO
var door_position: Vector2 = Vector2.ZERO
var time_left: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var speech: Label = $Speech


func _ready() -> void:
	sprite.modulate = species.color
	speech.text = ""
	position = door_position


func _physics_process(delta: float) -> void:
	match state:
		State.WALKING_IN:
			if walk_to(register_position, delta):
				state = State.WAITING
				time_left = patience
				arrived.emit()
		State.WAITING:
			time_left -= delta
			if time_left <= 0.0:
				say("Nobody here? Too bad.")
				gave_up.emit()
		State.TALKING:
			time_left -= delta
			if time_left <= 0.0:
				speech.text = ""
				state = State.WALKING_OUT
		State.WALKING_OUT:
			if walk_to(door_position, delta):
				left.emit()
				queue_free()


## Returns true when they are there.
func walk_to(target: Vector2, delta: float) -> bool:
	position = position.move_toward(target, speed * delta)
	return position == target


func is_waiting() -> bool:
	return state == State.WAITING


## Says one last thing, then leaves.
func say(text: String, color: Color = Color.WHITE) -> void:
	speech.text = text
	speech.modulate = color
	state = State.TALKING
	time_left = 2.0
