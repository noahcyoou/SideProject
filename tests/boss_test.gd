extends GameTest
## Checks the mini boss: its armor, its four throws, its helpers, its weak spot and its reward.
## In Godot, open boss_test.tscn and press F6 to run it.

var core: ItemData = load("res://items/titan_core.tres")
var copper: ItemData = load("res://items/copper.tres")
var thrown: int = 0


func run() -> void:
	GameState.new_game()
	for file: String in ["quick_dig", "deep_dig", "golden_vein"]:
		await start(file)
		var mission: MissionData = GameState.current_mission
		check("%s ends with the boss and its helpers" % mission.title, helpers().size() == mission.boss_helpers and last_room().enemies.size() == mission.boss_helpers + 1 and boss().full_health == mission.boss_health)
		check("It sleeps, away from the opening", boss().process_mode == Node.PROCESS_MODE_DISABLED and boss().position.distance_to(opening()) > 160.0)
	await start("quick_dig")
	await check_helpers()
	await start("quick_dig")
	await check_fight()
	await check_reward()
	await start("quick_dig")
	await check_boulder()
	await check_running_away()
	await check_shop()


func start(file: String) -> void:
	GameState.current_mission = load("res://missions/mining/%s.tres" % file)
	await go_to(MINE_PATH)


func last_room() -> MineRoom:
	return scene().rooms.filter(func(room: MineRoom) -> bool: return room.is_last)[0]


func boss() -> BoulderBoss:
	return last_room().enemies[0] as BoulderBoss


func helpers() -> Array[Enemy]:
	return last_room().enemies.filter(func(enemy: Enemy) -> bool: return enemy is RockMite and not enemy.is_queued_for_deletion())


func remove_helpers() -> void:
	for helper: Enemy in helpers():
		helper.queue_free()
	await wait(0.1)


func opening() -> Vector2:
	return scene().tile_center(last_room().first_tile() + MineRoom.door_tile(last_room().doors[0]))


func player() -> Player:
	return scene().get_node("Player")


func wait_for(state: BoulderBoss.State) -> void:
	for i: int in 900:
		if boss().state == state:
			return
		await get_tree().physics_frame


func remove_rocks() -> void:
	for rock: Rock in scene().get_node("Rocks").get_children():
		if rock.breakable and scene().room_at(rock.position) == last_room():
			rock.queue_free()


func check_helpers() -> void:
	remove_rocks()
	player().safe_time_left = 999.0
	player().position = last_room().area().get_center() + Vector2(0, 90)
	await wait(1.0)
	boss().set_physics_process(false)
	var mite: RockMite = helpers()[0]
	helpers()[1].queue_free()
	mite.position = player().position + Vector2(38, 0)
	mite.change_state(RockMite.State.WALKING, 0.0, Color.WHITE)
	await wait(0.15)
	check("A small one flashes before it dashes", mite.state == RockMite.State.WARNING)
	await shot("boss_mite")
	player().health = 8
	player().safe_time_left = 0.0
	await wait(0.7)
	check("Its dash costs half a heart", player().health == 7)
	mite.position = player().position + Vector2(38, 0)
	mite.change_state(RockMite.State.WALKING, 0.0, Color.WHITE)
	await wait(0.2)
	player().safe_time_left = 0.0
	player().position += Vector2(0, 50)
	await wait(0.6)
	check("You can step out of its way", player().health == 7)
	player().safe_time_left = 999.0
	mite.hit(Vector2.RIGHT, 999.0)
	await wait(0.1)
	check("They can be beaten, and drop nothing", helpers().is_empty() and not last_room().is_cleared and scene().get_children().filter(func(node: Node) -> bool: return node is Pickup).is_empty())

	boss().set_physics_process(true)
	boss().change_state(BoulderBoss.State.TIRED, 0.1, Color.WHITE)
	await wait(0.3)
	check("When the boss gets up, new ones climb out", helpers().size() == 2 and helpers().all(func(helper: RockMite) -> bool: return helper.state == RockMite.State.RISING))
	check("Never on top of you", helpers().all(func(helper: RockMite) -> bool: return helper.position.distance_to(player().position) > 100.0))
	await shot("boss_rising")
	await wait(0.8)
	check("Then they come for you", helpers().all(func(helper: RockMite) -> bool: return helper.state != RockMite.State.RISING and helper.collision_layer == 2))
	boss().change_state(BoulderBoss.State.TIRED, 0.1, Color.WHITE)
	await wait(0.3)
	check("Never more than two", helpers().size() == 2)
	# The spray.
	remove_stones_now()
	boss().aim_direction = Vector2.DOWN
	boss().throw_boulder()
	var stones: Array[Node] = flying()
	check("One big boulder and four small ones", stones.filter(func(node: Node) -> bool: return node is Boulder).size() == 1 and stones.size() == 5)
	await wait(0.3)
	await shot("boss_spray")


