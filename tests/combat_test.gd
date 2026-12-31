extends GameTest
## Checks enemies, health and what happens when you run out of it.
## In Godot, open combat_test.tscn and press F6 to run it.

const CRAWLER: PackedScene = preload("res://enemies/crawler.tscn")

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
	check("The mission decides how many enemies", enemies.get_child_count() == quick_dig.enemy_count)
	var far_enough: bool = true
	var in_rock: bool = false
	for enemy: Enemy in enemies.get_children():
		if enemy.position.distance_to(player.position) < 105.0: # It may have wandered a little.
			far_enough = false
		for rock: Rock in scene().get_node("Rocks").get_children():
			if rock.position.distance_to(enemy.position) < 8.0:
				in_rock = true
	check("None start next to you", far_enough)
	check("None start inside a rock", not in_rock)
	check("You start with full health", player.health == 8)

	var near: int = 0
	for enemy: Enemy in enemies.get_children():
		if enemy.position.distance_to(player.position) < 14.0 * 16.0:
			near += 1
	check("Some start close enough to meet early", near >= 1)

	# One enemy in an empty mine, so nothing else gets in the way.
	clear_mine()
	await wait(0.1)
	player.position = Vector2(300, 300)
	player.face(Vector2.RIGHT)
	var enemy: Enemy = add_enemy(Vector2(370, 300))
	await wait(0.4)
	check("It chases you when it sees you", enemy.position.x < 360.0)
	await wait(1.4)
	check("Touching it costs half a heart", player.health == 7)
	await shot("enemy_hit")
	var hud: CanvasLayer = scene().get_node("Hud")
	check("The last heart is a half", hud.hearts.size.x == 42.0 and hud.lost_hearts.size.x == 48.0)
	check("You get pushed away", player.position.x < 299.0)

	# Fight back with the drill.
	player.position = Vector2(300, 300)
	enemy.position = Vector2(318, 300)
	player.face(Vector2.RIGHT)
	send_key(KEY_SPACE, true)
	await wait(0.1)
	await shot("enemy_fight")
	await wait(2.4)
	send_key(KEY_SPACE, false)
	check("Three hits defeat it", not is_instance_valid(enemy))
	check("Fighting well costs at most half a heart more", player.health >= 6)

	await check_loot(player)

	# It can't see through rock.
	player.position = Vector2(300, 300)
	for y: int in range(200, 401, 16):
		scene().add_rock(Vector2i(21, y / 16), null, true)
	enemy = add_enemy(Vector2(380, 300))
	await wait(0.1)
	check("Rocks hide you", not enemy.can_see(player))
	enemy.queue_free()

	await check_tunnel(player)

	# Running out of health.
	for i: int in 4:
		GameState.add_to_backpack(iron)
	var hits: int = player.health
	player.take_damage(1, player.position + Vector2.RIGHT)
	player.take_damage(1, player.position + Vector2.RIGHT)
	check("You can't be hurt twice at once", player.health == hits - 1)
	await wait(1.2)
	player.take_damage(99, player.position + Vector2.RIGHT)
	await wait(1.5)
	check("You wake up on the ship", scene_path() == SHIP_PATH)
	check("You lose what you were carrying", GameState.backpack_count() == 0 and GameState.storage[iron] == 2)
	check("You keep money and level", GameState.money == 50 and GameState.level == 1 and GameState.xp == 0)
	await shot("passed_out")

	# Sleeping gives one more heart.
	GameState.sleep()
	await start_mine()
	check("Being rested gives an extra heart", scene().get_node("Player").health == 10)
	await shot("mine_rested")


## A crawler that is a bit too high or too low must still enter a one-tile tunnel.
func check_tunnel(player: Player) -> void:
	for start_y: float in [354.0, 366.0]:
		clear_mine()
		await wait(0.1)
		for x: int in range(30, 36):
			scene().add_rock(Vector2i(x, 21), null, true)
			scene().add_rock(Vector2i(x, 23), null, true)
		player.position = Vector2(520, start_y)
		player.safe_time_left = 99.0
		var enemy: Enemy = add_enemy(Vector2(440, start_y))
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


func add_enemy(where: Vector2) -> Enemy:
	var enemy: Enemy = CRAWLER.instantiate()
	enemy.position = where
	scene().get_node("Enemies").add_child(enemy)
	return enemy
