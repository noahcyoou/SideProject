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
	check("The mission decides how many enemies", enemies.get_child_count() == quick_dig.enemy_count)
	var far_enough: bool = true
	var in_rock: bool = false
	for enemy: Enemy in enemies.get_children():
		if enemy.position.distance_to(player.position) < 100.0:
			far_enough = false
		for rock: Rock in scene().get_node("Rocks").get_children():
			if rock.position.distance_to(enemy.position) < 8.0:
				in_rock = true
	check("None start next to you", far_enough)
	check("None start inside a rock", not in_rock)
	check("You start with full health", player.health == 5)

	# One enemy in an empty mine, so nothing else gets in the way.
	clear_mine()
	await wait(0.1)
	player.position = Vector2(300, 300)
	player.face(Vector2.RIGHT)
	var enemy: Enemy = add_enemy(Vector2(370, 300))
	await wait(0.4)
	check("It chases you when it sees you", enemy.position.x < 360.0)
	await wait(1.4)
	check("Touching it costs one heart", player.health == 4)
	await shot("enemy_hit")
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
	check("Fighting well costs at most one heart", player.health >= 3)

	# It can't see through rock.
	player.position = Vector2(300, 300)
	for y: int in range(200, 401, 16):
		scene().add_rock(Vector2i(21, y / 16), null, true)
	enemy = add_enemy(Vector2(380, 300))
	await wait(0.1)
	check("Rocks hide you", not enemy.can_see(player))
	enemy.queue_free()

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
	check("Being rested gives an extra heart", scene().get_node("Player").health == 6)
	await shot("mine_rested")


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
