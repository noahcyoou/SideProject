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
	var only_tinkers: Array[SpeciesData] = [tinker]
	shop.species_list = only_tinkers
	shop.min_wait = 0.3
	shop.max_wait = 0.3
	await use_pad("ShopZone")

	# Stock window: rows go  - amount + All   - price +
	panel.main_button.grab_focus()
	await tap(KEY_ENTER)
	check("You can't open with empty shelves by mistake", panel.visible and not shop.is_open)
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
	GameState.set_price(copper, 100)
	panel.main_button.grab_focus()
	await tap(KEY_ENTER)

	await wait_for_customer(shop)
	check("They only ask for what is on sale", shop.customer.wanted == copper)
	await tap(KEY_E)
	check("Nobody buys at a crazy price", GameState.money == 0 and shop.amount_for_sale(copper) == 5)
	await shot("customer_angry")

	await wait_for_customer(shop)
	check("The second customer asks for something", shop.customer.request != null and GameState.requests.is_empty())
	await shot("customer_request")
	await tap(KEY_E)
	check("Serving them puts the note on the board", GameState.requests.size() == 1)

	# With nobody waiting, the register opens the stock window again.
	await wait(2.5)
	await tap(KEY_E)
	check("You can change prices while open", panel.visible and shop.is_open)
	await shot("stock_open")
	GameState.set_price(copper, 13)
	await tap(KEY_ESCAPE)
	await wait_for_customer(shop)
	await tap(KEY_E)
	check("A fair price sells", GameState.money == 13 and GameState.storage[copper] == 4 and shop.amount_for_sale(copper) == 4)

	# Leave the next customer alone.
	await wait_for_customer(shop)
	scene().get_node("Player").position = scene().get_node("BoardZone").position
	await wait(0.2)
	await tap(KEY_E)
	check("The board is closed while the shop is open", not scene().get_node("BoardPanel").visible)
	await wait(shop.customer.patience)
	check("Customers give up when nobody serves them", not shop.has_customer_waiting() and GameState.money == 13)

	# Empty the shelves while someone is at the register.
	await use_pad("ShopZone")
	if panel.visible:
		await tap(KEY_ESCAPE)
	await wait_for_customer(shop)
	shop.change_amount(copper, -99)
	await tap(KEY_E)
	check("Removing what they want doesn't crash", GameState.money == 13)
	await wait(7.0)
	check("Nobody comes when the shelves are empty", shop.is_open and shop.customer == null)
	shop.change_amount(copper, 1)
	await wait_for_customer(shop)
	check("They come back when you add something", shop.has_customer_waiting())

	# The day ends while a customer is waiting.
	shop.hours_timer.start(0.1)
	await wait(0.3)
	check("The last customer can finish", shop.is_open)
	await tap(KEY_E)
	await wait(6.0)
	check("Then the shop closes", not shop.is_open and GameState.money == 26)
	check("Unsold materials stay", GameState.storage.get(copper, 0) == 3 and GameState.storage.get(gold, 0) == 2)


func wait_for_customer(shop: Shop) -> void:
	for i: int in 200:
		if shop.has_customer_waiting():
			return
		await wait(0.1)
	check("A customer arrives in time", false)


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
	check("The chosen mission starts", scene_path() == MINE_PATH and scene().size == Vector2i(44, 64))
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
	GameState.sell(copper)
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
