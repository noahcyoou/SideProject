extends GameTest
## Checks the caves: the map, the openings, the enemies, the chests and the traps.
## In Godot, open rooms_test.tscn and press F6 to run it.

const TILE: float = 16.0


func run() -> void:
	GameState.new_game()
	for file: String in ["quick_dig", "deep_dig", "golden_vein"]:
		await check_mission(file)
	await start("quick_dig")
	await check_walking()
	await start("quick_dig")
	await check_chest()
	await check_spikes()


func start(file: String) -> void:
	GameState.current_mission = load("res://missions/mining/%s.tres" % file)
	await go_to(MINE_PATH)


## The rules every random mine must follow.
func check_mission(file: String) -> void:
	await start(file)
	var level: Node = scene()
	var mission: MissionData = GameState.current_mission
	var player: Player = level.get_node("Player")
	var rock_at: Dictionary[Vector2, bool] = {}
	var ore: int = 0
	for rock: Rock in level.get_node("Rocks").get_children():
		rock_at[rock.position] = rock.breakable
		if rock.item != null:
			ore += 1
	check("%s has %d caves" % [mission.title, mission.rooms], level.rooms.size() == mission.rooms)

	var reached: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var by_cell: Dictionary[Vector2i, MineRoom] = {}
	for room: MineRoom in level.rooms:
		by_cell[room.cell] = room
	check("No two caves are in the same place", by_cell.size() == level.rooms.size())
	for turn: int in mission.rooms:
		for cell: Vector2i in reached.keys():
			for side: Vector2i in by_cell[cell].doors:
				reached[cell + side] = true
	check("You can reach every cave", reached.size() == mission.rooms)

	var doors_open: bool = true
	var walls_closed: bool = true
	var right_amount: bool = true
	var free_spot: bool = true
	var far_enough: bool = true
	var asleep: bool = true
	for room: MineRoom in level.rooms:
		for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var place: Vector2 = level.tile_center(room.first_tile() + MineRoom.door_tile(side))
			if side in room.doors:
				doors_open = doors_open and not rock_at.has(place)
			else:
				walls_closed = walls_closed and rock_at.has(place) and not rock_at[place]
		var least: int = 0 if room.steps == 0 else mission.enemies_per_room.x
		var most: int = 0 if room.steps == 0 else mission.enemies_per_room.y
		if room.is_last: # The boss and its helpers.
			least = mission.boss_helpers + 1
			most = least
		if room.enemies.size() < least or room.enemies.size() > most:
			right_amount = false
		for enemy: Enemy in room.enemies:
			asleep = asleep and enemy.process_mode == Node.PROCESS_MODE_DISABLED
			for side: Vector2i in room.doors:
				if enemy.position.distance_to(level.tile_center(room.first_tile() + MineRoom.door_tile(side))) < 7.9 * TILE:
					far_enough = false
			for x: int in [-1, 0, 1]:
				for y: int in [-1, 0, 1]:
					if rock_at.has(enemy.position + Vector2(x, y) * TILE):
						free_spot = false
	check("The openings are open", doors_open)
	check("The other walls are closed", walls_closed)
	check("Each cave has the right number of enemies", right_amount)
	check("They start in free space", free_spot)
	check("They start away from the openings", far_enough)
	check("They sleep until you come", asleep)
	check("There is enough to reach the goal", ore >= mission.goal)
	var last: Array[MineRoom] = level.rooms.filter(func(room: MineRoom) -> bool: return room.is_last)
	check("The furthest cave has a big chest", last.size() == 1 and last[0].chest != null and last[0].chest.amount == 5 and last[0].depth == 1.0)
	await shot("caves_" + file)
	# Look at a few caves.
	for i: int in range(1, 4):
		player.position = level.rooms[i].area().get_center() + Vector2(0, 40)
		player.safe_time_left = 99.0
		await wait(0.45)
		await shot("cave_%s_%d" % [file, i])


