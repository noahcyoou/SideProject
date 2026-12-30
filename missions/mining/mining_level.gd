extends Node2D
## Builds a different mine every time.

const ROCK_SCENE: PackedScene = preload("res://missions/mining/rock.tscn")
const ENEMY_SCENE: PackedScene = preload("res://enemies/crawler.tscn")
const PICKUP_SCENE: PackedScene = preload("res://items/pickup.tscn")
const TILE: int = 16
## Enemies drop what you would find this much deeper, so it's often rarer.
const LOOT_DEPTH_BONUS: float = 0.3
## Enemies start at least this many tiles away from you.
const SAFE_TILES: float = 10.0

## The mine's size, in tiles.
@export var size: Vector2i = Vector2i(44, 56)
## The chance that a rock holds a material. 0.2 means 1 rock in 5.
@export_range(0.0, 1.0) var ore_chance: float = 0.2
## The materials that can appear. Add your own .tres files here.
@export var materials: Array[ItemData] = []
## How deep the top of the mine already is.
@export_range(0.0, 1.0) var start_depth: float = 0.0
@export var enemy_count: int = 5

## The tiles without rock, where enemies can appear.
var empty_tiles: Array[Vector2i] = []

@onready var rocks: Node2D = $Rocks
@onready var enemies: Node2D = $Enemies
@onready var hud: CanvasLayer = $Hud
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
		enemy_count = mission.enemy_count

	var start: Vector2i = Vector2i(size.x / 2, 3)
	build(start)
	add_enemies(start)

	exit_zone.position = tile_center(start)
	player.position = tile_center(start + Vector2i(0, 2))
	floor_rect.size = Vector2(size * TILE)

	var camera: Camera2D = player.get_node("Camera2D")
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = size.x * TILE
	camera.limit_bottom = size.y * TILE

	exit_zone.used.connect(_on_exit_used)
	player.died.connect(_on_player_died)
	hud.follow_health(player)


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
				var item: ItemData = null
				if randf() < ore_chance:
					item = pick_material(depth_at(y))
				add_rock(tile, item, true)
			else:
				empty_tiles.append(tile)


func add_enemies(start: Vector2i) -> void:
	empty_tiles.shuffle()
	for tile: Vector2i in empty_tiles:
		if enemies.get_child_count() >= enemy_count:
			return
		if tile.distance_to(start) >= SAFE_TILES:
			var enemy: Enemy = ENEMY_SCENE.instantiate()
			enemy.position = tile_center(tile)
			enemy.dropped_loot.connect(drop_loot)
			enemies.add_child(enemy)


func add_rock(tile: Vector2i, item: ItemData, breakable: bool) -> void:
	var rock: Rock = ROCK_SCENE.instantiate()
	rock.item = item
	rock.breakable = breakable
	rock.position = tile_center(tile)
	rocks.add_child(rock)


func drop_loot(where: Vector2) -> void:
	var pickup: Pickup = PICKUP_SCENE.instantiate()
	pickup.item = pick_material(minf(depth_at(where.y / TILE) + LOOT_DEPTH_BONUS, 1.0))
	pickup.position = where
	add_child(pickup)


## How deep a row of tiles is: 0 is the surface, 1 is the deepest.
func depth_at(row: float) -> float:
	return lerpf(start_depth, 1.0, row / size.y)


## Picks a random material that exists at this depth.
func pick_material(depth: float) -> ItemData:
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


func _on_player_died() -> void:
	GameState.fail_mission()
	# Stop everything for a moment, so you can see what happened.
	player.set_physics_process(false)
	exit_zone.set_process_unhandled_input(false)
	enemies.process_mode = Node.PROCESS_MODE_DISABLED
	player.modulate = Color(1.0, 0.3, 0.3)
	await get_tree().create_timer(1.0).timeout
	get_tree().change_scene_to_file("res://ship/ship.tscn")
