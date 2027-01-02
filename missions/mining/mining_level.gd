extends Node2D
## Builds a different mine every time: connected caves, one screen each.
## You go from cave to cave. The enemies of a cave wake up when you enter it.

const ROCK_SCENE: PackedScene = preload("res://missions/mining/rock.tscn")
const LEAPER_SCENE: PackedScene = preload("res://enemies/leaper.tscn")
const STONE_SCENE: PackedScene = preload("res://enemies/stone.tscn")
const BOULDER_SCENE: PackedScene = preload("res://enemies/boulder.tscn")
const SMALL_BOULDER_SCENE: PackedScene = preload("res://enemies/small_boulder.tscn")
const HELPER_SCENE: PackedScene = preload("res://enemies/rock_mite.tscn")
const BOLT_SCENE: PackedScene = preload("res://player/ray_bolt.tscn")
const PICKUP_SCENE: PackedScene = preload("res://items/pickup.tscn")
const CHEST_SCENE: PackedScene = preload("res://missions/mining/chest.tscn")
const TELEPORTER_SCENE: PackedScene = preload("res://missions/mining/teleporter.tscn")
const SPIKES_SCENE: PackedScene = preload("res://missions/mining/spikes.tscn")
const DEATH_SCENE: PackedScene = preload("res://missions/death_screen.tscn")
const TILE: int = 16
## Enemies and chests give what you would find this much deeper, so danger pays better than digging.
const LOOT_DEPTH_BONUS: float = 0.5
## Enemies start at least this many tiles away from the openings.
const SAFE_TILES: float = 8.0
## Two enemies never start closer to each other than this.
const APART_TILES: float = 5.0
## You get a moment to look around before the enemies wake up.
const WAKE_SECONDS: float = 0.6
const CAMERA_SECONDS: float = 0.35
## Half hearts you get back for clearing a cave. It rewards going deeper.
const HEAL_PER_ROOM: int = 2
const CHEST_CHANCE: float = 0.45
## Loot is the most valuable of this many random picks. More picks means better loot.
const ENEMY_PICKS: int = 2
const CHEST_PICKS: int = 5
## How long the light beam lasts when you teleport.
const TELEPORT_SECONDS: float = 0.6
const SPIKES_CHANCE: float = 0.6

## How many caves.
@export var room_count: int = 6
## How many enemies: in the caves next to the ship, and in the deepest ones.
@export var enemies_per_room: Vector2i = Vector2i(1, 3)
## The fewest and the most rocks with a material in one cave.
@export var ore_per_room: Vector2i = Vector2i(2, 4)
## The materials that can appear. Add your own .tres files here.
@export var materials: Array[ItemData] = []
## How deep the first cave already is.
@export_range(0.0, 1.0) var start_depth: float = 0.0
## Enemy scene -> how common it is.
@export var enemy_list: Dictionary[PackedScene, int] = {LEAPER_SCENE: 1}
## The mini boss of the last cave, and what it drops.
@export var boss_scene: PackedScene = preload("res://enemies/boulder_boss.tscn")
@export var boss_health: float = 26.0
@export var boss_helpers: int = 2
@export var boss_reward: ItemData = preload("res://items/titan_core.tres")

var rooms: Array[MineRoom] = []
var current_room: MineRoom = null
## The tiles of the last cave where a helper of the boss can appear.
var helper_tiles: Array[Vector2i] = []
var camera_tween: Tween = null

@onready var rocks: Node2D = $Rocks
@onready var enemies: Node2D = $Enemies
@onready var traps: Node2D = $Traps
@onready var hud: CanvasLayer = $Hud
@onready var map: MineMap = $Hud/Map
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var player: Player = $Player
@onready var exit_zone: InteractZone = $ExitZone
@onready var floor_rect: ColorRect = $Floor


func _ready() -> void:
	# The mission from the board decides what the mine is like.
	var mission: MissionData = GameState.current_mission
	if mission != null:
		room_count = mission.rooms
		enemies_per_room = mission.enemies_per_room
		ore_per_room = mission.ore_per_room
		start_depth = mission.start_depth
		enemy_list = mission.enemies
		boss_scene = mission.boss
		boss_health = mission.boss_health
		boss_helpers = mission.boss_helpers

	rooms = MineRoom.make_map(room_count, start_depth)
	var whole: Rect2 = rooms[0].area()
	for room: MineRoom in rooms:
		build_room(room)
		whole = whole.merge(room.area())
	floor_rect.position = whole.position
	floor_rect.size = whole.size

	exit_zone.position = tile_center(Vector2i(20, 9))
	player.position = tile_center(Vector2i(20, 12))
	exit_zone.used.connect(_on_exit_used)
	player.died.connect(_on_player_died)
	player.shot_ray.connect(add_ray)
	hud.follow_health(player)
	enter_room(rooms[0], true)


