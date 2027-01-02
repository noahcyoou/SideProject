class_name RecipeData
extends Resource
## Something the weaponsmith can make for you. Each .tres file in this folder is one.
## Open a .tres file in Godot to change it without touching code.

@export var display_name: String = "New recipe"
## One short line that says what it does.
@export var description: String = ""
@export var icon: Texture2D = null
## Off: you keep it forever, like the raygun.
## On: it takes one place in your backpack, you can use it once, and you lose it when you die.
@export var is_used_up: bool = false

@export_group("Recipe")
## The level that unlocks it.
@export var needed_level: int = 1
@export var price: int = 50
## Material -> how many it needs.
@export var materials: Dictionary[ItemData, int] = {}