func check_walking() -> void:
	var level: Node = scene()
	var player: Player = level.get_node("Player")
	var side: Vector2i = level.rooms[0].doors[0]
	var door: Vector2 = level.tile_center(MineRoom.door_tile(side))
	player.position = door - Vector2(side) * 30.0
	var key: Key = {Vector2i.UP: KEY_W, Vector2i.DOWN: KEY_S, Vector2i.LEFT: KEY_A, Vector2i.RIGHT: KEY_D}[side]
	await hold(key, 0.7)
	var room: MineRoom = level.current_room
	check("You can walk into the next cave", room.cell == side and room.visited)
	var enemy: Enemy = room.enemies[0]
	check("The enemies still sleep for a moment", enemy.process_mode == Node.PROCESS_MODE_DISABLED)
	await wait(0.7)
	check("Then they wake up", enemy.process_mode == Node.PROCESS_MODE_INHERIT)
	var camera: Camera2D = player.get_node("Camera2D")
	check("The camera shows this cave only", Rect2(room.area()).grow(1.0).encloses(Rect2(camera.get_screen_center_position() - Vector2(320, 180), Vector2(640, 360))))
	await shot("cave_awake")

	# Running away.
	player.safe_time_left = 99.0
	enemy.hit(Vector2.RIGHT, 1.0)
	await wait(0.2)
	player.position = level.tile_center(Vector2i(20, 12))
	await wait(0.2)
	check("When you leave, they recover", enemy.health == enemy.full_health and enemy.position == enemy.start_position)
	check("And they stop", enemy.process_mode == Node.PROCESS_MODE_DISABLED)
	await wait(0.5)
	await shot("cave_map")
	var map: MineMap = scene().get_node("Hud/Map")
	var seen: Dictionary[bool, bool] = {}
	for i: int in 12:
		seen[map.ship_shows] = true
		await wait(0.1)
	check("The ship on the map blinks", seen.size() == 2)


func check_chest() -> void:
	var level: Node = scene()
	var player: Player = level.get_node("Player")
	for trap: Node in level.get_node("Traps").get_children():
		trap.queue_free()
	var room: MineRoom = level.rooms.filter(func(any: MineRoom) -> bool: return any.is_last)[0]
	player.safe_time_left = 99.0
	player.position = room.chest.position
	await wait(0.2)
	await tap(KEY_E)
	check("A chest is locked while enemies live", room.chest.is_locked and not room.chest.is_empty)
	await shot("chest_locked")
	player.health = 4
	for enemy: Enemy in room.enemies.duplicate():
		if enemy is BoulderBoss:
			enemy.change_state(BoulderBoss.State.TIRED, 9.0, Color.WHITE)
			player.position = enemy.position - enemy.facing * 34.0
		enemy.hit(Vector2.RIGHT, 999.0)
	player.position = room.chest.position
	await wait(0.5)
	check("Beating them all unlocks it", not room.chest.is_locked)
	check("And gives you one heart back", player.health == 6)
	await tap(KEY_E)
	await wait(0.1)
	var is_loot: Callable = func(node: Node) -> bool: return node is Pickup and node.item.takes_room
	var found: Array[Node] = level.get_children().filter(is_loot)
	check("It gives five materials", found.size() + GameState.backpack_count() == 5 and room.chest.is_empty)
	await shot("chest_open")
	await tap(KEY_E)
	await wait(0.1)
	found = level.get_children().filter(is_loot)
	check("Only once", found.size() + GameState.backpack_count() == 5)


func check_spikes() -> void:
	var level: Node = scene()
	var player: Player = level.get_node("Player")
	player.position = level.tile_center(Vector2i(20, 12))
	await wait(0.3)
	player.safe_time_left = 0.0
	player.health = 8
	var spikes: Spikes = level.SPIKES_SCENE.instantiate()
	spikes.position = player.position
	level.get_node("Traps").add_child(spikes)
	await wait(1.7)
	check("Spikes show their tips first", spikes.sprite.frame == 1 and player.health == 8)
	await shot("spikes_warning")
	await wait(0.5)
	check("Then they cost half a heart", player.health == 7)
	await shot("spikes_up")
