class_name Customer
extends Node2D
## An alien who looks at your display case, lines up at the register, then leaves.
## The customer only moves and talks. The shop decides everything else.

## Sent when they have looked long enough and must decide.
signal finished_looking(customer: Customer)
## Sent when they waited in line for too long.
signal gave_up(customer: Customer)
## Sent when they are out of the ship.
signal left(customer: Customer)

enum State { ARRIVING, LOOKING, IN_LINE, TALKING, LEAVING }

@export var speed: float = 70.0
## How long they wait in line, in seconds.
@export var patience: float = 25.0

var species: SpeciesData = null
## True when they came to ask you for something, not to buy.
var is_asking: bool = false
## True when they only look at things they accept to pay for.
var is_sure_to_buy: bool = false
## What they took from the display case, or null, and the price they saw.
var carrying: ItemData = null
var price: int = 0

var state: State = State.ARRIVING
## Where they are walking to.
var target: Vector2 = Vector2.ZERO
var door_position: Vector2 = Vector2.ZERO
var time_left: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
## Text on their right, for the line at the register.
@onready var speech: Label = $Speech
## Short text under them, for the display case.
@onready var thought: Label = $Thought


func _ready() -> void:
	sprite.modulate = species.color
	speech.text = ""
	thought.text = ""
	position = door_position


func _physics_process(delta: float) -> void:
	if state != State.TALKING:
		position = position.move_toward(target, speed * delta)

	match state:
		State.ARRIVING:
			if position == target:
				state = State.LOOKING
				time_left = randf_range(2.0, 4.0)
				thought.text = "Hmm..."
		State.LOOKING:
			time_left -= delta
			if time_left <= 0.0:
				finished_looking.emit(self)
		State.IN_LINE:
			if position == target:
				thought.text = "" # It would cover the next one in line.
			time_left -= delta
			if time_left <= 0.0:
				gave_up.emit(self)
		State.TALKING:
			time_left -= delta
			if time_left <= 0.0:
				speech.text = ""
				thought.text = ""
				target = door_position
				state = State.LEAVING
		State.LEAVING:
			if position == target:
				left.emit(self)
				queue_free()


func join_line() -> void:
	state = State.IN_LINE
	time_left = patience


## Says one last thing, then leaves. "label" is either speech or thought.
func say_and_leave(label: Label, text: String, color: Color = Color.WHITE) -> void:
	speech.text = ""
	thought.text = ""
	label.text = text
	label.modulate = color
	state = State.TALKING
	time_left = 1.8