func flying() -> Array[Node]:
	return scene().get_children().filter(func(node: Node) -> bool: return node is Stone and not node.is_queued_for_deletion())


func remove_stones_now() -> void:
	scene().remove_stones()


func check_fight() -> void:
	# No walls and no helpers, so nothing gets in the way of this test.
	remove_rocks()
	player().safe_time_left = 999.0
	player().position = last_room().area().get_center() + Vector2(0, 90)
	boss().position = last_room().area().get_center()
	await wait(1.0)
	await remove_helpers()
	check("It wakes up when you come in", boss().process_mode == Node.PROCESS_MODE_INHERIT)
	await shot("boss_awake")
	boss().hit(Vector2.UP, 5.0)
	player().position = boss().position - boss().facing * 34.0
	boss().hit(Vector2.UP, 5.0)
	check("Its armor stops your drill, even from behind", boss().health == boss().full_health)

	player().position = last_room().area().get_center() + Vector2(100, 0)
	thrown = 0
	boss().threw_boulder.connect(func(_where: Vector2, _direction: Vector2, _damage: int) -> void: thrown += 1)
	await wait_for(BoulderBoss.State.AIMING)
	check("It holds a boulder before it throws", boss().held_boulder.visible and thrown == 0)
	await wait(0.3)
	await shot("boss_aiming")
	await wait_for(BoulderBoss.State.TIRED)
	check("It is tired after four throws", thrown == 4)
	await wait(0.2)
	await shot("boss_tired_side")
	check("Its weak spot shows", boss().weak_spot.visible and boss().is_exposed())
	player().position = boss().position + boss().facing * 34.0
	boss().hit(Vector2.LEFT, 5.0)
	check("The front is still safe for it", boss().health == boss().full_health)

	# Now the real drill, from behind.
	var back: Vector2 = boss().facing
	player().position = boss().position - back * 31.0
	player().face(back)
	await wait(0.1)
	send_key(KEY_SPACE, true)
	await wait(0.6)
	await shot("boss_hurt")
	send_key(KEY_SPACE, false)
	check("Drilling its back hurts it", boss().health < boss().full_health)
	check("It does not turn around while it is tired", boss().facing == back)
	await wait(boss().tired_seconds)
	check("Then it gets up again", not boss().is_exposed())
	var health: float = boss().health
	boss().hit(back, 5.0)
	check("And its armor is closed", boss().health == health)
	thrown = 0
	player().position = boss().position + Vector2(0, 100)
	await wait_for(BoulderBoss.State.TIRED)
	check("Four more throws before the next chance", thrown == 4)
	await shot("boss_tired_front")
	check("When it is hurt, it gets faster", boss().pace() == 1.0)
	boss().health = boss().full_health * 0.4
	check("Below half health", boss().pace() < 1.0)


