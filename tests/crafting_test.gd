extends GameTest
## Checks crafting at the weaponsmith, the raygun and the medkit.
## In Godot, open crafting_test.tscn and press F6 to run it.

var core: ItemData = load("res://items/titan_core.tres")
var cryo: ItemData = load("res://items/cryo_crystal.tres")
var copper: ItemData = load("res://items/copper.tres")
var raygun: RecipeData = GameState.RAYGUN
var medkit: RecipeData = GameState.MEDKIT


func run() -> void:
	for recipe: RecipeData in GameState.ALL_RECIPES:
		check("%s: the recipe is complete" % recipe.display_name, recipe.icon != null and recipe.price > 0 and not recipe.materials.is_empty() and not recipe.materials.has(null))
	await check_craft_page()
	check_rules()
	await check_raygun()
	await check_boss()
	await check_raygun_upgrades()
	await check_beams()
	await check_medkit()
	await check_death()


func check_craft_page() -> void:
	GameState.new_game()
	GameState.storage = {core: 2, cryo: 6, copper: 4}
	GameState.money = 400
	GameState.can_open_shop = true
	await go_to(SHIP_PATH)
	var shop: Shop = scene().get_node("Shop")
	var market: Market = scene().get_node("Market")
	var window: CanvasLayer = market.upgrade_panel
	shop.change_amount(core, 2)
	shop.max_customers = 0
	shop.open()
	await use_pad("MarketZone")

	await use_stall(market.armourer_zone)
	check("The armourer doesn't craft", not window.change_page_button.visible)
	await tap(KEY_ESCAPE)
	await use_stall(market.weaponsmith_zone)
	check("The weaponsmith opens on the upgrades", window.upgrade_rows.visible and not window.recipe_rows.visible)
	await shot("craft_button")
	window.change_page_button.grab_focus()
	await tap(KEY_ENTER)
	check("The Craft page shows both recipes", window.recipe_rows.visible and not window.upgrade_rows.visible and window.recipe_rows.get_child_count() == 2)
	check("Recipes unlock with your level", window.missing_for(raygun) == "Unlocks at level 3" and window.missing_for(medkit) == "Unlocks at level 2")
	await shot("craft_locked")
	window.craft(raygun)
	check("You can't skip that", not GameState.owns(raygun) and GameState.money == 400)
	GameState.level = 3
	GameState.changed.emit()
	await shot("craft_ready")

	# A customer is holding one of the cores.
	var customer: Customer = Customer.new()
	customer.carrying = core
	shop.customers.append(customer)
	check("You can't use what a customer is holding", window.missing_for(raygun) == "Not enough Titan core")
	shop.customers.erase(customer)
	customer.free()

	window.recipe_rows.get_child(0).grab_focus()
	await tap(KEY_ENTER)
	check("You make the raygun", GameState.owns(raygun))
	check("It costs money and materials", GameState.money == 100 and not GameState.storage.has(core) and GameState.storage[cryo] == 1)
	check("The cores leave the display case", shop.amount_for_sale(core) == 0)
	await shot("craft_done")
	window.craft(raygun)
	check("One is enough", GameState.money == 100 and window.missing_for(raygun) == "You have it")
	window.recipe_rows.get_child(1).grab_focus()
	await tap(KEY_ENTER)
	check("You make a medkit", GameState.owns(medkit) and GameState.money == 70 and GameState.storage[copper] == 2 and not GameState.storage.has(cryo))
	check("You can only carry one", window.missing_for(medkit) == "You can only carry one")
	check("The report counts what you spent", shop.report.spent == 330)
	window.change_page_button.grab_focus()
	await tap(KEY_ENTER)
	check("You can go back to the upgrades", window.upgrade_rows.visible and not window.recipe_rows.visible)
	await tap(KEY_ESCAPE)
	shop.close()
	await tap(KEY_ENTER)


