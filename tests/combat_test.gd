extends GameTest
## Checks enemies, health and what happens when you run out of it.
## In Godot, open combat_test.tscn and press F6 to run it.

const LEAPER: PackedScene = preload("res://enemies/leaper.tscn")
const MOLE_MINER: PackedScene = preload("res://enemies/mole_miner.tscn")
const BRUTE: PackedScene = preload("res://enemies/brute.tscn")

var iron: ItemData = load("res://items/scrap_iron.tres")
var quick_dig: MissionData = load("res://missions/mining/quick_dig.tres")


func run() -> void:
	GameState.new_game()
	GameState.storage = {iron: 2}
	GameState.money = 50
	await start_mine()

	var player: Player = scene().get_node("Player")
	var enemies: Node2D = scene().get_node("Enemies")
	var all_connected: bool = true
	for enemy: Enemy in enemies.get_children():
		all_connected = all_connected and enemy.dropped_loot.is_connected(scene().drop_loot)
	check("Every enemy in the mine can drop loot", all_connected)
	check("The mission decides how many enemies", enemies.get_child_count() == 7 and quick_dig.enemies[BRUTE] == 2)
	var far_enough: bool = true
	var in_rock: bool = false
	for enemy: Enemy in enemies.get_children():
		if enemy.position.distance_to(player.position) < 195.0: # It may have wandered a little.
			far_enough = false
		for rock: Rock in scene().get_node("Rocks").get_children():
			if rock.position.distance_to(enemy.position) < 19.0:
				in_rock = true
	check("None start next to you", far_enough)
	check("None start inside a rock", not in_rock)
	check("You start with full health", player.health == 8)

	var near: int = 0
	for enemy: Enemy in enemies.get_children():
		if enemy.position.distance_to(player.position) < 19.5 * 16.0:
			near += 1
	check("Some start close enough to meet early", near >= 1)

	await check_new_mine_every_time()
	player = scene().get_node("Player")

	clear_mine()
	await wait(0.1)
	player.position = Vector2(300, 300)
	player.take_damage(1, player.position + Vector2.RIGHT)
	await wait(0.3)
	var hud: CanvasLayer = scene().get_node("Hud")
	check("The last heart is a half", hud.hearts.size.x == 42.0 and hud.lost_hearts.size.x == 48.0)
	check("You get pushed away", player.position.x < 299.0)

	await check_brute(player)
	await check_leaper(player)
	await check_mole_miner(player)

	await check_loot(player)

	# It can't see through rock.
	player.position = Vector2(300, 300)
	for y: int in range(200, 401, 16):
		scene().add_rock(Vector2i(21, y / 16), null, true)
	var enemy: Enemy = add_enemy(Vector2(380, 300))
	await wait(0.1)
	check("Rocks hide you", not enemy.can_see(player))
	enemy.queue_free()

	await check_tunnel(player)
	player.health = 6

	# Running out of health.
	for i: int in 4:
		GameState.add_to_backpack(iron)
	var hits: int = player.health
	player.take_damage(1, player.position + Vector2.RIGHT)
	player.take_damage(1, player.position + Vector2.RIGHT)
	check("You can't be hurt twice at once", player.health == hits - 1)
	await wait(1.2)
	player.take_damage(99, player.position + Vector2.RIGHT)
	await wait(0.7)
	await shot("death_1")
	await tap(KEY_E)
	check("You can't skip the death scene by accident", scene_path() == MINE_PATH)
	await wait(3.5)
	await shot("death_2")
	var words: DeathScreen = scene().get_children().filter(func(node: Node) -> bool: return node is DeathScreen)[0]
	check("It shows what you lost", words.lost_label.text.contains("Scrap iron x4") and words.worth_label.text.contains("20"))
	await tap(KEY_E)
	await wait(0.3)
	check("You wake up on the ship", scene_path() == SHIP_PATH)
	check("You lose what you were carrying", GameState.backpack_count() == 0 and GameState.storage[iron] == 2)
	check("You keep money and level", GameState.money == 50 and GameState.level == 1 and GameState.xp == 0)
	await shot("after_death")

	# Sleeping gives one more heart.
	GameState.sleep()
	await start_mine()
	check("Being rested gives an extra heart", scene().get_node("Player").health == 10)
	await shot("mine_rested")
	await check_all_missions()


