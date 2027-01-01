extends GameTest
## Checks saving, customers, the bulletin board, XP and sleep.
## In Godot, open progression_test.tscn and press F6 to run it.

var iron: ItemData = load("res://items/scrap_iron.tres")
var copper: ItemData = load("res://items/copper.tres")
var gold: ItemData = load("res://items/star_gold.tres")
var tinker: SpeciesData = load("res://customers/tinker.tres")
var quick_dig: MissionData = load("res://missions/mining/quick_dig.tres")


func run() -> void:
	check_reactions()
	check_xp()
	await check_customers()
	await check_picky_customers()
	await check_board()
	await check_sleep()
	await check_saving()


func check_reactions() -> void:
	# A Tinker pays up to 13 for copper (8 x 1.6), but only 50 for gold.
	check("A low price is a bargain", tinker.react(copper, 8) == SpeciesData.Reaction.BARGAIN)
	check("The best price is fair", tinker.react(copper, 13) == SpeciesData.Reaction.FAIR)
	check("A bit more is too expensive", tinker.react(copper, 14) == SpeciesData.Reaction.TOO_EXPENSIVE)
	check("Much more is robbery", tinker.react(copper, 30) == SpeciesData.Reaction.OUTRAGEOUS)
	check("Other materials get no bonus", tinker.react(gold, 51) == SpeciesData.Reaction.TOO_EXPENSIVE)


func check_xp() -> void:
	GameState.new_game()
	GameState.add_xp(49)
	check("49 XP is still level 1", GameState.level == 1)
	GameState.add_xp(1)
	check("50 XP is level 2", GameState.level == 2 and GameState.xp == 0)
	GameState.add_xp(260)
	check("A lot of XP gives several levels", GameState.level == 4 and GameState.xp == 10)

	GameState.new_game()
	GameState.current_mission = quick_dig
	GameState.add_to_backpack(iron)
	GameState.finish_mission()
	check("Missing the goal gives no XP", GameState.xp == 0)
	check("Missing the goal keeps the materials", GameState.storage.get(iron, 0) == 1)


