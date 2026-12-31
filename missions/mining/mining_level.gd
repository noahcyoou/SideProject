extends Node2D
## Builds a different mine every time.

const ROCK_SCENE: PackedScene = preload("res://missions/mining/rock.tscn")
const LEAPER_SCENE: PackedScene = preload("res://enemies/leaper.tscn")
const STONE_SCENE: PackedScene = preload("res://enemies/stone.tscn")
const PICKUP_SCENE: PackedScene = preload("res://items/pickup.tscn")
const DEATH_SCENE: PackedScene = preload("res://missions/death_screen.tscn")
const TILE: int = 16
## Enemies drop what you would find this much deeper, so fighting pays better than digging.
const LOOT_DEPTH_BONUS: float = 0.5
## Enemies start at least this many tiles away from you, so none sees you right away.
const SAFE_TILES: float = 13.0
## One enemy out of three starts closer than this, so you meet some early.
const NEAR_TILES: float = 19.0
## Two enemies never start closer to each other than this.
const APART_TILES: float = 7.0
## Rocks near the ship hold few materials. From this many tiles, they hold the normal amount.
const RICH_TILES: float = 18.0

## The mine's size, in tiles.
@export var size: Vector2i = Vector2i(44, 56)
## How much of the mine is rock. The rest is open caves.
@export_range(0.0, 1.0) var rock_amount: float = 0.48
## The chance that a rock holds a material. 0.2 means 1 rock in 5.
@export_range(0.0, 1.0) var ore_chance: float = 0.15
## The materials that can appear. Add your own .tres files here.
@export var materials: Array[ItemData] = []
## How deep the top of the mine already is.
@export_range(0.0, 1.0) var start_depth: float = 0.0
## Enemy scene -> how many.
@export var enemy_list: Dictionary[PackedScene, int] = {LEAPER_SCENE: 3}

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
		rock_amount = mission.rock_amount
		ore_chance = mission.ore_chance
		start_depth = mission.start_depth
		enemy_list = mission.enemies

	var start: Vector2i = Vector2i(size.x / 2, 3)
	build(start)
	add_enemies(start + Vector2i(0, 2))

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
	# A new random number each time, so no two mines are the same.
	noise.seed = randi()
	noise.frequency = 0.08
	var limit: float = rock_limit(noise)

	for y: int in size.y:
		for x: int in size.x:
			var tile: Vector2i = Vector2i(x, y)
			var is_edge: bool = x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1
			if is_edge:
				add_rock(tile, null, false)
			elif tile.distance_to(start) < 4.0:
				continue # Keep the landing area empty.
			elif noise.get_noise_2d(x, y) > limit:
				var item: ItemData = null
				var richness: float = clampf(tile.distance_to(start) / RICH_TILES, 0.0, 1.0)
				# Multiplying it by itself keeps it low for longer.
				if randf() < ore_chance * richness * richness:
					item = pick_material(depth_at(y))
				add_rock(tile, item, true)
			else:
				empty_tiles.append(tile)


## Finds the noise value that turns the right part of the mine into rock.
## Without this, some mines would be almost full and others almost empty.
func rock_limit(noise: FastNoiseLite) -> float:
	var values: Array[float] = []
	for y: int in size.y:
		for x: int in size.x:
			values.append(noise.get_noise_2d(x, y))
	values.sort()
	return values[int((values.size() - 1) * (1.0 - rock_amount))]


## True when the eight tiles around it are empty too. Big enemies need the room.
func has_room(tile: Vector2i) -> bool:
	for y: int in [-1, 0, 1]:
		for x: int in [-1, 0, 1]:
			if not empty_tiles.has(tile + Vector2i(x, y)):
				return false
	return true


func add_enemies(player_tile: Vector2i) -> void:
	# One entry per enemy, in a random order, so you never know what comes first.
	var waiting: Array[PackedScene] = []
	for enemy_scene: PackedScene in enemy_list:
		for i: int in enemy_list[enemy_scene]:
			waiting.append(enemy_scene)
	waiting.shuffle()
	var near_left: int = ceili(waiting.size() / 3.0)

	empty_tiles.shuffle()
	var used: Array[Vector2i] = []
	# First the ones close to you, then the ones far away.
	for near: bool in [true, false]:
		for tile: Vector2i in empty_tiles:
			if waiting.is_empty() or (near and near_left == 0):
				break
			var distance: float = tile.distance_to(player_tile)
			if distance < SAFE_TILES or (distance < NEAR_TILES) != near or not has_room(tile):
				continue
			# Spread them out, so you don't meet them all at once.
			if used.any(func(other: Vector2i) -> bool: return other.distance_to(tile) < APART_TILES):
				continue
			used.append(tile)
			add_enemy(waiting.pop_back(), tile_center(tile))
			near_left -= 1


func add_enemy(enemy_scene: PackedScene, where: Vector2) -> Enemy:
	var enemy: Enemy = enemy_scene.instantiate()
	enemy.position = where
	enemy.dropped_loot.connect(drop_loot)
	if enemy is MoleMiner:
		enemy.threw_stone.connect(add_stone)
	enemies.add_child(enemy)
	return enemy


func add_stone(where: Vector2, direction: Vector2, damage: int) -> void:
	var stone: Stone = STONE_SCENE.instantiate()
	stone.position = where
	stone.direction = direction
	stone.damage = damage
	add_child(stone)


func add_rock(tile: Vector2i, item: ItemData, breakable: bool) -> void:
	var rock: Rock = ROCK_SCENE.instantiate()
	rock.item = item
	rock.breakable = breakable
	rock.position = tile_center(tile)
	rock.dropped_item.connect(drop_item)
	rocks.add_child(rock)


func drop_loot(where: Vector2) -> void:
	var depth: float = minf(depth_at(where.y / TILE) + LOOT_DEPTH_BONUS, 1.0)
	# Pick two and keep the most valuable, so beating an enemy is worth the danger.
	var first: ItemData = pick_material(depth)
	var second: ItemData = pick_material(depth)
	drop_item(first if first.price > second.price else second, where)


## Puts a material on the ground.
func drop_item(item: ItemData, where: Vector2) -> void:
	var pickup: Pickup = PICKUP_SCENE.instantiate()
	pickup.item = item
	pickup.position = where
	# Wait for the end of the frame: new areas can't be added in the middle of a collision.
	add_child.call_deferred(pickup)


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
	# Copy the backpack first: failing the mission empties it.
	var lost: Dictionary[ItemData, int] = GameState.backpack.duplicate()
	GameState.fail_mission()
	# The mine stands still while you watch the death scene.
	player.set_physics_process(false)
	exit_zone.set_process_unhandled_input(false)
	enemies.process_mode = Node.PROCESS_MODE_DISABLED
	hud.hide()

	var death_screen: DeathScreen = DEATH_SCENE.instantiate()
	add_child(death_screen)
	death_screen.play(player, lost)
	await death_screen.finished
	get_tree().change_scene_to_file("res://ship/ship.tscn")