func check_new_mine_every_time() -> void:
	var before: Array[Vector2] = rock_places()
	var share: float = before.size() / float(scene().size.x * scene().size.y)
	check("About half of the mine is open", share > 0.38 and share < 0.56)
	await go_to(MINE_PATH)
	var after: Array[Vector2] = rock_places()
	var same: int = after.filter(func(place: Vector2) -> bool: return before.has(place)).size()
	check("The same mission gives a new mine every time", same < after.size() * 0.8)
	await shot("open_mine")


func rock_places() -> Array[Vector2]:
	var places: Array[Vector2] = []
	for rock: Rock in scene().get_node("Rocks").get_children():
		places.append(rock.position)
	return places


func reset_player(player: Player) -> void:
	player.position = Vector2(300, 300)
	player.knockback = Vector2.ZERO
	player.health = 8
	player.safe_time_left = 0.0
	player.face(Vector2.RIGHT)


func check_brute(player: Player) -> void:
	reset_player(player)
	var brute: Brute = scene().add_enemy(BRUTE, Vector2(370, 300))
	var tough: float = brute.health
	await wait(0.4)
	check("The brute walks at you", brute.position.x < 355.0)
	await until(func() -> bool: return brute.state == Brute.State.WARNING)
	check("It warns you before it slashes", brute.state == Brute.State.WARNING and player.health == 8)
	await wait(0.2)
	await shot("brute_warning")
	await until(func() -> bool: return brute.state == Brute.State.TIRED)
	check("Its slash costs a heart and a half", player.health == 5)
	await shot("brute_slash")

	# Step back when it warns you.
	reset_player(player)
	brute.position = Vector2(345, 300)
	brute.change_state(Brute.State.WALKING, 0.0, Color.WHITE)
	await until(func() -> bool: return brute.state == Brute.State.WARNING)
	await wait(0.2) # The time you need to react.
	send_key(KEY_A, true)
	await until(func() -> bool: return brute.state == Brute.State.TIRED)
	send_key(KEY_A, false)
	check("You can step back from it", player.health == 8)

	# Rocks don't stop it.
	reset_player(player)
	brute.position = Vector2(400, 300)
	brute.change_state(Brute.State.WALKING, 0.0, Color.WHITE)
	brute.angry_left = 4.0
	for y: int in range(14, 24):
		scene().add_rock(Vector2i(21, y), iron if y in [18, 19] else null, true)
		scene().add_rock(Vector2i(22, y), null, true)
	var bag: int = GameState.backpack_count()
	await wait(2.0)
	await shot("brute_smash")
	check("It smashes through rocks", brute.position.x < 350.0)
	check("The material falls on the ground", GameState.backpack_count() == bag)
	brute.hit(Vector2.RIGHT, brute.health - 1.0)
	check("It is tough", tough == 14.0 and not brute.is_queued_for_deletion())
	clear_mine()
	await wait(0.1)


