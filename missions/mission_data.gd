class_name MissionData
extends Resource
## One mission on the bulletin board. Each .tres file is one mission.

@export var title: String = "New mission"
@export_multiline var description: String = ""
## The level you need before you can take it.
@export var required_level: int = 1
## How many materials you must bring back to complete it.
@export var goal: int = 8
## The XP you get for completing it.
@export var xp: int = 30
## The scene to play.
@export_file("*.tscn") var scene: String = "res://missions/mining/mining_level.tscn"

@export_group("Mine")
@export var mine_size: Vector2i = Vector2i(44, 56)
@export_range(0.0, 1.0) var ore_chance: float = 0.2
## Which enemies live there: enemy scene -> how many.
@export var enemies: Dictionary[PackedScene, int] = {}
## How deep the top of the mine already is. Deeper means rarer materials.
@export_range(0.0, 1.0) var start_depth: float = 0.0