func check_rules() -> void:
	check("The medkit takes one place", GameState.places_used() == 1 and GameState.backpack_count() == 0)
	for i: int in 20:
		GameState.add_to_backpack(copper)
	check("So you carry one material less", GameState.backpack_count() == GameState.backpack_size() - 1)
	GameState.backpack.clear()
	GameState.save_game()
	GameState.new_game()
	check("A new game has nothing crafted", GameState.crafted.is_empty())
	GameState.load_game()
	check("What you crafted is saved", GameState.owns(raygun) and GameState.owns(medkit))
	var old_save: Dictionary = GameState.to_data()
	old_save.erase("crafted")
	GameState.from_data(old_save)
	check("A save from before crafting still works", GameState.crafted.is_empty() and GameState.level == 3)
	GameState.level = 3
	GameState.money = 1000
	GameState.storage = {core: 2, cryo: 4}
	check("Missing one material costs nothing", not GameState.craft(raygun) and GameState.storage[core] == 2 and GameState.money == 1000)


## An empty place in the first cave, without rocks.
func start_mission(things: Array[RecipeData]) -> void:
	GameState.new_game()
	GameState.crafted = things
	GameState.current_mission = load("res://missions/mining/quick_dig.tres")
	await go_to(MINE_PATH)
	for rock: Rock in scene().get_node("Rocks").get_children():
		if rock.breakable and scene().room_at(rock.position).steps == 0:
			rock.queue_free()
	player().position = Vector2(200, 250)
	await wait(0.1)


func check_raygun() -> void:
	await start_mission([])
	await tap(KEY_Q)
	check("Without a raygun, Q does nothing", player().drill.visible and not player().has_raygun_out)
	await start_mission([raygun])
	await tap(KEY_Q)
	check("Q takes out the raygun", player().has_raygun_out and player().raygun.visible and not player().drill.visible)
	await tap(KEY_D)
	var leaper: Enemy = add_target(player().position + Vector2(100, 0))
	await tap(KEY_SPACE)
	check("One press is one shot", bolts().size() == 1 and player().shots < 3.5)
	await shot("raygun_shot")
	await wait(0.5)
	check("It hurts from a distance", is_equal_approx(leaper.full_health - leaper.health, 2.0) and bolts().is_empty())
	await hold(KEY_SPACE, 3.0)
	check("Four shots, then you must wait", player().shots < 1.0)
	check("It takes five to beat a leaper now", not is_instance_valid(leaper))
	await shot("raygun_empty")
	await wait(8.2)
	check("The shots come back slowly", player().shots == 4.0)

	scene().add_rock(Vector2i(16, 15), copper, true)
	var rock: Rock = scene().get_node("Rocks").get_child(-1)
	leaper = add_target(Vector2(330, 250))
	await tap(KEY_SPACE)
	await wait(0.6)
	check("Rocks stop it, and it can't mine", rock.hits_left == copper.hits and leaper.health == leaper.full_health)
	rock.queue_free()
	leaper.position = player().position + Vector2(190, 0)
	await wait(0.1)
	await tap(KEY_SPACE)
	await wait(0.7)
	check("It doesn't reach the whole cave", leaper.health == leaper.full_health and bolts().is_empty())
	leaper.queue_free()
	await tap(KEY_Q)
	check("Q gives the drill back", player().drill.visible and not player().raygun.visible)
	GameState.fail_mission()
	check("You keep the raygun when you die", GameState.owns(raygun))