func check_leaper(player: Player) -> void:
	reset_player(player)
	var leaper: Leaper = scene().add_enemy(LEAPER, Vector2(390, 300))
	await wait(0.2)
	check("The leaper crouches first", leaper.state == Leaper.State.CROUCHING and player.health == 8)
	await until(func() -> bool: return leaper.state == Leaper.State.JUMPING)
	await wait(0.2)
	await shot("leaper_jump")
	check("You can't hit it in the air", leaper.collision_layer == 0)
	await until(func() -> bool: return leaper.state == Leaper.State.TIRED)
	check("Landing on you costs a heart", player.health == 6)
	await shot("leaper_land")

	# Leave the red circle.
	reset_player(player)
	leaper.position = Vector2(390, 300)
	leaper.change_state(Leaper.State.WALKING, 0.0, Color.WHITE)
	await until(func() -> bool: return leaper.state == Leaper.State.JUMPING)
	await wait(0.15)
	send_key(KEY_S, true)
	await until(func() -> bool: return leaper.state == Leaper.State.TIRED)
	send_key(KEY_S, false)
	check("You can dodge the jump", player.health == 8)

	# Then fight back while it is tired.
	reset_player(player)
	leaper.position = Vector2(315, 300)
	leaper.change_state(Leaper.State.TIRED, 9.0, Leaper.TIRED_COLOR)
	send_key(KEY_SPACE, true)
	await wait(0.6)
	check("The drill hurts it", is_instance_valid(leaper) and leaper.health < 8.0)
	await wait(2.2)
	send_key(KEY_SPACE, false)
	check("And defeats it", not is_instance_valid(leaper))
	clear_mine()
	await wait(0.1)


func check_mole_miner(player: Player) -> void:
	reset_player(player)
	var mole: MoleMiner = scene().add_enemy(MOLE_MINER, Vector2(400, 300))
	await wait(0.7)
	check("The miner warns you before it throws", mole.sprite.modulate == Enemy.WARNING_COLOR and count_stones() == 0)
	await wait(0.4)
	check("Then it throws three rocks", count_stones() == 3)
	await wait(0.15)
	await shot("mole_miner")
	await wait(0.6)
	check("A rock costs a heart", player.health == 6)

	# Step aside after the throw.
	clear_stones()
	reset_player(player)
	mole.position = Vector2(400, 300)
	await wait(0.1) # It needs a moment to see you.
	mole.time_until_throw = 0.05
	await wait(0.25)
	await hold(KEY_S, 0.17)
	await wait(0.9)
	check("You can slip between two rocks", player.health == 8)

	mole.position = player.position + Vector2(40, 0)
	mole.time_until_throw = 2.2
	await wait(1.0)
	check("It backs away when you come close", mole.position.distance_to(player.position) > 60.0)

	clear_stones()
	mole.free()
	scene().add_rock(Vector2i(25, 10), null, true)
	scene().add_stone(Vector2(360, 168), Vector2.RIGHT, 2)
	await wait(0.8)
	check("Its rocks break on the walls", count_stones() == 0)
	clear_mine()
	await wait(0.1)


## Waits until something happens, but never longer than four seconds.
func until(happened: Callable) -> void:
	for i: int in 240:
		if happened.call():
			return
		await get_tree().physics_frame


func clear_stones() -> void:
	for node: Node in scene().get_children():
		if node is Stone:
			node.free()


func count_stones() -> int:
	return scene().get_children().filter(func(node: Node) -> bool: return node is Stone and not node.is_queued_for_deletion()).size()


## Every mission must build the right enemies, all outside the rocks.
func check_all_missions() -> void:
	for file: String in ["quick_dig", "deep_dig", "golden_vein"]:
		var mission: MissionData = load("res://missions/mining/%s.tres" % file)
		GameState.current_mission = mission
		await go_to(MINE_PATH)
		var counts: Dictionary = {}
		var in_rock: bool = false
		for enemy: Enemy in scene().get_node("Enemies").get_children():
			counts[enemy.scene_file_path] = counts.get(enemy.scene_file_path, 0) + 1
			for rock: Rock in scene().get_node("Rocks").get_children():
				if rock.position.distance_to(enemy.position) < 19.0:
					in_rock = true
		var right: bool = counts.size() == mission.enemies.size()
		for enemy_scene: PackedScene in mission.enemies:
			right = right and counts.get(enemy_scene.resource_path, 0) == mission.enemies[enemy_scene]
		check("%s has the right enemies" % mission.title, right and not in_rock)
		await shot("mission_" + file)



