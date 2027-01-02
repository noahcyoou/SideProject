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
## How many caves it has.
@export var rooms: int = 6
## How many enemies: in the caves next to the ship, and in the deepest ones.
@export var enemies_per_room: Vector2i = Vector2i(1, 3)
## The fewest and the most rocks with a material in one cave.
@export var ore_per_room: Vector2i = Vector2i(2, 4)
## Which enemies live there: enemy scene -> how common it is.
@export var enemies: Dictionary[PackedScene, int] = {}
## The mini boss waiting in the last cave, and how much health it has.
@export var boss: PackedScene = preload("res://enemies/boulder_boss.tscn")
@export var boss_health: float = 26.0
## How many small enemies help the boss. New ones come each time it gets up.
@export var boss_helpers: int = 2
## How deep the first cave already is. Deeper means rarer materials.
@export_range(0.0, 1.0) var start_depth: float = 0.0
