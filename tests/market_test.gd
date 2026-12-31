extends GameTest
## Checks the market and every upgrade.
## In Godot, open market_test.tscn and press F6 to run it.

var iron: ItemData = load("res://items/scrap_iron.tres")
var copper: ItemData = load("res://items/copper.tres")
var cryo: ItemData = load("res://items/cryo_crystal.tres")
var gold: ItemData = load("res://items/star_gold.tres")


func run() -> void:
	check_upgrade_files()
	await check_market()
	await check_closing_time()
	await check_effects()
	await check_big_case()
	check_saving()


func check_upgrade_files() -> void:
	for upgrade: UpgradeData in GameState.ALL_UPGRADES:
		var complete: bool = upgrade.max_steps() == (upgrade.names.size() - 1) * UpgradeData.STEPS
		for step: int in upgrade.max_steps():
			complete = complete and upgrade.material(step) != null and upgrade.material_amount(step) > 0 and upgrade.needed_level(step) > 0
			complete = complete and upgrade.values[step + 1] > upgrade.values[step]
			if step > 0 and not upgrade.is_big(step - 1):
				complete = complete and upgrade.price(step) > upgrade.price(step - 1)
		check("%s: every step is complete and better" % upgrade.names[0], complete)


func check_market() -> void:
	GameState.new_game()
	GameState.storage = {iron: 6, copper: 5}
	GameState.money = 100
	GameState.can_open_shop = true
	await go_to(SHIP_PATH)
	var shop: Shop = scene().get_node("Shop")
	var market: Market = scene().get_node("Market")
	var player: Player = scene().get_node("Player")
	var window: CanvasLayer = market.upgrade_panel

	await use_pad("MarketZone")
	check("The market is closed before you open", not scene().is_in_market)
	await use_pad("CaseZone")
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	check("All puts everything in the case", shop.amount_for_sale(iron) == 6)
	scene().get_node("StockPanel").main_button.grab_focus()
	await tap(KEY_ENTER)
	check("The shop is open", shop.is_open)
	await use_pad("MarketZone")
	check("You enter the market", scene().is_in_market and get_viewport().get_camera_2d() == market.camera)
	await wait(0.2)
	await shot("market")
	await hold(KEY_D, 0.5)
	check("You can walk there", player.position.x > market.position.x + 260.0)

	await use_stall(market.weaponsmith_zone)
	check("The weaponsmith opens", window.visible and window.upgrade_rows.get_child_count() == 2)
	await shot("weaponsmith")
	var before: Vector2 = player.position
	await hold(KEY_A, 0.2)
	check("You stand still while you choose", player.position == before)
	window.upgrade_rows.get_child(0).grab_focus()
	await tap(KEY_ENTER)
	check("You pay with money and materials", GameState.money == 50 and GameState.storage.get(iron, 0) == 4)
	check("The drill is a bit stronger", GameState.value_of(GameState.DRILL_POWER) == 1.2 and GameState.upgrade_version(GameState.DRILL_POWER) == 0)
	check("What you used leaves the case", shop.amount_for_sale(iron) == 4)
	await shot("bought")
	window.buy(GameState.DRILL_POWER)
	check("The next step costs more", GameState.money == 50 and window.missing(GameState.DRILL_POWER) == "Not enough money")

	# The 5th step is the big one.
	GameState.upgrades[GameState.DRILL_POWER] = 4
	GameState.money = 1000
	GameState.storage[cryo] = 5
	GameState.changed.emit()
	check("The big step needs a higher level", window.missing(GameState.DRILL_POWER) == "Unlocks at level 3")
	GameState.level = 3
	GameState.changed.emit()
	await shot("big_step")
	window.upgrade_rows.get_child(0).grab_focus()
	await tap(KEY_ENTER)
	check("Five steps give you the Drill Mk 2", GameState.upgrade_version(GameState.DRILL_POWER) == 1 and GameState.value_of(GameState.DRILL_POWER) == 2.25)
	check("It costs twice as much", GameState.money == 1000 - 245 and not GameState.storage.has(cryo))
	await shot("drill_mk2")
	GameState.level = 1
	GameState.money = 30
	await tap(KEY_ESCAPE)

	await use_stall(market.shipyard_zone)
	var backpack_row: Button = window.upgrade_rows.get_child(0)
	check("You can't buy without enough", backpack_row.disabled)
	window.buy(GameState.BACKPACK)
	check("Even by insisting", GameState.money == 30 and GameState.backpack_size() == 12)
	await shot("shipyard")
	await tap(KEY_ESCAPE)

	# What a customer holds can't be used.
	var customer: Customer = Customer.new()
	customer.carrying = copper
	shop.customers.append(customer)
	GameState.money = 100
	GameState.storage[copper] = 2
	check("You can't use what a customer is holding", window.missing(GameState.BOOTS) == "Not enough Copper")
	shop.customers.erase(customer)
	customer.free()
	check("But you can use the rest", window.missing(GameState.BOOTS) == "")

	await use_stall(market.exit_zone)
	check("You can go back to your ship", not scene().is_in_market and player.position.y < 360.0 and get_viewport().get_camera_2d() == scene().camera)
	await hold(KEY_W, 0.2)
	await shot("ship_with_market")
	await use_pad("ShopZone")
	for i: int in 400:
		if shop.has_customer_waiting():
			break
		await wait(0.1)
	var first: Customer = shop.line[0]
	await tap(KEY_E)
	check("The register works after a visit", not shop.line.has(first))
	shop.close()
	check("The report shows what you spent", "Spent at the market: 295" in scene().get_node("ReportPanel").visitors_label.text)
	await shot("report_spent")
	await tap(KEY_ENTER)