## An enemy that is a bit too high or too low must still enter a one-tile tunnel.
func check_tunnel(player: Player) -> void:
	for start_y: float in [354.0, 366.0]:
		clear_mine()
		await wait(0.1)
		for x: int in range(30, 36):
			scene().add_rock(Vector2i(x, 21), null, true)
			scene().add_rock(Vector2i(x, 23), null, true)
		player.position = Vector2(520, start_y)
		player.safe_time_left = 99.0
		var enemy: Leaper = add_enemy(Vector2(440, start_y))
		enemy.jump_distance = 0.0 # Only walk.
		await wait(2.5)
		check("It fits through a tunnel from y %d" % start_y, enemy.position.distance_to(player.position) < 20.0)
	clear_mine()
	player.safe_time_left = 0.0
	await wait(0.1)


func check_loot(player: Player) -> void:
	GameState.backpack.clear()
	player.position = Vector2(100, 300)
	var enemy: Enemy = add_enemy(Vector2(400, 300))
	enemy.dropped_loot.connect(scene().drop_loot)
	enemy.drops = 1
	enemy.health = 1
	enemy.drop_chance = 1.0
	enemy.hit(Vector2.RIGHT, 1)
	await wait(0.2)
	var pickup: Pickup = find_pickup()
	check("A defeated enemy can drop a material", pickup != null and pickup.item != null)
	player.position = pickup.position + Vector2(-24, 0)
	await wait(0.1)
	await shot("loot")
	var item: ItemData = pickup.item
	await hold(KEY_D, 0.4)
	check("Walking over it picks it up", GameState.backpack.get(item, 0) == 1 and not is_instance_valid(pickup))

	enemy = add_enemy(Vector2(400, 300))
	enemy.dropped_loot.connect(scene().drop_loot)
	enemy.drops = 1
	enemy.health = 1
	enemy.drop_chance = 0.0
	enemy.hit(Vector2.RIGHT, 1)
	await wait(0.1)
	check("Sometimes it drops nothing", find_pickup() == null)

	while not GameState.is_backpack_full():
		GameState.add_to_backpack(iron)
	scene().drop_loot(Vector2(400, 300))
	player.position = Vector2(400, 300)
	await wait(0.2)
	check("With a full backpack it stays on the ground", find_pickup() != null and GameState.backpack_count() == GameState.backpack_size())
	find_pickup().queue_free()
	GameState.backpack.clear()

	# Drops near the top of the first mine should often be better than its rocks.
	var rare: int = 0
	for i: int in 300:
		if scene().pick_material(scene().depth_at(10.0) + scene().LOOT_DEPTH_BONUS).min_depth > 0.0:
			rare += 1
	check("Loot includes rarer materials early on", rare > 30)

	# Enemies must drop better things than the rocks around them.
	var rock_worth: int = 0
	for i: int in 60:
		rock_worth += scene().pick_material(scene().depth_at(20.0)).price
		scene().drop_loot(Vector2(100, 320))
	await wait(0.1)
	var loot_worth: int = 0
	for node: Node in scene().get_children():
		if node is Pickup:
			loot_worth += node.item.price
			node.queue_free()
	check("Enemy loot is worth more than rocks", loot_worth > rock_worth * 1.3)
	await wait(0.1)


func find_pickup() -> Pickup:
	for node: Node in scene().get_children():
		if node is Pickup and not node.is_queued_for_deletion():
			return node
	return null


func start_mine() -> void:
	GameState.current_mission = quick_dig
	await go_to(MINE_PATH)


func clear_mine() -> void:
	for enemy: Node in scene().get_node("Enemies").get_children():
		enemy.queue_free()
	for rock: Node in scene().get_node("Rocks").get_children():
		rock.queue_free()
	for node: Node in scene().get_children():
		if node is Pickup or node is Stone:
			node.queue_free()


func add_enemy(where: Vector2) -> Enemy:
	var enemy: Enemy = LEAPER.instantiate()
	enemy.position = where
	scene().get_node("Enemies").add_child(enemy)
	return enemy