func check_customers() -> void:
	GameState.new_game()
	GameState.storage = {copper: 5, gold: 2}
	GameState.can_open_shop = true
	await go_to(SHIP_PATH)
	var shop: Shop = scene().get_node("Shop")
	var panel: CanvasLayer = scene().get_node("StockPanel")
	var sky: ColorRect = scene().get_node("SkyWindow")
	var only_tinkers: Array[SpeciesData] = [tinker]
	shop.species_list = only_tinkers
	shop.min_wait = 0.3
	shop.max_wait = 0.3
	shop.max_customers = 1
	await use_pad("CaseZone")

	# Stock window: rows go  - amount + All   - price +
	panel.main_button.grab_focus()
	await tap(KEY_ENTER)
	check("You can't open with an empty case by mistake", panel.visible and not shop.is_open)
	var row: StockRow = panel.item_rows.get_child(0)
	row.more_button.grab_focus()
	for i: int in 7:
		await tap(KEY_ENTER)
	check("You can't sell more than you have", shop.amount_for_sale(copper) == 5)
	row.pricier_button.grab_focus()
	await tap(KEY_ENTER)
	check("Plus raises the price", GameState.price_of(copper) == 9)
	row.cheaper_button.grab_focus()
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	check("Minus lowers the price", GameState.price_of(copper) == 7)

	# Using materials elsewhere also takes them out of the case.
	GameState.remove_from_storage(copper, 2)
	check("The case never shows more than you own", shop.amount_for_sale(copper) == 3)
	GameState.storage[copper] = 5
	shop.change_amount(copper, 2)

	GameState.set_price(copper, 100)
	panel.main_button.grab_focus()
	await tap(KEY_ENTER)
	var sun_start: float = sky.sun.position.x
	await wait_until(func() -> bool: return shop.report.found_too_expensive == 1)
	await shot("customer_angry")
	check("Nobody takes something at a crazy price", shop.line.is_empty() and shop.amount_for_sale(copper) == 5)

	await use_pad("ShopZone")
	await wait_until(shop.has_customer_waiting)
	await wait(0.1)
	check("The second visitor asks for something", shop.line[0].is_asking and GameState.requests.is_empty())
	await shot("customer_request")
	await tap(KEY_E)
	check("Serving them puts the note on the board", GameState.requests.size() == 1 and GameState.money == 0)
	check("The sun moves", sky.sun.position.x > sun_start + 5.0)

	# Change the price from the case while the shop is open.
	await use_pad("CaseZone")
	check("You can change prices while open", panel.visible and shop.is_open)
	GameState.set_price(copper, 13)
	await tap(KEY_ESCAPE)
	await use_pad("ShopZone")
	await wait_until(func() -> bool: return not shop.line.is_empty())
	check("They take it from the case", shop.amount_for_sale(copper) == 4 and GameState.storage[copper] == 5)
	GameState.set_price(copper, 99)
	shop.change_amount(copper, 99)
	check("You can't sell what they are holding", shop.amount_for_sale(copper) == 4)
	await wait_until(shop.has_customer_waiting)
	await tap(KEY_E)
	check("They pay the price they saw", GameState.money == 13 and GameState.storage[copper] == 4)
	GameState.set_price(copper, 13)

	# Fill the ship, and serve nobody.
	shop.max_customers = 4
	await wait_until(func() -> bool: return shop.line.size() >= 3)
	await wait(4.0)
	await shot("line")
	check("The ship never gets too full", shop.customers.size() <= 4)
	var places: Dictionary = {}
	for customer: Customer in shop.line:
		places[customer.target] = true
	check("Nothing covers the line", shop.line[0].thought.text.is_empty())
	check("Everyone in line has their own place", places.size() == shop.line.size())
	await use_pad("BoardZone")
	check("The board is closed while the shop is open", not scene().get_node("BoardPanel").visible)
	await wait_until(func() -> bool: return shop.report.gave_up >= 1)
	check("Customers give up when nobody serves them", GameState.money == 13)
	var held: int = 0
	for customer: Customer in shop.customers:
		if customer.carrying == copper:
			held += 1
	check("What they held goes back in the case", shop.amount_for_sale(copper) + held == 4)

	# The day ends while customers are inside.
	await use_pad("ShopZone")
	shop.hours_timer.start(0.1)
	await wait(0.3)
	check("The last customers can finish", shop.is_open)
	for i: int in 400:
		if not shop.is_open:
			break
		if shop.has_customer_waiting():
			await tap(KEY_E)
		await wait(0.1)
	check("Then the shop closes", not shop.is_open and scene().get_node("ReportPanel").visible)
	check("The report matches your money", shop.report.total() == GameState.money)
	check("Unsold materials stay", GameState.storage.get(gold, 0) == 2)
	await tap(KEY_ENTER)

	# Close early, with a customer holding something and the window open.
	GameState.storage = {copper: 3}
	GameState.can_open_shop = true
	await use_pad("CaseZone")
	shop.change_amount(copper, 3)
	panel.main_button.grab_focus()
	await tap(KEY_ENTER)
	await wait_until(func() -> bool: return not shop.line.is_empty() and shop.line[0].carrying != null)
	await tap(KEY_E)
	await shot("stock_open")
	panel.close_shop_button.grab_focus()
	await tap(KEY_ENTER)
	check("Closing early loses nothing", not shop.is_open and GameState.storage[copper] == 3)
	check("The report opens after closing early", scene().get_node("ReportPanel").visible and not panel.visible)
	await tap(KEY_ESCAPE)
	var player: Player = scene().get_node("Player")
	var before: Vector2 = player.position
	await hold(KEY_A, 0.3)
	check("You can move again after the report", player.position.x < before.x - 5.0)

	# Close at the very moment someone finishes looking.
	GameState.can_open_shop = true
	await use_pad("CaseZone")
	shop.change_amount(copper, 3)
	panel.main_button.grab_focus()
	await tap(KEY_ENTER)
	await tap(KEY_E)
	await wait_until(func() -> bool: return shop.customers.any(func(customer: Customer) -> bool: return customer.state == Customer.State.LOOKING))
	for customer: Customer in shop.customers:
		if customer.state == Customer.State.LOOKING:
			customer.time_left = 0.0
	await get_tree().physics_frame
	shop.close()
	await get_tree().physics_frame
	check("Nobody joins the line of a closed shop", shop.line.is_empty())
	shop.line.clear()
	await wait(0.2)
	await tap(KEY_ESCAPE)

	# The day ends by itself while the stock window is open.
	GameState.can_open_shop = true
	await use_pad("CaseZone")
	shop.change_amount(copper, 3)
	shop.max_customers = 0
	panel.main_button.grab_focus()
	await tap(KEY_ENTER)
	await tap(KEY_E)
	shop.hours_timer.start(0.1)
	await wait(0.3)
	check("The report replaces the stock window", scene().get_node("ReportPanel").visible and not panel.visible)
	await hold(KEY_A, 0.2)
	await tap(KEY_ENTER)

	# An empty case still brings someone with a request, and nobody else.
	GameState.storage.clear()
	GameState.requests.clear()
	GameState.can_open_shop = true
	shop.max_customers = 4
	await use_pad("ShopZone")
	await wait_until(shop.has_customer_waiting)
	check("An empty shop still brings a request", shop.line[0].is_asking)
	await tap(KEY_E)
	await wait(8.0)
	check("Nobody comes when the case is empty", shop.is_open and shop.customers.is_empty() and shop.report.visitors == 1)
	shop.close()