func _physics_process(_delta: float) -> void:
	var room: MineRoom = room_at(player.position)
	if room != null and room != current_room:
		enter_room(room)
	if not current_room.is_cleared and current_room.enemies.is_empty():
		clear_room(current_room)


## Returns the cave at this place, or null outside of the mine.
func room_at(where: Vector2) -> MineRoom:
	var cell: Vector2i = Vector2i((where / Vector2(MineRoom.TILES * TILE)).floor())
	for room: MineRoom in rooms:
		if room.cell == cell:
			return room
	return null


## You beat every enemy of this cave: you get some health back, and the chest opens.
func clear_room(room: MineRoom) -> void:
	room.is_cleared = true
	if room.steps == 0:
		return # Nobody lives where you land.
	player.heal(HEAL_PER_ROOM)
	if room.chest != null:
		room.chest.unlock()


# --- Building ---

func build_room(room: MineRoom) -> void:
	# Noise gives smooth random values. A new random number each time,
	# so no two caves are the same.
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = randi()
	noise.frequency = 0.12
	# The boss cave has pillars to hide behind, until it breaks them.
	var shape: int = 0 if room.is_last else randi() % MineRoom.SHAPES

	var solid: Array[Vector2i] = []
	var empty: Array[Vector2i] = []
	for y: int in MineRoom.TILES.y:
		for x: int in MineRoom.TILES.x:
			var tile: Vector2i = Vector2i(x, y)
			var to_edge: int = mini(mini(x, MineRoom.TILES.x - 1 - x), mini(y, MineRoom.TILES.y - 1 - y))
			if near_door(room, tile, 3.5):
				if to_edge > 0 or is_opening(room, tile):
					empty.append(tile)
				else:
					add_rock(room.first_tile() + tile, null, false)
			elif to_edge == 0:
				add_rock(room.first_tile() + tile, null, false)
			elif tile.distance_to(Vector2i(20, 11)) < (6.0 if room.steps == 0 else 3.0):
				empty.append(tile) # The landing pad or the chest goes here.
			elif to_edge < 2.0 + 5.0 * noise.get_noise_2d(x * 1.5, y * 1.5):
				solid.append(tile) # The rough walls of the cave.
			elif room.steps > 0 and MineRoom.has_obstacle(shape, x, y, noise.get_noise_2d(x, y)):
				solid.append(tile)
			else:
				empty.append(tile)

	add_ore_and_rocks(room, solid, empty)
	if room.steps == 0:
		return
	if room.is_last:
		add_boss(room, empty)
	else:
		add_room_enemies(room, empty)
	if not room.is_last and randf() < SPIKES_CHANCE:
		add_spikes(room, empty)
	if room.is_last or randf() < CHEST_CHANCE:
		room.chest = CHEST_SCENE.instantiate()
		room.chest.amount = 5 if room.is_last else 3
		room.chest.position = tile_center(room.first_tile() + Vector2i(20, 11))
		room.chest.used.connect(open_chest.bind(room.chest))
		add_child(room.chest)
		# Under the enemies, so a big one can stand on it.
		move_child(room.chest, enemies.get_index())


func near_door(room: MineRoom, tile: Vector2i, reach: float) -> bool:
	for side: Vector2i in room.doors:
		if tile.distance_to(MineRoom.door_tile(side)) < reach:
			return true
	return false


## True for the three tiles of the wall that are left open.
func is_opening(room: MineRoom, tile: Vector2i) -> bool:
	for side: Vector2i in room.doors:
		var door: Vector2i = MineRoom.door_tile(side)
		if (side.x != 0 and tile.x == door.x and absi(tile.y - door.y) <= 1) or (side.y != 0 and tile.y == door.y and absi(tile.x - door.x) <= 1):
			return true
	return false


func add_ore_and_rocks(room: MineRoom, solid: Array[Vector2i], empty: Array[Vector2i]) -> void:
	solid.shuffle()
	var ore_left: int = randi_range(ore_per_room.x, ore_per_room.y)
	for tile: Vector2i in solid:
		var item: ItemData = null
		# Only where you can see it: next to an empty tile.
		if ore_left > 0 and [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(side: Vector2i) -> bool: return empty.has(tile + side)):
			item = pick_material(room.depth)
			ore_left -= 1
		add_rock(room.first_tile() + tile, item, true)