func check_boss() -> void:
	await start_mission([raygun])
	var room: MineRoom = scene().rooms.filter(func(one: MineRoom) -> bool: return one.is_last)[0]
	for rock: Rock in scene().get_node("Rocks").get_children():
		if rock.breakable and scene().room_at(rock.position) == room:
			rock.queue_free()
	var boss: BoulderBoss = room.enemies[0]
	for enemy: Enemy in room.enemies.slice(1):
		enemy.queue_free()
	player().safe_time_left = 999.0
	boss.position = room.area().get_center()
	player().position = boss.position + Vector2(0, 90)
	await wait(1.0)
	boss.set_physics_process(false)
	await tap(KEY_Q)
	boss.position = player().position + Vector2(0, -90)
	for what: Array in [["Its armor stops the raygun too", BoulderBoss.State.WALKING, Vector2.UP, 0.0], ["Even when it is tired, from the front", BoulderBoss.State.TIRED, Vector2.DOWN, 0.0], ["But the open weak spot can be shot", BoulderBoss.State.TIRED, Vector2.UP, 2.0]]:
		boss.health = boss.full_health
		boss.change_state(what[1], 9.0, Color.WHITE)
		boss.look(what[2])
		await tap(KEY_W)
		await tap(KEY_SPACE)
		await wait(0.5)
		check(what[0], is_equal_approx(boss.full_health - boss.health, what[3]))


func check_raygun_upgrades() -> void:
	GameState.new_game()
	GameState.level = 4
	GameState.money = 5000
	GameState.storage = {core: 9, cryo: 40}
	check("You can't upgrade a raygun you don't have", not GameState.buy_upgrade(GameState.RAYGUN_POWER) and GameState.money == 5000)
	check("Enemies are normal without it", GameState.enemy_health() == 1.0 and GameState.enemy_speed() == 1.0 and GameState.enemy_damage() == 1.0)
	GameState.can_open_shop = true
	await go_to(SHIP_PATH)
	var shop: Shop = scene().get_node("Shop")
	var market: Market = scene().get_node("Market")
	var window: CanvasLayer = market.upgrade_panel
	shop.change_amount(core, 1)
	shop.max_customers = 0
	shop.open()
	await use_pad("MarketZone")
	await use_stall(market.weaponsmith_zone)
	check("Its line is hidden at first", window.upgrade_rows.get_child_count() == 2)
	window.show_recipes(true)
	window.craft(raygun)
	await shot("ray_crafted")
	window.show_recipes(false)
	check("It appears once you craft it", window.upgrade_rows.get_child_count() == 3)
	check("Enemies already have 10% more health", is_equal_approx(GameState.enemy_health(), 1.1) and GameState.enemy_speed() > 1.0)
	await shot("ray_row")
	for i: int in 4:
		window.buy(GameState.RAYGUN_POWER)
	check("Each step makes them a bit tougher", is_equal_approx(GameState.enemy_health(), 1.26) and GameState.enemy_damage() == 1.0)
	window.upgrade_rows.get_child(2).grab_focus()
	await tap(KEY_ENTER)
	check("The 5th step costs a Titan core and gives the Mk 2", GameState.upgrade_version(GameState.RAYGUN_POWER) == 1 and GameState.storage[core] == 6)
	check("Then they hit harder", GameState.enemy_damage() == 1.25)
	await shot("ray_mk2_row")
	await tap(KEY_ESCAPE)
	shop.close()
	await tap(KEY_ENTER)


