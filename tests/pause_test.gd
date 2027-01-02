extends GameTest
## Checks the pause menu: the game stops, the pages are right, and the other windows keep their Esc key.
## In Godot, open pause_test.tscn and press F6 to run it.

var copper: ItemData = load("res://items/copper.tres")
var gold: ItemData = load("res://items/star_gold.tres")


func run() -> void:
	GameState.new_game()
	await check_mine()
	await check_pages()
	await check_settings()
	await check_no_pause()
	await check_leaving()
	await check_ship()


func menu() -> PauseMenu:
	return scene().get_node("PauseMenu")


func texts(list: Node) -> String:
	var all: String = ""
	for label: Node in list.find_children("*", "Label", true, false):
		all += label.text + "\n"
	return all


func check_mine() -> void:
	GameState.current_mission = load("res://missions/mining/quick_dig.tres")
	await go_to(MINE_PATH)
	GameState.storage = {copper: 2}
	for i: int in 3:
		GameState.add_to_backpack(copper)
	GameState.add_to_backpack(gold)
	var level: Node = scene()
	var player: Player = level.get_node("Player")
	check("The game starts without the menu", not menu().visible and not get_tree().paused)
	# Next to an enemy that is awake.
	var room: MineRoom = level.rooms[1]
	player.safe_time_left = 999.0
	player.position = room.area().get_center() + Vector2(0, 40)
	# The caves are random: no rock may stand in the way.
	for rock: Rock in level.get_node("Rocks").get_children():
		if rock.position.distance_to(player.position) < 60.0:
			rock.queue_free()
	await wait(1.2)
	await tap(KEY_ESCAPE)
	check("Esc pauses the game", menu().visible and get_tree().paused)
	check("You start on Resume, and see your backpack", menu().resume_button.has_focus() and menu().inventory_page.visible)
	await shot("pause_inventory")
	var list: String = texts(menu().backpack_list)
	check("It lists what you carry", list.contains("Backpack 4/12") and list.contains("Copper x3") and list.contains("Star gold x1"))
	check("And what it is worth", list.contains("Worth about %d" % (3 * copper.price + gold.price)))
	check("And what is on your ship", texts(menu().ship_list).contains("Copper x2"))

	var before: Vector2 = player.position
	var places: Array = level.get_node("Enemies").get_children().map(func(enemy: Enemy) -> Vector2: return enemy.position)
	await hold(KEY_A, 0.4)
	await wait(0.4)
	check("Nobody moves", player.position == before and places == level.get_node("Enemies").get_children().map(func(enemy: Enemy) -> Vector2: return enemy.position))

	menu().resume_button.grab_focus()
	for i: int in 4:
		await tap(KEY_DOWN)
	check("Down to the map", menu().map_page.visible and not menu().inventory_page.visible)
	check("It is the same map, bigger", menu().map.rooms == level.rooms and menu().map.current == room)
	await shot("pause_map")
	await tap(KEY_DOWN)
	check("Down: the controls", menu().controls_page.visible and not menu().map_page.visible)
	await shot("pause_controls")
	for i: int in 5:
		await tap(KEY_UP)
	check("Back up to Resume", menu().resume_button.has_focus())
	await tap(KEY_ENTER)
	check("Resume continues the game", not menu().visible and not get_tree().paused)
	await hold(KEY_A, 0.2)
	check("You can move again", player.position != before)
	await tap(KEY_ESCAPE)
	await tap(KEY_DOWN)
	await tap(KEY_ESCAPE)
	check("Esc closes it too", not menu().visible and not get_tree().paused)

	# With the mouse, and with every cave visited.
	for any: MineRoom in level.rooms:
		any.visited = true
	await tap(KEY_ESCAPE)
	await click(menu().map_button)
	check("The mouse works too", menu().map_page.visible)
	await shot("pause_map_full")
	await click(menu().resume_button)
	check("Also on Resume", not get_tree().paused)