func add_room_enemies(room: MineRoom, empty: Array[Vector2i]) -> void:
	# Few enemies close to the ship, and more and more as you go deeper.
	var amount: float = lerpf(enemies_per_room.x, enemies_per_room.y, room.progress)
	var left: int = clampi(roundi(amount + randf_range(-0.5, 0.5)), enemies_per_room.x, enemies_per_room.y)
	var used: Array[Vector2i] = []
	empty.shuffle()
	for tile: Vector2i in empty:
		if left == 0:
			return
		if near_door(room, tile, SAFE_TILES) or not has_space(empty, tile):
			continue
		if used.any(func(other: Vector2i) -> bool: return other.distance_to(tile) < APART_TILES):
			continue
		used.append(tile)
		left -= 1
		put_in_room(room, add_enemy(pick_enemy(), tile_center(room.first_tile() + tile)), TILE)


## The boss waits with its helpers, as far from the opening as it can, but not on the chest.
func add_boss(room: MineRoom, empty: Array[Vector2i]) -> void:
	var door: Vector2i = MineRoom.door_tile(room.doors[0])
	var best: Vector2i = Vector2i(20, 7)
	var best_distance: float = -1.0
	for tile: Vector2i in empty:
		var distance: float = tile.distance_to(door)
		if distance > best_distance and tile.distance_to(Vector2i(20, 11)) > 4.0 and has_space(empty, tile):
			best = tile
			best_distance = distance
	var boss: BoulderBoss = add_enemy(boss_scene, tile_center(room.first_tile() + best))
	boss.health = boss_health * GameState.enemy_health()
	boss.full_health = boss.health
	boss.threw_boulder.connect(add_boulder)
	boss.threw_small_boulder.connect(add_small_boulder)
	boss.called_helpers.connect(_on_boss_called_helpers.bind(room))
	boss.defeated.connect(_on_boss_defeated.bind(room))
	# It is wider than the others, so it stays further from the walls.
	put_in_room(room, boss, TILE + 23)
	for tile: Vector2i in empty:
		if not near_door(room, tile, SAFE_TILES) and tile.distance_to(best) > 3.0 and has_space(empty, tile):
			helper_tiles.append(room.first_tile() + tile)
	add_helpers(room)


## Adds small enemies until the boss has all its helpers, and returns the new ones.
func add_helpers(room: MineRoom) -> Array[RockMite]:
	var added: Array[RockMite] = []
	helper_tiles.shuffle()
	for tile: Vector2i in helper_tiles:
		# The boss is in the list too, so it is one more.
		if room.enemies.size() >= boss_helpers + 1:
			break
		var where: Vector2 = tile_center(tile)
		# Never on top of you, or on top of each other.
		if where.distance_to(player.position) < SAFE_TILES * TILE or room.enemies.any(func(other: Enemy) -> bool: return other.position.distance_to(where) < 3.0 * TILE):
			continue
		var helper: RockMite = add_enemy(HELPER_SCENE, where)
		put_in_room(room, helper, TILE)
		added.append(helper)
	return added


func _on_boss_called_helpers(room: MineRoom) -> void:
	for helper: RockMite in add_helpers(room):
		helper.process_mode = Node.PROCESS_MODE_INHERIT
		helper.rise()


func _on_boss_defeated(where: Vector2, room: MineRoom) -> void:
	drop_item(boss_reward, where)
	remove_stones()
	for enemy: Enemy in room.enemies:
		if enemy is RockMite:
			enemy.crumble()
	add_teleporter(room)


## The reward for beating the boss: a short way home. It appears above the chest,
## and waits for you, so you can take all the loot first.
func add_teleporter(room: MineRoom) -> void:
	var teleporter: InteractZone = TELEPORTER_SCENE.instantiate()
	teleporter.position = tile_center(room.first_tile() + Vector2i(20, 7))
	teleporter.used.connect(teleport_home.bind(teleporter))
	# Wait for the end of the frame: new areas can't be added in the middle of a collision.
	add_child.call_deferred(teleporter)
	# Under the player.
	move_child.call_deferred(teleporter, enemies.get_index())