## The sun sets while you are choosing at the market.
func check_closing_time() -> void:
	for nobody_inside: bool in [true, false]:
		GameState.new_game()
		GameState.storage = {copper: 5}
		GameState.can_open_shop = true
		await go_to(SHIP_PATH)
		var shop: Shop = scene().get_node("Shop")
		var market: Market = scene().get_node("Market")
		var player: Player = scene().get_node("Player")
		shop.change_amount(copper, 5)
		shop.min_wait = 0.1
		shop.max_wait = 0.1
		if nobody_inside:
			shop.max_customers = 0
		shop.open()
		await use_pad("MarketZone")
		await use_stall(market.armourer_zone)
		await wait(1.5)
		shop.hours_timer.start(0.1)
		await wait(0.3)
		check("Closing time brings you home", not scene().is_in_market and not market.upgrade_panel.visible and player.position.y < 360.0)
		if nobody_inside:
			check("Then the report opens", scene().get_node("ReportPanel").visible and not player.is_physics_processing())
			await tap(KEY_ENTER)
		else:
			check("The last customers still need you", shop.is_open and player.is_physics_processing())
			await use_pad("MarketZone")
			check("The market stays closed", not scene().is_in_market)
			shop.close()
			await tap(KEY_ENTER)
		check("You can move again", player.is_physics_processing())


func check_effects() -> void:
	GameState.new_game()
	for upgrade: UpgradeData in GameState.ALL_UPGRADES:
		GameState.upgrades[upgrade] = upgrade.max_steps()
	check("A better suit gives more hearts", GameState.max_health() == 20)
	check("A bigger backpack holds more", GameState.backpack_size() == 30)
	GameState.is_rested = true
	GameState.current_mission = load("res://missions/mining/quick_dig.tres")
	await go_to(MINE_PATH)
	var player: Player = scene().get_node("Player")
	var hud: CanvasLayer = scene().get_node("Hud")
	check("You start with all your hearts", player.health == 22)
	check("They all fit on the screen", hud.lost_hearts.position.x + hud.lost_hearts.size.x * 2.0 <= 632.0 and hud.lost_hearts.position.x > 330.0)
	await shot("all_hearts")
	for node: Node in scene().get_node("Enemies").get_children() + scene().get_node("Rocks").get_children():
		node.queue_free()
	await wait(0.1)
	player.position = Vector2(300, 300)
	await hold(KEY_D, 1.0)
	check("Better boots are faster", absf(player.position.x - 420.0) < 6.0)
	check("The Drill Mk 3 is twice as big", player.drill.scale.x == 2.0)
	await shot("drill_mk3")

	scene().add_rock(Vector2i(30, 30), copper, true)
	var rock: Rock = scene().get_node("Rocks").get_child(-1)
	rock.hit(GameState.value_of(GameState.DRILL_POWER))
	check("A strong drill breaks copper in one hit", rock.is_queued_for_deletion() and GameState.backpack.get(copper, 0) == 1)
	var enemy: Enemy = load("res://enemies/leaper.tscn").instantiate()
	enemy.position = player.position + Vector2(18, 0)
	enemy.health = 4.0
	scene().get_node("Enemies").add_child(enemy)
	await wait(0.05)
	await tap(KEY_SPACE)
	await wait(0.1)
	check("And hits enemies four times as hard", not is_instance_valid(enemy))


## With the biggest case, six aliens fit in the ship and in the line.
func check_big_case() -> void:
	GameState.new_game()
	GameState.storage = {copper: 30}
	GameState.set_price(copper, 1)
	GameState.upgrades[GameState.DISPLAY_CASE] = 10
	GameState.can_open_shop = true
	await go_to(SHIP_PATH)
	var shop: Shop = scene().get_node("Shop")
	shop.change_amount(copper, 30)
	shop.min_wait = 0.1
	shop.max_wait = 0.1
	shop.open()
	var most: int = 0
	for i: int in 200:
		most = maxi(most, shop.customers.size())
		if shop.line.size() == 6:
			break
		await wait(0.1)
	await wait(3.0)
	check("Six aliens can come at once", most == 6 and shop.line.size() == 6)
	var places: Dictionary = {}
	var inside: bool = true
	for customer: Customer in shop.line:
		places[customer.position] = true
		inside = inside and Rect2(96, 104, 448, 208).has_point(customer.position)
	check("Everyone has a place on the floor", places.size() == 6 and inside)
	await shot("six_customers")
	shop.close()


func check_saving() -> void:
	GameState.new_game()
	check("A new game has no upgrades", GameState.backpack_size() == 12 and GameState.max_health() == 8)
	GameState.upgrades[GameState.BACKPACK] = 5
	GameState.upgrades[GameState.SUIT] = 1
	GameState.save_game()
	GameState.new_game()
	GameState.load_game()
	check("Upgrades are saved", GameState.backpack_size() == 20 and GameState.max_health() == 9)
	GameState.fail_mission()
	check("You keep them when you pass out", GameState.backpack_size() == 20)
	var old_save: Dictionary = GameState.to_data()
	old_save.erase("upgrades")
	GameState.from_data(old_save)
	check("A save from before the market still works", GameState.backpack_size() == 12)


func use_stall(zone: InteractZone) -> void:
	scene().get_node("Player").global_position = zone.global_position
	await wait(0.2)
	await tap(KEY_E)