func click(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = get_viewport().get_screen_transform() * button.get_global_rect().get_center()
		event.global_position = event.position
		Input.parse_input_event(event)
		await wait(0.1)


func check_pages() -> void:
	# The dot blinks in your cave, in both maps, wherever you stand.
	var level: Node = scene()
	var seen: Dictionary[bool, bool] = {}
	for i: int in 12:
		seen[level.map.ship_shows] = true
		await shot("pause_dot_%d" % i)
		await wait(0.1)
	check("The dot on the map blinks", seen.size() == 2 and level.map.current == level.current_room)

	GameState.upgrades = {GameState.DRILL_POWER: 7, GameState.SUIT: 10}
	GameState.is_rested = true
	var request: CustomerRequest = CustomerRequest.new()
	request.customer = "Zyrian"
	request.item = copper
	request.amount = 5
	request.money = 60
	GameState.requests = [request]
	await tap(KEY_ESCAPE)
	await tap(KEY_DOWN)
	await tap(KEY_DOWN)
	var gear: String = texts(menu().gear_page)
	check("Gear: versions and steps", menu().gear_page.visible and gear.contains("Mk 2") and gear.contains("Step 2 of 5") and gear.contains("Fully upgraded"))
	await shot("pause_gear")
	await tap(KEY_DOWN)
	var mission: String = texts(menu().mission_page)
	check("Mission: the goal and the XP, with your sleep bonus", mission.contains("(4/10)") and mission.contains("+38 XP"))
	check("And what customers want: 3 carried + 2 on the ship", mission.contains("Zyrian: 5 Copper (you have 5)"))
	await shot("pause_mission")
	await tap(KEY_ESCAPE)


func check_settings() -> void:
	await tap(KEY_ESCAPE)
	for i: int in 6:
		await tap(KEY_DOWN)
	check("The settings", menu().settings_page.visible)
	await tap(KEY_ENTER)
	check("Enter goes to the first one", menu().full_screen_switch.has_focus())
	await shot("pause_settings")
	# The real window only changes here without a screen, so it doesn't jump around.
	if DisplayServer.get_name() == "headless":
		await tap(KEY_ENTER)
		check("Full screen is on", Settings.full_screen)
		Settings.full_screen = false
		Settings.load_and_apply()
		check("It is remembered", Settings.full_screen)
		await tap(KEY_ENTER)
		check("And off again", not Settings.full_screen)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	check("You can turn the automatic pause on", Settings.pause_when_away)
	await tap(KEY_LEFT)
	check("Left goes back to the buttons", menu().settings_button.has_focus())
	await tap(KEY_ESCAPE)
	check("It continues", not get_tree().paused)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check("Going to another window pauses the game", get_tree().paused and menu().visible)
	await tap(KEY_ESCAPE)
	Settings.pause_when_away = false
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check("But not when you turned it off", not get_tree().paused)


func check_leaving() -> void:
	# Giving up.
	await start_mine()
	await tap(KEY_ESCAPE)
	for i: int in 7:
		await tap(KEY_DOWN)
	check("It explains what giving up costs", menu().warning_page.visible and menu().warning_page.text.contains("lose everything"))
	await tap(KEY_ENTER)
	check("One press only asks", scene_path() == MINE_PATH and GameState.backpack_count() == 1)
	await shot("pause_give_up")
	await tap(KEY_UP)
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	check("If you look elsewhere, it asks again", scene_path() == MINE_PATH)
	await tap(KEY_ENTER)
	await wait(0.3)
	check("Two presses: you are on your ship", scene_path() == SHIP_PATH and not get_tree().paused)
	check("Without your loot", GameState.backpack.is_empty() and GameState.storage == ({copper: 2} as Dictionary[ItemData, int]))
	check("The ship tells you", scene().message.text == "You gave up and lost 1 material. You are back on your ship.")
	await shot("pause_gave_up")

	# Quitting from a mission is giving up too.
	await start_mine()
	await tap(KEY_ESCAPE)
	for i: int in 8:
		await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	check("Quitting a mission asks first", scene_path() == MINE_PATH)
	await tap(KEY_ENTER)
	await wait(0.3)
	check("Then shows the title", scene_path() == "res://main/main.tscn" and not get_tree().paused)
	GameState.new_game()
	await tap(KEY_ENTER)
	await wait(0.3)
	check("Continue: the ship is saved, the loot is lost", scene_path() == SHIP_PATH and GameState.storage.get(copper, 0) == 2 and GameState.backpack.is_empty())

	# Quitting from the ship saves.
	GameState.money = 77
	await tap(KEY_ESCAPE)
	await click(menu().quit_button)
	await wait(0.3)
	check("From the ship, one press is enough", scene_path() == "res://main/main.tscn")
	GameState.new_game()
	GameState.load_game()
	check("And your money is saved", GameState.money == 77)


func start_mine() -> void:
	GameState.new_game()
	GameState.storage = {copper: 2}
	GameState.current_mission = load("res://missions/mining/quick_dig.tres")
	await go_to(MINE_PATH)
	GameState.add_to_backpack(copper)


func check_no_pause() -> void:
	var player: Player = scene().get_node("Player")
	player.safe_time_left = 0.0
	player.take_damage(99, player.position + Vector2(5, 0))
	await wait(0.3)
	await tap(KEY_ESCAPE)
	check("No pause while you die", not get_tree().paused and not menu().visible)


func check_ship() -> void:
	GameState.new_game()
	GameState.storage = {copper: 5}
	GameState.can_open_shop = true
	await go_to(SHIP_PATH)
	await use_pad("CaseZone")
	var window: CanvasLayer = scene().get_node("StockPanel")
	check("The display case is open", window.visible)
	await tap(KEY_ESCAPE)
	check("Esc closes that window, without a pause", not window.visible and not menu().visible and not get_tree().paused)
	var shop: Shop = scene().get_node("Shop")
	shop.change_amount(copper, 5)
	await use_pad("ShopZone")
	await wait(0.5)
	await tap(KEY_ESCAPE)
	check("You can pause while the shop is open", shop.is_open and get_tree().paused)
	var time: float = shop.hours_timer.time_left
	await wait(0.6)
	check("The day waits for you", shop.hours_timer.time_left == time)
	check("You can't give up on the ship", not menu().give_up_button.visible)
	for i: int in 4:
		await tap(KEY_DOWN)
	check("There is no map on the ship", menu().map_page.visible and menu().legend.text.contains("during a mission"))
	await shot("pause_ship")
	await tap(KEY_E)
	check("The pads don't work during a pause", get_tree().paused)
	await tap(KEY_ESCAPE)
	await wait(0.3)
	check("The day goes on", shop.hours_timer.time_left < time)

	# An automatic pause can come while another window is open.
	await use_pad("CaseZone")
	var selected: Control = get_viewport().gui_get_focus_owner()
	Settings.pause_when_away = true
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	Settings.pause_when_away = false
	await tap(KEY_ESCAPE)
	check("After it, that window is as you left it", window.visible and not get_tree().paused and get_viewport().gui_get_focus_owner() == selected)
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	await click(menu().quit_button)
	check("With the shop open, quitting asks first", scene_path() == SHIP_PATH and menu().warning_page.text.contains("shop is open"))
	await click(menu().quit_button)
	await wait(0.3)
	check("Then the day is over", scene_path() == "res://main/main.tscn" and GameState.load_game() and not GameState.can_open_shop and GameState.storage.get(copper, 0) == 5)