## "edge" is how far from the border of the cave it must stay.
func put_in_room(room: MineRoom, enemy: Enemy, edge: float) -> void:
	enemy.home = room.area().grow(-edge)
	# It sleeps until you come in.
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	room.enemies.append(enemy)
	enemy.tree_exiting.connect(func() -> void: room.enemies.erase(enemy))


## True when the eight tiles around it are empty too. Big enemies need the room.
func has_space(empty: Array[Vector2i], tile: Vector2i) -> bool:
	for y: int in [-1, 0, 1]:
		for x: int in [-1, 0, 1]:
			if not empty.has(tile + Vector2i(x, y)):
				return false
	return true


func add_spikes(room: MineRoom, empty: Array[Vector2i]) -> void:
	for patch: int in randi_range(2, 4):
		var corner: Vector2i = empty.pick_random()
		var time: float = randf() * 2.0
		for tile: Vector2i in [corner, corner + Vector2i(1, 0), corner + Vector2i(0, 1), corner + Vector2i(1, 1)]:
			# Never in front of an opening, or under the chest.
			if empty.has(tile) and not near_door(room, tile, 5.0) and tile.distance_to(Vector2i(20, 11)) > 3.0:
				var spikes: Spikes = SPIKES_SCENE.instantiate()
				spikes.position = tile_center(room.first_tile() + tile)
				spikes.time = time
				traps.add_child(spikes)


func pick_enemy() -> PackedScene:
	var total: int = 0
	for amount: int in enemy_list.values():
		total += amount
	var roll: int = randi() % total
	for enemy_scene: PackedScene in enemy_list:
		roll -= enemy_list[enemy_scene]
		if roll < 0:
			return enemy_scene
	return null


func add_enemy(enemy_scene: PackedScene, where: Vector2) -> Enemy:
	var enemy: Enemy = enemy_scene.instantiate()
	enemy.position = where
	enemy.dropped_loot.connect(drop_loot)
	if enemy is MoleMiner:
		enemy.threw_stone.connect(add_stone)
	enemies.add_child(enemy)
	enemy.grow_stronger()
	return enemy


func add_boulder(where: Vector2, direction: Vector2, damage: int) -> void:
	add_stone(where, direction, damage, BOULDER_SCENE)


func add_small_boulder(where: Vector2, direction: Vector2, damage: int) -> void:
	add_stone(where, direction, damage, SMALL_BOULDER_SCENE)


func add_stone(where: Vector2, direction: Vector2, damage: int, scene: PackedScene = STONE_SCENE) -> void:
	var stone: Stone = scene.instantiate()
	stone.position = where
	stone.direction = direction
	stone.damage = damage
	add_child(stone)


## The first raygun shoots bolts. From Mk 2 it fires a beam, and the Mk 3 beam goes through enemies.
func add_ray(where: Vector2, direction: Vector2, power: float) -> void:
	var version: int = GameState.upgrade_version(GameState.RAYGUN_POWER)
	if version > 0:
		var beam: RayBeam = RayBeam.new()
		beam.position = where
		beam.direction = direction
		beam.power = power
		beam.pierces = version > 1
		add_child(beam)
		return
	var bolt: RayBolt = BOLT_SCENE.instantiate()
	bolt.position = where
	bolt.direction = direction
	bolt.power = power
	add_child(bolt)


func add_rock(tile: Vector2i, item: ItemData, breakable: bool) -> void:
	var rock: Rock = ROCK_SCENE.instantiate()
	rock.item = item
	rock.breakable = breakable
	rock.position = tile_center(tile)
	rock.dropped_item.connect(drop_item)
	rocks.add_child(rock)


# --- Going from cave to cave ---

func enter_room(room: MineRoom, at_once: bool = false) -> void:
	if current_room != null:
		leave_room(current_room)
	current_room = room
	room.visited = true
	map.show_rooms(rooms, room)
	pause_menu.map.show_rooms(rooms, room)
	move_camera(room.area(), 0.0 if at_once else CAMERA_SECONDS)

	# "false" makes this moment wait too when you pause the game.
	await get_tree().create_timer(WAKE_SECONDS, false).timeout
	# You may have left already.
	if current_room == room:
		for enemy: Enemy in room.enemies:
			enemy.process_mode = Node.PROCESS_MODE_INHERIT


## Running away works, but the enemies get their health back.
func leave_room(room: MineRoom) -> void:
	for enemy: Enemy in room.enemies:
		enemy.recover()
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	# The boss gets its helpers back too, but not if you already beat it.
	if room.enemies.any(func(enemy: Enemy) -> bool: return enemy is BoulderBoss):
		add_helpers(room)
	remove_stones()


