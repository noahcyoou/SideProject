extends Node2D
## Builds a different mine every time.

const ROCK_SCENE: PackedScene = preload("res://missions/mining/rock.tscn")
const TILE: int = 16

## The mine's size, in tiles.
@export var size: Vector2i = Vector2i(44, 56)
## The chance that a rock holds a material. 0.2 means 1 rock in 5.
@export_range(0.0, 1.0) var ore_chance: float = 0.2
## The materials that can appear. Add your own .tres files here.
@export var materials: Array[ItemData] = []
## How deep the top of the mine already is.
@export_range(0.0, 1.0) var start_depth: float = 0.0

@onready var rocks: Node2D = $Rocks
@onready var player: Player = $Player
@onready var exit_zone: InteractZone = $ExitZone
@onready var floor_rect: ColorRect = $Floor


func _ready() -> void:
	# The mission from the board decides what the mine is like.
	var mission: MissionData = GameState.current_mission
	if mission != null:
		size = mission.mine_size
		ore_chance = mission.ore_chance
		start_depth = mission.start_depth

	var start: Vector2i = Vector2i(size.x / 2, 3)
	build(start)

	exit_zone.position = tile_center(start)
	player.position = tile_center(start + Vector2i(0, 2))
	floor_rect.size = Vector2(size * TILE)

	var camera: Camera2D = player.get_node("Camera2D")
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = size.x * TILE
	camera.limit_bottom = size.y * TILE

	exit_zone.used.connect(_on_exit_used)


func build(start: Vector2i) -> void:
	# Noise gives smooth random values, so rocks form blobs and caves
	# instead of being sprinkled everywhere.
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = randi()
	noise.frequency = 0.1

	for y: int in size.y:
		for x: int in size.x:
			var tile: Vector2i = Vector2i(x, y)
			var is_edge: bool = x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1
			if is_edge:
				add_rock(tile, null, false)
			elif tile.distance_to(start) < 4.0:
				continue # Keep the landing area empty.
			elif noise.get_noise_2d(x, y) > -0.1:
				var depth: float = lerpf(start_depth, 1.0, float(y) / size.y)
				add_rock(tile, pick_material(depth), true)


func add_rock(tile: Vector2i, item: ItemData, breakable: bool) -> void:
	var rock: Rock = ROCK_SCENE.instantiate()
	rock.item = item
	rock.breakable = breakable
	rock.position = tile_center(tile)
	rocks.add_child(rock)


## Picks a material for this depth, or null for plain rock.
func pick_material(depth: float) -> ItemData:
	if randf() > ore_chance:
		return null

	var total: float = 0.0
	for item: ItemData in materials:
		if depth >= item.min_depth:
			total += item.weight

	# Like a wheel of fortune: a bigger weight takes a bigger slice.
	var roll: float = randf() * total
	for item: ItemData in materials:
		if depth >= item.min_depth:
			roll -= item.weight
			if roll <= 0.0:
				return item
	return null


func tile_center(tile: Vector2i) -> Vector2:
	return Vector2(tile * TILE) + Vector2(TILE, TILE) / 2.0


func _on_exit_used() -> void:
	GameState.finish_mission()
	get_tree().change_scene_to_file("res://ship/ship.tscn")