## High prices scare people away, but not for the whole day.
func check_picky_customers() -> void:
	GameState.new_game()
	GameState.storage = {copper: 9, iron: 9, load("res://items/cryo_crystal.tres"): 9, gold: 9}
	GameState.can_open_shop = true
	await go_to(SHIP_PATH)
	var shop: Shop = scene().get_node("Shop")
	var panel: CanvasLayer = scene().get_node("StockPanel")
	shop.min_wait = 0.3
	shop.max_wait = 0.3
	shop.max_customers = 1
	await use_pad("CaseZone")
	await wait(0.1)
	var scroll: ScrollContainer = panel.item_rows.get_parent()
	check("The four materials fit in the window", panel.item_rows.size.y <= scroll.size.y)
	check("The window stays under the sun", panel.get_node("Panel").position.y >= 104.0)
	await shot("stock_four")

	# Only Tinkers accept 13 for copper.
	GameState.set_price(copper, 13)
	shop.change_amount(copper, 9)
	GameState.requests.clear()
	panel.main_button.grab_focus()
	await tap(KEY_ENTER)
	shop.had_request_today = true
	shop.refusals_in_a_row = Shop.MAX_REFUSALS
	await wait_until(func() -> bool: return shop.customers.size() == 1)
	check("After two refusals, the next one is a buyer", shop.customers[0].species == tinker)
	await wait_until(func() -> bool: return not shop.line.is_empty())
	check("And they buy", shop.line[0].carrying == copper and shop.refusals_in_a_row == 0)
	shop.close()
	await tap(KEY_ENTER)

	# A price that nobody accepts still sells nothing, and the game says so.
	GameState.set_price(copper, 100)
	GameState.can_open_shop = true
	shop.change_amount(copper, 9)
	shop.open()
	shop.had_request_today = true
	await wait_until(func() -> bool: return shop.report.visitors == 4)
	check("Nobody ever buys at a crazy price", shop.report.found_too_expensive == 3 and shop.line.is_empty())
	check("The game tells you to lower it", scene().message.text.begins_with("Nobody accepts"))
	shop.close()