## Nothing that was thrown or shot stays in the air.
func remove_stones() -> void:
	for node: Node in get_children():
		if node is Stone or node is RayBolt or node is RayBeam:
			node.queue_free()


## The camera stays inside the cave you are in.
func move_camera(area: Rect2, seconds: float) -> void:
	var camera: Camera2D = player.get_node("Camera2D")
	if camera_tween != null:
		camera_tween.kill()
	if seconds == 0.0:
		camera.limit_left = int(area.position.x)
		camera.limit_top = int(area.position.y)
		camera.limit_right = int(area.end.x)
		camera.limit_bottom = int(area.end.y)
		return
	camera_tween = create_tween().set_parallel()
	camera_tween.tween_property(camera, "limit_left", int(area.position.x), seconds)
	camera_tween.tween_property(camera, "limit_top", int(area.position.y), seconds)
	camera_tween.tween_property(camera, "limit_right", int(area.end.x), seconds)
	camera_tween.tween_property(camera, "limit_bottom", int(area.end.y), seconds)


# --- Loot ---

func open_chest(chest: Chest) -> void:
	if chest.is_locked or chest.is_empty:
		return
	chest.take_out()
	map.queue_redraw()
	# The materials land in a half circle in front of it.
	for i: int in chest.amount:
		var angle: float = PI * (i + 0.5) / chest.amount
		drop_loot(chest.position + Vector2.from_angle(angle) * 26.0, CHEST_PICKS)


func drop_loot(where: Vector2, picks: int = ENEMY_PICKS) -> void:
	var room: MineRoom = room_at(where)
	var depth: float = minf((room.depth if room != null else start_depth) + LOOT_DEPTH_BONUS, 1.0)
	var best: ItemData = pick_material(depth)
	for i: int in picks - 1:
		var other: ItemData = pick_material(depth)
		if other.price > best.price:
			best = other
	drop_item(best, where)


## Puts a material on the ground.
func drop_item(item: ItemData, where: Vector2) -> void:
	var pickup: Pickup = PICKUP_SCENE.instantiate()
	pickup.item = item
	pickup.position = where
	# Wait for the end of the frame: new areas can't be added in the middle of a collision.
	add_child.call_deferred(pickup)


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


# --- The end of the trip ---

func _on_exit_used() -> void:
	GameState.finish_mission()
	get_tree().change_scene_to_file("res://ship/ship.tscn")


## A light beam takes you away, then the trip ends like at the ship.
func teleport_home(teleporter: InteractZone) -> void:
	pause_menu.can_open = false
	# Only once, and you can't walk away.
	teleporter.set_process_unhandled_input(false)
	player.set_physics_process(false)
	player.position = teleporter.position
	var beam: ColorRect = ColorRect.new()
	beam.color = Color(0.5, 0.9, 1.0, 0.6)
	beam.size = Vector2(28, 400)
	beam.position = teleporter.position - Vector2(14, 390)
	add_child(beam)
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(player, "scale", Vector2(0.1, 2.5), TELEPORT_SECONDS).set_ease(Tween.EASE_IN)
	tween.tween_property(player, "position:y", teleporter.position.y - 60.0, TELEPORT_SECONDS).set_ease(Tween.EASE_IN)
	tween.tween_property(beam, "color:a", 0.0, TELEPORT_SECONDS)
	await tween.finished
	_on_exit_used()


func _on_player_died() -> void:
	pause_menu.can_open = false
	# Copy the backpack first: failing the mission empties it.
	var lost: Dictionary[ItemData, int] = GameState.backpack.duplicate()
	var had_medkit: bool = GameState.owns(GameState.MEDKIT)
	GameState.fail_mission()
	# The mine stands still while you watch the death scene.
	set_physics_process(false)
	player.set_physics_process(false)
	exit_zone.set_process_unhandled_input(false)
	for room: MineRoom in rooms:
		if room.chest != null:
			room.chest.set_process_unhandled_input(false)
	enemies.process_mode = Node.PROCESS_MODE_DISABLED
	traps.process_mode = Node.PROCESS_MODE_DISABLED
	hud.hide()
	if camera_tween != null:
		camera_tween.kill()

	var death_screen: DeathScreen = DEATH_SCENE.instantiate()
	add_child(death_screen)
	death_screen.play(player, lost, had_medkit)
	await death_screen.finished
	get_tree().change_scene_to_file("res://ship/ship.tscn")