## Mk 2 fires a beam that stops at the first enemy. Mk 3 goes through them.
func check_beams() -> void:
	for version: int in [1, 2]:
		await start_mission([raygun])
		GameState.upgrades[GameState.RAYGUN_POWER] = 5 * version
		GameState.current_mission = load("res://missions/mining/quick_dig.tres")
		await go_to(MINE_PATH)
		for rock: Rock in scene().get_node("Rocks").get_children():
			if rock.breakable and scene().room_at(rock.position).steps == 0:
				rock.queue_free()
		player().position = Vector2(200, 250)
		await wait(0.1)
		check("Mk %d has its own look and more shots" % (version + 1), player().raygun.texture == Player.RAYGUN_PICTURES[version] and player().shots == 4.0 + version)
		var near: Enemy = add_target(Vector2(250, 250))
		var far: Enemy = add_target(Vector2(310, 250))
		var base: float = 8.0 # What a leaper has without a raygun.
		check("Mk %d: enemies have more health and hit harder" % (version + 1), is_equal_approx(near.health, base * (1.1 + 0.2 * version)) and near.damage == 3)
		await tap(KEY_Q)
		await tap(KEY_D)
		await wait(0.1)
		near.position = Vector2(250, 250)
		await hold(KEY_SPACE, 0.05)
		await shot("beam_mk%d" % (version + 1))
		await wait(0.5)
		var power: float = GameState.value_of(GameState.RAYGUN_POWER)
		check("Mk %d: the beam hurts at once" % (version + 1), is_equal_approx(near.full_health - near.health, power))
		check("Mk 2 stops at the first one" if version == 1 else "Mk 3 goes through", is_equal_approx(far.full_health - far.health, 0.0 if version == 1 else power))
		check("The beam burns out", scene().get_children().filter(func(node: Node) -> bool: return node is RayBeam).is_empty())
		near.queue_free()
		far.position = Vector2(310, 250)
		var health: float = far.health
		scene().add_rock(Vector2i(16, 15), copper, true)
		var rock: Rock = scene().get_node("Rocks").get_child(-1)
		await wait(0.1)
		await tap(KEY_SPACE)
		check("Rocks stop it", far.health == health and rock.hits_left == copper.hits)
		var boss: BoulderBoss = scene().rooms.filter(func(one: MineRoom) -> bool: return one.is_last)[0].enemies[0]
		check("The boss grows too", is_equal_approx(boss.full_health, GameState.current_mission.boss_health * GameState.enemy_health()) and boss.damage == 3 + version and boss.small_damage == version)


func check_medkit() -> void:
	await start_mission([raygun, medkit])
	await hold(KEY_F, 2.0)
	check("With full health you don't waste it", GameState.owns(medkit))
	player().health = 3
	player().health_changed.emit()
	await hold(KEY_F, 0.8)
	check("Letting go too early does nothing", GameState.owns(medkit) and player().health == 3)
	send_key(KEY_F, true)
	await wait(0.8)
	await shot("medkit_bar")
	await hold(KEY_D, 0.1)
	await wait(0.9)
	check("Moving starts it over", GameState.owns(medkit) and player().health == 3)
	player().take_damage(1, player().position + Vector2(20, 0))
	await wait(1.0)
	check("Getting hurt too", GameState.owns(medkit) and player().health == 2)
	await wait(0.8)
	send_key(KEY_F, false)
	check("Then it gives back 1 heart", player().health == 4)
	check("And it is gone", not GameState.owns(medkit) and GameState.places_used() == 0)
	await hold(KEY_F, 2.0)
	check("You can't use it twice", player().health == 4)


func check_death() -> void:
	await start_mission([raygun, medkit])
	GameState.add_to_backpack(copper)
	GameState.add_to_backpack(cryo)
	await tap(KEY_ESCAPE)
	await shot("pause_medkit")
	await tap(KEY_DOWN)
	await tap(KEY_DOWN)
	await shot("pause_gear")
	for i: int in 3:
		await tap(KEY_DOWN)
	await shot("pause_controls")
	await tap(KEY_ESCAPE)
	await tap(KEY_Q)
	player().take_damage(99, player().position)
	await wait(0.2)
	check("You lose the medkit when you die, not the raygun", not GameState.owns(medkit) and GameState.owns(raygun))
	check("The ship tells you", "lost 2 materials and your medkit" in GameState.mission_report)
	await wait(2.5)
	check("It pops out with your loot", scene().get_children().filter(func(node: Node) -> bool: return node is DeathScreen)[0].loot.get_child_count() == 3)
	await shot("death_medkit")


func player() -> Player:
	return scene().get_node("Player")


func bolts() -> Array[Node]:
	return scene().get_children().filter(func(node: Node) -> bool: return node is RayBolt)


## A leaper that stands still.
func add_target(where: Vector2) -> Enemy:
	var leaper: Enemy = scene().add_enemy(load("res://enemies/leaper.tscn"), where)
	leaper.set_physics_process(false)
	return leaper


func use_stall(zone: InteractZone) -> void:
	scene().get_node("Player").global_position = zone.global_position
	await wait(0.2)
	await tap(KEY_E)