## Waits for something to become true, for up to 60 seconds.
func wait_until(condition: Callable) -> void:
	for i: int in 600:
		if condition.call():
			return
		await wait(0.1)
	check("It happens in time", false)


func check_board() -> void:
	GameState.new_game()
	var request: CustomerRequest = CustomerRequest.create(tinker)
	GameState.add_request(request)
	GameState.storage[request.item] = request.amount - 1
	check("You can't deliver too few", not GameState.deliver(request) and GameState.requests.size() == 1)
	GameState.storage[request.item] = request.amount
	var hard: CustomerRequest = CustomerRequest.create(load("res://customers/zyrian.tres"))
	GameState.add_request(hard)

	await go_to(SHIP_PATH)
	await use_pad("BoardZone")
	var panel: CanvasLayer = scene().get_node("BoardPanel")
	check("The board opens", panel.visible)
	check("Hard missions start locked", panel.mission_rows.get_child(1).disabled)
	await shot("board")
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	check("Delivering pays the reward", GameState.money == request.money and GameState.xp == request.xp)
	check("Delivering takes the materials", GameState.storage.is_empty())
	check("Only that request leaves the board", GameState.requests.size() == 1 and GameState.requests[0] == hard)
	check("The board stays open", panel.visible)

	GameState.level = 2
	panel.refresh()
	check("Level 2 unlocks the next mission", not panel.mission_rows.get_child(1).disabled)
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	await wait(0.2)
	check("The chosen mission starts", scene_path() == MINE_PATH and scene().rooms.size() == 8)
	await shot("deep_dig")


func check_sleep() -> void:
	GameState.new_game()
	await go_to(SHIP_PATH)
	await use_pad("BedZone")
	check("You can't sleep before a mission", GameState.day == 1)
	GameState.can_sleep = true
	await tap(KEY_E)
	await wait(1.6)
	check("Sleeping starts a new day", GameState.day == 2 and GameState.is_rested)
	await shot("rested")
	await tap(KEY_E)
	check("You can't sleep twice", GameState.day == 2)

	GameState.current_mission = quick_dig
	for i: int in quick_dig.goal:
		GameState.add_to_backpack(iron)
	GameState.finish_mission()
	check("Being rested gives 25% more XP", GameState.xp == 38 and not GameState.is_rested)


func check_saving() -> void:
	GameState.new_game()
	GameState.money = 123
	GameState.day = 4
	GameState.add_xp(60)
	GameState.storage = {copper: 3, gold: 1}
	GameState.set_price(copper, 11)
	GameState.add_request(CustomerRequest.create(tinker))
	GameState.can_open_shop = true
	var before: String = JSON.stringify(GameState.to_data())
	check("Saving works", GameState.save_game() and GameState.save_game())

	GameState.new_game()
	check("A new game starts from zero", GameState.money == 0 and GameState.storage.is_empty() and GameState.level == 1)

	# Continue from the real title screen.
	await go_to("res://main/main.tscn")
	await shot("title_continue")
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	check("New game asks before erasing", scene_path() == "res://main/main.tscn" and GameState.has_save())
	await tap(KEY_UP)
	await tap(KEY_ENTER)
	check("Continue opens the ship", scene_path() == SHIP_PATH)
	check("Everything comes back", JSON.stringify(GameState.to_data()) == before)
	GameState.sell(copper, GameState.price_of(copper))
	check("Loaded materials can be sold", GameState.money == 134 and GameState.storage[copper] == 2)

	# A damaged file must not crash the game.
	var file: FileAccess = FileAccess.open(GameState.save_path, FileAccess.WRITE)
	file.store_string("{ not a save")
	file.close()
	await go_to("res://main/main.tscn")
	await tap(KEY_ENTER)
	check("A damaged save doesn't crash", scene_path() == "res://main/main.tscn" and not GameState.has_save())
	check("The damaged file is kept", FileAccess.file_exists(GameState.save_path + ".broken"))
	await tap(KEY_ENTER)
	check("You can still start a new game", scene_path() == SHIP_PATH)