func check_reward() -> void:
	for i: int in GameState.backpack_size():
		GameState.add_to_backpack(copper)
	check("The backpack is full", GameState.is_backpack_full() and not GameState.add_to_backpack(copper))
	var room: MineRoom = last_room()
	check("The chest is locked", room.chest.is_locked)
	check("There is no teleporter yet", not scene().has_node("Teleporter"))
	player().position = boss().position - boss().facing * 34.0
	scene().add_boulder(boss().position, boss().facing, 3)
	boss().hit(boss().facing, 999.0)
	await wait(0.4)
	check("Its last boulders disappear", flying().is_empty())
	check("Its helpers fall apart", helpers().is_empty())
	check("Beating it unlocks the chest", not room.chest.is_locked and room.is_cleared)
	await wait(0.2)
	await shot("boss_reward")
	var cores: Array[Node] = scene().get_children().filter(func(node: Node) -> bool: return node is Pickup and node.item == core)
	if not cores.is_empty():
		player().position = cores[0].position
		await wait(0.3)
	check("The rare material fits in a full backpack", GameState.backpack.get(core, 0) == 1 and GameState.backpack_count() == 12)
	check("The teleporter appears", scene().has_node("Teleporter"))
	var teleporter: InteractZone = scene().get_node("Teleporter")
	var on_rock: bool = scene().get_node("Rocks").get_children().any(func(rock: Rock) -> bool: return rock.position.distance_to(teleporter.position) < 24.0)
	check("It stands on free ground, away from the chest", not on_rock and teleporter.position.distance_to(room.chest.position) > 40.0)
	player().position = teleporter.position
	await wait(0.2)
	await shot("boss_teleporter")
	check("It waits until you press E", scene_path() == MINE_PATH)
	await tap(KEY_E)
	await wait(0.2)
	await shot("boss_teleport")
	await tap(KEY_E)
	await wait(1.0)
	check("It takes you to the ship", scene_path() == SHIP_PATH)
	check("You bring your loot home", GameState.storage.get(core, 0) == 1 and GameState.storage.get(copper, 0) == 12 and GameState.backpack.is_empty())


func check_boulder() -> void:
	var level: Node = scene()
	# Each mine is random: no rock may stand between the boulder and the player.
	remove_rocks()
	player().position = last_room().area().get_center() + Vector2(0, 90)
	boss().position = last_room().area().get_center() - Vector2(0, 60)
	await remove_helpers()
	boss().set_physics_process(false)
	player().health = 8
	player().safe_time_left = 0.0
	level.add_boulder(player().position - Vector2(30, 0), Vector2.RIGHT, 3)
	await wait(0.4)
	check("A boulder costs one heart and a half", player().health == 5)
	player().safe_time_left = 0.0
	level.add_small_boulder(player().position - Vector2(30, 0), Vector2.RIGHT, 1)
	await wait(0.4)
	check("A small one costs half a heart", player().health == 4)
	var tile: Vector2i = last_room().first_tile() + Vector2i(20, 15)
	for rock: Rock in level.get_node("Rocks").get_children():
		if rock.position.distance_to(level.tile_center(tile)) < 40.0:
			rock.queue_free()
	await wait(0.1)
	level.add_rock(tile, null, true)
	var wall: Rock = level.get_node("Rocks").get_child(-1)
	level.add_small_boulder(wall.position - Vector2(34, 0), Vector2.RIGHT, 1)
	await wait(0.4)
	check("A rock protects you from the small ones", is_instance_valid(wall) and not wall.is_queued_for_deletion())
	level.add_boulder(wall.position - Vector2(34, 0), Vector2.RIGHT, 3)
	await wait(0.4)
	check("It breaks the rock you hide behind", not is_instance_valid(wall))
	boss().set_physics_process(true)


func check_running_away() -> void:
	player().safe_time_left = 999.0
	boss().health = 5.0
	boss().throws_left = 1
	player().position = scene().tile_center(Vector2i(20, 12))
	await wait(0.2)
	check("If you run away, it recovers", boss().health == boss().full_health and boss().throws_left == 4 and boss().process_mode == Node.PROCESS_MODE_DISABLED)
	check("And no boulder follows you", flying().is_empty())
	check("Its helpers come back too, asleep", helpers().size() == 2 and helpers().all(func(helper: RockMite) -> bool: return helper.process_mode == Node.PROCESS_MODE_DISABLED))


func check_shop() -> void:
	GameState.new_game()
	GameState.storage = {copper: 2, core: 1}
	GameState.save_game()
	GameState.storage = {}
	GameState.load_game()
	check("The rare material is saved", GameState.storage.get(core, 0) == 1)
	for file: String in ["scrap_iron", "cryo_crystal", "star_gold"]:
		GameState.storage[load("res://items/%s.tres" % file) as ItemData] = 12
	GameState.can_open_shop = true
	await go_to(SHIP_PATH)
	var shop: Shop = scene().get_node("Shop")
	for item: ItemData in GameState.storage:
		shop.change_amount(item, 99)
	await use_pad("CaseZone")
	await wait(0.1)
	var panel: CanvasLayer = scene().get_node("StockPanel")
	check("You can sell it", panel.item_rows.get_child_count() == 5 and shop.amount_for_sale(core) == 1)
	await shot("boss_stock")
	await tap(KEY_ESCAPE)
	await shot("boss_case")
