extends GameTest
## Plays the core loop automatically: mine, return, sell, go again.
## In Godot, open core_loop_test.tscn and press F6 to run it.


func run() -> void:
	await go_to("res://main/main.tscn")
	await shot("title")
	await tap(KEY_ENTER)
	check("Enter starts a new game", scene_path() == SHIP_PATH)

	# Movement, using the real keys.
	var player: Player = scene().get_node("Player")
	var before: Vector2 = player.position
	await hold(KEY_D, 0.5)
	check("D moves right", player.position.x > before.x + 30.0)
	before = player.position
	await hold(KEY_LEFT, 0.5)
	check("Left arrow moves left", player.position.x < before.x - 30.0)
	await hold(KEY_S, 1.0)
	check("The wall stops the player", player.position.y <= 306.5)

	await use_pad("ShopZone")
	check("The shop is closed before a mission", not scene().get_node("StockPanel").visible)
	await shot("ship")

	await start_mission()
	check("The first mission opens the mine", scene_path() == MINE_PATH)
	await shot("mine")
	var first_layout: Array[Vector2] = layout()
	await check_mining()

	# Back to the ship.
	var carried: int = GameState.backpack_count()
	await use_pad("ExitZone")
	check("The exit goes back to the ship", scene_path() == SHIP_PATH)
	check("The backpack is emptied", GameState.backpack_count() == 0)
	var stored: int = 0
	for amount: int in GameState.storage.values():
		stored += amount
	check("Everything reaches the ship", stored == carried and carried > 0)
	check("Reaching the goal gives XP", GameState.xp == 30)
	await shot("mission_report")

	await check_shop()

	await start_mission()
	check("You can go again", scene_path() == MINE_PATH)
	check("The second mine is different", layout() != first_layout)


func start_mission() -> void:
	await use_pad("BoardZone")
	await tap(KEY_ENTER)
	await wait(0.2)


func check_mining() -> void:
	var player: Player = scene().get_node("Player")

	# Enemies have their own test, so remove them here.
	for node: Node in scene().get_node("Enemies").get_children() + scene().get_node("Traps").get_children():
		node.queue_free()

	# Dig down like a real player: hold the down key and the mine key.
	var start_y: float = player.position.y
	for y: int in range(14, 18):
		scene().add_rock(Vector2i(20, y), null, true)
	send_key(KEY_SPACE, true)
	await hold(KEY_S, 3.0)
	send_key(KEY_SPACE, false)
	check("You can dig your way down", player.position.y > start_y + 90.0)
	await shot("digging")
	GameState.backpack.clear()

	var with_ore: Array[Rock] = []
	var edge: Rock = null
	for rock: Rock in scene().get_node("Rocks").get_children():
		if rock.position == Vector2(88, 8): # In the top wall of the first cave.
			edge = rock
		elif rock.item != null:
			with_ore.append(rock)
	check("The mine has enough ore", with_ore.size() >= 12)

	var item: ItemData = with_ore[0].item
	await mine_rock(player, with_ore[0])
	await shot("mining")
	check("Mining gives the right material", GameState.backpack.get(item, 0) == 1)
	check("The rock disappears", not is_instance_valid(with_ore[0]))

	await mine_rock(player, edge, Vector2.DOWN)
	check("The edge can't be broken", is_instance_valid(edge))

	while not GameState.is_backpack_full():
		GameState.add_to_backpack(item)
	await mine_rock(player, with_ore[1])
	check("A full backpack doesn't stop you from digging", not is_instance_valid(with_ore[1]))
	var on_ground: Array[Node] = scene().get_children().filter(func(node: Node) -> bool: return node is Pickup)
	check("The material falls on the ground", on_ground.size() == 1)
	check("The backpack never goes over its limit", GameState.backpack_count() == GameState.backpack_size())
	await shot("backpack_full")


func check_shop() -> void:
	var shop: Shop = scene().get_node("Shop")
	var panel: CanvasLayer = scene().get_node("StockPanel")
	var report_panel: CanvasLayer = scene().get_node("ReportPanel")
	check("Shop hours last 3 minutes", shop.open_seconds == 180.0)
	# Use a short day here, so the test doesn't take 3 minutes.
	shop.open_seconds = 50.0

	await use_pad("ShopZone")
	check("You can't open with an empty case", not shop.is_open)
	await use_pad("CaseZone")
	check("The case opens the stock window", panel.visible)
	await shot("stock")
	var item: ItemData = GameState.storage.keys()[0]
	await tap(KEY_ENTER)
	check("Plus puts one in the case", shop.amount_for_sale(item) == 1)
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	check("All puts everything in the case", shop.amount_for_sale(item) == GameState.storage[item])
	await tap(KEY_ESCAPE)
	await use_pad("ShopZone")
	check("The register opens the shop", shop.is_open and not panel.visible)

	var player: Player = scene().get_node("Player")
	var before: Vector2 = player.position
	await hold(KEY_D, 0.2)
	check("You can walk while the shop is open", player.position.x > before.x + 5.0)

	# Serve everyone who comes, like a real player.
	player.position = scene().get_node("ShopZone").position
	var most_at_once: int = 0
	for i: int in 900:
		if not shop.is_open:
			break
		most_at_once = maxi(most_at_once, shop.customers.size())
		if i == 180:
			await shot("shop_busy")
		# Be a slow shopkeeper, so a line can form.
		if i % 40 == 0 and shop.has_customer_waiting():
			await tap(KEY_E)
		await wait(0.1)
	check("Several customers come at once", most_at_once >= 2)
	check("Customers buy at the register", GameState.money > 0)
	check("The shop closes by itself", not shop.is_open)
	check("The report shows the profit", report_panel.visible and shop.report.total() == GameState.money)
	await shot("report")
	await tap(KEY_ENTER)
	check("OK closes the report", not report_panel.visible)
	await shot("night")
	await use_pad("CaseZone")
	check("The shop opens once per mission", not panel.visible)


## Stands next to the rock, faces it, and holds the mine key.
func mine_rock(player: Player, rock: Rock, side: Vector2 = Vector2.UP) -> void:
	# Clear the spot first: the player can't stand inside another rock.
	var spot: Vector2 = rock.position + side * 16.0
	for other: Rock in scene().get_node("Rocks").get_children():
		if other.position == spot:
			other.queue_free()
	await wait(0.05)
	player.position = rock.position + side * 15.0
	player.face(-side)
	await hold(KEY_SPACE, 1.4)


func layout() -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for rock: Rock in scene().get_node("Rocks").get_children():
		positions.append(rock.position)
	return positions
